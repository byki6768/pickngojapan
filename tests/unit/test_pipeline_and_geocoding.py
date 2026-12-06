"""Phase 2 pipeline / GSI / Gemini-boundary tests (offline fixtures)."""

from __future__ import annotations

import json
from datetime import date
from pathlib import Path

from pickngo_collector.connectors import ConnectorConfig, RssConnector
from pickngo_collector.enrichment import GeminiEnrichmentBoundary
from pickngo_collector.geocoding import GsiGeocoder
from pickngo_collector.health import repo_root
from pickngo_collector.models import EventCandidate, QualityGrade
from pickngo_collector.pipeline import EventPipeline
from pickngo_collector.quality import grade_event


def _fixture(*parts: str) -> Path:
    return repo_root().joinpath("tests", "fixtures", *parts)


def test_gsi_parser_accepts_tokyo_bbox_coordinates() -> None:
    payload = json.loads(_fixture("gsi", "address_search_shibuya.json").read_text(encoding="utf-8"))
    result = GsiGeocoder().parse_response("東京都渋谷区", payload)
    assert result is not None
    assert result.latitude == 35.6636
    assert result.longitude == 139.6977


def test_gsi_parser_rejects_outside_bbox() -> None:
    payload = [
        {
            "geometry": {"coordinates": [135.0, 34.0], "type": "Point"},
            "properties": {"title": "outside"},
        }
    ]
    assert GsiGeocoder().parse_response("somewhere", payload) is None


def test_gemini_boundary_offline_enrichment_sets_participatory() -> None:
    candidate = EventCandidate(
        source_key="x",
        adapter_type="rss",
        title_ja="参加型ワークショップ",
        source_url="https://example.com/a",
        start_date=date(2026, 12, 20),
        end_date=date(2026, 12, 20),
    )
    enricher = GeminiEnrichmentBoundary()
    classification = enricher.enrich_offline(candidate)
    updated = enricher.apply(candidate, classification)
    assert updated.is_participatory is True
    assert updated.category_id == "EDUCATION"


def test_pipeline_from_rss_fixture_produces_canonical_events() -> None:
    raw = _fixture("rss", "sample_events.xml").read_text(encoding="utf-8")
    # Rewrite fixture dates are Dec 2025; freeze pipeline "today" nearby.
    connector = RssConnector(
        ConnectorConfig(
            source_key="municipal_official",
            adapter_type="rss",
            target_url="https://example.com/feed.xml",
            permission_status="PENDING",
            is_active=False,
        )
    )
    pipeline = EventPipeline(today=date(2025, 12, 1))
    result = pipeline.run_from_raw(
        source_key="municipal_official",
        adapter_type="rss",
        raw_payload=raw,
        connector=connector,
        source_priority=100,
        default_area="Shibuya-ku",
    )
    assert result.parsed == 2
    assert result.validated == 2
    assert result.quarantined == 0
    assert result.canonical == 2
    assert result.occurrences >= 2
    assert all(event.quality_grade in {QualityGrade.B, QualityGrade.C} for event in result.canonical_events)


def test_pipeline_quarantines_inverted_dates() -> None:
    pipeline = EventPipeline(today=date(2026, 12, 6))
    candidate = EventCandidate(
        source_key="x",
        adapter_type="html",
        title_ja="bad",
        source_url="https://example.com/x",
        start_date=date(2026, 12, 20),
        end_date=date(2026, 12, 10),
    )
    validated = pipeline.validate_candidate(candidate)
    assert validated.is_valid is False
    assert validated.quarantine_reason == "end_date_before_start_date"


def test_quality_grade_a_requires_participatory_and_coords() -> None:
    from pickngo_collector.models import CanonicalEvent

    event = CanonicalEvent(
        title_ja="参加イベント",
        source_url="https://example.com/e",
        source_url_hash="abc",
        start_date=date(2026, 12, 10),
        end_date=date(2026, 12, 10),
        tokyo_area_en="Shibuya-ku",
        latitude=35.66,
        longitude=139.70,
        is_participatory=True,
    )
    assert grade_event(event) == QualityGrade.A
