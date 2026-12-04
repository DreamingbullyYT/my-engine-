extends SceneTree

## Consumer-side logistics: a building whose recipe needs hauled goods keeps an input buffer
## that is shipped from the nearest warehouse with the same haul capacity and travel time as
## outgoing goods. Goods are never created or lost on the way.

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const LogisticsScript = preload("res://colony/logistics_system.gd")
const LedgerScript = preload("res://colony/resource_ledger.gd")
const ProductionScript = preload("res://colony/production_system.gd")

const RECIPES := {
    "smelting": {"inputs": {"ore": 5.0, "energy": 4.0}, "outputs": {"metal": 4.0}}
}

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _building(id: String, type_name: String, tile: float, extra: Dictionary = {}) -> Dictionary:
    var building := {
        "id": id, "type": type_name, "angle": World.tile_to_angle(tile), "district_id": "district-1",
        "operational": true, "inventory": {}, "outbox": {}, "accepts_inventory": false,
        "is_storage": false, "storage_capacity": 0.0, "construction_days_remaining": 0
    }
    for key in extra:
        building[key] = extra[key]
    return building


func _store(id: String, tile: float, stock: Dictionary) -> Dictionary:
    return _building(id, "warehouse", tile, {"accepts_inventory": true, "is_storage": true, "storage_capacity": 650.0, "inventory": stock})


func _smelter(id: String, tile: float) -> Dictionary:
    return _building(id, "smelter", tile, {"accepts_inventory": true, "storage_capacity": 100.0, "recipe_id": "smelting", "worker_slots": 1, "workers": 1, "label": "Smelter"})


func _logistics(config: Dictionary = {}) -> Object:
    var system = LogisticsScript.new()
    var base := {"instant_groups": ["utilities"], "speed_tiles_per_day": 16.0, "path_speed_bonus": 0.25, "max_path_bonus_count": 4,
        "haul_capacity_base": 40.0, "haul_capacity_per_warehouse": 0.0, "haul_capacity_per_path": 0.0, "outbox_capacity": 80.0, "supply_buffer_days": 4.0}
    for key in config:
        base[key] = config[key]
    system.configure(base, {"ore": {"group": "materials"}, "metal": {"group": "materials"}, "energy": {"group": "utilities"}})
    return system


func _ledger() -> Object:
    var ledger = LedgerScript.new()
    ledger.configure({"energy": {"group": "utilities", "stock_cap": 500.0, "stock_cap_per_storage": 0.0}})
    return ledger


func _total(buildings: Array, resource_id: String, system) -> float:
    var result := 0.0
    for building in buildings:
        result += float(building["inventory"].get(resource_id, 0.0)) + float(building["outbox"].get(resource_id, 0.0))
    return result + system.in_transit_total(resource_id)


func _run() -> void:
    await process_frame
    _unit_rules()
    _production_uses_the_buffer()
    await _sim_chain()
    if failures.is_empty():
        print("SUPPLY_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("SUPPLY_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _unit_rules() -> void:
    var ledger = _ledger()
    # A nearby smelter is topped up to a four-day buffer from the warehouse, conserving ore.
    var system = _logistics()
    var store := _store("store", 0.0, {"ore": 100.0})
    var smelter := _smelter("smelt", 8.0)
    var all: Array = [store, smelter]
    _check(is_equal_approx(float(system.supply_targets(smelter, RECIPES).get("ore", 0.0)), 20.0), "the buffer target is four days of the recipe's input")
    _check(not system.supply_targets(smelter, RECIPES).has("energy"), "network resources are not part of the buffer")
    var report: Dictionary = system.run_day(all, ledger, 1, RECIPES)
    _check(is_equal_approx(float(smelter["inventory"].get("ore", 0.0)), 20.0), "a near smelter gets its buffer the same day")
    _check(is_equal_approx(float(store["inventory"].get("ore", 0.0)), 80.0), "the warehouse paid for it")
    _check(is_equal_approx(_total(all, "ore", system), 100.0), "ore is conserved")
    _check(is_equal_approx(float(report.get("supplied", 0.0)), 20.0), "the report counts supplied goods")
    report = system.run_day(all, ledger, 2, RECIPES)
    _check(is_equal_approx(float(report.get("supplied", 0.0)), 0.0), "a full buffer asks for nothing")

    # Spending a day of ore asks for exactly that much more.
    smelter["inventory"]["ore"] = 15.0
    system.run_day(all, ledger, 3, RECIPES)
    _check(is_equal_approx(float(smelter["inventory"].get("ore", 0.0)), 20.0), "only the missing part is shipped")

    # A far smelter waits: 48 tiles at 16 tiles/day is three days.
    var far_system = _logistics()
    var far_store := _store("store", 0.0, {"ore": 100.0})
    var far_smelter := _smelter("smelt", 56.0)
    var far: Array = [far_store, far_smelter]
    far_system.run_day(far, ledger, 1, RECIPES)
    _check(float(far_smelter["inventory"].get("ore", 0.0)) <= 0.0001, "a far smelter has nothing on day one")
    _check(is_equal_approx(far_system.in_transit_total("ore"), 20.0) and far_system.shipments.size() == 1, "its ore is on the road")
    _check(String(far_system.shipments[0].get("kind", "")) == "supply" and int(far_system.shipments[0].get("arrive_day", 0)) == 4, "the shipment is marked as supply and takes three days")
    _check(is_equal_approx(_total(far, "ore", far_system), 100.0), "ore on the road is still counted")
    far_system.run_day(far, ledger, 2, RECIPES)
    far_system.run_day(far, ledger, 3, RECIPES)
    _check(float(far_smelter["inventory"].get("ore", 0.0)) <= 0.0001, "nothing arrives early")
    far_system.run_day(far, ledger, 4, RECIPES)
    _check(is_equal_approx(float(far_smelter["inventory"].get("ore", 0.0)), 20.0), "the ore arrives after three days and not twice")
    _check(is_equal_approx(_total(far, "ore", far_system), 100.0), "ore is conserved across the trip")

    # The shipment survives a save.
    var snapshot_system = _logistics()
    var snap_store := _store("store", 0.0, {"ore": 100.0})
    var snap_smelter := _smelter("smelt", 56.0)
    snapshot_system.run_day([snap_store, snap_smelter], ledger, 1, RECIPES)
    var copy = _logistics()
    _check(copy.restore_snapshot(snapshot_system.get_snapshot(), {"ore": {}}) and String(copy.shipments[0].get("kind", "")) == "supply", "supply shipments save and restore")

    # Haul capacity is shared: 10 units a day move at most 10 units of supply.
    var small = _logistics({"haul_capacity_base": 10.0})
    var small_store := _store("store", 0.0, {"ore": 100.0})
    var small_smelter := _smelter("smelt", 4.0)
    var small_report: Dictionary = small.run_day([small_store, small_smelter], ledger, 1, RECIPES)
    _check(is_equal_approx(float(small_smelter["inventory"].get("ore", 0.0)), 10.0) and float(small_report["dispatched"]) <= 10.0001, "supply respects the daily haul capacity")
    small.run_day([small_store, small_smelter], ledger, 2, RECIPES)
    _check(is_equal_approx(float(small_smelter["inventory"].get("ore", 0.0)), 20.0), "the rest follows the next day")

    # Emptiest buffer first when capacity is short.
    var tight = _logistics({"haul_capacity_base": 20.0})
    var tight_store := _store("store", 0.0, {"ore": 100.0})
    var full_ish := _smelter("a", 4.0)
    full_ish["inventory"]["ore"] = 15.0
    var empty := _smelter("b", 4.0)
    tight.run_day([tight_store, full_ish, empty], ledger, 1, RECIPES)
    _check(is_equal_approx(float(empty["inventory"].get("ore", 0.0)), 20.0) and is_equal_approx(float(full_ish["inventory"].get("ore", 0.0)), 15.0), "the emptiest buffer is filled first")

    # No stock in any warehouse: nothing moves and the shortage is reported.
    var dry = _logistics()
    var dry_store := _store("store", 0.0, {})
    var dry_smelter := _smelter("smelt", 4.0)
    var dry_report: Dictionary = dry.run_day([dry_store, dry_smelter], ledger, 1, RECIPES)
    _check(dry.shipments.is_empty() and float(dry_report.get("supplied", 0.0)) <= 0.0001, "an empty warehouse ships nothing")
    _check((dry_report["supply_short"] as Array).size() == 1 and String(dry_report["supply_short"][0]["resource"]) == "ore", "the report names the missing input")

    # Only warehouses supply; another building's stock is not raided.
    var raid = _logistics()
    var raid_store := _store("store", 0.0, {})
    var neighbour := _smelter("other", 4.0)
    neighbour["inventory"]["ore"] = 20.0
    var raid_target := _smelter("target", 6.0)
    raid.run_day([raid_store, neighbour, raid_target], ledger, 1, RECIPES)
    _check(is_equal_approx(float(neighbour["inventory"].get("ore", 0.0)), 20.0) and float(raid_target["inventory"].get("ore", 0.0)) <= 0.0001, "a smelter's buffer is never raided to feed another")

    # Teleporter pads make supply instant, like outgoing goods.
    var pad_system = _logistics()
    pad_system.set_building_catalog({"teleporter": {"teleport_radius_tiles": 10.0}})
    var pad_store := _store("store", 0.0, {"ore": 100.0})
    var pad_a := _building("pad-a", "teleporter", 1.0)
    var pad_b := _building("pad-b", "teleporter", 46.0)
    var pad_smelter := _smelter("smelt", 56.0)
    var pad_report: Dictionary = pad_system.run_day([pad_store, pad_a, pad_b, pad_smelter], ledger, 1, RECIPES)
    _check(is_equal_approx(float(pad_smelter["inventory"].get("ore", 0.0)), 20.0) and pad_system.shipments.is_empty(), "two powered pads deliver supply the same day")
    _check(float(pad_report.get("teleported", 0.0)) >= 19.9, "teleported supply is reported")

    # Priming fills buffers without travel.
    var prime = _logistics()
    var prime_store := _store("store", 0.0, {"ore": 100.0})
    var prime_smelter := _smelter("smelt", 56.0)
    prime.prime_supplies([prime_store, prime_smelter], "district-1", RECIPES)
    _check(is_equal_approx(float(prime_smelter["inventory"].get("ore", 0.0)), 20.0) and is_equal_approx(float(prime_store["inventory"].get("ore", 0.0)), 80.0), "priming loads the buffer straight from the warehouse")


func _production_uses_the_buffer() -> void:
    var production = ProductionScript.new()
    var ledger = _ledger()
    var system = _logistics()
    var store := _store("store", 0.0, {"ore": 100.0, "energy": 50.0})
    var smelter := _smelter("smelt", 8.0)
    var buildings: Array = [store, smelter]
    var recipes: Dictionary = RECIPES.duplicate(true)
    var result: Dictionary = production.run_day(buildings, [], ledger, recipes, {}, null, system)
    var warned := false
    for warning in result["warnings"]:
        warned = warned or String(warning).contains("waiting for ore to be delivered")
    _check(warned and float(result["produced"].get("metal", 0.0)) <= 0.0001, "an empty buffer stops production with a clear reason, even with ore in the warehouse")
    _check(is_equal_approx(float(store["inventory"].get("ore", 0.0)), 100.0), "production never reaches into a warehouse for hauled goods")
    system.run_day(buildings, ledger, 1, recipes)
    result = production.run_day(buildings, [], ledger, recipes, {}, null, system)
    _check(float(result["produced"].get("metal", 0.0)) > 0.0, "once the ore is delivered production runs")
    _check(float(result["consumed"].get("ore", 0.0)) > 0.0 and float(smelter["inventory"].get("ore", 0.0)) < 20.0, "the ore is spent from the building's own buffer")
    # Without logistics the old rule (district stock) still applies, so the production system stays usable on its own.
    var legacy_store := _store("store", 0.0, {"ore": 100.0, "energy": 50.0})
    var legacy_smelter := _smelter("smelt", 8.0)
    var legacy: Dictionary = production.run_day([legacy_store, legacy_smelter], [], ledger, recipes, {}, null, null)
    _check(float(legacy["produced"].get("metal", 0.0)) > 0.0, "without logistics production still draws from the district")


func _sim_chain() -> void:
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    # The farm starts with its water buffer already loaded.
    var farm_index := _index_of(sim, "farm-1")
    _check(float(sim.buildings[farm_index]["inventory"].get("water", 0.0)) > 0.0, "the starting farm begins with water in its buffer")
    var start_totals := _totals(sim)
    var water_ever_short := 0
    var food_first := float(sim.get_summary()["food"])
    for day_index in range(30):
        sim.advance_day()
        if float(sim.buildings[farm_index]["inventory"].get("water", 0.0)) <= 0.0001:
            water_ever_short += 1
    var food_last := float(sim.get_summary()["food"])
    _check(water_ever_short == 0, "the farm never runs dry of water over thirty days (%d dry days)" % water_ever_short)
    _check(food_last >= food_first, "food production keeps up when its water is delivered (%.0f -> %.0f)" % [food_first, food_last])
    var negative := false
    for building in sim.buildings:
        for resource_id in building["inventory"]:
            negative = negative or float(building["inventory"][resource_id]) < -0.0001
        for resource_id in building.get("outbox", {}):
            negative = negative or float(building["outbox"][resource_id]) < -0.0001
    _check(not negative, "no inventory ever goes negative")

    # The inspector says why a finished sawmill is idle.
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    sim.buildings.append(sim._make_building("sawmill-9", "sawmill", World.tile_to_angle(-12.0), true))
    sim._routes.assign_districts(sim.buildings)
    sim.buildings[sim.buildings.size() - 1]["workers"] = 2
    _check(String(sim.get_building_report("sawmill-9")["status"]) == "Waiting for delivery of timber", "a sawmill with timber in the warehouse is waiting for delivery")
    for building in sim.buildings:
        if String(building["id"]) == "warehouse-1":
            building["inventory"]["timber"] = 0.0
    _check(String(sim.get_building_report("sawmill-9")["status"]) == "No timber in storage", "a sawmill with no timber anywhere says so")

    # A real chain: timber -> sawmill -> planks -> workshop (+ metal) -> components, all by hauling.
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    for building in sim.buildings:
        if String(building["id"]) == "warehouse-1":
            building["inventory"]["metal"] = 300.0
            building["inventory"]["timber"] = 200.0
            building["inventory"]["stone"] = 100.0
            building["inventory"]["credits"] = 400.0
    for tech_id in sim.technology_catalog:
        if not (String(tech_id) in sim._research.unlocked):
            sim._research.unlocked.append(String(tech_id))
    var sawmill_ok: bool = sim.build_at("sawmill", World.tile_to_angle(-12.0))
    var sawmill_message: String = sim.message
    var workshop_ok: bool = sim.build_at("workshop", World.tile_to_angle(-16.0))
    _check(sawmill_ok and workshop_ok, "a sawmill and a workshop can be built (%s / %s)" % [sawmill_message, sim.message])
    var timber_seen := 0.0
    var planks_seen := 0.0
    var metal_seen := 0.0
    var junk := 0
    var components_day := -1
    for day_index in range(40):
        sim.advance_day()
        for building in sim.buildings:
            var inventory: Dictionary = building["inventory"]
            match String(building["type"]):
                "sawmill":
                    timber_seen = maxf(timber_seen, float(inventory.get("timber", 0.0)))
                "workshop":
                    planks_seen = maxf(planks_seen, float(inventory.get("planks", 0.0)))
                    metal_seen = maxf(metal_seen, float(inventory.get("metal", 0.0)))
            if not bool(building.get("is_storage", false)) and String(building["type"]) in ["sawmill", "workshop", "farm", "well", "generator"]:
                for resource_id in inventory:
                    if float(inventory[resource_id]) > 0.0001 and not _is_own_input(sim, building, String(resource_id)):
                        junk += 1
        if components_day < 0 and float(sim.get_resource_summary().get("components", 0.0)) > 0.0:
            components_day = day_index + 1
    _check(timber_seen > 0.0, "timber is hauled to the sawmill (%.1f)" % timber_seen)
    _check(planks_seen > 0.0 and metal_seen > 0.0, "planks and metal are hauled to the workshop (%.1f / %.1f)" % [planks_seen, metal_seen])
    _check(components_day > 0, "the whole chain delivers components (day %d)" % components_day)
    _check(junk == 0, "producers never fill other buildings with goods that are not their inputs (%d)" % junk)
    var report: Dictionary = sim.last_logistics
    _check(report.has("supplied") and report.has("supply_short"), "the daily logistics report carries supply numbers")


## True when the resource is a hauled input of the building's recipe.
func _is_own_input(sim, building: Dictionary, resource_id: String) -> bool:
    var recipe: Dictionary = sim.recipe_catalog.get(String(building.get("recipe_id", "")), {})
    return (recipe.get("inputs", {}) as Dictionary).has(resource_id)


func _index_of(sim, building_id: String) -> int:
    for index in range(sim.buildings.size()):
        if String(sim.buildings[index]["id"]) == building_id:
            return index
    return -1


func _first_of_type(sim, building_type: String) -> int:
    for index in range(sim.buildings.size()):
        if String(sim.buildings[index]["type"]) == building_type:
            return index
    return -1


func _totals(sim) -> Dictionary:
    return sim.get_resource_summary()


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
