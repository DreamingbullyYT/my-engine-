extends RefCounted
class_name WorkforceSystem

func assign(buildings: Array, citizens: Array, priorities: Dictionary = {}) -> void:
    var manual_counts: Dictionary = {}
    var remaining: Array[int] = []
    for citizen_index in range(citizens.size()):
        var citizen: Dictionary = citizens[citizen_index]
        var job_id := String(citizen.get("job_building_id", ""))
        if bool(citizen.get("manual_job", false)) and not job_id.is_empty():
            var building_index := _find_building_index(buildings, job_id)
            if building_index >= 0 and bool(buildings[building_index].get("operational", true)):
                manual_counts[job_id] = int(manual_counts.get(job_id, 0)) + 1
                continue
            citizen["manual_job"] = false
        citizen["job_building_id"] = ""
        if float(citizen.get("health", 1.0)) >= 0.3:
            remaining.append(citizen_index)
        citizens[citizen_index] = citizen

    for building_index in range(buildings.size()):
        var building: Dictionary = buildings[building_index]
        var building_id := String(building.get("id", ""))
        var slots := int(building.get("worker_slots", 0))
        var manual := int(manual_counts.get(building_id, 0))
        var assigned := manual
        var available_slots := maxi(0, slots - manual)
        var priority := float(priorities.get(String(building.get("type", "")), 1.0))
        if bool(building.get("operational", true)) and available_slots > 0:
            var candidates := remaining.duplicate()
            candidates.sort_custom(func(a: int, b: int) -> bool:
                return float(citizens[a].get("work_priority", 1.0)) * priority > float(citizens[b].get("work_priority", 1.0)) * priority
            )
            for citizen_index in candidates:
                if assigned >= slots:
                    break
                if String(citizens[citizen_index].get("district_id", "")) != String(building.get("district_id", "")):
                    continue
                citizens[citizen_index]["job_building_id"] = building_id
                citizens[citizen_index]["status"] = "employed"
                remaining.erase(citizen_index)
                assigned += 1
        building["workers"] = assigned
        buildings[building_index] = building

func assign_manual(citizens: Array, citizen_id: String, building_id: String, buildings: Array) -> bool:
    var building_index := _find_building_index(buildings, building_id)
    if building_index < 0:
        return false
    var building: Dictionary = buildings[building_index]
    if not bool(building.get("operational", true)) or int(building.get("worker_slots", 0)) <= 0:
        return false
    var assigned := 0
    for citizen in citizens:
        if String(citizen.get("job_building_id", "")) == building_id and String(citizen.get("id", "")) != citizen_id:
            assigned += 1
    if assigned >= int(building.get("worker_slots", 0)):
        return false
    for citizen in citizens:
        if String(citizen.get("id", "")) == citizen_id:
            citizen["job_building_id"] = building_id
            citizen["manual_job"] = true
            citizen["status"] = "employed"
            return true
    return false

func _find_building_index(buildings: Array, building_id: String) -> int:
    for index in range(buildings.size()):
        if String(buildings[index].get("id", "")) == building_id:
            return index
    return -1
