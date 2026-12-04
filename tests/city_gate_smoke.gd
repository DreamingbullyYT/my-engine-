extends SceneTree

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const CitizenModel = preload("res://colony/citizens/citizen_model.gd")
const RouteSystem = preload("res://colony/route_system.gd")
const LedgerScript = preload("res://colony/resource_ledger.gd")

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    await process_frame
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    _check(World.RADIUS >= 50000.0, "home planet uses large simulation radius")
    _check(absf(World.TILE_ANGLE - 0.00024) < 0.0000001, "local city tiles use small angular increments")
    _check(World.ground_sagitta(12.0) < 0.01, "local city curvature remains shallow")
    _check(World.surface_to_local(World.tile_to_angle(1.0)).x > 11.9, "radial tile mapping preserves local arc length")

    sim.start_new_game(40721)
    var summary: Dictionary = sim.get_summary()
    _check(int(summary.get("population", 0)) == 12, "starting population contains persistent individuals")
    _check(int(summary.get("housing_capacity", 0)) >= 12, "starting settlement has adequate housing")
    _check(int(summary.get("housed", 0)) == 12, "starting residents receive homes")
    _check(int(summary.get("employed", 0)) >= 4, "starting workforce is assigned to real jobs")
    _check(not sim.build_at("rocket_launch_pad", World.tile_to_angle(15.0)), "city catalogue does not expose playable rocket content")

    var path_angle := World.tile_to_angle(12.0)
    _check(sim.can_place_at("path", path_angle), "adjacent path can extend the settlement network")
    _check(sim.build_at("path", path_angle), "path construction consumes district resources")
    var woodcutter_angle := World.tile_to_angle(16.0)
    _check(sim.can_place_at("woodcutter", woodcutter_angle), "new building can attach to connected public path")
    _check(sim.build_at("woodcutter", woodcutter_angle), "productive building begins construction")
    var shaft_angle := World.tile_to_angle(20.0)
    _check(sim.can_place_at("access_shaft", shaft_angle), "surface access shaft attaches beside the existing settlement")
    _check(sim.build_at("access_shaft", shaft_angle), "surface access shaft begins a real building construction")
    var shaft_id := ""
    for building in sim.buildings:
        if String(building.get("type", "")) == "access_shaft":
            shaft_id = String(building.get("id", ""))
    var shaft_sector: int = 20
    _check(not sim.excavate_underground(shaft_sector, 1), "unfinished access shaft cannot open the underground")
    var starting_timber_deposit: Dictionary = sim.inspect_surface_deposit(woodcutter_angle, "timber")
    _check(float(starting_timber_deposit.get("remaining", 0.0)) > 0.0, "seeded surface sector contains a finite timber deposit")
    for day_index in range(3):
        sim.advance_day()
    var timber_after := float(sim.get_resource_summary().get("timber", 0.0))
    _check(timber_after > 45.0, "staffed wood production adds timber to the connected district")
    var remaining_timber_deposit: Dictionary = sim.inspect_surface_deposit(woodcutter_angle, "timber")
    _check(float(remaining_timber_deposit.get("remaining", 0.0)) < float(starting_timber_deposit.get("remaining", 0.0)), "surface extraction depletes the actual sector deposit")
    var initial_underground_state: Dictionary = sim.get_underground_state()
    _check(initial_underground_state.get("entrances", []).size() == 1, "completed access shaft creates the only surface entrance")
    var shaft_entrance: Dictionary = initial_underground_state.get("entrances", [])[0]
    shaft_sector = int(shaft_entrance.get("sector", -999))
    _check(String(shaft_entrance.get("shaft_id", "")) == shaft_id, "surface entrance is bound to the completed shaft ID")
    _check(sim.excavate_underground(shaft_sector, 1), "first underground cell requires and uses a completed shaft")
    _check(not sim.excavate_underground(shaft_sector, 1), "an excavated cell cannot be excavated twice")
    _check(sim.excavate_underground(shaft_sector, 2), "excavation can extend deeper from an adjacent connected cell")
    _check(sim.excavate_underground(shaft_sector + 1, 1), "excavation can branch sideways from the connected passage")
    _check(not sim.excavate_underground(shaft_sector + 20, 1), "disconnected underground cells cannot be created without access")
    var underground_state: Dictionary = sim.get_underground_state()
    _check(int(underground_state.get("cell_count", 0)) == 3, "underground passages have persistent logical cell identity")
    _check(int(underground_state.get("max_depth_cells", 0)) > 12, "underground depth is data-driven and is not limited to twelve layers")
    var underground_cell: Dictionary = sim.inspect_underground_cell(shaft_sector, 1)
    _check(String(underground_cell.get("deposit_resource", "")) in ["ore", "stone", "metal"], "underground geological deposits are generated from world seed and cell coordinates")
    var underground_extract: Dictionary = sim.extract_underground_deposit(shaft_sector, 1, 100000.0)
    _check(float(underground_extract.get("amount", 0.0)) > 0.0 and float(underground_extract.get("remaining", 0.0)) <= 0.0001, "underground mineral deposits are finite and exhaustible")

    var lab_angle := World.tile_to_angle(-12.0)
    _check(sim.can_place_at("research_lab", lab_angle), "research institute is available without a circular prerequisite")
    _check(sim.build_at("research_lab", lab_angle), "research institute can be built from starter materials")
    for day_index in range(8):
        sim.advance_day()
    _check(float(sim.get_resource_summary().get("knowledge", 0.0)) >= 8.0, "research institute produces knowledge through an operating recipe")
    _check(sim.start_research("materials_processing"), "research requires an operating lab and real stored inputs")
    for day_index in range(4):
        sim.advance_day()
    var research_state: Dictionary = sim.get_research_state()
    _check("materials_processing" in research_state.get("completed", []), "multi-day research unlock completes")

    var sawmill_angle := World.tile_to_angle(-16.0)
    _check(sim.can_build("sawmill"), "technology unlock exposes industrial processing")
    _check(sim.can_place_at("sawmill", sawmill_angle), "sawmill placement uses radial surface footprint")
    _check(sim.build_at("sawmill", sawmill_angle), "multi-stage production facility can be constructed")
    var planks_day := -1
    for day_index in range(12):
        sim.advance_day()
        if planks_day < 0 and float(sim.get_resource_summary().get("planks", 0.0)) > 0.0:
            planks_day = day_index + 1
    _check(planks_day > 0, "multi-step timber-to-planks production works (planks after %d days)" % planks_day)
    _check(planks_day > 4, "timber has to be hauled to the sawmill, so planks take longer than construction alone (%d)" % planks_day)

    var citizen_id := String(sim.citizens[0].get("id", ""))
    var report: Dictionary = sim.get_citizen_report(citizen_id)
    _check(not report.is_empty() and report.has("happiness_breakdown"), "citizen inspector exposes individual wellbeing factors")
    var citizen := CitizenModel.create_citizen("test-shortage", "Test Resident", 30)
    var before_health := float(citizen.get("health", 1.0))
    var before_happiness := float(citizen.get("happiness", 0.0))
    for day_index in range(40):
        citizen = CitizenModel.update_daily(citizen, {"food":0.0,"water":0.0,"sanitation":0.0})
    _check(float(citizen.get("health", 1.0)) < before_health, "food, water and sanitation shortages have health consequences")
    _check(float(citizen.get("happiness", 1.0)) < before_happiness, "essential shortages reduce happiness")

    var governance := sim.get_governance_state()
    _check(governance.get("policies", {}).has("rationing"), "city has inspectable policy controls")
    _check(sim.set_policy("rationing", true), "rationing policy can be enabled")
    sim.set_mayor_delegation(1)
    _check(int(sim.get_governance_state().get("delegation", 0)) == 1, "mayor delegation is explicit and persistent")
    sim.open_city_event()
    _check(not sim.get_governance_state().get("event", {}).is_empty(), "city event creates a choice rather than a silent bonus")

    var saved_deposit_remaining := float(sim.inspect_surface_deposit(woodcutter_angle, "timber").get("remaining", 0.0))
    var saved_underground_cells: int = sim.get_underground_state().get("cells", []).size()
    var snapshot: Dictionary = sim.get_snapshot()
    _check(int(snapshot.get("schema_version", 0)) == 7, "save schema includes persistent terrain state and building elevation")
    var saved_day := int(snapshot.get("day", 0))
    sim.day = saved_day + 20
    _check(sim.restore_snapshot(snapshot), "versioned save snapshot restores")
    _check(sim.day == saved_day, "restore returns the same simulation day")
    _check(is_equal_approx(float(sim.inspect_surface_deposit(woodcutter_angle, "timber").get("remaining", 0.0)), saved_deposit_remaining), "save/load preserves remaining surface deposit quantities")
    _check(sim.get_underground_state().get("cells", []).size() == saved_underground_cells, "save/load restores underground topology and excavated cells")
    _check(sim.get_underground_state().get("entrances", []).size() == 1, "save/load preserves the completed surface access shaft")
    var shaft_report_before_demolition: Dictionary = sim.get_building_report(shaft_id)
    _check(shaft_report_before_demolition.get("inventory", {}).is_empty(), "infrastructure without storage cannot accumulate unrelated district inventory")
    var demolition_result := sim.demolish_building(shaft_id)
    _check(demolition_result, "a completed access shaft can be demolished without orphaning stored resources")
    var abandoned_underground: Dictionary = sim.get_underground_state()
    _check(abandoned_underground.get("entrances", []).is_empty(), "demolishing a shaft closes that surface access point")
    _check(abandoned_underground.get("cells", []).size() == saved_underground_cells, "demolishing a shaft does not delete persistent underground passages")
    _check(not sim.excavate_underground(shaft_sector, 3), "abandoned tunnels cannot be extended without a live shaft or another reachable access")
    var legacy := snapshot.duplicate(true)
    legacy["schema_version"] = 2
    _check(sim.restore_snapshot(legacy), "previous city schema remains migratable")
    _check(sim.get_underground_state().get("entrances", []).size() == 1, "legacy snapshots reconstruct entrances from completed access shafts")
    _check(sim.get_underground_state().get("cells", []).is_empty(), "legacy snapshots do not invent underground cells that were never saved")

    var finite_deposit_system = preload("res://mining/surface_deposit_system.gd").new()
    finite_deposit_system.reset(40721)
    var test_sector: int = finite_deposit_system.sector_for_angle(woodcutter_angle)
    var finite_amount: float = finite_deposit_system.get_available(test_sector, "timber")
    var deterministic_copy = preload("res://mining/surface_deposit_system.gd").new()
    deterministic_copy.reset(40721)
    _check(is_equal_approx(deterministic_copy.get_available(test_sector, "timber"), finite_amount), "same seed and surface sector produce the same initial deposit")
    var returned_extract: float = finite_deposit_system.extract(test_sector, "timber", 5.0)
    _check(finite_deposit_system.return_unstored(test_sector, "timber", returned_extract), "un-stored extraction can be returned")
    _check(is_equal_approx(finite_deposit_system.get_available(test_sector, "timber"), finite_amount), "storage overflow does not destroy natural deposit stock")
    var overdrawn: float = finite_deposit_system.extract(test_sector, "timber", finite_amount + 50.0)
    _check(is_equal_approx(overdrawn, finite_amount), "deposit extraction is capped at the finite remaining quantity")
    _check(finite_deposit_system.get_available(test_sector, "timber") <= 0.0001, "exhausted surface deposit cannot produce more material")
    var deposit_snapshot: Dictionary = finite_deposit_system.get_snapshot()
    var restored_deposit_system = preload("res://mining/surface_deposit_system.gd").new()
    _check(restored_deposit_system.restore_snapshot(deposit_snapshot), "finite deposit catalogue snapshot validates")
    _check(restored_deposit_system.get_available(test_sector, "timber") <= 0.0001, "exhausted deposit remains exhausted after snapshot restore")

    var disconnected: Array = [
        {"id":"a","angle":World.tile_to_angle(-50.0),"width_tiles":2.0},
        {"id":"b","angle":World.tile_to_angle(50.0),"width_tiles":2.0}
    ]
    var routes := RouteSystem.new()
    routes.assign_districts(disconnected)
    _check(String(disconnected[0].get("district_id","")) != String(disconnected[1].get("district_id","")), "disconnected colonies receive separate logistics districts")
    var ledger := LedgerScript.new()
    disconnected[0]["inventory"] = {"metal":50.0}
    disconnected[1]["inventory"] = {}
    _check(ledger.withdraw(disconnected, String(disconnected[1]["district_id"]), "metal", 5.0) == 0.0, "resources cannot teleport between disconnected districts")

    if failures.is_empty():
        print("CITY_GATE_SMOKE: PASS — %d assertions" % checks)
        sim.queue_free()
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("CITY_GATE_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        sim.queue_free()
        quit(1)

func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
