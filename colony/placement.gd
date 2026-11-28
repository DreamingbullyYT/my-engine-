extends RefCounted
class_name ColonyPlacement

const World = preload("res://world/home_world_definition.gd")
const EDGE_EPSILON := 0.0001

static func interval_for(angle: float, width_tiles: float) -> Vector2:
    var center := World.angle_to_tile(angle)
    return Vector2(center - width_tiles * 0.5, center + width_tiles * 0.5)

static func overlaps(left: Vector2, right: Vector2) -> bool:
    return left.x < right.y - EDGE_EPSILON and left.y > right.x + EDGE_EPSILON

static func is_free(angle: float, width_tiles: float, buildings: Array) -> bool:
    if width_tiles <= 0.0:
        return false
    var candidate := interval_for(angle, width_tiles)
    if candidate.x < -World.MAX_CITY_HALF_WIDTH_TILES or candidate.y > World.MAX_CITY_HALF_WIDTH_TILES:
        return false
    for building in buildings:
        var other := interval_for(float(building.get("angle", World.CITY_CENTER_ANGLE)), float(building.get("width_tiles", 1.0)))
        if overlaps(candidate, other):
            return false
    return true

static func nearest_free_angle(target_tile: float, width_tiles: float, buildings: Array) -> float:
    for offset in range(0, 161):
        var candidates: Array[float] = [target_tile] if offset == 0 else [target_tile + float(offset), target_tile - float(offset)]
        for center in candidates:
            var angle := World.tile_to_angle(center)
            if is_free(angle, width_tiles, buildings):
                return angle
    return NAN
