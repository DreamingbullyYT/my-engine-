extends RefCounted
class_name CitizenModel

const NEEDS := ["food", "water", "housing", "safety", "healthcare", "sanitation", "education", "recreation", "social"]

static func create_citizen(citizen_id: String, name: String, age: int, home_id: String = "", job_id: String = "") -> Dictionary:
    var needs: Dictionary = {}
    for need in NEEDS:
        needs[need] = 0.78 if need in ["food", "water", "housing"] else 0.55
    return {
        "id": citizen_id,
        "name": name,
        "age": age,
        "home_id": home_id,
        "job_building_id": job_id,
        "district_id": "district-1",
        "skills": {"agriculture": 0.25, "industry": 0.25, "science": 0.1, "service": 0.1},
        "experience": 0.0,
        "traits": [],
        "needs": needs,
        "health": 1.0,
        "happiness": 0.65,
        "activity": "idle",
        "status": "unassigned",
        "position_angle": 0.0,
        "work_priority": 1.0,
        "manual_job": false,
        "days_sick": 0,
        "history": []
    }

static func average_need(citizen: Dictionary) -> float:
    var needs: Dictionary = citizen.get("needs", {})
    if needs.is_empty():
        return 0.0
    var sum := 0.0
    for value in needs.values():
        sum += clampf(float(value), 0.0, 1.0)
    return sum / float(needs.size())

static func happiness_breakdown(citizen: Dictionary) -> Dictionary:
    var needs: Dictionary = citizen.get("needs", {})
    return {
        "living": (float(needs.get("housing", 0.0)) + float(needs.get("food", 0.0)) + float(needs.get("water", 0.0))) / 3.0,
        "safety": float(needs.get("safety", 0.0)),
        "health": float(needs.get("healthcare", 0.0)) * float(citizen.get("health", 0.0)),
        "learning": float(needs.get("education", 0.0)),
        "social": (float(needs.get("social", 0.0)) + float(needs.get("recreation", 0.0))) * 0.5,
        "purpose": 1.0 if not String(citizen.get("job_building_id", "")).is_empty() else 0.35
    }

static func update_daily(citizen: Dictionary, service: Dictionary, policy: Dictionary = {}) -> Dictionary:
    var updated := citizen.duplicate(true)
    var needs: Dictionary = updated.get("needs", {})
    var consumption_factor := 1.0
    if bool(policy.get("rationing", false)):
        consumption_factor = 0.8
    for need in NEEDS:
        var current := float(needs.get(need, 0.5))
        var supply := clampf(float(service.get(need, 0.0)), 0.0, 1.0)
        var decay := 0.035 if need in ["food", "water"] else 0.018
        var demand := decay * (consumption_factor if need in ["food", "water"] else 1.0)
        needs[need] = clampf(current - demand + supply * 0.09, 0.0, 1.0)
    updated["needs"] = needs
    var food := float(needs.get("food", 0.0))
    var water := float(needs.get("water", 0.0))
    var healthcare := float(needs.get("healthcare", 0.0))
    var sanitation := float(needs.get("sanitation", 0.0))
    var health := float(updated.get("health", 1.0))
    if food < 0.18:
        health -= 0.035
    if water < 0.15:
        health -= 0.05
    if sanitation < 0.15:
        health -= 0.02
    if healthcare > 0.65:
        health += 0.012
    updated["health"] = clampf(health, 0.0, 1.0)
    var breakdown := happiness_breakdown(updated)
    var score := 0.0
    for value in breakdown.values():
        score += float(value)
    updated["happiness"] = clampf(score / float(breakdown.size()), 0.0, 1.0)
    if updated["health"] < 0.3:
        updated["status"] = "sick"
        updated["days_sick"] = int(updated.get("days_sick", 0)) + 1
    elif String(updated.get("job_building_id", "")).is_empty():
        updated["status"] = "unassigned"
    else:
        updated["status"] = "employed"
        updated["days_sick"] = 0
        updated["experience"] = float(updated.get("experience", 0.0)) + 0.01
    var timeline: Array = updated.get("history", [])
    timeline.append({"day": int(updated.get("age", 0)), "health": updated["health"], "happiness": updated["happiness"]})
    if timeline.size() > 14:
        timeline.pop_front()
    updated["history"] = timeline
    return updated
