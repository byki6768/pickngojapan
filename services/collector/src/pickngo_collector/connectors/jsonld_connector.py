"""JSON-LD Event connector (fixture-first)."""

from __future__ import annotations

import json
import re
from typing import Any

from pickngo_collector.connectors.base import (
    BaseConnector,
    ConnectorConfig,
    ParsedRecord,
)

_SCRIPT_RE = re.compile(
    r'<script[^>]*type=["\']application/ld\+json["\'][^>]*>(.*?)</script>',
    re.IGNORECASE | re.DOTALL,
)


class JsonLdConnector(BaseConnector):
    adapter_type = "jsonld"

    def __init__(self, config: ConnectorConfig) -> None:
        super().__init__(config)
        if config.adapter_type != "jsonld":
            raise ValueError("JsonLdConnector requires adapter_type=jsonld")

    def discover(self) -> list[str]:
        return [str(self.config.target_url)]

    def fetch(self, target: str) -> str:
        self.config.ensure_runnable()
        from pickngo_collector.http_fetch import fetch_approved_url

        return fetch_approved_url(target)

    def parse(self, raw: str) -> list[ParsedRecord]:
        payloads = _extract_jsonld_payloads(raw)
        records: list[ParsedRecord] = []
        for payload in payloads:
            for event in _iter_events(payload):
                title = str(event.get("name") or "").strip()
                url = str(event.get("url") or self.config.target_url).strip()
                if not title:
                    continue
                records.append(
                    ParsedRecord(
                        title_ja=title,
                        source_url=url,
                        published_at=str(event.get("startDate")) if event.get("startDate") else None,
                        summary_ja=str(event.get("description")).strip()
                        if event.get("description")
                        else None,
                        raw=event,
                    )
                )
        return records


def _extract_jsonld_payloads(raw: str) -> list[Any]:
    raw_stripped = raw.strip()
    if raw_stripped.startswith("{") or raw_stripped.startswith("["):
        return [json.loads(raw_stripped)]

    payloads: list[Any] = []
    for match in _SCRIPT_RE.finditer(raw):
        payloads.append(json.loads(match.group(1)))
    return payloads


def _iter_events(payload: Any) -> list[dict[str, Any]]:
    events: list[dict[str, Any]] = []

    def walk(node: Any) -> None:
        if isinstance(node, list):
            for item in node:
                walk(item)
            return
        if not isinstance(node, dict):
            return
        node_type = node.get("@type")
        types = node_type if isinstance(node_type, list) else [node_type]
        if any(t == "Event" or (isinstance(t, str) and t.endswith("Event")) for t in types):
            events.append(node)
        if "@graph" in node:
            walk(node["@graph"])

    walk(payload)
    return events
