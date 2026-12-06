# Phase 0 Research Notes

**Status:** Research complete for human review. **No sources approved or activated.**  
**Date:** 2026-12-06  
**Pilots:** Shinjuku-ku, Shibuya-ku, Hachioji-shi

## 1. Cadence decision (S-003) — confirmed

| Channel | Interval | Notes |
| :--- | :--- | :--- |
| RSS / Atom discovery feeds | Daily light check | Prevent item loss on fast feeds |
| Municipal / venue HTML calendars | Every **3 days** | Aligns with sliding-window batch |

Recorded in `source_catalog/source_registry.yaml`.

## 2. Supabase project (URL only)

- Project URL (public): `https://tkbgiirndrzozjyhszmg.supabase.co`
- Secrets / anon key: **not stored in git**; use local `supabase/.env` in Phase 1
- Remote migrations: deferred until Phase 1 plan confirmation

## 3. Pilot findings summary

### Shinjuku-ku (`city.shinjuku.lg.jp`)

| Check | Result |
| :--- | :--- |
| robots.txt | 200 — Disallow `/koujisoutatsu/`, `/kokuji/`; otherwise Allow |
| sitemap.xml | **404** (HEAD) |
| Copyright / ToS | https://www.city.shinjuku.lg.jp/kusei/about.html — secondary use restricted; personal non-commercial limited use described; beyond private use/citation needs prior contact |
| Open Data ToS | Separate PDF (CC BY compatible) — do not conflate with main site |

**Human blocker:** Whether indexing title/date/URL for a non-profit discovery app requires prior written permission.

### Shibuya-ku (`city.shibuya.tokyo.jp`)

| Check | Result |
| :--- | :--- |
| robots.txt | 200 — Disallow `/search/` and one kokuji path |
| sitemap.xml | 200 |
| Site Policy | https://www.city.shibuya.tokyo.jp/guide/website/list/site_policy.html — copyright held by city; quotation/republication/reproduction requires contacting PR; republication/reproduction prohibited in policy text |
| Open Data | Separate CC BY-compatible terms |

**Human blocker:** Site Policy language is strict on republication; confirm allowed fields (link-only vs stored metadata) before any HTML adapter activation.

### Hachioji-shi (`city.hachioji.tokyo.jp`)

| Check | Result |
| :--- | :--- |
| robots.txt | 200 — Allow `/` + Sitemap, **plus long Disallow list** including many `/event/...` detail paths, `/mobile/`, `/kanri/` |
| Event calendar | https://www.city.hachioji.tokyo.jp/event/event.html — 200 |
| Copyright | https://www.city.hachioji.tokyo.jp/987/p012154.html — unauthorized copy/republication prohibited except as copyright law allows |
| Linking | Generally free if clearly attributed (about-site page) |

**Human blocker:** Even if calendar HTML is reachable, collectors must honor per-URL Disallow entries; prefer allow-listed listing endpoints or Open Data.

## 4. Shared open legal questions (all pilots)

1. For each municipality, is **metadata indexing + outbound official URL** acceptable without a formal license grant?
2. Confirm **image policy**: hotlink only / never / permission-required GCS cache (S-009).
3. Prefer **Open Data / ICS / JSON-LD** over HTML wherever available.
4. No agent may mark `permission_status: APPROVED`.

## 5. Flutter scaffolding

Deferred: Flutter SDK not on PATH at Phase 0 implementation time (`flutter_installing`).  
Revisit when `flutter --version` succeeds — scaffold `apps/mobile` and `apps/admin` without dropping existing l10n / `.env.example`.

## 6. Phase 0 artifacts

- `source_catalog/pilot_sources/*.yaml` (PENDING)
- `tests/unit/test_municipalities_catalog.py`
- `tests/unit/test_pilot_sources_pending.py`
- `docs/phase0_gate.md`
