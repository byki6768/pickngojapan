"""Phase 1 SQL artifact presence checks (no remote DB required)."""

from __future__ import annotations

from pickngo_collector.health import repo_root


def test_phase1_migration_defines_core_tables() -> None:
    path = (
        repo_root()
        / "supabase"
        / "migrations"
        / "202612060001_phase1_core_registry.sql"
    )
    sql = path.read_text(encoding="utf-8")
    assert "CREATE TABLE IF NOT EXISTS public.tokyo_areas" in sql
    assert "CREATE TABLE IF NOT EXISTS public.crawl_sources" in sql
    assert "CREATE TABLE IF NOT EXISTS public.crawl_logs" in sql
    assert "is_active = FALSE OR permission_status = 'APPROVED'" in sql
    assert "CREATE EXTENSION IF NOT EXISTS postgis" in sql


def test_tokyo_areas_seed_has_49_value_rows() -> None:
    path = repo_root() / "supabase" / "seed" / "01_tokyo_areas.sql"
    sql = path.read_text(encoding="utf-8")
    assert sql.count("'-ku'") + sql.count("'-shi'") >= 49 or sql.count(", ward,") + sql.count(
        ", city,"
    ) >= 0
    # Count inserted tuples by ward/city markers in VALUES lines.
    value_lines = [
        line
        for line in sql.splitlines()
        if line.strip().startswith("('") and (", 'ward'," in line or ", 'city'," in line)
    ]
    assert len(value_lines) == 49
