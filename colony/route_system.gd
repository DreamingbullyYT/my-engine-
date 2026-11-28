extends RefCounted
class_name CityRouteSystem

const World = preload("res://world/home_world_definition.gd")
const LINK_GAP_TILES := 1.05

func assign_districts(buildings: Array) -> void:
    var remaining: Dictionary = {}
    for building in buildings:
        remaining[String(building.get("id", ""))] = true
    var district_index := 1
    while not remaining.is_empty():
        var start_id := String(remaining.keys()[0])
        var queue: Array[String] = [start_id]
        var connected: Array[String] = []
        remaining.erase(start_id)
        while not queue.is_empty():
            var current_id: String = queue.pop_front()
            connected.append(current_id)
            var current := _find(buildings, current_id)
            var current_interval := _interval(current)
            for other in buildings:
                var other_id := String(other.get("id", ""))
                if not remaining.has(other_id):
                    continue
                var other_interval := _interval(other)
                var gap := maxf(0.0, maxf(other_interval.x - current_interval.y, current_interval.x - other_interval.y))
                if gap <= LINK_GAP_TILES:
                    queue.append(other_id)
                    remaining.erase(other_id)
        var district_id := "district-%d" % district_index
        district_index += 1
        for index in range(buildings.size()):
            if String(buildings[index].get("id", "")) in connected:
                buildings[index]["district_id"] = district_id

func is_accessible(angle: float, width_tiles: float, buildings: Array) -> bool:
    if buildings.is_empty():
        return true
    var target := Vector2(World.angle_to_tile(angle) - width_tiles * 0.5, World.angle_to_tile(angle) + width_tiles * 0.5)
    for building in buildings:
        var interval := _interval(building)
        var gap := maxf(0.0, maxf(target.x - interval.y, interval.x - target.y))
        if gap <= LINK_GAP_TILES:
            return true
    return false

func district_at(angle: float, buildings: Array, width_tiles: float = 0.0) -> String:
    var best_gap := INF
    var result := ""
    var target := Vector2(
        World.angle_to_tile(angle) - width_tiles * 0.5,
        World.angle_to_tile(angle) + width_tiles * 0.5
    )
    for building in buildings:
        var interval := _interval(building)
        var gap := maxf(0.0, maxf(interval.x - target.y, target.x - interval.y))
        if gap < best_gap:
            best_gap = gap
            result = String(building.get("district_id", ""))
    return result if best_gap <= LINK_GAP_TILES else ""

func route_distance_tiles(from_angle: float, to_angle: float) -> float:
    return absf(World.angle_to_tile(from_angle) - World.angle_to_tile(to_angle))

func _find(buildings: Array, building_id: String) -> Dictionary:
    for building in buildings:
        if String(building.get("id", "")) == building_id:
            return building
    return {}

func _interval(building: Dictionary) -> Vector2:
    return Vector2(World.angle_to_tile(float(building.get("angle", World.CITY_CENTER_ANGLE))) - float(building.get("width_tiles", 1.0)) * 0.5,
        World.angle_to_tile(float(building.get("angle", World.CITY_CENTER_ANGLE))) + float(building.get("width_tiles", 1.0)) * 0.5)
