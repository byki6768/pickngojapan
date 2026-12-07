"""Phase 2: Tokyo-49 RSS catalog invariants after human approval + robots gate."""

from __future__ import annotations

import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MUNICIPALITIES = ROOT / "source_catalog" / "municipalities.csv"
RSS_DIR = ROOT / "source_catalog" / "rss_sources"
REGISTRY = ROOT / "source_catalog" / "source_registry.yaml"


def test_tokyo_slice_still_49_within_kanto_catalog() -> None:
    rows = list(csv.DictReader(MUNICIPALITIES.open(encoding="utf-8")))
    tokyo = [r for r in rows if r.get("prefecture_code", "TOKYO") == "TOKYO"]
    assert len(rows) == 145
    assert len(tokyo) == 49



def test_google_news_restricted_for_robots() -> None:
    yamls = sorted(RSS_DIR.glob("google_news_*.yaml"))
    assert len(yamls) == 49
    for path in yamls:
        text = path.read_text(encoding="utf-8")
        assert "permission_status: RESTRICTED" in text
        assert "is_active: false" in text


def test_prtimes_remains_approved() -> None:
    text = (RSS_DIR / "prtimes_official_rss.yaml").read_text(encoding="utf-8")
    assert "permission_status: APPROVED" in text
    assert "is_active: true" in text
    registry = REGISTRY.read_text(encoding="utf-8")
    assert "prtimes_official_rss" in registry
