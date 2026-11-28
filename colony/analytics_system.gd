extends RefCounted
class_name ColonyAnalyticsSystem

var history: Array[Dictionary] = []

func record(day: int, buildings: Array, ledger, resource_ids: Array[String], production: Dictionary, consumption: Dictionary, warnings: Array) -> void:
    var stock_snapshot: Dictionary = {}
    var district_ids: Dictionary = {}
    for building in buildings:
        district_ids[String(building.get("district_id", ""))] = true
    for resource_id in resource_ids:
        var total := 0.0
        for district_id in district_ids:
            total += ledger.total(buildings, resource_id, String(district_id))
        stock_snapshot[resource_id] = total
    history.append({"day": day, "stocks": stock_snapshot, "produced": production.duplicate(true), "consumed": consumption.duplicate(true), "warnings": warnings.duplicate()})
    while history.size() > 180:
        history.pop_front()

func forecast(resource_id: String, horizon_days: int = 7) -> Dictionary:
    if history.size() < 2:
        return {"current": 0.0, "daily_net": 0.0, "projected": 0.0}
    var first: Dictionary = history[maxi(0, history.size() - 7)]
    var last: Dictionary = history[-1]
    var days := maxf(1.0, float(int(last.get("day", 1)) - int(first.get("day", 1))))
    var current := float(last.get("stocks", {}).get(resource_id, 0.0))
    var previous := float(first.get("stocks", {}).get(resource_id, current))
    var daily_net := (current - previous) / days
    return {"current": current, "daily_net": daily_net, "projected": maxf(0.0, current + daily_net * float(horizon_days)), "horizon": horizon_days}

func get_recent() -> Array[Dictionary]:
    return history.duplicate(true)
