"""Kanto-4 municipalities catalog invariants (ADR-009)."""

from __future__ import annotations

import csv
from pathlib import Path

from pickngo_collector.health import (
    EXPECTED_CITY_COUNT,
    EXPECTED_PICKER_VISIBLE_COUNTS,
    EXPECTED_PREFECTURE_COUNTS,
    EXPECTED_TOKYO_AREA_COUNT,
    EXPECTED_WARD_COUNT,
    municipalities_csv_path,
)

# Greater Tokyo / Kanto-4 mainland bounding box (approx.).
LAT_MIN, LAT_MAX = 34.90, 36.40
LNG_MIN, LNG_MAX = 138.70, 140.95

REQUIRED_COLUMNS = {
    "code",
    "area_type",
    "name_ja",
    "name_en",
    "name_ko",
    "latitude",
    "longitude",
    "prefecture_code",
    "population",
    "picker_visible",
}


def _load_rows() -> list[dict[str, str]]:
    path = municipalities_csv_path()
    assert path.is_file(), f"Missing municipalities catalog: {path}"
    with path.open(encoding="utf-8", newline="") as handle:
        reader = csv.DictReader(handle)
        assert reader.fieldnames is not None
        assert REQUIRED_COLUMNS.issubset(set(reader.fieldnames))
        return list(reader)


def test_catalog_has_exactly_145_unique_codes() -> None:
    rows = _load_rows()
    codes = [row["code"] for row in rows]
    assert len(codes) == EXPECTED_TOKYO_AREA_COUNT
    assert len(set(codes)) == EXPECTED_TOKYO_AREA_COUNT


def test_catalog_split_is_23_wards_and_122_cities() -> None:
    rows = _load_rows()
    wards = [r for r in rows if r["area_type"] == "ward"]
    cities = [r for r in rows if r["area_type"] == "city"]
    assert len(wards) == EXPECTED_WARD_COUNT
    assert len(cities) == EXPECTED_CITY_COUNT
    assert all(r["code"].endswith("-ku") for r in wards)
    assert all(r["code"].endswith("-shi") for r in cities)
    assert all(r["prefecture_code"] == "TOKYO" for r in wards)


def test_prefecture_and_picker_visible_counts() -> None:
    rows = _load_rows()
    by_pref: dict[str, int] = {}
    visible: dict[str, int] = {}
    for row in rows:
        pref = row["prefecture_code"]
        by_pref[pref] = by_pref.get(pref, 0) + 1
        if row["picker_visible"].strip().lower() == "true":
            visible[pref] = visible.get(pref, 0) + 1
    assert by_pref == EXPECTED_PREFECTURE_COUNTS
    assert visible == EXPECTED_PICKER_VISIBLE_COUNTS


def test_pilot_area_codes_exist() -> None:
    codes = {row["code"] for row in _load_rows()}
    assert {
        "Shinjuku-ku",
        "Shibuya-ku",
        "Hachioji-shi",
        "Yokohama-shi",
        "Chiba-shi",
        "Saitama-shi",
    }.issubset(codes)


def test_coordinates_within_kanto_bbox() -> None:
    for row in _load_rows():
        lat = float(row["latitude"])
        lng = float(row["longitude"])
        assert LAT_MIN <= lat <= LAT_MAX, f"{row['code']} lat out of range: {lat}"
        assert LNG_MIN <= lng <= LNG_MAX, f"{row['code']} lng out of range: {lng}"


def test_multilingual_names_are_non_empty() -> None:
    for row in _load_rows():
        assert row["name_ja"].strip()
        assert row["name_en"].strip()
        assert row["name_ko"].strip()


def test_repo_root_path_resolution() -> None:
    path = municipalities_csv_path()
    assert path.name == "municipalities.csv"
    assert path.parent.name == "source_catalog"
    assert Path(path).is_file()
