"""Apply human APPROVED decision to Tokyo-49 RSS catalog files.

Run only after explicit human approval in chat.
"""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RSS_DIR = ROOT / "source_catalog" / "rss_sources"
REGISTRY = ROOT / "source_catalog" / "source_registry.yaml"
SEED = ROOT / "supabase" / "seed" / "03_tokyo49_rss_crawl_sources.sql"
ACTIVATION = ROOT / "docs" / "path_b_tokyo49_rss_activation.md"


def approve_yamls() -> int:
    count = 0
    for path in sorted(RSS_DIR.glob("*.yaml")):
        text = path.read_text(encoding="utf-8")
        if "permission_status: PENDING" not in text:
            continue
        text = text.replace("permission_status: PENDING", "permission_status: APPROVED", 1)
        text = text.replace("is_active: false", "is_active: true", 1)
        text = text.replace("# PENDING —", "# APPROVED —", 1)
        text = text.replace(
            "# Agents must not set APPROVED. Human review required.\n",
            "# Human APPROVED 2026-12-07 (Cursor chat: 모두 승인합니다).\n",
            1,
        )
        if "human_review:" not in text:
            text = (
                text.rstrip()
                + "\n\nhuman_review:\n"
                + '  reviewed_by: project_owner\n'
                + '  reviewed_at: "2026-12-07"\n'
                + "  decision: APPROVED\n"
                + "  notes: |\n"
                + "    Human approved Google News 49 + PR TIMES in Cursor chat.\n"
                + "    crawl_mode=discovery_rss; no image mirroring.\n"
            )
        path.write_text(text if text.endswith("\n") else text + "\n", encoding="utf-8")
        count += 1
    return count


def approve_registry() -> None:
    text = REGISTRY.read_text(encoding="utf-8")
    text = re.sub(
        r"(path: rss_sources/[^\n]+\n\s+tokyo_area_code: [^\n]+\n\s+)"
        r"permission_status: PENDING\n\s+is_active: false",
        r"\1permission_status: APPROVED\n    is_active: true",
        text,
    )
    text = re.sub(
        r"(path: rss_sources/prtimes_official_rss.yaml\n\s+tokyo_area_code: null\n\s+)"
        r"permission_status: PENDING\n\s+is_active: false",
        r"\1permission_status: APPROVED\n    is_active: true",
        text,
    )
    text = text.replace(
        "# PENDING RSS (Phase 2). Not active until human APPROVED.",
        "# APPROVED RSS (Phase 2). Human approved 2026-12-07.",
    )
    text = text.replace("rss_pending_count: 50", "rss_approved_count: 50")
    REGISTRY.write_text(text, encoding="utf-8")


def rewrite_seed_header() -> None:
    if not SEED.is_file():
        return
    text = SEED.read_text(encoding="utf-8")
    text = text.replace(
        "-- PENDING Phase 2 Tokyo-49 RSS crawl sources",
        "-- APPROVED Phase 2 Tokyo-49 RSS crawl sources (human 2026-12-07)",
        1,
    )
    # Keep INSERT values as-is historically; live DB is updated via SQL activation.
    SEED.write_text(text, encoding="utf-8")


def write_activation_doc() -> None:
    ACTIVATION.write_text(
        """# Path B — Tokyo 49 RSS activation (human gate)

## Status: APPROVED (2026-12-07)

Project owner approved in Cursor chat: **모두 승인합니다 (Google News 49 + PR TIMES)**.

| Channel | Count | `permission_status` | `is_active` |
| :--- | ---: | :--- | :--- |
| Google News JP search RSS | 49 | APPROVED | true |
| PR TIMES official RDF | 1 | APPROVED | true |

### allowed_fields

`title`, `start_date`, `end_date`, `venue_name`, `source_url`, `summary`

- **Excluded:** `image_url` (S-009)
- **reviewed_by:** `project_owner`

## Artifacts

- `source_catalog/rss_sources/*.yaml`
- `source_catalog/source_registry.yaml`
- Live `crawl_sources` rows flipped APPROVED + active

## Run

```powershell
cd services/collector
.\\venv\\Scripts\\python.exe scripts\\run_area_ingest.py `
  --source-id-map ..\\..\\tmp\\source_id_map.json `
  --json-out-dir ..\\..\\tmp\\ingest `
  --sql-out-dir ..\\..\\tmp\\ingest
```
""",
        encoding="utf-8",
    )


def main() -> int:
    n = approve_yamls()
    approve_registry()
    rewrite_seed_header()
    write_activation_doc()
    print(f"approved_yaml={n}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
