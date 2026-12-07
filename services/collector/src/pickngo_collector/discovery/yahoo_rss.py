"""Yahoo! News RSS discovery (robots vs Terms of Use are separate gates)."""

from __future__ import annotations

from datetime import datetime, timezone

from pickngo_collector.compliance import RobotsComplianceChecker
from pickngo_collector.discovery.models import DiscoveryCandidate, DiscoveryRunResult
from pickngo_collector.http_fetch import UrllibHttpGetter, build_compliance_checker

# Official category/topic feeds. robots.txt currently allows PickNGoTokyoBot,
# but Yahoo! News RSS terms prohibit building public apps from the feeds.
YAHOO_FEEDS = (
    (
        "yahoo_news_local_category",
        "Yahoo!ニュース 地域カテゴリ RSS",
        "https://news.yahoo.co.jp/rss/categories/local.xml",
    ),
    (
        "yahoo_news_local_topics",
        "Yahoo!ニュース・トピックス 地域 RSS",
        "https://news.yahoo.co.jp/rss/topics/local.xml",
    ),
    (
        "yahoo_news_domestic_category",
        "Yahoo!ニュース 国内カテゴリ RSS",
        "https://news.yahoo.co.jp/rss/categories/domestic.xml",
    ),
)

TOS_NOTE = (
    "Yahoo!ニュース RSS注意事項: 個人利用のみ。ウェブサイト/アプリ等のプログラム作成・公開、"
    "再配信は不可 (https://news.yahoo.co.jp/rss). Robots allow ≠ ToS allow."
)


def discover_yahoo_rss(
    *,
    checker: RobotsComplianceChecker | None = None,
) -> DiscoveryRunResult:
    active = checker or build_compliance_checker(http_getter=UrllibHttpGetter())
    candidates: list[DiscoveryCandidate] = []
    for source_key, title, url in YAHOO_FEEDS:
        decision = active.can_fetch(url)
        candidates.append(
            DiscoveryCandidate(
                channel="yahoo_rss",
                source_key=source_key,
                title=title,
                adapter_type="rss",
                target_url=url,
                publisher="Yahoo! JAPAN News",
                robots_allowed=decision.allowed,
                robots_reason=decision.reason,
                tos_risk=TOS_NOTE,
                # Even if robots allow, ToS blocks app use → do not activate.
                recommended_status="RESTRICTED",
                extra={"tos_url": "https://news.yahoo.co.jp/rss"},
            )
        )
    return DiscoveryRunResult(
        ran_at=datetime.now(timezone.utc),
        channel="yahoo_rss",
        candidates=candidates,
        notes=[
            "Yahoo feeds probed for robots only; catalog stays RESTRICTED due to RSS ToS.",
        ],
    )
