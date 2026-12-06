"""Fetch → parse → pipeline one approved pilot; upsert when service-role is set."""

from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "services" / "collector" / "src"))

from pickngo_collector.connectors.base import ConnectorConfig  # noqa: E402
from pickngo_collector.connectors.html_connector import HtmlConnector  # noqa: E402
from pickngo_collector.http_fetch import build_compliance_checker  # noqa: E402
from pickngo_collector.pipeline import EventPipeline  # noqa: E402
from pickngo_collector.store.supabase_events import (  # noqa: E402
    EventStore,
    events_to_sql_values,
)


def _load_pilot(source_key: str) -> dict:
    pilot_dir = ROOT / "source_catalog" / "pilot_sources"
    for path in pilot_dir.glob("*.yaml"):
        data = yaml.safe_load(path.read_text(encoding="utf-8"))
        if data.get("source_key") == source_key:
            return data
    raise SystemExit(f"Pilot YAML not found for source_key={source_key}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--source-key",
        default="hachioji_shi_official_site",
        help="Approved pilot source_key",
    )
    parser.add_argument(
        "--source-id",
        default="",
        help="Supabase crawl_sources.id (required for upsert / SQL export)",
    )
    parser.add_argument(
        "--sql-out",
        default="",
        help="Optional path to write upsert SQL when service-role is unavailable",
    )
    parser.add_argument(
        "--json-out",
        default="",
        help="Optional path to write canonical events JSON",
    )
    args = parser.parse_args()

    pilot = _load_pilot(args.source_key)
    if pilot.get("permission_status") != "APPROVED" or not pilot.get("is_active"):
        raise SystemExit("Pilot is not APPROVED/active")

    config = ConnectorConfig(
        source_key=pilot["source_key"],
        adapter_type=pilot["adapter_type"],
        target_url=pilot["target_url"],
        permission_status=pilot["permission_status"],
        is_active=pilot["is_active"],
        allowed_fields=list(pilot.get("allowed_fields") or []),
    )
    connector = HtmlConnector(config)
    checker = build_compliance_checker()
    url = str(config.target_url)
    decision = checker.can_fetch(url)
    if not decision.allowed:
        raise SystemExit(f"robots blocked: {decision.reason}")

    started = time.monotonic()
    raw = connector.fetch(url)
    result = EventPipeline().run_from_raw(
        source_key=config.source_key,
        adapter_type=config.adapter_type,
        raw_payload=raw,
        connector=connector,
        source_priority=int(pilot.get("priority") or 100),
        default_area=pilot.get("tokyo_area_code"),
    )
    elapsed_ms = int((time.monotonic() - started) * 1000)

    print(
        f"parsed={result.parsed} validated={result.validated} "
        f"quarantined={result.quarantined} canonical={result.canonical} "
        f"ms={elapsed_ms}"
    )

    if args.json_out:
        path = Path(args.json_out)
        path.write_text(
            json.dumps(
                [e.model_dump(mode="json") for e in result.canonical_events],
                ensure_ascii=False,
                indent=2,
            ),
            encoding="utf-8",
        )
        print(f"wrote {path}")

    if args.sql_out:
        if not args.source_id:
            raise SystemExit("--source-id is required with --sql-out")
        values = events_to_sql_values(
            result.canonical_events, source_id=args.source_id
        )
        sql = f"""INSERT INTO public.events (
  source_id, source_url, source_url_hash, title_ja, summary_ja, category_id,
  is_participatory, quality_grade, start_date, end_date, is_date_only,
  tokyo_area_en, venue_name_ja, status
) VALUES
{values}
ON CONFLICT (source_url_hash) DO UPDATE SET
  title_ja = EXCLUDED.title_ja,
  summary_ja = EXCLUDED.summary_ja,
  category_id = EXCLUDED.category_id,
  is_participatory = EXCLUDED.is_participatory,
  quality_grade = EXCLUDED.quality_grade,
  start_date = EXCLUDED.start_date,
  end_date = EXCLUDED.end_date,
  tokyo_area_en = EXCLUDED.tokyo_area_en,
  venue_name_ja = EXCLUDED.venue_name_ja,
  status = EXCLUDED.status,
  source_id = EXCLUDED.source_id,
  updated_at = NOW();

INSERT INTO public.event_sources (event_id, source_id, original_url, observed_at)
SELECT e.id, e.source_id, e.source_url, NOW()
FROM public.events e
WHERE e.source_id = '{args.source_id}'
  AND e.source_url_hash IN ({", ".join("'" + ev.source_url_hash + "'" for ev in result.canonical_events)})
ON CONFLICT (event_id, source_id) DO UPDATE SET
  original_url = EXCLUDED.original_url,
  observed_at = EXCLUDED.observed_at;
"""
        Path(args.sql_out).write_text(sql, encoding="utf-8")
        print(f"wrote {args.sql_out}")

    store = EventStore()
    if store.is_configured():
        if not args.source_id:
            raise SystemExit("--source-id is required for live upsert")
        upsert = store.upsert_canonical_events(
            result.canonical_events, source_id=args.source_id
        )
        status = "SUCCESS" if not upsert.errors else "PARTIAL"
        store.write_crawl_log(
            source_id=args.source_id,
            status=status,
            fetched_count=result.parsed,
            inserted_count=upsert.inserted_or_updated,
            merged_count=result.canonical,
            error_message="; ".join(upsert.errors) or None,
            duration_ms=elapsed_ms,
        )
        print(
            f"upserted={upsert.inserted_or_updated} links={upsert.source_links} "
            f"errors={len(upsert.errors)}"
        )
        return 1 if upsert.errors else 0

    print("EventStore not configured (no service-role); skipped live upsert")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
