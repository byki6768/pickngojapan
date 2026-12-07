"""Daily Gemini Tokyo event discovery → preferential store (ADR-007 amended).

Human-approved 2026-12-07: fill content gaps once per day under cost caps.
Pilots / PR TIMES / Open Data CSV win when the same event already exists.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
from datetime import date, datetime, timezone
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "services" / "collector" / "src"))

from pickngo_collector.discovery.gemini_daily import (  # noqa: E402
    DEFAULT_PRIORITY,
    SOURCE_KEY,
    DiscoveryCostCaps,
    GeminiDailyDiscoverer,
)
from pickngo_collector.discovery.preferential import (  # noqa: E402
    filter_gemini_events_against_existing,
)
from pickngo_collector.geocoding.gsi import GsiGeocoder  # noqa: E402
from pickngo_collector.geocoding.http_json import UrllibJsonGetter  # noqa: E402
from pickngo_collector.models import QualityGrade, SourceObservation  # noqa: E402
from pickngo_collector.pipeline import EventPipeline  # noqa: E402
from pickngo_collector.quality import grade_event  # noqa: E402
from pickngo_collector.store.supabase_events import EventStore  # noqa: E402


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


def _manifest() -> dict:
    path = ROOT / "source_catalog" / "ai_sources" / f"{SOURCE_KEY}.yaml"
    data = yaml.safe_load(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise SystemExit(f"Invalid manifest {path}")
    return data


def _enabled() -> bool:
    flag = os.environ.get("GEMINI_DISCOVERY_ENABLED", "true").strip().lower()
    return flag in {"1", "true", "yes", "on"}


def main() -> int:
    _load_dotenv_files()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-id", default="", help="crawl_sources.id UUID")
    parser.add_argument("--source-id-map", default="", help="JSON map including gemini key")
    parser.add_argument("--json-out", default="")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    if not _enabled():
        print("GEMINI_DISCOVERY_ENABLED=false; skipping")
        return 0

    caps = DiscoveryCostCaps.from_env()
    if caps.max_prompts_per_day < 1 or caps.max_events_per_run < 1:
        print("Cost caps set to zero; skipping discovery")
        return 0

    manifest = _manifest()
    priority = int(manifest.get("priority") or DEFAULT_PRIORITY)
    source_id = args.source_id
    if not source_id and args.source_id_map:
        id_map = json.loads(Path(args.source_id_map).read_text(encoding="utf-8"))
        source_id = id_map.get(SOURCE_KEY, "")
    if not source_id:
        # Fallback: resolve from Supabase crawl_sources by source_key.
        store_probe = EventStore()
        if store_probe.is_configured():
            try:
                rows = store_probe._request(  # noqa: SLF001 — intentional server helper
                    "GET",
                    f"/rest/v1/crawl_sources?select=id&source_key=eq.{SOURCE_KEY}&limit=1",
                    None,
                )
                if isinstance(rows, list) and rows:
                    source_id = str(rows[0]["id"])
                    print(f"resolved source_id from DB: {source_id}")
            except Exception as exc:  # noqa: BLE001
                print(f"WARN could not resolve source_id from DB: {exc}")

    started = time.monotonic()
    discoverer = GeminiDailyDiscoverer(caps=caps)
    discovery = discoverer.run()
    print(
        f"gemini discovery model={discovery.model} prompts={discovery.prompts_used} "
        f"grounded={discovery.grounded} parsed={len(discovery.parsed)} "
        f"truncated={discovery.truncated_to_cap}"
    )
    for note in discovery.notes[:5]:
        print(f"  note: {note}")

    enable_gsi = os.environ.get("ENABLE_GSI_GEOCODE", "true").strip().lower() not in {
        "0",
        "false",
        "no",
        "off",
    }
    geocoder = None
    if enable_gsi:
        geocoder = GsiGeocoder(
            base_url=os.environ.get(
                "GSI_GEOCODE_BASE_URL",
                "https://msearch.gsi.go.jp/address-search/AddressSearch",
            ),
            http=UrllibJsonGetter(),
        )
    # Force offline Gemini enrichment during bulk discovery insert.
    os.environ["ENABLE_GEMINI_LIVE"] = "false"
    pipeline = EventPipeline(geocoder=geocoder)
    observation = SourceObservation(
        source_key=SOURCE_KEY,
        fetched_at=datetime.now(timezone.utc),
        raw_payload=f"gemini_daily:{discovery.prompts_used}",
        adapter_type="ai_assisted",
    )
    result = pipeline.run_parsed(
        observation=observation,
        parsed=discovery.parsed,
        source_priority=priority,
    )
    for event in result.canonical_events:
        # Cap AI-sourced quality at C.
        graded = grade_event(event)
        event.quality_grade = (
            QualityGrade.C
            if graded in {QualityGrade.A, QualityGrade.B, QualityGrade.C}
            else QualityGrade.D
        )

    store = EventStore()
    existing: list[dict] = []
    if store.is_configured():
        from datetime import timedelta

        existing = store.list_events_for_preferential_check(
            start_date=(date.today() - timedelta(days=3)).isoformat(),
            limit=1000,
        )

    kept, skipped = filter_gemini_events_against_existing(
        result.canonical_events, existing
    )
    print(
        f"pipeline validated={result.validated} quarantined={result.quarantined} "
        f"canonical={result.canonical} preferential_keep={len(kept)} skipped={skipped}"
    )

    if args.json_out:
        out = Path(args.json_out)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(
            json.dumps(
                {
                    "model": discovery.model,
                    "prompts_used": discovery.prompts_used,
                    "grounded": discovery.grounded,
                    "notes": discovery.notes,
                    "skipped_preferential": skipped,
                    "events": [e.model_dump(mode="json") for e in kept],
                },
                ensure_ascii=False,
                indent=2,
            ),
            encoding="utf-8",
        )
        print(f"wrote {out}")

    elapsed_ms = int((time.monotonic() - started) * 1000)
    if args.dry_run or not store.is_configured():
        print("dry-run or store not configured; skip upsert")
        return 0
    if not source_id:
        print("WARN missing source_id; skip upsert (seed crawl_sources first)")
        return 1

    upsert = store.upsert_canonical_events(kept, source_id=source_id)
    status = "SUCCESS" if not upsert.errors else "PARTIAL"
    try:
        store.write_crawl_log(
            source_id=source_id,
            status=status,
            fetched_count=len(discovery.parsed),
            inserted_count=upsert.inserted_or_updated,
            merged_count=skipped,
            error_message="; ".join(upsert.errors) or None,
            duration_ms=elapsed_ms,
        )
    except Exception as exc:  # noqa: BLE001
        print(f"WARN crawl_logs: {exc}")
    print(
        f"upserted={upsert.inserted_or_updated} links={upsert.source_links} "
        f"errors={len(upsert.errors)} ms={elapsed_ms}"
    )
    for err in upsert.errors[:5]:
        print(f"  upsert error: {err}")
    return 1 if upsert.errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
