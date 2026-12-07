"""Canonical category normalize / infer helpers."""

from pickngo_collector.category_taxonomy import (
    infer_category_id,
    normalize_category_id,
    resolve_category_id,
)


def test_normalize_canonical_passthrough() -> None:
    assert normalize_category_id("shopping") == "SHOPPING"
    assert normalize_category_id("NATURE") == "NATURE"


def test_normalize_legacy_aliases() -> None:
    assert normalize_category_id("SEASONAL") == "NATURE"
    assert normalize_category_id("FAMILY") == "ENTERTAINMENT"
    assert normalize_category_id("OTHER") is None
    assert normalize_category_id("NOT_A_CATEGORY") is None


def test_infer_shopping_and_nature_keywords() -> None:
    assert infer_category_id("手づくりマーケットin新宿区") == "SHOPPING"
    assert infer_category_id("恵比寿ガーデンプレイス イルミネーション") == "NATURE"
    assert infer_category_id("歌舞伎町クリーン作戦") == "COMMUNITY"
    assert infer_category_id("在宅療養の学習会") == "LIFESTYLE"
    assert infer_category_id("新宿区議会 本会議") == "PUBLIC_SERVICE"


def test_resolve_prefers_raw_then_infers() -> None:
    assert resolve_category_id("SEASONAL", title_ja="マルシェ") == "NATURE"
    assert resolve_category_id(None, title_ja="町田マルシェ") == "SHOPPING"
