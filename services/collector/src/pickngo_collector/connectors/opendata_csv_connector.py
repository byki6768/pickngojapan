"""Parse Tokyo recommended / municipal event CSV (open data)."""

from __future__ import annotations

import csv
import io
from typing import Any

from pickngo_collector.connectors.base import (
    BaseConnector,
    ConnectorConfig,
    ParsedRecord,
)
from pickngo_collector.discovery.area_map import resolve_tokyo_area_code


class OpenDataCsvConnector(BaseConnector):
    adapter_type = "open_data_csv"

    def __init__(self, config: ConnectorConfig) -> None:
        super().__init__(config)
        if config.adapter_type != "open_data_csv":
            raise ValueError("OpenDataCsvConnector requires adapter_type=open_data_csv")

    def discover(self) -> list[str]:
        return [str(self.config.target_url)]

    def fetch(self, target: str) -> str:
        self.config.ensure_runnable()
        target = str(target)

        # Binary-safe: fetch bytes (CSV may be cp932 / UTF-16).
        from urllib.request import Request, urlopen

        from pickngo_collector.compliance import DEFAULT_USER_AGENT
        from pickngo_collector.http_fetch import build_compliance_checker

        checker = build_compliance_checker()
        decision = checker.can_fetch(target)
        if not decision.allowed:
            raise PermissionError(f"robots.txt blocks {target}: {decision.reason}")
        checker.wait_if_needed(target)
        request = Request(target, headers={"User-Agent": DEFAULT_USER_AGENT})
        with urlopen(request, timeout=25) as response:  # noqa: S310
            raw = response.read()
        if raw.startswith((b"\xff\xfe", b"\xfe\xff")):
            return raw.decode("utf-16")
        for encoding in ("cp932", "utf-8-sig", "utf-8"):
            try:
                return raw.decode(encoding)
            except UnicodeDecodeError:
                continue
        return raw.decode("utf-8", errors="replace")

    def parse(self, raw: str) -> list[ParsedRecord]:
        # Municipal CSVs sometimes embed unescaped newlines; normalize then parse.
        normalized = raw.replace("\r\n", "\n").replace("\r", "\n")
        reader = csv.DictReader(io.StringIO(normalized), skipinitialspace=True)
        records: list[ParsedRecord] = []
        for row in reader:
            title = _first(row, "イベント名", "title", "名称")
            if not title:
                continue
            start = _first(row, "開始日", "start_date", "開催日")
            end = _first(row, "終了日", "end_date") or start
            fallback_url = str(self.config.target_url)
            venue = _first(row, "場所名称", "venue", "会場")
            address = _first(
                row,
                "住所",
                "address",
                "所在地_連結表記",
                "所在地",
                "開催場所",
            )
            summary = _first(row, "説明", "description", "概要")
            area_label = _first(
                row,
                "市区町村名",
                "市区町村",
                "所在地_市区町村",
                "地方公共団体名",
                "area",
            )
            area_code = resolve_tokyo_area_code(area_label)
            lat = _first(row, "緯度", "latitude")
            lng = _first(row, "経度", "longitude")
            source_url = (
                _first(row, "URL", "コンテンツURL", "source_url", "ホームページ")
                or fallback_url
            )
            records.append(
                ParsedRecord(
                    title_ja=title,
                    source_url=source_url,
                    published_at=start,
                    start_date=start,
                    end_date=end,
                    summary_ja=summary,
                    venue_name_ja=venue,
                    raw={
                        "address": address,
                        "tokyo_area_code": area_code,
                        "latitude": lat,
                        "longitude": lng,
                        "row": {k: v for k, v in row.items() if v},
                    },
                )
            )
        return records


def _first(row: dict[str, Any], *keys: str) -> str | None:
    for key in keys:
        if key in row and row[key] is not None and str(row[key]).strip():
            return str(row[key]).strip()
        # Fuzzy header match
        for actual, value in row.items():
            if actual and key in actual and value is not None and str(value).strip():
                return str(value).strip()
    return None
