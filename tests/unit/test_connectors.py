"""Fixture-based connector parse tests (no live network, no source activation)."""

from __future__ import annotations

import pytest

from pickngo_collector.connectors import (
    ConnectorConfig,
    HtmlConnector,
    JsonLdConnector,
    RssConnector,
)
from pickngo_collector.health import repo_root


def _read(kind: str, name: str) -> str:
    return (repo_root() / "tests" / "fixtures" / kind / name).read_text(encoding="utf-8")


def test_rss_connector_parses_prtimes_rdf_dates() -> None:
    config = ConnectorConfig(
        source_key="prtimes_official_rss",
        adapter_type="rss",
        target_url="https://prtimes.jp/index.rdf",
        permission_status="PENDING",
        is_active=False,
    )
    records = RssConnector(config).parse(_read("rss", "prtimes_sample.rdf"))
    assert len(records) == 1
    assert records[0].published_at and records[0].published_at.startswith("2026-12-08")
    assert records[0].start_date == "2026-12-08"
    assert "prtimes.jp" in records[0].source_url


def test_rss_connector_parses_two_items() -> None:
    config = ConnectorConfig(
        source_key="sample_rss",
        adapter_type="rss",
        target_url="https://example.com/feed.xml",
        permission_status="PENDING",
        is_active=False,
    )
    connector = RssConnector(config)
    records = connector.run_offline(_read("rss", "sample_events.xml"))
    assert len(records) == 2
    assert records[0].title_ja == "渋谷フードフェス"
    assert records[0].source_key == "sample_rss"


def test_jsonld_connector_parses_event() -> None:
    config = ConnectorConfig(
        source_key="sample_jsonld",
        adapter_type="jsonld",
        target_url="https://example.com/event",
        permission_status="PENDING",
        is_active=False,
    )
    records = JsonLdConnector(config).run_offline(_read("jsonld", "sample_event.html"))
    assert len(records) == 1
    assert records[0].title_ja == "八王子市民まつり"


def test_html_connector_parses_event_list() -> None:
    config = ConnectorConfig(
        source_key="sample_html",
        adapter_type="html",
        target_url="https://example.com/list",
        permission_status="PENDING",
        is_active=False,
    )
    records = HtmlConnector(config).run_offline(_read("html", "sample_event_list.html"))
    assert len(records) == 2
    assert records[1].source_url.endswith("/tech-expo")


def test_connector_refuses_live_activation_without_approval() -> None:
    config = ConnectorConfig(
        source_key="sample_rss",
        adapter_type="rss",
        target_url="https://example.com/feed.xml",
        permission_status="PENDING",
        is_active=False,
    )
    with pytest.raises(PermissionError):
        config.ensure_runnable()


def test_connector_allows_runnable_when_approved_and_active() -> None:
    config = ConnectorConfig(
        source_key="shinjuku_ku_official_site",
        adapter_type="html",
        target_url="https://www.city.shinjuku.lg.jp/",
        permission_status="APPROVED",
        is_active=True,
        allowed_fields=["title", "source_url"],
    )
    config.ensure_runnable()
