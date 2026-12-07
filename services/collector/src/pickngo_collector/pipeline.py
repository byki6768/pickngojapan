"""Six-stage offline event pipeline (Phase 2).

Live source activation is intentionally out of scope. Callers feed fixture or
already-fetched payloads. Approval gates remain enforced by ConnectorConfig.
"""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone
from urllib.parse import urlparse

from pickngo_collector.category_taxonomy import resolve_category_id
from pickngo_collector.connectors.base import BaseConnector, ParsedRecord
from pickngo_collector.deduplicator import EventDeduplicator, SOURCE_PRIORITY
from pickngo_collector.enrichment.gemini_boundary import GeminiEnrichmentBoundary
from pickngo_collector.geocoding.gsi import GsiGeocoder
from pickngo_collector.models import (
    CanonicalEvent,
    EventCandidate,
    EventOccurrence,
    PipelineResult,
    SourceObservation,
    ValidatedCandidate,
)
from pickngo_collector.quality import grade_event

INITIAL_LOAD_DAYS = 60


class EventPipeline:
    def __init__(
        self,
        *,
        deduplicator: EventDeduplicator | None = None,
        enricher: GeminiEnrichmentBoundary | None = None,
        geocoder: GsiGeocoder | None = None,
        today: date | None = None,
    ) -> None:
        self.deduplicator = deduplicator or EventDeduplicator()
        self.enricher = enricher or GeminiEnrichmentBoundary()
        self.geocoder = geocoder
        self.today = today or datetime.now(timezone.utc).astimezone().date()

    def run_from_raw(
        self,
        *,
        source_key: str,
        adapter_type: str,
        raw_payload: str,
        connector: BaseConnector,
        source_priority: int | None = None,
        default_area: str | None = None,
    ) -> PipelineResult:
        observation = SourceObservation(
            source_key=source_key,
            fetched_at=datetime.now(timezone.utc),
            raw_payload=raw_payload,
            adapter_type=adapter_type,
        )
        parsed = connector.parse(raw_payload)
        return self.run_parsed(
            observation=observation,
            parsed=parsed,
            source_priority=source_priority,
            default_area=default_area,
        )

    def run_parsed(
        self,
        *,
        observation: SourceObservation,
        parsed: list[ParsedRecord],
        source_priority: int | None = None,
        default_area: str | None = None,
    ) -> PipelineResult:
        priority = source_priority
        if priority is None:
            priority = SOURCE_PRIORITY.get(observation.source_key, 50)

        candidates: list[EventCandidate] = []
        for record in parsed:
            candidate = self._to_candidate(
                observation=observation,
                record=record,
                source_priority=priority,
                default_area=default_area,
            )
            classification = self.enricher.enrich(candidate)
            candidate = self.enricher.apply(candidate, classification)
            candidates.append(candidate)

        # Validate (incl. 60-day horizon) before GSI geocode so bulk Open Data
        # CSVs do not issue thousands of lookups for expired rows.
        validated: list[ValidatedCandidate] = []
        quarantined: list[ValidatedCandidate] = []
        for candidate in candidates:
            item = self.validate_candidate(candidate)
            if not item.is_valid:
                quarantined.append(item)
                continue
            if self.geocoder and item.address and item.latitude is None:
                geo = self.geocoder.geocode(item.address)
                if geo is not None:
                    item.latitude = geo.latitude
                    item.longitude = geo.longitude
            validated.append(item)

        canonical = self.deduplicator.deduplicate(list(validated))
        graded: list[CanonicalEvent] = []
        for event in canonical:
            event.quality_grade = grade_event(event)
            graded.append(event)

        occurrences = self.expand_occurrences(graded)

        return PipelineResult(
            observations=1,
            parsed=len(parsed),
            candidates=len(candidates),
            validated=len(validated),
            quarantined=len(quarantined),
            canonical=len(graded),
            occurrences=len(occurrences),
            canonical_events=graded,
            quarantined_candidates=quarantined,
        )

    def validate_candidate(self, candidate: EventCandidate) -> ValidatedCandidate:
        data = candidate.model_dump()
        if not candidate.title_ja.strip():
            return ValidatedCandidate(
                **data,
                is_valid=False,
                quarantine_reason="missing_title",
            )
        if not candidate.source_url.strip() or not self._looks_like_url(candidate.source_url):
            return ValidatedCandidate(
                **data,
                is_valid=False,
                quarantine_reason="invalid_source_url",
            )
        if candidate.start_date is None:
            return ValidatedCandidate(
                **data,
                is_valid=False,
                quarantine_reason="missing_start_date",
            )
        end = candidate.end_date or candidate.start_date
        if end < candidate.start_date:
            return ValidatedCandidate(
                **data,
                is_valid=False,
                quarantine_reason="end_date_before_start_date",
            )

        # Sliding cleanup window: drop events that already ended 3+ days ago.
        retention_floor = self.today - timedelta(days=3)
        if end < retention_floor:
            return ValidatedCandidate(
                **data,
                is_valid=False,
                quarantine_reason="ended_before_retention_window",
            )

        horizon_end = self.today + timedelta(days=INITIAL_LOAD_DAYS)
        if candidate.start_date > horizon_end:
            return ValidatedCandidate(
                **data,
                is_valid=False,
                quarantine_reason="outside_initial_60_day_window",
            )

        data["end_date"] = end
        return ValidatedCandidate(**data, is_valid=True, quarantine_reason=None)

    def expand_occurrences(self, events: list[CanonicalEvent]) -> list[EventOccurrence]:
        occurrences: list[EventOccurrence] = []
        for event in events:
            current = event.start_date
            while current <= event.end_date:
                occurrences.append(
                    EventOccurrence(
                        event_url_hash=event.source_url_hash,
                        occurrence_date=current,
                        title_ja=event.title_ja,
                        tokyo_area_en=event.tokyo_area_en,
                    )
                )
                current += timedelta(days=1)
                # Safety cap for long ranges in offline tests.
                if len(occurrences) > 5000:
                    return occurrences
        return occurrences

    def _to_candidate(
        self,
        *,
        observation: SourceObservation,
        record: ParsedRecord,
        source_priority: int,
        default_area: str | None,
    ) -> EventCandidate:
        start = self._parse_date(record.start_date) or self._parse_date(record.published_at)
        end = self._parse_date(record.end_date) or start
        missing: list[str] = []
        if start is None:
            missing.append("start_date")
        category_id = None
        area = default_area
        address = record.venue_name_ja
        latitude = None
        longitude = None
        raw_category: str | None = None
        if isinstance(record.raw, dict):
            maybe_category = record.raw.get("category_id")
            if isinstance(maybe_category, str):
                raw_category = maybe_category
            raw_area = record.raw.get("tokyo_area_code")
            if isinstance(raw_area, str) and raw_area.strip():
                area = raw_area.strip()
            raw_address = record.raw.get("address")
            if isinstance(raw_address, str) and raw_address.strip():
                address = raw_address.strip()
            try:
                if record.raw.get("latitude") not in (None, ""):
                    latitude = float(str(record.raw.get("latitude")))
                if record.raw.get("longitude") not in (None, ""):
                    longitude = float(str(record.raw.get("longitude")))
            except (TypeError, ValueError):
                latitude = None
                longitude = None
        if raw_category is None and record.category_label:
            raw_category = record.category_label
        category_id = resolve_category_id(
            raw_category,
            title_ja=record.title_ja,
            summary_ja=record.summary_ja,
        )
        if not address and area:
            # Provisional Tokyo-scoped query string for free GSI geocoding.
            address = f"東京都 {area}"
        return EventCandidate(
            source_key=observation.source_key,
            adapter_type=observation.adapter_type,
            title_ja=record.title_ja,
            source_url=record.source_url,
            summary_ja=record.summary_ja,
            start_date=start,
            end_date=end,
            tokyo_area_en=area,
            venue_name_ja=record.venue_name_ja,
            address=address,
            latitude=latitude,
            longitude=longitude,
            is_participatory=record.is_participatory,
            category_id=category_id,
            missing_fields=missing,
            source_priority=source_priority,
        )

    @staticmethod
    def _parse_date(value: str | None) -> date | None:
        if not value:
            return None
        text = value.strip()
        # ISO date
        try:
            return date.fromisoformat(text[:10])
        except ValueError:
            pass
        # Municipal Open Data often uses YYYY/M/D or YYYY/MM/DD
        for fmt in ("%Y/%m/%d", "%Y/%-m/%-d", "%Y-%m-%d", "%Y%m%d"):
            try:
                # %-m is Unix-only; emulate flexible slash dates below.
                if fmt == "%Y/%-m/%-d":
                    continue
                stamp = text[:10] if fmt != "%Y%m%d" else text[:8]
                return datetime.strptime(stamp, fmt).date()
            except ValueError:
                continue
        slash = text.replace(".", "/").split(" ")[0]
        parts = slash.split("/")
        if len(parts) == 3 and all(p.isdigit() for p in parts):
            try:
                year, month, day = (int(parts[0]), int(parts[1]), int(parts[2]))
                return date(year, month, day)
            except ValueError:
                pass
        # RFC 2822-ish: "Mon, 08 Dec 2025 10:00:00 +0900"
        months = {
            "Jan": 1,
            "Feb": 2,
            "Mar": 3,
            "Apr": 4,
            "May": 5,
            "Jun": 6,
            "Jul": 7,
            "Aug": 8,
            "Sep": 9,
            "Oct": 10,
            "Nov": 11,
            "Dec": 12,
        }
        parts = text.replace(",", "").split()
        if len(parts) >= 4 and parts[2] in months:
            try:
                day = int(parts[1])
                year = int(parts[3])
                return date(year, months[parts[2]], day)
            except ValueError:
                return None
        return None

    @staticmethod
    def _looks_like_url(url: str) -> bool:
        # Allow stable internal discovery URLs (Gemini daily fill).
        if url.startswith("https://pickngo.internal/"):
            return True
        parsed = urlparse(url)
        return parsed.scheme in {"http", "https"} and bool(parsed.netloc)
