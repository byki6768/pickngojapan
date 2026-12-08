"""Source Replay: Hachioji calendar fixture parser."""

from __future__ import annotations

from datetime import date

from pickngo_collector.connectors.base import ConnectorConfig
from pickngo_collector.connectors.hachioji_calendar import parse_hachioji_calendar
from pickngo_collector.connectors.html_connector import HtmlConnector
from pickngo_collector.health import repo_root
from pickngo_collector.pipeline import EventPipeline


def _fixture() -> str:
    path = repo_root() / "tests" / "fixtures" / "html" / "hachioji_event_calendar_sample.html"
    return path.read_text(encoding="utf-8")


def test_hachioji_fixture_parses_dated_event_pages() -> None:
    records = parse_hachioji_calendar(
        _fixture(),
        base_url="https://www.city.hachioji.tokyo.jp/event/event202612.html",
    )
    assert len(records) >= 3
    assert all(r.start_date for r in records)
    assert all("/event/" in r.source_url and "/p" in r.source_url for r in records)
    assert all("掲載しています" not in r.title_ja for r in records)


def test_html_connector_routes_hachioji_calendar() -> None:
    config = ConnectorConfig(
        source_key="hachioji_shi_official_site",
        adapter_type="html",
        target_url="https://www.city.hachioji.tokyo.jp/event/event202612.html",
        permission_status="APPROVED",
        is_active=True,
    )
    records = HtmlConnector(config).parse(_fixture())
    assert len(records) >= 3


def test_pipeline_canonicalizes_hachioji_fixture() -> None:
    config = ConnectorConfig(
        source_key="hachioji_shi_official_site",
        adapter_type="html",
        target_url="https://www.city.hachioji.tokyo.jp/event/event202612.html",
        permission_status="APPROVED",
        is_active=True,
    )
    connector = HtmlConnector(config)
    # Pin "today" so Source Replay stays stable as the calendar advances.
    result = EventPipeline(today=date(2026, 12, 8)).run_from_raw(
        source_key=config.source_key,
        adapter_type="html",
        raw_payload=_fixture(),
        connector=connector,
        source_priority=100,
        default_area="Hachioji-shi",
    )
    assert result.canonical >= 3
    assert all(e.tokyo_area_en == "Hachioji-shi" for e in result.canonical_events)
    assert any(e.is_participatory for e in result.canonical_events)
