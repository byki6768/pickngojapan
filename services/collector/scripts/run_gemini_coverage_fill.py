"""Fill Kanto-4 service areas that currently have zero ACTIVE events via Gemini.

Uses the same preferential store as daily discovery (ADR-007 / ADR-009).
Batches empty areas by prefecture (chunk size ~12) so prompts stay focused.
"""

from __future__ import annotations

import json
import os
import sys
import time
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "services" / "collector" / "src"))

from pickngo_collector.discovery.gemini_daily import (  # noqa: E402
    DEFAULT_PRIORITY,
    SOURCE_KEY,
    DiscoveryCostCaps,
    _build_prompt,
    _parse_json_payload,
    _to_parsed_record,
)
from pickngo_collector.discovery.preferential import (  # noqa: E402
    filter_gemini_events_against_existing,
)
from pickngo_collector.enrichment.gemini_client import GeminiModelFailoverClient  # noqa: E402
from pickngo_collector.models import QualityGrade, SourceObservation  # noqa: E402
from pickngo_collector.pipeline import EventPipeline  # noqa: E402
from pickngo_collector.quality import grade_event  # noqa: E402
from pickngo_collector.store.supabase_events import EventStore  # noqa: E402

CHUNK_SIZE = 12
PREFECTURE_ORDER = ("KANAGAWA", "CHIBA", "SAITAMA", "TOKYO")


def _load_dotenv() -> None:
    for path in (ROOT / "services" / "collector" / ".env", ROOT / "supabase" / ".env"):
        if not path.is_file():
            continue
        for line in path.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))


def _empty_areas(store: EventStore) -> list[dict[str, str]]:
    areas = store._request(  # noqa: SLF001
        "GET",
        "/rest/v1/tokyo_areas?select=code,name_ja,prefecture_code&order=prefecture_code&order=code",
        None,
    )
    events = store._request(  # noqa: SLF001
        "GET",
        "/rest/v1/events?select=tokyo_area_en&status=eq.ACTIVE&tokyo_area_en=not.is.null",
        None,
    )
    present: set[str] = set()
    if isinstance(events, list):
        for row in events:
            code = row.get("tokyo_area_en")
            if code:
                present.add(str(code))
    rows: list[dict[str, str]] = []
    if isinstance(areas, list):
        for row in areas:
            code = str(row.get("code") or "")
            if not code or code in present:
                continue
            rows.append(
                {
                    "code": code,
                    "name_ja": str(row.get("name_ja") or code),
                    "prefecture_code": str(row.get("prefecture_code") or "TOKYO"),
                }
            )
    return rows


def _chunked(items: list[dict[str, str]], size: int) -> list[list[dict[str, str]]]:
    return [items[i : i + size] for i in range(0, len(items), size)]


def _batches_by_prefecture(empty: list[dict[str, str]]) -> list[tuple[str, list[dict[str, str]]]]:
    by_pref: dict[str, list[dict[str, str]]] = {p: [] for p in PREFECTURE_ORDER}
    for row in empty:
        pref = row["prefecture_code"]
        by_pref.setdefault(pref, []).append(row)
    out: list[tuple[str, list[dict[str, str]]]] = []
    for pref in list(PREFECTURE_ORDER) + [
        p for p in by_pref if p not in PREFECTURE_ORDER
    ]:
        for chunk in _chunked(by_pref.get(pref, []), CHUNK_SIZE):
            if chunk:
                out.append((pref, chunk))
    return out


def main() -> int:
    _load_dotenv()
    # One-shot Kanto fill: allow enough grounded prompts for empty-area chunks.
    os.environ.setdefault("GEMINI_DISCOVERY_ENABLED", "true")
    os.environ.setdefault("GEMINI_DISCOVERY_USE_GROUNDING", "true")
    os.environ.setdefault("GEMINI_DISCOVERY_MAX_PROMPTS_PER_DAY", "12")
    os.environ.setdefault("GEMINI_DISCOVERY_MAX_GROUNDED_PROMPTS_PER_DAY", "12")
    os.environ.setdefault("GEMINI_DISCOVERY_MAX_EVENTS_PER_RUN", "500")

    store = EventStore()
    if not store.is_configured():
        raise SystemExit("Supabase not configured")
    empty = _empty_areas(store)
    print(f"empty_areas={len(empty)}")
    if not empty:
        print("nothing to fill")
        return 0

    batches = _batches_by_prefecture(empty)
    caps = DiscoveryCostCaps.from_env()
    max_batches = max(1, min(len(batches), caps.max_prompts_per_day))
    if caps.use_grounding:
        max_batches = min(max_batches, max(1, caps.max_grounded_prompts_per_day))
    batches = batches[:max_batches]
    print(f"prompt_batches={len(batches)} grounding={caps.use_grounding}")

    client = GeminiModelFailoverClient(timeout_seconds=120.0)
    if not client.is_configured:
        raise SystemExit("GEMINI_API_KEY is required")

    today = date.today()
    horizon = today + timedelta(days=60)
    all_parsed = []
    notes: list[str] = []

    for i, (pref, rows) in enumerate(batches):
        codes = [r["code"] for r in rows]
        labels = [f"{r['name_ja']} ({r['code']})" for r in rows]
        focus = (
            f"Focus ONLY on {pref} municipalities that currently lack indexed events: "
            + ", ".join(labels)
            + ". Produce at least one real public event per listed municipality when possible. "
            + "tokyo_area_code MUST be one of: "
            + ", ".join(codes)
            + "."
        )
        prompt = _build_prompt(
            today=today,
            horizon_end=horizon,
            focus=focus,
            max_events=max(len(codes) + 8, 24),
        )
        started = time.time()
        call = client.generate_json(prompt, use_google_search=caps.use_grounding)
        elapsed = int(time.time() - started)
        payload = _parse_json_payload(call.text)
        events = payload.get("events") if isinstance(payload, dict) else []
        if not isinstance(events, list):
            print(f"batch {i} {pref}: invalid payload model={call.model} {elapsed}s")
            notes.append(f"batch_{i}_invalid")
            continue
        parsed = [
            _to_parsed_record(e, today=today) for e in events if isinstance(e, dict)
        ]
        parsed = [p for p in parsed if p]
        print(
            f"batch {i} {pref}: targets={len(codes)} parsed={len(parsed)} "
            f"model={call.model} {elapsed}s"
        )
        all_parsed.extend(parsed)

    os.environ["ENABLE_GEMINI_LIVE"] = "false"
    pipeline = EventPipeline(geocoder=None)
    result = pipeline.run_parsed(
        observation=SourceObservation(
            source_key=SOURCE_KEY,
            fetched_at=datetime.now(timezone.utc),
            raw_payload=f"coverage_fill:{len(batches)}",
            adapter_type="ai_assisted",
        ),
        parsed=all_parsed,
        source_priority=DEFAULT_PRIORITY,
    )
    for event in result.canonical_events:
        graded = grade_event(event)
        event.quality_grade = (
            QualityGrade.C
            if graded in {QualityGrade.A, QualityGrade.B, QualityGrade.C}
            else QualityGrade.D
        )

    existing = store.list_events_for_preferential_check(
        start_date=(today - timedelta(days=3)).isoformat(),
        limit=4000,
    )
    kept, skipped = filter_gemini_events_against_existing(
        result.canonical_events, existing
    )
    print(
        f"parsed={len(all_parsed)} canonical={result.canonical} "
        f"keep={len(kept)} skipped_preferential={skipped} quarantined={result.quarantined}"
    )

    rows = store._request(  # noqa: SLF001
        "GET",
        f"/rest/v1/crawl_sources?select=id&source_key=eq.{SOURCE_KEY}&limit=1",
        None,
    )
    if not isinstance(rows, list) or not rows:
        raise SystemExit("gemini crawl source missing")
    source_id = rows[0]["id"]
    upsert = store.upsert_canonical_events(kept, source_id=source_id)
    print(f"upserted={upsert.inserted_or_updated} errors={len(upsert.errors)}")
    if upsert.errors:
        for err in upsert.errors[:10]:
            print(f"  upsert_error: {err}")

    try:
        store.write_crawl_log(
            source_id=source_id,
            status="SUCCESS" if not upsert.errors else "PARTIAL",
            fetched_count=len(all_parsed),
            inserted_count=upsert.inserted_or_updated,
            merged_count=skipped,
            error_message="; ".join(upsert.errors[:5]) if upsert.errors else None,
        )
    except RuntimeError as exc:
        print(f"crawl_log_skip: {exc}")

    out = ROOT / "tmp" / "ingest" / "gemini" / "coverage_fill.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(
        json.dumps(
            {
                "empty_before": [r["code"] for r in empty],
                "batches": [
                    {"prefecture": p, "codes": [r["code"] for r in chunk]}
                    for p, chunk in batches
                ],
                "notes": notes,
                "kept_titles": [e.title_ja for e in kept[:80]],
                "upserted": upsert.inserted_or_updated,
                "errors": upsert.errors,
            },
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )
    print(f"wrote {out}")
    print("Apply centroid backfill SQL after this script.")
    return 0 if not upsert.errors else 1


if __name__ == "__main__":
    raise SystemExit(main())
