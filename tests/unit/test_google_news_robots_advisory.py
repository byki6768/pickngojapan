from pickngo_collector.compliance import RobotsComplianceChecker, diagnose_google_news_url


def test_diagnose_google_news_rss_paths() -> None:
    assert diagnose_google_news_url(
        "https://news.google.com/rss/search?q=test&hl=ja"
    )
    assert diagnose_google_news_url("https://news.google.com/home") is None


def test_checker_includes_advisory_on_deny() -> None:
    checker = RobotsComplianceChecker()
    checker.load_robots_text(
        "https://news.google.com/robots.txt",
        "\n".join(
            [
                "User-agent: *",
                "Disallow: /",
                "Allow: /$",
                "Allow: /?",
            ]
        ),
    )
    denied = checker.can_fetch("https://news.google.com/rss/search?q=x")
    assert denied.allowed is False
    assert denied.detail
    assert "rss" in (denied.reason or "").lower()
