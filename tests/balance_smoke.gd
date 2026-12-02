extends SceneTree

## Economic balance of an unattended city: network resources (credits, energy, knowledge) take no
## warehouse room, have their own limits, and sixty idle days no longer choke food and water.

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const LedgerScript = preload("res://colony/resource_ledger.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await process_frame
    _ledger_rules()
    await _idle_city()
    await _restore_keeps_rules()
    if failures.is_empty():
        print("BALANCE_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("BALANCE_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _store(id: String, capacity: float) -> Dictionary:
    return {"id": id, "district_id": "d1", "accepts_inventory": true, "is_storage": true, "operational": true,
        "storage_capacity": capacity, "inventory": {}}


func _ledger_rules() -> void:
    var resources: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://colony/data/resources.json"))["resources"]
    var logistics: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://colony/data/logistics.json"))
    var ledger = LedgerScript.new()
    ledger.configure(resources)
    for resource_id in resources:
        var hauled: bool = not (String(resources[resource_id]["group"]) in logistics["instant_groups"])
        _check(ledger.is_network(String(resource_id)) == (not hauled), "%s: network resources are exactly the instant (unhauled) groups" % resource_id)

    var buildings: Array = [_store("w1", 100.0)]
    _check(is_equal_approx(ledger.deposit(buildings, "d1", "stone", 150.0), 100.0), "crates are limited by warehouse capacity")
    _check(is_equal_approx(ledger.deposit(buildings, "d1", "credits", 300.0), 300.0), "credits are not blocked by full crates")
    _check(is_equal_approx(ledger.deposit(buildings, "d1", "energy", 50.0), 50.0), "energy is not blocked by full crates")
    _check(is_equal_approx(ledger.physical_used(buildings[0]["inventory"]), 100.0), "network resources take no crate room")
    _check(is_equal_approx(ledger.deposit(buildings, "d1", "stone", 5.0), 0.0), "crates stay full after network deposits")
    # Taking crates out frees crate room; network stock never steals it.
    ledger.withdraw(buildings, "d1", "stone", 40.0)
    ledger.deposit(buildings, "d1", "energy", 20.0)
    _check(is_equal_approx(ledger.deposit(buildings, "d1", "food", 100.0), 40.0), "freed crate room stays for crates")

    var cap: float = ledger.network_cap(buildings, "d1", "energy")
    _check(is_equal_approx(cap, float(resources["energy"]["stock_cap"]) + float(resources["energy"]["stock_cap_per_storage"])), "the limit is the base plus one warehouse bonus")
    var accepted: float = ledger.deposit(buildings, "d1", "energy", 100000.0)
    _check(is_equal_approx(ledger.total(buildings, "energy", "d1"), cap), "energy fills exactly to its limit")
    _check(accepted > 0.0 and is_equal_approx(ledger.deposit(buildings, "d1", "energy", 5.0), 0.0), "a full network resource accepts nothing more")
    ledger.withdraw(buildings, "d1", "energy", 30.0)
    _check(is_equal_approx(ledger.network_room(buildings, "d1", "energy"), 30.0), "spending frees room again")
    buildings.append(_store("w2", 100.0))
    _check(is_equal_approx(ledger.network_cap(buildings, "d1", "energy"), cap + float(resources["energy"]["stock_cap_per_storage"])), "each warehouse raises the limit")
    var unfinished := _store("w3", 100.0)
    unfinished["operational"] = false
    buildings.append(unfinished)
    _check(is_equal_approx(ledger.network_cap(buildings, "d1", "energy"), cap + float(resources["energy"]["stock_cap_per_storage"])), "an unfinished warehouse adds nothing")
    _check(ledger.network_cap(buildings, "d1", "food") == INF, "ordinary goods have no network limit")


func _idle_city() -> void:
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    var start: Dictionary = sim.get_summary()
    var start_energy: float = float(sim.get_resource_summary()["energy"])
    var blocked_by_other_than_crates := 0
    var low_food_days := 0
    var food_after_ten := 0.0
    var tax_lost := 0
    for day_index in range(60):
        sim.advance_day()
        var blocked := false
        for warning in sim.last_warnings:
            blocked = blocked or String(warning).contains("blocked by storage or transport")
            if String(warning).begins_with("Credit vault is full"):
                tax_lost += 1
        if blocked:
            # Producers may only be blocked because the crates really are full, never by credits or energy.
            var warehouse: Dictionary = sim.buildings[_index_of(sim, "warehouse-1")]
            var room: float = float(warehouse["storage_capacity"]) - sim._ledger.physical_used(warehouse["inventory"])
            if room > 25.0:
                blocked_by_other_than_crates += 1
        if day_index == 9:
            food_after_ten = float(sim.get_summary()["food"])
        if float(sim.get_summary()["food"]) < 20.0:
            low_food_days += 1
    var end: Dictionary = sim.get_summary()
    var stocks: Dictionary = sim.get_resource_summary()
    _check(int(end["population"]) >= int(start["population"]), "nobody starves during sixty idle days")
    _check(float(end["food"]) > 20.0 and float(end["water"]) > 20.0, "food and water are still in stock after sixty idle days")
    _check(low_food_days == 0, "food never ran out while the city idled")
    _check(food_after_ten > float(start["food"]), "food grows during the first ten idle days")
    _check(float(stocks["energy"]) > start_energy, "idle generators keep charging the energy network")
    _check(blocked_by_other_than_crates == 0, "producers are only blocked when the crates are really full (%d odd days)" % blocked_by_other_than_crates)
    _check(tax_lost == 0, "idle taxes always fit in the credit vault")
    _check(float(stocks["energy"]) <= float(sim._ledger.network_cap(sim.buildings, "district-1", "energy")) + 0.001, "energy never exceeds its limit")
    _check(float(stocks["credits"]) <= float(sim._ledger.network_cap(sim.buildings, "district-1", "credits")) + 0.001, "credits never exceed their limit")
    _check(float(stocks["credits"]) > float(start["credits"]), "taxes keep adding up while the city idles")


func _index_of(sim, building_id: String) -> int:
    for index in range(sim.buildings.size()):
        if String(sim.buildings[index]["id"]) == building_id:
            return index
    return -1


func _restore_keeps_rules() -> void:
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    for day_index in range(5):
        sim.advance_day()
    var copy = SimulationScript.new()
    root.add_child(copy)
    await process_frame
    _check(copy.restore_snapshot(sim.get_snapshot()), "a save restores")
    _check(is_equal_approx(float(copy.get_resource_summary()["credits"]), float(sim.get_resource_summary()["credits"])), "credits survive a save")
    _check(copy._ledger.is_network("energy") and copy._ledger.network_cap(copy.buildings, "district-1", "energy") > 0.0, "a restored city still limits energy")
    # An old save that stored energy in crates beyond today's limit simply keeps it; no loss, no crash.
    var old: Dictionary = sim.get_snapshot()
    for building in old["buildings"]:
        if bool(building.get("is_storage", false)):
            building["inventory"]["energy"] = 5000.0
    var legacy = SimulationScript.new()
    root.add_child(legacy)
    await process_frame
    _check(legacy.restore_snapshot(old), "a save with energy above the new limit still loads")
    var before: float = float(legacy.get_resource_summary()["energy"])
    legacy.advance_day()
    _check(float(legacy.get_resource_summary()["energy"]) >= before - 400.0, "an over-limit stock is only spent, never wiped")


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
