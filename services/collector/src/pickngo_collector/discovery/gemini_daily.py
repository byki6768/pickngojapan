"""Daily Gemini event discovery for Kanto-4 (ADR-007 / ADR-009)."""

from __future__ import annotations

import hashlib
import json
import os
import re
from dataclasses import dataclass, field
from datetime import date, timedelta
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

from pickngo_collector.category_taxonomy import resolve_category_id
from pickngo_collector.connectors.base import ParsedRecord
from pickngo_collector.discovery.area_map import resolve_tokyo_area_code
from pickngo_collector.enrichment.gemini_client import (
    GeminiCallResult,
    GeminiModelFailoverClient,
)

SOURCE_KEY = "gemini_tokyo_daily_discovery"
DEFAULT_PRIORITY = 20
INTERNAL_URL_PREFIX = "https://pickngo.internal/gemini-discovery/"

_SCHEMA_PATH = (
    Path(__file__).resolve().parents[1] / "schemas" / "gemini_daily_events.schema.json"
)


@dataclass
class DiscoveryCostCaps:
    max_prompts_per_day: int = 5
    max_grounded_prompts_per_day: int = 5
    max_events_per_run: int = 200
    use_grounding: bool = True

    @classmethod
    def from_env(cls) -> DiscoveryCostCaps:
        return cls(
            max_prompts_per_day=_env_int("GEMINI_DISCOVERY_MAX_PROMPTS_PER_DAY", 5),
            max_grounded_prompts_per_day=_env_int(
                "GEMINI_DISCOVERY_MAX_GROUNDED_PROMPTS_PER_DAY", 5
            ),
            max_events_per_run=_env_int("GEMINI_DISCOVERY_MAX_EVENTS_PER_RUN", 200),
            use_grounding=_env_bool("GEMINI_DISCOVERY_USE_GROUNDING", True),
        )


@dataclass
class GeminiDailyDiscoveryResult:
    parsed: list[ParsedRecord]
    raw_response: str
    model: str
    prompts_used: int
    grounded: bool
    truncated_to_cap: bool
    notes: list[str] = field(default_factory=list)


class GeminiDailyDiscoverer:
    """One logical daily batch (1–N prompts under cost caps) → ParsedRecord list."""

    def __init__(
        self,
        *,
        client: GeminiModelFailoverClient | None = None,
        caps: DiscoveryCostCaps | None = None,
        today: date | None = None,
    ) -> None:
        self.client = client or GeminiModelFailoverClient(timeout_seconds=90.0)
        self.caps = caps or DiscoveryCostCaps.from_env()
        self.today = today or date.today()

    def run(self) -> GeminiDailyDiscoveryResult:
        if not self.client.is_configured:
            raise RuntimeError("GEMINI_API_KEY is required for daily discovery")

        prompts_budget = max(1, min(self.caps.max_prompts_per_day, 5))
        grounded = self.caps.use_grounding
        if grounded:
            prompts_budget = min(
                prompts_budget, max(1, self.caps.max_grounded_prompts_per_day)
            )

        horizon_end = self.today + timedelta(days=60)
        # Up to five prompts cover Tokyo wards/cities plus Kanagawa / Chiba / Saitama.
        batches = [
            (
                "Tokyo 23 wards",
                "Focus on Tokyo's 23 special wards (区).",
            ),
            (
                "Tokyo 26 cities",
                "Focus on Tokyo's 26 cities (市) in the Tama area.",
            ),
            (
                "Kanagawa 19 cities",
                "Focus on Kanagawa Prefecture's 19 cities (横浜市, 川崎市, 相模原市, 横須賀市, …).",
            ),
            (
                "Chiba 37 cities",
                "Focus on Chiba Prefecture's 37 cities (千葉市, 船橋市, 柏市, 市川市, …).",
            ),
            (
                "Saitama 40 cities",
                "Focus on Saitama Prefecture's 40 cities (さいたま市, 川口市, 所沢市, 越谷市, …).",
            ),
        ][:prompts_budget]

        all_events: list[dict[str, Any]] = []
        notes: list[str] = []
        raw_chunks: list[str] = []
        model_used = ""
        prompts_used = 0

        for label, focus in batches:
            prompt = _build_prompt(
                today=self.today,
                horizon_end=horizon_end,
                focus=focus,
                max_events=max(20, self.caps.max_events_per_run // max(1, len(batches))),
            )
            call = self.client.generate_json(
                prompt,
                use_google_search=grounded,
            )
            prompts_used += 1
            model_used = call.model
            if call.attempts and all("+search" not in a for a in call.attempts[-3:]):
                # Last successful attempt was model-only (grounding quota failover).
                notes.append(f"{label}: completed without live search grounding")
            raw_chunks.append(call.text)
            payload = _parse_json_payload(call.text)
            events = payload.get("events") if isinstance(payload, dict) else None
            if not isinstance(events, list):
                notes.append(f"{label}: invalid payload shape")
                continue
            all_events.extend([e for e in events if isinstance(e, dict)])
            if payload.get("notes"):
                notes.append(str(payload["notes"]))

        truncated = False
        if len(all_events) > self.caps.max_events_per_run:
            all_events = all_events[: self.caps.max_events_per_run]
            truncated = True
            notes.append(f"truncated_to_max_events={self.caps.max_events_per_run}")

        parsed = [_to_parsed_record(item, today=self.today) for item in all_events]
        parsed = [p for p in parsed if p is not None]
        return GeminiDailyDiscoveryResult(
            parsed=parsed,
            raw_response="\n---\n".join(raw_chunks),
            model=model_used,
            prompts_used=prompts_used,
            grounded=grounded,
            truncated_to_cap=truncated,
            notes=notes,
        )


def stable_internal_url(*, title_ja: str, start_date: str, area: str) -> str:
    digest = hashlib.sha256(
        f"{title_ja}|{start_date}|{area}".encode("utf-8")
    ).hexdigest()[:24]
    return f"{INTERNAL_URL_PREFIX}{digest}"


def _build_prompt(
    *,
    today: date,
    horizon_end: date,
    focus: str,
    max_events: int,
) -> str:
    return f"""You are filling a Greater Tokyo (Kanto-4) visitor event index (Pick-N-Go Tokyo).
Find real public events / seasonal attractions visitors can attend in Tokyo,
Kanagawa, Chiba, or Saitama between {today.isoformat()} and {horizon_end.isoformat()}
(inclusive).
{focus}

Return JSON ONLY matching:
{{
  "events": [
    {{
      "title_ja": "string",
      "summary_ja": "string|null",
      "start_date": "YYYY-MM-DD",
      "end_date": "YYYY-MM-DD|null",
      "tokyo_area_code": "e.g. Shinjuku-ku, Yokohama-shi, Chiba-shi, Saitama-shi",
      "venue_name_ja": "string|null",
      "address_ja": "string|null",
      "source_url": "https official page|null",
      "category_id": "one of FOOD_DRINK,SHOPPING,ART_CULTURE,MUSIC,ENTERTAINMENT,SPORTS,TECHNOLOGY,NATURE,FESTIVAL,EDUCATION,LIFESTYLE,COMMUNITY,PUBLIC_SERVICE",
      "is_participatory": true,
      "confidence": 0.0
    }}
  ],
  "notes": "string|null"
}}

Rules:
- Target AT LEAST 15 and at most {max_events} events when possible.
- Include winter illuminations (category_id=NATURE), markets/marche (SHOPPING or FOOD_DRINK),
  exhibitions, concerts, festivals, museum specials, health/welfare talks (LIFESTYLE),
  community cleanups (COMMUNITY), ward/city public meetings (PUBLIC_SERVICE),
  New Year shrine events, and major venue programs that typically run in this season.
- category_id MUST be one of the 13 IDs listed above (never FAMILY, SEASONAL, or OTHER).
- If an event's exact end date is unknown but it is known to run through this window,
  set a conservative end_date within the window and lower confidence.
- tokyo_area_code MUST be a service-area code for Tokyo 23 wards / 26 cities, or a city in
  Kanagawa (19), Chiba (37), or Saitama (40). Examples: Shinjuku-ku, Hachioji-shi,
  Yokohama-shi, Kawasaki-shi, Chiba-shi, Funabashi-shi, Saitama-shi, Kawaguchi-shi.
- Do NOT invent admission fees, opening hours, or travel times.
- If unsure of an official URL, set source_url to null (do not invent domains).
- Prefer Japanese official titles (title_ja).
- Dates must fall within {today.isoformat()} .. {horizon_end.isoformat()}.
- Returning an empty events array is only allowed if you truly find nothing; explain in notes.
"""


def _parse_json_payload(text: str) -> dict[str, Any]:
    text = text.strip()
    try:
        data = json.loads(text)
        if isinstance(data, dict):
            return data
    except json.JSONDecodeError:
        pass
    match = re.search(r"\{[\s\S]*\}", text)
    if not match:
        return {}
    try:
        data = json.loads(match.group(0))
        return data if isinstance(data, dict) else {}
    except json.JSONDecodeError:
        return {}


def _to_parsed_record(item: dict[str, Any], *, today: date) -> ParsedRecord | None:
    title = str(item.get("title_ja") or "").strip()
    start = str(item.get("start_date") or "").strip()
    if not title or not start:
        return None
    end = str(item.get("end_date") or start).strip() or start
    area_raw = str(item.get("tokyo_area_code") or "").strip()
    area = resolve_tokyo_area_code(area_raw) or area_raw or None
    url = str(item.get("source_url") or "").strip() or None
    if url and not _looks_like_http_url(url):
        url = None
    if not url:
        url = stable_internal_url(
            title_ja=title, start_date=start, area=area or "Tokyo"
        )
    summary = item.get("summary_ja")
    summary_ja = str(summary).strip() if summary else None
    venue = item.get("venue_name_ja")
    address = item.get("address_ja")
    category_id = resolve_category_id(
        str(item.get("category_id") or "") or None,
        title_ja=title,
        summary_ja=summary_ja,
    )
    return ParsedRecord(
        title_ja=title,
        source_url=url,
        published_at=start,
        start_date=start,
        end_date=end,
        summary_ja=summary_ja,
        venue_name_ja=str(venue).strip() if venue else None,
        category_label=category_id,
        is_participatory=item.get("is_participatory")
        if isinstance(item.get("is_participatory"), bool)
        else None,
        raw={
            "tokyo_area_code": area,
            "address": str(address).strip() if address else None,
            "category_id": category_id,
            "confidence": item.get("confidence"),
            "discovery": "gemini_daily",
            "as_of": today.isoformat(),
        },
    )


def _looks_like_http_url(url: str) -> bool:
    parsed = urlparse(url)
    return parsed.scheme in {"http", "https"} and bool(parsed.netloc)


def _env_int(name: str, default: int) -> int:
    raw = os.environ.get(name, "").strip()
    if not raw:
        return default
    try:
        return max(0, int(raw))
    except ValueError:
        return default


def _env_bool(name: str, default: bool) -> bool:
    raw = os.environ.get(name, "").strip().lower()
    if not raw:
        return default
    return raw in {"1", "true", "yes", "on"}


def load_schema_document() -> dict[str, Any]:
    return json.loads(_SCHEMA_PATH.read_text(encoding="utf-8"))
