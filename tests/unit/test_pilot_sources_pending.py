"""Phase 0: pilot source YAML files must remain PENDING and inactive."""

from __future__ import annotations

from pathlib import Path

import yaml

from pickngo_collector.health import repo_root

PILOT_FILES = (
    "shinjuku_ku.yaml",
    "shibuya_ku.yaml",
    "hachioji_shi.yaml",
)


def _pilot_dir() -> Path:
    return repo_root() / "source_catalog" / "pilot_sources"


def test_three_pilot_yaml_files_exist() -> None:
    for name in PILOT_FILES:
        path = _pilot_dir() / name
        assert path.is_file(), f"Missing pilot file: {path}"


def test_pilots_are_pending_and_inactive() -> None:
    for name in PILOT_FILES:
        data = yaml.safe_load((_pilot_dir() / name).read_text(encoding="utf-8"))
        assert data["permission_status"] == "PENDING"
        assert data["is_active"] is False
        assert data["allowed_fields"] == []
        assert data["tokyo_area_code"] in {
            "Shinjuku-ku",
            "Shibuya-ku",
            "Hachioji-shi",
        }
        assert data["robots"]["http_status"] == 200
        assert data["terms_and_copyright"], f"{name} missing ToS entries"
        assert data["unanswered_legal_questions"], f"{name} missing legal questions"
        assert data["human_review"]["decision"] is None


def test_source_registry_records_cadence_and_supabase_url() -> None:
    path = repo_root() / "source_catalog" / "source_registry.yaml"
    data = yaml.safe_load(path.read_text(encoding="utf-8"))
    assert data["cadence"]["rss_atom_light_check"] == "daily"
    assert data["cadence"]["website_full_recheck"] == "every_3_days"
    assert data["supabase"]["project_url"] == "https://tkbgiirndrzozjyhszmg.supabase.co"
    assert data["sources"] == []
    assert len(data["pilot_refs"]) == 3
    assert all(ref["permission_status"] == "PENDING" for ref in data["pilot_refs"])
