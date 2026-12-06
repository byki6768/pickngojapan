"""Source Replay for Shinjuku calendar and Shibuya portal fixtures."""

from __future__ import annotations

from pickngo_collector.connectors.base import ConnectorConfig
from pickngo_collector.connectors.html_connector import HtmlConnector
from pickngo_collector.connectors.shibuya_events import (
    parse_shibuya_calendar_slides,
    parse_shibuya_sports_list,
)
from pickngo_collector.connectors.shinjuku_calendar import parse_shinjuku_calendar
from pickngo_collector.health import repo_root
from pickngo_collector.pipeline import EventPipeline


def _read(name: str) -> str:
    return (repo_root() / "tests" / "fixtures" / "html" / name).read_text(encoding="utf-8")


def test_shinjuku_fixture_parses_dated_items() -> None:
    records = parse_shinjuku_calendar(
        _read("shinjuku_event_calendar_sample.html"),
        base_url="https://www.city.shinjuku.lg.jp/event/calendar/calendar.php",
    )
    assert len(records) >= 2
    assert all(r.start_date for r in records)


def test_shibuya_calendar_and_sports_fixtures() -> None:
    cal = parse_shibuya_calendar_slides(
        _read("shibuya_event_calendar_sample.html"),
        base_url="https://www.city.shibuya.tokyo.jp/contents/event/calendar/",
    )
    sports = parse_shibuya_sports_list(
        _read("shibuya_sportsnavi_sample.html"),
        base_url="https://www.city.shibuya.tokyo.jp/contents/event/sportsnavi/list.html",
    )
    assert len(cal) >= 2
    assert len(sports) >= 2
    assert all(r.venue_name_ja for r in sports)


def test_html_connector_shinjuku_pipeline() -> None:
    config = ConnectorConfig(
        source_key="shinjuku_ku_official_site",
        adapter_type="html",
        target_url="https://www.city.shinjuku.lg.jp/event/calendar/calendar.php",
        permission_status="APPROVED",
        is_active=True,
    )
    connector = HtmlConnector(config)
    result = EventPipeline().run_from_raw(
        source_key=config.source_key,
        adapter_type="html",
        raw_payload=_read("shinjuku_event_calendar_sample.html"),
        connector=connector,
        source_priority=100,
        default_area="Shinjuku-ku",
    )
    assert result.canonical >= 2
    assert all(e.tokyo_area_en == "Shinjuku-ku" for e in result.canonical_events)
