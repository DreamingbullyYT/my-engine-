extends SceneTree

## Eras, goals and scenarios: data-driven progress, one-time rewards, scenario outcomes
## and save/load (CityProgressionSystem + colony integration).

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const ProgressionScript = preload("res://colony/progression_system.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await process_frame
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://colony/data/progression.json"))
    var system = ProgressionScript.new()
    system.configure(data)
    system.reset("settlement")
    _check(system.era_id == "landing" and system.era_label() == "Landing Camp", "a new city starts in the first era")
    _check(system.eras.size() >= 4 and system.objectives.size() >= 8 and system.scenarios.size() >= 3, "progression ships with several eras, goals and scenarios")

    # Pure measurement rules.
    var context := {"population": 12, "happiness": 0.7, "buildings": {"habitat": 2}, "stacked": 0, "stocks": {"food": 50.0}, "techs": 1, "excavated": 0}
    _check(bool(system.measure({"kind": "building_count", "building": "habitat", "min": 2}, context)["met"]), "building count goal is met by enough buildings")
    _check(not bool(system.measure({"kind": "stock", "resource": "food", "min": 100}, context)["met"]), "stock goal is not met by too little stock")
    _check(not bool(system.measure({"kind": "produced", "resource": "planks", "min": 1}, context)["met"]), "produced goal starts at zero")
    system.record_production({"planks": 30.0})
    system.record_production({"planks": 12.0})
    _check(bool(system.measure({"kind": "produced", "resource": "planks", "min": 40}, context)["met"]), "produced goal sums the lifetime output")

    # Era step needs population, buildings and happiness together.
    var result: Dictionary = system.evaluate(context, 3)
    _check(system.era_id == "settlement", "enough residents and homes reach the settlement era")
    _check(float(result["rewards"].get("credits", 0.0)) >= 60.0, "entering an era pays its reward")
    _check("first_homes" in system.completed_objectives, "goals are completed when their condition holds")
    var again: Dictionary = system.evaluate(context, 4)
    _check(again["rewards"].is_empty() and again["messages"].is_empty(), "rewards are paid only once")
    var town: Dictionary = system.next_era_requirements(context)
    _check(String(town["id"]) == "town" and not town["rows"].is_empty(), "the next era lists what is still missing")
    var needs_clinic := false
    for row in town["rows"]:
        if String(row["label"]) == "clinic" and not bool(row["met"]):
            needs_clinic = true
    _check(needs_clinic, "missing buildings are reported per requirement")
    context["population"] = 40
    context["happiness"] = 0.4
    context["buildings"] = {"habitat": 4, "clinic": 1, "school": 1}
    system.evaluate(context, 5)
    _check(system.era_id == "settlement", "low happiness blocks the next era")
    context["happiness"] = 0.6
    system.evaluate(context, 6)
    _check(system.era_id == "town", "all requirements together reach the next era")

    # Scenario outcomes.
    system.reset("frontier")
    _check(system.scenario_id == "frontier" and system.scenario_state == "active", "scenario selection is stored")
    var fail_context := {"population": 5, "happiness": 0.3, "buildings": {}, "stacked": 0, "stocks": {}, "techs": 0, "excavated": 0}
    system.evaluate(fail_context, 30)
    _check(system.scenario_state == "active", "a scenario stays active before its deadline")
    system.evaluate(fail_context, 61)
    _check(system.scenario_state == "lost", "missing the goal by the deadline loses the scenario")
    system.reset("frontier")
    system.evaluate({"population": 26, "happiness": 0.55, "buildings": {}, "stacked": 0, "stocks": {}, "techs": 0, "excavated": 0}, 40)
    _check(system.scenario_state == "won", "reaching the goal in time wins the scenario")
    system.reset("settlement")
    system.evaluate({"population": 31, "happiness": 0.65, "buildings": {}, "stacked": 0, "stocks": {}, "techs": 0, "excavated": 0}, 500)
    _check(system.scenario_state == "won", "an open-ended scenario can be won on any day")

    # Snapshot round trip and hostile input.
    var snapshot: Dictionary = system.get_snapshot()
    var copy = ProgressionScript.new()
    copy.configure(data)
    copy.restore_snapshot(snapshot.duplicate(true))
    _check(copy.era_id == system.era_id and copy.scenario_state == system.scenario_state and copy.completed_objectives == system.completed_objectives, "progression snapshot restores era, goals and scenario")
    copy.restore_snapshot({"era": "nonsense", "objectives": ["no_such_goal", "first_homes", "first_homes"], "produced": {"planks": -5, "stone": NAN}, "scenario": "ghost", "scenario_state": "weird"})
    _check(copy.era_id == "landing" and copy.scenario_id == "settlement" and copy.scenario_state == "active", "unknown era, scenario and state fall back safely")
    _check(copy.completed_objectives == ["first_homes"] and copy.lifetime_produced.is_empty(), "unknown goals, duplicates and invalid totals are dropped")

    # Colony integration.
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(40721)
    var report: Dictionary = sim.get_progress_report()
    _check(String(report["era_id"]) == "landing" and report["objectives"].size() == data["objectives"].size(), "the colony reports its era and goals")
    _check(sim.build_at("habitat", World.tile_to_angle(12.0)), "a second habitat can be started")
    var habitat_goal_done := false
    for day_index in range(3):
        sim.advance_day()
    for row in sim.get_progress_report()["objectives"]:
        if String(row["id"]) == "first_homes":
            habitat_goal_done = bool(row["done"])
    _check(habitat_goal_done, "finishing a second habitat completes its goal")
    var fresh = SimulationScript.new()
    root.add_child(fresh)
    await process_frame
    fresh.start_new_game(40721)
    var fresh_credits := float(fresh.get_resource_summary().get("credits", 0.0))
    fresh._progression.record_production({"planks": 50.0})
    fresh.evaluate_progress()
    _check(is_equal_approx(float(fresh.get_resource_summary().get("credits", 0.0)), fresh_credits + 60.0), "a completed goal pays its exact reward into the district stock")
    _check(fresh.last_progress_messages.size() == 1 and fresh.last_progress_messages[0].begins_with("Goal complete"), "completing a goal tells the player")
    var stack_before: bool = false
    for row in sim.get_progress_report()["objectives"]:
        if String(row["id"]) == "build_up":
            stack_before = bool(row["done"])
    _check(not stack_before, "the stacking goal is not done before anything is stacked")
    _check(sim.build_at("habitat", World.tile_to_angle(-8.0), 4), "a building can be stacked on a roof")
    for day_index in range(3):
        sim.advance_day()
    var stack_after := false
    for row in sim.get_progress_report()["objectives"]:
        if String(row["id"]) == "build_up":
            stack_after = bool(row["done"])
    _check(stack_after, "stacking a finished building completes the stacking goal")

    var saved: Dictionary = sim.get_snapshot()
    _check(saved.has("progression") and int(saved["schema_version"]) == 7, "the save keeps progression inside schema 7")
    var reloaded = SimulationScript.new()
    root.add_child(reloaded)
    await process_frame
    _check(reloaded.restore_snapshot(saved.duplicate(true)), "a save with progression restores")
    _check(reloaded.get_progress_report()["objectives"] == sim.get_progress_report()["objectives"], "save/load keeps the finished goals")
    var credits_saved := float(reloaded.get_resource_summary().get("credits", 0.0))
    reloaded.evaluate_progress()
    _check(is_equal_approx(credits_saved, float(reloaded.get_resource_summary().get("credits", 0.0))), "reloading does not pay old rewards again")

    var legacy: Dictionary = saved.duplicate(true)
    legacy.erase("progression")
    legacy.erase("events")
    legacy.erase("underground_facilities")
    var old_sim = SimulationScript.new()
    root.add_child(old_sim)
    await process_frame
    _check(old_sim.restore_snapshot(legacy), "a save made before progression still loads")
    var legacy_done := false
    for row in old_sim.get_progress_report()["objectives"]:
        if String(row["id"]) == "build_up":
            legacy_done = bool(row["done"])
    _check(legacy_done, "an older save counts what it already achieved without paying again")

    # Scenario choice changes the start.
    var hard = SimulationScript.new()
    root.add_child(hard)
    await process_frame
    hard.start_new_game(40721, "frontier")
    var rich = SimulationScript.new()
    root.add_child(rich)
    await process_frame
    rich.start_new_game(40721, "boom")
    var hard_food := float(hard.get_resource_summary().get("food", 0.0))
    var rich_food := float(rich.get_resource_summary().get("food", 0.0))
    _check(hard_food < 110.0 and rich_food > 110.0, "scenarios scale the starting supplies")
    _check(String(hard.get_progress_report()["scenario"]["id"]) == "frontier" and int(hard.get_progress_report()["scenario"]["days_left"]) > 0, "the frontier scenario reports its deadline")
    _check(String(sim.get_progress_report()["scenario"]["id"]) == "settlement" and int(sim.get_progress_report()["scenario"]["days_left"]) == -1, "the standard scenario has no deadline")
    hard.start_new_game(40721, "does_not_exist")
    _check(String(hard.get_progress_report()["scenario"]["id"]) == "settlement", "an unknown scenario falls back to the standard one")

    if failures.is_empty():
        print("PROGRESSION_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("PROGRESSION_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
