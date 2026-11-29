# World view / rendering module

> **HISTORICAL NOTE — D-026:** Sections describing the removed pre-reset renderer are preserved for design continuity only. The current renderer is the post-reset source checkpoint near the end of this document; use CURRENT_STATE.md for the latest verification status.

Status: **SIDE-ON CITY VIEW CI VERIFIED; explicit CITY_LOCAL / reserved SPACE_CONTEXT handoff CI verified; underground rendering integration pending CI; D-024 city-only scope remains active.**
Decision references: D-016, D-017–D-019, D-022, D-023, D-024, D-025.
Entry point: `rendering/world_view.gd`.

## Ownership
Presentation only. It displays the colony's radial surface and reads building/citizen/rocket state supplied by the owning modules. It owns camera position/zoom, panning, touch gestures, visual LOD, and drawing. It does **not** own world/body definitions, citizen/building identity, rocket physics, colony economy, unlock progression, save data, or exploration outcomes.

## Entry and integration
- `rendering/world_view.gd`: one full-screen Control used by `ui/screens/game_screen.gd`.
- `ui/screens/game_screen.gd`: persistent main game screen, HUD/build controls, diagnostic overlay, and adapter that passes read-only presentation values from ColonySimulation and RocketFlight.
- `world/home_world_definition.gd`: shared starting-body geometry/gravity prototype values consumed by renderer and flight simulation.
- `vehicles/rocket_flight.gd`: retained as dormant space-phase source; the current city UI does not read or advance it.

## Source layout (D-025)
- `rendering/world_view.gd`: camera, touch/mouse input, tap detection, selection and placement ghost, draw orchestration.
- `rendering/city/pixel_painter.gd`: draws blocky shapes in a local (along-ground, up) space; exact rectangles in the side-on view, bent onto the globe by the same code during the later reveal.
- `rendering/city/building_art.gd`: code-drawn placeholder art per building type (animated when staffed, idle bubble when unstaffed).
- `rendering/city/city_scenery.gd`: sky, sun/moon, stars, hills, clouds, ground strata, sparse plants.
- `rendering/city/citizen_walkers.gd`: presentation-only pixel citizens (work by day, home by night, wander when unemployed). Reads citizen `home_id` and `job_building_id`; never writes them.
- Signals out: `building_tapped`, `citizen_tapped`, `empty_tapped`, `placement_changed`, `placement_confirm_requested`. The view never builds anything itself.
- The visual clock (`DAY_PERIOD_SECONDS` = 150 s) is independent of simulation days and does not affect rules.
- Animated frames are redrawn at about 30 fps, not every frame.

## Camera behavior
1. New-game camera starts close to the colony on the radial surface. It does not show the full planet.
2. Before rocket-launch capability is unlocked, zoom-out is clamped to city/local-region scale.
3. During D-024's city phase, no buildable launch pad or rocket UI is exposed. The full planet remains hidden and city zoom remains clamped to the local region.
4. The player can pinch zoom and drag to pan along the ground (vertical pan is locked in the city phase). The menu's Center city action recentres. A tap (short, small movement) selects or places; a drag pans.
5. Vehicle follow and the D-023 city → planet → nearest real target reveal are reserved for the later space integration phase; do not activate them until the City Completion Gate passes.
6. Diagnostics are shown as an overlay on GameScreen; they do not replace the game scene/session.

## Visual LOD
- Buildings are drawn as individual primitive shapes near the city and gradually aggregate to small markers with distance.
- Citizens are individual small primitive figures near the city and fade out when below useful visual scale; their simulation records are untouched.
- The city surface/planet disc transition and sky elements blend rather than swapping to a different scene.
- All current visuals are code-drawn primitive placeholders. No final art is included. User art remains limited to 32×32 px per image file.

## Invariants and dependencies
- Read radial building angles and world/rocket positions; never mutate them.
- Use the shared HomeWorldDefinition; do not duplicate planet radius/gravity.
- Renderer receives simple rocket presentation facts instead of duplicating the RocketFlight state enum.
- Camera zoom, transitions, LOD, or off-screen drawing never change authoritative simulation or game time.
- Do not add a monolithic world/game manager. Keep responsibilities as in MODULES.md.

## Known limitations / next steps
- The current starting-body definition contains only the home world. There is no celestial-body catalogue. Do not generate a fake body; add authored v1 body records before implementing target selection in the later space phase.
- The current presentation intentionally does not expose rocket ascent/orbit/return or space controls. These remain dormant source, not part of the D-024 city phase.
- Real sprites, streets, demolition, reduced-motion settings, accessible pan/zoom controls, and rendering/performance profiling on a phone remain future work.
- The new underground renderer consumes excavated-cell read models in the same scene. Cell topology is owned by terrain; deep camera navigation/culling and large-network performance profiling remain incomplete.
- Headless smoke tests verify states and wiring, not visual layout. A physical Android test is required.

Last source revision: post-reset side-on city view; base city/presentation tests pass in CI run 46188415591; underground drawing extension pending CI.


---

## Post-reset rebuild checkpoint — 2026-11-28 (current source; CI pending)

The historical implementation section above describes the removed pre-reset renderer. Current source is a fresh initial rebuild.

- `rendering/world_view.gd` is a full-screen Control created by the persistent GameScreen. It draws a side-on city using primitive shapes, a day/night sky, far/near hills, surface and simple underground strata, building silhouettes, and individual residents.
- All building positions are read as body-relative angles from ColonySimulation. `world/home_world_definition.gd` is the single source of body radius and surface mapping.
- Current body radius is 50,000 simulation units. A local tile spans 12 simulation units, or 0.00024 radians. At the city view scale the ground sagitta is shallow; the projection remains a patch of the authoritative radial surface rather than a separate flat world.
- Touch and mouse gestures support pan, pinch/wheel zoom, tap selection, citizen/building inspect and placement.
- Presentation context is explicit: `CITY_LOCAL` and a reserved `SPACE_CONTEXT`. Only CITY_LOCAL is entered by current gameplay. The UI adapter hides city panels and ignores their input when another context is supplied. No space content/control is implemented or exposed in D-024.
- The full planet is intentionally not visible during the current city phase. No launch, orbit or celestial-body reveal exists in the current rebuilt source.
- Art uses code-drawn primitive shapes; it does not add custom image assets. Final art remains user's responsibility and 32×32 px limit.

Base city and presentation context passed CI run 46188415591; finite surface mining passed run 46189214609. The latest underground rendering extension awaits CI. Physical Android device validation remains pending.


---

# Current checkpoint — core-centred camera, tile grid and stacking (2026-11-29; CI verified in run 46264880594; phone validation pending)

- Camera: `_camera_arc` is an arc distance from the city centre. A surface position maps to screen as `origin + (sin Δ · R · zoom, (1 − cos Δ) · R · zoom)` with rotation Δ = (arc − camera_arc) / R, so the camera is tangent to the radial surface and the horizon stays level when panning. Zoom range 1.3–4.6 (start 3.0).
- Buildings are rectangles on the tile grid. Draw order is sorted by `elevation_tiles`; the painter shifts by `v_drop = −elevation × 12`. Hit test is the exact tile rectangle, topmost first.
- Placement: tapping a flat roof puts the ghost on that roof (`Placement.resolve_elevation`); tapping ground builds on the ground. The ghost snaps flush to neighbours (`snap_angle_at`). The validator callable is `(type, angle, elevation) -> bool` (the colony decides); `placement_confirmed(angle, type, elevation)` reports the choice. The view never builds.
- Inputs: touch drag pans, pinch zooms, a short tap selects or places; emulated mouse events from Android touch are ignored.
- Tests: `tests/city_view_smoke.gd` (camera geometry, stacked hit boxes, roof/ground placement, validator) and `tests/presentation_smoke.gd`.
- Limits: visuals are code-drawn placeholders (≤32×32 px if replaced by textures). No performance numbers from a phone exist yet.
