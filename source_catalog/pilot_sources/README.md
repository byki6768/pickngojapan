# Pilot Sources

Pilot municipalities:

- `Shinjuku-ku` — **APPROVED** (2026-12-06)
- `Shibuya-ku` — **APPROVED** (2026-12-06)
- `Hachioji-shi` — **APPROVED** (2026-12-06)

## Rules

1. New sources still start as `permission_status: PENDING` and `is_active: false`.
2. AI agents must **not** set `APPROVED` without an explicit human decision in chat/docs.
3. Reachability (HTTP 200 / robots Allow) is **not** legal permission by itself.
4. Approved pilots use `crawl_mode: structured_fields` and exclude image mirroring (S-009).

## Cadence (S-003)

- RSS / Atom: daily light check
- Official municipal HTML / calendar pages: every 3 days
