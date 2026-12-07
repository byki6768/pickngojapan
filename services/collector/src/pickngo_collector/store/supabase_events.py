"""Upsert canonical events into Supabase (service-role / SQL helper)."""

from __future__ import annotations

import json
import os
from dataclasses import dataclass
from datetime import date, datetime, timezone
from typing import Any
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

from pickngo_collector.models import CanonicalEvent


@dataclass
class UpsertResult:
    inserted_or_updated: int
    source_links: int
    errors: list[str]


class EventStore:
    """PostgREST upsert using the service-role key (server-side only)."""

    def __init__(
        self,
        *,
        supabase_url: str | None = None,
        service_role_key: str | None = None,
    ) -> None:
        self.supabase_url = (supabase_url or os.environ.get("SUPABASE_URL", "")).rstrip(
            "/"
        )
        self.service_role_key = service_role_key or os.environ.get(
            "SUPABASE_SERVICE_ROLE_KEY", ""
        )

    def is_configured(self) -> bool:
        return bool(self.supabase_url and self.service_role_key)

    def upsert_canonical_events(
        self,
        events: list[CanonicalEvent],
        *,
        source_id: str,
    ) -> UpsertResult:
        if not self.is_configured():
            raise RuntimeError(
                "SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are required for upsert"
            )
        errors: list[str] = []
        upserted = 0
        links = 0
        for event in events:
            row = _event_row(event, source_id=source_id)
            try:
                saved = self._upsert_event(row)
                upserted += 1
                event_id = saved.get("id")
                if event_id:
                    self._link_source(
                        event_id=event_id,
                        source_id=source_id,
                        original_url=event.source_url,
                    )
                    links += 1
            except (HTTPError, URLError, RuntimeError, KeyError, TypeError) as exc:
                errors.append(f"{event.source_url_hash[:12]}: {exc}")
        return UpsertResult(
            inserted_or_updated=upserted, source_links=links, errors=errors
        )

    def list_events_for_preferential_check(
        self, *, start_date: str, limit: int = 500
    ) -> list[dict[str, Any]]:
        """Load recent/horizon events with source priority for Gemini demotion."""
        if not self.is_configured():
            return []
        path = (
            "/rest/v1/events"
            f"?select=id,title_ja,start_date,end_date,source_url_hash,source_id,"
            f"crawl_sources(source_key,priority)"
            f"&start_date=gte.{start_date}&limit={limit}"
        )
        try:
            rows = self._request("GET", path, None)
        except (HTTPError, URLError, RuntimeError):
            return []
        return rows if isinstance(rows, list) else []

    def write_crawl_log(
        self,
        *,
        source_id: str,
        status: str,
        fetched_count: int,
        inserted_count: int,
        merged_count: int = 0,
        error_message: str | None = None,
        duration_ms: int | None = None,
    ) -> None:
        if not self.is_configured():
            raise RuntimeError("EventStore is not configured")
        payload = {
            "source_id": source_id,
            "started_at": datetime.now(timezone.utc).isoformat(),
            "finished_at": datetime.now(timezone.utc).isoformat(),
            "status": status,
            "fetched_count": fetched_count,
            "inserted_count": inserted_count,
            "merged_count": merged_count,
            "error_message": error_message,
            "duration_ms": duration_ms,
        }
        self._request(
            "POST",
            "/rest/v1/crawl_logs",
            payload,
            headers={"Prefer": "return=minimal"},
        )

    def _upsert_event(self, row: dict[str, Any]) -> dict[str, Any]:
        rows = self._request(
            "POST",
            "/rest/v1/events?on_conflict=source_url_hash",
            [row],
            headers={
                "Prefer": "resolution=merge-duplicates,return=representation",
            },
        )
        if not isinstance(rows, list) or not rows:
            raise RuntimeError("events upsert returned empty representation")
        return rows[0]

    def _link_source(self, *, event_id: str, source_id: str, original_url: str) -> None:
        self._request(
            "POST",
            "/rest/v1/event_sources?on_conflict=event_id,source_id",
            [
                {
                    "event_id": event_id,
                    "source_id": source_id,
                    "original_url": original_url,
                    "observed_at": datetime.now(timezone.utc).isoformat(),
                }
            ],
            headers={"Prefer": "resolution=merge-duplicates,return=minimal"},
        )

    def _request(
        self,
        method: str,
        path: str,
        payload: Any,
        *,
        headers: dict[str, str] | None = None,
    ) -> Any:
        body = None if payload is None else json.dumps(payload).encode("utf-8")
        request_headers = {
            "apikey": self.service_role_key,
            "Authorization": f"Bearer {self.service_role_key}",
            "Content-Type": "application/json",
        }
        if headers:
            request_headers.update(headers)
        request = Request(
            f"{self.supabase_url}{path}",
            data=body,
            headers=request_headers,
            method=method,
        )
        try:
            with urlopen(request, timeout=30) as response:  # noqa: S310
                raw = response.read().decode("utf-8")
                if not raw:
                    return None
                return json.loads(raw)
        except HTTPError as exc:
            detail = exc.read().decode("utf-8", errors="replace")
            raise RuntimeError(f"HTTP {exc.code}: {detail}") from exc


def _event_row(event: CanonicalEvent, *, source_id: str) -> dict[str, Any]:
    lat = event.latitude
    lon = event.longitude
    row: dict[str, Any] = {
        "source_id": source_id,
        "source_url": event.source_url,
        "source_url_hash": event.source_url_hash,
        "title_ja": event.title_ja,
        "summary_ja": event.summary_ja,
        "category_id": event.category_id,
        "is_participatory": event.is_participatory,
        "quality_grade": event.quality_grade.value
        if hasattr(event.quality_grade, "value")
        else str(event.quality_grade),
        "start_date": _iso_date(event.start_date),
        "end_date": _iso_date(event.end_date),
        "is_date_only": True,
        "tokyo_area_en": event.tokyo_area_en,
        "venue_name_ja": event.venue_name_ja,
        "address": event.address,
        "latitude": lat,
        "longitude": lon,
        "status": event.status.value if hasattr(event.status, "value") else str(event.status),
        "image_rights_status": "UNKNOWN",
        "updated_at": datetime.now(timezone.utc).isoformat(),
    }
    if lat is not None and lon is not None:
        row["location"] = f"SRID=4326;POINT({lon} {lat})"
    return row


def events_to_sql_values(events: list[CanonicalEvent], *, source_id: str) -> str:
    """Build a SQL VALUES list for MCP / psql upsert without embedding secrets."""
    lines: list[str] = []
    for event in events:
        row = _event_row(event, source_id=source_id)
        lines.append(
            "("
            + ", ".join(
                [
                    _sql_str(row["source_id"]),
                    _sql_str(row["source_url"]),
                    _sql_str(row["source_url_hash"]),
                    _sql_str(row["title_ja"]),
                    _sql_null_str(row.get("summary_ja")),
                    _sql_null_str(row.get("category_id")),
                    "TRUE" if row["is_participatory"] else "FALSE",
                    _sql_str(row["quality_grade"]),
                    _sql_str(row["start_date"]),
                    _sql_str(row["end_date"]),
                    "TRUE",
                    _sql_null_str(row.get("tokyo_area_en")),
                    _sql_null_str(row.get("venue_name_ja")),
                    _sql_str(row["status"]),
                ]
            )
            + ")"
        )
    return ",\n".join(lines)


def _iso_date(value: date) -> str:
    return value.isoformat()


def _sql_str(value: str) -> str:
    return "'" + value.replace("'", "''") + "'"


def _sql_null_str(value: str | None) -> str:
    if value is None:
        return "NULL"
    return _sql_str(value)
