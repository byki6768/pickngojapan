"""Discovery-run records for alternate crawl channels."""

from __future__ import annotations

from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field


class DiscoveryCandidate(BaseModel):
    channel: str
    source_key: str
    title: str
    adapter_type: str
    target_url: str
    tokyo_area_code: str | None = None
    publisher: str | None = None
    robots_allowed: bool | None = None
    robots_reason: str | None = None
    tos_risk: str | None = None
    recommended_status: str = "PENDING"
    extra: dict[str, Any] = Field(default_factory=dict)


class DiscoveryRunResult(BaseModel):
    ran_at: datetime
    channel: str
    candidates: list[DiscoveryCandidate] = Field(default_factory=list)
    notes: list[str] = Field(default_factory=list)
