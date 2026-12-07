"""Cross-source event deduplication and priority merge."""

from __future__ import annotations

import hashlib
import re
import unicodedata
from difflib import SequenceMatcher
from urllib.parse import parse_qsl, urlencode, urlparse, urlunparse

from pickngo_collector.models import CanonicalEvent, EventCandidate, QualityGrade

TITLE_SIMILARITY_THRESHOLD = 0.72

# Tracking / noisy query params stripped before hashing.
_STRIP_QUERY_KEYS = {
    "utm_source",
    "utm_medium",
    "utm_campaign",
    "utm_term",
    "utm_content",
    "fbclid",
    "gclid",
    "yclid",
}

_TITLE_PREFIX_RE = re.compile(
    r"^(\s*[\[【「][^\]】」]{0,40}[\]】」]\s*)+",
)

SOURCE_PRIORITY: dict[str, int] = {
    # Deterministic / official channels (win over Gemini on merge).
    "tokyo_metropolitan_government": 100,
    "municipal_official": 100,
    "shinjuku_ku_official_site": 100,
    "shibuya_ku_official_portal": 100,
    "hachioji_shi_official_site": 100,
    "commercial_official": 90,
    "prtimes_official_rss": 85,
    "prtimes": 85,
    # Open Data CSV (metro + municipal event lists)
    "opendata": 80,
    # Restricted / unused discovery channels
    "yahoo_news": 50,
    "google_news": 40,
    # ADR-007 amended: Gemini daily fill — lowest factual priority
    "gemini_tokyo_daily_discovery": 20,
    "gemini": 20,
}

# crawl_sources.priority defaults aligned with product rules (2026-12-07)
PILOT_HTML_PRIORITY = 100
OPENDATA_CSV_PRIORITY = 95
PRTIMES_PRIORITY = 85
GEMINI_DAILY_PRIORITY = 20

# Source keys / adapters treated as authoritative vs Gemini
AUTHORITATIVE_SOURCE_PREFIXES = (
    "shinjuku_ku_official",
    "shibuya_ku_official",
    "hachioji_shi_official",
    "prtimes",
    "opendata_",
    "tokyo_metro",
)


def normalize_url(url: str) -> str:
    parsed = urlparse(url.strip())
    query = [
        (k, v)
        for k, v in parse_qsl(parsed.query, keep_blank_values=True)
        if k.lower() not in _STRIP_QUERY_KEYS
    ]
    normalized = parsed._replace(
        scheme=parsed.scheme.lower(),
        netloc=parsed.netloc.lower(),
        path=parsed.path.rstrip("/") or "/",
        query=urlencode(query, doseq=True),
        fragment="",
    )
    return urlunparse(normalized)


def source_url_hash(url: str) -> str:
    return hashlib.sha256(normalize_url(url).encode("utf-8")).hexdigest()


def normalize_japanese_title(title: str) -> str:
    text = unicodedata.normalize("NFKC", title).strip()
    text = _TITLE_PREFIX_RE.sub("", text)
    text = re.sub(r"\s+", " ", text)
    return text


class EventDeduplicator:
    def __init__(self, similarity_threshold: float = TITLE_SIMILARITY_THRESHOLD) -> None:
        if not 0.0 < similarity_threshold <= 1.0:
            raise ValueError("similarity_threshold must be in (0, 1]")
        self.similarity_threshold = similarity_threshold

    def is_bootstrap_ready(self) -> bool:
        return 0.0 < self.similarity_threshold <= 1.0

    def title_similarity(self, left: str, right: str) -> float:
        a = normalize_japanese_title(left)
        b = normalize_japanese_title(right)
        if not a or not b:
            return 0.0
        return SequenceMatcher(None, a, b).ratio()

    def is_same_event(self, left: EventCandidate, right: EventCandidate) -> bool:
        if source_url_hash(left.source_url) == source_url_hash(right.source_url):
            return True

        if left.start_date is None or right.start_date is None:
            return False
        if left.start_date != right.start_date:
            return False
        if left.tokyo_area_en and right.tokyo_area_en:
            if left.tokyo_area_en != right.tokyo_area_en:
                return False

        similarity = self.title_similarity(left.title_ja, right.title_ja)
        if similarity < self.similarity_threshold:
            return False

        # Guard annual festivals: require venue overlap when both present and titles equal-ish.
        if left.venue_name_ja and right.venue_name_ja:
            venue_sim = self.title_similarity(left.venue_name_ja, right.venue_name_ja)
            if venue_sim < 0.5:
                return False
        return True

    def merge_group(self, group: list[EventCandidate]) -> CanonicalEvent:
        if not group:
            raise ValueError("Cannot merge empty candidate group")

        ranked = sorted(group, key=lambda c: c.source_priority, reverse=True)
        primary = ranked[0]

        def pick_text(*values: str | None) -> str | None:
            for value in values:
                if value and value.strip():
                    return value.strip()
            return None

        def pick_coord(attr: str) -> float | None:
            for candidate in ranked:
                value = getattr(candidate, attr)
                if value is not None:
                    return float(value)
            return None

        dated_starts = [c.start_date for c in ranked if c.start_date is not None]
        dated_ends = [
            (c.end_date or c.start_date) for c in ranked if c.start_date is not None
        ]
        if not dated_starts:
            raise ValueError("Canonical event requires start_date/end_date")
        start = min(dated_starts)
        end = max(dated_ends)

        url = primary.source_url
        return CanonicalEvent(
            title_ja=primary.title_ja,
            source_url=url,
            source_url_hash=source_url_hash(url),
            summary_ja=pick_text(*(c.summary_ja for c in ranked)),
            start_date=start,
            end_date=end,
            tokyo_area_en=pick_text(*(c.tokyo_area_en for c in ranked)),
            venue_name_ja=pick_text(*(c.venue_name_ja for c in ranked)),
            address=pick_text(*(c.address for c in ranked)),
            latitude=pick_coord("latitude"),
            longitude=pick_coord("longitude"),
            is_participatory=any(c.is_participatory for c in ranked if c.is_participatory is not None),
            category_id=pick_text(*(c.category_id for c in ranked)),
            quality_grade=QualityGrade.C,
            source_keys=[c.source_key for c in ranked],
            source_urls=[c.source_url for c in ranked],
        )

    def deduplicate(self, candidates: list[EventCandidate]) -> list[CanonicalEvent]:
        groups: list[list[EventCandidate]] = []
        for candidate in candidates:
            placed = False
            for group in groups:
                if any(self.is_same_event(candidate, existing) for existing in group):
                    group.append(candidate)
                    placed = True
                    break
            if not placed:
                groups.append([candidate])

        canonical: list[CanonicalEvent] = []
        for group in groups:
            # Skip groups that cannot form a dated canonical event.
            if all(c.start_date is None for c in group):
                continue
            # Fill missing end/start within group using any dated member.
            dated = [c for c in group if c.start_date is not None]
            if not dated:
                continue
            try:
                canonical.append(self.merge_group(dated if len(dated) == len(group) else dated))
            except ValueError:
                continue
        return canonical
