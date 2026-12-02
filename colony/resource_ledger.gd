extends RefCounted
class_name ResourceLedger

const MAX_HISTORY_DAYS := 180

## Network resources (credits, energy, knowledge) are not crates: they take no warehouse room.
## Each has its own district limit: stock_cap + stock_cap_per_storage per warehouse.
var _network: Dictionary = {}


func configure(resources: Dictionary) -> void:
    _network.clear()
    for resource_id in resources:
        var definition: Dictionary = resources[resource_id]
        if definition.has("stock_cap"):
            _network[String(resource_id)] = {"cap": float(definition["stock_cap"]), "per_storage": float(definition.get("stock_cap_per_storage", 0.0))}


func is_network(resource_id: String) -> bool:
    return _network.has(resource_id)


## Units of physical goods in an inventory (network resources do not count).
func physical_used(inventory: Dictionary) -> float:
    var used := 0.0
    for resource_id in inventory:
        if not _network.has(String(resource_id)):
            used += float(inventory[resource_id])
    return used


## The district limit of a network resource (INF for ordinary goods).
func network_cap(buildings: Array, district_id: String, resource_id: String) -> float:
    if not _network.has(resource_id):
        return INF
    var warehouses := 0
    for building in buildings:
        if String(building.get("district_id", "")) == district_id and bool(building.get("is_storage", false)) and bool(building.get("operational", true)):
            warehouses += 1
    var entry: Dictionary = _network[resource_id]
    return float(entry["cap"]) + float(entry["per_storage"]) * float(warehouses)


func network_room(buildings: Array, district_id: String, resource_id: String) -> float:
    return maxf(0.0, network_cap(buildings, district_id, resource_id) - total(buildings, resource_id, district_id))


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
    var network := _network.has(resource_id)
    if network:
        remaining = minf(remaining, network_room(buildings, district_id, resource_id))
    var target := remaining
    for index in order:
        if remaining <= 0.0001:
            break
        var building: Dictionary = buildings[index]
        if not bool(building.get("accepts_inventory", false)):
            continue
        var inventory: Dictionary = building.get("inventory", {})
        var accepted := remaining
        if not network:
            var room := maxf(0.0, float(building.get("storage_capacity", capacity_per_building)) - physical_used(inventory))
            accepted = minf(room, remaining)
        if accepted > 0.0:
            inventory[resource_id] = float(inventory.get(resource_id, 0.0)) + accepted
            building["inventory"] = inventory
            buildings[index] = building
            remaining -= accepted
    return (target - remaining) if network else (amount - remaining)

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
