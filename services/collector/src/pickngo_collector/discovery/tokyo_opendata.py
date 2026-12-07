"""Discover Tokyo metro / municipal Open Data event CSV resources via CKAN."""

from __future__ import annotations

import json
import re
from datetime import datetime, timezone
from typing import Any
from urllib.parse import quote
from urllib.request import Request, urlopen

from pickngo_collector.compliance import DEFAULT_USER_AGENT, RobotsComplianceChecker
from pickngo_collector.discovery.area_map import resolve_tokyo_area_code
from pickngo_collector.discovery.models import DiscoveryCandidate, DiscoveryRunResult
from pickngo_collector.http_fetch import UrllibHttpGetter, build_compliance_checker

CKAN_PACKAGE_SEARCH = (
    "https://catalog.data.metro.tokyo.lg.jp/api/3/action/package_search"
)
METRO_EVENT_CSV = (
    "https://www.opendata.metro.tokyo.lg.jp/suisyoudataset/130001_event.csv"
)


def _slug(text: str) -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9]+", "_", text.strip().lower()).strip("_")
    return cleaned[:48] or "unknown"


def _http_json(url: str) -> dict[str, Any]:
    request = Request(url, headers={"User-Agent": DEFAULT_USER_AGENT})
    with urlopen(request, timeout=45) as response:  # noqa: S310
        return json.loads(response.read().decode("utf-8"))


def discover_tokyo_opendata(
    *,
    checker: RobotsComplianceChecker | None = None,
    rows: int = 100,
) -> DiscoveryRunResult:
    active = checker or build_compliance_checker(http_getter=UrllibHttpGetter())
    ran_at = datetime.now(timezone.utc)
    notes: list[str] = []
    candidates: list[DiscoveryCandidate] = []

    # 1) Metro recommended event CSV (CC BY)
    metro_decision = active.can_fetch(METRO_EVENT_CSV)
    candidates.append(
        DiscoveryCandidate(
            channel="tokyo_opendata",
            source_key="tokyo_metro_event_csv",
            title="東京都イベント一覧 (recommended dataset CSV)",
            adapter_type="open_data_csv",
            target_url=METRO_EVENT_CSV,
            tokyo_area_code=None,
            publisher="Tokyo Metropolitan Government",
            robots_allowed=metro_decision.allowed,
            robots_reason=metro_decision.reason,
            tos_risk="CC-BY open data; preferred channel",
            recommended_status="APPROVED" if metro_decision.allowed else "RESTRICTED",
            extra={"dataset": "t000003d0000000027"},
        )
    )

    # 2) CKAN package_search for イベント
    query = f"{CKAN_PACKAGE_SEARCH}?q={quote('イベント')}&rows={rows}"
    try:
        payload = _http_json(query)
    except Exception as exc:  # noqa: BLE001
        notes.append(f"CKAN search failed: {exc}")
        return DiscoveryRunResult(
            ran_at=ran_at, channel="tokyo_opendata", candidates=candidates, notes=notes
        )

    if not payload.get("success"):
        notes.append("CKAN package_search returned success=false")
        return DiscoveryRunResult(
            ran_at=ran_at, channel="tokyo_opendata", candidates=candidates, notes=notes
        )

    result = payload.get("result") or {}
    notes.append(f"CKAN event package hits={result.get('count')}")
    for pkg in result.get("results") or []:
        org = ((pkg.get("organization") or {}).get("title")) or ""
        area = resolve_tokyo_area_code(org, pkg.get("title"), pkg.get("notes"))
        for res in pkg.get("resources") or []:
            fmt = (res.get("format") or "").upper()
            url = (res.get("url") or "").strip()
            if not url:
                continue
            if fmt not in {"CSV", "XLS", "XLSX"} and not url.lower().endswith(
                (".csv", ".xlsx", ".xls")
            ):
                continue
            decision = active.can_fetch(url)
            key = f"opendata_{_slug(pkg.get('name') or org)}_{_slug(fmt)}"
            candidates.append(
                DiscoveryCandidate(
                    channel="tokyo_opendata",
                    source_key=key,
                    title=f"{pkg.get('title') or pkg.get('name')} ({fmt})",
                    adapter_type="open_data_csv",
                    target_url=url,
                    tokyo_area_code=area,
                    publisher=org or "Tokyo Open Data Catalog",
                    robots_allowed=decision.allowed,
                    robots_reason=decision.reason,
                    tos_risk="Municipal open data via CKAN; verify license per dataset",
                    recommended_status=(
                        "APPROVED" if decision.allowed and fmt == "CSV" else "PENDING"
                    ),
                    extra={
                        "package_name": pkg.get("name"),
                        "format": fmt,
                        "resource_id": res.get("id"),
                    },
                )
            )

    return DiscoveryRunResult(
        ran_at=ran_at, channel="tokyo_opendata", candidates=candidates, notes=notes
    )
