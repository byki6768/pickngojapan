"""Fetch → parse → pipeline approved pilots; upsert when service-role is set."""

from __future__ import annotations

import argparse
import json
import os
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


def _load_dotenv_files() -> None:
    candidates = [
        ROOT / "services" / "collector" / ".env",
        ROOT / "supabase" / ".env",
    ]
    for path in candidates:
        if not path.is_file():
            continue
        for line in path.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            key = key.strip()
            value = value.strip().strip('"').strip("'")
            os.environ.setdefault(key, value)


def _load_pilot(source_key: str) -> dict:
    pilot_dir = ROOT / "source_catalog" / "pilot_sources"
    for path in pilot_dir.glob("*.yaml"):
        data = yaml.safe_load(path.read_text(encoding="utf-8"))
        if data.get("source_key") == source_key:
            return data
    raise SystemExit(f"Pilot YAML not found for source_key={source_key}")


def _ingest_one(
    *,
    source_key: str,
    source_id: str,
    sql_out: str,
    json_out: str,
) -> int:
    pilot = _load_pilot(source_key)
    if pilot.get("permission_status") != "APPROVED" or not pilot.get("is_active"):
        raise SystemExit(f"{source_key}: not APPROVED/active")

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

    started = time.monotonic()
    parsed_records = []
    fetched_pages = 0
    for url in connector.discover():
        decision = checker.can_fetch(url)
        if not decision.allowed:
            print(f"SKIP blocked {url}: {decision.reason}")
            continue
        raw = connector.fetch(url)
        fetched_pages += 1
        page_records = connector.parse(raw)
        print(f"page {url} records={len(page_records)}")
        parsed_records.extend(page_records)

    # Deduplicate raw parse rows by URL before pipeline (multi-day / multi-page).
    by_url = {}
    for record in parsed_records:
        existing = by_url.get(record.source_url)
        if existing is None:
            by_url[record.source_url] = record
            continue
        starts = [d for d in (existing.start_date, record.start_date) if d]
        ends = [d for d in (existing.end_date, record.end_date) if d]
        existing.start_date = min(starts) if starts else existing.start_date
        existing.end_date = max(ends) if ends else existing.end_date

    from datetime import datetime, timezone

    from pickngo_collector.models import SourceObservation

    observation = SourceObservation(
        source_key=config.source_key,
        fetched_at=datetime.now(timezone.utc),
        raw_payload=f"multi-page:{fetched_pages}",
        adapter_type=config.adapter_type,
    )
    result = EventPipeline().run_parsed(
        observation=observation,
        parsed=list(by_url.values()),
        source_priority=int(pilot.get("priority") or 100),
        default_area=pilot.get("tokyo_area_code"),
    )
    elapsed_ms = int((time.monotonic() - started) * 1000)
    print(
        f"{source_key}: pages={fetched_pages} parsed={result.parsed} "
        f"validated={result.validated} quarantined={result.quarantined} "
        f"canonical={result.canonical} ms={elapsed_ms}"
    )

    if json_out:
        path = Path(json_out)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(
            json.dumps(
                [e.model_dump(mode="json") for e in result.canonical_events],
                ensure_ascii=False,
                indent=2,
            ),
            encoding="utf-8",
        )
        print(f"wrote {path}")

    if sql_out:
        if not source_id:
            raise SystemExit("--source-id is required with --sql-out")
        values = events_to_sql_values(result.canonical_events, source_id=source_id)
        hashes = ", ".join(f"'{e.source_url_hash}'" for e in result.canonical_events)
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
WHERE e.source_id = '{source_id}'
  AND e.source_url_hash IN ({hashes})
ON CONFLICT (event_id, source_id) DO UPDATE SET
  original_url = EXCLUDED.original_url,
  observed_at = EXCLUDED.observed_at;
"""
        out = Path(sql_out)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(sql, encoding="utf-8")
        print(f"wrote {out}")

    store = EventStore()
    if store.is_configured():
        if not source_id:
            raise SystemExit("--source-id is required for live upsert")
        upsert = store.upsert_canonical_events(
            result.canonical_events, source_id=source_id
        )
        status = "SUCCESS" if not upsert.errors else "PARTIAL"
        try:
            store.write_crawl_log(
                source_id=source_id,
                status=status,
                fetched_count=result.parsed,
                inserted_count=upsert.inserted_or_updated,
                merged_count=result.canonical,
                error_message="; ".join(upsert.errors) or None,
                duration_ms=elapsed_ms,
            )
        except Exception as exc:  # noqa: BLE001 — logging must not hide upsert result
            print(f"WARN crawl_logs write failed: {exc}")
        print(
            f"upserted={upsert.inserted_or_updated} links={upsert.source_links} "
            f"errors={len(upsert.errors)}"
        )
        if upsert.errors:
            for err in upsert.errors[:5]:
                print(f"  upsert error: {err}")
        return 1 if upsert.errors else 0

    print("EventStore not configured (no service-role); skipped live upsert")
    return 0


def main() -> int:
    _load_dotenv_files()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--source-key",
        action="append",
        dest="source_keys",
        help="Approved pilot source_key (repeatable). Default: all three pilots.",
    )
    parser.add_argument(
        "--source-id",
        default="",
        help="Supabase crawl_sources.id (single-source mode)",
    )
    parser.add_argument(
        "--source-id-map",
        default="",
        help="JSON map {source_key: source_id} for multi-source runs",
    )
    parser.add_argument("--sql-out-dir", default="", help="Directory for SQL exports")
    parser.add_argument("--json-out-dir", default="", help="Directory for JSON exports")
    args = parser.parse_args()

    keys = args.source_keys or [
        "hachioji_shi_official_site",
        "shinjuku_ku_official_site",
        "shibuya_ku_official_portal",
    ]
    id_map: dict[str, str] = {}
    if args.source_id_map:
        id_map = json.loads(Path(args.source_id_map).read_text(encoding="utf-8"))
    if args.source_id and len(keys) == 1:
        id_map[keys[0]] = args.source_id

    exit_code = 0
    for key in keys:
        sql_out = ""
        json_out = ""
        if args.sql_out_dir:
            sql_out = str(Path(args.sql_out_dir) / f"{key}.sql")
        if args.json_out_dir:
            json_out = str(Path(args.json_out_dir) / f"{key}.json")
        code = _ingest_one(
            source_key=key,
            source_id=id_map.get(key, ""),
            sql_out=sql_out,
            json_out=json_out,
        )
        exit_code = exit_code or code
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
