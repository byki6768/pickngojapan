"""Compliance-gated live HTTP fetch (stdlib only)."""

from __future__ import annotations

import os
from dataclasses import dataclass
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

from pickngo_collector.compliance import (
    DEFAULT_USER_AGENT,
    MIN_REQUEST_INTERVAL_SECONDS,
    HttpGetResponse,
    RobotsComplianceChecker,
)


@dataclass
class _UrllibResponse:
    status_code: int
    text: str
    headers: dict[str, str]


class UrllibHttpGetter:
    """Minimal GET client used by robots checks and approved fetches."""

    def get(self, url: str, headers: dict[str, str] | None = None) -> HttpGetResponse:
        request = Request(url, headers=headers or {"User-Agent": DEFAULT_USER_AGENT})
        try:
            with urlopen(request, timeout=30) as response:  # noqa: S310 — URL gate is robots + approval
                charset = response.headers.get_content_charset() or "utf-8"
                body = response.read().decode(charset, errors="replace")
                header_map = {k: v for k, v in response.headers.items()}
                return _UrllibResponse(
                    status_code=getattr(response, "status", 200),
                    text=body,
                    headers=header_map,
                )
        except HTTPError as exc:
            body = exc.read().decode("utf-8", errors="replace") if exc.fp else ""
            return _UrllibResponse(
                status_code=exc.code,
                text=body,
                headers={k: v for k, v in (exc.headers.items() if exc.headers else [])},
            )


def build_compliance_checker(
    http_getter: UrllibHttpGetter | None = None,
) -> RobotsComplianceChecker:
    raw = os.environ.get("MIN_REQUEST_INTERVAL_SECONDS", "").strip()
    try:
        min_interval = float(raw) if raw else MIN_REQUEST_INTERVAL_SECONDS
    except ValueError:
        min_interval = MIN_REQUEST_INTERVAL_SECONDS
    min_interval = max(min_interval, MIN_REQUEST_INTERVAL_SECONDS)
    return RobotsComplianceChecker(
        http_getter=http_getter or UrllibHttpGetter(),
        min_interval_seconds=min_interval,
    )


def fetch_approved_url(
    url: str,
    *,
    checker: RobotsComplianceChecker | None = None,
) -> str:
    """Fetch ``url`` only when robots.txt allows it for PickNGoTokyoBot/1.0."""
    active = checker or build_compliance_checker()
    decision = active.can_fetch(url)
    if not decision.allowed:
        raise PermissionError(f"robots.txt blocks {url}: {decision.reason}")

    active.wait_if_needed(url)
    getter = active.http_getter or UrllibHttpGetter()
    response = getter.get(url, headers=active.request_headers())
    if response.status_code >= 400:
        raise URLError(f"HTTP {response.status_code} for {url}")
    return response.text
