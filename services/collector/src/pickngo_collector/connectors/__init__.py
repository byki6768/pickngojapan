"""Connector adapters for Pick-N-Go collector."""

from pickngo_collector.connectors.base import BaseConnector, ConnectorConfig
from pickngo_collector.connectors.hachioji_calendar import parse_hachioji_calendar
from pickngo_collector.connectors.html_connector import HtmlConnector
from pickngo_collector.connectors.jsonld_connector import JsonLdConnector
from pickngo_collector.connectors.opendata_csv_connector import OpenDataCsvConnector
from pickngo_collector.connectors.rss_connector import RssConnector
from pickngo_collector.connectors.shibuya_events import parse_shibuya_events
from pickngo_collector.connectors.shinjuku_calendar import parse_shinjuku_calendar

__all__ = [
    "BaseConnector",
    "ConnectorConfig",
    "HtmlConnector",
    "JsonLdConnector",
    "OpenDataCsvConnector",
    "RssConnector",
    "parse_hachioji_calendar",
    "parse_shinjuku_calendar",
    "parse_shibuya_events",
]
