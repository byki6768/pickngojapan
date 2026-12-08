"""Ingest APPROVED+active crawl sources (HTML pilots + RSS) with optional GSI geocode.

Loads source YAMLs from source_catalog (pilot_sources + rss_sources) and/or filters
by --source-key. PENDING / inactive sources are skipped. Partial failure is isolated
per source. Live upsert requires SUPABASE_SERVICE_ROLE_KEY in services/collector/.env.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "services" / "collector" / "src"))

from pickngo_collector.connectors.base import ConnectorConfig  # noqa: E402
from pickngo_collector.connectors.html_connector import HtmlConnector  # noqa: E402
from pickngo_collector.connectors.opendata_csv_connector import (  # noqa: E402
    OpenDataCsvConnector,
)
from pickngo_collector.connectors.rss_connector import RssConnector  # noqa: E402
from pickngo_collector.geocoding.gsi import GsiGeocoder  # noqa: E402
from pickngo_collector.geocoding.http_json import UrllibJsonGetter  # noqa: E402
from pickngo_collector.http_fetch import build_compliance_checker  # noqa: E402
from pickngo_collector.models import SourceObservation  # noqa: E402
from pickngo_collector.pipeline import EventPipeline  # noqa: E402
from pickngo_collector.store.supabase_events import (  # noqa: E402
    EventStore,
    events_to_sql_values,
)


def _load_dotenv_files() -> None:
    for path in (
        ROOT / "services" / "collector" / ".env",
        ROOT / "supabase" / ".env",
    ):
        if not path.is_file():
            continue
        for line in path.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


def _iter_source_yaml() -> list[dict]:
    sources: list[dict] = []
    for folder in ("pilot_sources", "rss_sources", "opendata_sources", "yahoo_sources"):
        directory = ROOT / "source_catalog" / folder
        if not directory.is_dir():
            continue
        for path in sorted(directory.glob("*.yaml")):
            if path.name.startswith("_"):
                continue
            data = yaml.safe_load(path.read_text(encoding="utf-8"))
            if isinstance(data, dict) and data.get("source_key"):
                data["_path"] = str(path)
                sources.append(data)
    return sources


def _build_pipeline() -> EventPipeline:
    enable = os.environ.get("ENABLE_GSI_GEOCODE", "true").strip().lower()
    geocoder = None
    if enable not in {"0", "false", "no", "off"}:
        base = os.environ.get(
            "GSI_GEOCODE_BASE_URL",
            "https://msearch.gsi.go.jp/address-search/AddressSearch",
        )
        geocoder = GsiGeocoder(base_url=base, http=UrllibJsonGetter())
    return EventPipeline(geocoder=geocoder)


def _connector_for(config: ConnectorConfig):
    if config.adapter_type == "html":
        return HtmlConnector(config)
    if config.adapter_type == "rss":
        return RssConnector(config)
    if config.adapter_type == "open_data_csv":
        return OpenDataCsvConnector(config)
    raise ValueError(f"Unsupported adapter_type={config.adapter_type}")


def _ingest_one(
    *,
    source: dict,
    source_id: str,
    sql_out: str,
    json_out: str,
    pipeline: EventPipeline,
) -> int:
    source_key = source["source_key"]
    if source.get("permission_status") != "APPROVED" or not source.get("is_active"):
        print(f"SKIP {source_key}: not APPROVED/active")
        return 0

    tokyo_area = source.get("tokyo_area_code")
    if tokyo_area in (None, "null"):
        tokyo_area = None

    config = ConnectorConfig(
        source_key=source_key,
        adapter_type=source["adapter_type"],
        target_url=source["target_url"],
        permission_status=source["permission_status"],
        is_active=bool(source["is_active"]),
        allowed_fields=list(source.get("allowed_fields") or []),
    )
    connector = _connector_for(config)
    checker = build_compliance_checker()

    started = time.monotonic()
    parsed_records = []
    fetched_pages = 0
    try:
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
    except Exception as exc:  # noqa: BLE001 — isolate source failures
        elapsed_ms = int((time.monotonic() - started) * 1000)
        print(f"ERROR {source_key}: {exc}")
        store = EventStore()
        if store.is_configured() and source_id:
            try:
                store.write_crawl_log(
                    source_id=source_id,
                    status="FAILED",
                    fetched_count=0,
                    inserted_count=0,
                    merged_count=0,
                    error_message=str(exc)[:500],
                    duration_ms=elapsed_ms,
                )
            except Exception as log_exc:  # noqa: BLE001
                print(f"WARN crawl_logs write failed: {log_exc}")
        return 1

    by_url: dict[str, object] = {}
    for record in parsed_records:
        existing = by_url.get(record.source_url)
        if existing is None:
            by_url[record.source_url] = record
            continue
        starts = [d for d in (existing.start_date, record.start_date) if d]
        ends = [d for d in (existing.end_date, record.end_date) if d]
        existing.start_date = min(starts) if starts else existing.start_date
        existing.end_date = max(ends) if ends else existing.end_date
        if not existing.summary_ja and record.summary_ja:
            existing.summary_ja = record.summary_ja

    # Prefer municipal Japanese name as provisional address for GSI when missing.
    if tokyo_area:
        for record in by_url.values():
            if not getattr(record, "venue_name_ja", None):
                # leave venue empty; pipeline geocodes only when address is set
                pass

    observation = SourceObservation(
        source_key=config.source_key,
        fetched_at=datetime.now(timezone.utc),
        raw_payload=f"multi-page:{fetched_pages}",
        adapter_type=config.adapter_type,
    )
    result = pipeline.run_parsed(
        observation=observation,
        parsed=list(by_url.values()),
        source_priority=int(source.get("priority") or 50),
        default_area=tokyo_area,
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
            print(f"WARN {source_key}: --source-id-map missing entry; skip SQL export")
        else:
            values = events_to_sql_values(result.canonical_events, source_id=source_id)
            hashes = ", ".join(f"'{e.source_url_hash}'" for e in result.canonical_events)
            if result.canonical_events:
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
            else:
                sql = f"-- no canonical events for {source_key}\n"
            out = Path(sql_out)
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_text(sql, encoding="utf-8")
            print(f"wrote {out}")

    store = EventStore()
    if store.is_configured():
        if not source_id:
            print(f"WARN {source_key}: missing source_id; skipped live upsert")
            return 0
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
        except Exception as exc:  # noqa: BLE001
            print(f"WARN crawl_logs write failed: {exc}")
        print(
            f"upserted={upsert.inserted_or_updated} links={upsert.source_links} "
            f"errors={len(upsert.errors)}"
        )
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
        help="Limit to these source_key values (repeatable). Default: all APPROVED+active.",
    )
    parser.add_argument(
        "--adapter-type",
        action="append",
        dest="adapter_types",
        help="Limit to adapter types (repeatable), e.g. rss / html / open_data_csv.",
    )
    parser.add_argument(
        "--include-pending",
        action="store_true",
        help="Dry-list PENDING sources only (does not fetch). Useful for approval review.",
    )
    parser.add_argument("--source-id-map", default="", help="JSON map {source_key: uuid}")
    parser.add_argument("--sql-out-dir", default="")
    parser.add_argument("--json-out-dir", default="")
    parser.add_argument(
        "--list-only",
        action="store_true",
        help="Print runnable sources and exit.",
    )
    parser.add_argument(
        "--gemini-live",
        action="store_true",
        help=(
            "Opt in to per-candidate Gemini enrichment. "
            "Bulk RSS / Open Data ingest defaults to offline heuristics "
            "(ADR-007), even if ENABLE_GEMINI_LIVE=true in .env."
        ),
    )
    args = parser.parse_args()

    # Bulk ingest must not call Gemini per row by default (cost + latency).
    if args.gemini_live:
        os.environ["ENABLE_GEMINI_LIVE"] = "true"
    else:
        os.environ["ENABLE_GEMINI_LIVE"] = "false"

    all_sources = _iter_source_yaml()
    if args.include_pending and args.list_only:
        pending = [
            s
            for s in all_sources
            if s.get("permission_status") == "PENDING"
        ]
        print(json.dumps([s["source_key"] for s in pending], ensure_ascii=False, indent=2))
        print(f"pending_count={len(pending)}")
        return 0

    selected = []
    for source in all_sources:
        key = source["source_key"]
        if args.source_keys and key not in args.source_keys:
            continue
        if args.adapter_types and source.get("adapter_type") not in args.adapter_types:
            continue
        if source.get("permission_status") == "APPROVED" and source.get("is_active"):
            selected.append(source)

    if args.list_only:
        print(json.dumps([s["source_key"] for s in selected], ensure_ascii=False, indent=2))
        print(f"runnable_count={len(selected)}")
        return 0

    id_map: dict[str, str] = {}
    if args.source_id_map:
        id_map = json.loads(Path(args.source_id_map).read_text(encoding="utf-8"))

    pipeline = _build_pipeline()
    exit_code = 0
    for source in selected:
        key = source["source_key"]
        sql_out = ""
        json_out = ""
        if args.sql_out_dir:
            sql_out = str(Path(args.sql_out_dir) / f"{key}.sql")
        if args.json_out_dir:
            json_out = str(Path(args.json_out_dir) / f"{key}.json")
        code = _ingest_one(
            source=source,
            source_id=id_map.get(key, ""),
            sql_out=sql_out,
            json_out=json_out,
            pipeline=pipeline,
        )
        exit_code = exit_code or code
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
