"""Robots.txt compliance gate (bootstrap stub).

Phase 1 will implement full RobotsComplianceChecker caching, Crawl-delay
enforcement, and SSRF-safe fetch integration.
"""

from __future__ import annotations

DEFAULT_USER_AGENT = "PickNGoTokyoBot/1.0"
MIN_REQUEST_INTERVAL_SECONDS = 1.5


class RobotsComplianceChecker:
    """Placeholder compliance checker. Network checks are not enabled yet."""

    def __init__(self, user_agent: str = DEFAULT_USER_AGENT) -> None:
        self.user_agent = user_agent
        self.min_interval_seconds = MIN_REQUEST_INTERVAL_SECONDS

    def is_bootstrap_ready(self) -> bool:
        """Return True when the checker module is importable and configured."""
        return bool(self.user_agent) and self.min_interval_seconds >= 1.5
