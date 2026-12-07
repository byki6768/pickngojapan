# AI Pick-N-Go Tokyo — Product Plan

**Status:** Draft for implementation  
**Brand (MVP):** Pick-N-Go Tokyo (final Japan rename deferred)  
**Scope geography:** Kanto-4 (Tokyo 49 + Kanagawa 19 + Chiba 37 + Saitama 40) — ADR-009  
**Date:** 2026-12-07

---

## 1. Source review (5 uploaded assets)

| # | File | Role in product | Summary of analysis |
| :--- | :--- | :--- | :--- |
| A | `intro.mp4` | **Concept only** — do **not** embed on site | Brand story / mood film: playful “pickNgo” identity, sunny leisure vibe, 3D bubbly UI language (orange + teal + cream). Used as art direction reference only. |
| B | `화면1` still (`source_screen1_prefs.png`) | **Screen 1** in runtime order | Preference composer: “Personalized Trips in 3 Seconds”. Three rows — Who / How long / What’s the vibe — each with concrete options + **AI Choice**. Primary CTA: **AI Choice 3-Second Pick!** Soft 3D / neumorphic pills on blurred vacation photo. |
| C | `화면2_pick a city.mp4` | **Screen 2** | City-picking experience (motion). User selects *where* before AI materializes a plan. For Tokyo product this maps to **Kanto area / city pick** (wards·cities pills or map), not Korea destinations. |
| D | `화면3` still (`source_screen3_cards.png`) | **Screen 3** | Result strip: filters (domestic/overseas, time, budget) + **3 recommendation cards** with photo, title, hashtag, **View Details**. |
| E | `화면4` still (`source_screen4_itinerary.png`) | **Screen 4** | Plan detail: hero photo, title + tags, timed stop list, mini map, **Go Now!** CTA. |

### 1.1 Concept DNA to keep

- Playful rounded typography / soft 3D buttons / sparkle accents  
- Orange + teal + cream palette for the **AI path chrome** (distinct from but compatible with the existing teal HUD of “わたしの Pick-N-Go”)  
- Fast path: preferences → place → 3 cards → one itinerary → exit to maps / visit schedule  
- Every row offers an **AI Choice** escape hatch  

### 1.2 What must change for Tokyo

| Concept (KR leisure) | AI Pick-N-Go Tokyo |
| :--- | :--- |
| Beach / palm boardwalk BGs | Tokyo / Kanto urban & leisure photos (Shibuya scramble, Asakusa, Yokohama waterfront, park greenery) — still bright & friendly |
| Jeju / Busan / Gangwon cards | Kanto themes e.g. Shibuya Night, Asakusa Food, Kamakura Nature (or Yokohama Harbor) |
| Domestic / Overseas toggle | **Kanto living-area** scopes (Tokyo / Kanagawa / Chiba / Saitama) — no overseas MVP |
| Invented travel times / fees on cards | **Forbidden** (ADR-007). Show only store-backed events; durations only if computed later by deterministic planner |
| English-only mock copy | ja default + en/ko toggle (HUD: next-locale En→Ko→Ja) |
| Generic “pickNgo” wordmark | **AI Pick-N-Go Tokyo** / product brand **Pick-N-Go Tokyo** |

---

## 2. Product positioning

### 2.1 Two lobby paths (existing app)

| Path | Purpose |
| :--- | :--- |
| **わたしの Pick-N-Go Tokyo** | Manual: When / Where / What → event lists → Route Planner (already shipping) |
| **AI Pick-N-Go Tokyo** | Guided 4-screen funnel below → lands on same event store + optional Route Planner / Google Maps URL schemes |

### 2.2 One-sentence value

> In about three taps, AI Pick-N-Go Tokyo turns “who / how long / vibe + city” into three Kanto day-plan candidates grounded in real `events`, then one itinerary you can open in Maps or schedule.

---

## 3. Runtime flow (mandatory order)

```mermaid
flowchart LR
  Lobby[Lobby AI Pick-N-Go] --> S1[Screen1 Prefs]
  S1 --> S2[Screen2 Pick City]
  S2 --> S3[Screen3 3 Cards]
  S3 --> S4[Screen4 Itinerary]
  S4 --> Exit[Go Now / Plan Visit / OSM list]
```

1. **Screen 1 — Prefs**  
2. **Screen 2 — Pick a city** (replaces `화면2` video with interactive Tokyo/Kanto picker; video is design reference)  
3. **Screen 3 — Three plan cards**  
4. **Screen 4 — Itinerary detail → Go**

`intro.mp4` is **out of flow**.

---

## 4. Screen specifications

### 4.1 Screen 1 — Personalized Trips (prefs)

**Goal:** Capture companion, duration band, vibe (or leave each to AI).

| Row | Options (Tokyo copy) | Notes |
| :--- | :--- | :--- |
| Who | Solo / Couple / Friends / **AI Choice** | Soft multi-select single-choice |
| How long | Day trip / Overnight / Weekend / **AI Choice** | Maps to date range seed (1 / 2 / 3 days) before event query |
| Vibe | Neon Night / Foodie / Temple & Tradition / Nature & Park / **AI Choice** | Maps to UX buckets / taxonomy (ENTERTAINMENT, FOOD_DRINK, FESTIVAL/ART_CULTURE, NATURE, …) |

**CTA:** `AI Choice 3-Second Pick!` — if any row is AI Choice, fill with deterministic stand-in (event density + category fit), then advance to Screen 2.  
**Chrome:** Keep date range visible with **yellow outline** if shown; do not hide inputs on scroll.

### 4.2 Screen 2 — Pick a city (from `화면2` video)

**Goal:** Choose geography inside Kanto-4.

- Prefer **scope chips + half-size pills** already built for manual path (Tokyo 49 + ≥100k cities in other prefectures).  
- Prefetchure “all” includes sub-100k cities for query, pills stay ≥100k.  
- Motion inspiration from the video: playful focus / zoom onto selected city — implement as short Lottie/implicit animation later; MVP can be static picker + confirm.  
- Selection required before Screen 3 (unless AI Choice city = richest ACTIVE event area).

### 4.3 Screen 3 — Three recommendation cards

**Goal:** Show up to **3** distinct theme candidates (≤5 global Route Planner cap; AI path uses 3 for clarity).

Each card:

- Hero still (official hotlink or brand illustration — **no unauthorized mirroring**)  
- Title (ja canonical)  
- Tags `#Foodie` / `#1-Day` style from vibe + duration  
- **View Details** → Screen 4  

**Filters (Tokyo adaptation of domestic/time/budget bar):**

| Concept control | Tokyo control |
| :--- | :--- |
| Domestic / Overseas | Prefecture scope: Tokyo / Kanagawa / Chiba / Saitama (optional refine) |
| Travel time slider | Prefer **radius 10 km** default (existing RPC) — do not invent transit minutes |
| Budget slider | Defer or map to `is_participatory` / free-vs-ticket **only if present in store**; never invent fees |

### 4.4 Screen 4 — Itinerary + Go Now

**Goal:** One concrete day plan.

- Ordered stops from `events` with coords (centroid OK for list; Route Planning requires validated coords)  
- Mini map = **OSM `flutter_map` only** (ADR-008) — no Google route overlay  
- **Go Now!** → `url_launcher` Google Maps directions URL scheme  
- Secondary: **Plan Visit Schedule** / lodging search panel (reuse existing Route Planner widgets where possible)

---

## 5. Data & AI boundaries (locked)

- Event facts from Supabase `events` (+ pilots / PR TIMES / Open Data win on merge — ADR-007).  
- Gemini may **rank / theme-label / translate** under cost caps; must **not** invent fees, hours, travel durations, or `permission_status`.  
- Preferential store: Gemini fill cannot overwrite stronger sources.  
- Max **5** route candidates product-wide; AI path shows **3** cards by default.

---

## 6. UX / visual system (AI path)

| Token | Value / note |
| :--- | :--- |
| Brand mark | Pick-N-Go Tokyo yellow pill + pin (existing) + “AI” sparkle on this path |
| Accent orange | CTA / selected soft-3D controls (concept) |
| Accent teal | Secondary selected / tags |
| Cream / white | Cards & panels |
| App HUD | Existing teal AppBar; language cycle shows **next** locale (`En`/`Ko`/`Ja`) |
| Inputs | Always visible where used; **yellow** border (`AppTokens.inputBorder`) |

Mockups regenerated for Tokyo: see `mockups/`.
Runtime visual sequence: `mockups/AI_Pick_N_Go_Tokyo_Process.md`.

---

## 7. Information architecture vs current app

| Existing | AI path reuse |
| :--- | :--- |
| Lobby dual CTA | Entry |
| `AreaPickerScreen` pills / scopes | Screen 2 core |
| Event list / taxonomy UX buckets | Screen 1 vibe mapping + Screen 3 queries |
| `RoutePlannerService` themes | Screen 3–4 generation |
| `HybridEventMap` + Maps URL | Screen 4 |
| `AiPickPlaceholderScreen` | **Replace** with this 4-screen navigator |

---

## 8. Implementation slices (suggested)

1. **IA shell** — `AiPickFlowScreen` PageView/Navigator: S1→S2→S3→S4; wire Lobby AI CTA.  
2. **Screen 1 UI** — prefs + l10n ja/en/ko.  
3. **Screen 2** — embed/adapt area picker (AI mode).  
4. **Screen 3** — query ACTIVE events by area + vibe; build 3 cards (fixture-first tests).  
5. **Screen 4** — itinerary from ranked stops; Go Now + schedule hooks.  
6. **Polish** — soft-3D styling tokens, motion, empty/error states.

---

## 9. Acceptance criteria

- [ ] Lobby **AI Pick-N-Go Tokyo** opens Screen 1 (not placeholder).  
- [ ] Order fixed: 1 → 2 → 3 → 4; Back returns one step.  
- [ ] `intro.mp4` never plays in-app.  
- [ ] Screen 2 only Kanto-4 codes; pills follow ADR-009 visibility rules.  
- [ ] Cards/itinerary reference real `events` IDs; no invented fees/durations.  
- [ ] Go Now opens external Google Maps; in-app map stays OSM.  
- [ ] ja/en/ko complete for new copy keys.  
- [ ] Brand string remains **Pick-N-Go Tokyo**.

---

## 10. Open questions (non-blocking for mockups)

1. Screen 3 budget slider: ship v1 without numeric budget, or only “free / paid unknown”?  
2. Overnight / Weekend: auto-include lodging panel on Screen 4?  
3. Should Screen 2 play a short muted loop inspired by `화면2` video, or static UI only for MVP?

---

## 11. Asset index

| Path | Description |
| :--- | :--- |
| `refs/source_screen1_prefs.png` | Original Screen 1 concept |
| `refs/source_screen3_cards.png` | Original Screen 3 concept |
| `refs/source_screen4_itinerary.png` | Original Screen 4 concept |
| Desktop `intro.mp4` | Concept film (not packaged) |
| Desktop `화면2_pick a city.mp4` | City-pick motion reference |
| `mockups/ai_tokyo_screen1_$2.jpg` | Tokyo redesign Screen 1 |
| `mockups/ai_tokyo_screen2_$2.jpg` | Tokyo redesign Screen 2 |
| `mockups/ai_tokyo_screen3_$2.jpg` | Tokyo redesign Screen 3 |
| `mockups/ai_tokyo_screen4_$2.jpg` | Tokyo redesign Screen 4 |
| `mockups/AI_Pick_N_Go_Tokyo_Process.md` | Ordered visual walkthrough using the 4 Tokyo mockups |

