# Terrain module — underground access, excavation and cell topology

Status: initial implementation integrated with the city colony; CI validation pending. Design authority: D-017, D-018, D-019, D-022, D-024; see DECISIONS.md, CITY_PHASE.md and MODULES.md.

## Ownership
- `terrain/underground_grid.gd` owns integer underground cell identity, shaft entrances, excavation connectivity, deterministic finite cell deposits and terrain snapshot validation.
- `terrain/data/terrain_config.json` owns surface-sector arc length, underground depth-cell units and the configured depth bound.
- `world/home_world_definition.gd` owns the planet radius and radial coordinate conversion; terrain derives sectors from this shared world contract.
- `colony/colony_simulation.gd` coordinates shaft construction completion, excavation requests and save orchestration. It does not own underground cell data.
- `rendering/world_view.gd` renders an underground-cell read-model; it cannot change topology or deposits.
- `ui/screens/game_screen.gd` presents the shaft list and currently reachable excavation frontier.

## Coordinate and topology model
- Each cell is keyed by integer `(surface_sector, depth)`. Sector arc length and depth-cell units are read from `terrain_config.json`; a value of 12 is a cell size, not a hard maximum of twelve layers.
- The grid wraps around the circumference of the spherical home world. The world radius and local angular coordinate originate from `HomeWorldDefinition`.
- An `access_shaft` is a real surface building. Its entrance becomes active only when construction is complete. An entrance binds to the stable building ID and sector.
- A new depth-1 cell requires an active shaft in the same sector or an already reachable excavated neighbour. Other cells must be adjacent (same-depth left/right or depth +/- 1) to a reachable cell.
- The UI receives only the currently reachable frontier. The grid remains authoritative, and every excavation action is validated again in the domain.
- Removing a shaft removes that surface access point but does not delete already excavated passages. A new shaft can reconnect to the existing network; until then, there is no reachable excavation frontier.
- Excavation is uniform and simple. There is no hardness class, cave-in, collapse, support beam or reinforcement simulation.

## Deposits and persistence
- Cell-level deposits are deterministic from world seed, integer sector, depth and resource channel. Initial resources include finite ore, stone and metal; a cell can also contain no deposit.
- Deposits are generated lazily when the cell is excavated. Remaining amounts persist; extraction caps to the finite remaining amount.
- Grid snapshot schema 1 stores world seed, entrances, cells and the geometry config used for the grid.
- Colony save schema 5 includes the underground snapshot. Schemas 1–4 migrate with deterministic seed-based setup and reconstruct completed access-shaft entrances, but do not invent prior excavation history.
- Underground cell stores do not transfer into general colony inventories. A staffed facility and explicit logistics action are required in a future integration slice.

## Invariants
- Every excavated cell has a stable coordinate identity and remains in the same world/session.
- UI/rendering caches never own or alter the topology or deposits.
- No new cell may be excavated without a reachable connection to a live entrance or a reachable excavated neighbour.
- Underground excavation does not change the surface planetary radius or the city camera coordinate system.
- No cave-in or support-system mechanic is present; digging is intentionally uniform and predictable.

## Known limitations and next work
- No building placement, housing, services, roads/vehicles, or staffed production facility inside underground cells yet.
- Mining-cell resource extraction is a domain API; it is not yet wired to a staffed deep-mine facility and district inventory.
- Excavation is an immediate manual action; a worker-hours/work-queue model and construction/maintenance cost remain future work.
- Renderer submits all current underground cells; future camera navigation, depth panning, spatial culling and visual LOD are required for large networks.
- The configured maximum depth is a safety bound, not a profiled Android capacity claim.
- This initial integration has not yet passed Godot CI or physical Android device validation.

## Tests
- `tests/city_gate_smoke.gd`: shaft completion, entrance identity, first cell, depth extension, sideways branch, disconnected rejection, finite deposit depletion, schema roundtrip, shaft removal and legacy migration.
- `tests/presentation_smoke.gd`: renderer consumes underground cell read-models without becoming authoritative.

Last source checkpoint: initial integration; CI pending.
