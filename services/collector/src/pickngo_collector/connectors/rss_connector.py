"""RSS / Atom connector (fixture-first)."""

from __future__ import annotations

import xml.etree.ElementTree as ET

from pickngo_collector.connectors.base import (
    BaseConnector,
    ConnectorConfig,
    ParsedRecord,
)


class RssConnector(BaseConnector):
    adapter_type = "rss"

    def __init__(self, config: ConnectorConfig) -> None:
        super().__init__(config)
        if config.adapter_type != "rss":
            raise ValueError("RssConnector requires adapter_type=rss")

    def discover(self) -> list[str]:
        return [str(self.config.target_url)]

    def fetch(self, target: str) -> str:
        self.config.ensure_runnable()
        from pickngo_collector.http_fetch import fetch_approved_url

        return fetch_approved_url(target)

    def parse(self, raw: str) -> list[ParsedRecord]:
        root = ET.fromstring(raw)
        channel = root.find("channel")
        items = channel.findall("item") if channel is not None else root.findall("{http://www.w3.org/2005/Atom}entry")
        # Also support bare RSS item children under channel already handled;
        # for Atom without namespace confusion, try local-name fallback.
        if not items:
            items = [node for node in root.iter() if node.tag.endswith("item") or node.tag.endswith("entry")]

        records: list[ParsedRecord] = []
        for item in items:
            title = _child_text(item, "title") or ""
            link = _child_text(item, "link") or _atom_link(item) or ""
            summary = _child_text(item, "description") or _child_text(item, "summary")
            published = (
                _child_text(item, "pubDate")
                or _child_text(item, "published")
                or _child_text(item, "updated")
                or _child_text(item, "date")  # RSS 1.0 / PR TIMES
                or _child_text(item, "dc:date")
            )
            if not title or not link:
                continue
            # RDF items often put the permalink on rdf:about when <link> is relative.
            about = item.attrib.get("{http://www.w3.org/1999/02/22-rdf-syntax-ns#}about") or item.attrib.get(
                "about"
            )
            source_url = link.strip() or (about.strip() if about else "")
            records.append(
                ParsedRecord(
                    title_ja=title.strip(),
                    source_url=source_url,
                    published_at=published.strip() if published else None,
                    summary_ja=summary.strip() if summary else None,
                    start_date=published.strip()[:10] if published else None,
                    raw={"tag": item.tag},
                )
            )
        return records


def _child_text(node: ET.Element, local_name: str) -> str | None:
    local = local_name.split(":")[-1]
    for child in list(node):
        tag = child.tag
        if tag == local_name or tag == local or tag.endswith(f"}}{local}"):
            return (child.text or "").strip() or None
    return None


def _atom_link(node: ET.Element) -> str | None:
    for child in list(node):
        if child.tag.endswith("link"):
            href = child.attrib.get("href")
            if href:
                return href
            if child.text and child.text.strip():
                return child.text.strip()
    return None
