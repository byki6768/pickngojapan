# Alternate channel discovery

Config-first discovery for channels other than Google News RSS.

| Script | Output |
| :--- | :--- |
| `services/collector/scripts/run_channel_discovery.py` | `runs/*_yahoo_rss.json`, `runs/*_tokyo_opendata.json`, `candidates.yaml` |
| `services/collector/scripts/materialize_opendata_sources.py` | `../opendata_sources/*.yaml` (APPROVED event CSVs), `../yahoo_sources/*.yaml` (RESTRICTED), `supabase/seed/04_opendata_crawl_sources.sql` |

Rules:

- Never bypass robots.txt (Google News `/rss` stays blocked).
- Yahoo stays RESTRICTED even when robots allow (RSS ToS).
- Open Data materialization keeps **event-list** CSVs only (タイトル/URL hints).
