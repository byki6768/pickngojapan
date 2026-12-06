from datetime import date

from pickngo_collector.jp_dates import date_span, extract_dates, parse_until_date_from_title


def test_extract_comma_separated_days() -> None:
    dates = extract_dates("2027年1月17日、24日、2月21日、28日（日曜日）")
    assert dates[0] == date(2027, 1, 17)
    assert dates[-1] == date(2027, 2, 28)


def test_reiwa_range() -> None:
    start, end = date_span("令和9年1月8日（金曜日）～11日（月曜日・祝日）")
    assert start == date(2027, 1, 8)
    assert end == date(2027, 1, 11)


def test_default_year_for_month_day() -> None:
    start, end = date_span("12月15日（火曜日）", default_year=2026)
    assert start == end == date(2026, 12, 15)


def test_until_in_title() -> None:
    assert parse_until_date_from_title("展示会(2026年12月13日まで)") == date(2026, 12, 13)
