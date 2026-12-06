"""Phase 2 SQL artifact checks (no remote DB)."""

from __future__ import annotations

from pickngo_collector.health import repo_root


def test_events_migration_contains_rpc_and_tables() -> None:
    sql = (
        repo_root()
        / "supabase"
        / "migrations"
        / "202612060002_phase2_events_and_rpc.sql"
    ).read_text(encoding="utf-8")
    assert "CREATE TABLE IF NOT EXISTS public.events" in sql
    assert "CREATE TABLE IF NOT EXISTS public.event_sources" in sql
    assert "get_events_within_radius" in sql
    assert "p_radius_meters DOUBLE PRECISION DEFAULT 10000.0" in sql
    assert "CREATE TABLE IF NOT EXISTS public.app_users" in sql


def test_pg_cron_migration_schedules_three_jobs() -> None:
    sql = (
        repo_root()
        / "supabase"
        / "migrations"
        / "202612060003_phase2_pg_cron_lifecycle.sql"
    ).read_text(encoding="utf-8")
    assert "cleanup-expired-events-3days" in sql
    assert "cleanup-guest-data-72hours" in sql
    assert "cleanup-old-crawl-logs" in sql
