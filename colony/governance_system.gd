extends RefCounted
class_name ColonyGovernanceSystem

var policies: Dictionary = {"rationing": false, "safety_first": true, "education_fund": false}
var delegation_level := 0
var action_log: Array[Dictionary] = []
var active_event: Dictionary = {}
var faction_approval: Dictionary = {"residents": 0.65, "workers": 0.6, "researchers": 0.5}

func set_policy(policy_id: String, enabled: bool, day: int) -> bool:
    if not policies.has(policy_id):
        return false
    policies[policy_id] = enabled
    action_log.append({"day": day, "actor": "player", "action": "policy", "id": policy_id, "enabled": enabled})
    return true

func set_delegation(level: int, day: int) -> void:
    delegation_level = clampi(level, 0, 3)
    action_log.append({"day": day, "actor": "player", "action": "delegation", "level": delegation_level})

func advise(buildings: Array, citizens: Array) -> Array[String]:
    var advice: Array[String] = []
    if citizens.is_empty():
        return advice
    var low_food := 0
    var low_health := 0
    for citizen in citizens:
        if float(citizen.get("needs", {}).get("food", 1.0)) < 0.25:
            low_food += 1
        if float(citizen.get("health", 1.0)) < 0.45:
            low_health += 1
    if low_food > 0:
        advice.append("%d citizens have critical food needs." % low_food)
    if low_health > 0:
        advice.append("%d citizens need medical attention." % low_health)
    if buildings.is_empty():
        advice.append("Build a connected settlement and storage network.")
    return advice

func run_mayor_day(buildings: Array, citizens: Array, day: int) -> void:
    if delegation_level <= 0:
        return
    var advice := advise(buildings, citizens)
    if advice.is_empty():
        return
    action_log.append({"day": day, "actor": "mayor", "action": "advice", "message": advice[0], "delegation": delegation_level})

func open_event(event_id: String, title: String, description: String, choices: Array) -> void:
    active_event = {"id": event_id, "title": title, "description": description, "choices": choices}

func resolve_event(choice_id: String, day: int) -> bool:
    if active_event.is_empty():
        return false
    action_log.append({"day": day, "actor": "player", "action": "event_choice", "event": active_event.get("id", ""), "choice": choice_id})
    active_event = {}
    return true

func record_faction_approval(citizen_happiness: float, worker_conditions: float, research_progress: float) -> void:
    faction_approval["residents"] = lerpf(float(faction_approval["residents"]), citizen_happiness, 0.15)
    faction_approval["workers"] = lerpf(float(faction_approval["workers"]), worker_conditions, 0.15)
    faction_approval["researchers"] = lerpf(float(faction_approval["researchers"]), research_progress, 0.15)
