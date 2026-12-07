"""Bootstrap health-check tests (no network)."""

from __future__ import annotations

from pickngo_collector.compliance import RobotsComplianceChecker
from pickngo_collector.deduplicator import EventDeduplicator
from pickngo_collector.health import (
    DEFAULT_LOCALE,
    DEFAULT_SEARCH_RADIUS_METERS,
    EVENT_RETENTION_GRACE_DAYS,
    EXPECTED_CITY_COUNT,
    EXPECTED_TOKYO_AREA_COUNT,
    EXPECTED_WARD_COUNT,
    GUEST_EXPIRY_HOURS,
    INITIAL_LOAD_DAYS,
    MAX_ROUTE_CANDIDATES,
    SUPPORTED_LOCALES,
    count_areas_by_type,
    health_snapshot,
    load_municipality_codes,
)


def test_service_area_catalog_has_exactly_145_codes() -> None:
    codes = load_municipality_codes()
    assert len(codes) == EXPECTED_TOKYO_AREA_COUNT
    assert len(set(codes)) == EXPECTED_TOKYO_AREA_COUNT


def test_service_area_types_match_23_wards_and_122_cities() -> None:
    counts = count_areas_by_type()
    assert counts["ward"] == EXPECTED_WARD_COUNT
    assert counts["city"] == EXPECTED_CITY_COUNT


def test_domain_invariants_in_health_snapshot() -> None:
    snapshot = health_snapshot()
    assert snapshot["status"] == "ok"
    assert snapshot["tokyo_area_count"] == EXPECTED_TOKYO_AREA_COUNT
    assert snapshot["search_radius_meters"] == DEFAULT_SEARCH_RADIUS_METERS
    assert snapshot["guest_expiry_hours"] == GUEST_EXPIRY_HOURS
    assert snapshot["event_retention_grace_days"] == EVENT_RETENTION_GRACE_DAYS
    assert snapshot["initial_load_days"] == INITIAL_LOAD_DAYS
    assert snapshot["max_route_candidates"] == MAX_ROUTE_CANDIDATES
    assert snapshot["default_locale"] == DEFAULT_LOCALE
    assert snapshot["supported_locales"] == list(SUPPORTED_LOCALES)


def test_compliance_and_deduplicator_stubs_are_importable() -> None:
    assert RobotsComplianceChecker().is_bootstrap_ready() is True
    assert EventDeduplicator().is_bootstrap_ready() is True
