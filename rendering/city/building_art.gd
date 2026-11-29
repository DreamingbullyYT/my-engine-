extends RefCounted

## Code-drawn placeholder art for every city building. Each building is drawn
## from blocky rectangles in a local (u along ground, v up) frame that is as wide
## as its footprint, so it can later be replaced by the user's 32x32 textures
## without touching placement or simulation. Presentation only.
##
## state keys: width (units), workers, slots, time, seed, condition (0..1),
## upgrade (0..3), construction (0..1 progress, absent when finished).

const TILE := 12.0

## Footprint height in whole 12-unit tiles; the simulation's buildings.json is the
## authority and the view passes `height_tiles` in the state. This is the fallback.
const HEIGHT_TILES: Dictionary = {
    "habitat": 4, "generator": 2, "farm": 3, "well": 4, "warehouse": 3, "path": 1,
    "woodcutter": 2, "quarry": 3, "ore_mine": 4, "sawmill": 3, "smelter": 5,
    "workshop": 3, "clinic": 3, "sanitation": 3, "security_post": 2, "school": 4,
    "park": 2, "community_center": 3, "research_lab": 4, "market": 2,
    "medicine_lab": 3, "civic_hall": 4, "access_shaft": 3
}
## Types drawn as open frames get a translucent square plate so the footprint reads.
const OPEN_FRAME: Dictionary = {
    "generator": Color(0.2, 0.28, 0.45), "farm": Color(0.5, 0.75, 0.6), "well": Color(0.35, 0.45, 0.6),
    "woodcutter": Color(0.35, 0.28, 0.18), "quarry": Color(0.35, 0.34, 0.38), "ore_mine": Color(0.3, 0.28, 0.3),
    "park": Color(0.3, 0.55, 0.3), "market": Color(0.5, 0.4, 0.3), "access_shaft": Color(0.3, 0.33, 0.4),
    "path": Color(0.55, 0.5, 0.42), "sanitation": Color(0.4, 0.5, 0.48)
}

const WALL := Color(0.76, 0.8, 0.86)
const WALL_SHADE := Color(0.6, 0.65, 0.74)
const TRIM := Color(0.36, 0.41, 0.52)
const CONCRETE := Color(0.46, 0.48, 0.52)
const CONCRETE_DARK := Color(0.33, 0.35, 0.4)
const GLASS := Color(0.52, 0.78, 0.92)
const GLASS_NIGHT := Color(0.1, 0.14, 0.26)
const WARM_LIGHT := Color(1.0, 0.82, 0.4, 0.95)
const FRAME := Color(0.24, 0.29, 0.37)
const STEEL := Color(0.52, 0.62, 0.72)
const STEEL_DARK := Color(0.36, 0.45, 0.56)
const LEAF := Color(0.3, 0.68, 0.32)
const LEAF_DARK := Color(0.2, 0.5, 0.26)
const SOIL := Color(0.4, 0.27, 0.17)
const WOOD := Color(0.5, 0.34, 0.2)
const WOOD_DARK := Color(0.36, 0.24, 0.15)
const BRICK := Color(0.66, 0.34, 0.27)
const BRICK_DARK := Color(0.5, 0.25, 0.21)
const ROOF_RED := Color(0.62, 0.26, 0.22)
const ALERT := Color(0.93, 0.32, 0.27)
const GOOD := Color(0.4, 0.95, 0.45)
const SMOKE := Color(0.62, 0.64, 0.68)


static func height_of(building_type: String, height_tiles: int = -1) -> float:
    var tiles := height_tiles if height_tiles > 0 else int(HEIGHT_TILES.get(building_type, 3))
    return float(tiles) * TILE


static func paint(p, building_type: String, state: Dictionary) -> void:
    var width := float(state.get("width", TILE * 3.0))
    state["height"] = height_of(building_type, int(state.get("height_tiles", -1)))
    var full_height := float(state["height"])
    if OPEN_FRAME.has(building_type) and not state.has("construction"):
        var plate: Color = OPEN_FRAME[building_type]
        p.rect(0.0, 0.0, width, full_height, Color(plate.r, plate.g, plate.b, 0.34))
    if state.has("construction"):
        _paint_construction(p, building_type, state, width)
        _tile_grid(p, width, full_height)
        return
    match building_type:
        "habitat": _habitat(p, state, width)
        "generator": _solar(p, state, width)
        "farm": _greenhouse(p, state, width)
        "well": _pump(p, state, width)
        "warehouse": _warehouse(p, state, width)
        "path": _path(p, state, width)
        "woodcutter": _woodcutter(p, state, width)
        "quarry": _quarry(p, state, width)
        "ore_mine": _mine(p, state, width)
        "sawmill": _sawmill(p, state, width)
        "smelter": _smelter(p, state, width)
        "workshop": _workshop(p, state, width)
        "clinic": _clinic(p, state, width)
        "sanitation": _sanitation(p, state, width)
        "security_post": _security(p, state, width)
        "school": _school(p, state, width)
        "park": _park(p, state, width)
        "community_center": _community(p, state, width)
        "research_lab": _research(p, state, width)
        "market": _market(p, state, width)
        "medicine_lab": _medicine(p, state, width)
        "civic_hall": _civic(p, state, width)
        "access_shaft": _shaft(p, state, width)
        _:
            p.rect(0.0, 0.0, width, 24.0, WALL)
    _tile_grid(p, width, full_height)
    _upgrade_marks(p, state, width, building_type)
    _status_marks(p, state, width, building_type)


# ---------------------------------------------------------------- helpers

static func _working(state: Dictionary) -> bool:
    return int(state.get("slots", 0)) <= 0 or int(state.get("workers", 0)) > 0


static func _slab(p, width: float, height: float = 2.0) -> void:
    _tex_blocks(p, 0.0, 0.0, width, height, CONCRETE_DARK, int(width) + 5, 3.0)


static func _window(p, u: float, v: float, w: float, h: float, lit_roll: float, state: Dictionary) -> void:
    var glass: Color = GLASS.lerp(GLASS_NIGHT, clampf(p.night * 1.2, 0.0, 1.0))
    p.rect(u - 1.0, v - 1.0, w + 2.0, h + 2.0, FRAME)
    p.rect(u, v, w, h, glass)
    if w >= 5.0:
        p.rect(u + floorf(w * 0.5), v, 1.0, h, FRAME)
    if p.night < 0.7:
        p.rect(u, v + h - 2.0, minf(2.0, w), 2.0, Color(1.0, 1.0, 1.0, 0.4))
    if lit_roll < 0.74:
        p.light(u, v, w, h, WARM_LIGHT)


static func _window_row(p, u0: float, u1: float, v: float, w: float, h: float, gap: float, seed_value: int, row: int, state: Dictionary) -> void:
    var step := w + gap
    var count := int(floor((u1 - u0 + gap) / step))
    var used := float(count) * step - gap
    var start := u0 + ((u1 - u0) - used) * 0.5
    for index in range(count):
        _window(p, start + float(index) * step, v, w, h, _hash(seed_value * 11 + row * 5 + index), state)


static func _door(p, u: float, w: float, h: float, color: Color = Color(0.42, 0.28, 0.19)) -> void:
    p.rect(u - 1.0, 0.0, w + 2.0, h + 1.0, Color(0.31, 0.2, 0.14))
    p.rect(u, 0.0, w, h, color)
    p.rect(u + w - 2.5, h * 0.45, 1.0, 2.0, Color(0.9, 0.8, 0.4))


static func _chimney(p, u: float, v: float, h: float, state: Dictionary, color: Color = BRICK) -> void:
    p.rect(u, v, 6.0, h, color)
    p.rect(u - 1.0, v + h, 8.0, 2.0, color.darkened(0.25))
    if _working(state):
        var time_value := float(state.get("time", 0.0))
        for index in range(3):
            var phase := fmod(time_value * 0.5 + float(index) * 0.34, 1.0)
            var puff := 3.0 + phase * 5.0
            p.rect(u + 3.0 - puff * 0.5 + sin(time_value + float(index) * 2.0) * 2.0, v + h + 3.0 + phase * 22.0, puff, puff, Color(SMOKE.r, SMOKE.g, SMOKE.b, 0.65 * (1.0 - phase)))


static func _flag(p, u: float, v: float, color: Color, time_value: float) -> void:
    p.rect(u, v, 1.0, 12.0, TRIM)
    var wave := floorf(sin(time_value * 3.0) * 1.2)
    p.rect(u + 1.0, v + 7.0 + wave, 7.0, 4.0, color)
    p.rect(u + 1.0, v + 7.0 + wave, 7.0, 1.0, color.lightened(0.25))


static func _crate(p, u: float, v: float, size: float) -> void:
    p.rect(u, v, size, size, WOOD)
    p.rect(u, v, size, 1.0, WOOD_DARK)
    p.rect(u, v + size - 1.0, size, 1.0, WOOD.lightened(0.15))
    p.rect(u + size * 0.5 - 0.5, v, 1.0, size, WOOD_DARK)


static func _tree(p, u: float, v: float, scale_value: float) -> void:
    p.rect(u + 2.0 * scale_value, v, 2.0, 6.0 * scale_value, Color(0.4, 0.27, 0.16))
    p.rect(u - 1.0 * scale_value, v + 6.0 * scale_value, 8.0 * scale_value, 5.0 * scale_value, LEAF_DARK)
    p.rect(u, v + 10.0 * scale_value, 6.0 * scale_value, 4.0 * scale_value, LEAF)
    p.rect(u + 1.5 * scale_value, v + 13.0 * scale_value, 3.0 * scale_value, 3.0 * scale_value, LEAF.lightened(0.15))


## Square-tile seams: every building is a grid of 12x12 tiles, one tile per future
## 32x32 texture. Faint seams make the square footprint and hitbox readable.
static func _tile_grid(p, width: float, height: float) -> void:
    var seam := Color(0.0, 0.0, 0.0, 0.1)
    var columns := int(round(width / TILE))
    var rows := int(round(height / TILE))
    for column in range(1, columns):
        p.rect(float(column) * TILE - 0.5, 0.0, 1.0, height, seam)
    for row in range(1, rows):
        p.rect(0.0, float(row) * TILE - 0.5, width, 1.0, seam)
    p.rect(0.0, 0.0, 1.0, height, Color(0.0, 0.0, 0.0, 0.14))
    p.rect(width - 1.0, 0.0, 1.0, height, Color(0.0, 0.0, 0.0, 0.14))
    p.rect(0.0, height - 1.0, width, 1.0, Color(1.0, 1.0, 1.0, 0.1))


# ---------------------------------------------------------------- block textures
# Minecraft-style surfaces: every wall is a grid of small pixel blocks whose
# brightness varies deterministically, so buildings read as built from blocks.

static func _tex_blocks(p, u: float, v: float, w: float, h: float, base: Color, seed_value: int, block: float = 4.0) -> void:
    p.rect(u, v, w, h, base)
    var cols := int(ceil(w / block))
    var rows := int(ceil(h / block))
    for row in range(rows):
        for col in range(cols):
            var roll := _hash(seed_value * 131 + row * 37 + col * 11)
            var bw := minf(block, w - float(col) * block)
            var bh := minf(block, h - float(row) * block)
            if roll < 0.26:
                p.rect(u + float(col) * block, v + float(row) * block, bw, bh, Color(0.0, 0.0, 0.0, 0.1))
            elif roll > 0.74:
                p.rect(u + float(col) * block, v + float(row) * block, bw, bh, Color(1.0, 1.0, 1.0, 0.1))
            if _hash(seed_value * 17 + row * 5 + col * 3 + 7) < 0.3:
                p.rect(u + float(col) * block + floorf(_hash(row * 9 + col) * (block - 1.0)), v + float(row) * block + floorf(_hash(col * 13 + row) * (block - 1.0)), 1.0, 1.0, Color(0.0, 0.0, 0.0, 0.16))


static func _tex_bricks(p, u: float, v: float, w: float, h: float, base: Color, mortar: Color, seed_value: int, brick_w: float = 6.0, brick_h: float = 3.0) -> void:
    p.rect(u, v, w, h, base)
    var rows := int(ceil(h / brick_h))
    for row in range(rows):
        var y := v + float(row) * brick_h
        var bh := minf(brick_h, v + h - y)
        p.rect(u, y, w, 1.0, mortar)
        var x := u + (brick_w * 0.5 if row % 2 == 1 else 0.0)
        var index := 0
        while x < u + w:
            if x > u + 0.5:
                p.rect(x, y, 1.0, bh, mortar)
            var next_x := minf(x + brick_w, u + w)
            var roll := _hash(seed_value * 53 + row * 19 + index * 7)
            if roll < 0.22:
                p.rect(maxf(x + 1.0, u), y + 1.0, maxf(0.0, next_x - maxf(x + 1.0, u)), maxf(0.0, bh - 1.0), Color(0.0, 0.0, 0.0, 0.1))
            elif roll > 0.8:
                p.rect(maxf(x + 1.0, u), y + 1.0, maxf(0.0, next_x - maxf(x + 1.0, u)), maxf(0.0, bh - 1.0), Color(1.0, 1.0, 1.0, 0.1))
            x += brick_w
            index += 1


static func _tex_planks(p, u: float, v: float, w: float, h: float, base: Color, seed_value: int, board_h: float = 3.0) -> void:
    p.rect(u, v, w, h, base)
    var rows := int(ceil(h / board_h))
    for row in range(rows):
        var y := v + float(row) * board_h
        var bh := minf(board_h, v + h - y)
        var roll := _hash(seed_value * 29 + row * 13)
        if roll < 0.35:
            p.rect(u, y, w, bh, Color(0.0, 0.0, 0.0, 0.09))
        elif roll > 0.7:
            p.rect(u, y, w, bh, Color(1.0, 1.0, 1.0, 0.08))
        p.rect(u, y, w, 1.0, Color(0.0, 0.0, 0.0, 0.28))
        var joint := u + 3.0 + _hash(seed_value * 7 + row * 31) * (w - 6.0)
        p.rect(joint, y, 1.0, bh, Color(0.0, 0.0, 0.0, 0.3))
        if _hash(seed_value * 5 + row) < 0.3:
            p.rect(u + 2.0 + _hash(row * 3 + seed_value) * (w - 5.0), y + 1.0, 2.0, 1.0, Color(0.0, 0.0, 0.0, 0.25))


static func _tex_roof(p, points: Array, color: Color, u: float, v: float, w: float, rows: int) -> void:
    p.poly(points, color)
    for row in range(rows):
        p.rect(u, v + float(row) * 3.0, w, 1.0, Color(0.0, 0.0, 0.0, 0.14))


# ---------------------------------------------------------------- buildings

static func _habitat(p, state: Dictionary, width: float) -> void:
    var seed_value := int(state.get("seed", 0))
    var h := 45.0
    _slab(p, width, 3.0)
    _tex_blocks(p, 1.0, 3.0, width - 2.0, h - 3.0, WALL, seed_value + 3)
    p.rect(width - 8.0, 3.0, 7.0, h - 3.0, Color(0.0, 0.0, 0.0, 0.16))
    p.rect(0.0, h, width, 3.0, TRIM)
    p.rect(1.0, 24.0, width - 2.0, 1.0, WALL_SHADE)
    p.rect(width * 0.7, h + 3.0, 1.0, 7.0, TRIM)
    if int(float(state.get("time", 0.0)) * 1.2) % 2 == 0:
        p.rect(width * 0.7 - 1.0, h + 10.0, 3.0, 2.0, ALERT)
        p.light(width * 0.7 - 2.0, h + 9.0, 5.0, 4.0, Color(1.0, 0.3, 0.25, 0.7))
    p.rect(7.0, h + 3.0, 1.0, 3.0, TRIM)
    p.poly([Vector2(4.0, h + 6.0), Vector2(11.0, h + 6.0), Vector2(9.0, h + 9.0), Vector2(6.0, h + 9.0)], STEEL)
    var door_u := floorf(width * 0.5) - 4.0
    _door(p, door_u, 8.0, 14.0)
    _window_row(p, 4.0, door_u - 3.0, 8.0, 6.0, 9.0, 4.0, seed_value, 0, state)
    _window_row(p, door_u + 11.0, width - 5.0, 8.0, 6.0, 9.0, 4.0, seed_value, 1, state)
    _window_row(p, 4.0, width - 5.0, 28.0, 6.0, 9.0, 5.0, seed_value, 2, state)


static func _solar(p, state: Dictionary, width: float) -> void:
    var working := _working(state)
    _slab(p, width)
    var panel: Color = Color(0.17, 0.32, 0.62) if working else Color(0.18, 0.24, 0.36)
    var panel_light: Color = Color(0.42, 0.65, 0.92) if working else Color(0.3, 0.38, 0.5)
    var count := maxi(1, int(floor((width - 8.0) / 10.5)))
    for index in range(count):
        var left := 2.0 + float(index) * 10.5
        p.rect(left + 4.0, 2.0, 2.0, 9.0, STEEL_DARK)
        p.poly([Vector2(left, 10.0), Vector2(left + 10.0, 14.0), Vector2(left + 10.0, 24.0), Vector2(left, 20.0)], panel)
        p.poly([Vector2(left + 0.5, 15.0), Vector2(left + 9.5, 18.6), Vector2(left + 9.5, 19.6), Vector2(left + 0.5, 16.0)], panel_light)
        p.poly([Vector2(left + 4.8, 11.9), Vector2(left + 5.8, 12.3), Vector2(left + 5.8, 22.3), Vector2(left + 4.8, 21.9)], panel_light)
    p.rect(width - 7.0, 2.0, 6.0, 9.0, STEEL)
    p.rect(width - 6.0, 3.0, 4.0, 5.0, STEEL_DARK)
    var led: Color = GOOD if working else ALERT
    p.rect(width - 5.0, 8.0, 2.0, 2.0, led)
    p.light(width - 6.0, 7.0, 4.0, 4.0, Color(led.r, led.g, led.b, 0.7))


static func _greenhouse(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    p.rect(0.0, 0.0, width, 4.0, SOIL)
    p.rect(0.0, 4.0, 2.0, 16.0, FRAME)
    p.rect(width - 2.0, 4.0, 2.0, 16.0, FRAME)
    p.rect(2.0, 4.0, width - 4.0, 16.0, Color(0.74, 0.92, 0.96, 0.5))
    p.poly([Vector2(0.0, 20.0), Vector2(width, 20.0), Vector2(width * 0.5, 33.0)], Color(0.76, 0.94, 0.98, 0.55))
    p.poly([Vector2(3.0, 21.0), Vector2(width - 3.0, 21.0), Vector2(width * 0.5, 31.0)], Color(0.86, 0.98, 1.0, 0.3))
    p.rect(0.0, 19.0, width, 2.0, FRAME)
    p.rect(width * 0.5 - 1.0, 21.0, 2.0, 12.0, FRAME)
    var count := int(floor((width - 6.0) / 4.0))
    for index in range(count):
        var left := 3.0 + float(index) * 4.0
        var sway := sin(time_value * 1.6 + float(index)) * 0.6
        var stalk := 5.0 + float(int(_hash(index + 11) * 5.0)) + (2.0 if working else 0.0)
        p.rect(left + 1.0, 4.0, 1.0, stalk, LEAF_DARK)
        p.rect(left + sway, 4.0 + stalk - 1.0, 3.0, 3.0, LEAF)
        if working and index % 3 == 0:
            p.rect(left + 1.0, 4.0 + stalk - 3.0, 1.0, 1.0, ALERT)
    p.light(4.0, 6.0, width - 8.0, 2.0, Color(1.0, 0.45, 0.85, 0.35))


static func _pump(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    var shift := (width - 24.0) * 0.5
    _slab(p, width, 3.0)
    p.rect(shift + 3.0, 3.0, 2.0, 18.0, STEEL_DARK)
    p.rect(shift + 19.0, 3.0, 2.0, 18.0, STEEL_DARK)
    p.rect(shift + 4.0, 11.0, 16.0, 1.0, STEEL_DARK)
    p.rect(shift + 11.0, 3.0, 2.0, 18.0, Color(0.4, 0.5, 0.6))
    p.rect(shift + 1.0, 21.0, 22.0, 13.0, STEEL)
    p.rect(shift + 1.0, 25.0, 22.0, 2.0, STEEL_DARK)
    p.rect(shift + 3.0, 23.0, 2.0, 9.0, Color(0.7, 0.8, 0.9))
    p.rect(shift + 19.0, 21.0, 4.0, 13.0, STEEL_DARK)
    p.rect(shift + 3.0, 34.0, 18.0, 2.0, STEEL_DARK)
    p.rect(shift + 11.0, 36.0, 2.0, 3.0, STEEL_DARK)
    p.rect(shift + 15.0, 14.0, 8.0, 2.0, STEEL_DARK)
    p.rect(shift + 23.0, 0.0, width - shift - 23.0, 2.0, Color(0.38, 0.7, 0.95, 0.9))
    if working:
        for index in range(3):
            var phase := fmod(time_value * 1.4 + float(index) * 0.34, 1.0)
            p.rect(shift + 22.0, 13.0 - phase * 10.0, 1.0, 2.0, Color(0.45, 0.78, 0.95, 1.0 - phase * 0.4))
    else:
        p.rect(shift + 3.0, 21.0, 18.0, 1.0, Color(0.3, 0.35, 0.45))


static func _warehouse(p, state: Dictionary, width: float) -> void:
    _slab(p, width, 3.0)
    _tex_planks(p, 1.0, 3.0, width - 2.0, 30.0, Color(0.58, 0.5, 0.4), int(state.get("seed", 0)) + 11)
    p.rect(0.0, 33.0, width, 3.0, Color(0.45, 0.47, 0.52))
    p.rect(0.0, 35.0, width, 1.0, Color(0.6, 0.62, 0.67))
    var door_w := minf(20.0, width - 16.0)
    var door_u := (width - door_w) * 0.5
    p.rect(door_u - 1.0, 3.0, door_w + 2.0, 20.0, FRAME)
    p.rect(door_u, 3.0, door_w, 19.0, Color(0.3, 0.33, 0.4))
    for index in range(6):
        p.rect(door_u, 5.0 + float(index) * 3.0, door_w, 1.0, Color(0.38, 0.42, 0.5))
    _crate(p, 3.0, 3.0, 7.0)
    _crate(p, width - 12.0, 3.0, 8.0)
    _crate(p, width - 10.0, 11.0, 5.0)
    p.rect(door_u + door_w * 0.5 - 4.0, 27.0, 8.0, 3.0, Color(0.9, 0.78, 0.35))
    p.light(door_u + door_w * 0.5 - 4.0, 27.0, 8.0, 3.0, Color(1.0, 0.85, 0.4, 0.7))


static func _path(p, state: Dictionary, width: float) -> void:
    p.rect(0.0, 0.0, width, 2.0, Color(0.62, 0.58, 0.5))
    p.rect(0.0, 0.0, width, 1.0, Color(0.5, 0.46, 0.4))
    p.rect(width * 0.5 - 0.5, 2.0, 1.0, 7.0, FRAME)
    p.rect(width * 0.5 - 2.0, 9.0, 4.0, 3.0, Color(0.88, 0.84, 0.62))
    p.light(width * 0.5 - 3.0, 8.0, 6.0, 5.0, Color(1.0, 0.85, 0.45, 0.75))


static func _woodcutter(p, state: Dictionary, width: float) -> void:
    var working := _working(state)
    _slab(p, width, 2.0)
    _tex_planks(p, 3.0, 2.0, 20.0, 14.0, WOOD, int(state.get("seed", 0)) + 21, 2.0)
    _tex_roof(p, [Vector2(1.0, 16.0), Vector2(25.0, 16.0), Vector2(18.0, 24.0), Vector2(8.0, 24.0)], ROOF_RED, 4.0, 17.0, 18.0, 2)
    _door(p, 11.0, 5.0, 9.0, Color(0.3, 0.2, 0.13))
    p.rect(5.0, 8.0, 4.0, 4.0, GLASS)
    p.light(5.0, 8.0, 4.0, 4.0, WARM_LIGHT)
    for index in range(3):
        p.rect(width - 11.0, 2.0 + float(index) * 3.0, 9.0, 3.0, WOOD.lightened(0.1))
        p.rect(width - 11.0, 2.0 + float(index) * 3.0, 1.0, 3.0, Color(0.85, 0.7, 0.5))
    p.rect(width - 5.0, 11.0, 4.0, 3.0, WOOD)
    if working:
        var swing := floorf(sin(float(state.get("time", 0.0)) * 5.0) * 2.0)
        p.rect(width - 20.0, 2.0, 5.0, 5.0, WOOD_DARK)
        p.rect(width - 18.0 + swing, 7.0, 1.0, 7.0, WOOD)
        p.rect(width - 20.0 + swing, 13.0, 4.0, 2.0, STEEL)


static func _quarry(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    p.rect(2.0, -7.0, width - 22.0, 7.0, Color(0.22, 0.2, 0.22))
    p.rect(2.0, -7.0, width - 22.0, 1.0, Color(0.42, 0.4, 0.42))
    p.rect(2.0, -7.0, 2.0, 8.0, Color(0.5, 0.48, 0.5))
    p.rect(width - 22.0, -7.0, 2.0, 8.0, Color(0.5, 0.48, 0.5))
    p.rect(0.0, 0.0, 4.0, 3.0, Color(0.52, 0.52, 0.56))
    p.rect(width - 20.0, 0.0, 20.0, 6.0, Color(0.5, 0.5, 0.54))
    p.rect(width - 16.0, 6.0, 12.0, 4.0, Color(0.6, 0.6, 0.64))
    p.rect(width - 12.0, 10.0, 6.0, 3.0, Color(0.68, 0.68, 0.72))
    var mast_u := 14.0
    p.rect(mast_u, 0.0, 3.0, 34.0, Color(0.9, 0.7, 0.25))
    p.rect(mast_u - 6.0, 32.0, 28.0, 3.0, Color(0.9, 0.7, 0.25))
    p.rect(mast_u + 14.0 + sin(time_value * 1.2) * 2.0 * (1.0 if working else 0.0), 20.0, 1.0, 12.0, FRAME)
    p.rect(mast_u + 11.0 + sin(time_value * 1.2) * 2.0 * (1.0 if working else 0.0), 17.0, 7.0, 4.0, Color(0.3, 0.32, 0.38))
    p.rect(mast_u - 1.0, 0.0, 5.0, 2.0, FRAME)


static func _mine(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    var shift := (width - 36.0) * 0.5
    p.rect(0.0, 0.0, width, 3.0, Color(0.3, 0.28, 0.3))
    p.rect(shift, 3.0, 6.0, 3.0, Color(0.38, 0.35, 0.36))
    p.rect(shift + 12.0, 3.0, 12.0, 13.0, Color(0.08, 0.07, 0.09))
    p.rect(shift + 11.0, 3.0, 2.0, 15.0, WOOD)
    p.rect(shift + 23.0, 3.0, 2.0, 15.0, WOOD)
    p.rect(shift + 10.0, 16.0, 16.0, 3.0, WOOD_DARK)
    p.poly([Vector2(shift + 8.0, 3.0), Vector2(shift + 11.0, 3.0), Vector2(shift + 18.0, 36.0), Vector2(shift + 15.0, 36.0)], WOOD)
    p.poly([Vector2(shift + 28.0, 3.0), Vector2(shift + 25.0, 3.0), Vector2(shift + 19.0, 36.0), Vector2(shift + 21.0, 36.0)], WOOD)
    p.rect(shift + 14.0, 24.0, 8.0, 2.0, WOOD_DARK)
    var wheel_center := Vector2(shift + 18.0, 36.0)
    var rotation := time_value * 3.2 if working else 0.0
    for index in range(4):
        var spoke := rotation + float(index) * PI * 0.5
        p.line(wheel_center, wheel_center + Vector2(cos(spoke), sin(spoke)) * 5.0, 1.3, STEEL)
    p.rect(shift + 16.5, 34.5, 3.0, 3.0, STEEL_DARK)
    p.rect(shift + 17.5, 3.0, 1.0, 31.0, Color(0.15, 0.15, 0.18))
    p.rect(shift + 27.0, 3.0, 8.0, 5.0, Color(0.42, 0.33, 0.26))
    p.rect(shift + 28.0, 8.0, 6.0, 2.0, Color(0.58, 0.6, 0.66))
    p.rect(shift + 28.0, 2.0, 2.0, 2.0, Color(0.1, 0.1, 0.12))
    p.rect(shift + 32.0, 2.0, 2.0, 2.0, Color(0.1, 0.1, 0.12))
    if width > 40.0:
        p.rect(width - 8.0, 3.0, 7.0, 4.0, Color(0.58, 0.66, 0.8))
        p.rect(width - 6.0, 7.0, 4.0, 2.0, Color(0.8, 0.52, 0.3))
    if working:
        for index in range(3):
            var phase := fmod(time_value * 0.7 + float(index) * 0.33, 1.0)
            var size_value := 3.0 + phase * 2.0
            p.rect(shift + 18.0 + float(index) * 3.0, 14.0 + phase * 16.0, size_value, size_value, Color(0.72, 0.68, 0.62, 0.5 * (1.0 - phase)))
        p.light(shift + 12.0, 3.0, 12.0, 4.0, Color(1.0, 0.7, 0.3, 0.45))


static func _sawmill(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _slab(p, width, 2.0)
    _tex_planks(p, 2.0, 2.0, width - 14.0, 20.0, WOOD.lightened(0.05), int(state.get("seed", 0)) + 31)
    p.poly([Vector2(0.0, 22.0), Vector2(width - 10.0, 22.0), Vector2(width - 14.0, 29.0), Vector2(4.0, 29.0)], Color(0.4, 0.43, 0.5))
    p.rect(8.0, 2.0, 14.0, 12.0, Color(0.14, 0.12, 0.12))
    var blade := Vector2(15.0, 8.0)
    var spin := time_value * 9.0 if working else 0.0
    for index in range(6):
        var angle := spin + float(index) * PI / 3.0
        p.line(blade - Vector2(cos(angle), sin(angle)) * 5.5, blade + Vector2(cos(angle), sin(angle)) * 5.5, 1.2, STEEL)
    for index in range(4):
        p.rect(width - 11.0, 2.0 + float(index) * 2.5, 10.0, 2.0, Color(0.82, 0.66, 0.44))
    _chimney(p, width - 24.0, 29.0, 6.0, state, Color(0.5, 0.45, 0.4))
    p.rect(26.0, 12.0, 5.0, 5.0, GLASS)
    p.light(26.0, 12.0, 5.0, 5.0, WARM_LIGHT)


static func _smelter(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _slab(p, width, 3.0)
    _tex_bricks(p, 2.0, 3.0, width - 4.0, 26.0, BRICK, BRICK_DARK, int(state.get("seed", 0)) + 41)
    p.rect(0.0, 29.0, width, 3.0, CONCRETE_DARK)
    var mouth := width * 0.5 - 6.0
    p.rect(mouth - 1.0, 3.0, 14.0, 14.0, FRAME)
    p.rect(mouth, 3.0, 12.0, 12.0, Color(0.08, 0.05, 0.05))
    if working:
        var flicker := 0.7 + 0.3 * sin(time_value * 9.0)
        p.rect(mouth + 1.0, 3.0, 10.0, 7.0, Color(1.0, 0.45, 0.1, flicker))
        p.rect(mouth + 3.0, 3.0, 6.0, 4.0, Color(1.0, 0.85, 0.35, flicker))
        p.light(mouth - 3.0, 3.0, 18.0, 12.0, Color(1.0, 0.5, 0.15, 0.4 * flicker))
    p.rect(4.0, 3.0, 8.0, 10.0, STEEL_DARK)
    p.rect(5.0, 4.0, 6.0, 4.0, Color(0.35, 0.4, 0.46))
    _chimney(p, width - 14.0, 32.0, 18.0, state, BRICK_DARK)
    _chimney(p, 8.0, 32.0, 8.0, state, BRICK_DARK)


static func _workshop(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    var seed_value := int(state.get("seed", 0))
    _slab(p, width, 3.0)
    _tex_blocks(p, 1.0, 3.0, width - 2.0, 24.0, Color(0.6, 0.62, 0.68), seed_value + 51)
    p.rect(1.0, 3.0, width - 2.0, 2.0, WALL_SHADE)
    var teeth := maxi(2, int(width / 14.0))
    var tooth_w := (width - 2.0) / float(teeth)
    for index in range(teeth):
        var left := 1.0 + float(index) * tooth_w
        p.poly([Vector2(left, 27.0), Vector2(left + tooth_w, 27.0), Vector2(left + tooth_w, 35.0)], Color(0.44, 0.47, 0.55))
        p.rect(left + tooth_w - 2.0, 27.0, 2.0, 7.0, GLASS.darkened(0.2))
    _window_row(p, 4.0, width - 18.0, 14.0, 6.0, 7.0, 4.0, seed_value, 0, state)
    _door(p, width - 15.0, 10.0, 15.0, Color(0.34, 0.37, 0.46))
    var gear := Vector2(width * 0.5, 22.0)
    var spin := time_value * 1.5 if working else 0.0
    p.rect(gear.x - 3.0, gear.y - 3.0, 6.0, 6.0, STEEL)
    for index in range(4):
        var angle := spin + float(index) * PI * 0.5
        p.line(gear, gear + Vector2(cos(angle), sin(angle)) * 5.0, 2.0, STEEL)
    p.rect(gear.x - 1.0, gear.y - 1.0, 2.0, 2.0, FRAME)


static func _clinic(p, state: Dictionary, width: float) -> void:
    var seed_value := int(state.get("seed", 0))
    _slab(p, width, 3.0)
    _tex_blocks(p, 1.0, 3.0, width - 2.0, 30.0, Color(0.9, 0.93, 0.95), seed_value + 61, 3.0)
    p.rect(width - 7.0, 3.0, 6.0, 30.0, Color(0.0, 0.0, 0.0, 0.12))
    p.rect(0.0, 33.0, width, 3.0, Color(0.55, 0.78, 0.74))
    p.rect(width * 0.5 - 6.0, 20.0, 12.0, 12.0, Color(1.0, 1.0, 1.0))
    p.rect(width * 0.5 - 1.5, 21.0, 3.0, 10.0, ALERT)
    p.rect(width * 0.5 - 5.0, 24.5, 10.0, 3.0, ALERT)
    p.light(width * 0.5 - 6.0, 20.0, 12.0, 12.0, Color(1.0, 0.5, 0.5, 0.35))
    _door(p, width * 0.5 - 4.0, 8.0, 12.0, Color(0.5, 0.78, 0.74))
    _window(p, 4.0, 8.0, 5.0, 8.0, _hash(seed_value + 1), state)
    _window(p, width - 10.0, 8.0, 5.0, 8.0, _hash(seed_value + 2), state)


static func _sanitation(p, state: Dictionary, width: float) -> void:
    var working := _working(state)
    _slab(p, width, 3.0)
    for index in range(2):
        var left := 3.0 + float(index) * 22.0
        p.rect(left, 3.0, 18.0, 20.0, Color(0.55, 0.62, 0.6))
        p.rect(left + 12.0, 3.0, 6.0, 20.0, Color(0.42, 0.49, 0.5))
        p.poly([Vector2(left, 23.0), Vector2(left + 18.0, 23.0), Vector2(left + 14.0, 28.0), Vector2(left + 4.0, 28.0)], Color(0.6, 0.67, 0.66))
        p.rect(left + 2.0, 12.0, 14.0, 1.0, Color(0.38, 0.45, 0.46))
    p.rect(21.0, 6.0, 4.0, 3.0, STEEL_DARK)
    p.rect(21.0, 4.0, 4.0, 1.0, Color(0.35, 0.8, 0.5) if working else ALERT)
    _chimney(p, width - 8.0, 3.0, 24.0, state, Color(0.5, 0.52, 0.55))


static func _security(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    _slab(p, width, 2.0)
    _tex_blocks(p, 1.0, 2.0, width - 2.0, 18.0, Color(0.38, 0.46, 0.64), int(state.get("seed", 0)) + 71)
    p.rect(width - 6.0, 2.0, 5.0, 18.0, Color(0.0, 0.0, 0.0, 0.16))
    p.rect(0.0, 20.0, width, 3.0, Color(0.22, 0.27, 0.4))
    p.rect(width * 0.5 - 3.0, 2.0, 6.0, 11.0, Color(0.16, 0.2, 0.3))
    _window(p, 3.0, 12.0, 6.0, 5.0, 0.2, {})
    p.rect(width * 0.5 - 1.0, 23.0, 2.0, 5.0, TRIM)
    var red := int(time_value * 2.0) % 2 == 0
    var beacon: Color = Color(1.0, 0.25, 0.22) if red else Color(0.3, 0.5, 1.0)
    p.rect(width * 0.5 - 3.0, 28.0, 6.0, 3.0, beacon)
    p.light(width * 0.5 - 5.0, 27.0, 10.0, 5.0, Color(beacon.r, beacon.g, beacon.b, 0.6))


static func _school(p, state: Dictionary, width: float) -> void:
    var seed_value := int(state.get("seed", 0))
    _slab(p, width, 3.0)
    _tex_bricks(p, 1.0, 3.0, width - 2.0, 26.0, BRICK, BRICK_DARK, seed_value + 81)
    p.rect(width - 8.0, 3.0, 7.0, 26.0, Color(0.0, 0.0, 0.0, 0.14))
    p.rect(0.0, 29.0, width, 3.0, Color(0.34, 0.2, 0.2))
    var tower := width * 0.5 - 6.0
    p.rect(tower, 29.0, 12.0, 12.0, Color(0.74, 0.4, 0.32))
    p.poly([Vector2(tower - 1.0, 41.0), Vector2(tower + 13.0, 41.0), Vector2(tower + 6.0, 48.0)], ROOF_RED)
    p.rect(tower + 3.0, 32.0, 6.0, 6.0, Color(0.95, 0.92, 0.8))
    var minute := float(state.get("time", 0.0)) * 0.8
    p.line(Vector2(tower + 6.0, 35.0), Vector2(tower + 6.0 + cos(minute) * 2.5, 35.0 + sin(minute) * 2.5), 0.9, FRAME)
    _door(p, width * 0.5 - 4.0, 8.0, 13.0, Color(0.35, 0.28, 0.4))
    _window_row(p, 4.0, width * 0.5 - 8.0, 14.0, 6.0, 9.0, 4.0, seed_value, 0, state)
    _window_row(p, width * 0.5 + 8.0, width - 5.0, 14.0, 6.0, 9.0, 4.0, seed_value, 1, state)
    _flag(p, 4.0, 32.0, Color(0.3, 0.6, 0.9), float(state.get("time", 0.0)))


static func _park(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    p.rect(0.0, 0.0, width, 2.0, Color(0.34, 0.62, 0.3))
    p.rect(0.0, 2.0, width, 1.0, Color(0.46, 0.74, 0.36))
    _tree(p, 3.0, 2.0, 1.4)
    _tree(p, width - 14.0, 2.0, 1.2)
    p.rect(width * 0.5 - 7.0, 0.0, 14.0, 2.0, Color(0.32, 0.6, 0.86))
    p.rect(width * 0.5 - 5.0, 1.0, 6.0, 1.0, Color(0.6, 0.82, 0.96))
    var bench := width * 0.5 - 12.0
    p.rect(bench, 3.0, 8.0, 1.0, WOOD_DARK)
    p.rect(bench, 5.0, 8.0, 2.0, WOOD)
    p.rect(bench + 1.0, 2.0, 1.0, 3.0, FRAME)
    p.rect(bench + 6.0, 2.0, 1.0, 3.0, FRAME)
    p.rect(width * 0.5 + 9.0, 2.0, 1.0, 12.0, FRAME)
    p.rect(width * 0.5 + 8.0, 14.0, 3.0, 3.0, Color(0.9, 0.86, 0.6))
    p.light(width * 0.5 + 6.0, 13.0, 7.0, 6.0, Color(1.0, 0.86, 0.5, 0.7))
    var fly := floorf(sin(time_value * 2.0) * 2.0)
    p.rect(width * 0.5 + fly, 16.0, 1.0, 1.0, Color(1.0, 0.9, 0.4))


static func _community(p, state: Dictionary, width: float) -> void:
    var seed_value := int(state.get("seed", 0))
    _slab(p, width, 3.0)
    _tex_planks(p, 1.0, 3.0, width - 2.0, 22.0, Color(0.85, 0.74, 0.55), seed_value + 91)
    p.rect(width - 8.0, 3.0, 7.0, 22.0, Color(0.0, 0.0, 0.0, 0.12))
    p.poly([Vector2(0.0, 25.0), Vector2(width, 25.0), Vector2(width * 0.5, 36.0)], ROOF_RED)
    p.poly([Vector2(4.0, 25.0), Vector2(width - 4.0, 25.0), Vector2(width * 0.5, 33.0)], Color(0.72, 0.32, 0.26))
    _door(p, width * 0.5 - 6.0, 12.0, 14.0, Color(0.5, 0.34, 0.22))
    _window_row(p, 4.0, width * 0.5 - 9.0, 12.0, 5.0, 8.0, 3.0, seed_value, 0, state)
    _window_row(p, width * 0.5 + 9.0, width - 5.0, 12.0, 5.0, 8.0, 3.0, seed_value, 1, state)
    var colors: Array = [Color(1.0, 0.5, 0.4), Color(1.0, 0.85, 0.4), Color(0.5, 0.85, 0.5), Color(0.5, 0.7, 1.0)]
    for index in range(int(width / 6.0)):
        var bulb: Color = colors[index % colors.size()]
        p.rect(3.0 + float(index) * 6.0, 22.0 - float(index % 2), 2.0, 2.0, bulb)
        p.light(2.0 + float(index) * 6.0, 21.0 - float(index % 2), 4.0, 4.0, Color(bulb.r, bulb.g, bulb.b, 0.7))


static func _research(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    var seed_value := int(state.get("seed", 0))
    _slab(p, width, 3.0)
    _tex_blocks(p, 1.0, 3.0, width - 2.0, 22.0, Color(0.7, 0.74, 0.88), seed_value + 101)
    p.rect(width - 8.0, 3.0, 7.0, 22.0, Color(0.0, 0.0, 0.0, 0.16))
    p.rect(0.0, 25.0, width, 3.0, TRIM)
    var dome := width * 0.5
    for step in range(7):
        var half := 12.0 - float(step) * 1.7
        p.rect(dome - half, 28.0 + float(step) * 2.0, half * 2.0, 2.0, Color(0.58, 0.86, 0.98, 0.7))
    p.rect(dome - 1.0, 40.0, 2.0, 3.0, STEEL)
    var dish := Vector2(dome, 43.0)
    var tilt := sin(time_value * 0.9) * 0.6 if working else 0.3
    p.line(dish - Vector2(cos(tilt), sin(tilt)) * 6.0, dish + Vector2(cos(tilt), sin(tilt)) * 6.0, 1.6, STEEL)
    _door(p, dome - 4.0, 8.0, 13.0, Color(0.3, 0.45, 0.6))
    _window_row(p, 4.0, dome - 8.0, 11.0, 5.0, 8.0, 3.0, seed_value, 0, state)
    _window_row(p, dome + 8.0, width - 5.0, 11.0, 5.0, 8.0, 3.0, seed_value, 1, state)
    p.light(dome - 10.0, 29.0, 20.0, 8.0, Color(0.5, 0.9, 1.0, 0.35))


static func _market(p, state: Dictionary, width: float) -> void:
    _slab(p, width, 2.0)
    var awnings: Array = [Color(0.9, 0.35, 0.3), Color(0.95, 0.8, 0.3), Color(0.35, 0.7, 0.55)]
    var stalls := 3
    var stall_w := (width - 2.0) / float(stalls)
    for index in range(stalls):
        var left := 1.0 + float(index) * stall_w
        var awning: Color = awnings[index]
        p.rect(left + 1.0, 2.0, 1.0, 16.0, WOOD_DARK)
        p.rect(left + stall_w - 2.0, 2.0, 1.0, 16.0, WOOD_DARK)
        p.rect(left, 2.0, stall_w - 1.0, 5.0, WOOD)
        for stripe in range(int(stall_w / 2.0)):
            p.rect(left + float(stripe) * 2.0, 18.0, 2.0, 5.0, awning if stripe % 2 == 0 else Color(1.0, 0.96, 0.9))
        p.rect(left + 3.0, 7.0, 2.0, 2.0, Color(0.9, 0.3, 0.25))
        p.rect(left + 6.0, 7.0, 2.0, 2.0, Color(0.95, 0.8, 0.3))
    p.light(2.0, 14.0, width - 4.0, 3.0, Color(1.0, 0.85, 0.5, 0.5))


static func _medicine(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    var seed_value := int(state.get("seed", 0))
    _slab(p, width, 3.0)
    _tex_blocks(p, 1.0, 3.0, width - 2.0, 30.0, Color(0.82, 0.9, 0.86), seed_value + 111, 3.0)
    p.rect(width - 8.0, 3.0, 7.0, 30.0, Color(0.0, 0.0, 0.0, 0.14))
    p.rect(0.0, 33.0, width, 3.0, Color(0.3, 0.55, 0.5))
    var flask := width * 0.5
    p.rect(flask - 2.0, 36.0, 4.0, 5.0, Color(0.85, 0.95, 0.95))
    p.poly([Vector2(flask - 7.0, 36.0), Vector2(flask + 7.0, 36.0), Vector2(flask + 3.0, 41.0), Vector2(flask - 3.0, 41.0)], Color(0.4, 0.85, 0.6, 0.9))
    if working:
        for index in range(3):
            var phase := fmod(time_value * 0.8 + float(index) * 0.34, 1.0)
            p.rect(flask - 2.0 + float(index) * 2.0, 41.0 + phase * 8.0, 2.0, 2.0, Color(0.6, 0.95, 0.75, 1.0 - phase))
    p.light(flask - 8.0, 35.0, 16.0, 7.0, Color(0.4, 1.0, 0.65, 0.3))
    _door(p, flask - 4.0, 8.0, 13.0, Color(0.4, 0.7, 0.6))
    _window_row(p, 4.0, flask - 8.0, 12.0, 5.0, 8.0, 3.0, seed_value, 0, state)
    _window_row(p, flask + 8.0, width - 5.0, 12.0, 5.0, 8.0, 3.0, seed_value, 1, state)


static func _civic(p, state: Dictionary, width: float) -> void:
    _slab(p, width, 3.0)
    for index in range(3):
        p.rect(0.0 + float(index), 3.0 + float(index) * 2.0, width - float(index) * 2.0, 2.0, Color(0.78, 0.78, 0.8))
    _tex_blocks(p, 3.0, 9.0, width - 6.0, 22.0, Color(0.9, 0.88, 0.84), 121, 3.0)
    var columns := maxi(3, int((width - 6.0) / 9.0))
    var spacing := (width - 10.0) / float(columns - 1)
    for index in range(columns):
        var u := 4.0 + float(index) * spacing
        p.rect(u, 9.0, 3.0, 22.0, Color(0.98, 0.96, 0.92))
        p.rect(u + 2.0, 9.0, 1.0, 22.0, Color(0.78, 0.76, 0.72))
    p.rect(1.0, 31.0, width - 2.0, 3.0, Color(0.7, 0.68, 0.66))
    p.poly([Vector2(0.0, 34.0), Vector2(width, 34.0), Vector2(width * 0.5, 43.0)], Color(0.84, 0.82, 0.78))
    p.poly([Vector2(6.0, 34.0), Vector2(width - 6.0, 34.0), Vector2(width * 0.5, 41.0)], Color(0.7, 0.68, 0.7))
    p.rect(width * 0.5 - 3.0, 10.0, 6.0, 12.0, Color(0.3, 0.3, 0.42))
    _flag(p, width * 0.5 - 0.5, 41.0, Color(0.9, 0.7, 0.25), float(state.get("time", 0.0)))


static func _shaft(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := bool(state.get("open", true))
    _slab(p, width, 3.0)
    p.rect(6.0, 3.0, width - 12.0, 3.0, Color(0.1, 0.09, 0.11))
    p.rect(8.0, 3.0, 2.0, 24.0, STEEL_DARK)
    p.rect(width - 10.0, 3.0, 2.0, 24.0, STEEL_DARK)
    p.rect(8.0, 26.0, width - 16.0, 3.0, STEEL_DARK)
    p.poly([Vector2(6.0, 29.0), Vector2(width - 6.0, 29.0), Vector2(width * 0.5, 35.0)], Color(0.42, 0.48, 0.56))
    p.rect(width * 0.5 - 0.5, 6.0, 1.0, 20.0, Color(0.15, 0.15, 0.18))
    var cage := 6.0 + (0.5 + 0.5 * sin(time_value * 0.9)) * 14.0 if working else 6.0
    p.rect(width * 0.5 - 5.0, cage, 10.0, 9.0, Color(0.9, 0.7, 0.25))
    p.rect(width * 0.5 - 4.0, cage + 1.0, 8.0, 6.0, Color(0.1, 0.1, 0.12))
    for index in range(int((width - 12.0) / 4.0)):
        p.rect(6.0 + float(index) * 4.0, 3.0, 2.0, 2.0, Color(0.95, 0.75, 0.2) if index % 2 == 0 else Color(0.12, 0.12, 0.14))
    p.rect(width * 0.5 - 2.0, 29.0, 4.0, 3.0, GOOD if working else ALERT)
    p.light(width * 0.5 - 3.0, 28.0, 6.0, 5.0, Color(1.0, 0.8, 0.3, 0.55))


# ---------------------------------------------------------------- state marks

static func _paint_construction(p, building_type: String, state: Dictionary, width: float) -> void:
    var progress := clampf(float(state.get("construction", 0.0)), 0.05, 0.98)
    var full := float(state.get("height", height_of(building_type)))
    var built := maxf(4.0, full * progress)
    var time_value := float(state.get("time", 0.0))
    _slab(p, width, 3.0)
    p.rect(2.0, 3.0, width - 4.0, built - 3.0, WALL.darkened(0.12))
    p.rect(2.0, built, width - 4.0, 1.0, TRIM)
    var poles := maxi(2, int(width / 14.0) + 1)
    var spacing := (width - 2.0) / float(poles - 1)
    for index in range(poles):
        p.rect(1.0 + float(index) * spacing, 3.0, 1.5, full * 0.85, WOOD)
    for level in range(1, 4):
        var beam_v := 3.0 + float(level) * (full * 0.85 / 3.5)
        p.rect(1.0, beam_v, width - 1.0, 1.2, WOOD_DARK)
    var arm := width * 0.5 + sin(time_value * 0.8) * 8.0
    p.rect(width - 8.0, 3.0, 2.0, full + 6.0, Color(0.9, 0.7, 0.25))
    p.rect(arm - 10.0, full + 6.0, width - arm + 4.0, 2.0, Color(0.9, 0.7, 0.25))
    p.rect(arm, full - 4.0, 1.0, 10.0, FRAME)
    p.rect(arm - 2.0, full - 7.0, 5.0, 3.0, STEEL)
    for index in range(int(width / 6.0)):
        p.rect(1.0 + float(index) * 6.0, 3.0, 3.0, 2.0, Color(0.95, 0.75, 0.2) if index % 2 == 0 else Color(0.12, 0.12, 0.14))
    p.rect(2.0, 3.0, width - 4.0, 1.0, Color(0.95, 0.9, 0.5, 0.0))
    p.rect(2.0, full + 12.0, width - 4.0, 3.0, Color(0.15, 0.17, 0.22, 0.85))
    p.rect(3.0, full + 13.0, (width - 6.0) * progress, 1.0, Color(0.95, 0.8, 0.3))


static func _upgrade_marks(p, state: Dictionary, width: float, building_type: String) -> void:
    var level := int(state.get("upgrade", 0))
    if level <= 0:
        return
    var top := float(state.get("height", height_of(building_type))) + 2.0
    for index in range(level):
        p.rect(width - 7.0 - float(index) * 5.0, top, 3.0, 3.0, Color(1.0, 0.85, 0.3))
        p.rect(width - 6.0 - float(index) * 5.0, top + 3.0, 1.0, 1.0, Color(1.0, 0.95, 0.7))


static func _status_marks(p, state: Dictionary, width: float, building_type: String) -> void:
    var condition := float(state.get("condition", 1.0))
    if condition < 0.55:
        var cracks := 3 if condition >= 0.3 else 6
        for index in range(cracks):
            p.rect(4.0 + _hash(index + 301) * (width - 10.0), 4.0 + _hash(index + 401) * 14.0, 1.0, 5.0, Color(0.1, 0.1, 0.12, 0.8))
    if int(state.get("slots", 0)) <= 0 or int(state.get("workers", 0)) > 0:
        return
    var bob := floorf(sin(float(state.get("time", 0.0)) * 3.0) * 1.5)
    var base := float(state.get("height", height_of(building_type))) + 8.0 + bob
    var left := width * 0.5 - 5.0
    p.rect(left, base, 10.0, 11.0, Color(1.0, 1.0, 1.0, 0.95))
    p.rect(left + 3.0, base - 2.0, 4.0, 2.0, Color(1.0, 1.0, 1.0, 0.95))
    p.rect(left + 4.0, base + 4.0, 2.0, 5.0, ALERT)
    p.rect(left + 4.0, base + 2.0, 2.0, 1.5, ALERT)


static func _hash(value: int) -> float:
    return fposmod(sin(float(value) * 12.9898 + 78.233) * 43758.5453, 1.0)
