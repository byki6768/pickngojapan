"""Discover Yahoo RSS + Tokyo Open Data candidates; persist under source_catalog/discovery/."""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "services" / "collector" / "src"))

from pickngo_collector.discovery.store import (  # noqa: E402
    merge_candidates_yaml,
    save_discovery_run,
)
from pickngo_collector.discovery.tokyo_opendata import discover_tokyo_opendata  # noqa: E402
from pickngo_collector.discovery.yahoo_rss import discover_yahoo_rss  # noqa: E402
from pickngo_collector.http_fetch import UrllibHttpGetter, build_compliance_checker  # noqa: E402


def main() -> int:
    checker = build_compliance_checker(http_getter=UrllibHttpGetter())
    results = [
        discover_yahoo_rss(checker=checker),
        discover_tokyo_opendata(checker=checker, rows=100),
    ]
    paths = []
    for result in results:
        path = save_discovery_run(ROOT, result)
        paths.append(path)
        allowed = sum(1 for c in result.candidates if c.robots_allowed)
        print(
            f"{result.channel}: candidates={len(result.candidates)} "
            f"robots_allowed={allowed} notes={result.notes} -> {path}"
        )
    merged = merge_candidates_yaml(ROOT, results)
    print(f"merged {merged}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
