extends SceneTree

## Citizen routines published by the colony: commute, work, school, medical care,
## leisure, commute home and sleep, keyed to the simulation day fraction.

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const RoutineScript = preload("res://colony/routine_system.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await process_frame
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(40721)

    _check(RoutineScript.phase_at(0.0) == "commute_out" and RoutineScript.phase_at(0.2) == "work" and RoutineScript.phase_at(0.5) == "leisure" and RoutineScript.phase_at(0.64) == "commute_home" and RoutineScript.phase_at(0.9) == "night", "day fraction maps to the five routine phases")

    sim.set_day_fraction(0.2)
    var worked := 0
    var employed_ok := true
    var idle_ok := true
    for citizen in sim.citizens:
        var job_id := String(citizen.get("job_building_id", ""))
        if job_id.is_empty():
            idle_ok = idle_ok and String(citizen.get("activity", "")) in ["resting", "leisure"]
        else:
            worked += 1
            employed_ok = employed_ok and String(citizen.get("activity", "")) == "working" and String(citizen.get("activity_target_id", "")) == job_id
    _check(worked >= 4 and employed_ok, "employed residents work at their assigned building during the day")
    _check(idle_ok, "residents without a job rest or relax by day")

    sim.set_day_fraction(0.01)
    var commuting_ok := true
    for citizen in sim.citizens:
        if not String(citizen.get("job_building_id", "")).is_empty():
            commuting_ok = commuting_ok and String(citizen.get("activity", "")) == "commuting" and String(citizen.get("activity_target_id", "")) == String(citizen.get("job_building_id", ""))
    _check(commuting_ok, "employed residents commute to work at dawn")

    sim.set_day_fraction(0.64)
    var home_ok := true
    for citizen in sim.citizens:
        home_ok = home_ok and String(citizen.get("activity", "")) == "commuting" and String(citizen.get("activity_target_id", "")) == String(citizen.get("home_id", ""))
    _check(home_ok, "everyone commutes home in the evening")

    sim.set_day_fraction(0.9)
    var sleep_ok := true
    for citizen in sim.citizens:
        sleep_ok = sleep_ok and String(citizen.get("activity", "")) == "sleeping" and String(citizen.get("activity_target_id", "")) == String(citizen.get("home_id", ""))
    _check(sleep_ok, "residents sleep at home at night")
    _check(int(sim.get_routine_summary().get("counts", {}).get("sleeping", 0)) == sim.citizens.size(), "routine summary counts what residents do")

    # Evening leisure needs a real venue; without one residents rest at home.
    sim.set_day_fraction(0.5)
    _check(String(sim.citizens[0].get("activity", "")) == "resting", "without a park or hall residents rest at home in the evening")
    _check(sim.build_at("park", World.tile_to_angle(12.0)), "a park can be built beside the settlement")
    for day_index in range(4):
        sim.advance_day()
    sim.set_day_fraction(0.5)
    var park_id := ""
    for building in sim.buildings:
        if String(building.get("type", "")) == "park":
            park_id = String(building.get("id", ""))
    var at_park := 0
    for citizen in sim.citizens:
        if String(citizen.get("activity", "")) == "leisure" and String(citizen.get("activity_target_id", "")) == park_id:
            at_park += 1
    _check(not park_id.is_empty() and at_park == sim.citizens.size(), "residents spend their evening at the completed park")

    # Illness and school change the daytime plan.
    var sick: Dictionary = sim.citizens[0]
    sick["status"] = "sick"
    sick["health"] = 0.3
    sim.set_day_fraction(0.2)
    _check(String(sim.citizens[0].get("activity", "")) == "sick_rest" and String(sim.citizens[0].get("activity_target_id", "")) == String(sim.citizens[0].get("home_id", "")), "a sick resident without a clinic rests at home")
    sim.citizens[0]["status"] = "employed"
    sim.citizens[0]["health"] = 1.0
    sim.citizens[1]["age"] = 9
    sim.set_day_fraction(0.2)
    _check(String(sim.citizens[1].get("activity", "")) != "working", "a child does not work a full-time job")

    # The plan is deterministic and survives a save.
    sim.set_day_fraction(0.3)
    var before: Array = []
    for citizen in sim.citizens:
        before.append([String(citizen.get("activity", "")), String(citizen.get("activity_target_id", ""))])
    var snapshot: Dictionary = sim.get_snapshot()
    var copy = SimulationScript.new()
    root.add_child(copy)
    await process_frame
    _check(copy.restore_snapshot(snapshot.duplicate(true)), "snapshot restores for the routine check")
    copy.set_day_fraction(0.3)
    var after: Array = []
    for citizen in copy.citizens:
        after.append([String(citizen.get("activity", "")), String(citizen.get("activity_target_id", ""))])
    _check(before == after, "routines are deterministic and survive a save and load")

    if failures.is_empty():
        print("ROUTINE_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("ROUTINE_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
