"""Map Japanese municipality labels to tokyo_areas.code."""

from __future__ import annotations

import csv
from functools import lru_cache
from pathlib import Path


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[5]


@lru_cache(maxsize=1)
def load_area_name_map() -> dict[str, str]:
    path = _repo_root() / "source_catalog" / "municipalities.csv"
    mapping: dict[str, str] = {}
    with path.open(encoding="utf-8") as handle:
        for row in csv.DictReader(handle):
            mapping[row["name_ja"]] = row["code"]
            mapping[row["name_en"]] = row["code"]
            mapping[row["code"]] = row["code"]
            # Common short forms: 新宿 / Shinjuku
            short = row["name_ja"]
            for suffix in ("区", "市"):
                if short.endswith(suffix) and len(short) > 1:
                    mapping[short[: -len(suffix)]] = row["code"]
    return mapping


def resolve_tokyo_area_code(*labels: str | None) -> str | None:
    mapping = load_area_name_map()
    for label in labels:
        if not label:
            continue
        text = label.strip()
        if text in mapping:
            return mapping[text]
        # Prefer longest Japanese municipality label match (e.g. 神奈川県横浜市).
        best_name = ""
        best_code: str | None = None
        for name_ja, code in mapping.items():
            if name_ja.endswith(("区", "市")) and name_ja in text and len(name_ja) > len(
                best_name
            ):
                best_name = name_ja
                best_code = code
        if best_code:
            return best_code
    return None
