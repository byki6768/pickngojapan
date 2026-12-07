"""Materialize robots-allowed Open Data CSV candidates into crawl manifests + SQL.

Human request 2026-12-07: discover alternate channels and store.
Open Data (CC BY / municipal catalogs) is activated APPROVED when robots allow.
Yahoo remains RESTRICTED (ToS). Google News remains RESTRICTED (robots).
"""

from __future__ import annotations

import json
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[3]
CANDIDATES = ROOT / "source_catalog" / "discovery" / "candidates.yaml"
OUT_DIR = ROOT / "source_catalog" / "opendata_sources"
YAHOO_DIR = ROOT / "source_catalog" / "yahoo_sources"
SEED = ROOT / "supabase" / "seed" / "04_opendata_crawl_sources.sql"

ALLOWED_FIELDS = [
    "title",
    "start_date",
    "end_date",
    "venue_name",
    "source_url",
    "summary",
]

# Only activate CSV resources that look like event listings (not surveys/reports).
EVENT_HINTS = (
    "イベント一覧",
    "イベント情報",
    "開催イベント",
    "event.csv",
    "_event.csv",
    "/event.",
    "130001_event",
    "festival",
    "フェスティバル",
)


def _is_event_listing(item: dict) -> bool:
    blob = " ".join(
        [
            str(item.get("title") or ""),
            str(item.get("target_url") or ""),
            str((item.get("extra") or {}).get("package_name") or ""),
        ]
    ).lower()
    # Keep ASCII/URL checks case-insensitive; Japanese matches stay literal via original.
    original = " ".join(
        [
            str(item.get("title") or ""),
            str(item.get("target_url") or ""),
            str((item.get("extra") or {}).get("package_name") or ""),
        ]
    )
    for hint in EVENT_HINTS:
        if hint.lower() in blob or hint in original:
            return True
    return False


def main() -> int:
    if not CANDIDATES.is_file():
        raise SystemExit(f"Missing {CANDIDATES}; run run_channel_discovery.py first")
    data = yaml.safe_load(CANDIDATES.read_text(encoding="utf-8")) or {}
    candidates = data.get("candidates") or []
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    YAHOO_DIR.mkdir(parents=True, exist_ok=True)

    # Replace previous activation slice so non-event CSVs do not linger.
    for stale in OUT_DIR.glob("*.yaml"):
        stale.unlink()

    sql_rows: list[str] = []
    opendata_count = 0
    yahoo_count = 0
    seen_urls: set[str] = set()

    for item in candidates:
        channel = item.get("channel")
        source_key = item.get("source_key")
        if not source_key:
            continue
        if channel == "yahoo_rss":
            yahoo_count += 1
            path = YAHOO_DIR / f"{source_key}.yaml"
            path.write_text(
                _yaml_body(item, status="RESTRICTED", active=False, priority=50),
                encoding="utf-8",
            )
            continue

        if channel != "tokyo_opendata":
            continue
        if item.get("adapter_type") != "open_data_csv":
            continue
        if not item.get("robots_allowed"):
            continue
        # Prefer CSV only for first activation slice
        fmt = ((item.get("extra") or {}).get("format") or "CSV").upper()
        if fmt not in {"CSV", ""} and not str(item.get("target_url", "")).lower().endswith(
            ".csv"
        ):
            continue
        if not _is_event_listing(item):
            continue
        url = str(item.get("target_url") or "").strip()
        if not url or url in seen_urls:
            continue
        seen_urls.add(url)

        opendata_count += 1
        path = OUT_DIR / f"{source_key}.yaml"
        path.write_text(
            _yaml_body(item, status="APPROVED", active=True, priority=95),
            encoding="utf-8",
        )
        area = item.get("tokyo_area_code")
        area_sql = "NULL" if not area else f"'{area}'"
        url = str(item["target_url"]).replace("'", "''")
        name = str(item.get("title") or source_key).replace("'", "''")
        fields = json.dumps(ALLOWED_FIELDS, ensure_ascii=False)
        sql_rows.append(
            "(\n"
            f"  '{source_key}',\n"
            f"  '{name}',\n"
            f"  'open_data_csv',\n"
            f"  '{url}',\n"
            f"  95,\n"
            f"  'APPROVED',\n"
            f"  '{fields}'::jsonb,\n"
            f"  TRUE,\n"
            f"  72,\n"
            f"  {area_sql},\n"
            f"  'Human-requested alternate-channel ingest 2026-12-07. Open Data CSV.'\n"
            f")"
        )

    seed = f"""-- Alternate channel Open Data CSV sources (robots-allowed).
INSERT INTO public.crawl_sources (
  source_key, name, adapter_type, target_url, priority, permission_status,
  allowed_fields, is_active, crawl_interval_hours, tokyo_area_code, notes
) VALUES
{',\n'.join(sql_rows)}
ON CONFLICT (source_key) DO UPDATE SET
  name = EXCLUDED.name,
  adapter_type = EXCLUDED.adapter_type,
  target_url = EXCLUDED.target_url,
  priority = EXCLUDED.priority,
  permission_status = EXCLUDED.permission_status,
  allowed_fields = EXCLUDED.allowed_fields,
  is_active = EXCLUDED.is_active,
  crawl_interval_hours = EXCLUDED.crawl_interval_hours,
  tokyo_area_code = EXCLUDED.tokyo_area_code,
  notes = EXCLUDED.notes,
  updated_at = NOW();
"""
    SEED.write_text(seed, encoding="utf-8")
    print(f"opendata_yaml={opendata_count} yahoo_restricted_yaml={yahoo_count}")
    print(f"wrote {SEED}")
    return 0


def _yaml_body(item: dict, *, status: str, active: bool, priority: int) -> str:
    area = item.get("tokyo_area_code")
    area_line = "null" if not area else str(area)
    return f"""# Alternate channel materialization (2026-12-07)
source_key: {item['source_key']}
name: {json.dumps(item.get('title') or item['source_key'], ensure_ascii=False)}
tokyo_area_code: {area_line}
publisher: {json.dumps(item.get('publisher') or '', ensure_ascii=False)}
adapter_type: {item.get('adapter_type')}
target_url: {json.dumps(item.get('target_url'), ensure_ascii=False)}
priority: {priority}
permission_status: {status}
is_active: {'true' if active else 'false'}
crawl_interval_hours: 72
allowed_fields:
  - title
  - start_date
  - end_date
  - venue_name
  - source_url
  - summary
robots_allowed: {str(bool(item.get('robots_allowed'))).lower()}
tos_risk: {json.dumps(item.get('tos_risk') or '', ensure_ascii=False)}
notes: |
  channel={item.get('channel')}
  robots_reason={item.get('robots_reason')}
"""


if __name__ == "__main__":
    raise SystemExit(main())
