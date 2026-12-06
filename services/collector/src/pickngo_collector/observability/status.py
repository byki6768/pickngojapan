"""System status aggregation models for admin/mobile dashboards."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, Field


class CrawlLogSummary(BaseModel):
    source_key: str | None = None
    status: str
    fetched_count: int = 0
    inserted_count: int = 0
    merged_count: int = 0
    started_at: datetime | None = None
    duration_ms: int | None = None
    error_message: str | None = None


class SystemStatusSnapshot(BaseModel):
    active_sources: int = 0
    pending_sources: int = 0
    total_events: int = 0
    recent_logs: list[CrawlLogSummary] = Field(default_factory=list)
    generated_at: datetime

    @property
    def has_recent_failures(self) -> bool:
        return any(log.status in {"FAILED", "PARSER_ANOMALY"} for log in self.recent_logs)
