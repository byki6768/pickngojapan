# AI Pick-N-Go Tokyo Process

This visual process reference turns the approved `AI Pick-N-Go Tokyo` plan into one 4-screen runtime flow.

## Runtime Order

1. `Screen 1 - Prefs`
2. `Screen 2 - Pick City`
3. `Screen 3 - Cards`
4. `Screen 4 - Itinerary`

## Screen 1 - Prefs

![Screen 1 Prefs](./ai_tokyo_screen1_prefs.jpg)

- Goal: choose `Who`, `How long`, and `What's the vibe?`
- Every row keeps an `AI Choice` escape hatch.
- Primary CTA: `AI Choice 3-Second Pick!`

## Screen 2 - Pick City

![Screen 2 Pick City](./ai_tokyo_screen2_pick_city.jpg)

- Goal: select the Kanto city/area before plan generation.
- Product mapping: Tokyo 49 plus Kanto visible city rules from ADR-009.
- Primary CTA: `Next - Show Plans`

## Screen 3 - Cards

![Screen 3 Cards](./ai_tokyo_screen3_cards.jpg)

- Goal: show 3 distinct plan candidates.
- Each card needs a hero image, title, tags, and `View Details`.
- Cards must be grounded in real `events` rows only.

## Screen 4 - Itinerary

![Screen 4 Itinerary](./ai_tokyo_screen4_itinerary.jpg)

- Goal: show one concrete itinerary with ordered stops.
- Map stays OSM in-app.
- Primary CTA: `Go Now!`
- Secondary CTA: `Plan Visit Schedule`

## Build Notes

- `intro.mp4` remains out of flow.
- If mockups are refined later, update this file first so design and runtime stay aligned.
