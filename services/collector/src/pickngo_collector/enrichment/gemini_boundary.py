"""Gemini enrichment boundary (ADR-007).

AI may assist classification/translation only. It must never invent dates,
coordinates, fees, or opening hours. This module validates that contract and
provides an offline rule-based fallback used when no API key is configured.
Live calls walk GEMINI_MODEL_FALLBACK on rate-limit / unavailable models.
"""

from __future__ import annotations

import json
import os
import re
from typing import Any

from pickngo_collector.category_taxonomy import (
    CANONICAL_CATEGORY_IDS,
    infer_category_id,
    normalize_category_id,
)
from pickngo_collector.enrichment.gemini_client import GeminiModelFailoverClient
from pickngo_collector.models import EventCandidate, EventClassification

_PARTICIPATORY_KEYWORDS = (
    "参加",
    "体験",
    "見学",
    "観覧",
    "ワークショップ",
    "フェス",
    "まつり",
    "祭り",
)

_ALLOWED_CATEGORIES = CANONICAL_CATEGORY_IDS
_CATEGORY_PROMPT_LIST = ",".join(sorted(CANONICAL_CATEGORY_IDS))


class GeminiEnrichmentBoundary:
    """Enforces ADR-007 and applies offline or live enrichment."""

    def __init__(self, client: GeminiModelFailoverClient | None = None) -> None:
        self.client = client or GeminiModelFailoverClient()

    def enrich(self, candidate: EventCandidate) -> EventClassification:
        # Default OFF: bulk Open Data CSVs must not call Gemini per row.
        live_flag = os.environ.get("ENABLE_GEMINI_LIVE", "false").strip().lower()
        live_enabled = live_flag in {"1", "true", "yes", "on"}
        if live_enabled and self.client.is_configured:
            try:
                return self.enrich_live(candidate)
            except Exception:  # noqa: BLE001 — fall back to deterministic heuristics
                offline = self.enrich_offline(candidate)
                offline.notes = f"{offline.notes or 'offline_heuristic'};live_failover_exhausted"
                return offline
        return self.enrich_offline(candidate)

    def enrich_offline(self, candidate: EventCandidate) -> EventClassification:
        text = f"{candidate.title_ja} {candidate.summary_ja or ''}"
        is_participatory = any(token in text for token in _PARTICIPATORY_KEYWORDS)
        category_id = infer_category_id(candidate.title_ja, candidate.summary_ja)
        result = EventClassification(
            is_participatory=is_participatory if is_participatory else None,
            category_id=category_id,
            summary_en=None,
            summary_ko=None,
            notes="offline_heuristic",
        )
        self.assert_no_factual_invention(result)
        return result

    def enrich_live(self, candidate: EventCandidate) -> EventClassification:
        prompt = (
            "Classify this Tokyo event for a non-profit index. "
            "Return JSON only with keys: is_participatory (bool|null), "
            f"category_id (one of {_CATEGORY_PROMPT_LIST} or null), "
            "summary_en (short string|null), summary_ko (short string|null). "
            "Do NOT invent dates, coordinates, fees, or opening hours.\n\n"
            f"title_ja: {candidate.title_ja}\n"
            f"summary_ja: {candidate.summary_ja or ''}\n"
            f"venue_ja: {candidate.venue_name_ja or ''}\n"
            f"area: {candidate.tokyo_area_en or ''}\n"
        )
        call = self.client.generate_text(prompt)
        payload = self._parse_json_object(call.text)
        category = payload.get("category_id")
        if isinstance(category, str):
            category = normalize_category_id(category)
        else:
            category = None
        if category is None:
            category = infer_category_id(candidate.title_ja, candidate.summary_ja)
        participatory = payload.get("is_participatory")
        if not isinstance(participatory, bool):
            participatory = None
        summary_en = payload.get("summary_en")
        summary_ko = payload.get("summary_ko")
        if not isinstance(summary_en, str) or not summary_en.strip():
            summary_en = None
        if not isinstance(summary_ko, str) or not summary_ko.strip():
            summary_ko = None
        result = EventClassification(
            is_participatory=participatory,
            category_id=category,
            summary_en=summary_en,
            summary_ko=summary_ko,
            notes=f"live_gemini:{call.model}",
        )
        self.assert_no_factual_invention(result)
        return result

    def apply(
        self,
        candidate: EventCandidate,
        classification: EventClassification | None = None,
    ) -> EventCandidate:
        classification = classification or self.enrich(candidate)
        data = candidate.model_dump()
        if classification.is_participatory is not None and candidate.is_participatory is None:
            data["is_participatory"] = classification.is_participatory
        if classification.category_id and not candidate.category_id:
            data["category_id"] = classification.category_id
        if classification.summary_en:
            data["summary_en"] = classification.summary_en
        if classification.summary_ko:
            data["summary_ko"] = classification.summary_ko
        return EventCandidate(**data)

    @staticmethod
    def assert_no_factual_invention(classification: EventClassification) -> None:
        # Contract marker for ADR-007: enrichment payloads must stay non-factual.
        forbidden = {"start_date", "end_date", "latitude", "longitude", "fee", "hours"}
        extras = set(classification.model_dump(exclude_none=True)) & forbidden
        if extras:
            raise ValueError(f"Gemini enrichment invented factual fields: {sorted(extras)}")

    @staticmethod
    def _parse_json_object(text: str) -> dict[str, Any]:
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
