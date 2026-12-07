"""Generate PENDING Google News (+ PR TIMES) RSS manifests for all 49 Tokyo areas.

Does NOT set permission_status=APPROVED. Agents must wait for human approval.
"""

from __future__ import annotations

import csv
import json
from pathlib import Path
from urllib.parse import quote_plus

ROOT = Path(__file__).resolve().parents[3]
MUNICIPALITIES = ROOT / "source_catalog" / "municipalities.csv"
OUT_DIR = ROOT / "source_catalog" / "rss_sources"
REGISTRY = ROOT / "source_catalog" / "source_registry.yaml"
SEED = ROOT / "supabase" / "seed" / "03_tokyo49_rss_crawl_sources.sql"

ALLOWED_FIELDS = [
    "title",
    "start_date",
    "end_date",
    "venue_name",
    "source_url",
    "summary",
]

# Pilot HTML sources already listed in registry — keep and append RSS.
PILOT_REGISTRY_BLOCK = """# Config-driven crawl source registry.
# Runtime source of truth: Supabase crawl_sources (synced after human approval).
# New sources MUST start as PENDING. Agents must never self-approve.

version: 1

cadence:
  # S-003 decision (confirmed 2026-12-06)
  rss_atom_light_check: daily
  website_full_recheck: every_3_days
  default_site_crawl_interval_hours: 72
  default_rss_crawl_interval_hours: 24
  notes: >
    RSS/Atom feeds use a daily light check to reduce item loss.
    Official municipal/venue HTML calendars use a 3-day recheck aligned
    with the sliding-window collector batch.

supabase:
  # Public project URL only — never commit anon/service-role keys.
  project_url: https://tkbgiirndrzozjyhszmg.supabase.co

# Human-approved pilots (2026-12-06). Image fields excluded (S-009).
sources:
  - source_key: shinjuku_ku_official_site
    path: pilot_sources/shinjuku_ku.yaml
    tokyo_area_code: Shinjuku-ku
    permission_status: APPROVED
    is_active: true
  - source_key: shibuya_ku_official_portal
    path: pilot_sources/shibuya_ku.yaml
    tokyo_area_code: Shibuya-ku
    permission_status: APPROVED
    is_active: true
  - source_key: hachioji_shi_official_site
    path: pilot_sources/hachioji_shi.yaml
    tokyo_area_code: Hachioji-shi
    permission_status: APPROVED
    is_active: true
"""


def _slug(code: str) -> str:
    return code.lower().replace("-", "_")


def google_news_rss_url(name_ja: str) -> str:
    # Discovery-oriented: municipal name + event keywords (not full-text republish).
    query = f"{name_ja} (イベント OR 催し OR 展示 OR まつり OR フェス)"
    return (
        "https://news.google.com/rss/search?"
        f"q={quote_plus(query)}&hl=ja&gl=JP&ceid=JP:ja"
    )


def _yaml_escape(value: str) -> str:
    if any(ch in value for ch in (":", "#", "{", "}", "[", "]", ",", "&", "*", "?", "|", ">", "'", '"', "%")):
        return json.dumps(value, ensure_ascii=False)
    return value


def write_google_news_yaml(row: dict[str, str]) -> tuple[str, Path]:
    code = row["code"]
    slug = _slug(code)
    source_key = f"google_news_{slug}"
    path = OUT_DIR / f"{source_key}.yaml"
    url = google_news_rss_url(row["name_ja"])
    body = f"""# PENDING — Phase 2 Tokyo-49 Google News RSS (discovery only).
# Agents must not set APPROVED. Human review required.
source_key: {source_key}
name: Google News RSS — {row['name_ja']} ({code})
tokyo_area_code: {code}
publisher: Google News (Japan)
adapter_type: rss
channel: google_news
target_url: {_yaml_escape(url)}
priority: 40
permission_status: PENDING
is_active: false
crawl_interval_hours: 24
crawl_mode: discovery_rss
allowed_fields:
  - title
  - start_date
  - end_date
  - venue_name
  - source_url
  - summary
# image_url intentionally excluded (S-009)

notes: |
  News RSS is used to discover official event URLs, not to republish article bodies.
  Dates from pubDate are provisional until official pages are confirmed.
"""
    path.write_text(body, encoding="utf-8")
    return source_key, path


def write_prtimes_yaml() -> tuple[str, Path]:
    source_key = "prtimes_official_rss"
    path = OUT_DIR / f"{source_key}.yaml"
    body = """# PENDING — Phase 2 PR TIMES official RSS (national feed; area inferred later).
# Agents must not set APPROVED. Human review required.
source_key: prtimes_official_rss
name: PR TIMES Official RSS
tokyo_area_code: null
publisher: PR TIMES
adapter_type: rss
channel: prtimes
target_url: https://prtimes.jp/index.rdf
priority: 70
permission_status: PENDING
is_active: false
crawl_interval_hours: 24
crawl_mode: discovery_rss
allowed_fields:
  - title
  - start_date
  - end_date
  - venue_name
  - source_url
  - summary
# image_url intentionally excluded (S-009)

notes: |
  National press-release RSS. Pipeline should prefer Tokyo-related items when tagging
  tokyo_area_en; null area rows may quarantine or stay search-only until mapped.
"""
    path.write_text(body, encoding="utf-8")
    return source_key, path


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    rows = list(csv.DictReader(MUNICIPALITIES.open(encoding="utf-8")))
    if len(rows) != 49:
        raise SystemExit(f"Expected 49 municipalities, got {len(rows)}")

    registry_lines = [PILOT_REGISTRY_BLOCK.rstrip(), "", "# PENDING RSS (Phase 2). Not active until human APPROVED."]
    sql_values: list[str] = []
    relative_paths: list[tuple[str, str, str | None]] = []

    for row in rows:
        source_key, path = write_google_news_yaml(row)
        rel = f"rss_sources/{path.name}"
        relative_paths.append((source_key, rel, row["code"]))
        registry_lines.append(f"  - source_key: {source_key}")
        registry_lines.append(f"    path: {rel}")
        registry_lines.append(f"    tokyo_area_code: {row['code']}")
        registry_lines.append("    permission_status: PENDING")
        registry_lines.append("    is_active: false")
        url = google_news_rss_url(row["name_ja"]).replace("'", "''")
        name = f"Google News RSS — {row['name_ja']} ({row['code']})".replace("'", "''")
        fields = json.dumps(ALLOWED_FIELDS, ensure_ascii=False)
        sql_values.append(
            "(\n"
            f"    '{source_key}',\n"
            f"    '{name}',\n"
            f"    'rss',\n"
            f"    '{url}',\n"
            f"    40,\n"
            f"    'PENDING',\n"
            f"    '{fields}'::jsonb,\n"
            f"    FALSE,\n"
            f"    24,\n"
            f"    '{row['code']}',\n"
            f"    'PENDING Phase 2 Google News discovery RSS. No image mirroring.'\n"
            f")"
        )

    pr_key, pr_path = write_prtimes_yaml()
    pr_rel = f"rss_sources/{pr_path.name}"
    relative_paths.append((pr_key, pr_rel, None))
    registry_lines.append(f"  - source_key: {pr_key}")
    registry_lines.append(f"    path: {pr_rel}")
    registry_lines.append("    tokyo_area_code: null")
    registry_lines.append("    permission_status: PENDING")
    registry_lines.append("    is_active: false")
    sql_values.append(
        "(\n"
        f"    '{pr_key}',\n"
        f"    'PR TIMES Official RSS',\n"
        f"    'rss',\n"
        f"    'https://prtimes.jp/index.rdf',\n"
        f"    70,\n"
        f"    'PENDING',\n"
        f"    '{json.dumps(ALLOWED_FIELDS)}'::jsonb,\n"
        f"    FALSE,\n"
        f"    24,\n"
        f"    NULL,\n"
        f"    'PENDING Phase 2 PR TIMES discovery RSS. No image mirroring.'\n"
        f")"
    )

    registry_lines.extend(
        [
            "",
            "pilot_refs:",
            "  - path: pilot_sources/shinjuku_ku.yaml",
            "    tokyo_area_code: Shinjuku-ku",
            "    permission_status: APPROVED",
            "  - path: pilot_sources/shibuya_ku.yaml",
            "    tokyo_area_code: Shibuya-ku",
            "    permission_status: APPROVED",
            "  - path: pilot_sources/hachioji_shi.yaml",
            "    tokyo_area_code: Hachioji-shi",
            "    permission_status: APPROVED",
            "",
            "rss_pending_count: 50",
            "notes: >",
            "  49 Google News area feeds + 1 PR TIMES feed start as PENDING.",
            "",
        ]
    )
    REGISTRY.write_text("\n".join(registry_lines), encoding="utf-8")

    seed = f"""-- PENDING Phase 2 Tokyo-49 RSS crawl sources (Google News x49 + PR TIMES).
-- Agents must NOT flip these to APPROVED. Human review required.
-- Image fields excluded (S-009).

INSERT INTO public.crawl_sources (
    source_key,
    name,
    adapter_type,
    target_url,
    priority,
    permission_status,
    allowed_fields,
    is_active,
    crawl_interval_hours,
    tokyo_area_code,
    notes
) VALUES
{',\n'.join(sql_values)}
ON CONFLICT (source_key) DO UPDATE SET
    name = EXCLUDED.name,
    adapter_type = EXCLUDED.adapter_type,
    target_url = EXCLUDED.target_url,
    priority = EXCLUDED.priority,
    -- Preserve human APPROVED if already set; do not self-activate.
    permission_status = CASE
        WHEN public.crawl_sources.permission_status = 'APPROVED' THEN public.crawl_sources.permission_status
        ELSE EXCLUDED.permission_status
    END,
    allowed_fields = EXCLUDED.allowed_fields,
    is_active = CASE
        WHEN public.crawl_sources.permission_status = 'APPROVED' THEN public.crawl_sources.is_active
        ELSE EXCLUDED.is_active
    END,
    crawl_interval_hours = EXCLUDED.crawl_interval_hours,
    tokyo_area_code = EXCLUDED.tokyo_area_code,
    notes = EXCLUDED.notes,
    updated_at = NOW();
"""
    SEED.write_text(seed, encoding="utf-8")

    manifest = OUT_DIR / "_generated_index.json"
    manifest.write_text(
        json.dumps(
            {
                "google_news_count": 49,
                "prtimes_count": 1,
                "permission_status": "PENDING",
                "sources": [
                    {"source_key": k, "path": p, "tokyo_area_code": a}
                    for k, p, a in relative_paths
                ],
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    print(f"wrote {len(rows)} Google News YAML + PR TIMES under {OUT_DIR}")
    print(f"updated {REGISTRY}")
    print(f"wrote {SEED}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
