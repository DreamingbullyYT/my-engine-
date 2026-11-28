extends RefCounted
class_name HomeWorldDefinition

# Simulation units only. These values do not claim real-world planetary scale.
const BODY_ID := "home_world"
const RADIUS := 50000.0
const TILE_ARC_LENGTH := 12.0
const TILE_ANGLE := TILE_ARC_LENGTH / RADIUS
const CITY_CENTER_ANGLE := -PI * 0.5
const MAX_CITY_HALF_WIDTH_TILES := 160.0

static func tile_to_angle(tile: float) -> float:
    return CITY_CENTER_ANGLE + tile * TILE_ANGLE

static func angle_to_tile(angle: float) -> float:
    return (angle - CITY_CENTER_ANGLE) / TILE_ANGLE

static func surface_to_local(angle: float, radial_offset: float = 0.0) -> Vector2:
    var delta := angle - CITY_CENTER_ANGLE
    var radius := RADIUS + radial_offset
    return Vector2(sin(delta) * radius, (1.0 - cos(delta)) * radius)

static func local_to_angle(local_x: float) -> float:
    return CITY_CENTER_ANGLE + asin(clampf(local_x / RADIUS, -0.999999, 0.999999))

static func ground_sagitta(local_x: float) -> float:
    var safe_x := clampf(local_x, -RADIUS * 0.99, RADIUS * 0.99)
    return RADIUS - sqrt(maxf(0.0, RADIUS * RADIUS - safe_x * safe_x))
