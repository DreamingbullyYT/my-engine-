extends RefCounted
class_name ColonyPlacement

const World = preload("res://world/home_world_definition.gd")
const EDGE_EPSILON := 0.0001
const SNAP_TILES := 1.01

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

## Snaps a ghost centre so the footprint sits flush against a nearby neighbour
## when one is within reach, otherwise on a half-tile grid. The result may still
## be invalid; callers show that state instead of silently moving the ghost.
static func snap_angle(target_angle: float, width_tiles: float, buildings: Array) -> float:
    var center := World.angle_to_tile(target_angle)
    var half := width_tiles * 0.5
    var best := NAN
    var best_distance := INF
    for building in buildings:
        var other := interval_for(float(building.get("angle", World.CITY_CENTER_ANGLE)), float(building.get("width_tiles", 1.0)))
        for candidate in [other.y + half, other.x - half]:
            var distance := absf(center - float(candidate))
            if distance <= SNAP_TILES and distance < best_distance and is_free(World.tile_to_angle(float(candidate)), width_tiles, buildings):
                best = float(candidate)
                best_distance = distance
    if is_nan(best):
        best = roundf(center * 2.0) / 2.0
    return World.tile_to_angle(best)


# ------------------------------------------------------------------ 2D grid (stacking)
# Buildings are rectangles on a square tile grid: width_tiles x height_tiles, with
# elevation_tiles counting whole tiles above the ground. A building above the
# ground must rest completely on the flat roofs of buildings that support stacking.

const MAX_TOP_TILES := 16.0

static func elevation_of(building: Dictionary) -> float:
    return float(building.get("elevation_tiles", 0))


static func height_of(building: Dictionary) -> float:
    return float(building.get("height_tiles", 1))


static func rect_of(building: Dictionary) -> Rect2:
    var interval := interval_for(float(building.get("angle", World.CITY_CENTER_ANGLE)), float(building.get("width_tiles", 1.0)))
    return Rect2(Vector2(interval.x, elevation_of(building)), Vector2(interval.y - interval.x, height_of(building)))


static func rect_for(angle: float, width_tiles: float, height_tiles: float, elevation: float) -> Rect2:
    var interval := interval_for(angle, width_tiles)
    return Rect2(Vector2(interval.x, elevation), Vector2(width_tiles, height_tiles))


static func rects_overlap(left: Rect2, right: Rect2) -> bool:
    return left.position.x < right.end.x - EDGE_EPSILON and left.end.x > right.position.x + EDGE_EPSILON \
        and left.position.y < right.end.y - EDGE_EPSILON and left.end.y > right.position.y + EDGE_EPSILON


static func is_free_2d(angle: float, width_tiles: float, height_tiles: float, elevation: float, buildings: Array) -> bool:
    if width_tiles <= 0.0 or height_tiles <= 0.0 or elevation < 0.0:
        return false
    var candidate := rect_for(angle, width_tiles, height_tiles, elevation)
    if candidate.position.x < -World.MAX_CITY_HALF_WIDTH_TILES or candidate.end.x > World.MAX_CITY_HALF_WIDTH_TILES:
        return false
    if candidate.end.y > MAX_TOP_TILES:
        return false
    for building in buildings:
        if rects_overlap(candidate, rect_of(building)):
            return false
    return true


## True when the whole footprint rests on stackable roofs exactly at `elevation`.
static func is_supported(angle: float, width_tiles: float, elevation: float, buildings: Array) -> bool:
    if elevation <= 0.0:
        return true
    var target := interval_for(angle, width_tiles)
    var spans: Array[Vector2] = []
    for building in buildings:
        if not bool(building.get("supports_stacking", false)):
            continue
        var rect := rect_of(building)
        if absf(rect.end.y - elevation) > EDGE_EPSILON:
            continue
        spans.append(Vector2(rect.position.x, rect.end.x))
    spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
    var covered := target.x
    for span in spans:
        if span.y <= covered + EDGE_EPSILON:
            continue
        if span.x > covered + EDGE_EPSILON:
            break
        covered = span.y
        if covered >= target.y - EDGE_EPSILON:
            return true
    return covered >= target.y - EDGE_EPSILON


static func can_place(angle: float, width_tiles: float, height_tiles: float, elevation: float, buildings: Array) -> bool:
    return is_free_2d(angle, width_tiles, height_tiles, elevation, buildings) and is_supported(angle, width_tiles, elevation, buildings)


## Buildings that rest on top of `building` and would fall if it were removed.
static func dependents_of(building: Dictionary, buildings: Array) -> Array:
    var result: Array = []
    var rect := rect_of(building)
    for other in buildings:
        if String(other.get("id", "")) == String(building.get("id", "")):
            continue
        var other_rect := rect_of(other)
        if absf(other_rect.position.y - rect.end.y) <= EDGE_EPSILON and other_rect.position.x < rect.end.x - EDGE_EPSILON and other_rect.end.x > rect.position.x + EDGE_EPSILON:
            result.append(other)
    return result


## Chooses the stacking level for a tap. Candidates are the ground and the roofs
## under the footprint; the valid one closest to the tapped height wins, so tapping
## a roof stacks and tapping open ground builds on the ground.
static func resolve_elevation(angle: float, width_tiles: float, height_tiles: float, tapped_tiles: float, buildings: Array) -> float:
    var target := interval_for(angle, width_tiles)
    var candidates: Array[float] = [0.0]
    for building in buildings:
        if not bool(building.get("supports_stacking", false)):
            continue
        var rect := rect_of(building)
        if rect.position.x < target.y - EDGE_EPSILON and rect.end.x > target.x + EDGE_EPSILON and not candidates.has(rect.end.y):
            candidates.append(rect.end.y)
    var best := 0.0
    var best_distance := INF
    var best_valid := false
    for candidate in candidates:
        var valid := can_place(angle, width_tiles, height_tiles, candidate, buildings)
        var distance := absf(candidate - tapped_tiles)
        if (valid and not best_valid) or (valid == best_valid and distance < best_distance):
            best = candidate
            best_distance = distance
            best_valid = valid
    return best


## Snap that understands elevation: flush to neighbours or aligned with the roof below.
static func snap_angle_at(target_angle: float, width_tiles: float, height_tiles: float, elevation: float, buildings: Array) -> float:
    var center := World.angle_to_tile(target_angle)
    var half := width_tiles * 0.5
    var best := NAN
    var best_distance := INF
    for building in buildings:
        var other := interval_for(float(building.get("angle", World.CITY_CENTER_ANGLE)), float(building.get("width_tiles", 1.0)))
        for candidate in [other.y + half, other.x - half, other.x + half, other.y - half]:
            var distance := absf(center - float(candidate))
            if distance <= SNAP_TILES and distance < best_distance and can_place(World.tile_to_angle(float(candidate)), width_tiles, height_tiles, elevation, buildings):
                best = float(candidate)
                best_distance = distance
    if is_nan(best):
        best = roundf(center * 2.0) / 2.0
    return World.tile_to_angle(best)


## Every stacked building is supported and no two rectangles overlap.
static func layout_is_valid(buildings: Array) -> bool:
    for index in range(buildings.size()):
        var building: Dictionary = buildings[index]
        var rect := rect_of(building)
        for other_index in range(index + 1, buildings.size()):
            if rects_overlap(rect, rect_of(buildings[other_index])):
                return false
        if rect.position.y > 0.0 and not is_supported(float(building.get("angle", World.CITY_CENTER_ANGLE)), float(building.get("width_tiles", 1.0)), rect.position.y, buildings):
            return false
    return true
