"""Unit tests for URL-hash / title-similarity deduplication."""

from __future__ import annotations

from datetime import date

from pickngo_collector.deduplicator import (
    EventDeduplicator,
    normalize_japanese_title,
    normalize_url,
    source_url_hash,
)
from pickngo_collector.models import EventCandidate


def _candidate(**kwargs: object) -> EventCandidate:
    base = {
        "source_key": "municipal_official",
        "adapter_type": "rss",
        "title_ja": "渋谷フードフェス",
        "source_url": "https://example.com/events/a",
        "start_date": date(2026, 12, 10),
        "end_date": date(2026, 12, 10),
        "tokyo_area_en": "Shibuya-ku",
        "source_priority": 100,
    }
    base.update(kwargs)
    return EventCandidate.model_validate(base)


def test_normalize_url_strips_utm_and_hash() -> None:
    left = normalize_url("https://Example.com/events/a/?utm_source=x&id=1#frag")
    right = normalize_url("https://example.com/events/a?id=1")
    assert left == right
    assert source_url_hash(left) == source_url_hash(right)


def test_normalize_japanese_title_removes_prefixes() -> None:
    assert normalize_japanese_title("【東京】[PR]「期間限定」渋谷フードフェス") == "渋谷フードフェス"


def test_merge_same_url_hash_across_sources() -> None:
    a = _candidate(source_key="prtimes", source_priority=70, summary_ja=None)
    b = _candidate(
        source_key="municipal_official",
        source_priority=100,
        source_url="https://example.com/events/a?utm_campaign=news",
        summary_ja="公式まとめ",
    )
    events = EventDeduplicator().deduplicate([a, b])
    assert len(events) == 1
    assert events[0].title_ja == "渋谷フードフェス"
    assert events[0].summary_ja == "公式まとめ"
    assert set(events[0].source_keys) == {"prtimes", "municipal_official"}


def test_title_similarity_merge_same_day_area() -> None:
    a = _candidate(source_url="https://example.com/1")
    b = _candidate(
        source_key="yahoo_news",
        source_priority=50,
        source_url="https://news.example.com/2",
        title_ja="【東京】渋谷フードフェス",
    )
    events = EventDeduplicator().deduplicate([a, b])
    assert len(events) == 1


def test_different_dates_are_not_merged() -> None:
    a = _candidate(source_url="https://example.com/1")
    b = _candidate(
        source_url="https://example.com/2",
        title_ja="【東京】渋谷フードフェス",
        start_date=date(2027, 12, 10),
        end_date=date(2027, 12, 10),
    )
    events = EventDeduplicator().deduplicate([a, b])
    assert len(events) == 2
