from pickngo_collector.connectors import ConnectorConfig, OpenDataCsvConnector
from pickngo_collector.health import repo_root


def test_opendata_csv_parses_recommended_headers() -> None:
    raw = (
        repo_root() / "tests" / "fixtures" / "rss" / "opendata_event_sample.csv"
    ).read_text(encoding="utf-8")
    config = ConnectorConfig(
        source_key="sample_opendata",
        adapter_type="open_data_csv",
        target_url="https://example.com/event.csv",
        permission_status="PENDING",
        is_active=False,
    )
    records = OpenDataCsvConnector(config).parse(raw)
    assert len(records) == 1
    assert records[0].title_ja == "新宿サンプル祭"
    assert records[0].start_date == "2026-12-10"
    assert records[0].raw.get("tokyo_area_code") == "Shinjuku-ku"
