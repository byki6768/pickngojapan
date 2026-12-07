# Google News robots.txt findings (2026-12-07)

## Can we “fix Google’s robots.txt”?

**No.** `robots.txt` is published by Google. Third parties cannot edit it.
Pick-N-Go upgrades **our** compliance checker and catalog status; we never bypass Disallow.

## Root cause

For `User-agent: *` (includes `PickNGoTokyoBot/1.0`):

```
Disallow: /
Allow: /$
Allow: /?
Allow: /home$
Allow: /home?
Allow: /home/
Allow: /topics/
Allow: /publications/
Allow: /stories/
...
```

| URL | Allowed? | Why |
| :--- | :--- | :--- |
| `https://news.google.com/` | Yes | `Allow: /$` |
| `https://news.google.com/?hl=ja…` | Yes | `Allow: /?` |
| `https://news.google.com/topics/…` | Yes | `Allow: /topics/` |
| `https://news.google.com/rss` | **No** | Falls under `Disallow: /` |
| `https://news.google.com/rss/search?q=…` | **No** | Path `/rss/search` not in Allow list |

So the **search RSS feeds we registered are correctly blocked**. Spoofing `Googlebot` is forbidden.

## Collector upgrades

1. Richer `RobotsDecision` (`detail`, `robots_url`, host).
2. Google News advisory helper: detect `/rss` paths and explain Disallow.
3. Catalog: `google_news_*` remain **RESTRICTED** / inactive.
4. Alternate channels: Tokyo Open Data / municipal CKAN CSV (CC BY), discovery pipeline.

## Alternate channel activation (2026-12-07)

| Channel | Status | Notes |
| :--- | :--- | :--- |
| Google News RSS | RESTRICTED | robots Disallow `/rss` — never bypass |
| Yahoo News RSS | RESTRICTED | robots allow; **ToS** blocks app reuse |
| Tokyo / ward Open Data CSV | APPROVED | `open_data_csv` adapter; event-list filter |

Discovery: `scripts/run_channel_discovery.py` → `source_catalog/discovery/`  
Materialize: `scripts/materialize_opendata_sources.py` → `opendata_sources/` + `supabase/seed/04_opendata_crawl_sources.sql`

## What would unblock Google News RSS?

Only Google changing `robots.txt` to Allow `/rss` (or a dedicated partner feed). Until then, use other approved channels.
