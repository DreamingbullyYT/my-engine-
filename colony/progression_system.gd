extends RefCounted
class_name CityProgressionSystem

## Eras, goals and scenarios. Everything is data driven (progression.json). The
## colony supplies a read-only context; this system decides what is complete and which
## rewards are earned, once.

var eras: Array = []
var objectives: Array = []
var scenarios: Dictionary = {}
var atmospheres: Dictionary = {}
var exposure_effects: Dictionary = {}
var era_id := "landing"
var completed_objectives: Array[String] = []
var lifetime_produced: Dictionary = {}
var scenario_id := "settlement"
var scenario_state := "active"
var log: Array[Dictionary] = []


func configure(data: Dictionary) -> void:
    eras = data.get("eras", [])
    objectives = data.get("objectives", [])
    scenarios = data.get("scenarios", {})
    atmospheres = data.get("atmospheres", {})
    exposure_effects = data.get("exposure_effects", {})


func reset(new_scenario_id: String = "settlement") -> void:
    scenario_id = new_scenario_id if scenarios.has(new_scenario_id) else "settlement"
    era_id = String(eras[0]["id"]) if not eras.is_empty() else "landing"
    completed_objectives.clear()
    lifetime_produced.clear()
    scenario_state = "active"
    log.clear()


func scenario() -> Dictionary:
    return scenarios.get(scenario_id, {})


## Atmosphere id of the active scenario ("breathable" unless the scenario says otherwise).
func atmosphere_id() -> String:
    var id := String(scenario().get("atmosphere", "breathable"))
    return id if atmospheres.has(id) else "breathable"


func atmosphere_label() -> String:
    return String(atmospheres.get(atmosphere_id(), {}).get("label", atmosphere_id()))


## 0 = safe to live outside, 1 = unprotected residents suffer the full daily effects.
func atmosphere_exposure() -> float:
    return clampf(float(atmospheres.get(atmosphere_id(), {}).get("exposure", 0.0)), 0.0, 1.0)


func record_production(produced: Dictionary) -> void:
    for resource_id in produced:
        lifetime_produced[String(resource_id)] = float(lifetime_produced.get(String(resource_id), 0.0)) + float(produced[resource_id])


## Checks one data condition against the context.
func measure(entry: Dictionary, context: Dictionary) -> Dictionary:
    var target := float(entry.get("min", 0.0))
    var current := 0.0
    match String(entry.get("kind", "")):
        "building_count":
            current = float(context.get("buildings", {}).get(String(entry.get("building", "")), 0))
        "population":
            current = float(context.get("population", 0))
        "stock":
            current = float(context.get("stocks", {}).get(String(entry.get("resource", "")), 0.0))
        "stacked":
            current = float(context.get("stacked", 0))
        "produced":
            current = float(lifetime_produced.get(String(entry.get("resource", "")), 0.0))
        "techs":
            current = float(context.get("techs", 0))
        "excavated":
            current = float(context.get("excavated", 0))
        "happiness":
            current = float(context.get("happiness", 0.0))
    return {"met": current + 0.00001 >= target, "current": current, "target": target}


func era_index() -> int:
    for index in range(eras.size()):
        if String(eras[index].get("id", "")) == era_id:
            return index
    return 0


func era_label() -> String:
    return String(eras[era_index()].get("label", era_id)) if not eras.is_empty() else era_id


## What the next era still needs: [{label, met, current, target}], empty at the last era.
func next_era_requirements(context: Dictionary) -> Dictionary:
    var next_index := era_index() + 1
    if next_index >= eras.size():
        return {}
    var next: Dictionary = eras[next_index]
    var rows: Array[Dictionary] = []
    var population := measure({"kind": "population", "min": float(next.get("min_population", 0))}, context)
    rows.append({"label": "population", "met": population["met"], "current": population["current"], "target": population["target"], "percent": false})
    var wanted: Dictionary = next.get("buildings", {})
    for building_type in wanted:
        var count := measure({"kind": "building_count", "building": building_type, "min": float(wanted[building_type])}, context)
        rows.append({"label": String(building_type), "met": count["met"], "current": count["current"], "target": count["target"], "percent": false})
    var happiness_target := float(next.get("min_happiness", 0.0))
    if happiness_target > 0.0:
        var happy := measure({"kind": "happiness", "min": happiness_target}, context)
        rows.append({"label": "happiness", "met": happy["met"], "current": happy["current"], "target": happy["target"], "percent": true})
    return {"id": String(next.get("id", "")), "label": String(next.get("label", "")), "rows": rows}


func objective_rows(context: Dictionary) -> Array[Dictionary]:
    var rows: Array[Dictionary] = []
    for entry in objectives:
        var id := String(entry.get("id", ""))
        var result := measure(entry, context)
        rows.append({
            "id": id, "label": String(entry.get("label", id)), "done": id in completed_objectives,
            "current": result["current"], "target": result["target"], "reward": entry.get("reward", {}),
            "percent": String(entry.get("kind", "")) == "happiness"
        })
    return rows


## Awards newly completed goals and era steps once. Returns {rewards, messages}.
func evaluate(context: Dictionary, day: int) -> Dictionary:
    var rewards: Dictionary = {}
    var messages: Array[String] = []
    for entry in objectives:
        var id := String(entry.get("id", ""))
        if id in completed_objectives or not bool(measure(entry, context)["met"]):
            continue
        completed_objectives.append(id)
        _add_rewards(rewards, entry.get("reward", {}))
        messages.append("Goal complete: %s" % String(entry.get("label", id)))
        log.append({"day": day, "kind": "goal", "id": id})
    var requirements := next_era_requirements(context)
    if not requirements.is_empty():
        var all_met := true
        for row in requirements["rows"]:
            all_met = all_met and bool(row["met"])
        if all_met:
            era_id = String(requirements["id"])
            _add_rewards(rewards, eras[era_index()].get("reward", {}))
            messages.append("New era: %s" % String(requirements["label"]))
            log.append({"day": day, "kind": "era", "id": era_id})
    if scenario_state == "active":
        var goal: Dictionary = scenario().get("goal", {})
        var reached := float(context.get("population", 0)) >= float(goal.get("population", 1.0e9)) and float(context.get("happiness", 0.0)) >= float(goal.get("happiness", 0.0))
        if reached:
            scenario_state = "won"
            messages.append("Scenario complete: %s" % String(scenario().get("label", scenario_id)))
            log.append({"day": day, "kind": "scenario", "id": "won"})
        elif int(goal.get("by_day", 0)) > 0 and day > int(goal["by_day"]):
            scenario_state = "lost"
            messages.append("Scenario deadline passed: %s" % String(scenario().get("label", scenario_id)))
            log.append({"day": day, "kind": "scenario", "id": "lost"})
    while log.size() > 40:
        log.pop_front()
    return {"rewards": rewards, "messages": messages}


func get_snapshot() -> Dictionary:
    return {"era": era_id, "objectives": completed_objectives.duplicate(), "produced": lifetime_produced.duplicate(true),
        "scenario": scenario_id, "scenario_state": scenario_state, "log": log.duplicate(true)}


func restore_snapshot(data: Dictionary) -> void:
    var restored_era := String(data.get("era", ""))
    era_id = restored_era if _has_era(restored_era) else (String(eras[0]["id"]) if not eras.is_empty() else "landing")
    completed_objectives.clear()
    for id in data.get("objectives", []):
        for entry in objectives:
            if String(entry.get("id", "")) == String(id) and not (String(id) in completed_objectives):
                completed_objectives.append(String(id))
    lifetime_produced.clear()
    var produced: Variant = data.get("produced", {})
    if produced is Dictionary:
        for resource_id in produced:
            var amount := float(produced[resource_id])
            if amount >= 0.0 and not is_nan(amount) and not is_inf(amount):
                lifetime_produced[String(resource_id)] = amount
    scenario_id = String(data.get("scenario", "settlement"))
    if not scenarios.has(scenario_id):
        scenario_id = "settlement"
    var state := String(data.get("scenario_state", "active"))
    scenario_state = state if state in ["active", "won", "lost"] else "active"
    log.clear()
    for entry in data.get("log", []):
        if entry is Dictionary:
            log.append(entry.duplicate(true))


func _has_era(id: String) -> bool:
    for entry in eras:
        if String(entry.get("id", "")) == id:
            return true
    return false


func _add_rewards(target: Dictionary, reward: Dictionary) -> void:
    for resource_id in reward:
        target[String(resource_id)] = float(target.get(String(resource_id), 0.0)) + float(reward[resource_id])
