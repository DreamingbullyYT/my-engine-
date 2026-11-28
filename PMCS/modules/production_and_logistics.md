# Production and logistics modules — initial rebuild

Status: initial source checkpoint; CI validation pending. Design authority: PMCS/CITY_PHASE.md and PMCS/MODULES.md (D-022/D-024).

## Ownership
- `colony/resource_ledger.gd`: per-building inventory, capacity, district-scoped totals, deposits and withdrawals.
- `colony/route_system.gd`: proximity graph, district IDs, placement access and surface-route distance.
- `colony/workforce_system.gd`: job slots, automatic assignment, priorities and manual assignment flags.
- `colony/production_system.gd`: recipe input/output processing.
- `colony/analytics_system.gd`: bounded stock/flow history and trend projection.
- `colony/data/resources.json` and `recipes.json`: IDs, resource groups and input/output quantities.

## Current behavior
- Production runs once per colony day. Output is constrained by actual workers, inputs in the same connected district, building condition, upgrade level, priority and available storage.
- Each building stores its own inventory dictionary. District totals aggregate only buildings that share the current district identifier.
- The starting warehouse contains initial resources. Production deposits into buildings in the district; consumption withdraws from available district stores.
- The route graph currently connects neighbouring building footprints when their gap is <= 1.05 tiles. Any future roads/paths must become explicit edges and transport capacity, not decorative objects.
- Research and construction pay from district inventories; research consumes resources at start, then advances only with staffed research capacity.

## Invariants
- A district cannot withdraw from another disconnected district.
- No recipe may create outputs when required inputs, staff, operation state or storage are absent.
- Renderer/UI never alter inventories or production state.
- Production and stock history are simulation-owned and serialized through the colony snapshot.

## Known limitations
- No per-resource cargo vehicles, travel time, throughput, route priority, spoilage, queue, market/trade or demand-based prices.
- District proximity is not a full graph of walkable path nodes; improve only with a tested path/transport vertical slice.
- No native engine changes are needed for this module at this stage.

## Tests
- `tests/city_gate_smoke.gd`: production chain, disconnected district stock isolation and daily stock progression. Expand for capacity overflow, zero staff, missing inputs, maintenance, priority and transport delay.

Last source checkpoint: initial rebuild; CI pending.




## Finite surface extraction — CI VERIFIED (Actions run 46189214609)

The separate mining domain owns finite surface deposits; the colony production system requests extraction through this domain contract. The first resource sources are timber (finite harvestable vegetation patches), stone and ore. Deposit identity is an integer surface sector derived from the authoritative radial coordinate transform.

- `mining/surface_deposit_system.gd`: deterministic per-sector deposit generation, extraction, exhaustion, return of un-stored extraction and versioned persistence.
- Recipe deposit data declares resource ID and units/day; production is bounded by the local deposit, work rate, inputs, condition, priority, upgrades and storage.
- If the output store is full, the quantity that could not be stored is returned to the deposit.
- Schema 4 stores discovered sector quantities; schemas 1–3 migrate by preserving the world seed and regenerating undiscovered sectors deterministically.
- Verified: run 46189214609 passed 46 city + 6 presentation assertions and Android ARM64 export.

## Underground resource boundary — initial integration; CI pending

- `terrain/underground_grid.gd` owns the underground cell-level deposit records and extraction quantities.
- The surface mining and underground terrain domains are separate sources. A future staffed deep-mine module must explicitly withdraw from a local underground cell and deposit into a connected colony district; it must not turn cell quantities into global inventory automatically.
- The current milestone exposes finite deposits to cell inspection and tests. Full underground production facilities, workforce and transport remain a later vertical slice.


## Inventory eligibility — production outputs only enter valid storage

Building definitions now declare \`accepts_inventory\`. The resource ledger deposits only into buildings that explicitly accept inventory, normally dedicated warehouses and buildings with recipes that need to hold inputs/outputs. Infrastructure, paths, housing and non-inventory service buildings do not become accidental storage containers when warehouse capacity fills.

- Withdrawals still inspect existing inventories across the district, including legacy local stores, to preserve/migrate old saves.
- Demolition continues to refuse any removal that would destroy local stock when the remaining district capacity cannot preserve it.
- Regression: completed access shafts must remain empty of unrelated energy/food/timber/water inventory and are demolishable without a false storage-full block.
