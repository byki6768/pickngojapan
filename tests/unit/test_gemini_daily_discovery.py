from datetime import date

from pickngo_collector.deduplicator import GEMINI_DAILY_PRIORITY, PILOT_HTML_PRIORITY
from pickngo_collector.discovery.gemini_daily import (
    SOURCE_KEY,
    _parse_json_payload,
    _to_parsed_record,
    load_schema_document,
    stable_internal_url,
)
from pickngo_collector.discovery.preferential import (
    filter_gemini_events_against_existing,
    is_authoritative_source_key,
)
from pickngo_collector.health import repo_root
from pickngo_collector.models import CanonicalEvent, QualityGrade


def test_schema_loads() -> None:
    doc = load_schema_document()
    assert doc["required"] == ["events"]


def test_parse_fixture_to_records() -> None:
    raw = (
        repo_root() / "tests" / "fixtures" / "jsonld" / "gemini_daily_sample.json"
    ).read_text(encoding="utf-8")
    payload = _parse_json_payload(raw)
    records = [
        _to_parsed_record(item, today=date(2026, 12, 7)) for item in payload["events"]
    ]
    records = [r for r in records if r]
    assert len(records) == 2
    assert records[0].raw["tokyo_area_code"] == "Shinjuku-ku"
    assert records[0].source_url.startswith("https://pickngo.internal/gemini-discovery/")
    assert records[1].source_url.startswith("https://example.com/")


def test_stable_internal_url_deterministic() -> None:
    a = stable_internal_url(title_ja="A", start_date="2026-12-10", area="Shinjuku-ku")
    b = stable_internal_url(title_ja="A", start_date="2026-12-10", area="Shinjuku-ku")
    assert a == b


def test_preferential_skips_when_pilot_exists() -> None:
    assert is_authoritative_source_key("prtimes_official_rss")
    assert is_authoritative_source_key("opendata_t000003d0000000027_csv")
    assert SOURCE_KEY
    assert GEMINI_DAILY_PRIORITY < PILOT_HTML_PRIORITY

    gemini = CanonicalEvent(
        title_ja="新宿サンプル祭",
        source_url="https://pickngo.internal/gemini-discovery/x",
        source_url_hash="abc",
        start_date=date(2026, 12, 10),
        end_date=date(2026, 12, 12),
        tokyo_area_en="Shinjuku-ku",
        quality_grade=QualityGrade.C,
        source_keys=[SOURCE_KEY],
        source_urls=["https://pickngo.internal/gemini-discovery/x"],
    )
    existing = [
        {
            "title_ja": "新宿サンプル祭",
            "start_date": "2026-12-10",
            "end_date": "2026-12-12",
            "crawl_sources": {
                "source_key": "shinjuku_ku_official_site",
                "priority": 100,
            },
        }
    ]
    kept, skipped = filter_gemini_events_against_existing([gemini], existing)
    assert skipped == 1
    assert kept == []
