"""Hachioji municipal event calendar HTML parser (deterministic)."""

from __future__ import annotations

import re
from urllib.parse import urljoin

from pickngo_collector.connectors.base import ParsedRecord

_DAY_BLOCK_RE = re.compile(
    r'<dt[^>]*class="[^"]*ttlSection02[^"]*"[^>]*>'
    r'[\s\S]*?<span>(?P<date>[^<]+)</span>[\s\S]*?</dt>'
    r'\s*<dd[^>]*class="[^"]*boxAccCont[^"]*"[^>]*>'
    r'(?P<body>[\s\S]*?)</dd>',
    re.IGNORECASE,
)

_ITEM_RE = re.compile(
    r'<div class="boxTagArea">\s*<p class="tag[^"]*">(?P<tag>[^<]*)</p>\s*</div>\s*'
    r'<div class="boxTxtArea">\s*<p class="icnArw">'
    r'<a href="(?P<href>[^"]+)">(?P<title>[\s\S]*?)</a>',
    re.IGNORECASE,
)

_DATE_RE = re.compile(
    r"(?P<year>\d{4})年(?P<month>\d{1,2})月(?P<day>\d{1,2})日"
)

_EVENT_PATH_RE = re.compile(r"/event/\d+/p\d+\.html", re.IGNORECASE)

_SKIP_TITLE_FRAGMENTS = ("掲載しています",)

_PARTICIPATORY_TAGS = {
    "講座・教室",
    "子育て・教育",
    "児童・生徒",
    "けんこう・福祉",
}

_CATEGORY_MAP = {
    "けんこう・福祉": "PUBLIC_SERVICE",
    "子育て・教育": "EDUCATION",
    "環境・交通・まちづくり": "COMMUNITY",
    "産業・しごと": "LIFESTYLE",
    "文化芸術・国際交流": "ART_CULTURE",
    "講座・教室": "EDUCATION",
    "児童・生徒": "EDUCATION",
}


def parse_hachioji_calendar(raw: str, *, base_url: str) -> list[ParsedRecord]:
    """Parse Hachioji ``boxCalendarCont`` day sections into dated records."""
    if "boxCalendarCont" not in raw:
        return []

    records: list[ParsedRecord] = []
    for day in _DAY_BLOCK_RE.finditer(raw):
        iso = _to_iso(day.group("date"))
        if iso is None:
            continue
        for item in _ITEM_RE.finditer(day.group("body")):
            title = re.sub(r"<[^>]+>", "", item.group("title"))
            title = re.sub(r"\s+", " ", title).strip()
            href = item.group("href").strip()
            tag = item.group("tag").strip()
            if not title or not href:
                continue
            if any(frag in title for frag in _SKIP_TITLE_FRAGMENTS):
                continue
            if not _EVENT_PATH_RE.search(href):
                continue
            absolute = urljoin(base_url, href)
            records.append(
                ParsedRecord(
                    title_ja=title,
                    source_url=absolute,
                    published_at=iso,
                    start_date=iso,
                    end_date=iso,
                    category_label=tag or None,
                    is_participatory=(tag in _PARTICIPATORY_TAGS) if tag else None,
                    summary_ja=tag or None,
                    raw={
                        "category_id": _CATEGORY_MAP.get(tag),
                        "calendar_date": iso,
                    },
                )
            )
    return _collapse_multi_day(records)


def _to_iso(label: str) -> str | None:
    match = _DATE_RE.search(label)
    if not match:
        return None
    return (
        f"{int(match.group('year')):04d}-"
        f"{int(match.group('month')):02d}-"
        f"{int(match.group('day')):02d}"
    )


def _collapse_multi_day(records: list[ParsedRecord]) -> list[ParsedRecord]:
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
    return list(by_url.values())
