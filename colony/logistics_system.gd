extends RefCounted
class_name CityLogisticsSystem

## Hauled goods move from producer output buffers (outboxes) to storage through
## shipments. Each district can haul a limited number of units per day (capacity
## grows with warehouses and paths) and every trip takes whole days that grow with
## distance and shrink with paths. Goods never disappear: they are always in an
## outbox, in transit, or in a building inventory. Utilities, credits and
## knowledge travel over the network instantly and are not hauled.
##
## The consumer side works the same way: a building whose recipe needs hauled goods keeps
## an input buffer in its own inventory (a few days of production). Each day the district
## ships top-ups from the nearest warehouse that has the goods, using the same haul
## capacity and the same travel time as outgoing goods, so a far-away smelter really does
## wait for its ore.

const World = preload("res://world/home_world_definition.gd")

var instant_groups: Array = ["utilities", "economy", "research"]
var speed_tiles_per_day := 16.0
var path_speed_bonus := 0.25
var max_path_bonus_count := 4
var max_shuttle_bonus_count := 2
var haul_capacity_base := 40.0
var haul_capacity_per_warehouse := 40.0
var haul_capacity_per_path := 12.0
var outbox_capacity := 80.0
var supply_buffer_days := 4.0

var shipments: Array[Dictionary] = []
var next_shipment := 1
var _resource_groups: Dictionary = {}
var _catalog: Dictionary = {}
var last_report: Dictionary = {}


func configure(config: Dictionary, resource_catalog: Dictionary) -> void:
    instant_groups = config.get("instant_groups", instant_groups)
    speed_tiles_per_day = maxf(1.0, float(config.get("speed_tiles_per_day", speed_tiles_per_day)))
    path_speed_bonus = maxf(0.0, float(config.get("path_speed_bonus", path_speed_bonus)))
    max_path_bonus_count = maxi(0, int(config.get("max_path_bonus_count", max_path_bonus_count)))
    max_shuttle_bonus_count = maxi(0, int(config.get("max_shuttle_bonus_count", max_shuttle_bonus_count)))
    haul_capacity_base = maxf(0.0, float(config.get("haul_capacity_base", haul_capacity_base)))
    haul_capacity_per_warehouse = maxf(0.0, float(config.get("haul_capacity_per_warehouse", haul_capacity_per_warehouse)))
    haul_capacity_per_path = maxf(0.0, float(config.get("haul_capacity_per_path", haul_capacity_per_path)))
    outbox_capacity = maxf(1.0, float(config.get("outbox_capacity", outbox_capacity)))
    supply_buffer_days = maxf(1.0, float(config.get("supply_buffer_days", supply_buffer_days)))
    _resource_groups.clear()
    for resource_id in resource_catalog:
        _resource_groups[String(resource_id)] = String(resource_catalog[resource_id].get("group", ""))


## Building definitions (buildings.json). Shuttle bays and teleporter pads read their numbers from here.
func set_building_catalog(catalog: Dictionary) -> void:
    _catalog = catalog


## True when a service building is built, staffed (if it has slots) and powered (if it needs power).
func service_active(building: Dictionary) -> bool:
    if not bool(building.get("operational", true)) or int(building.get("construction_days_remaining", 0)) > 0:
        return false
    if int(building.get("worker_slots", 0)) > 0 and int(building.get("workers", 0)) <= 0:
        return false
    var definition: Dictionary = _catalog.get(String(building.get("type", "")), {})
    if float(definition.get("energy_upkeep", 0.0)) > 0.0 and not bool(building.get("powered", false)):
        return false
    return true


func reset() -> void:
    shipments.clear()
    next_shipment = 1
    last_report = {}


func is_hauled(resource_id: String) -> bool:
    return not (String(_resource_groups.get(resource_id, "")) in instant_groups)


## Puts produced goods into the producer's outbox. Returns the amount accepted.
func stage_output(building: Dictionary, resource_id: String, amount: float) -> float:
    if amount <= 0.0:
        return 0.0
    var outbox: Dictionary = building.get("outbox", {})
    var room := maxf(0.0, outbox_capacity - _total(outbox))
    var accepted := minf(room, amount)
    if accepted > 0.0:
        outbox[resource_id] = float(outbox.get(resource_id, 0.0)) + accepted
        building["outbox"] = outbox
    return accepted


func haul_capacity(buildings: Array, district_id: String) -> float:
    var result := haul_capacity_base
    for building in buildings:
        if String(building.get("district_id", "")) != district_id or not bool(building.get("operational", true)):
            continue
        if bool(building.get("is_storage", false)):
            result += haul_capacity_per_warehouse
        elif String(building.get("type", "")) == "path":
            result += haul_capacity_per_path
    var bays := 0
    for building in buildings:
        if String(building.get("district_id", "")) != district_id or bays >= max_shuttle_bonus_count:
            continue
        var bonus := float(_catalog.get(String(building.get("type", "")), {}).get("haul_capacity_bonus", 0.0))
        if bonus > 0.0 and service_active(building):
            result += bonus
            bays += 1
    return result


func travel_speed(buildings: Array, district_id: String) -> float:
    var paths := 0
    for building in buildings:
        if String(building.get("district_id", "")) == district_id and String(building.get("type", "")) == "path" and bool(building.get("operational", true)):
            paths += 1
    var multiplier := 1.0 + path_speed_bonus * float(mini(paths, max_path_bonus_count))
    var bays := 0
    for building in buildings:
        if String(building.get("district_id", "")) != district_id or bays >= max_shuttle_bonus_count:
            continue
        var bonus := float(_catalog.get(String(building.get("type", "")), {}).get("haul_speed_bonus", 0.0))
        if bonus > 0.0 and service_active(building):
            multiplier += bonus
            bays += 1
    return speed_tiles_per_day * multiplier


## Powered, working teleporter pads of a district: [{tile, radius}].
func teleporter_pads(buildings: Array, district_id: String) -> Array[Dictionary]:
    var pads: Array[Dictionary] = []
    for building in buildings:
        if String(building.get("district_id", "")) != district_id:
            continue
        var radius := float(_catalog.get(String(building.get("type", "")), {}).get("teleport_radius_tiles", 0.0))
        if radius > 0.0 and service_active(building):
            pads.append({"tile": World.angle_to_tile(float(building.get("angle", 0.0))), "radius": radius})
    return pads


## Cargo is teleported when two different pads exist and one reaches the source, the other the destination.
func is_teleported(pads: Array[Dictionary], source_tile: float, dest_tile: float) -> bool:
    for first in range(pads.size()):
        if absf(float(pads[first]["tile"]) - source_tile) > float(pads[first]["radius"]):
            continue
        for second in range(pads.size()):
            if second != first and absf(float(pads[second]["tile"]) - dest_tile) <= float(pads[second]["radius"]):
                return true
    return false


func travel_days(distance_tiles: float, speed: float) -> int:
    return int(floor(distance_tiles / maxf(1.0, speed)))


func in_transit_total(resource_id: String = "", district_id: String = "") -> float:
    var result := 0.0
    for shipment in shipments:
        if not resource_id.is_empty() and String(shipment.get("resource", "")) != resource_id:
            continue
        if not district_id.is_empty() and String(shipment.get("district_id", "")) != district_id:
            continue
        result += float(shipment.get("amount", 0.0))
    return result


func outbox_total(buildings: Array, resource_id: String = "", district_id: String = "") -> float:
    var result := 0.0
    for building in buildings:
        if not district_id.is_empty() and String(building.get("district_id", "")) != district_id:
            continue
        var outbox: Dictionary = building.get("outbox", {})
        if resource_id.is_empty():
            result += _total(outbox)
        else:
            result += float(outbox.get(resource_id, 0.0))
    return result


## One logistics day: deliver arrivals, then dispatch outboxes within haul capacity.
func run_day(buildings: Array, ledger, day: int, recipes: Dictionary = {}) -> Dictionary:
    var report := {"delivered": 0.0, "dispatched": 0.0, "backlog": 0.0, "teleported": 0.0, "supplied": 0.0, "supply_short": [], "districts": {}}
    _deliver_arrivals(buildings, ledger, day, report)
    var district_ids: Array[String] = []
    for building in buildings:
        var district_id := String(building.get("district_id", ""))
        if not district_id.is_empty() and not (district_id in district_ids):
            district_ids.append(district_id)
    district_ids.sort()
    for district_id in district_ids:
        _dispatch_district(buildings, district_id, day, report, recipes)
    report["in_transit"] = in_transit_total()
    last_report = report
    return report


## Returns true when the building's goods could be rehomed; used before demolition.
func evacuate(buildings: Array, building_index: int, ledger) -> bool:
    var building: Dictionary = buildings[building_index]
    var outbox: Dictionary = building.get("outbox", {})
    if outbox.is_empty():
        return true
    var district_id := String(building.get("district_id", ""))
    var moved: Dictionary = {}
    var rest: Array = buildings.duplicate()
    rest.remove_at(building_index)
    for resource_id in outbox:
        var amount := float(outbox[resource_id])
        var accepted: float = ledger.deposit(rest, district_id, String(resource_id), amount)
        moved[String(resource_id)] = accepted
        if accepted + 0.0001 < amount:
            for moved_id in moved:
                ledger.withdraw(rest, district_id, String(moved_id), float(moved[moved_id]))
            return false
    building["outbox"] = {}
    return true


func get_snapshot() -> Dictionary:
    return {"shipments": shipments.duplicate(true), "next_shipment": next_shipment}


func restore_snapshot(snapshot: Dictionary, known_resources: Dictionary) -> bool:
    var restored: Array[Dictionary] = []
    var raw: Variant = snapshot.get("shipments", [])
    if not (raw is Array):
        return false
    for entry in raw:
        if not (entry is Dictionary):
            return false
        var amount := float(entry.get("amount", 0.0))
        var resource_id := String(entry.get("resource", ""))
        if is_nan(amount) or is_inf(amount) or amount < 0.0 or not known_resources.has(resource_id):
            return false
        restored.append({
            "id": int(entry.get("id", 0)), "resource": resource_id, "amount": amount,
            "source_id": String(entry.get("source_id", "")), "dest_id": String(entry.get("dest_id", "")),
            "district_id": String(entry.get("district_id", "")),
            "depart_day": int(entry.get("depart_day", 0)), "arrive_day": int(entry.get("arrive_day", 0)),
            "kind": "supply" if String(entry.get("kind", "")) == "supply" else "output"
        })
    shipments = restored
    next_shipment = maxi(1, int(snapshot.get("next_shipment", restored.size() + 1)))
    return true


func _deliver_arrivals(buildings: Array, ledger, day: int, report: Dictionary) -> void:
    var pending: Array[Dictionary] = []
    for shipment in shipments:
        if int(shipment.get("arrive_day", 0)) > day:
            pending.append(shipment)
            continue
        var rest := _deliver(buildings, ledger, shipment)
        report["delivered"] = float(report["delivered"]) + (float(shipment["amount"]) - rest)
        if rest > 0.0001:
            shipment["amount"] = rest
            shipment["arrive_day"] = day + 1
            pending.append(shipment)
    shipments = pending


## Unloads a shipment into its destination, or any storage in the district. Returns the remainder.
func _deliver(buildings: Array, ledger, shipment: Dictionary) -> float:
    var remaining := float(shipment["amount"])
    var resource_id := String(shipment["resource"])
    for index in range(buildings.size()):
        if String(buildings[index].get("id", "")) != String(shipment.get("dest_id", "")):
            continue
        remaining -= _put(buildings[index], resource_id, remaining)
        break
    if remaining > 0.0001:
        remaining -= float(ledger.deposit(buildings, String(shipment.get("district_id", "")), resource_id, remaining))
    return maxf(0.0, remaining)


func _dispatch_district(buildings: Array, district_id: String, day: int, report: Dictionary, recipes: Dictionary = {}) -> void:
    var capacity_total := haul_capacity(buildings, district_id)
    var capacity_left := capacity_total
    var speed := travel_speed(buildings, district_id)
    var pads := teleporter_pads(buildings, district_id)
    var teleported := 0.0
    var dispatched := 0.0
    var reserved: Dictionary = {}
    for shipment in shipments:
        if String(shipment.get("district_id", "")) == district_id:
            var key := String(shipment.get("dest_id", ""))
            reserved[key] = float(reserved.get(key, 0.0)) + float(shipment.get("amount", 0.0))
    var supplied := 0.0
    if not recipes.is_empty():
        var supply := _dispatch_supply(buildings, district_id, day, recipes, capacity_left, speed, pads, reserved, report)
        capacity_left -= float(supply["used"])
        supplied = float(supply["used"])
        teleported += float(supply["teleported"])
        dispatched += supplied
    # Scarce goods leave first: jobs are ordered by the district's current stock of the resource.
    var jobs: Array[Dictionary] = []
    for index in range(buildings.size()):
        if String(buildings[index].get("district_id", "")) != district_id:
            continue
        var outbox: Dictionary = buildings[index].get("outbox", {})
        for resource_id in outbox:
            if float(outbox[resource_id]) > 0.0001:
                jobs.append({"index": index, "resource": String(resource_id), "stock": _district_stock(buildings, district_id, String(resource_id)), "id": String(buildings[index].get("id", ""))})
    jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if absf(float(a["stock"]) - float(b["stock"])) > 0.0001:
            return float(a["stock"]) < float(b["stock"])
        if String(a["id"]) != String(b["id"]):
            return String(a["id"]) < String(b["id"])
        return String(a["resource"]) < String(b["resource"]))
    var waiting_capacity := 0.0
    var waiting_storage := 0.0
    for job in jobs:
        var source: Dictionary = buildings[int(job["index"])]
        var outbox: Dictionary = source.get("outbox", {})
        var resource_id := String(job["resource"])
        var amount := float(outbox.get(resource_id, 0.0))
        var stuck_on_storage := false
        while amount > 0.0001 and capacity_left > 0.0001:
            var dest_index := _pick_destination(buildings, district_id, source, reserved)
            if dest_index < 0:
                stuck_on_storage = true
                break
            var dest: Dictionary = buildings[dest_index]
            var room := _room(dest) - float(reserved.get(String(dest.get("id", "")), 0.0))
            var cargo := minf(amount, minf(capacity_left, room))
            if cargo <= 0.0001:
                reserved[String(dest.get("id", ""))] = _room(dest)
                continue
            var source_tile := World.angle_to_tile(float(source.get("angle", 0.0)))
            var dest_tile := World.angle_to_tile(float(dest.get("angle", 0.0)))
            var days := travel_days(absf(source_tile - dest_tile), speed)
            if days > 0 and pads.size() >= 2 and is_teleported(pads, source_tile, dest_tile):
                days = 0
                teleported += cargo
            amount -= cargo
            capacity_left -= cargo
            dispatched += cargo
            if days <= 0:
                _put(dest, resource_id, cargo)
                report["delivered"] = float(report["delivered"]) + cargo
            else:
                shipments.append({
                    "id": next_shipment, "resource": resource_id, "amount": cargo,
                    "source_id": String(source.get("id", "")), "dest_id": String(dest.get("id", "")),
                    "district_id": district_id, "depart_day": day, "arrive_day": day + days
                })
                next_shipment += 1
                reserved[String(dest.get("id", ""))] = float(reserved.get(String(dest.get("id", "")), 0.0)) + cargo
        if amount <= 0.0001:
            outbox.erase(resource_id)
        else:
            outbox[resource_id] = amount
            if stuck_on_storage:
                waiting_storage += amount
            else:
                waiting_capacity += amount
        source["outbox"] = outbox
    report["dispatched"] = float(report["dispatched"]) + dispatched
    report["supplied"] = float(report["supplied"]) + supplied
    report["teleported"] = float(report["teleported"]) + teleported
    report["backlog"] = float(report["backlog"]) + waiting_capacity + waiting_storage
    report["districts"][district_id] = {
        "capacity": capacity_total, "used": dispatched, "speed": speed, "teleported": teleported, "supplied": supplied,
        "waiting_for_capacity": waiting_capacity, "waiting_for_storage": waiting_storage,
        "utilization": dispatched / maxf(1.0, capacity_total)
    }


## Hauled inputs a building's recipe needs, with the buffer it should keep: {resource: target}.
func supply_targets(building: Dictionary, recipes: Dictionary) -> Dictionary:
    var targets: Dictionary = {}
    if not bool(building.get("operational", true)) or int(building.get("construction_days_remaining", 0)) > 0:
        return targets
    if not bool(building.get("accepts_inventory", false)):
        return targets
    var recipe: Dictionary = recipes.get(String(building.get("recipe_id", "")), {})
    var inputs: Dictionary = recipe.get("inputs", {})
    for resource_id in inputs:
        if is_hauled(String(resource_id)):
            targets[String(resource_id)] = float(inputs[resource_id]) * supply_buffer_days
    return targets


func inbound_total(dest_id: String, resource_id: String) -> float:
    var result := 0.0
    for shipment in shipments:
        if String(shipment.get("dest_id", "")) == dest_id and String(shipment.get("resource", "")) == resource_id:
            result += float(shipment.get("amount", 0.0))
    return result


## Fills every consumer's input buffer straight from the warehouses, without travel. Used when a
## colony starts: the settlers arrive with their tools loaded.
func prime_supplies(buildings: Array, district_id: String, recipes: Dictionary) -> void:
    for index in range(buildings.size()):
        var consumer: Dictionary = buildings[index]
        if String(consumer.get("district_id", "")) != district_id:
            continue
        var targets := supply_targets(consumer, recipes)
        for resource_id in targets:
            var local := float(consumer.get("inventory", {}).get(resource_id, 0.0))
            var need := minf(float(targets[resource_id]) - local, _room(consumer))
            while need > 0.0001:
                var source_index := _pick_source(buildings, district_id, consumer, String(resource_id))
                if source_index < 0:
                    break
                var source: Dictionary = buildings[source_index]
                var taken := minf(need, float(source.get("inventory", {}).get(resource_id, 0.0)))
                _take(source, String(resource_id), taken)
                _put(consumer, String(resource_id), taken)
                need -= taken


## Ships input top-ups from warehouses to consumers. Emptiest buffers go first. Returns
## {used, teleported}; consumers that found no stock are listed in report["supply_short"].
func _dispatch_supply(buildings: Array, district_id: String, day: int, recipes: Dictionary, capacity_left: float, speed: float, pads: Array[Dictionary], reserved: Dictionary, report: Dictionary) -> Dictionary:
    var requests: Array[Dictionary] = []
    for index in range(buildings.size()):
        var consumer: Dictionary = buildings[index]
        if String(consumer.get("district_id", "")) != district_id:
            continue
        var targets := supply_targets(consumer, recipes)
        for resource_id in targets:
            var target := float(targets[resource_id])
            var have := float(consumer.get("inventory", {}).get(resource_id, 0.0)) + inbound_total(String(consumer.get("id", "")), String(resource_id))
            if target - have > 0.01:
                requests.append({"index": index, "resource": String(resource_id), "target": target, "fill": have / maxf(target, 0.0001), "id": String(consumer.get("id", ""))})
    requests.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if absf(float(a["fill"]) - float(b["fill"])) > 0.0001:
            return float(a["fill"]) < float(b["fill"])
        if String(a["id"]) != String(b["id"]):
            return String(a["id"]) < String(b["id"])
        return String(a["resource"]) < String(b["resource"]))
    var used := 0.0
    var teleported := 0.0
    for request in requests:
        var consumer: Dictionary = buildings[int(request["index"])]
        var resource_id := String(request["resource"])
        var consumer_id := String(consumer.get("id", ""))
        var have := float(consumer.get("inventory", {}).get(resource_id, 0.0)) + inbound_total(consumer_id, resource_id)
        var need := float(request["target"]) - have
        var found_any := false
        while need > 0.0001 and capacity_left - used > 0.0001:
            var source_index := _pick_source(buildings, district_id, consumer, resource_id)
            if source_index < 0:
                break
            found_any = true
            var source: Dictionary = buildings[source_index]
            var room := _room(consumer) - float(reserved.get(consumer_id, 0.0))
            var cargo := minf(minf(need, capacity_left - used), minf(float(source.get("inventory", {}).get(resource_id, 0.0)), room))
            if cargo <= 0.0001:
                break
            _take(source, resource_id, cargo)
            var source_tile := World.angle_to_tile(float(source.get("angle", 0.0)))
            var dest_tile := World.angle_to_tile(float(consumer.get("angle", 0.0)))
            var days := travel_days(absf(source_tile - dest_tile), speed)
            if days > 0 and pads.size() >= 2 and is_teleported(pads, source_tile, dest_tile):
                days = 0
                teleported += cargo
            used += cargo
            need -= cargo
            if days <= 0:
                _put(consumer, resource_id, cargo)
                report["delivered"] = float(report["delivered"]) + cargo
            else:
                shipments.append({
                    "id": next_shipment, "resource": resource_id, "amount": cargo,
                    "source_id": String(source.get("id", "")), "dest_id": consumer_id,
                    "district_id": district_id, "depart_day": day, "arrive_day": day + days, "kind": "supply"
                })
                next_shipment += 1
                reserved[consumer_id] = float(reserved.get(consumer_id, 0.0)) + cargo
        if need > 0.0001 and not found_any:
            (report["supply_short"] as Array).append({"building_id": consumer_id, "resource": resource_id})
    return {"used": used, "teleported": teleported}


## Nearest warehouse that holds the resource.
func _pick_source(buildings: Array, district_id: String, consumer: Dictionary, resource_id: String) -> int:
    var best := -1
    var best_distance := INF
    var consumer_tile := World.angle_to_tile(float(consumer.get("angle", 0.0)))
    for index in range(buildings.size()):
        var candidate: Dictionary = buildings[index]
        if String(candidate.get("district_id", "")) != district_id or not bool(candidate.get("is_storage", false)):
            continue
        if not bool(candidate.get("operational", true)) or float(candidate.get("inventory", {}).get(resource_id, 0.0)) <= 0.0001:
            continue
        var distance := absf(World.angle_to_tile(float(candidate.get("angle", 0.0))) - consumer_tile)
        if distance < best_distance:
            best_distance = distance
            best = index
    return best


func _take(building: Dictionary, resource_id: String, amount: float) -> void:
    var inventory: Dictionary = building.get("inventory", {})
    inventory[resource_id] = maxf(0.0, float(inventory.get(resource_id, 0.0)) - amount)
    building["inventory"] = inventory


func _district_stock(buildings: Array, district_id: String, resource_id: String) -> float:
    var result := 0.0
    for building in buildings:
        if String(building.get("district_id", "")) == district_id:
            result += float(building.get("inventory", {}).get(resource_id, 0.0))
    return result + in_transit_total(resource_id, district_id)


## Nearest storage with room (warehouses first), counting goods already on the way.
func _pick_destination(buildings: Array, district_id: String, source: Dictionary, reserved: Dictionary) -> int:
    var best := -1
    var best_key := Vector2(INF, INF)
    var source_tile := World.angle_to_tile(float(source.get("angle", 0.0)))
    for index in range(buildings.size()):
        var candidate: Dictionary = buildings[index]
        # Outgoing goods only go to warehouses; other buildings keep their room for their own inputs.
        if String(candidate.get("district_id", "")) != district_id or not bool(candidate.get("is_storage", false)):
            continue
        if not bool(candidate.get("operational", true)):
            continue
        if _room(candidate) - float(reserved.get(String(candidate.get("id", "")), 0.0)) <= 0.0001:
            continue
        var distance := absf(World.angle_to_tile(float(candidate.get("angle", 0.0))) - source_tile)
        if distance < best_key.y:
            best_key = Vector2(0.0, distance)
            best = index
    return best


func _room(building: Dictionary) -> float:
    return maxf(0.0, float(building.get("storage_capacity", 0.0)) - _crates(building.get("inventory", {})))


func _put(building: Dictionary, resource_id: String, amount: float) -> float:
    if not bool(building.get("accepts_inventory", false)):
        return 0.0
    var accepted := minf(_room(building), amount)
    if accepted > 0.0:
        var inventory: Dictionary = building.get("inventory", {})
        inventory[resource_id] = float(inventory.get(resource_id, 0.0)) + accepted
        building["inventory"] = inventory
    return accepted


## Physical goods only: network resources (energy, credits, knowledge) take no warehouse room.
func _crates(values: Dictionary) -> float:
    var result := 0.0
    for resource_id in values:
        if is_hauled(String(resource_id)):
            result += float(values[resource_id])
    return result


func _total(values: Dictionary) -> float:
    var result := 0.0
    for value in values.values():
        result += float(value)
    return result
