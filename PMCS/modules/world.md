# World module — starting body definition

Status: **INITIAL SOURCE FOUNDATION; full catalogue and generation NOT IMPLEMENTED.**
Decision references: D-017, D-019, D-020, D-023.
Source: `world/home_world_definition.gd`.

## Ownership
The world module owns celestial-body identity and physical/geometric metadata. It must not own rendering pixels, colony economy, vehicle propulsion, or UI state.

The current source is only one starting-body definition. It is not yet a star-system catalogue, procedural generator, discovery system, or save model.

## Current entry point
- `world/home_world_definition.gd`: stable home-body ID and authoritative radial surface geometry. Earlier normalized prototype/gravity notes below are historical.
- Current source radius: 50,000 simulation units; this is a game-scale value, not a real-world Earth measurement.
- A local surface tile spans 12 arc-length units, corresponding to 0.00024 rad at this radius.

## Consumers
- `rendering/world_view.gd` reads the radius to position the city surface and calculate local radial sagitta.
- `terrain/underground_grid.gd` and `mining/surface_deposit_system.gd` derive sector coordinates from the same world definition.
- Historical rocket-flight consumers are not part of the current D-024 city-only source checkpoint.

Do not duplicate these values in consumers. Replace the prototype definition with data-driven body records when the authored celestial catalogue is implemented.

## Invariants
- A planet/body has one authoritative definition. Renderer and vehicle physics consume it; they do not maintain independent radius or gravity constants.
- Camera focus/zoom is presentation-only; it is not a body coordinate or a change to the body's physical position.
- Do not invent a decorative target planet. D-023's nearest-target camera stage requires real body records from the future catalogue; v1 fallback may target an actual Moon/asteroid/destination where available.
- D-020 limits first playable content to the local system: starting planet, Moon, nearby asteroids, and a basic orbital station. Interstellar systems remain later work.

## Tests and limitations
- `tests/gameplay_smoke.gd` checks that rendering and rocket scripts consume the same home-world radius.
- No catalogue, orbit hierarchy, physical mass model, rotation, atmosphere, terrain, body discovery, or deterministic procedural generation exists yet.
- No real-world units or accuracy claim is made by the prototype constants.

Last source revision: this PMCS update; CI validation pending.


## Post-reset city rebuild geometry — 2026-11-28 (source checkpoint; CI pending)

The new source is `world/home_world_definition.gd`; it supersedes the earlier normalized prototype radius described above.

- Starting body ID: `home_world`.
- Simulation radius: 50,000 units (game-scale, not a real-world claim).
- Local surface tile arc length: 12 units.
- Tile angular interval: 0.00024 radians.
- The city view is a local side-on/tangent projection of the radial surface. The sagitta comes from the same radius and absolute local surface X coordinate; it is not a separate flat world.
- `tile_to_angle`, `angle_to_tile`, `surface_to_local`, `local_to_angle` and `ground_sagitta` are shared geometry functions used by placement and rendering.
- Only one home-world definition is authored. No moon, asteroid or target body catalogue has been created; there is no planet reveal or space UI during D-024.
- Geometry regression checks are in `tests/city_gate_smoke.gd`. CI and Android visual validation remain pending.
