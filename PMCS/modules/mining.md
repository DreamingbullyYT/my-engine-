# Mining and surface deposits — initial finite extraction module

Status: initial source checkpoint; CI validation pending. Design authority: PMCS/DECISIONS.md (D-017–D-019), PMCS/CITY_PHASE.md and PMCS/MODULES.md (D-022/D-024).

## Ownership
- mining/surface_deposit_system.gd: authoritative surface-sector deposit quantities, deterministic initial generation, extraction, exhaustion, return of un-stored extraction and versioned persistence.
- colony/production_system.gd: asks mining for the exact raw material needed by a recipe; it does not own geology.
- colony/data/recipes.json: declares resource ID and units/day to extract for timber, stone and ore.
- world/home_world_definition.gd: shared surface coordinate/sector mapping; mining uses this definition rather than creating duplicate geometry constants.

## Current behavior
- Surface sectors use integer tile coordinates derived from the planet's radial coordinate model and wrap around the full circumference.
- Deposit quantities are generated lazily and deterministically from the world seed, sector ID and independent resource channels. The same seed/sector always produces the same deposit before depletion.
- Timber represents a finite harvestable surface vegetation patch; stone and ore represent finite geological deposits. A sector may have more than one resource.
- Extraction is capped at the real remaining quantity. Depleted deposits report zero and cannot produce additional stock.
- Un-stored outputs are returned to the deposit so full warehouses do not destroy extracted natural resources.
- Known sectors and remaining quantities are part of save schema 4. Older saves migrate with their saved world seed and lazily reconstruct undiscovered deposits deterministically.

## Invariants
- A renderer, HUD or cached terrain visual never owns or changes deposit quantities.
- Extraction is constrained by actual location, workforce, inputs/energy, building state/condition, production rate and district storage.
- Deposit quantity is finite and stable across reloads.
- Underground deposits belong to the separate persistent terrain-cell domain; asteroid mining is a future space-mining domain.

## Limitations
- Current surface deposit generation uses simple deterministic resource chances, not a geological simulation or a surveyed/visible resource map.
- Deposit inspection is available from the domain API; pre-construction prospecting and a player-visible resource overlay remain to implement.
- No depletion/regrowth ecology model, multiple extraction-tool tiers, deposit quality, tailings or environmental impact are yet implemented.
- Underground excavation/deposits are not connected to this surface system.

## Tests
- tests/city_gate_smoke.gd: deterministic starting sector, extraction depletion, exhaustion guard and snapshot persistence.
- Expand tests for storage overflow rollback, unsupported resource IDs, malformed snapshots and long-run production.

Last source checkpoint: first finite-deposit integration; CI pending.
