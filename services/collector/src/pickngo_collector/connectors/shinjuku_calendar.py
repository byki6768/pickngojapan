"""Shinjuku municipal event calendar HTML parser."""

from __future__ import annotations

import re
from datetime import date
from urllib.parse import urljoin

from pickngo_collector.connectors.base import ParsedRecord
from pickngo_collector.jp_dates import parse_until_date_from_title

_YM_RE = re.compile(r"(?P<year>\d{4})年\s*(?P<month>\d{1,2})月")
_DAY_BLOCK_RE = re.compile(
    r'<div class="eventSelectDay[^"]*"[^>]*>\s*<p>(?P<day>\d{1,2}日[^<]*)</p>\s*'
    r"<ul>(?P<body>[\s\S]*?)</ul>",
    re.IGNORECASE,
)
_ITEM_RE = re.compile(
    r'<li class="eventItem">\s*<span[^>]*>\s*<a href="(?P<href>[^"]+)">'
    r"(?P<title>[\s\S]*?)</a>",
    re.IGNORECASE,
)


def parse_shinjuku_calendar(raw: str, *, base_url: str) -> list[ParsedRecord]:
    if "eventSelectDay" not in raw or "eventItem" not in raw:
        return []

    ym = _YM_RE.search(raw)
    if not ym:
        return []
    year = int(ym.group("year"))
    month = int(ym.group("month"))

    records: list[ParsedRecord] = []
    for block in _DAY_BLOCK_RE.finditer(raw):
        day_label = block.group("day")
        day_match = re.match(r"(\d{1,2})日", day_label)
        if not day_match:
            continue
        day = int(day_match.group(1))
        try:
            start = date(year, month, day)
        except ValueError:
            continue
        iso = start.isoformat()
        for item in _ITEM_RE.finditer(block.group("body")):
            title = re.sub(r"<[^>]+>", "", item.group("title"))
            title = re.sub(r"\s+", " ", title).strip()
            href = item.group("href").strip()
            if not title or not href:
                continue
            end = parse_until_date_from_title(title) or start
            if end < start:
                end = start
            absolute = urljoin(base_url, href)
            participatory = not any(
                token in title for token in ("区議会", "審議会", "委員会", "定例会")
            )
            records.append(
                ParsedRecord(
                    title_ja=title,
                    source_url=absolute,
                    published_at=iso,
                    start_date=iso,
                    end_date=end.isoformat(),
                    is_participatory=participatory,
                    summary_ja="新宿区イベントカレンダー",
                    raw={"calendar_date": iso},
                )
            )
    return _collapse(records)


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
    return list(by_url.values())
