"""Shared connector interface (discover / fetch / parse / normalize)."""

from __future__ import annotations

from abc import ABC, abstractmethod
from typing import Any

from pydantic import BaseModel, Field, HttpUrl


class ConnectorConfig(BaseModel):
    source_key: str
    adapter_type: str
    target_url: HttpUrl
    permission_status: str = "PENDING"
    is_active: bool = False
    allowed_fields: list[str] = Field(default_factory=list)

    def ensure_runnable(self) -> None:
        if self.permission_status != "APPROVED":
            raise PermissionError(
                f"Source {self.source_key} is {self.permission_status}; not approved"
            )
        if not self.is_active:
            raise PermissionError(f"Source {self.source_key} is inactive")


class ParsedRecord(BaseModel):
    title_ja: str
    source_url: str
    published_at: str | None = None
    summary_ja: str | None = None
    start_date: str | None = None
    end_date: str | None = None
    venue_name_ja: str | None = None
    category_label: str | None = None
    is_participatory: bool | None = None
    raw: dict[str, Any] = Field(default_factory=dict)


class NormalizedEventCandidate(BaseModel):
    title_ja: str
    source_url: str
    summary_ja: str | None = None
    start_date: str | None = None
    end_date: str | None = None
    timezone: str = "Asia/Tokyo"
    adapter_type: str
    source_key: str


class BaseConnector(ABC):
    adapter_type: str

    def __init__(self, config: ConnectorConfig) -> None:
        self.config = config

    @abstractmethod
    def discover(self) -> list[str]:
        """Return candidate item URLs or feed entry ids."""

    @abstractmethod
    def fetch(self, target: str) -> str:
        """Fetch raw payload for a target (fixture path or URL key in tests)."""

    @abstractmethod
    def parse(self, raw: str) -> list[ParsedRecord]:
        """Deterministically parse raw payload into records."""

    def normalize(self, records: list[ParsedRecord]) -> list[NormalizedEventCandidate]:
        return [
            NormalizedEventCandidate(
                title_ja=record.title_ja,
                source_url=record.source_url,
                summary_ja=record.summary_ja,
                adapter_type=self.adapter_type,
                source_key=self.config.source_key,
            )
            for record in records
        ]

    def run_offline(self, raw: str) -> list[NormalizedEventCandidate]:
        """Parse + normalize without network or approval activation."""
        return self.normalize(self.parse(raw))
