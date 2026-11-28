extends RefCounted
class_name ColonyPopulationSystem

var immigration_cooldown := 0

func update_daily(citizens: Array, buildings: Array, average_happiness: float, services_ok: bool, next_id: int) -> Dictionary:
    immigration_cooldown = maxi(0, immigration_cooldown - 1)
    var capacity := 0
    var occupied := 0
    for building in buildings:
        if String(building.get("type", "")) == "habitat":
            capacity += int(building.get("housing_capacity", 0))
    for citizen in citizens:
        if not String(citizen.get("home_id", "")).is_empty():
            occupied += 1
    if immigration_cooldown == 0 and citizens.size() < capacity and average_happiness >= 0.62 and services_ok:
        immigration_cooldown = 4
        return {"arrived": true, "id": "citizen-%05d" % next_id, "age": 20 + (next_id % 28)}
    return {"arrived": false}
