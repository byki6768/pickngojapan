"""Cross-source event deduplication (bootstrap stub).

Phase 2 will implement URL-hash matching, Japanese title similarity, and
SOURCE_PRIORITY merge rules.
"""

from __future__ import annotations

TITLE_SIMILARITY_THRESHOLD = 0.72


class EventDeduplicator:
    """Placeholder deduplicator. Merge logic is not enabled yet."""

    def __init__(self, similarity_threshold: float = TITLE_SIMILARITY_THRESHOLD) -> None:
        self.similarity_threshold = similarity_threshold

    def is_bootstrap_ready(self) -> bool:
        return 0.0 < self.similarity_threshold <= 1.0
