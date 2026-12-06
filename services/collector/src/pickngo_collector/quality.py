"""Deterministic event quality grading (A–D)."""

from __future__ import annotations

from pickngo_collector.models import CanonicalEvent, QualityGrade


def grade_event(event: CanonicalEvent) -> QualityGrade:
    has_dates = event.start_date is not None and event.end_date is not None
    has_coords = event.latitude is not None and event.longitude is not None
    has_url = bool(event.source_url)
    has_area = bool(event.tokyo_area_en)

    if not has_dates or not has_url:
        return QualityGrade.D

    if event.is_participatory and has_coords and has_url and has_dates:
        return QualityGrade.A

    if has_dates and has_area:
        return QualityGrade.B

    if has_dates:
        return QualityGrade.C

    return QualityGrade.D
