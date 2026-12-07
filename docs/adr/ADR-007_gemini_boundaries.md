# ADR-007 — Gemini boundaries (amended 2026-12-07)

## Status

**Accepted** (amended). Human approval 2026-12-07: daily Gemini discovery may **write** events to fill content gaps.

## Context

Google News RSS and Yahoo RSS are unavailable (robots / ToS). Open Data + pilots leave many of the 49 areas thin. Content scarcity blocks the product.

## Decision

1. **Allowed — daily discovery (new):** Once per day, server-side Gemini may search (optional Google Search grounding) for Tokyo-49 events in the next 60 days and upsert canonical rows under crawl source `gemini_tokyo_daily_discovery` (`adapter_type=ai_assisted`).
2. **Priority merge (binding):** When the same event is also present from **pilot HTML**, **PR TIMES**, or **metro / municipal Open Data CSV**, those sources **win** on factual fields (title, dates, venue, coords, URL). Gemini must not overwrite them.
3. **Still forbidden for Gemini as sole authority:** inventing **fees**, **opening hours**, **travel durations**, and **permission_status**. Coordinates from Gemini are soft hints only; GSI may refine when an address exists.
4. **Enrichment (unchanged role):** Classification / translation assist remains optional and non-authoritative for facts.
5. **Cost caps (binding):** Env-enforced max prompts / grounded prompts / events per run (see `.env.example`). Cron must no-op when caps would be exceeded.

## Consequences

- Gemini-sourced rows use lower `crawl_sources.priority` (default **20**) and quality typically **C**.
- Dedup + preferential store skip or demote Gemini when a higher-priority source already covers the event.
- Zero-Cost default is relaxed for this **bounded** daily paid call; not a license for unbounded AI crawl.
