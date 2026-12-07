"""Baseline health helpers used by bootstrap tests."""

from __future__ import annotations

import csv
from pathlib import Path

# ADR-009: Kanto-4 service areas (legacy constant name kept for imports).
EXPECTED_TOKYO_AREA_COUNT = 145
EXPECTED_WARD_COUNT = 23
EXPECTED_CITY_COUNT = 122
EXPECTED_PREFECTURE_COUNTS = {
    "TOKYO": 49,
    "KANAGAWA": 19,
    "CHIBA": 37,
    "SAITAMA": 40,
}
EXPECTED_PICKER_VISIBLE_COUNTS = {
    "TOKYO": 49,
    "KANAGAWA": 15,
    "CHIBA": 17,
    "SAITAMA": 21,
}
DEFAULT_SEARCH_RADIUS_METERS = 10000.0
GUEST_EXPIRY_HOURS = 72
EVENT_RETENTION_GRACE_DAYS = 3
INITIAL_LOAD_DAYS = 60
MAX_ROUTE_CANDIDATES = 5
DEFAULT_LOCALE = "ja"
SUPPORTED_LOCALES = ("ja", "en", "ko")


def repo_root() -> Path:
    """Return the monorepo root (services/collector/src/pickngo_collector -> ../../../../)."""
    return Path(__file__).resolve().parents[4]


def municipalities_csv_path() -> Path:
    return repo_root() / "source_catalog" / "municipalities.csv"


def load_municipality_codes(csv_path: Path | None = None) -> list[str]:
    path = csv_path or municipalities_csv_path()
    with path.open(encoding="utf-8", newline="") as handle:
        reader = csv.DictReader(handle)
        return [row["code"] for row in reader]


def count_areas_by_type(csv_path: Path | None = None) -> dict[str, int]:
    path = csv_path or municipalities_csv_path()
    counts = {"ward": 0, "city": 0}
    with path.open(encoding="utf-8", newline="") as handle:
        reader = csv.DictReader(handle)
        for row in reader:
            area_type = row["area_type"]
            if area_type not in counts:
                raise ValueError(f"Unexpected area_type: {area_type}")
            counts[area_type] += 1
    return counts


def health_snapshot() -> dict[str, object]:
    """Return a deterministic bootstrap health snapshot (no network)."""
    codes = load_municipality_codes()
    by_type = count_areas_by_type()
    return {
        "status": "ok",
        "collector_version": "0.1.0",
        "tokyo_area_count": len(codes),
        "ward_count": by_type["ward"],
        "city_count": by_type["city"],
        "search_radius_meters": DEFAULT_SEARCH_RADIUS_METERS,
        "guest_expiry_hours": GUEST_EXPIRY_HOURS,
        "event_retention_grace_days": EVENT_RETENTION_GRACE_DAYS,
        "initial_load_days": INITIAL_LOAD_DAYS,
        "max_route_candidates": MAX_ROUTE_CANDIDATES,
        "default_locale": DEFAULT_LOCALE,
        "supported_locales": list(SUPPORTED_LOCALES),
    }
