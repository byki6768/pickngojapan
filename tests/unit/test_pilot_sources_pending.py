"""Pilot source YAML files after human APPROVED activation (2026-12-06)."""

from __future__ import annotations

from pathlib import Path

import yaml

from pickngo_collector.health import repo_root

PILOT_FILES = (
    "shinjuku_ku.yaml",
    "shibuya_ku.yaml",
    "hachioji_shi.yaml",
)

ALLOWED_FIELDS = {
    "title",
    "start_date",
    "end_date",
    "venue_name",
    "source_url",
    "summary",
}


def _pilot_dir() -> Path:
    return repo_root() / "source_catalog" / "pilot_sources"


def test_three_pilot_yaml_files_exist() -> None:
    for name in PILOT_FILES:
        path = _pilot_dir() / name
        assert path.is_file(), f"Missing pilot file: {path}"


def test_pilots_are_human_approved_and_active() -> None:
    for name in PILOT_FILES:
        data = yaml.safe_load((_pilot_dir() / name).read_text(encoding="utf-8"))
        assert data["permission_status"] == "APPROVED"
        assert data["is_active"] is True
        assert set(data["allowed_fields"]) == ALLOWED_FIELDS
        assert "image_url" not in data["allowed_fields"]
        assert data["crawl_mode"] == "structured_fields"
        assert data["tokyo_area_code"] in {
            "Shinjuku-ku",
            "Shibuya-ku",
            "Hachioji-shi",
        }
        assert data["robots"]["http_status"] == 200
        assert data["terms_and_copyright"], f"{name} missing ToS entries"
        review = data["human_review"]
        assert review["decision"] == "APPROVED"
        assert review["reviewed_by"]
        assert review["reviewed_at"] == "2026-12-06"


def test_source_registry_records_approved_pilots() -> None:
    path = repo_root() / "source_catalog" / "source_registry.yaml"
    data = yaml.safe_load(path.read_text(encoding="utf-8"))
    assert data["cadence"]["rss_atom_light_check"] == "daily"
    assert data["cadence"]["website_full_recheck"] == "every_3_days"
    assert data["supabase"]["project_url"] == "https://tkbgiirndrzozjyhszmg.supabase.co"
    assert len(data["sources"]) == 3
    assert all(ref["permission_status"] == "APPROVED" for ref in data["sources"])
    assert all(ref["is_active"] is True for ref in data["sources"])
    assert len(data["pilot_refs"]) == 3
    assert all(ref["permission_status"] == "APPROVED" for ref in data["pilot_refs"])
