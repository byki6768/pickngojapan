"""Canonical 13 category IDs (docs/02) plus legacy alias / keyword helpers."""

from __future__ import annotations

CANONICAL_CATEGORY_IDS: frozenset[str] = frozenset(
    {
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
)

# Gemini / legacy collectors historically used non-canonical labels.
_CATEGORY_ALIASES: dict[str, str | None] = {
    "SEASONAL": "NATURE",
    "FAMILY": "ENTERTAINMENT",
    "OTHER": None,
    "MISC": None,
}

# Ordered: first match wins (more specific keywords before broad ones).
_INFER_KEYWORDS: tuple[tuple[str, tuple[str, ...]], ...] = (
    (
        "SHOPPING",
        (
            "マルシェ",
            "マーケット",
            "フリーマーケット",
            "朝市",
            "市場",
            "ポップアップ",
            "セール",
            "物産展",
            "消費生活",
        ),
    ),
    # NOTE: do not add bare "ショップ" — it false-matches ワークショップ.

    (
        "FOOD_DRINK",
        ("グルメ", "飲食", "フード", "試飲", "温泉", "食堂", "カフェ"),
    ),
    (
        "SPORTS",
        ("スポーツ", "テニス", "マラソン", "サッカー", "野球", "体育館"),
    ),
    (
        "NATURE",
        (
            "イルミネーション",
            "ライトアップ",
            "公園",
            "自然",
            "散策",
            "ハイキング",
            "渓谷",
            "湧水",
            "動物園",
            "植物園",
            "温室",
            "いきもの",
        ),
    ),
    (
        "PUBLIC_SERVICE",
        (
            "区議会",
            "市議会",
            "審議会",
            "委員会",
            "定例会",
            "説明会",
            "意見募集",
            "相談会",
            "消防出初",
            "マスタープラン",
            "基本構想",
        ),
    ),
    (
        "LIFESTYLE",
        (
            "健康",
            "福祉",
            "介護",
            "フレイル",
            "療養",
            "難病",
            "認知症",
            "学習会",
        ),
    ),
    (
        "COMMUNITY",
        ("ボランティア", "クリーン", "清掃", "地域活動", "つどい", "町内"),
    ),
    (
        "EDUCATION",
        ("ワークショップ", "セミナー", "講座", "見学", "教育委員会"),
    ),
    (
        "TECHNOLOGY",
        ("テック", "AI", "ガジェット", "IT", "デジタル"),
    ),
    (
        "MUSIC",
        ("ライブ", "コンサート", "音楽", "演奏"),
    ),
    (
        "ART_CULTURE",
        ("美術", "展覧会", "ギャラリー", "ミュージアム", "博物館", "プラネタリウム"),
    ),
    (
        "FESTIVAL",
        ("祭り", "まつり", "花火", "フェス"),
    ),
    (
        "ENTERTAINMENT",
        ("水族館", "遊園地", "ショー", "演劇", "映画"),
    ),
)


def normalize_category_id(value: str | None) -> str | None:
    """Map raw category labels onto the canonical 13 IDs (or None)."""
    if value is None:
        return None
    text = str(value).strip().upper().replace("-", "_").replace(" ", "_")
    if not text:
        return None
    if text in CANONICAL_CATEGORY_IDS:
        return text
    if text in _CATEGORY_ALIASES:
        return _CATEGORY_ALIASES[text]
    return None


def infer_category_id(*texts: str | None) -> str | None:
    """Best-effort category from Japanese title/summary keywords."""
    blob = " ".join(t for t in texts if isinstance(t, str) and t.strip())
    if not blob:
        return None
    for category_id, keywords in _INFER_KEYWORDS:
        if any(token in blob for token in keywords):
            return category_id
    return None


def resolve_category_id(
    raw: str | None,
    *,
    title_ja: str | None = None,
    summary_ja: str | None = None,
) -> str | None:
    """Normalize raw ID; if missing, infer from text."""
    normalized = normalize_category_id(raw)
    if normalized:
        return normalized
    return infer_category_id(title_ja, summary_ja)
