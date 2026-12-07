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

_CATEGORY_KEYWORDS: dict[str, tuple[str, ...]] = {
    "FOOD_DRINK": ("グルメ", "飲食", "フード", "試飲"),
    "SHOPPING": ("ポップアップ", "セール", "マルシェ"),
    "ART_CULTURE": ("美術", "展覧会", "ギャラリー", "ミュージアム"),
    "MUSIC": ("ライブ", "コンサート", "音楽"),
    "FESTIVAL": ("祭り", "まつり", "花火"),
    "EDUCATION": ("ワークショップ", "講座", "セミナー", "見学"),
    "TECHNOLOGY": ("テック", "AI", "ガジェット", "展示会"),
}

_ALLOWED_CATEGORIES = set(_CATEGORY_KEYWORDS) | {
    "SPORTS",
    "FAMILY",
    "NATURE",
    "SEASONAL",
    "PUBLIC_SERVICE",
    "OTHER",
}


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
        category_id = None
        for category, keywords in _CATEGORY_KEYWORDS.items():
            if any(token in text for token in keywords):
                category_id = category
                break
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
            "category_id (one of FOOD_DRINK,SHOPPING,ART_CULTURE,MUSIC,FESTIVAL,"
            "EDUCATION,TECHNOLOGY,SPORTS,FAMILY,NATURE,SEASONAL,PUBLIC_SERVICE,OTHER or null), "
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
            category = category.strip().upper() or None
            if category not in _ALLOWED_CATEGORIES:
                category = None
        else:
            category = None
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
            notes=f"gemini_live:{call.model}",
        )
        self.assert_no_factual_invention(result)
        return result

    def apply(self, candidate: EventCandidate, classification: EventClassification) -> EventCandidate:
        self.assert_no_factual_invention(classification)
        data = candidate.model_dump()
        if classification.is_participatory is not None and candidate.is_participatory is None:
            data["is_participatory"] = classification.is_participatory
        if classification.category_id and not candidate.category_id:
            data["category_id"] = classification.category_id
        if classification.summary_en and not candidate.summary_ja:
            # Keep Japanese canonical; only fill missing EN/KO on candidate if fields exist later.
            pass
        return EventCandidate.model_validate(data)

    @staticmethod
    def assert_no_factual_invention(classification: EventClassification) -> None:
        forbidden = {"start_date", "end_date", "latitude", "longitude", "fee", "open_hours"}
        extra = set(getattr(classification, "model_extra", None) or {})
        leaked = forbidden.intersection(extra)
        if leaked:
            raise ValueError(f"AI output invented forbidden fields: {sorted(leaked)}")

    @staticmethod
    def _parse_json_object(text: str) -> dict[str, Any]:
        cleaned = text.strip()
        fence = re.search(r"```(?:json)?\s*(\{.*?\})\s*```", cleaned, flags=re.DOTALL)
        if fence:
            cleaned = fence.group(1)
        try:
            data = json.loads(cleaned)
        except json.JSONDecodeError:
            start = cleaned.find("{")
            end = cleaned.rfind("}")
            if start < 0 or end <= start:
                raise
            data = json.loads(cleaned[start : end + 1])
        if not isinstance(data, dict):
            raise ValueError("Gemini JSON root must be an object")
        return data
