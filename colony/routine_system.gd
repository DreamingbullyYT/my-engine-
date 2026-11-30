extends RefCounted
class_name CityRoutineSystem

## Daily routines for persistent citizens. The colony publishes what every citizen is
## doing and where (activity + activity_target_id); renderers and inspectors read it.
## The schedule is keyed to the simulation day fraction (0 = dawn):
##   commute to work -> work / school / medical care -> leisure -> commute home -> sleep.

const World = preload("res://world/home_world_definition.gd")
const SCHOOL_AGE := 16
const VENUE_NEEDS := ["recreation", "social"]
const VENUE_RADIUS_TILES := 24.0

## Phase start fractions, in order. The phase of a fraction is the last one that started.
const PHASES: Array = [
    {"id": "commute_out", "start": 0.0},
    {"id": "work", "start": 0.04},
    {"id": "leisure", "start": 0.46},
    {"id": "commute_home", "start": 0.62},
    {"id": "night", "start": 0.66}
]


static func phase_at(day_fraction: float) -> String:
    var fraction := fposmod(day_fraction, 1.0)
    var result := String(PHASES[0]["id"])
    for entry in PHASES:
        if fraction >= float(entry["start"]):
            result = String(entry["id"])
    return result


## Chooses the activity for one citizen at a day fraction. Pure: same inputs, same plan.
func plan(citizen: Dictionary, lookup: Dictionary, buildings: Array, service_catalog: Dictionary, day_fraction: float) -> Dictionary:
    var phase := phase_at(day_fraction)
    var home_id := String(citizen.get("home_id", ""))
    var job_id := String(citizen.get("job_building_id", ""))
    var home_ok := lookup.has(home_id)
    var job_ok := lookup.has(job_id) and _usable(lookup[job_id])
    var sick := String(citizen.get("status", "")) == "sick" or float(citizen.get("health", 1.0)) < 0.45
    var child := int(citizen.get("age", 30)) < SCHOOL_AGE
    var home_target := home_id if home_ok else ""
    match phase:
        "night":
            return _result("sick_rest" if sick else "sleeping", home_target)
        "commute_home":
            if home_ok:
                return _result("commuting", home_target)
            return _result("resting", "")
        "leisure":
            if sick:
                return _result("sick_rest", home_target)
            var venue := _nearest_venue(citizen, lookup, buildings, service_catalog)
            if not venue.is_empty():
                return _result("leisure", venue)
            return _result("resting", home_target)
        "commute_out":
            if sick:
                return _result("sick_rest", home_target)
            var destination := _daytime_destination(citizen, lookup, buildings, service_catalog, child, job_ok, job_id)
            if destination.is_empty():
                return _result("resting", home_target)
            return _result("commuting", destination)
        _:
            if sick:
                var clinic := _nearest_with_need(citizen, lookup, buildings, service_catalog, "healthcare")
                if not clinic.is_empty():
                    return _result("visiting_service", clinic)
                return _result("sick_rest", home_target)
            if child:
                var school := _nearest_with_need(citizen, lookup, buildings, service_catalog, "education")
                if not school.is_empty():
                    return _result("learning", school)
            elif job_ok:
                return _result("working", job_id)
            var venue_day := _nearest_venue(citizen, lookup, buildings, service_catalog)
            if not venue_day.is_empty():
                return _result("leisure", venue_day)
            return _result("resting", home_target)


## Applies plans to citizen records in place. Returns how many records changed.
func apply(citizens: Array, buildings: Array, service_catalog: Dictionary, day_fraction: float) -> int:
    var lookup: Dictionary = {}
    for building in buildings:
        lookup[String(building.get("id", ""))] = building
    var changed := 0
    for citizen in citizens:
        var plan_result := plan(citizen, lookup, buildings, service_catalog, day_fraction)
        if String(citizen.get("activity", "")) != String(plan_result["activity"]) or String(citizen.get("activity_target_id", "")) != String(plan_result["target_id"]):
            citizen["activity"] = plan_result["activity"]
            citizen["activity_target_id"] = plan_result["target_id"]
            changed += 1
    return changed


## Counts of current activities, for dashboards.
static func summarize(citizens: Array) -> Dictionary:
    var counts: Dictionary = {}
    for citizen in citizens:
        var activity := String(citizen.get("activity", "idle"))
        counts[activity] = int(counts.get(activity, 0)) + 1
    return counts


func _result(activity: String, target_id: String) -> Dictionary:
    return {"activity": activity, "target_id": target_id}


func _usable(building: Dictionary) -> bool:
    return bool(building.get("operational", true)) and int(building.get("construction_days_remaining", 0)) <= 0


func _daytime_destination(citizen: Dictionary, lookup: Dictionary, buildings: Array, service_catalog: Dictionary, child: bool, job_ok: bool, job_id: String) -> String:
    if String(citizen.get("status", "")) == "sick":
        return _nearest_with_need(citizen, lookup, buildings, service_catalog, "healthcare")
    if child:
        return _nearest_with_need(citizen, lookup, buildings, service_catalog, "education")
    if job_ok:
        return job_id
    return _nearest_venue(citizen, lookup, buildings, service_catalog)


func _nearest_with_need(citizen: Dictionary, lookup: Dictionary, buildings: Array, service_catalog: Dictionary, need: String) -> String:
    return _nearest(citizen, lookup, buildings, service_catalog, [need], 1.0e9, 0)


func _nearest_venue(citizen: Dictionary, lookup: Dictionary, buildings: Array, service_catalog: Dictionary) -> String:
    var spread := absi(String(citizen.get("id", "")).hash()) % 2
    return _nearest(citizen, lookup, buildings, service_catalog, VENUE_NEEDS, VENUE_RADIUS_TILES, spread)


## Nearest operational building in the citizen's district that serves one of the needs.
## `pick` selects among the closest candidates so residents do not all crowd one door.
func _nearest(citizen: Dictionary, lookup: Dictionary, buildings: Array, service_catalog: Dictionary, needs: Array, max_tiles: float, pick: int) -> String:
    var home: Dictionary = lookup.get(String(citizen.get("home_id", "")), {})
    if home.is_empty():
        return ""
    var district := String(home.get("district_id", ""))
    var home_tile := World.angle_to_tile(float(home.get("angle", 0.0)))
    var ranked: Array = []
    for building in buildings:
        if String(building.get("district_id", "")) != district or not _usable(building):
            continue
        var service_id := String(building.get("service_id", ""))
        if service_id.is_empty() or not (String(service_catalog.get(service_id, {}).get("need", "")) in needs):
            continue
        var slots := int(building.get("worker_slots", 0))
        if slots > 0 and int(building.get("workers", 0)) <= 0 and not (String(service_catalog[service_id].get("need", "")) in VENUE_NEEDS):
            continue
        var distance := absf(World.angle_to_tile(float(building.get("angle", 0.0))) - home_tile)
        if distance > max_tiles:
            continue
        ranked.append({"id": String(building.get("id", "")), "distance": distance})
    if ranked.is_empty():
        return ""
    ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if absf(float(a["distance"]) - float(b["distance"])) > 0.0001:
            return float(a["distance"]) < float(b["distance"])
        return String(a["id"]) < String(b["id"]))
    return String(ranked[mini(pick, ranked.size() - 1)]["id"])
