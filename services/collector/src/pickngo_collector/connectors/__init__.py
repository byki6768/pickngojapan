"""Connector adapters for Pick-N-Go collector."""

from pickngo_collector.connectors.base import BaseConnector, ConnectorConfig
from pickngo_collector.connectors.hachioji_calendar import parse_hachioji_calendar
from pickngo_collector.connectors.html_connector import HtmlConnector
from pickngo_collector.connectors.jsonld_connector import JsonLdConnector
from pickngo_collector.connectors.rss_connector import RssConnector

__all__ = [
    "BaseConnector",
    "ConnectorConfig",
    "HtmlConnector",
    "JsonLdConnector",
    "RssConnector",
    "parse_hachioji_calendar",
]
