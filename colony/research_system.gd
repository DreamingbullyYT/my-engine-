extends RefCounted
class_name ColonyResearchSystem

var unlocked: Array[String] = ["basic_habitation"]
var active_id := ""
var progress := 0.0
var completed: Array[String] = []

func available(technology_catalog: Dictionary) -> Array[String]:
    var result: Array[String] = []
    for tech_id in technology_catalog:
        if String(tech_id) in unlocked or String(tech_id) in completed:
            continue
        var tech: Dictionary = technology_catalog[tech_id]
        var ready := true
        for prerequisite in tech.get("prerequisites", []):
            if not (String(prerequisite) in unlocked or String(prerequisite) in completed):
                ready = false
                break
        if ready:
            result.append(String(tech_id))
    return result

func start(technology_id: String, technology_catalog: Dictionary, buildings: Array, ledger) -> bool:
    if not available(technology_catalog).has(technology_id):
        return false
    var lab: Dictionary = {}
    for building in buildings:
        if String(building.get("type", "")) == "research_lab" and int(building.get("workers", 0)) > 0 and bool(building.get("operational", true)):
            lab = building
            break
    if lab.is_empty():
        return false
    var district := String(lab.get("district_id", ""))
    var tech: Dictionary = technology_catalog[technology_id]
    var costs: Dictionary = tech.get("cost", {})
    for resource_id in costs:
        if ledger.total(buildings, String(resource_id), district) < float(costs[resource_id]):
            return false
    for resource_id in costs:
        ledger.withdraw(buildings, district, String(resource_id), float(costs[resource_id]))
    active_id = technology_id
    progress = 0.0
    return true

func advance_day(buildings: Array, technology_catalog: Dictionary) -> bool:
    if active_id.is_empty() or not technology_catalog.has(active_id):
        return false
    var staff := 0
    for building in buildings:
        if String(building.get("type", "")) == "research_lab" and bool(building.get("operational", true)):
            staff += int(building.get("workers", 0))
    if staff <= 0:
        return false
    var tech: Dictionary = technology_catalog[active_id]
    progress += float(staff) / maxf(1.0, float(tech.get("work_required", 8.0)))
    if progress >= 1.0:
        if not (active_id in completed):
            completed.append(active_id)
        if not (active_id in unlocked):
            unlocked.append(active_id)
        active_id = ""
        progress = 0.0
        return true
    return false

func get_snapshot() -> Dictionary:
    return {"unlocked": unlocked.duplicate(), "active_id": active_id, "progress": progress, "completed": completed.duplicate()}

func restore_snapshot(data: Dictionary) -> void:
    unlocked.clear()
    for item in data.get("unlocked", ["basic_habitation"]):
        unlocked.append(String(item))
    active_id = String(data.get("active_id", ""))
    progress = clampf(float(data.get("progress", 0.0)), 0.0, 1.0)
    completed.clear()
    for item in data.get("completed", []):
        completed.append(String(item))
