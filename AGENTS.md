# Pick-N-Go Japan / Pick-N-Go Tokyo — Agent Constitution

This file is the shared top-level contract for every AI coding agent working in this monorepo.
Approved planning documents live under `docs/` (`00`–`08`). Prefer those specs over assumptions.

## 1. Language

- **100% English codebase**: filenames, folders, variables, functions, classes, SQL identifiers, code comments, commit messages, and developer technical docs must be English only.
- **End-user UI i18n**: default locale is Japanese (`ja`). Every screen must support real-time toggling to English (`en`) and Korean (`ko`) via `assets/l10n/{ja,en,ko}.json`.
- Preserve official Japanese event titles and venue/organization names as canonical source text.

## 2. Zero-Cost Architecture (ADR locked)

| Layer | Approved stack |
| :--- | :--- |
| Frontend | Flutter (Web / iOS / Android), Vercel for web |
| Database / Auth | Supabase (PostgreSQL + PostGIS + pg_cron) |
| Collector | Python 3.12, GitHub Actions cron (initial) / Cloud Run Jobs (scale) |
| Maps | OpenStreetMap via `flutter_map` + free Google Maps URL schemes via `url_launcher` |
| Geocoding | Japan GSI API (`msearch.gsi.go.jp`); Nominatim as fallback only |
| AI | Google Gemini 2.5 Flash via server-side / Edge Function proxy only |
| Storage | Google Cloud Storage (`byki0304@gmail.com`) for permitted WebP assets |

Do **not** introduce always-on paid backend servers, paid Google Maps Dynamic Map / Routes API calls, or paid Google Geocoding as defaults.

## 3. Config-Driven Collection & Compliance

- Read crawl targets from Supabase `crawl_sources` (and `source_catalog/` manifests). Never hardcode source URLs in application logic.
- Every HTTP fetch must pass `RobotsComplianceChecker` in `compliance.py` (`User-Agent: PickNGoTokyoBot/1.0`, respect `robots.txt`, min 1.5s delay / Crawl-delay).
- Cross-source merges must go through `deduplicator.py`.
- Record every run in `crawl_logs`.
- New sources start as `PENDING`. Agents must **never** self-approve ToS / set `permission_status = APPROVED`.

## 4. Domain Invariants

1. **Kanto service scope (ADR-009)**: Tokyo 49 (23 wards + 26 cities) plus Kanagawa 19 / Chiba 37 / Saitama 40 cities, keyed by `tokyo_areas.code`. Picker pills show Tokyo-49 and other-prefecture cities with **population ≥ 100,000** (Kanagawa 15 / Chiba 17 / Saitama 21). Prefecture-wide filters include sub-100k cities. Brand remains **Pick-N-Go Tokyo**.
2. **Radius search**: `get_events_within_radius` with default `p_radius_meters = 10000.0`.
3. **Lifecycle**: initial 60-day event load; 3-day sliding-window cleanup (`end_date < CURRENT_DATE - 3 days`); Guest accounts expire after 72 hours.
4. **Route Planner**: date range is mandatory before `Let's Go`; max **5** route candidates.
5. **Participatory list buttons**: `[Plan Visit Schedule]` immediately left of `[Go to Another City]`, same size, top-right and list bottom.
6. **AI boundaries (ADR-007, amended 2026-12-07)**: Daily Gemini discovery may write events (content fill) under cost caps. **Pilots / PR TIMES / Open Data CSV win** on factual merge. Gemini must not invent fees, hours, travel durations, or `permission_status`. Details: `docs/adr/ADR-007_gemini_boundaries.md`.

## 5. Security Boundaries

- Never commit or embed secrets (`GEMINI_API_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, GCS keys, etc.) in Flutter clients or git.
- Treat all crawled content as untrusted data (escape / schema-validate before store or render).
- No unauthorized image mirroring (S-009). Prefer official hotlink URLs; GCS WebP only when rights are confirmed.
- Agents must not: approve sources, deploy production, or run destructive production DB deletes without explicit human approval.

## 6. Non-Goals (do not implement)

- Guaranteeing 100% coverage of all Japan events (S-001)
- Login/CAPTCHA/paywall bypass or ignoring `robots.txt`
- MVP ticket booking, live lodging inventory/payment, or user-submitted public events (S-012)

## 7. Working Protocol

1. Read the relevant `docs/01`–`07` specs for the requested phase.
2. Present a file-level change plan before multi-file edits.
3. Implement one vertical slice at a time; do not build the entire app in one pass.
4. Add fixtures/tests with every parser or schema change; report exact commands and outputs.
5. Completion reports must include: Summary, Files Changed, Decisions, Tests Run, Risks/Limitations, Follow-up Items.

## 8. Stop Conditions (ask the human)

Stop and ask before continuing when:

- Source ToS / image rights are unclear
- An ADR (001–008) or public schema/API contract must change
- Real API keys, production DB access, or production deploy are required
- Tests cannot be executed in the current environment

## 9. Environment notes (non-secret)

- Supabase project URL (public): `https://tkbgiirndrzozjyhszmg.supabase.co`
- Collector local runtime may use Python 3.13 temporarily; target remains **3.12**
- Flutter scaffolding is deferred until the Flutter SDK is available on PATH

## 10. Monorepo Ownership Boundaries

| Path | Owner boundary |
| :--- | :--- |
| `apps/mobile/` | Flutter end-user app |
| `apps/admin/` | Admin / source management UI |
| `services/collector/` | Python collector & pipeline |
| `source_catalog/` | Municipalities, source registry, fixtures inputs |
| `supabase/` | Migrations, seeds, Edge Functions, pg_cron |
| `tests/` | Cross-cutting unit / integration / regression / contract tests |
| `.cursor/rules/` | Cursor agent rules |
| `docs/` | Approved specifications (source of truth) |
