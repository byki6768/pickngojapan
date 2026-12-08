"""Unit tests for RobotsComplianceChecker (fixture-based, no live network)."""

from __future__ import annotations

from pathlib import Path

import pytest

from pickngo_collector.compliance import RobotsComplianceChecker
from pickngo_collector.health import repo_root


def _fixture(name: str) -> str:
    return (repo_root() / "tests" / "fixtures" / "robots" / name).read_text(encoding="utf-8")


def test_allows_events_path_and_reads_crawl_delay() -> None:
    checker = RobotsComplianceChecker()
    checker.load_robots_text(
        "https://example.com/robots.txt",
        _fixture("allow_events.txt"),
        status_code=200,
    )
    allowed = checker.can_fetch("https://example.com/events/abc")
    denied = checker.can_fetch("https://example.com/private/secret")
    assert allowed.allowed is True
    assert denied.allowed is False
    # Crawl-delay 2s is raised to the 8.0s politeness floor.
    assert checker.effective_delay_seconds("example.com") == 8.0



def test_http_403_is_treated_as_full_disallow() -> None:
    checker = RobotsComplianceChecker()
    checker.load_robots_text(
        "https://blocked.example/robots.txt",
        "",
        status_code=403,
    )
    decision = checker.can_fetch("https://blocked.example/events")
    assert decision.allowed is False
    assert "403" in decision.reason


def test_wait_if_needed_respects_min_interval_without_sleep_when_now_provided() -> None:
    checker = RobotsComplianceChecker(min_interval_seconds=8.0)
    checker.load_robots_text(
        "https://rate.example/robots.txt",
        "User-agent: *\nAllow: /\n",
        status_code=200,
        now=100.0,
    )
    checker.mark_requested("https://rate.example/page", at=100.0)
    waited = checker.wait_if_needed("https://rate.example/page2", now=100.2)
    assert waited == pytest.approx(7.8)


def test_fixtures_directory_exists() -> None:
    assert Path(repo_root() / "tests" / "fixtures" / "robots").is_dir()
