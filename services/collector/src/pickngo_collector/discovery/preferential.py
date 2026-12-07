"""Preferential merge: pilots / PR TIMES / Open Data beat Gemini (ADR-007)."""

from __future__ import annotations

from pickngo_collector.deduplicator import (
    AUTHORITATIVE_SOURCE_PREFIXES,
    EventDeduplicator,
    GEMINI_DAILY_PRIORITY,
)
from pickngo_collector.models import CanonicalEvent


def is_authoritative_source_key(source_key: str | None) -> bool:
    if not source_key:
        return False
    key = source_key.lower()
    return any(key.startswith(prefix) for prefix in AUTHORITATIVE_SOURCE_PREFIXES)


def filter_gemini_events_against_existing(
    gemini_events: list[CanonicalEvent],
    existing_rows: list[dict],
    *,
    min_title_similarity: float = 0.72,
) -> tuple[list[CanonicalEvent], int]:
    """Drop Gemini events that already exist from higher-priority sources."""
    dedupe = EventDeduplicator()
    kept: list[CanonicalEvent] = []
    skipped = 0
    for event in gemini_events:
        if _covered_by_authoritative(
            event, existing_rows, dedupe=dedupe, threshold=min_title_similarity
        ):
            skipped += 1
            continue
        kept.append(event)
    return kept, skipped


def _covered_by_authoritative(
    event: CanonicalEvent,
    existing_rows: list[dict],
    *,
    dedupe: EventDeduplicator,
    threshold: float,
) -> bool:
    for row in existing_rows:
        src = row.get("crawl_sources") or {}
        if isinstance(src, list):
            src = src[0] if src else {}
        source_key = (src or {}).get("source_key")
        priority = int((src or {}).get("priority") or 0)
        if not is_authoritative_source_key(source_key) and priority <= GEMINI_DAILY_PRIORITY:
            continue
        if priority <= GEMINI_DAILY_PRIORITY and not is_authoritative_source_key(source_key):
            continue
        title = str(row.get("title_ja") or "")
        if dedupe.title_similarity(event.title_ja, title) < threshold:
            continue
        # Date overlap
        e_start = str(event.start_date)
        e_end = str(event.end_date or event.start_date)
        r_start = str(row.get("start_date") or "")
        r_end = str(row.get("end_date") or r_start)
        if not r_start:
            continue
        if e_end < r_start or r_end < e_start:
            continue
        return True
    return False
