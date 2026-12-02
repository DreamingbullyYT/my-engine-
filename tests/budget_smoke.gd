extends SceneTree

## City budget: taxes from employed residents, upkeep of operating buildings, tax levels,
## deficit wear, save/load and legacy saves.

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const BudgetScript = preload("res://colony/budget_system.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await process_frame
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://colony/data/budget.json"))
    var budget = BudgetScript.new()
    budget.configure(data)
    _check(budget.tax_level == "normal" and budget.tax_levels.size() == 3, "the budget starts at normal taxes with three levels")
    _check(not budget.set_tax_level("confiscation") and budget.tax_level == "normal", "unknown tax levels are refused")
    _check(budget.set_tax_level("high") and budget.tax_per_worker() > 0.9 and budget.happiness_effect() < 0.0, "high taxes pay more and cost happiness")
    _check(budget.set_tax_level("low") and budget.tax_per_worker() < 0.9 and budget.happiness_effect() > 0.0, "low taxes pay less and add happiness")
    budget.set_tax_level("normal")
    var finished := {"category": "services", "operational": true, "construction_days_remaining": 0}
    _check(budget.upkeep_of(finished) > budget.upkeep_of({"category": "infrastructure", "operational": true, "construction_days_remaining": 0}), "services cost more to run than paths")
    _check(is_equal_approx(budget.upkeep_of({"category": "mystery", "operational": true, "construction_days_remaining": 0}), budget.upkeep_default), "unknown categories use the default upkeep")
    _check(budget.upkeep_of({"category": "services", "operational": true, "construction_days_remaining": 2}) == 0.0, "buildings under construction cost nothing")
    _check(budget.upkeep_of({"category": "services", "operational": false, "construction_days_remaining": 0}) == 0.0, "broken buildings cost nothing")
    var assessment: Dictionary = budget.assess(
        [{"category": "housing", "operational": true, "district_id": "d1"}],
        [{"job_building_id": "b", "status": "employed", "district_id": "d1"}, {"job_building_id": "", "status": "unassigned", "district_id": "d1"}, {"job_building_id": "b", "status": "sick", "district_id": "d1"}])
    _check(is_equal_approx(float(assessment["income"]), budget.tax_per_worker()), "only healthy employed residents pay taxes")
    _check(is_equal_approx(float(assessment["due"]), 0.2), "upkeep is summed per building")
    _check(budget.deficit_wear(10.0, 10.0) == 0.0 and is_equal_approx(budget.deficit_wear(10.0, 0.0), budget.deficit_decay), "wear grows with the unpaid share")
    var copy = BudgetScript.new()
    copy.configure(data)
    copy.restore_snapshot({"tax_level": "nonsense"})
    _check(copy.tax_level == "normal", "an invalid saved tax level falls back to the default")
    budget.set_tax_level("high")
    copy.restore_snapshot(budget.get_snapshot())
    _check(copy.tax_level == "high", "the tax level survives a snapshot")

    # Colony: a normal day.
    var sim = await _new_sim()
    sim.advance_day()
    var report: Dictionary = sim.last_budget
    _check(float(report["income"]) > 0.0 and float(report["upkeep_due"]) > 0.0, "a day produces taxes and upkeep")
    _check(float(report["unpaid"]) == 0.0 and is_equal_approx(float(report["net"]), float(report["income"]) - float(report["upkeep"])), "a funded budget pays everything and reports the net")
    _check(float(report["net"]) > 0.0, "the starting settlement runs a surplus (%.2f)" % float(report["net"]))
    var projected: Dictionary = sim.get_budget_report()["projection"]
    _check(float(projected["income"]) > 0.0 and float(projected["due"]) > 0.0, "the budget report projects the next day")

    # Tax levels change real income and happiness.
    var low = await _new_sim()
    var high = await _new_sim()
    _check(low.set_tax_level("low") and high.set_tax_level("high") and not high.set_tax_level("nope"), "the colony switches tax level")
    low.advance_day()
    high.advance_day()
    _check(float(high.last_budget["income"]) > float(sim.last_budget["income"]) and float(low.last_budget["income"]) < float(sim.last_budget["income"]), "tax level scales the income actually collected")
    _check(_happiness(low) > _happiness(high), "low taxes leave residents happier than high taxes")

    # A bankrupt city: no credits, buildings wear out faster and the player is warned.
    var broke = await _new_sim()
    _drain_credits(broke)
    broke._budget.upkeep_categories = {}
    broke._budget.upkeep_default = 40.0
    broke.set_tax_level("low")
    for building in broke.buildings:
        building["condition"] = 1.0
    broke.advance_day()
    var wear := 1.0 - float(broke.buildings[0]["condition"])
    var solvent = await _new_sim()
    solvent._budget.upkeep_categories = {}
    solvent._budget.upkeep_default = 0.0
    solvent.advance_day()
    var normal_wear := 1.0 - float(solvent.buildings[0]["condition"])
    _check(float(broke.last_budget["unpaid"]) > 0.0, "an empty treasury leaves upkeep unpaid")
    _check(wear > normal_wear + 0.001, "unpaid upkeep wears buildings out faster")
    var warned := false
    for warning in broke.last_warnings:
        warned = warned or warning.begins_with("Budget deficit")
    _check(warned, "the player is warned about the deficit")

    # A full credit vault cannot hold the taxes; the player is told instead of silently losing them.
    var packed = await _new_sim()
    var vault_room: float = packed._ledger.network_room(packed.buildings, "district-1", "credits")
    packed._ledger.deposit(packed.buildings, "district-1", "credits", vault_room)
    _check(is_equal_approx(packed._ledger.network_room(packed.buildings, "district-1", "credits"), 0.0), "the credit vault can be filled to its limit")
    packed.advance_day()
    _check(float(packed.last_budget["income"]) < float(packed.last_budget["taxes_due"]), "taxes are limited by the credit vault")
    var told := false
    for warning in packed.last_warnings:
        told = told or warning.begins_with("Credit vault is full: ")
    _check(told, "the player is warned that taxes were lost to a full credit vault")

    # Credits do not take warehouse room: a warehouse packed with crates still accepts taxes.
    var crates = await _new_sim()
    for building in crates.buildings:
        if bool(building.get("accepts_inventory", false)):
            building["inventory"] = {"stone": float(building.get("storage_capacity", 0.0)) + 10.0}
    crates.advance_day()
    _check(float(crates.last_budget["income"]) >= float(crates.last_budget["taxes_due"]) - 0.01, "full crates do not block taxes")
    var blocked := false
    for warning in crates.last_warnings:
        blocked = blocked or warning.begins_with("Credit vault is full")
    _check(not blocked, "full crates raise no credit vault warning")

    # Save / load.
    high.advance_day()
    var snapshot: Dictionary = high.get_snapshot()
    _check(snapshot.has("budget") and int(snapshot["schema_version"]) == 7, "the tax level is saved inside schema 7")
    var loaded = await _new_sim()
    _check(loaded.restore_snapshot(snapshot.duplicate(true)) and String(loaded.get_budget_report()["tax_level"]) == "high", "a save restores the tax level")
    var legacy: Dictionary = snapshot.duplicate(true)
    legacy.erase("budget")
    var old_sim = await _new_sim()
    old_sim.set_tax_level("high")
    _check(old_sim.restore_snapshot(legacy) and String(old_sim.get_budget_report()["tax_level"]) == "normal", "a save without a budget starts at normal taxes")

    # Long run stays finite.
    var long_run = await _new_sim()
    for day_index in range(90):
        long_run.advance_day()
    var finite := true
    for resource_id in long_run.get_resource_summary():
        var amount := float(long_run.get_resource_summary()[resource_id])
        finite = finite and amount >= 0.0 and not is_nan(amount) and not is_inf(amount)
    _check(finite, "stocks stay finite and non-negative over 90 days with a budget")

    if failures.is_empty():
        print("BUDGET_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("BUDGET_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _new_sim():
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    return sim


func _drain_credits(sim) -> void:
    for building in sim.buildings:
        building["inventory"]["credits"] = 0.0


func _happiness(sim) -> float:
    return float(sim.get_summary().get("happiness", 0.0))


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
