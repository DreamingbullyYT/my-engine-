extends SceneTree

## Logistics: outbox buffers, haul capacity per day, whole-day transport time, paths,
## storage limits, conservation of goods and save/load of shipments.

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const LogisticsScript = preload("res://colony/logistics_system.gd")
const LedgerScript = preload("res://colony/resource_ledger.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _building(id: String, type_name: String, tile: float, extra: Dictionary = {}) -> Dictionary:
    var building := {
        "id": id, "type": type_name, "angle": World.tile_to_angle(tile), "district_id": "district-1",
        "operational": true, "inventory": {}, "outbox": {}, "accepts_inventory": false,
        "is_storage": false, "storage_capacity": 0.0
    }
    for key in extra:
        building[key] = extra[key]
    return building


func _logistics(config: Dictionary = {}) -> Object:
    var system = LogisticsScript.new()
    var base := {"instant_groups": ["utilities"], "speed_tiles_per_day": 16.0, "path_speed_bonus": 0.25, "max_path_bonus_count": 4,
        "haul_capacity_base": 30.0, "haul_capacity_per_warehouse": 0.0, "haul_capacity_per_path": 0.0, "outbox_capacity": 80.0}
    for key in config:
        base[key] = config[key]
    system.configure(base, {"timber": {"group": "materials"}, "energy": {"group": "utilities"}, "stone": {"group": "materials"}})
    return system


func _stock(buildings: Array, resource_id: String) -> float:
    var total := 0.0
    for building in buildings:
        total += float(building["inventory"].get(resource_id, 0.0)) + float(building["outbox"].get(resource_id, 0.0))
    return total


func _run() -> void:
    await process_frame
    var ledger = LedgerScript.new()

    # Hauled versus network goods.
    var system = _logistics()
    _check(system.is_hauled("timber") and not system.is_hauled("energy"), "materials are hauled while utilities travel over the network")

    # Outbox buffer limit.
    var producer := _building("wood", "woodcutter", 4.0)
    _check(is_equal_approx(system.stage_output(producer, "timber", 100.0), 80.0), "an outbox only holds its configured capacity")
    _check(is_equal_approx(system.stage_output(producer, "timber", 5.0), 0.0), "a full outbox refuses more production")

    # Daily haul capacity: 30 units move per day, the rest waits.
    var warehouse := _building("store", "warehouse", 0.0, {"accepts_inventory": true, "is_storage": true, "storage_capacity": 650.0})
    var near: Array = [warehouse, producer]
    var report: Dictionary = system.run_day(near, ledger, 1)
    _check(is_equal_approx(float(report.get("dispatched", 0.0)), 30.0) and is_equal_approx(float(warehouse["inventory"].get("timber", 0.0)), 30.0), "haul capacity limits how much leaves each day")
    _check(is_equal_approx(float(producer["outbox"].get("timber", 0.0)), 50.0), "goods beyond haul capacity wait at the producer")
    _check(float(report["districts"]["district-1"].get("waiting_for_capacity", 0.0)) > 49.0, "the report names haul capacity as the reason goods are waiting")
    system.run_day(near, ledger, 2)
    system.run_day(near, ledger, 3)
    _check(is_equal_approx(_stock(near, "timber"), 80.0) and producer["outbox"].is_empty(), "everything is delivered in the end and nothing is lost")

    # Transport time: 40 tiles at 16 tiles/day takes 2 days.
    var far_system = _logistics()
    var far_producer := _building("far", "woodcutter", 40.0)
    var depot := _building("depot", "warehouse", 0.0, {"accepts_inventory": true, "is_storage": true, "storage_capacity": 650.0})
    far_system.stage_output(far_producer, "timber", 20.0)
    var far: Array = [depot, far_producer]
    far_system.run_day(far, ledger, 1)
    _check(float(depot["inventory"].get("timber", 0.0)) == 0.0 and is_equal_approx(far_system.in_transit_total("timber"), 20.0), "distant goods are in transit, not in storage")
    far_system.run_day(far, ledger, 2)
    _check(float(depot["inventory"].get("timber", 0.0)) == 0.0 and is_equal_approx(far_system.in_transit_total("timber"), 20.0), "the shipment is still travelling on the next day")
    far_system.run_day(far, ledger, 3)
    _check(is_equal_approx(float(depot["inventory"].get("timber", 0.0)), 20.0) and far_system.in_transit_total("timber") == 0.0, "the shipment arrives after the travel time")

    # Paths speed trips up.
    var path_system = _logistics()
    var quick_producer := _building("quick", "woodcutter", 40.0)
    var quick_depot := _building("quick-depot", "warehouse", 0.0, {"accepts_inventory": true, "is_storage": true, "storage_capacity": 650.0})
    var path_a := _building("path-a", "path", 20.0)
    var path_b := _building("path-b", "path", 24.0)
    path_system.stage_output(quick_producer, "timber", 20.0)
    var quick: Array = [quick_depot, quick_producer, path_a, path_b]
    _check(is_equal_approx(path_system.travel_speed(quick, "district-1"), 24.0), "each path adds speed to the district")
    path_system.run_day(quick, ledger, 1)
    path_system.run_day(quick, ledger, 2)
    _check(is_equal_approx(float(quick_depot["inventory"].get("timber", 0.0)), 20.0), "paths shorten the trip to one day")

    # Capacity grows with warehouses and paths.
    var growing = _logistics({"haul_capacity_per_warehouse": 40.0, "haul_capacity_per_path": 12.0})
    _check(is_equal_approx(growing.haul_capacity([warehouse, path_a, path_b], "district-1"), 94.0), "warehouses and paths raise daily haul capacity")

    # Full storage keeps goods at the producer instead of destroying them.
    var full_system = _logistics()
    var tiny := _building("tiny", "warehouse", 0.0, {"accepts_inventory": true, "is_storage": true, "storage_capacity": 10.0})
    var full_producer := _building("full-source", "woodcutter", 4.0)
    full_system.stage_output(full_producer, "timber", 25.0)
    var cramped: Array = [tiny, full_producer]
    var full_report: Dictionary = full_system.run_day(cramped, ledger, 1)
    _check(is_equal_approx(_stock(cramped, "timber"), 25.0) and is_equal_approx(float(tiny["inventory"].get("timber", 0.0)), 10.0), "goods that do not fit wait at the producer")
    _check(float(full_report["districts"]["district-1"].get("waiting_for_storage", 0.0)) > 14.0, "the report names full storage as the reason")

    # Scarce goods are hauled first when capacity is short.
    var priority_system = _logistics({"haul_capacity_base": 10.0})
    var stocked := _building("stocked", "warehouse", 0.0, {"accepts_inventory": true, "is_storage": true, "storage_capacity": 650.0, "inventory": {"timber": 200.0}})
    var mixed := _building("mixed", "woodcutter", 4.0)
    priority_system.stage_output(mixed, "timber", 10.0)
    priority_system.stage_output(mixed, "stone", 10.0)
    var scarce: Array = [stocked, mixed]
    priority_system.run_day(scarce, ledger, 1)
    _check(is_equal_approx(float(stocked["inventory"].get("stone", 0.0)), 10.0) and is_equal_approx(float(mixed["outbox"].get("timber", 0.0)), 10.0), "the scarcer resource is hauled first")

    # Save and load of shipments.
    var saved: Dictionary = far_system.get_snapshot()
    var restored = _logistics()
    far_system.stage_output(far_producer, "timber", 5.0)
    far_system.run_day(far, ledger, 4)
    saved = far_system.get_snapshot()
    _check(restored.restore_snapshot(saved, {"timber": {}}), "shipments restore from a snapshot")
    _check(restored.shipments.size() == far_system.shipments.size(), "restored shipments match the saved ones")
    _check(not restored.restore_snapshot({"shipments": [{"resource": "bogus", "amount": 5.0}]}, {"timber": {}}), "unknown resources in a save are rejected")
    _check(not restored.restore_snapshot({"shipments": [{"resource": "timber", "amount": -3.0}]}, {"timber": {}}), "negative cargo in a save is rejected")

    # Whole colony: goods are conserved through production, hauling and consumption.
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(40721)
    _check(sim.build_at("woodcutter", World.tile_to_angle(12.0)), "a woodcutter can be built for the logistics check")
    for day_index in range(3):
        sim.advance_day()
    var before := _colony_total(sim, "timber")
    var produced := 0.0
    var consumed := 0.0
    for day_index in range(4):
        sim.advance_day()
        produced += float(sim.last_production.get("timber", 0.0))
        consumed += float(sim.last_consumption.get("timber", 0.0))
    _check(absf(_colony_total(sim, "timber") - (before + produced - consumed)) < 0.01, "timber is conserved: stock + outbox + transit = before + produced - consumed")
    var logistics_report: Dictionary = sim.get_logistics_report()
    _check(logistics_report.get("districts", {}).has("district-1") and float(logistics_report["districts"]["district-1"].get("capacity", 0.0)) >= 80.0, "the colony reports its haul capacity per district")

    # Demolition cannot lose goods waiting in an outbox.
    var wood_id := ""
    for building in sim.buildings:
        if String(building.get("type", "")) == "woodcutter":
            wood_id = String(building.get("id", ""))
    var wood: Dictionary = sim._find_building(wood_id)
    wood["outbox"] = {"timber": 6.0}
    var timber_before := _colony_total(sim, "timber")
    sim._ledger.withdraw(sim.buildings, "district-1", "food", 120.0)
    var demolished: bool = sim.demolish_building(wood_id)
    _check(demolished, "a producer with waiting goods can be demolished when storage has room")
    _check(_colony_total(sim, "timber") >= timber_before - 0.01, "goods waiting in the demolished building's outbox are moved to storage")

    # Colony save/load keeps shipments and outboxes.
    sim.buildings[1]["outbox"] = {"stone": 3.0}
    var snapshot: Dictionary = sim.get_snapshot()
    _check(int(snapshot.get("schema_version", 0)) == 7 and snapshot.has("logistics"), "the colony save includes logistics")
    var copy = SimulationScript.new()
    root.add_child(copy)
    await process_frame
    _check(copy.restore_snapshot(snapshot.duplicate(true)), "a colony with logistics state restores")
    _check(is_equal_approx(float(copy.buildings[1].get("outbox", {}).get("stone", 0.0)), 3.0), "outbox contents survive a save and load")

    if failures.is_empty():
        print("LOGISTICS_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("LOGISTICS_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _colony_total(sim, resource_id: String) -> float:
    var total := 0.0
    for building in sim.buildings:
        total += float(building.get("inventory", {}).get(resource_id, 0.0)) + float(building.get("outbox", {}).get(resource_id, 0.0))
    return total + float(sim._logistics.in_transit_total(resource_id))


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
