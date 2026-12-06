"""Phase 3 parser anomaly + alert tests."""

from __future__ import annotations

from pickngo_collector.observability import (
    AlertService,
    CrawlOutcome,
    CrawlRunSnapshot,
    MemoryWebhookNotifier,
    ParserAnomalyDetector,
)


def test_zero_fetch_after_healthy_baseline_is_parser_anomaly() -> None:
    detector = ParserAnomalyDetector(baseline_min_fetched=20)
    decision = detector.evaluate(
        current=CrawlRunSnapshot(source_key="pilot_a", fetched_count=0),
        previous_fetched_counts=[22, 25, 21],
    )
    assert decision.outcome == CrawlOutcome.PARSER_ANOMALY
    assert decision.should_alert is True


def test_zero_fetch_without_baseline_is_not_anomaly() -> None:
    detector = ParserAnomalyDetector()
    decision = detector.evaluate(
        current=CrawlRunSnapshot(source_key="new_source", fetched_count=0),
        previous_fetched_counts=[0, 1, 0],
    )
    assert decision.outcome == CrawlOutcome.SUCCESS
    assert decision.should_alert is False


def test_alert_service_sends_webhook_on_anomaly() -> None:
    notifier = MemoryWebhookNotifier(messages=[])
    service = AlertService(notifier=notifier)
    snapshot = CrawlRunSnapshot(source_key="pilot_a", fetched_count=0)
    detector = ParserAnomalyDetector()
    decision = detector.evaluate(
        current=snapshot,
        previous_fetched_counts=[30],
    )
    assert service.maybe_alert(decision, snapshot) is True
    assert notifier.messages
    assert "PARSER_ANOMALY" in notifier.messages[0][0]
