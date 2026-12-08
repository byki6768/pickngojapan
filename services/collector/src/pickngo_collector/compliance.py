"""Robots.txt compliance gate for the Pick-N-Go collector."""

from __future__ import annotations

import time
from dataclasses import dataclass, field
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from typing import Protocol
from urllib.parse import urlparse
from urllib.robotparser import RobotFileParser

DEFAULT_USER_AGENT = "PickNGoTokyoBot/1.0"
# Site-politeness default (human policy 2026-12-08): at least 8 seconds between requests.
MIN_REQUEST_INTERVAL_SECONDS = 8.0


class HttpGetResponse(Protocol):
    status_code: int
    text: str
    headers: dict[str, str]


class HttpGetter(Protocol):
    def get(self, url: str, headers: dict[str, str] | None = None) -> HttpGetResponse:
        """Perform an HTTP GET and return a simple response object."""


@dataclass
class RobotsDecision:
    allowed: bool
    reason: str
    crawl_delay_seconds: float | None = None
    robots_url: str | None = None
    host: str | None = None
    detail: str | None = None


def diagnose_google_news_url(target_url: str) -> str | None:
    """Explain Google News RSS blocks (advisory only; does not change allow/deny)."""
    parsed = urlparse(target_url)
    host = parsed.netloc.lower()
    if "news.google." not in host:
        return None
    path = parsed.path or "/"
    if path == "/rss" or path.startswith("/rss/"):
        return (
            "Google News robots.txt Disallow:/ for User-agent:*; "
            "Allow lists do not include /rss paths. RSS/search feeds cannot be fetched "
            "without bypassing robots (forbidden). Prefer Open Data / municipal CSV."
        )
    return None


@dataclass
class _CachedRobots:
    parser: RobotFileParser | None
    fetched_at: float
    blocked_all: bool
    crawl_delay_seconds: float | None
    raw_status: int


@dataclass
class RobotsComplianceChecker:
    """Cache robots.txt per host and enforce delay / User-Agent rules."""

    user_agent: str = DEFAULT_USER_AGENT
    min_interval_seconds: float = MIN_REQUEST_INTERVAL_SECONDS
    cache_ttl_seconds: float = 3600.0
    http_getter: HttpGetter | None = None
    _cache: dict[str, _CachedRobots] = field(default_factory=dict)
    _last_request_at: dict[str, float] = field(default_factory=dict)

    def is_bootstrap_ready(self) -> bool:
        return bool(self.user_agent) and self.min_interval_seconds >= 8.0

    def request_headers(self) -> dict[str, str]:
        return {"User-Agent": self.user_agent}

    def robots_url_for(self, target_url: str) -> str:
        parsed = urlparse(target_url)
        if parsed.scheme not in {"http", "https"} or not parsed.netloc:
            raise ValueError(f"Unsupported URL for robots check: {target_url}")
        return f"{parsed.scheme}://{parsed.netloc}/robots.txt"

    def can_fetch(self, target_url: str, *, now: float | None = None) -> RobotsDecision:
        """Return whether crawling target_url is allowed for our User-Agent."""
        target_url = str(target_url)
        host = urlparse(target_url).netloc.lower()
        entry = self._get_or_fetch_robots(target_url, now=now)

        if entry.blocked_all:
            return RobotsDecision(
                allowed=False,
                reason=f"robots.txt HTTP {entry.raw_status} treated as full disallow",
                crawl_delay_seconds=None,
            )

        assert entry.parser is not None
        allowed = entry.parser.can_fetch(self.user_agent, target_url)
        delay = self.effective_delay_seconds(host)
        robots_url = self.robots_url_for(target_url)
        advisory = diagnose_google_news_url(target_url)
        if not allowed:
            reason = "Disallow rule matched for User-Agent"
            if advisory:
                reason = f"{reason}. {advisory}"
            return RobotsDecision(
                allowed=False,
                reason=reason,
                crawl_delay_seconds=delay,
                robots_url=robots_url,
                host=host,
                detail=advisory,
            )
        return RobotsDecision(
            allowed=True,
            reason="Allowed by robots.txt",
            crawl_delay_seconds=delay,
            robots_url=robots_url,
            host=host,
            detail=advisory,
        )

    def effective_delay_seconds(self, host: str) -> float:
        entry = self._cache.get(host.lower())
        declared = entry.crawl_delay_seconds if entry else None
        if declared is None:
            return self.min_interval_seconds
        return max(self.min_interval_seconds, float(declared))

    def wait_if_needed(self, target_url: str, *, now: float | None = None) -> float:
        """Sleep (or compute sleep) to honor per-host rate limit. Returns waited seconds."""
        host = urlparse(target_url).netloc.lower()
        current = time.monotonic() if now is None else now
        delay = self.effective_delay_seconds(host)
        last = self._last_request_at.get(host)
        waited = 0.0
        if last is not None:
            elapsed = current - last
            if elapsed < delay:
                waited = delay - elapsed
                if now is None:
                    time.sleep(waited)
        if now is None:
            self._last_request_at[host] = time.monotonic()
        else:
            self._last_request_at[host] = current + waited
        return waited

    def mark_requested(self, target_url: str, *, at: float | None = None) -> None:
        host = urlparse(target_url).netloc.lower()
        self._last_request_at[host] = time.monotonic() if at is None else at

    def load_robots_text(
        self,
        robots_url: str,
        body: str,
        *,
        status_code: int = 200,
        now: float | None = None,
    ) -> None:
        """Load robots.txt from a fixture/string (no network)."""
        host = urlparse(robots_url).netloc.lower()
        if status_code in {401, 403}:
            self._cache[host] = _CachedRobots(
                parser=None,
                fetched_at=time.monotonic() if now is None else now,
                blocked_all=True,
                crawl_delay_seconds=None,
                raw_status=status_code,
            )
            return

        parser = RobotFileParser()
        parser.parse(body.splitlines())
        delay = parser.crawl_delay(self.user_agent)
        self._cache[host] = _CachedRobots(
            parser=parser,
            fetched_at=time.monotonic() if now is None else now,
            blocked_all=False,
            crawl_delay_seconds=float(delay) if delay is not None else None,
            raw_status=status_code,
        )

    def _get_or_fetch_robots(
        self, target_url: str, *, now: float | None = None
    ) -> _CachedRobots:
        host = urlparse(target_url).netloc.lower()
        current = time.monotonic() if now is None else now
        cached = self._cache.get(host)
        if cached and (current - cached.fetched_at) < self.cache_ttl_seconds:
            return cached

        robots_url = self.robots_url_for(target_url)
        if self.http_getter is None:
            # Offline-safe default: allow until robots are explicitly loaded/fetched.
            parser = RobotFileParser()
            parser.parse([])
            entry = _CachedRobots(
                parser=parser,
                fetched_at=current,
                blocked_all=False,
                crawl_delay_seconds=None,
                raw_status=0,
            )
            self._cache[host] = entry
            return entry

        response = self.http_getter.get(robots_url, headers=self.request_headers())
        if response.status_code in {401, 403}:
            entry = _CachedRobots(
                parser=None,
                fetched_at=current,
                blocked_all=True,
                crawl_delay_seconds=None,
                raw_status=response.status_code,
            )
            self._cache[host] = entry
            return entry

        if response.status_code >= 400:
            # Missing robots.txt => allow, still enforce min delay.
            parser = RobotFileParser()
            parser.parse([])
            entry = _CachedRobots(
                parser=parser,
                fetched_at=current,
                blocked_all=False,
                crawl_delay_seconds=None,
                raw_status=response.status_code,
            )
            self._cache[host] = entry
            return entry

        self.load_robots_text(
            robots_url,
            response.text,
            status_code=response.status_code,
            now=current,
        )
        return self._cache[host]


def parse_http_date(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        return parsedate_to_datetime(value).astimezone(timezone.utc)
    except (TypeError, ValueError, IndexError):
        return None
