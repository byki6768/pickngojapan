# Supabase Connection Status (Phase 3+)

## Linked project

| Field | Value |
| :--- | :--- |
| Name | `pickngojapan` |
| Ref | `tkbgiirndrzozjyhszmg` |
| URL | `https://tkbgiirndrzozjyhszmg.supabase.co` |
| Org | `HS Project` (`gucipmizyflcfwonjbwn`) |
| Region | `ap-northeast-2` |
| Status | `ACTIVE_HEALTHY` |
| DB | Postgres 17 |

## Verified via MCP (2026-12-06)

- `list_projects` includes `pickngojapan`
- `list_tables` → **empty** (migrations not applied yet)
- `list_migrations` → **empty**
- Publishable/anon keys retrieved and stored in local `supabase/.env` (gitignored)

## Local wiring

- Flutter default URL: `https://tkbgiirndrzozjyhszmg.supabase.co`
- Repo migrations ready under `supabase/migrations/` (Phase 1–2)
- Seed ready: `supabase/seed/01_tokyo_areas.sql`

## Next (needs explicit approval)

Previous mode was `db_files_only`. To apply schema remotely:

```text
apply_migrations_now
```

That will run Phase 1–2 SQL + seed via MCP (`apply_migration` / SQL) without activating crawl sources.
