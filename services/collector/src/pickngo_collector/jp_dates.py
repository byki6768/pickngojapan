"""Japanese / Reiwa date parsing helpers for municipal listings."""

from __future__ import annotations

import re
from datetime import date

_REIWA_OFFSET = 2018  # 令和1 = 2019 → year = reiwa + 2018

_FULL_DATE_RE = re.compile(
    r"(?:(?P<era>令和)?(?P<era_year>\d{1,2})年|(?P<year>\d{4})年)?"
    r"(?P<month>\d{1,2})月(?P<day>\d{1,2})日"
)

_UNTIL_RE = re.compile(
    r"[（(]?(?P<body>\d{4}年\d{1,2}月\d{1,2}日)まで[）)]?"
)


def reiwa_to_gregorian(reiwa_year: int) -> int:
    return reiwa_year + _REIWA_OFFSET


def parse_first_date(text: str, *, default_year: int | None = None) -> date | None:
    dates = extract_dates(text, default_year=default_year)
    return dates[0] if dates else None


def extract_dates(text: str, *, default_year: int | None = None) -> list[date]:
    """Extract ordered calendar dates from Japanese municipal date strings."""
    if not text:
        return []
    normalized = text.replace("　", " ").strip()
    results: list[date] = []
    last_year: int | None = default_year
    last_month: int | None = None

    # Range form: YYYY年M月D日～D日 or 令和Y年M月D日～D日
    range_match = re.search(
        r"(?:令和(?P<ry>\d{1,2})|(?P<gy>\d{4}))年(?P<m>\d{1,2})月(?P<d1>\d{1,2})日"
        r"[^～\-~]*[～\-~]\s*(?:(?P<m2>\d{1,2})月)?(?P<d2>\d{1,2})日",
        normalized,
    )
    if range_match:
        if range_match.group("ry"):
            year = reiwa_to_gregorian(int(range_match.group("ry")))
        else:
            year = int(range_match.group("gy"))
        month = int(range_match.group("m"))
        d1 = int(range_match.group("d1"))
        month2 = int(range_match.group("m2") or month)
        d2 = int(range_match.group("d2"))
        try:
            return [date(year, month, d1), date(year, month2, d2)]
        except ValueError:
            pass

    # Comma-separated days: 2027年1月17日、24日、2月21日、28日
    pieces = re.split(r"[、,/]", normalized)
    for piece in pieces:
        piece = piece.strip()
        if not piece:
            continue
        m = _FULL_DATE_RE.search(piece)
        if m:
            if m.group("era_year"):
                year = reiwa_to_gregorian(int(m.group("era_year")))
            elif m.group("year"):
                year = int(m.group("year"))
            elif last_year is not None:
                year = last_year
            elif default_year is not None:
                year = default_year
            else:
                continue
            month = int(m.group("month"))
            day = int(m.group("day"))
            last_year, last_month = year, month
            try:
                results.append(date(year, month, day))
            except ValueError:
                continue
            continue
        # Bare day with inherited month/year: 24日
        bare = re.search(r"^(?P<day>\d{1,2})日", piece)
        if bare and last_year and last_month:
            try:
                results.append(date(last_year, last_month, int(bare.group("day"))))
            except ValueError:
                continue
    return results


def parse_until_date_from_title(title: str) -> date | None:
    match = _UNTIL_RE.search(title)
    if not match:
        return None
    return parse_first_date(match.group("body"))


def date_span(text: str, *, default_year: int | None = None) -> tuple[date | None, date | None]:
    dates = extract_dates(text, default_year=default_year)
    if not dates:
        return None, None
    return min(dates), max(dates)
