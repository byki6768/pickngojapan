"""Parser anomaly detection for crawl observability (Phase 3).

If a source historically returned many rows and suddenly returns 0,
classify as PARSER_ANOMALY (not SUCCESS) and optionally notify a webhook.
"""

from __future__ import annotations

from dataclasses import dataclass
from enum import Enum
from typing import Protocol


class CrawlOutcome(str, Enum):
    SUCCESS = "SUCCESS"
    PARTIAL = "PARTIAL"
    FAILED = "FAILED"
    PARSER_ANOMALY = "PARSER_ANOMALY"


@dataclass(frozen=True)
class CrawlRunSnapshot:
    source_key: str
    fetched_count: int
    inserted_count: int = 0
    merged_count: int = 0
    error_message: str | None = None


@dataclass(frozen=True)
class AnomalyDecision:
    outcome: CrawlOutcome
    reason: str
    should_alert: bool


class WebhookNotifier(Protocol):
    def send(self, title: str, body: str) -> bool:
        """Return True when the webhook accepted the payload."""


class ParserAnomalyDetector:
    """Detect sudden zero-fetch regressions against a baseline."""

    def __init__(self, *, baseline_min_fetched: int = 20, zero_threshold: int = 0) -> None:
        self.baseline_min_fetched = baseline_min_fetched
        self.zero_threshold = zero_threshold

    def evaluate(
        self,
        *,
        current: CrawlRunSnapshot,
        previous_fetched_counts: list[int],
    ) -> AnomalyDecision:
        if current.error_message:
            return AnomalyDecision(
                outcome=CrawlOutcome.FAILED,
                reason="run_error",
                should_alert=True,
            )

        baseline_hits = [
            count for count in previous_fetched_counts if count >= self.baseline_min_fetched
        ]
        if baseline_hits and current.fetched_count <= self.zero_threshold:
            return AnomalyDecision(
                outcome=CrawlOutcome.PARSER_ANOMALY,
                reason=(
                    f"source {current.source_key} previously fetched "
                    f">={self.baseline_min_fetched} but now fetched {current.fetched_count}"
                ),
                should_alert=True,
            )

        if current.fetched_count == 0 and not baseline_hits:
            return AnomalyDecision(
                outcome=CrawlOutcome.SUCCESS,
                reason="zero_fetch_without_baseline",
                should_alert=False,
            )

        return AnomalyDecision(
            outcome=CrawlOutcome.SUCCESS,
            reason="within_expected_range",
            should_alert=False,
        )


class AlertService:
    def __init__(self, notifier: WebhookNotifier | None = None) -> None:
        self.notifier = notifier

    def maybe_alert(self, decision: AnomalyDecision, snapshot: CrawlRunSnapshot) -> bool:
        if not decision.should_alert or self.notifier is None:
            return False
        title = f"[Pick-N-Go] {decision.outcome.value}: {snapshot.source_key}"
        body = (
            f"reason={decision.reason}; fetched={snapshot.fetched_count}; "
            f"inserted={snapshot.inserted_count}; merged={snapshot.merged_count}"
        )
        return self.notifier.send(title, body)


@dataclass
class MemoryWebhookNotifier:
    """Test double that records alert payloads."""

    messages: list[tuple[str, str]]

    def send(self, title: str, body: str) -> bool:
        self.messages.append((title, body))
        return True
