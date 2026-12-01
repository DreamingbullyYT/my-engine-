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
    "habitat": 4, "generator": 4, "farm": 4, "well": 4, "warehouse": 4, "path": 4,
    "woodcutter": 4, "quarry": 4, "ore_mine": 4, "sawmill": 4, "smelter": 4,
    "workshop": 4, "clinic": 4, "sanitation": 4, "security_post": 4, "school": 4,
    "park": 4, "community_center": 4, "research_lab": 4, "market": 4,
    "medicine_lab": 4, "civic_hall": 4, "access_shaft": 4, "wind_turbine": 4, "fire_station": 4,
    "shield_generator": 4, "observatory": 4, "teleporter": 4, "shuttle_bay": 4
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
        "wind_turbine": _wind_turbine(p, state, width)
        "fire_station": _fire_station(p, state, width)
        "shield_generator": _shield_generator(p, state, width)
        "observatory": _observatory(p, state, width)
        "teleporter": _teleporter(p, state, width)
        "shuttle_bay": _shuttle_bay(p, state, width)
        _:
            p.rect(0.0, 0.0, width, 24.0, WALL)
    _tile_grid(p, width, full_height)
    _upgrade_marks(p, state, width, building_type)
    _status_marks(p, state, width, building_type)


# ---------------------------------------------------------------- helpers

static func _working(state: Dictionary) -> bool:
    return int(state.get("slots", 0)) <= 0 or int(state.get("workers", 0)) > 0


## False only for services that need power and did not get it today.
static func _powered(state: Dictionary) -> bool:
    return not bool(state.get("needs_power", false)) or bool(state.get("powered", false))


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
# Every building is one 4x4-tile block (48 x 48 units) with a flat, solid roof at
# v = 48 so any block can carry another one. Walls, a cobblestone base and a roof
# trim form the shared shell; each type adds its own cutaway scene inside it.

const ORE := Color(0.85, 0.55, 0.3)
const BLOCK_TOP := 45.0


static func _shell(p, kind: String, wall: Color, trim: Color, seed_value: int, width: float) -> void:
    _slab(p, width, 3.0)
    var inner := width - 2.0
    match kind:
        "bricks":
            _tex_bricks(p, 1.0, 3.0, inner, BLOCK_TOP - 3.0, wall, wall.darkened(0.4), seed_value)
        "planks":
            _tex_planks(p, 1.0, 3.0, inner, BLOCK_TOP - 3.0, wall, seed_value)
        "fine":
            _tex_blocks(p, 1.0, 3.0, inner, BLOCK_TOP - 3.0, wall, seed_value, 3.0)
        _:
            _tex_blocks(p, 1.0, 3.0, inner, BLOCK_TOP - 3.0, wall, seed_value, 4.0)
    p.rect(width - 7.0, 3.0, 6.0, BLOCK_TOP - 3.0, Color(0.0, 0.0, 0.0, 0.13))
    p.rect(0.0, BLOCK_TOP - 1.0, width, 1.0, trim.darkened(0.35))
    p.rect(0.0, BLOCK_TOP, width, 3.0, trim)
    p.rect(0.0, BLOCK_TOP + 2.0, width, 1.0, trim.lightened(0.18))


static func _octagon(cx: float, cy: float, r: float) -> Array:
    var points: Array = []
    for index in range(8):
        var angle := float(index) * TAU / 8.0 + TAU / 16.0
        points.append(Vector2(cx + cos(angle) * r, cy + sin(angle) * r))
    return points


static func _gear(p, cx: float, cy: float, r: float, angle: float, color: Color) -> void:
    p.poly(_octagon(cx, cy, r), color)
    for index in range(8):
        var a := angle + float(index) * TAU / 8.0
        p.rect(cx + cos(a) * (r + 0.6) - 1.5, cy + sin(a) * (r + 0.6) - 1.5, 3.0, 3.0, color.darkened(0.12))
    p.rect(cx - 2.0, cy - 2.0, 4.0, 4.0, Color(0.12, 0.13, 0.17))


static func _stripes(p, u: float, v: float, w: float, h: float, step: float) -> void:
    var count := int(ceil(w / step))
    for index in range(count):
        var left := u + float(index) * step
        p.rect(left, v, minf(step, u + w - left), h, Color(0.95, 0.75, 0.2) if index % 2 == 0 else Color(0.12, 0.12, 0.14))


static func _habitat(p, state: Dictionary, width: float) -> void:
    var seed_value := int(state.get("seed", 0))
    _shell(p, "stone", WALL, TRIM, seed_value + 3, width)
    p.rect(1.0, 25.0, width - 2.0, 1.0, WALL_SHADE)
    _door(p, 19.0, 10.0, 15.0)
    _window_row(p, 4.0, 17.0, 8.0, 6.0, 10.0, 3.0, seed_value, 0, state)
    _window_row(p, 31.0, width - 4.0, 8.0, 6.0, 10.0, 3.0, seed_value, 1, state)
    _window_row(p, 4.0, width - 4.0, 29.0, 7.0, 11.0, 6.0, seed_value, 2, state)


static func _solar(p, state: Dictionary, width: float) -> void:
    var working := _working(state)
    var time_value := float(state.get("time", 0.0))
    _shell(p, "stone", Color(0.2, 0.25, 0.33), STEEL_DARK, 41, width)
    var panel: Color = Color(0.17, 0.32, 0.62) if working else Color(0.18, 0.24, 0.36)
    var panel_light: Color = Color(0.42, 0.65, 0.92) if working else Color(0.3, 0.38, 0.5)
    for row in range(2):
        for col in range(2):
            var u := 4.0 + float(col) * 22.0
            var v := 6.0 + float(row) * 19.0
            p.rect(u, v, 20.0, 17.0, STEEL)
            p.rect(u + 1.0, v + 1.0, 18.0, 15.0, panel)
            for line in range(1, 3):
                p.rect(u + 1.0 + float(line) * 6.0, v + 1.0, 1.0, 15.0, STEEL_DARK)
            p.rect(u + 1.0, v + 8.0, 18.0, 1.0, STEEL_DARK)
            p.rect(u + 2.0, v + 12.0, 6.0, 2.0, panel_light)
            if working:
                var sheen := fposmod(time_value * 8.0 + float(row * 11 + col * 5), 22.0) - 2.0
                p.rect(u + 1.0 + clampf(sheen, 0.0, 15.0), v + 1.0, 3.0, 15.0, Color(1.0, 1.0, 1.0, 0.16))
    var led: Color = GOOD if working else ALERT
    p.rect(width - 6.0, 38.0, 3.0, 3.0, led)
    p.light(width - 7.0, 37.0, 5.0, 5.0, Color(led.r, led.g, led.b, 0.7))


static func _greenhouse(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _slab(p, width, 3.0)
    p.rect(1.0, 3.0, width - 2.0, BLOCK_TOP - 3.0, Color(0.74, 0.92, 0.96, 0.5))
    p.rect(2.0, 3.0, width - 4.0, 5.0, SOIL)
    p.rect(2.0, 24.0, width - 4.0, 2.0, WOOD)
    p.rect(2.0, 26.0, width - 4.0, 4.0, SOIL)
    for post in [0.0, 23.0, width - 2.0]:
        p.rect(post, 3.0, 2.0, BLOCK_TOP - 3.0, FRAME)
    p.rect(0.0, 34.0, width, 1.0, FRAME)
    var count := int(floor((width - 6.0) / 4.0))
    for shelf in range(2):
        var base_v := 8.0 if shelf == 0 else 30.0
        for index in range(count):
            var left := 3.0 + float(index) * 4.0
            var sway := sin(time_value * 1.6 + float(index + shelf * 3)) * 0.6
            var stalk := 4.0 + float(int(_hash(index + 11 + shelf * 7) * 5.0)) + (2.0 if working else 0.0)
            p.rect(left + 1.0, base_v, 1.0, stalk, LEAF_DARK)
            p.rect(left + sway, base_v + stalk - 1.0, 3.0, 3.0, LEAF)
            if working and index % 3 == shelf:
                p.rect(left + 1.0, base_v + stalk - 3.0, 1.0, 1.0, ALERT)
    p.rect(3.0, 41.0, width - 6.0, 2.0, Color(0.95, 0.4, 0.8))
    p.light(3.0, 38.0, width - 6.0, 5.0, Color(1.0, 0.45, 0.85, 0.35))
    p.rect(0.0, BLOCK_TOP, width, 3.0, FRAME)
    p.rect(0.0, BLOCK_TOP + 2.0, width, 1.0, FRAME.lightened(0.2))


static func _pump(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "stone", STEEL, STEEL_DARK, 51, width)
    p.rect(11.0, 7.0, 26.0, 33.0, STEEL_DARK)
    p.rect(12.0, 8.0, 24.0, 31.0, Color(0.16, 0.22, 0.3))
    var level := 0.62 + (0.12 * sin(time_value * 1.3) if working else 0.0)
    var water_h := 29.0 * level
    p.rect(13.0, 9.0, 22.0, water_h, Color(0.3, 0.6, 0.9, 0.92))
    p.rect(13.0, 9.0 + water_h - 1.0, 22.0, 1.0, Color(0.7, 0.88, 1.0))
    p.rect(14.0, 10.0, 2.0, maxf(2.0, water_h - 3.0), Color(0.8, 0.93, 1.0, 0.45))
    for band in [16.0, 28.0]:
        p.rect(11.0, band, 26.0, 1.0, STEEL)
    p.rect(1.0, 11.0, 10.0, 3.0, STEEL_DARK)
    p.rect(1.0, 11.0, 3.0, 12.0, STEEL_DARK)
    p.rect(37.0, 11.0, 10.0, 3.0, STEEL_DARK)
    p.rect(44.0, 5.0, 3.0, 9.0, STEEL_DARK)
    if working:
        var flow := fposmod(time_value * 0.8, 1.0)
        p.rect(1.0 + flow * 8.0, 12.0, 2.0, 1.0, Color(0.6, 0.85, 1.0))
        p.rect(38.0 + flow * 8.0, 12.0, 2.0, 1.0, Color(0.6, 0.85, 1.0))
    p.rect(4.0, 36.0, 7.0, 7.0, Color(0.92, 0.94, 0.96))
    p.rect(7.0, 37.0, 1.0, 4.0, ALERT)
    p.rect(3.0, 3.0, width - 6.0, 2.0, STEEL_DARK)


static func _warehouse(p, state: Dictionary, width: float) -> void:
    _shell(p, "planks", Color(0.62, 0.5, 0.34), WOOD_DARK, 61, width)
    p.rect(11.0, 3.0, 26.0, 27.0, Color(0.22, 0.2, 0.19))
    for slat in range(9):
        p.rect(12.0, 4.0 + float(slat) * 3.0, 24.0, 1.0, Color(0.34, 0.31, 0.3))
    _stripes(p, 10.0, 30.0, 28.0, 2.0, 3.0)
    p.rect(17.0, 35.0, 14.0, 7.0, Color(0.88, 0.8, 0.5))
    p.rect(18.0, 36.0, 12.0, 5.0, Color(0.3, 0.26, 0.2))
    p.rect(22.0, 37.0, 4.0, 3.0, Color(0.88, 0.8, 0.5))
    _crate(p, 2.0, 3.0, 8.0)
    _crate(p, 3.0, 11.0, 7.0)
    _crate(p, 38.0, 3.0, 8.0)
    _crate(p, 39.0, 11.0, 7.0)


static func _path(p, state: Dictionary, width: float) -> void:
    _shell(p, "stone", Color(0.62, 0.58, 0.5), CONCRETE_DARK, 71, width)
    p.rect(11.0, 3.0, 26.0, 29.0, Color(0.55, 0.52, 0.46))
    p.poly([Vector2(11.0, 32.0), Vector2(37.0, 32.0), Vector2(32.0, 38.0), Vector2(16.0, 38.0)], Color(0.55, 0.52, 0.46))
    p.rect(14.0, 3.0, 20.0, 27.0, Color(0.12, 0.12, 0.15))
    p.poly([Vector2(14.0, 30.0), Vector2(34.0, 30.0), Vector2(30.0, 35.0), Vector2(18.0, 35.0)], Color(0.12, 0.12, 0.15))
    p.rect(22.0, 36.0, 4.0, 3.0, Color(0.8, 0.77, 0.7))
    p.rect(14.0, 3.0, 20.0, 2.0, Color(0.5, 0.46, 0.4))
    p.rect(23.5, 24.0, 1.0, 8.0, FRAME)
    p.rect(22.0, 20.0, 4.0, 4.0, WARM_LIGHT)
    p.light(20.0, 18.0, 8.0, 8.0, Color(1.0, 0.8, 0.4, 0.6))


static func _woodcutter(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "planks", Color(0.55, 0.38, 0.22), WOOD_DARK, 81, width)
    for row in range(3):
        for col in range(3 - row):
            var u := 2.0 + float(col) * 6.0 + float(row) * 3.0
            var v := 3.0 + float(row) * 5.0
            p.rect(u, v, 6.0, 5.0, WOOD.lightened(0.1))
            p.rect(u + 2.0, v + 1.0, 2.0, 3.0, WOOD.lightened(0.3))
    _door(p, 33.0, 9.0, 15.0)
    p.rect(22.0, 3.0, 9.0, 6.0, WOOD_DARK)
    p.rect(21.0, 9.0, 11.0, 2.0, WOOD)
    var swing := floorf(sin(time_value * 5.0) * 2.0) if working else 0.0
    p.rect(24.0, 11.0, 6.0, 2.0, STEEL)
    p.rect(26.0, 13.0 + swing, 2.0, 5.0, WOOD)
    p.rect(8.0, 26.0, 9.0, 10.0, Color(0.1, 0.14, 0.2))
    p.rect(9.0, 27.0, 7.0, 8.0, GLASS.lerp(GLASS_NIGHT, clampf(p.night * 1.2, 0.0, 1.0)))
    p.rect(31.0, 26.0, 9.0, 10.0, Color(0.1, 0.14, 0.2))
    p.rect(32.0, 27.0, 7.0, 8.0, GLASS.lerp(GLASS_NIGHT, clampf(p.night * 1.2, 0.0, 1.0)))
    if working:
        for index in range(3):
            var phase := fposmod(time_value * 1.5 + float(index) * 0.33, 1.0)
            p.rect(24.0 + float(index) * 2.0, 12.0 + phase * 6.0, 1.0, 1.0, Color(0.9, 0.78, 0.5, 1.0 - phase))
    p.light(9.0, 27.0, 7.0, 8.0, WARM_LIGHT)


static func _quarry(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "stone", Color(0.5, 0.5, 0.54), CONCRETE_DARK, 91, width)
    var pit := Color(0.2, 0.2, 0.24)
    p.rect(5.0, 3.0, 30.0, 6.0, pit)
    p.rect(9.0, 9.0, 22.0, 6.0, pit)
    p.rect(13.0, 15.0, 14.0, 6.0, pit)
    for step in range(3):
        p.rect(5.0 + float(step) * 4.0, 9.0 + float(step) * 6.0, 4.0, 1.0, Color(0.62, 0.62, 0.66))
    for chunk in range(5):
        p.rect(7.0 + _hash(chunk + 91) * 24.0, 3.0, 3.0, 2.0 + float(chunk % 2), Color(0.45, 0.45, 0.5))
    p.rect(40.0, 3.0, 3.0, 38.0, STEEL_DARK)
    p.rect(21.0, 40.0, 22.0, 3.0, STEEL_DARK)
    var drop := 8.0 + (0.5 + 0.5 * sin(time_value * 0.9)) * 22.0 if working else 24.0
    p.rect(24.0, drop, 1.0, 40.0 - drop, FRAME)
    p.rect(22.0, drop - 3.0, 5.0, 3.0, STEEL)
    p.rect(22.0, drop - 5.0, 5.0, 2.0, Color(0.45, 0.45, 0.5))


static func _mine(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "stone", Color(0.32, 0.3, 0.34), CONCRETE_DARK, 101, width)
    for fleck in range(14):
        p.rect(2.0 + _hash(fleck + 101) * 42.0, 6.0 + _hash(fleck + 201) * 36.0, 2.0, 2.0, ORE if fleck % 3 != 0 else Color(0.7, 0.78, 0.86))
    p.rect(16.0, 3.0, 16.0, 26.0, Color(0.06, 0.05, 0.07))
    p.rect(14.0, 3.0, 3.0, 29.0, WOOD)
    p.rect(31.0, 3.0, 3.0, 29.0, WOOD)
    p.rect(13.0, 29.0, 22.0, 4.0, WOOD_DARK)
    p.rect(17.0, 3.0, 14.0, 1.0, STEEL)
    var cart := 17.0 + (fposmod(time_value * 0.25, 1.0) * 10.0 if working else 0.0)
    p.rect(cart, 4.0, 9.0, 6.0, STEEL_DARK)
    p.rect(cart + 1.0, 10.0, 7.0, 3.0, ORE)
    p.rect(cart + 1.0, 3.0, 2.0, 2.0, Color(0.1, 0.1, 0.12))
    p.rect(cart + 6.0, 3.0, 2.0, 2.0, Color(0.1, 0.1, 0.12))
    p.rect(36.0, 26.0, 3.0, 4.0, WARM_LIGHT)
    p.light(34.0, 24.0, 7.0, 8.0, Color(1.0, 0.8, 0.4, 0.55))


static func _sawmill(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "planks", Color(0.7, 0.55, 0.35), WOOD_DARK, 111, width)
    p.rect(1.0, 8.0, width - 2.0, 3.0, WOOD_DARK)
    p.rect(3.0, 11.0, 42.0, 5.0, WOOD)
    p.rect(3.0, 11.0, 4.0, 5.0, WOOD.lightened(0.3))
    p.rect(21.0, 17.0, 6.0, 7.0, STEEL_DARK)
    var spin := time_value * (4.0 if working else 0.0)
    p.poly(_octagon(24.0, 29.0, 9.0), STEEL)
    p.poly(_octagon(24.0, 29.0, 6.0), STEEL_DARK)
    for tooth in range(10):
        var a := spin + float(tooth) * TAU / 10.0
        p.rect(24.0 + cos(a) * 10.0 - 1.0, 29.0 + sin(a) * 10.0 - 1.0, 2.0, 2.0, STEEL.lightened(0.2))
    p.rect(23.0, 28.0, 2.0, 2.0, Color(0.12, 0.13, 0.17))
    if working:
        for index in range(4):
            var phase := fposmod(time_value * 1.6 + float(index) * 0.25, 1.0)
            p.rect(14.0 + float(index) * 6.0, 16.0 + phase * 2.0, 2.0, 1.0, Color(0.95, 0.85, 0.6, 1.0 - phase))
    p.rect(5.0, 30.0, 9.0, 10.0, Color(0.1, 0.14, 0.2))
    p.rect(6.0, 31.0, 7.0, 8.0, GLASS.lerp(GLASS_NIGHT, clampf(p.night * 1.2, 0.0, 1.0)))
    p.rect(35.0, 30.0, 9.0, 10.0, Color(0.1, 0.14, 0.2))
    p.rect(36.0, 31.0, 7.0, 8.0, GLASS.lerp(GLASS_NIGHT, clampf(p.night * 1.2, 0.0, 1.0)))


static func _smelter(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "bricks", BRICK, BRICK_DARK, 121, width)
    p.rect(14.0, 3.0, 20.0, 20.0, Color(0.1, 0.07, 0.07))
    p.poly([Vector2(14.0, 23.0), Vector2(34.0, 23.0), Vector2(30.0, 28.0), Vector2(18.0, 28.0)], Color(0.1, 0.07, 0.07))
    var flicker := 0.85 + 0.15 * sin(time_value * 9.0) if working else 0.3
    p.rect(17.0, 3.0, 14.0, 14.0, Color(1.0 * flicker, 0.5 * flicker, 0.12))
    p.rect(20.0, 6.0, 8.0, 8.0, Color(1.0, 0.8 * flicker, 0.3))
    p.light(14.0, 3.0, 20.0, 22.0, Color(1.0, 0.5, 0.15, 0.55 * flicker))
    p.rect(37.0, 3.0, 4.0, 42.0, STEEL_DARK)
    p.rect(37.0, 3.0, 1.0, 42.0, STEEL)
    p.rect(5.0, 31.0, 7.0, 7.0, Color(0.14, 0.1, 0.1))
    p.rect(6.0, 32.0, 5.0, 5.0, Color(1.0, 0.55, 0.2) if working else Color(0.3, 0.2, 0.16))
    if working:
        for index in range(3):
            var phase := fposmod(time_value * 0.5 + float(index) * 0.34, 1.0)
            var puff := 4.0 + phase * 6.0
            p.rect(38.5 - puff * 0.5 + sin(time_value + float(index) * 2.0) * 2.0, 48.0 + phase * 24.0, puff, puff, Color(SMOKE.r, SMOKE.g, SMOKE.b, 0.65 * (1.0 - phase)))


static func _workshop(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "stone", Color(0.58, 0.6, 0.64), TRIM, 131, width)
    p.rect(3.0, 3.0, 24.0, 9.0, WOOD)
    p.rect(2.0, 12.0, 26.0, 2.0, WOOD_DARK)
    p.rect(6.0, 14.0, 7.0, 3.0, STEEL)
    p.rect(8.0, 17.0, 2.0, 4.0, WOOD)
    p.rect(17.0, 14.0, 8.0, 2.0, STEEL_DARK)
    _gear(p, 34.0, 28.0, 8.0, time_value * (1.5 if working else 0.0), STEEL)
    _gear(p, 20.0, 34.0, 5.0, -time_value * (2.2 if working else 0.0), STEEL_DARK)
    p.rect(33.0, 3.0, 11.0, 5.0, STEEL_DARK)
    p.rect(31.0, 8.0, 15.0, 3.0, STEEL)
    p.rect(44.0, 9.0, 3.0, 2.0, STEEL)
    p.rect(5.0, 30.0, 9.0, 10.0, Color(0.1, 0.14, 0.2))
    p.rect(6.0, 31.0, 7.0, 8.0, GLASS.lerp(GLASS_NIGHT, clampf(p.night * 1.2, 0.0, 1.0)))
    if working and int(time_value * 4.0) % 3 == 0:
        p.rect(37.0, 11.0, 2.0, 2.0, Color(1.0, 0.9, 0.5))
        p.light(35.0, 9.0, 6.0, 6.0, Color(1.0, 0.8, 0.4, 0.6))


static func _clinic(p, state: Dictionary, width: float) -> void:
    var seed_value := int(state.get("seed", 0))
    _shell(p, "fine", Color(0.92, 0.94, 0.96), Color(0.75, 0.25, 0.25), 141, width)
    p.rect(22.0, 25.0, 4.0, 14.0, Color(1.0, 1.0, 1.0))
    p.rect(18.0, 30.0, 12.0, 4.0, Color(1.0, 1.0, 1.0))
    p.rect(23.0, 26.0, 2.0, 12.0, ALERT)
    p.rect(19.0, 31.0, 10.0, 2.0, ALERT)
    p.light(18.0, 25.0, 12.0, 14.0, Color(1.0, 0.3, 0.3, 0.3))
    _door(p, 19.0, 10.0, 15.0, Color(0.55, 0.75, 0.85))
    _window_row(p, 4.0, 17.0, 9.0, 6.0, 10.0, 3.0, seed_value, 0, state)
    _window_row(p, 31.0, width - 4.0, 9.0, 6.0, 10.0, 3.0, seed_value, 1, state)


static func _sanitation(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "fine", Color(0.45, 0.62, 0.6), Color(0.28, 0.42, 0.42), 151, width)
    for tank in range(2):
        var u := 3.0 + float(tank) * 28.0
        p.rect(u, 6.0, 15.0, 26.0, Color(0.3, 0.42, 0.48))
        p.rect(u + 1.0, 7.0, 13.0, 24.0, Color(0.16, 0.26, 0.28))
        var fill := 15.0 + (3.0 * sin(time_value * 1.2 + float(tank)) if working else 0.0)
        p.rect(u + 1.0, 7.0, 13.0, fill, Color(0.35, 0.7, 0.5, 0.9))
        p.rect(u, 18.0, 15.0, 1.0, STEEL)
        p.rect(u, 27.0, 15.0, 1.0, STEEL)
        if working:
            var phase := fposmod(time_value * 0.9 + float(tank) * 0.4, 1.0)
            p.rect(u + 4.0 + float(tank) * 3.0, 8.0 + phase * 12.0, 2.0, 2.0, Color(0.8, 1.0, 0.85, 1.0 - phase))
    p.rect(18.0, 20.0, 12.0, 3.0, STEEL_DARK)
    p.rect(21.0, 35.0, 6.0, 6.0, Color(0.4, 0.85, 0.5))
    p.rect(22.0, 36.0, 4.0, 1.0, Color(0.15, 0.3, 0.2))
    p.rect(22.0, 39.0, 4.0, 1.0, Color(0.15, 0.3, 0.2))
    p.rect(21.0, 3.0, 6.0, 9.0, Color(0.15, 0.2, 0.22))


static func _security(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    _shell(p, "stone", Color(0.28, 0.34, 0.5), Color(0.18, 0.22, 0.34), 161, width)
    p.poly([Vector2(17.0, 42.0), Vector2(31.0, 42.0), Vector2(31.0, 33.0), Vector2(24.0, 27.0), Vector2(17.0, 33.0)], Color(0.9, 0.75, 0.25))
    p.poly([Vector2(19.0, 40.0), Vector2(29.0, 40.0), Vector2(29.0, 34.0), Vector2(24.0, 29.0), Vector2(19.0, 34.0)], Color(0.15, 0.2, 0.38))
    p.rect(23.0, 33.0, 2.0, 5.0, Color(0.9, 0.75, 0.25))
    p.rect(21.0, 35.0, 6.0, 2.0, Color(0.9, 0.75, 0.25))
    _door(p, 19.0, 10.0, 15.0, Color(0.3, 0.34, 0.42))
    p.rect(3.0, 3.0, 3.0, 12.0, STEEL_DARK)
    _stripes(p, 3.0, 14.0, 13.0, 2.0, 3.0)
    p.rect(35.0, 10.0, 10.0, 10.0, Color(0.1, 0.14, 0.2))
    p.rect(36.0, 11.0, 8.0, 8.0, GLASS.lerp(GLASS_NIGHT, clampf(p.night * 1.2, 0.0, 1.0)))
    p.light(36.0, 11.0, 8.0, 8.0, WARM_LIGHT)
    if int(time_value * 1.5) % 2 == 0:
        p.rect(23.0, 43.0, 2.0, 2.0, Color(0.3, 0.55, 1.0))
        p.light(21.0, 41.0, 6.0, 6.0, Color(0.3, 0.55, 1.0, 0.6))


static func _wind_turbine(p, state: Dictionary, width: float) -> void:
    var working := _working(state)
    var time_value := float(state.get("time", 0.0))
    _shell(p, "stone", Color(0.24, 0.3, 0.4), STEEL_DARK, 211, width)
    # Cutaway window onto the sky with a spinning rotor inside the block.
    p.rect(4.0, 12.0, width - 8.0, 30.0, FRAME)
    var sky: Color = Color(0.5, 0.74, 0.95).lerp(Color(0.07, 0.1, 0.22), clampf(p.night * 1.1, 0.0, 1.0))
    p.rect(5.0, 13.0, width - 10.0, 28.0, sky)
    p.rect(5.0, 13.0, width - 10.0, 4.0, Color(0.3, 0.55, 0.3))
    p.rect(23.0, 17.0, 2.0, 11.0, Color(0.92, 0.94, 0.97))
    var hub_u := 24.0
    var hub_v := 29.0
    var spin := time_value * (2.4 if working else 0.0)
    for blade in range(3):
        var a := spin + float(blade) * TAU / 3.0
        p.line(Vector2(hub_u, hub_v), Vector2(hub_u + cos(a) * 11.0, hub_v + sin(a) * 11.0), 2.0, Color(0.95, 0.96, 0.98))
    p.rect(hub_u - 1.5, hub_v - 1.5, 3.0, 3.0, ALERT if not working else STEEL)
    p.rect(8.0, 4.0, 14.0, 6.0, FRAME)
    p.rect(9.0, 5.0, 12.0, 4.0, Color(0.16, 0.2, 0.28))
    var led: Color = GOOD if working else ALERT
    p.rect(width - 8.0, 5.0, 3.0, 3.0, led)
    p.light(width - 9.0, 4.0, 5.0, 5.0, Color(led.r, led.g, led.b, 0.7))


static func _fire_station(p, state: Dictionary, width: float) -> void:
    var working := _working(state)
    var time_value := float(state.get("time", 0.0))
    _shell(p, "bricks", Color(0.7, 0.3, 0.26), BRICK_DARK, 223, width)
    # Engine bay: roll-up door with a hazard stripe above it.
    p.rect(8.0, 3.0, 32.0, 22.0, FRAME)
    p.rect(9.0, 4.0, 30.0, 20.0, Color(0.55, 0.58, 0.64))
    for slat in range(6):
        p.rect(9.0, 6.0 + float(slat) * 3.0, 30.0, 1.0, Color(0.38, 0.41, 0.48))
    _stripes(p, 8.0, 26.0, 32.0, 2.0, 3.0)
    # Hose reel, ladder rungs and a siren on the upper floor.
    p.rect(5.0, 31.0, 12.0, 10.0, FRAME)
    p.rect(6.0, 32.0, 10.0, 8.0, Color(0.18, 0.22, 0.3))
    for rung in range(4):
        p.rect(7.0 + float(rung) * 2.5, 32.0, 1.0, 8.0, STEEL)
    p.rect(31.0, 31.0, 12.0, 10.0, FRAME)
    p.rect(32.0, 32.0, 10.0, 8.0, GLASS.lerp(GLASS_NIGHT, clampf(p.night * 1.2, 0.0, 1.0)))
    p.light(32.0, 32.0, 10.0, 8.0, WARM_LIGHT)
    var flash := working and int(time_value * 2.0) % 2 == 0
    p.rect(22.0, 33.0, 4.0, 4.0, ALERT if flash else ALERT.darkened(0.5))
    if flash:
        p.light(19.0, 30.0, 10.0, 10.0, Color(ALERT.r, ALERT.g, ALERT.b, 0.6))


static func _shield_generator(p, state: Dictionary, width: float) -> void:
    var on := _powered(state)
    var time_value := float(state.get("time", 0.0))
    _shell(p, "stone", Color(0.2, 0.26, 0.36), STEEL_DARK, 233, width)
    var glow: Color = Color(0.4, 0.88, 1.0) if on else Color(0.27, 0.32, 0.4)
    # Side capacitor banks whose charge bars follow the power state.
    for bank in range(2):
        var left := 4.0 if bank == 0 else width - 14.0
        p.rect(left, 6.0, 10.0, 17.0, FRAME)
        p.rect(left + 1.0, 7.0, 8.0, 15.0, Color(0.08, 0.11, 0.18))
        for bar in range(3):
            var level := 0.55 + 0.45 * sin(time_value * 2.0 + float(bar) + float(bank)) if on else 0.0
            p.rect(left + 2.0, 9.0 + float(bar) * 4.5, 6.0 * clampf(level, 0.1 if on else 0.0, 1.0), 2.5, glow)
    # Emitter pylon with coil rings and a floating crystal.
    p.rect(21.0, 6.0, 6.0, 28.0, FRAME)
    p.rect(22.0, 7.0, 4.0, 26.0, Color(0.08, 0.11, 0.2))
    for ring in range(4):
        var y := 9.0 + float(ring) * 6.5
        var pulse := 0.5 + 0.5 * sin(time_value * 3.2 - float(ring) * 0.9) if on else 0.0
        p.rect(17.0, y, 14.0, 3.0, STEEL)
        p.rect(18.0, y + 1.0, 12.0, 1.0, glow.lerp(Color(1.0, 1.0, 1.0), pulse * 0.6))
    var lift := floorf(sin(time_value * 2.0) * 1.0) if on else 0.0
    p.poly([Vector2(24.0, 43.0 + lift), Vector2(28.0, 38.5 + lift), Vector2(24.0, 34.0 + lift), Vector2(20.0, 38.5 + lift)], glow)
    p.poly([Vector2(24.0, 43.0 + lift), Vector2(26.0, 38.5 + lift), Vector2(24.0, 34.0 + lift)], glow.lightened(0.35))
    if on:
        p.light(18.0, 33.0, 12.0, 11.0, Color(glow.r, glow.g, glow.b, 0.7))
        if int(time_value * 7.0) % 3 == 0:
            p.line(Vector2(20.0, 38.0), Vector2(13.0, 21.0), 1.0, Color(0.85, 0.97, 1.0, 0.85))
            p.line(Vector2(28.0, 38.0), Vector2(35.0, 21.0), 1.0, Color(0.85, 0.97, 1.0, 0.85))
    var led: Color = GOOD if on else ALERT
    p.rect(width - 8.0, 3.0, 3.0, 3.0, led)
    p.light(width - 9.0, 2.0, 5.0, 5.0, Color(led.r, led.g, led.b, 0.7))


static func _observatory(p, state: Dictionary, width: float) -> void:
    var working := _working(state)
    var time_value := float(state.get("time", 0.0))
    _shell(p, "stone", Color(0.56, 0.62, 0.72), STEEL_DARK, 241, width)
    # Star-chart monitor and entrance on the lower floor.
    p.rect(5.0, 7.0, 18.0, 13.0, FRAME)
    p.rect(6.0, 8.0, 16.0, 11.0, Color(0.05, 0.08, 0.2))
    for star in range(7):
        var twinkle := 0.5 + 0.5 * sin(time_value * 2.0 + float(star) * 1.7)
        p.rect(7.0 + _hash(star + 40) * 13.0, 9.0 + _hash(star + 60) * 8.0, 1.0, 1.0, Color(1.0, 1.0, 0.9, 0.4 + 0.6 * twinkle))
    p.light(6.0, 8.0, 16.0, 11.0, Color(0.5, 0.65, 1.0, 0.2))
    _door(p, 31.0, 10.0, 14.0, Color(0.55, 0.75, 0.85))
    # Rotating dome with a slit and a swinging telescope.
    var dome: Array = []
    for step in range(13):
        var angle := PI * float(step) / 12.0
        dome.append(Vector2(24.0 + cos(angle) * 15.0, 29.0 + sin(angle) * 15.0))
    p.rect(8.0, 26.0, 32.0, 3.0, TRIM)
    p.poly(dome, Color(0.84, 0.88, 0.94))
    p.poly([Vector2(24.0 + 15.0 * cos(0.55), 29.0 + 15.0 * sin(0.55)), Vector2(24.0 + 15.0 * cos(0.0), 29.0), Vector2(24.0, 29.0), Vector2(24.0, 44.0)], Color(0.0, 0.0, 0.0, 0.1))
    p.rect(22.0, 29.0, 4.0, 15.0, Color(0.05, 0.08, 0.18))
    var aim := 1.57 + (sin(time_value * 0.5) * 0.3 if working else 0.0)
    p.line(Vector2(24.0, 30.0), Vector2(24.0 + cos(aim) * 11.0, 30.0 + sin(aim) * 11.0), 3.0, STEEL)
    p.rect(24.0 + cos(aim) * 11.0 - 1.5, 30.0 + sin(aim) * 11.0 - 1.5, 3.0, 3.0, Color(0.6, 0.85, 1.0))
    if working:
        p.light(22.0, 30.0, 4.0, 12.0, Color(0.5, 0.75, 1.0, 0.45))


static func _teleporter(p, state: Dictionary, width: float) -> void:
    var on := _powered(state)
    var time_value := float(state.get("time", 0.0))
    _shell(p, "stone", Color(0.23, 0.2, 0.36), Color(0.4, 0.34, 0.6), 251, width)
    p.rect(6.0, 6.0, 36.0, 36.0, FRAME)
    p.rect(7.0, 7.0, 34.0, 34.0, Color(0.07, 0.06, 0.15))
    var glow: Color = Color(0.78, 0.5, 1.0) if on else Color(0.3, 0.3, 0.38)
    # Pylons on both sides with beacon tips.
    for side in range(2):
        var left := 8.0 if side == 0 else 36.0
        p.rect(left, 8.0, 4.0, 30.0, STEEL_DARK)
        p.rect(left + 1.0, 36.0, 2.0, 3.0, glow)
    # Pad: a flat ring seen from the side.
    p.rect(11.0, 8.0, 26.0, 3.0, STEEL)
    var ring: Array = []
    var inner: Array = []
    for step in range(20):
        var angle := TAU * float(step) / 20.0
        ring.append(Vector2(24.0 + cos(angle) * 12.0, 13.0 + sin(angle) * 3.0))
        inner.append(Vector2(24.0 + cos(angle) * 8.0, 13.0 + sin(angle) * 2.0))
    p.poly(ring, glow.darkened(0.2))
    p.poly(inner, glow.lightened(0.15) if on else glow)
    if on:
        var pulse := 0.5 + 0.5 * sin(time_value * 3.0)
        p.rect(16.0, 13.0, 16.0, 26.0, Color(glow.r, glow.g, glow.b, 0.16 + 0.1 * pulse))
        for mote in range(6):
            var phase := fposmod(time_value * 0.8 + float(mote) * 0.17, 1.0)
            p.rect(17.0 + _hash(mote + 70) * 13.0, 14.0 + phase * 24.0, 2.0, 2.0, Color(1.0, 0.9, 1.0, 1.0 - phase))
        p.light(14.0, 12.0, 20.0, 26.0, Color(glow.r, glow.g, glow.b, 0.5))


static func _shuttle_bay(p, state: Dictionary, width: float) -> void:
    var flying := _working(state) and _powered(state)
    var time_value := float(state.get("time", 0.0))
    _shell(p, "stone", Color(0.42, 0.47, 0.57), STEEL_DARK, 261, width)
    # Open hangar with a shuttle that hovers while the bay is crewed and powered.
    p.rect(4.0, 5.0, 40.0, 26.0, FRAME)
    p.rect(5.0, 6.0, 38.0, 24.0, Color(0.1, 0.13, 0.2))
    p.rect(5.0, 6.0, 38.0, 2.0, Color(0.28, 0.32, 0.4))
    var bob := floorf(sin(time_value * 2.4) * 1.0) if flying else 0.0
    var base := 9.0 + bob
    p.poly([Vector2(37.0, base + 5.0), Vector2(31.0, base + 9.0), Vector2(14.0, base + 9.0), Vector2(10.0, base + 5.0), Vector2(14.0, base + 1.0), Vector2(31.0, base + 1.0)], Color(0.9, 0.92, 0.96))
    p.rect(14.0, base + 1.0, 17.0, 2.0, Color(0.7, 0.74, 0.82))
    p.rect(30.0, base + 4.0, 5.0, 3.0, GLASS)
    p.poly([Vector2(14.0, base + 8.0), Vector2(8.0, base + 15.0), Vector2(20.0, base + 9.0)], ALERT)
    if flying:
        var flame := 2.0 + floorf(_hash(int(time_value * 12.0)) * 3.0)
        p.rect(10.0 - flame, base + 4.0, flame, 2.0, Color(1.0, 0.7, 0.25))
        p.light(5.0, base + 2.0, 6.0, 5.0, Color(1.0, 0.6, 0.2, 0.55))
    _stripes(p, 4.0, 32.0, 40.0, 2.0, 3.0)
    var beacon := flying and int(time_value * 2.0) % 2 == 0
    p.rect(21.0, 36.0, 6.0, 5.0, FRAME)
    p.rect(22.0, 37.0, 4.0, 3.0, ALERT if beacon else ALERT.darkened(0.55))
    if beacon:
        p.light(19.0, 35.0, 10.0, 8.0, Color(ALERT.r, ALERT.g, ALERT.b, 0.6))


static func _school(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    _shell(p, "bricks", Color(0.72, 0.4, 0.3), BRICK_DARK, 171, width)
    p.rect(3.0, 14.0, 14.0, 14.0, FRAME)
    p.rect(4.0, 15.0, 12.0, 12.0, Color(0.15, 0.35, 0.28))
    p.rect(6.0, 24.0, 6.0, 1.0, Color(0.95, 0.95, 0.9))
    p.rect(6.0, 20.0, 8.0, 1.0, Color(0.95, 0.95, 0.9))
    p.rect(31.0, 14.0, 14.0, 14.0, FRAME)
    p.rect(32.0, 15.0, 12.0, 12.0, GLASS.lerp(GLASS_NIGHT, clampf(p.night * 1.2, 0.0, 1.0)))
    p.rect(37.0, 15.0, 1.0, 12.0, FRAME)
    p.light(32.0, 15.0, 12.0, 12.0, WARM_LIGHT)
    _door(p, 19.0, 10.0, 15.0)
    p.rect(21.0, 33.0, 6.0, 9.0, FRAME)
    p.rect(22.0, 34.0, 4.0, 7.0, Color(0.9, 0.7, 0.25))
    p.rect(23.0, 33.0, 2.0, 2.0, Color(0.9, 0.7, 0.25))
    _flag(p, 40.0, 32.0, Color(0.3, 0.6, 0.9), time_value)


static func _park(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    p.rect(0.0, 0.0, width, 48.0, Color(0.3, 0.55, 0.3, 0.3))
    p.rect(0.0, 0.0, width, 5.0, Color(0.28, 0.58, 0.28))
    p.rect(0.0, 4.0, width, 1.0, Color(0.4, 0.72, 0.38))
    for post in range(9):
        p.rect(1.0 + float(post) * 6.0, 5.0, 2.0, 12.0, WOOD)
    p.rect(0.0, 14.0, width, 2.0, WOOD_DARK)
    p.rect(0.0, 9.0, width, 2.0, WOOD_DARK)
    _tree(p, 5.0, 5.0, 2.0)
    _tree(p, 34.0, 5.0, 1.8)
    p.rect(17.0, 5.0, 2.0, 4.0, WOOD_DARK)
    p.rect(27.0, 5.0, 2.0, 4.0, WOOD_DARK)
    p.rect(16.0, 9.0, 14.0, 2.0, WOOD)
    p.rect(16.0, 12.0, 14.0, 2.0, WOOD)
    p.rect(20.0, 2.0, 12.0, 3.0, Color(0.3, 0.6, 0.9, 0.9))
    for flower in range(7):
        var color := ALERT if flower % 2 == 0 else Color(1.0, 0.85, 0.3)
        p.rect(3.0 + _hash(flower + 5) * 40.0, 1.0 + float(flower % 2), 2.0, 2.0, color)
    var fly := fposmod(time_value * 0.2, 1.0)
    p.rect(4.0 + fly * 40.0, 26.0 + sin(time_value * 3.0) * 4.0, 2.0, 2.0, Color(1.0, 0.8, 0.9))


static func _community(p, state: Dictionary, width: float) -> void:
    var seed_value := int(state.get("seed", 0))
    _shell(p, "bricks", Color(0.78, 0.58, 0.36), Color(0.5, 0.32, 0.2), 181, width)
    p.rect(13.0, 20.0, 22.0, 17.0, FRAME)
    p.poly([Vector2(13.0, 37.0), Vector2(35.0, 37.0), Vector2(30.0, 42.0), Vector2(18.0, 42.0)], FRAME)
    p.rect(14.0, 21.0, 20.0, 16.0, Color(1.0, 0.82, 0.5))
    p.poly([Vector2(14.0, 37.0), Vector2(34.0, 37.0), Vector2(29.0, 41.0), Vector2(19.0, 41.0)], Color(1.0, 0.82, 0.5))
    for figure in range(3):
        p.rect(17.0 + float(figure) * 6.0, 21.0, 3.0, 6.0, Color(0.35, 0.22, 0.2))
        p.rect(17.0 + float(figure) * 6.0, 27.0, 3.0, 2.0, Color(0.9, 0.7, 0.55))
    p.light(14.0, 21.0, 20.0, 18.0, WARM_LIGHT)
    _door(p, 19.0, 10.0, 15.0)
    _window_row(p, 4.0, 17.0, 9.0, 6.0, 9.0, 3.0, seed_value, 0, state)
    _window_row(p, 31.0, width - 4.0, 9.0, 6.0, 9.0, 3.0, seed_value, 1, state)
    var banners: Array = [Color(0.85, 0.3, 0.28), Color(0.95, 0.75, 0.25), Color(0.3, 0.55, 0.85)]
    for index in range(3):
        p.rect(3.0 + float(index) * 4.0, 30.0, 3.0, 11.0 - float(index), banners[index])
        p.rect(36.0 + float(index) * 4.0, 30.0, 3.0, 9.0 + float(index), banners[2 - index])


static func _research(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "stone", Color(0.62, 0.7, 0.78), STEEL_DARK, 191, width)
    p.rect(5.0, 19.0, 38.0, 24.0, FRAME)
    p.rect(6.0, 20.0, 36.0, 22.0, Color(0.16, 0.2, 0.3).lerp(GLASS, 0.15))
    p.rect(8.0, 24.0, 14.0, 12.0, Color(0.05, 0.1, 0.12))
    for point in range(7):
        var y := 27.0 + sin(time_value * (2.0 if working else 0.0) + float(point)) * 3.0 + float(point % 2) * 1.5
        p.rect(9.0 + float(point) * 2.0, y, 2.0, 2.0, Color(0.4, 1.0, 0.6))
    var flasks: Array = [Color(0.9, 0.35, 0.35), Color(0.4, 0.85, 0.5), Color(0.4, 0.6, 0.95)]
    for index in range(3):
        var u := 26.0 + float(index) * 5.0
        p.rect(u + 1.0, 33.0, 2.0, 4.0, Color(0.85, 0.95, 0.95))
        p.poly([Vector2(u - 1.0, 24.0), Vector2(u + 5.0, 24.0), Vector2(u + 3.0, 30.0), Vector2(u + 1.0, 30.0)], flasks[index])
        p.rect(u + 1.0, 30.0, 2.0, 3.0, Color(0.85, 0.95, 0.95, 0.7))
        if working:
            var phase := fposmod(time_value * 0.9 + float(index) * 0.3, 1.0)
            p.rect(u + 1.0, 25.0 + phase * 4.0, 1.0, 1.0, Color(1.0, 1.0, 1.0, 1.0 - phase))
    p.light(6.0, 20.0, 36.0, 22.0, Color(0.5, 0.85, 1.0, 0.22))
    p.rect(3.0, 3.0, 12.0, 7.0, WOOD)
    p.rect(35.0, 3.0, 10.0, 13.0, STEEL_DARK)
    for led in range(3):
        var on := int(time_value * 3.0 + float(led)) % 2 == 0
        p.rect(37.0, 5.0 + float(led) * 4.0, 2.0, 2.0, GOOD if on else Color(0.1, 0.3, 0.15))
    _door(p, 19.0, 10.0, 14.0, Color(0.55, 0.75, 0.85))


static func _market(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    _shell(p, "planks", Color(0.5, 0.38, 0.26), WOOD_DARK, 201, width)
    p.rect(3.0, 3.0, 42.0, 10.0, WOOD)
    p.rect(2.0, 13.0, 44.0, 2.0, WOOD_DARK)
    var fruits: Array = [ALERT, Color(1.0, 0.75, 0.2), Color(0.45, 0.8, 0.35), ALERT]
    for crate in range(4):
        var u := 4.0 + float(crate) * 10.0
        p.rect(u, 15.0, 8.0, 4.0, WOOD_DARK)
        for fruit in range(3):
            p.rect(u + 1.0 + float(fruit) * 2.5, 19.0, 2.0, 2.0, fruits[(crate + fruit) % 4])
    for index in range(12):
        p.rect(float(index) * 4.0, 32.0, 4.0, 10.0, ALERT if index % 2 == 0 else Color(0.95, 0.95, 0.92))
        var drop := 3.0 + float(int(_hash(index + 3) * 2.0))
        p.rect(float(index) * 4.0, 32.0 - drop, 4.0, drop, ALERT.darkened(0.2) if index % 2 == 0 else Color(0.8, 0.8, 0.78))
    p.rect(2.0, 3.0, 2.0, 30.0, WOOD)
    p.rect(44.0, 3.0, 2.0, 30.0, WOOD)
    var swing := floorf(sin(time_value * 1.6) * 1.0)
    p.rect(21.0, 22.0 + swing, 6.0, 6.0, Color(0.95, 0.78, 0.25))
    p.rect(23.0, 24.0 + swing, 2.0, 2.0, Color(0.7, 0.5, 0.15))
    p.rect(23.5, 28.0, 1.0, 4.0, FRAME)


static func _medicine(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := _working(state)
    _shell(p, "fine", Color(0.82, 0.9, 0.86), Color(0.3, 0.55, 0.5), 211, width)
    p.rect(22.0, 32.0, 4.0, 6.0, Color(0.85, 0.95, 0.95))
    p.rect(20.0, 38.0, 8.0, 2.0, Color(0.85, 0.95, 0.95))
    p.poly([Vector2(13.0, 17.0), Vector2(35.0, 17.0), Vector2(28.0, 32.0), Vector2(20.0, 32.0)], Color(0.4, 0.85, 0.6, 0.95))
    p.poly([Vector2(15.0, 19.0), Vector2(19.0, 19.0), Vector2(22.0, 30.0), Vector2(21.0, 30.0)], Color(0.8, 1.0, 0.9, 0.5))
    if working:
        for index in range(4):
            var phase := fposmod(time_value * 0.8 + float(index) * 0.25, 1.0)
            p.rect(18.0 + float(index) * 4.0, 19.0 + phase * 12.0, 2.0, 2.0, Color(0.7, 1.0, 0.82, 1.0 - phase))
    p.light(12.0, 16.0, 24.0, 16.0, Color(0.4, 1.0, 0.65, 0.3))
    p.rect(4.0, 30.0, 9.0, 4.0, ALERT)
    p.rect(4.0, 34.0, 9.0, 4.0, Color(0.95, 0.95, 0.95))
    p.rect(36.0, 30.0, 9.0, 4.0, Color(0.95, 0.95, 0.95))
    p.rect(36.0, 34.0, 9.0, 4.0, Color(0.3, 0.7, 0.95))
    _door(p, 19.0, 10.0, 13.0, Color(0.4, 0.7, 0.6))
    _window_row(p, 4.0, 17.0, 8.0, 5.0, 8.0, 3.0, int(state.get("seed", 0)), 0, state)
    _window_row(p, 31.0, width - 4.0, 8.0, 5.0, 8.0, 3.0, int(state.get("seed", 0)), 1, state)


static func _civic(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    _shell(p, "fine", Color(0.78, 0.74, 0.66), Color(0.7, 0.68, 0.66), 221, width)
    p.rect(8.0, 3.0, 32.0, 2.0, Color(0.78, 0.78, 0.8))
    for column in [3.0, 14.0, 31.0, 42.0]:
        p.rect(column, 5.0, 4.0, 38.0, Color(0.98, 0.96, 0.92))
        p.rect(column + 3.0, 5.0, 1.0, 38.0, Color(0.78, 0.76, 0.72))
    p.rect(20.0, 5.0, 8.0, 17.0, Color(0.3, 0.3, 0.42))
    p.rect(19.0, 22.0, 10.0, 2.0, Color(0.7, 0.68, 0.66))
    p.rect(19.0, 28.0, 10.0, 10.0, Color(0.98, 0.96, 0.92))
    p.rect(18.0, 27.0, 12.0, 1.0, Color(0.7, 0.68, 0.66))
    p.rect(18.0, 38.0, 12.0, 1.0, Color(0.7, 0.68, 0.66))
    var hour := time_value * 0.1
    p.line(Vector2(24.0, 33.0), Vector2(24.0 + sin(hour * TAU) * 3.0, 33.0 + cos(hour * TAU) * 3.0), 1.0, Color(0.1, 0.1, 0.14))
    p.line(Vector2(24.0, 33.0), Vector2(24.0 + sin(hour * TAU * 12.0) * 4.0, 33.0 + cos(hour * TAU * 12.0) * 4.0), 1.0, Color(0.1, 0.1, 0.14))
    p.rect(5.0, 40.0, 38.0, 3.0, Color(0.9, 0.7, 0.25))
    p.rect(5.0, 42.0, 38.0, 1.0, Color(0.7, 0.5, 0.15))


static func _shaft(p, state: Dictionary, width: float) -> void:
    var time_value := float(state.get("time", 0.0))
    var working := bool(state.get("open", true))
    _shell(p, "stone", CONCRETE, CONCRETE_DARK, 231, width)
    p.rect(11.0, 3.0, 26.0, 31.0, Color(0.07, 0.07, 0.09))
    p.rect(13.0, 3.0, 2.0, 29.0, STEEL_DARK)
    p.rect(33.0, 3.0, 2.0, 29.0, STEEL_DARK)
    p.rect(10.0, 32.0, 28.0, 3.0, STEEL_DARK)
    var cage := 4.0 + (0.5 + 0.5 * sin(time_value * 0.9)) * 14.0 if working else 4.0
    p.rect(23.5, cage + 12.0, 1.0, 32.0 - cage - 12.0, FRAME)
    p.rect(16.0, cage, 16.0, 12.0, Color(0.9, 0.7, 0.25))
    p.rect(17.0, cage + 1.0, 14.0, 9.0, Color(0.1, 0.1, 0.12))
    p.rect(17.0, cage + 10.0, 14.0, 1.0, Color(0.9, 0.7, 0.25))
    _stripes(p, 3.0, 3.0, 42.0, 2.0, 3.0)
    p.rect(22.0, 38.0, 4.0, 4.0, GOOD if working else ALERT)
    p.light(20.0, 36.0, 8.0, 8.0, Color(1.0, 0.8, 0.3, 0.55))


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
    var top := float(state.get("height", height_of(building_type))) - 7.0
    for index in range(level):
        p.rect(width - 8.0 - float(index) * 5.0, top, 3.0, 3.0, Color(1.0, 0.85, 0.3))
        p.rect(width - 7.0 - float(index) * 5.0, top - 1.0, 1.0, 1.0, Color(1.0, 0.95, 0.7))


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
