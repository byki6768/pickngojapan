# Path B — Tokyo 49 RSS activation (human gate)

## Status (2026-12-07)

Project owner approved in Cursor chat: **모두 승인합니다 (Google News 49 + PR TIMES)**.

### Applied outcomes

| Channel | Count | Final status | Notes |
| :--- | ---: | :--- | :--- |
| Google News JP search RSS | 49 | **RESTRICTED** / inactive | `news.google.com/robots.txt` `Disallow: /` for `PickNGoTokyoBot/1.0`. Collector **does not** bypass robots. |
| PR TIMES official RDF | 1 | **APPROVED** / active | Date parsing fixed for RSS 1.0 `dc:date`. Upserted ~199 items. |
| Pilot HTML (Shinjuku/Shibuya/Hachioji) | 3 | APPROVED / active | Unchanged |

### allowed_fields (approved feeds)

`title`, `start_date`, `end_date`, `venue_name`, `source_url`, `summary` — no `image_url` (S-009).

## Secrets note

Real keys belong in **`services/collector/.env`** (gitignored), never in committed `.env.example`.

Gemini model failover (when `ENABLE_GEMINI_LIVE=true`):

`gemini-2.5-flash` → `gemini-3.5-flash` → `gemini-neon` → `gemini-argon` → `gemini-hydrogen`

## Follow-up for 49-area coverage

Google News search RSS cannot be fetched under current robots rules. Next discovery options (still require human review):

- Yahoo! JAPAN regional/category RSS
- Municipal Open Data / official HTML calendars per area
- User-configured Google Alerts feeds hosted on domains that allow our bot
