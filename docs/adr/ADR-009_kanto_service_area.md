# ADR-009 — Kanto service area (Tokyo / Kanagawa / Chiba / Saitama)

## Status

**Accepted** (2026-12-07). Human approval: expand product geography beyond Tokyo-49 while keeping the brand **Pick-N-Go Tokyo** until a future Japan-wide rename.

## Context

Tokyo Metropolis, Kanagawa, Chiba, and Saitama form one practical living / commuting basin for residents. Limiting Pick-N-Go to Tokyo-49 under-serves native users who routinely cross prefecture borders for events, lodging, and day trips.

## Decision

1. **Service geography (binding):** Canonical area master covers:
   - Tokyo: 23 wards + 26 cities (49) — all picker-visible
   - Kanagawa: all **19** cities (events); picker pills for **population ≥ 100,000** only (**15**)
   - Chiba: all **37** cities (events); picker pills for ≥ 100,000 (**17**)
   - Saitama: all **40** cities (events); picker pills for ≥ 100,000 (**21**)
2. **Prefecture “all” scope:** Selecting e.g. `Kanagawa all` includes events in cities **below** the 100k UI threshold (and any future non-city rows scoped to that prefecture).
3. **Table name:** Keep `public.tokyo_areas` as the physical table (FK / RPC compatibility). Add `prefecture_code`, `population`, `picker_visible`. Treat the name as legacy; product language is “service areas”.
4. **Brand:** UI remains **Pick-N-Go Tokyo** until an explicit Japan-wide rename to Pick-N-Go Japan.
5. **Gemini / collectors:** Discovery and area resolution may target the full Kanto-4 city set; still must not invent fees, hours, travel durations, or `permission_status` (ADR-007).

## Consequences

- Domain invariant “exactly 49 Tokyo areas” is **superseded** by this ADR for product scope.
- Area picker UI uses scope chips + count pills (no checkboxes).
- Seeds / Gemini prompts / `resolve_tokyo_area_code` must load the expanded catalog.
