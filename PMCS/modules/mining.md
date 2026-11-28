# Mining and finite deposits

Status: **Surface deposits CI VERIFIED** (run 46189214609). Underground cell deposits are integrated with the terrain domain, but the latest underground integration is pending CI validation. Design authority: D-017–D-020, D-022, D-024; see PMCS/DECISIONS.md, PMCS/CITY_PHASE.md and PMCS/MODULES.md.

## Ownership
- `mining/surface_deposit_system.gd`: authoritative surface-sector deposits for timber, stone and ore.
- `terrain/underground_grid.gd`: authoritative underground cell identity and underground ore/stone/metal deposits. It owns cell-level quantities; it does not own general colony inventories.
- `colony/production_system.gd`: requests surface extraction for recipes and deposits accepted outputs to a connected colony district.
- Future deep-mine facilities must use the terrain cell extraction contract and explicitly deposit into the owning colony district through production/logistics; no automatic resource teleportation is permitted.
- `world/home_world_definition.gd`: shared radial geometry, radius and coordinate conversion. Surface and underground domains derive their coordinates from this shared definition.

## Surface deposits — verified behavior
- Surface sectors use integer tile coordinates derived from the radial home-world model and wrap around the circumference.
- Deposit quantities are generated lazily and deterministically from the world seed, sector ID and independent resource channels.
- Timber represents a finite harvestable vegetation patch; stone and ore are finite geological deposits. A sector may contain more than one resource or none.
- Extraction is capped at the remaining local amount. An exhausted deposit cannot produce more.
- If the output store is full, any extracted quantity that was not accepted is returned to the source deposit.
- Discovered sector quantities are saved in the colony's schema-4 surface-deposit snapshot. Older schemas preserve the world seed and regenerate undiscovered sectors deterministically.
- Verified by Actions run 46189214609: 46 city assertions, 6 presentation assertions and successful Android ARM64 export.

## Underground deposit boundary — initial integration
- Underground cell deposits are generated deterministically from world seed, sector, depth and resource channel when the cell is first excavated.
- Cell resources currently include finite ore, stone and metal. Extraction is capped to the remaining cell quantity.
- The API exposes cell inspection, extraction and remaining amount. This initial feature does not yet include a staffed deep-mine building, workforce, production queue or transport to district inventory.
- Underground deposits are saved as part of the terrain grid snapshot and the colony save schema 5.

## Invariants
- A renderer, HUD or cached terrain visual never owns or changes deposit quantities.
- Surface extraction is constrained by actual sector, worker/operating state, inputs, production rate, condition, upgrades and district storage.
- Underground extraction is constrained by actual cell identity and its finite remaining deposit.
- Surface and underground inventories are separate sources. A cell deposit never becomes global colony inventory without an explicit production/logistics action.
- Deposit quantities remain stable across save/load. Visual LOD does not change quantity or resource identity.
- Asteroid mining remains a later space-phase domain; it is not part of the current D-024 city UI.

## Limitations and next work
- Surface deposits use deterministic initial chances, not a full geological model or prospecting/survey overlay.
- No depletion/regrowth ecology model, extraction-tool tiers, deposit quality, tailings or environmental impact.
- Underground cells are visible in the same world view, but a deep mine that employs citizens and moves extracted material into connected district storage remains future work.
- The underground topology integration has not yet passed CI at this checkpoint.

## Tests
- `tests/city_gate_smoke.gd`: verified surface seed determinism, extraction depletion, exhaustion guard and save persistence (run 46189214609).
- The pending underground extension adds shaft lifecycle, connectivity, branching, isolated-cell rejection, finite underground deposit exhaustion, save/load and legacy migration checks.
