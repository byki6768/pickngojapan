"""Pydantic v2 domain models for the Phase 2 event pipeline."""

from __future__ import annotations

from datetime import date, datetime
from enum import Enum
from typing import Any

from pydantic import BaseModel, Field, field_validator


class QualityGrade(str, Enum):
    A = "A"
    B = "B"
    C = "C"
    D = "D"


class EventStatus(str, Enum):
    ACTIVE = "ACTIVE"
    CANCELLED = "CANCELLED"
    RESCHEDULED = "RESCHEDULED"


class SourceObservation(BaseModel):
    source_key: str
    source_id: str | None = None
    fetched_at: datetime
    connector_version: str = "0.1.0"
    raw_payload: str
    adapter_type: str


class EventCandidate(BaseModel):
    source_key: str
    adapter_type: str
    title_ja: str
    source_url: str
    summary_ja: str | None = None
    start_date: date | None = None
    end_date: date | None = None
    tokyo_area_en: str | None = None
    venue_name_ja: str | None = None
    address: str | None = None
    latitude: float | None = None
    longitude: float | None = None
    is_participatory: bool | None = None
    category_id: str | None = None
    missing_fields: list[str] = Field(default_factory=list)
    uncertainty_flags: list[str] = Field(default_factory=list)
    source_priority: int = 50


class ValidatedCandidate(EventCandidate):
    is_valid: bool = True
    quarantine_reason: str | None = None


class CanonicalEvent(BaseModel):
    title_ja: str
    source_url: str
    source_url_hash: str
    summary_ja: str | None = None
    start_date: date
    end_date: date
    tokyo_area_en: str | None = None
    venue_name_ja: str | None = None
    address: str | None = None
    latitude: float | None = None
    longitude: float | None = None
    is_participatory: bool = False
    category_id: str | None = None
    quality_grade: QualityGrade = QualityGrade.C
    status: EventStatus = EventStatus.ACTIVE
    source_keys: list[str] = Field(default_factory=list)
    source_urls: list[str] = Field(default_factory=list)


class EventOccurrence(BaseModel):
    event_url_hash: str
    occurrence_date: date
    title_ja: str
    tokyo_area_en: str | None = None


class EventClassification(BaseModel):
    """Structured AI assist output. Never invents dates/coords/fees."""

    is_participatory: bool | None = None
    category_id: str | None = None
    summary_en: str | None = None
    summary_ko: str | None = None
    notes: str | None = None

    @field_validator("category_id")
    @classmethod
    def validate_category(cls, value: str | None) -> str | None:
        allowed = {
            "FOOD_DRINK",
            "SHOPPING",
            "ART_CULTURE",
            "MUSIC",
            "ENTERTAINMENT",
            "SPORTS",
            "TECHNOLOGY",
            "NATURE",
            "FESTIVAL",
            "EDUCATION",
            "LIFESTYLE",
            "COMMUNITY",
            "PUBLIC_SERVICE",
        }
        if value is None:
            return None
        if value not in allowed:
            raise ValueError(f"Unknown category_id: {value}")
        return value


class GeocodeResult(BaseModel):
    address: str
    latitude: float
    longitude: float
    provider: str = "gsi"
    raw: dict[str, Any] = Field(default_factory=dict)


class PipelineResult(BaseModel):
    observations: int = 0
    parsed: int = 0
    candidates: int = 0
    validated: int = 0
    quarantined: int = 0
    canonical: int = 0
    occurrences: int = 0
    canonical_events: list[CanonicalEvent] = Field(default_factory=list)
    quarantined_candidates: list[ValidatedCandidate] = Field(default_factory=list)
