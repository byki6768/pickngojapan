"""Shibuya portal event parsers (calendar carousel + sportsnavi list)."""

from __future__ import annotations

import re
from urllib.parse import urljoin, urlparse, urlunparse

from pickngo_collector.connectors.base import ParsedRecord
from pickngo_collector.jp_dates import date_span

_CAL_SLIDE_RE = re.compile(
    r'href="(?P<href>/contents/event/detail/[^"]+)"[\s\S]{0,900}?'
    r"slide-text[^>]*>(?P<date>[^<]+)</p>\s*"
    r'<p class="slide-title[^>]*>(?P<title>[^<]+)</p>',
    re.IGNORECASE,
)

_SPORTS_CARD_RE = re.compile(
    r'<h2 class="event-ttl"[^>]*>\s*<a href="(?P<href>[^"]+)"[^>]*>'
    r"(?P<title>[\s\S]*?)</a>\s*</h2>\s*"
    r'<div class="event-summary"[^>]*>[\s\S]*?'
    r"開催日\s*</p>\s*<p class=\"event-info-txt\"[^>]*>(?P<date>[\s\S]*?)</p>"
    r"[\s\S]*?場所\s*</p>\s*<p class=\"event-info-txt\"[^>]*>(?P<venue>[\s\S]*?)</p>",
    re.IGNORECASE,
)


def parse_shibuya_events(raw: str, *, base_url: str) -> list[ParsedRecord]:
    records = parse_shibuya_calendar_slides(raw, base_url=base_url)
    records.extend(parse_shibuya_sports_list(raw, base_url=base_url))
    return _collapse(records)


def parse_shibuya_calendar_slides(raw: str, *, base_url: str) -> list[ParsedRecord]:
    if "slide-text" not in raw or "/contents/event/detail/" not in raw:
        return []
    records: list[ParsedRecord] = []
    for match in _CAL_SLIDE_RE.finditer(raw):
        title = match.group("title").strip()
        date_text = match.group("date").strip()
        href = _strip_query(match.group("href"))
        start, end = date_span(date_text, default_year=2026)
        if not title or start is None:
            continue
        records.append(
            ParsedRecord(
                title_ja=title,
                source_url=urljoin(base_url, href),
                published_at=start.isoformat(),
                start_date=start.isoformat(),
                end_date=(end or start).isoformat(),
                is_participatory=True,
                summary_ja="渋谷区イベントカレンダー",
                raw={"date_text": date_text},
            )
        )
    return records


def parse_shibuya_sports_list(raw: str, *, base_url: str) -> list[ParsedRecord]:
    if "event-ttl" not in raw or "event-info-txt" not in raw:
        return []
    records: list[ParsedRecord] = []
    for match in _SPORTS_CARD_RE.finditer(raw):
        title = re.sub(r"<[^>]+>", "", match.group("title"))
        title = re.sub(r"\s+", " ", title).strip()
        date_text = re.sub(r"<[^>]+>", "", match.group("date")).strip()
        venue = re.sub(r"<[^>]+>", "", match.group("venue")).strip()
        href = _strip_query(match.group("href").strip())
        start, end = date_span(date_text, default_year=2026)
        if not title or start is None:
            continue
        records.append(
            ParsedRecord(
                title_ja=title,
                source_url=urljoin(base_url, href),
                published_at=start.isoformat(),
                start_date=start.isoformat(),
                end_date=(end or start).isoformat(),
                venue_name_ja=venue or None,
                is_participatory=True,
                category_label="スポーツ",
                summary_ja="渋谷区スポーツナビ",
                raw={"category_id": "SPORTS", "date_text": date_text},
            )
        )
    return records


def _strip_query(url: str) -> str:
    parsed = urlparse(url)
    return urlunparse(parsed._replace(query="", fragment=""))


def _collapse(records: list[ParsedRecord]) -> list[ParsedRecord]:
    by_url: dict[str, ParsedRecord] = {}
    for record in records:
        existing = by_url.get(record.source_url)
        if existing is None:
            by_url[record.source_url] = record.model_copy(deep=True)
            continue
        starts = [d for d in (existing.start_date, record.start_date) if d]
        ends = [d for d in (existing.end_date, record.end_date) if d]
        existing.start_date = min(starts) if starts else existing.start_date
        existing.end_date = max(ends) if ends else existing.end_date
        existing.published_at = existing.start_date
        if not existing.venue_name_ja and record.venue_name_ja:
            existing.venue_name_ja = record.venue_name_ja
    return list(by_url.values())
