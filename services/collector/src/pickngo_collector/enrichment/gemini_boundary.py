"""Gemini enrichment boundary (ADR-007).

AI may assist classification/translation only. It must never invent dates,
coordinates, fees, or opening hours. This module validates that contract and
provides an offline rule-based fallback used when no API key is configured.
"""

from __future__ import annotations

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


class GeminiEnrichmentBoundary:
    """Enforces ADR-007 and applies offline heuristic enrichment."""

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

    def apply(self, candidate: EventCandidate, classification: EventClassification) -> EventCandidate:
        self.assert_no_factual_invention(classification)
        data = candidate.model_dump()
        if classification.is_participatory is not None and candidate.is_participatory is None:
            data["is_participatory"] = classification.is_participatory
        if classification.category_id and not candidate.category_id:
            data["category_id"] = classification.category_id
        return EventCandidate.model_validate(data)

    @staticmethod
    def assert_no_factual_invention(classification: EventClassification) -> None:
        # Structured model already excludes date/coord/fee fields.
        # Keep an explicit guard for future schema drift.
        forbidden = {"start_date", "end_date", "latitude", "longitude", "fee", "open_hours"}
        extra = set(getattr(classification, "model_extra", None) or {})
        leaked = forbidden.intersection(extra)
        if leaked:
            raise ValueError(f"AI output invented forbidden fields: {sorted(leaked)}")
