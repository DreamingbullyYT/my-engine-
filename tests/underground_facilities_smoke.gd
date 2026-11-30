extends SceneTree

## Underground facilities: shelters, vaults and geothermal taps built in excavated cells,
## with real costs, depth rules, effects on events/storage/energy and save/load.

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await process_frame
    var sim = await _mine_ready()
    var catalog: Dictionary = sim.get_underground_facility_catalog()
    _check(catalog.has("storm_shelter") and catalog.has("cold_vault") and catalog.has("geothermal_tap"), "three underground facility kinds exist")
    _check(not sim.can_build_underground_facility("storm_shelter", 12, 1), "a facility needs an excavated cell")
    for depth in range(1, 5):
        _check(sim.excavate_underground(12, depth), "cell at depth %d can be excavated" % depth)
    _check(not sim.can_build_underground_facility("no_such_facility", 12, 1), "unknown facility kinds are refused")
    _check(sim.can_build_underground_facility("storm_shelter", 12, 1), "a shelter fits an excavated cell")
    _check(not sim.can_build_underground_facility("geothermal_tap", 12, 1), "geothermal taps need depth 3 or more")

    var stone_before := _stock(sim, "stone")
    var timber_before := _stock(sim, "timber")
    _check(sim.build_underground_facility("storm_shelter", 12, 1), "a shelter can be built")
    _check(is_equal_approx(stone_before - _stock(sim, "stone"), 20.0) and is_equal_approx(timber_before - _stock(sim, "timber"), 8.0), "the shelter pays its real cost")
    _check(not sim.build_underground_facility("storm_shelter", 12, 1), "a cell holds only one facility")
    var decorated := false
    for cell in sim.get_underground_state()["cells"]:
        if int(cell["depth"]) == 1 and String(cell["facility"]) == "storm_shelter":
            decorated = true
    _check(decorated, "underground state shows which cell holds the facility")
    _check(is_equal_approx(sim.event_damage_reduction(), 0.3), "one shelter reduces event damage by 30%")

    # Shelter effect on a real event.
    var exposed = await _mine_ready()
    exposed.trigger_event("meteor_shower")
    var sheltered = await _mine_ready()
    for depth in range(1, 3):
        sheltered.excavate_underground(12, depth)
    sheltered.build_underground_facility("storm_shelter", 12, 1)
    sheltered.build_underground_facility("storm_shelter", 12, 2)
    _check(is_equal_approx(sheltered.event_damage_reduction(), 0.6), "two shelters stack up to the cap")
    sheltered.excavate_underground(12, 3)
    sheltered.build_underground_facility("storm_shelter", 12, 3)
    _check(is_equal_approx(sheltered.event_damage_reduction(), 0.6), "damage reduction is capped")
    sheltered.trigger_event("meteor_shower")
    var exposed_loss := _lowest_condition(exposed)
    var sheltered_loss := _lowest_condition(sheltered)
    _check(exposed_loss < 0.8 and sheltered_loss > exposed_loss + 0.05, "shelters make a meteor shower less damaging")

    # Vault: extra storage in the main warehouse.
    var base_capacity := _warehouse_capacity(sim)
    _check(sim.build_underground_facility("cold_vault", 12, 2), "a cold vault can be built")
    _check(is_equal_approx(_warehouse_capacity(sim), base_capacity + 60.0), "a cold vault adds 60 storage to the main warehouse")
    _check(sim.remove_underground_facility(12, 2), "an empty cold vault can be removed")
    _check(is_equal_approx(_warehouse_capacity(sim), base_capacity), "removing the vault restores the capacity")
    _check(not sim.remove_underground_facility(12, 2), "removing from an empty cell does nothing")

    # Vault holding goods cannot be removed.
    sim.build_underground_facility("cold_vault", 12, 2)
    var warehouse_index := _warehouse_index(sim)
    var used := 0.0
    for value in sim.buildings[warehouse_index]["inventory"].values():
        used += float(value)
    sim.buildings[warehouse_index]["inventory"]["stone"] = float(sim.buildings[warehouse_index]["inventory"].get("stone", 0.0)) + (base_capacity + 30.0 - used)
    _check(not sim.remove_underground_facility(12, 2) and sim.message.contains("Free storage"), "a vault in use cannot be removed until space is freed")
    sim.buildings[warehouse_index]["inventory"]["stone"] = maxf(0.0, float(sim.buildings[warehouse_index]["inventory"]["stone"]) - 200.0)
    _check(sim.remove_underground_facility(12, 2), "after freeing space the vault can be removed")

    # Geothermal tap: energy every day.
    var plain = await _mine_ready()
    var tapped = await _mine_ready()
    for depth in range(1, 4):
        tapped.excavate_underground(12, depth)
    _check(tapped.build_underground_facility("geothermal_tap", 12, 3), "a geothermal tap can be built at depth 3")
    plain.advance_day()
    tapped.advance_day()
    var extra_energy := float(tapped.last_production.get("energy", 0.0)) - float(plain.last_production.get("energy", 0.0))
    _check(is_equal_approx(extra_energy, 12.0), "a geothermal tap adds 12 energy per day (%.2f)" % extra_energy)

    # Salvage.
    tapped.buildings[_warehouse_index(tapped)]["inventory"]["energy"] = 0.0
    var metal_before := _stock(tapped, "metal")
    _check(tapped.remove_underground_facility(12, 3), "a facility can be removed")
    _check(is_equal_approx(_stock(tapped, "metal") - metal_before, 22.0 * 0.35), "removal returns 35% of the cost")

    # Save / load.
    tapped.build_underground_facility("cold_vault", 12, 2)
    tapped.build_underground_facility("storm_shelter", 12, 1)
    var snapshot: Dictionary = tapped.get_snapshot()
    _check(int(snapshot["schema_version"]) == 7 and snapshot["underground_facilities"].size() == 2, "facilities are saved inside schema 7")
    var loaded = SimulationScript.new()
    root.add_child(loaded)
    await process_frame
    _check(loaded.restore_snapshot(snapshot.duplicate(true)), "a save with facilities restores")
    _check(loaded.get_underground_facilities() == tapped.get_underground_facilities(), "save/load keeps every facility")
    _check(is_equal_approx(_warehouse_capacity(loaded), _warehouse_capacity(tapped)) and is_equal_approx(loaded.event_damage_reduction(), 0.3), "effects are rebuilt after loading")

    var corrupt: Dictionary = snapshot.duplicate(true)
    corrupt["underground_facilities"].append({"type": "storm_shelter", "sector": 300, "depth": 9})
    var strict = SimulationScript.new()
    root.add_child(strict)
    await process_frame
    _check(not strict.restore_snapshot(corrupt), "a facility in an unexcavated cell is rejected")
    var duplicate_save: Dictionary = snapshot.duplicate(true)
    duplicate_save["underground_facilities"].append(duplicate_save["underground_facilities"][0].duplicate(true))
    var strict_two = SimulationScript.new()
    root.add_child(strict_two)
    await process_frame
    _check(not strict_two.restore_snapshot(duplicate_save), "two facilities in one cell are rejected")
    var shallow_save: Dictionary = snapshot.duplicate(true)
    shallow_save["underground_facilities"] = [{"type": "geothermal_tap", "sector": 12, "depth": 1}]
    var strict_three = SimulationScript.new()
    root.add_child(strict_three)
    await process_frame
    _check(not strict_three.restore_snapshot(shallow_save), "a facility above its minimum depth is rejected")
    var legacy: Dictionary = snapshot.duplicate(true)
    legacy.erase("underground_facilities")
    var old_sim = SimulationScript.new()
    root.add_child(old_sim)
    await process_frame
    _check(old_sim.restore_snapshot(legacy) and old_sim.get_underground_facilities().is_empty(), "a save without facilities still loads")

    if failures.is_empty():
        print("UNDERGROUND_FACILITIES_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("UNDERGROUND_FACILITIES_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


## A settlement with a finished access shaft at tile 12, a roomy warehouse and spare materials.
func _mine_ready():
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    for building in sim.buildings:
        if String(building["id"]) == "generator-1":
            building["inventory"]["stone"] = 300.0
            building["inventory"]["metal"] = 200.0
            building["inventory"]["timber"] = 100.0
        if String(building["id"]) == "warehouse-1":
            building["inventory"]["food"] = 20.0
            building["inventory"]["water"] = 20.0
    sim.build_at("access_shaft", World.tile_to_angle(12.0))
    sim.advance_day()
    sim.advance_day()
    sim.advance_day()
    return sim


func _warehouse_index(sim) -> int:
    for index in range(sim.buildings.size()):
        if String(sim.buildings[index]["id"]) == "warehouse-1":
            return index
    return -1


func _warehouse_capacity(sim) -> float:
    return float(sim.buildings[_warehouse_index(sim)]["storage_capacity"])


func _stock(sim, resource_id: String) -> float:
    return float(sim.get_resource_summary().get(resource_id, 0.0))


func _lowest_condition(sim) -> float:
    var lowest := 1.0
    for building in sim.buildings:
        lowest = minf(lowest, float(building["condition"]))
    return lowest


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
