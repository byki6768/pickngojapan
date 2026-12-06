"""Static HTML list connector (fixture-first, CSS-selector style)."""

from __future__ import annotations

import re
from html.parser import HTMLParser

from pickngo_collector.connectors.base import (
    BaseConnector,
    ConnectorConfig,
    ParsedRecord,
)
from pickngo_collector.connectors.hachioji_calendar import parse_hachioji_calendar
from pickngo_collector.connectors.shibuya_events import parse_shibuya_events
from pickngo_collector.connectors.shinjuku_calendar import parse_shinjuku_calendar

_SHIBUYA_SPORTS_URL = (
    "https://www.city.shibuya.tokyo.jp/contents/event/sportsnavi/list.html"
)


class _EventListParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.records: list[ParsedRecord] = []
        self._in_item = False
        self._capture_title = False
        self._capture_link = False
        self._current_title: list[str] = []
        self._current_href: str | None = None

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        attr_map = {k: (v or "") for k, v in attrs}
        classes = set(attr_map.get("class", "").split())
        if tag == "article" and "event-item" in classes:
            self._in_item = True
            self._current_title = []
            self._current_href = None
        if not self._in_item:
            return
        if tag in {"h2", "h3"} and "event-title" in classes:
            self._capture_title = True
        if tag == "a" and "event-link" in classes:
            self._current_href = attr_map.get("href") or None

    def handle_endtag(self, tag: str) -> None:
        if tag in {"h2", "h3"} and self._capture_title:
            self._capture_title = False
        if tag == "article" and self._in_item:
            title = "".join(self._current_title).strip()
            href = (self._current_href or "").strip()
            if title and href:
                self.records.append(
                    ParsedRecord(title_ja=title, source_url=href, summary_ja=None)
                )
            self._in_item = False

    def handle_data(self, data: str) -> None:
        if self._capture_title:
            self._current_title.append(data)


class HtmlConnector(BaseConnector):
    adapter_type = "html"

    def __init__(self, config: ConnectorConfig) -> None:
        super().__init__(config)
        if config.adapter_type != "html":
            raise ValueError("HtmlConnector requires adapter_type=html")

    def discover(self) -> list[str]:
        urls = [str(self.config.target_url)]
        if self.config.source_key.startswith("shibuya"):
            if _SHIBUYA_SPORTS_URL not in urls:
                urls.append(_SHIBUYA_SPORTS_URL)
        return urls

    def fetch(self, target: str) -> str:
        self.config.ensure_runnable()
        from pickngo_collector.http_fetch import fetch_approved_url

        return fetch_approved_url(target)

    def parse(self, raw: str) -> list[ParsedRecord]:
        base = str(self.config.target_url)
        hachioji = parse_hachioji_calendar(raw, base_url=base)
        if hachioji:
            return hachioji
        shinjuku = parse_shinjuku_calendar(raw, base_url=base)
        if shinjuku:
            return shinjuku
        shibuya = parse_shibuya_events(raw, base_url=base)
        if shibuya:
            return shibuya

        parser = _EventListParser()
        parser.feed(raw)
        if parser.records:
            return parser.records

        # Fallback: simple anchor pattern used in fixtures.
        pattern = re.compile(
            r'<a[^>]*class="[^"]*event-link[^"]*"[^>]*href="([^"]+)"[^>]*>(.*?)</a>',
            re.IGNORECASE | re.DOTALL,
        )
        records: list[ParsedRecord] = []
        for match in pattern.finditer(raw):
            href = match.group(1).strip()
            title = re.sub(r"<[^>]+>", "", match.group(2)).strip()
            if title and href:
                records.append(ParsedRecord(title_ja=title, source_url=href))
        return records
