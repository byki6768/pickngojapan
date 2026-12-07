"""Persist discovery runs under source_catalog/discovery/."""

from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path

import yaml

from pickngo_collector.discovery.models import DiscoveryRunResult


def discovery_root(repo_root: Path) -> Path:
    path = repo_root / "source_catalog" / "discovery"
    path.mkdir(parents=True, exist_ok=True)
    (path / "runs").mkdir(parents=True, exist_ok=True)
    return path


def save_discovery_run(repo_root: Path, result: DiscoveryRunResult) -> Path:
    root = discovery_root(repo_root)
    stamp = result.ran_at.astimezone(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    out = root / "runs" / f"{stamp}_{result.channel}.json"
    out.write_text(
        json.dumps(result.model_dump(mode="json"), ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    return out


def merge_candidates_yaml(
    repo_root: Path, results: list[DiscoveryRunResult]
) -> Path:
    root = discovery_root(repo_root)
    path = root / "candidates.yaml"
    existing: dict = {"version": 1, "updated_at": None, "candidates": []}
    if path.is_file():
        loaded = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
        if isinstance(loaded, dict):
            existing.update(loaded)
    by_key = {
        item["source_key"]: item
        for item in existing.get("candidates") or []
        if isinstance(item, dict) and item.get("source_key")
    }
    for result in results:
        for candidate in result.candidates:
            by_key[candidate.source_key] = candidate.model_dump(mode="json")
    payload = {
        "version": 1,
        "updated_at": datetime.now(timezone.utc).isoformat(),
        "candidates": sorted(by_key.values(), key=lambda row: row["source_key"]),
    }
    path.write_text(
        yaml.safe_dump(payload, allow_unicode=True, sort_keys=False),
        encoding="utf-8",
    )
    return path
