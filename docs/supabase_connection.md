# Supabase Connection Status (Phase 3)

## Target project (from owner)

- Project URL: `https://tkbgiirndrzozjyhszmg.supabase.co`
- Project ref: `tkbgiirndrzozjyhszmg`
- Mode: **db_files_only** (migrations are in repo; remote apply deferred unless owner requests)

## Connection attempt result (2026-12-06)

Cursor Supabase MCP is authenticated to organization **`byki0304`** and can see:

| Project | Ref | Region |
| :--- | :--- | :--- |
| removebg | `nouwdwoxibvjquiusgej` | eu-west-1 |
| byki0304's Project | `dwywogfnywoogqmsdlmr` | ap-southeast-1 |

`get_project(tkbgiirndrzozjyhszmg)` returned **permission denied**.  
CLI `supabase projects list` also lacks an access token in this shell.

## What was wired locally

- Flutter apps default `SUPABASE_URL` → `https://tkbgiirndrzozjyhszmg.supabase.co`
- `supabase/config.toml` `project_id` → `tkbgiirndrzozjyhszmg`
- Anon/service-role keys are **not** committed; pass via `--dart-define` / local `.env`

## Owner actions required to finish connection

Choose one:

1. **Re-auth MCP / CLI** with the Supabase account that owns `tkbgiirndrzozjyhszmg`, then ask the agent to link + (optionally) apply migrations.
2. **Invite `byki0304`** to that project with sufficient permissions, then retry.
3. **Create a new Pick-N-Go project** under org `byki0304` (confirm cost first) and switch the repo URL.

Until then, apps can show the URL but cannot query tables.
