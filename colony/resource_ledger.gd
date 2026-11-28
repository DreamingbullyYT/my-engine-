extends RefCounted
class_name ResourceLedger

const MAX_HISTORY_DAYS := 180

func total(buildings: Array, resource_id: String, district_id: String = "") -> float:
    var result := 0.0
    for building in buildings:
        if not district_id.is_empty() and String(building.get("district_id", "")) != district_id:
            continue
        result += float(building.get("inventory", {}).get(resource_id, 0.0))
    return result

func withdraw(buildings: Array, district_id: String, resource_id: String, amount: float) -> float:
    if amount <= 0.0 or district_id.is_empty():
        return 0.0
    var remaining := amount
    for index in range(buildings.size()):
        var building: Dictionary = buildings[index]
        if String(building.get("district_id", "")) != district_id:
            continue
        var inventory: Dictionary = building.get("inventory", {})
        var available := maxf(0.0, float(inventory.get(resource_id, 0.0)))
        var taken := minf(available, remaining)
        if taken > 0.0:
            inventory[resource_id] = available - taken
            building["inventory"] = inventory
            buildings[index] = building
            remaining -= taken
        if remaining <= 0.0001:
            break
    return amount - remaining

func deposit(buildings: Array, district_id: String, resource_id: String, amount: float, capacity_per_building: float = 250.0) -> float:
    if amount <= 0.0 or district_id.is_empty():
        return 0.0
    var remaining := amount
    var order: Array[int] = []
    for index in range(buildings.size()):
        if String(buildings[index].get("district_id", "")) == district_id:
            order.append(index)
    order.sort_custom(func(a: int, b: int) -> bool:
        return bool(buildings[a].get("is_storage", false)) and not bool(buildings[b].get("is_storage", false))
    )
    for index in order:
        var building: Dictionary = buildings[index]
        if not bool(building.get("accepts_inventory", false)):
            continue
        var inventory: Dictionary = building.get("inventory", {})
        var total_stock := 0.0
        for value in inventory.values():
            total_stock += float(value)
        var room := maxf(0.0, float(building.get("storage_capacity", capacity_per_building)) - total_stock)
        var accepted := minf(room, remaining)
        if accepted > 0.0:
            inventory[resource_id] = float(inventory.get(resource_id, 0.0)) + accepted
            building["inventory"] = inventory
            buildings[index] = building
            remaining -= accepted
        if remaining <= 0.0001:
            break
    return amount - remaining

func record_day(history: Array, day: int, stocks: Dictionary, produced: Dictionary, consumed: Dictionary, warnings: Array) -> Array:
    var updated := history.duplicate(true)
    updated.append({
        "day": day,
        "stocks": stocks.duplicate(true),
        "produced": produced.duplicate(true),
        "consumed": consumed.duplicate(true),
        "warnings": warnings.duplicate()
    })
    while updated.size() > MAX_HISTORY_DAYS:
        updated.pop_front()
    return updated
