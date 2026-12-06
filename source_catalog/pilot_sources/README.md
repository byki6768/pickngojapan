# Phase 0 Pilot Sources (PENDING only)

Pilot municipalities for permission research:

- `Shinjuku-ku`
- `Shibuya-ku`
- `Hachioji-shi`

## Rules

1. Every pilot entry starts as `permission_status: PENDING` and `is_active: false`.
2. AI agents and automation **must not** set `APPROVED` or activate crawlers.
3. Reachability (HTTP 200 / robots Allow) is **not** legal permission to store, translate, redistribute, or mirror images.
4. Human reviewers must fill unanswered legal questions in each YAML and in `docs/phase0_research_notes.md` before any Phase 1 activation request.

## Cadence assumption (S-003)

- RSS / Atom discovery feeds: daily light check
- Official municipal HTML / calendar pages: every 3 days
