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

    var path_angle := World.tile_to_angle(11.0)
    _check(sim.can_place_at("path", path_angle), "adjacent path can extend the settlement network")
    _check(sim.build_at("path", path_angle), "path construction consumes district resources")
    var woodcutter_angle := World.tile_to_angle(14.0)
    _check(sim.can_place_at("woodcutter", woodcutter_angle), "new building can attach to connected public path")
    _check(sim.build_at("woodcutter", woodcutter_angle), "productive building begins construction")
    var starting_timber_deposit: Dictionary = sim.inspect_surface_deposit(woodcutter_angle, "timber")
    _check(float(starting_timber_deposit.get("remaining", 0.0)) > 0.0, "seeded surface sector contains a finite timber deposit")
    for day_index in range(3):
        sim.advance_day()
    var timber_after := float(sim.get_resource_summary().get("timber", 0.0))
    _check(timber_after > 45.0, "staffed wood production adds timber to the connected district")
    var remaining_timber_deposit: Dictionary = sim.inspect_surface_deposit(woodcutter_angle, "timber")
    _check(float(remaining_timber_deposit.get("remaining", 0.0)) < float(starting_timber_deposit.get("remaining", 0.0)), "surface extraction depletes the actual sector deposit")

    var lab_angle := World.tile_to_angle(-13.0)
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

    var sawmill_angle := World.tile_to_angle(-18.0)
    _check(sim.can_build("sawmill"), "technology unlock exposes industrial processing")
    _check(sim.can_place_at("sawmill", sawmill_angle), "sawmill placement uses radial surface footprint")
    _check(sim.build_at("sawmill", sawmill_angle), "multi-stage production facility can be constructed")
    for day_index in range(5):
        sim.advance_day()
    _check(float(sim.get_resource_summary().get("planks", 0.0)) > 0.0, "multi-step timber-to-planks production works")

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
    var snapshot: Dictionary = sim.get_snapshot()
    _check(int(snapshot.get("schema_version", 0)) == 4, "save schema includes persistent finite surface deposits")
    var saved_day := int(snapshot.get("day", 0))
    sim.day = saved_day + 20
    _check(sim.restore_snapshot(snapshot), "versioned save snapshot restores")
    _check(sim.day == saved_day, "restore returns the same simulation day")
    _check(is_equal_approx(float(sim.inspect_surface_deposit(woodcutter_angle, "timber").get("remaining", 0.0)), saved_deposit_remaining), "save/load preserves remaining surface deposit quantities")
    var legacy := snapshot.duplicate(true)
    legacy["schema_version"] = 2
    _check(sim.restore_snapshot(legacy), "previous city schema remains migratable")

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
