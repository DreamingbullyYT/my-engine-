extends Control

## Side-on city view on the authoritative radial surface (D-016, D-025).
##
## The camera is pivoted around the world core: the surface point under the
## camera is always level on screen and every building/citizen is rotated by its
## angular offset from that point, so the horizon stays straight wherever the
## player pans. Presentation only: it reads colony read-models and emits intent
## signals; it never builds, moves or mutates anything.

signal building_selected(building_id: String)
signal citizen_selected(citizen_id: String)
signal empty_tapped
signal placement_confirmed(angle: float, building_type: String, elevation: int)
signal placement_changed(valid: bool)
signal dig_cell_tapped(sector: int, depth: int)
signal presentation_context_changed(context: int)

enum PresentationContext { CITY_LOCAL, SPACE_CONTEXT }

const World = preload("res://world/home_world_definition.gd")
const Placement = preload("res://colony/placement.gd")
const PainterScript = preload("res://rendering/city/pixel_painter.gd")
const BuildingArt = preload("res://rendering/city/building_art.gd")
const Scenery = preload("res://rendering/city/city_scenery.gd")
const WalkersScript = preload("res://rendering/city/citizen_walkers.gd")

const CONTEXT_CITY := 0
const TAP_SLOP := 14.0
const TAP_MAX_MS := 700
const ZOOM_MIN := 1.3
const ZOOM_MAX := 4.6
const ZOOM_START := 3.0
const GROUND_FRACTION := 0.64
const GROUND_FRACTION_DIG := 0.34
const PAN_LIMIT_ARC := (World.MAX_CITY_HALF_WIDTH_TILES + 24.0) * World.TILE_ARC_LENGTH
const DAY_SECONDS := 75.0
## The sim day begins at sunrise; the scenery clock starts at midnight.
const DAWN_OFFSET := 0.25
const REDRAW_INTERVAL := 1.0 / 30.0

var _buildings: Array[Dictionary] = []
var _building_index: Dictionary = {}
var _citizens: Array[Dictionary] = []
var _catalog: Dictionary = {}
var _underground_cells: Array[Dictionary] = []
var _clock := 0.25
var _time := 0.0
var _camera_arc := 0.0
var _zoom := ZOOM_START
var _inset_top := 0.0
var _inset_bottom := 0.0
var _placement_type := ""
var _ghost_angle := NAN
var _ghost_elevation := 0
var _dig_mode := false
var _dig_frontier: Dictionary = {}
var _dig_deepest := 0
var _dig_cursor := Vector2i(0, 0)
var _dig_cursor_kind := "dig"
var _dig_scroll := 0.0
var _draw_order: Array[int] = []
var _placement_validator := Callable()
var _selected_building := ""
var _selected_citizen := ""
var _presentation_context := CONTEXT_CITY
var _touch_points: Dictionary = {}
var _press_position := Vector2.ZERO
var _press_started_ms := 0
var _press_active := false
var _press_moved := false
var _last_pinch_distance := 0.0
var _mouse_pan := false
var _redraw_time := 0.0
var _frames_drawn := 0
var _reduced_motion := false
var _last_draw_ms := 0.0
var _painter = PainterScript.new()
var _walkers = WalkersScript.new()
var _intervals: Array = []


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    clip_contents = true
    set_process(true)
    queue_redraw()


# ------------------------------------------------------------------ read models

func set_world(buildings: Array, citizens: Array, catalog: Dictionary, day_fraction: float, underground_cells: Array = []) -> void:
    _buildings.clear()
    _building_index.clear()
    _intervals.clear()
    for building in buildings:
        if building is Dictionary:
            _building_index[String(building.get("id", ""))] = _buildings.size()
            _buildings.append(building.duplicate())
            var tile := World.angle_to_tile(float(building.get("angle", World.CITY_CENTER_ANGLE)))
            var half := float(building.get("width_tiles", 2.0)) * 0.5
            _intervals.append(Vector2(tile - half, tile + half))
    _draw_order.clear()
    for index in range(_buildings.size()):
        _draw_order.append(index)
    _draw_order.sort_custom(func(a: int, b: int) -> bool:
        return int(_buildings[a].get("elevation_tiles", 0)) < int(_buildings[b].get("elevation_tiles", 0)))
    _citizens.clear()
    for citizen in citizens:
        if citizen is Dictionary:
            _citizens.append(citizen.duplicate())
    _catalog = catalog
    _underground_cells.clear()
    for cell in underground_cells:
        if cell is Dictionary:
            _underground_cells.append(cell)
    var target_clock := fposmod(day_fraction + DAWN_OFFSET, 1.0)
    var difference := fposmod(target_clock - _clock + 0.5, 1.0) - 0.5
    if absf(difference) > 0.06:
        _clock = target_clock
    _walkers.sync_citizens(_citizens, _buildings)
    if not _placement_type.is_empty() and not is_nan(_ghost_angle):
        placement_changed.emit(is_ghost_valid())
    queue_redraw()


func set_selection(building_id: String = "", citizen_id: String = "") -> void:
    _selected_building = building_id
    _selected_citizen = citizen_id
    queue_redraw()


## The HUD tells the view how much of the screen its panels cover so the ground
## line sits in the visible band between them.
func set_ui_insets(top: float, bottom: float) -> void:
    _inset_top = maxf(0.0, top)
    _inset_bottom = maxf(0.0, bottom)
    queue_redraw()


## Optional rule check supplied by the colony: Callable(building_type, angle) -> bool.
func set_placement_validator(validator: Callable) -> void:
    _placement_validator = validator
    if is_placing():
        placement_changed.emit(is_ghost_valid())


# ------------------------------------------------------------------ placement

func begin_placement(building_type: String) -> void:
    _placement_type = building_type
    _selected_building = ""
    _selected_citizen = ""
    _ghost_angle = _find_valid_spot(building_type)
    _ghost_elevation = 0
    placement_changed.emit(is_ghost_valid())
    queue_redraw()


func cancel_placement() -> void:
    _placement_type = ""
    _ghost_angle = NAN
    _ghost_elevation = 0
    queue_redraw()


func end_placement() -> void:
    cancel_placement()


func is_placing() -> bool:
    return not _placement_type.is_empty()


func get_placement_type() -> String:
    return _placement_type


func get_ghost_angle() -> float:
    return _ghost_angle


func get_ghost_elevation() -> int:
    return _ghost_elevation


func is_ghost_valid() -> bool:
    if _placement_type.is_empty() or is_nan(_ghost_angle):
        return false
    var definition: Dictionary = _catalog.get(_placement_type, {})
    if definition.is_empty():
        return false
    if _placement_validator.is_valid():
        return bool(_placement_validator.call(_placement_type, _ghost_angle, _ghost_elevation))
    return Placement.can_place(_ghost_angle, float(definition.get("width_tiles", 2.0)), float(definition.get("height_tiles", 1)), float(_ghost_elevation), _buildings)


## Confirms the ghost where it stands. Used by the Build button and by a tap on the ghost.
func confirm_placement() -> bool:
    if not is_placing() or is_nan(_ghost_angle):
        return false
    placement_confirmed.emit(_ghost_angle, _placement_type, _ghost_elevation)
    return true


## Moves the ghost to the nearest valid spot next to where it last was, so a
## player can lay a row of paths with repeated taps on Build.
func repeat_placement() -> void:
    if _placement_type.is_empty():
        return
    var tile := World.angle_to_tile(_ghost_angle) if not is_nan(_ghost_angle) else _camera_arc / World.TILE_ARC_LENGTH
    _ghost_angle = _find_valid_spot(_placement_type, tile)
    _ghost_elevation = 0
    placement_changed.emit(is_ghost_valid())
    queue_redraw()


func _find_valid_spot(building_type: String, from_tile: float = NAN) -> float:
    var definition: Dictionary = _catalog.get(building_type, {})
    var width := float(definition.get("width_tiles", 2.0))
    var height := float(definition.get("height_tiles", 1))
    var center_tile := _camera_arc / World.TILE_ARC_LENGTH if is_nan(from_tile) else from_tile
    var fallback := Placement.snap_angle_at(World.tile_to_angle(center_tile), width, height, 0.0, _buildings)
    for step in range(0, 640):
        var offset := float(step) * 0.5
        for sign_value in [1.0, -1.0]:
            if step == 0 and sign_value < 0.0:
                continue
            var angle := Placement.snap_angle_at(World.tile_to_angle(center_tile + offset * sign_value), width, height, 0.0, _buildings)
            if _spot_is_valid(building_type, angle, width):
                return angle
    return fallback


func _spot_is_valid(building_type: String, angle: float, width: float) -> bool:
    if _placement_validator.is_valid():
        return bool(_placement_validator.call(building_type, angle, 0))
    var definition: Dictionary = _catalog.get(building_type, {})
    return Placement.can_place(angle, width, float(definition.get("height_tiles", 1)), 0.0, _buildings)


# ------------------------------------------------------------------ dig tool

## Dig tool: the ground opens up (more room below the surface), the cells that can be dug are
## outlined, and a cursor marks the cell the player picked. The view never digs by itself; it
## only reports taps.
func begin_dig() -> void:
    _dig_mode = true
    _dig_scroll = 0.0
    _dig_cursor = Vector2i(0, 0)
    _placement_type = ""
    _ghost_angle = NAN
    _selected_building = ""
    _selected_citizen = ""
    _zoom = minf(_zoom, 2.6)
    queue_redraw()


func end_dig() -> void:
    _dig_mode = false
    _dig_scroll = 0.0
    _dig_cursor = Vector2i(0, 0)
    _dig_frontier.clear()
    queue_redraw()


func is_digging() -> bool:
    return _dig_mode


## `cells` are dictionaries with `sector` and `depth` (the diggable frontier).
func set_dig_frontier(cells: Array) -> void:
    _dig_frontier.clear()
    _dig_deepest = 0
    for cell in cells:
        if cell is Dictionary:
            _dig_frontier["%d:%d" % [int(cell.get("sector", 0)), int(cell.get("depth", 0))]] = true
            _dig_deepest = maxi(_dig_deepest, int(cell.get("depth", 0)))
    for cell in _underground_cells:
        _dig_deepest = maxi(_dig_deepest, int(cell.get("depth", 0)))
    _dig_scroll = clampf(_dig_scroll, 0.0, _dig_scroll_max())
    queue_redraw()


func set_dig_cursor(sector: int, depth: int, kind: String = "dig", reveal: bool = true) -> void:
    _dig_cursor = Vector2i(sector, depth)
    _dig_cursor_kind = kind
    if reveal:
        show_dig_cell(sector, depth)
    queue_redraw()


func clear_dig_cursor() -> void:
    _dig_cursor = Vector2i(0, 0)
    queue_redraw()


func get_dig_cursor() -> Vector2i:
    return _dig_cursor


func get_dig_cursor_kind() -> String:
    return _dig_cursor_kind


func get_dig_scroll() -> float:
    return _dig_scroll


## Scrolls the view down or up so the cell is on screen, and pans sideways if it is not.
func show_dig_cell(sector: int, depth: int) -> void:
    if not _dig_mode or depth < 1:
        return
    var cell := World.TILE_ARC_LENGTH
    var ground := _ground_y_base()
    var bottom_limit := size.y - _inset_bottom - 10.0
    var top_limit := _inset_top + 16.0
    var cell_top := ground + cell * float(depth - 1) * _zoom - _dig_scroll * _zoom
    var cell_bottom := ground + cell * float(depth) * _zoom - _dig_scroll * _zoom
    if cell_bottom > bottom_limit:
        _dig_scroll += (cell_bottom - bottom_limit) / _zoom
    elif cell_top < top_limit:
        _dig_scroll -= (top_limit - cell_top) / _zoom
    _dig_scroll = clampf(_dig_scroll, 0.0, _dig_scroll_max())
    var center := float(sector) * cell
    var half_width := (size.x * 0.5) / _zoom - cell * 2.0
    if absf(center - _camera_arc) > half_width:
        _camera_arc = clampf(center, -PAN_LIMIT_ARC, PAN_LIMIT_ARC)
    queue_redraw()


## The cell under a screen position as (sector, depth); depth 0 means "not underground".
func dig_cell_at_screen(position: Vector2) -> Vector2i:
    var surface := _screen_to_surface(position)
    if surface.y >= 0.0:
        return Vector2i(0, 0)
    var cell := World.TILE_ARC_LENGTH
    return Vector2i(roundi(surface.x / cell), int(ceil(-surface.y / cell)))


## Where the centre of an underground cell is on screen (used by tests and tutorials).
func dig_cell_screen_position(sector: int, depth: int) -> Vector2:
    var origin := _frame_origin()
    var offset := float(sector) * World.TILE_ARC_LENGTH - _camera_arc
    var drop := Scenery.surface_drop(offset, World.RADIUS)
    return Vector2(origin.x + offset * _zoom, origin.y + (drop + (float(depth) - 0.5) * World.TILE_ARC_LENGTH) * _zoom)


func _tap_while_digging(surface: Vector2) -> void:
    if surface.y >= 0.0:
        return
    var cell := World.TILE_ARC_LENGTH
    dig_cell_tapped.emit(roundi(surface.x / cell), int(ceil(-surface.y / cell)))


func _dig_scroll_max() -> float:
    var cell := World.TILE_ARC_LENGTH
    var room := size.y - _inset_bottom - 10.0 - _ground_y_base()
    return maxf(0.0, cell * float(_dig_deepest + 1) - room / maxf(_zoom, 0.01))


func _scroll_dig(delta_y: float) -> void:
    _dig_scroll = clampf(_dig_scroll - delta_y / maxf(_zoom, 0.01), 0.0, _dig_scroll_max())
    queue_redraw()


# ------------------------------------------------------------------ camera

func get_presentation_context() -> int:
    return _presentation_context


func set_presentation_context(context: int) -> void:
    if _presentation_context == context:
        return
    _presentation_context = context
    presentation_context_changed.emit(context)


func get_camera_zoom() -> float:
    return _zoom


func get_camera_arc() -> float:
    return _camera_arc


func get_underground_cell_count() -> int:
    return _underground_cells.size()


func get_frames_drawn() -> int:
    return _frames_drawn


func get_last_draw_ms() -> float:
    return _last_draw_ms


func get_time_of_day() -> float:
    return _clock


func set_time_of_day(value: float) -> void:
    _clock = fposmod(value, 1.0)
    queue_redraw()


## Freezes decorative animation (sway, smoke, twinkle). Citizens still move.
func set_reduced_motion(value: bool) -> void:
    _reduced_motion = value
    queue_redraw()


func get_walker_count() -> int:
    return _walkers.walker_count()


func get_visible_walker_count() -> int:
    return _walkers.visible_count()


func focus_city() -> void:
    _camera_arc = 0.0
    _zoom = ZOOM_START
    queue_redraw()


func focus_arc(arc_x: float) -> void:
    _camera_arc = clampf(arc_x, -PAN_LIMIT_ARC, PAN_LIMIT_ARC)
    queue_redraw()


func focus_building(building_id: String) -> void:
    if _building_index.has(building_id):
        var building: Dictionary = _buildings[int(_building_index[building_id])]
        focus_arc(_arc_of(float(building.get("angle", World.CITY_CENTER_ANGLE))))


func select_building(building_id: String) -> void:
    set_selection(building_id, "")


func clear_selection() -> void:
    set_selection("", "")


func _process(delta: float) -> void:
    var step := minf(delta, 0.1)
    if not _reduced_motion:
        _time += step
    _clock = fposmod(_clock + step / DAY_SECONDS, 1.0)
    _walkers.update(step, Scenery.night_amount(_clock))
    _redraw_time += step
    if _redraw_time >= REDRAW_INTERVAL:
        _redraw_time = 0.0
        queue_redraw()


# ------------------------------------------------------------------ geometry

func _arc_of(angle: float) -> float:
    return (angle - World.CITY_CENTER_ANGLE) * World.RADIUS


func _ground_y_base() -> float:
    var band := maxf(80.0, size.y - _inset_top - _inset_bottom)
    return _inset_top + band * (GROUND_FRACTION_DIG if _dig_mode else GROUND_FRACTION)


func _ground_y() -> float:
    return _ground_y_base() - _dig_scroll * _zoom


func _frame_origin() -> Vector2:
    return Vector2(size.x * 0.5, _ground_y())


## Screen point and rotation of a surface position `arc_x` units from the city
## centre, relative to the camera's tangent point on the radial surface.
func _surface_frame(arc_x: float) -> Dictionary:
    var delta := (arc_x - _camera_arc) / World.RADIUS
    var origin := _frame_origin()
    var position := Vector2(
        origin.x + sin(delta) * World.RADIUS * _zoom,
        origin.y + (1.0 - cos(delta)) * World.RADIUS * _zoom)
    return {"position": position, "rotation": delta}


func _place(arc_x: float, anchor_u: float) -> void:
    var frame := _surface_frame(arc_x)
    _painter.set_frame(frame["position"], float(frame["rotation"]), _zoom, anchor_u)


## Screen position -> (arc distance from city centre, height above the surface).
func _screen_to_surface(screen: Vector2) -> Vector2:
    var origin := _frame_origin()
    var offset := (screen.x - origin.x) / _zoom
    var drop := Scenery.surface_drop(offset, World.RADIUS)
    var height := (origin.y + drop * _zoom - screen.y) / _zoom
    return Vector2(_camera_arc + offset, height)


func _visible_arc_range() -> Vector2:
    var origin := _frame_origin()
    return Vector2(_camera_arc - origin.x / _zoom - 24.0, _camera_arc + (size.x - origin.x) / _zoom + 24.0)


# ------------------------------------------------------------------ input

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        _handle_touch(event)
        accept_event()
        return
    if event is InputEventScreenDrag:
        _handle_drag(event)
        accept_event()
        return
    if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
        return
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            _mouse_pan = event.pressed
            if event.pressed:
                _begin_press(event.position)
            else:
                if _is_tap(event.position):
                    _handle_tap(event.position)
                _press_active = false
            accept_event()
        elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            _apply_zoom(1.12)
            accept_event()
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            _apply_zoom(0.89)
            accept_event()
    elif event is InputEventMouseMotion and _mouse_pan:
        if _press_active and _press_position.distance_to(event.position) > TAP_SLOP:
            _press_moved = true
        if _press_moved:
            _pan(event.relative.x)
            if _dig_mode:
                _scroll_dig(event.relative.y)
        accept_event()


func _handle_touch(event: InputEventScreenTouch) -> void:
    if event.pressed:
        _touch_points[event.index] = event.position
        if _touch_points.size() == 1:
            _begin_press(event.position)
        else:
            _press_active = false
        if _touch_points.size() == 2:
            var points: Array = _touch_points.values()
            _last_pinch_distance = points[0].distance_to(points[1])
        return
    var was_single := _touch_points.size() == 1
    _touch_points.erase(event.index)
    _last_pinch_distance = 0.0
    if was_single and _is_tap(event.position):
        _handle_tap(event.position)
    _press_active = false


func _handle_drag(event: InputEventScreenDrag) -> void:
    if not _touch_points.has(event.index):
        return
    if _touch_points.size() >= 2:
        _press_active = false
        var ids: Array = _touch_points.keys()
        var other_id: int = int(ids[0]) if int(ids[1]) == event.index else int(ids[1])
        var other_position: Vector2 = _touch_points[other_id]
        var distance := event.position.distance_to(other_position)
        if _last_pinch_distance > 0.0 and distance > 0.0:
            _apply_zoom(distance / _last_pinch_distance)
        _last_pinch_distance = distance
        _touch_points[event.index] = event.position
        return
    _touch_points[event.index] = event.position
    if _press_active and _press_position.distance_to(event.position) > TAP_SLOP:
        _press_moved = true
    if _press_moved:
        _pan(event.relative.x)
        if _dig_mode:
            _scroll_dig(event.relative.y)


func _begin_press(position: Vector2) -> void:
    _press_active = true
    _press_moved = false
    _press_position = position
    _press_started_ms = Time.get_ticks_msec()


func _is_tap(position: Vector2) -> bool:
    if not _press_active or _press_moved:
        return false
    if Time.get_ticks_msec() - _press_started_ms > TAP_MAX_MS:
        return false
    return _press_position.distance_to(position) <= TAP_SLOP


func _pan(delta_x: float) -> void:
    _camera_arc = clampf(_camera_arc - delta_x / maxf(_zoom, 0.01), -PAN_LIMIT_ARC, PAN_LIMIT_ARC)
    queue_redraw()


func _apply_zoom(factor: float) -> void:
    _zoom = clampf(_zoom * factor, ZOOM_MIN, ZOOM_MAX)
    queue_redraw()


## Handles a tap at a screen position. Public so tests can drive it deterministically.
func handle_tap_at(position: Vector2) -> void:
    _handle_tap(position)


func _handle_tap(position: Vector2) -> void:
    var surface := _screen_to_surface(position)
    if _dig_mode:
        _tap_while_digging(surface)
        return
    if is_placing():
        _tap_while_placing(surface)
        return
    var citizen_id: String = _walkers.citizen_at(surface.x, surface.y)
    if not citizen_id.is_empty():
        _selected_citizen = citizen_id
        _selected_building = ""
        citizen_selected.emit(citizen_id)
        queue_redraw()
        return
    var building_id := _building_at(surface)
    if not building_id.is_empty():
        _selected_building = building_id
        _selected_citizen = ""
        building_selected.emit(building_id)
        queue_redraw()
        return
    _selected_building = ""
    _selected_citizen = ""
    empty_tapped.emit()
    queue_redraw()


func _tap_while_placing(surface: Vector2) -> void:
    var definition: Dictionary = _catalog.get(_placement_type, {})
    var width_tiles := float(definition.get("width_tiles", 2.0))
    var height_tiles := float(definition.get("height_tiles", 1))
    if not is_nan(_ghost_angle):
        var ghost_arc := _arc_of(_ghost_angle)
        var half := width_tiles * World.TILE_ARC_LENGTH * 0.5 + 4.0
        var base := float(_ghost_elevation) * World.TILE_ARC_LENGTH
        if absf(surface.x - ghost_arc) <= half and surface.y >= base - 6.0 and surface.y <= base + height_tiles * World.TILE_ARC_LENGTH + 6.0:
            if is_ghost_valid():
                confirm_placement()
            else:
                placement_changed.emit(false)
            return
    var tapped_angle := World.CITY_CENTER_ANGLE + surface.x / World.RADIUS
    var tapped_tiles := surface.y / World.TILE_ARC_LENGTH
    var guess := World.tile_to_angle(roundf(World.angle_to_tile(tapped_angle) * 2.0) / 2.0)
    var elevation := Placement.resolve_elevation(guess, width_tiles, height_tiles, tapped_tiles, _buildings)
    _ghost_angle = Placement.snap_angle_at(tapped_angle, width_tiles, height_tiles, elevation, _buildings)
    elevation = Placement.resolve_elevation(_ghost_angle, width_tiles, height_tiles, tapped_tiles, _buildings)
    _ghost_elevation = int(elevation)
    placement_changed.emit(is_ghost_valid())
    queue_redraw()


func _building_at(surface: Vector2) -> String:
    for order in range(_draw_order.size() - 1, -1, -1):
        var building: Dictionary = _buildings[_draw_order[order]]
        var center := _arc_of(float(building.get("angle", World.CITY_CENTER_ANGLE)))
        var half := float(building.get("width_tiles", 2.0)) * World.TILE_ARC_LENGTH * 0.5
        var base := float(building.get("elevation_tiles", 0)) * World.TILE_ARC_LENGTH
        var height := _height_units(building)
        if absf(surface.x - center) <= half and surface.y >= base - 2.0 and surface.y <= base + height:
            return String(building.get("id", ""))
    return ""


# ------------------------------------------------------------------ drawing

func _draw() -> void:
    if size.x <= 0.0 or size.y <= 0.0:
        return
    var started := Time.get_ticks_usec()
    var tint := Scenery.world_tint(_clock)
    var night := Scenery.night_amount(_clock)
    var origin := _frame_origin()
    var range_arc := _visible_arc_range()

    Scenery.draw_sky(self, size, origin.y, _clock, _time, _camera_arc)
    Scenery.draw_ground(_painter, self, origin, _zoom, World.RADIUS,
        range_arc.x - _camera_arc, range_arc.y - _camera_arc, _camera_arc, _intervals, tint,
        (size.y - origin.y) / _zoom + 24.0)

    _painter.begin(self)
    _painter.tint = tint
    _painter.night = night
    _painter.time = _time
    _draw_underground()
    _draw_buildings()
    _draw_shields()
    _walkers.draw(_painter, _place_walker, range_arc.x, range_arc.y, _selected_citizen)
    _painter.alpha = 1.0
    _draw_ghost()
    _painter.flush_lights()
    _frames_drawn += 1
    _last_draw_ms = float(Time.get_ticks_usec() - started) / 1000.0


func _place_walker(arc_x: float) -> void:
    _place(arc_x - 2.0, 0.0)


func _height_units(building: Dictionary) -> float:
    var tiles := int(building.get("height_tiles", 0))
    if tiles <= 0:
        tiles = int(_catalog.get(String(building.get("type", "")), {}).get("height_tiles", 0))
    return BuildingArt.height_of(String(building.get("type", "")), tiles)


func _draw_buildings() -> void:
    var range_arc := _visible_arc_range()
    for order in _draw_order:
        var building: Dictionary = _buildings[order]
        var angle := float(building.get("angle", World.CITY_CENTER_ANGLE))
        var width := float(building.get("width_tiles", 2.0)) * World.TILE_ARC_LENGTH
        var center := _arc_of(angle)
        if center + width * 0.5 < range_arc.x or center - width * 0.5 > range_arc.y:
            continue
        var building_type := String(building.get("type", ""))
        _place(center, width * 0.5)
        _painter.alpha = 1.0
        _painter.v_drop = -float(building.get("elevation_tiles", 0)) * World.TILE_ARC_LENGTH
        BuildingArt.paint(_painter, building_type, _art_state(building, width))
        if String(building.get("id", "")) == _selected_building:
            var pulse := 0.6 + 0.4 * sin(_time * 5.0)
            _painter.outline(-1.0, -1.0, width + 2.0, _height_units(building) + 2.0, Color(1.0, 0.85, 0.3, pulse), 2.0)
        _painter.v_drop = 0.0


## A translucent dome over every powered shield generator, as wide as its protection radius.
func _draw_shields() -> void:
    var range_arc := _visible_arc_range()
    for building in _buildings:
        var definition: Dictionary = _catalog.get(String(building.get("type", "")), {})
        var radius_tiles := float(definition.get("shield_radius_tiles", 0.0))
        if radius_tiles <= 0.0 or not bool(building.get("operational", false)) or not bool(building.get("powered", false)):
            continue
        if int(building.get("construction_days_remaining", 0)) > 0:
            continue
        var radius := radius_tiles * World.TILE_ARC_LENGTH
        var center := _arc_of(float(building.get("angle", World.CITY_CENTER_ANGLE)))
        if center + radius < range_arc.x or center - radius > range_arc.y:
            continue
        _place(center, 0.0)
        _painter.v_drop = 0.0
        _painter.alpha = 1.0
        var segments := 28
        var dome_height := radius * 0.62
        var points: Array = []
        for step in range(segments + 1):
            var angle := PI * float(step) / float(segments)
            points.append(Vector2(cos(angle) * radius, sin(angle) * dome_height))
        _painter.poly(points, Color(0.45, 0.85, 1.0, 0.07))
        var sweep := int(fposmod(_time * 0.2, 1.0) * float(segments))
        for step in range(segments):
            var near := absi(step - sweep) <= 1
            _painter.line(points[step], points[step + 1], 2.2 if near else 1.4, Color(0.7, 0.95, 1.0, 0.8 if near else 0.4))


func _art_state(building: Dictionary, width: float) -> Dictionary:
    var state := {
        "width": width,
        "height_tiles": int(_height_units(building) / World.TILE_ARC_LENGTH),
        "workers": int(building.get("workers", 0)),
        "slots": int(building.get("worker_slots", 0)),
        "time": _time,
        "seed": absi(String(building.get("id", "")).hash()) % 1000,
        "condition": float(building.get("condition", 1.0)),
        "upgrade": int(building.get("upgrade_level", 0)),
        "open": bool(building.get("operational", true)),
        "powered": bool(building.get("powered", false)),
        "needs_power": float(_catalog.get(String(building.get("type", "")), {}).get("energy_upkeep", 0.0)) > 0.0
    }
    var remaining := int(building.get("construction_days_remaining", 0))
    if remaining > 0 or not bool(building.get("operational", true)) and float(building.get("condition", 1.0)) >= 0.25:
        var definition: Dictionary = _catalog.get(String(building.get("type", "")), {})
        var total := maxf(1.0, float(definition.get("construction_days", 1)))
        state["construction"] = 1.0 - clampf(float(remaining) / total, 0.0, 1.0)
    return state


func _draw_ghost() -> void:
    if not is_placing() or is_nan(_ghost_angle):
        return
    var definition: Dictionary = _catalog.get(_placement_type, {})
    var width := float(definition.get("width_tiles", 2.0)) * World.TILE_ARC_LENGTH
    var center := _arc_of(_ghost_angle)
    var valid := is_ghost_valid()
    var height_tiles := int(definition.get("height_tiles", 1))
    var height := float(height_tiles) * World.TILE_ARC_LENGTH
    _place(center, width * 0.5)
    _painter.v_drop = -float(_ghost_elevation) * World.TILE_ARC_LENGTH
    _painter.alpha = 0.62
    BuildingArt.paint(_painter, _placement_type, {"width": width, "height_tiles": height_tiles, "workers": 1, "slots": 1, "time": _time, "seed": 7, "powered": true, "needs_power": true})
    _painter.alpha = 1.0
    var accent := Color(0.35, 0.95, 0.6, 0.95) if valid else Color(1.0, 0.35, 0.3, 0.95)
    _painter.rect(0.0, -2.0, width, 2.0, accent)
    _painter.rect(0.0, 0.0, 2.0, 5.0, accent)
    _painter.rect(width - 2.0, 0.0, 2.0, 5.0, accent)
    var pulse := 0.5 + 0.5 * sin(_time * 6.0)
    _painter.outline(0.0, 0.0, width, height, Color(accent.r, accent.g, accent.b, 0.45 + 0.4 * pulse), 2.0)
    _painter.v_drop = 0.0


func _draw_underground() -> void:
    if _underground_cells.is_empty() and not _dig_mode:
        return
    var origin := _frame_origin()
    var cells: Dictionary = {}
    for cell in _underground_cells:
        cells["%d:%d" % [int(cell.get("sector", 0)), int(cell.get("depth", 0))]] = cell
    var range_arc := _visible_arc_range()
    _painter.set_frame(origin, 0.0, _zoom, 0.0)
    for cell in _underground_cells:
        var sector := int(cell.get("sector", 0))
        var depth := int(cell.get("depth", 0))
        var center := float(sector) * World.TILE_ARC_LENGTH
        if center < range_arc.x - 12.0 or center > range_arc.y + 12.0:
            continue
        var u := center - _camera_arc - 6.0
        _painter.v_drop = Scenery.surface_drop(u + 6.0, World.RADIUS)
        var top := -float(depth) * World.TILE_ARC_LENGTH
        _painter.rect(u, top, 12.0, 12.0, Color(0.22, 0.2, 0.24))
    for cell in _underground_cells:
        var sector := int(cell.get("sector", 0))
        var depth := int(cell.get("depth", 0))
        var center := float(sector) * World.TILE_ARC_LENGTH
        if center < range_arc.x - 12.0 or center > range_arc.y + 12.0:
            continue
        var u := center - _camera_arc - 6.0
        _painter.v_drop = Scenery.surface_drop(u + 6.0, World.RADIUS)
        var top := -float(depth) * World.TILE_ARC_LENGTH
        _painter.rect(u + 1.0, top + 1.0, 10.0, 10.0, Color(0.07, 0.06, 0.09))
        if cells.has("%d:%d" % [sector + 1, depth]):
            _painter.rect(u + 11.0, top + 1.0, 2.0, 10.0, Color(0.07, 0.06, 0.09))
        if cells.has("%d:%d" % [sector, depth - 1]) or depth == 1:
            _painter.rect(u + 1.0, top + 11.0, 10.0, 2.0, Color(0.07, 0.06, 0.09))
        _painter.rect(u + 1.0, top + 1.0, 10.0, 1.0, Color(0.16, 0.14, 0.18))
        if float(cell.get("deposit_remaining", 0.0)) > 0.0 and not String(cell.get("deposit_resource", "")).is_empty():
            var fleck := _deposit_color(String(cell.get("deposit_resource", "")))
            _painter.rect(u + 3.0, top + 3.0, 3.0, 2.0, fleck)
            _painter.rect(u + 7.0, top + 6.0, 2.0, 2.0, fleck.darkened(0.2))
        _painter.light(u + 5.0, top + 8.0, 2.0, 2.0, Color(1.0, 0.8, 0.4, 0.55))
        _draw_facility_icon(u, top, String(cell.get("facility", "")))
    if _dig_mode:
        _draw_dig_overlay(range_arc)
    _painter.v_drop = 0.0


## Outlines the cells that can be dug and marks the picked cell.
func _draw_dig_overlay(range_arc: Vector2) -> void:
    var pulse := 0.5 + 0.5 * sin(_time * 5.0)
    for key in _dig_frontier:
        var parts: PackedStringArray = String(key).split(":")
        var sector := int(parts[0])
        var depth := int(parts[1])
        var center := float(sector) * World.TILE_ARC_LENGTH
        if center < range_arc.x - 12.0 or center > range_arc.y + 12.0:
            continue
        var u := center - _camera_arc - 6.0
        _painter.v_drop = Scenery.surface_drop(u + 6.0, World.RADIUS)
        var top := -float(depth) * World.TILE_ARC_LENGTH
        _painter.rect(u + 1.0, top + 1.0, 10.0, 10.0, Color(1.0, 0.82, 0.35, 0.10 + 0.06 * pulse))
        _painter.outline(u + 1.0, top + 1.0, 10.0, 10.0, Color(1.0, 0.82, 0.35, 0.55 + 0.25 * pulse), 1.0)
        _painter.rect(u + 5.0, top + 3.0, 2.0, 6.0, Color(1.0, 0.82, 0.35, 0.5))
        _painter.rect(u + 3.0, top + 5.0, 6.0, 2.0, Color(1.0, 0.82, 0.35, 0.5))
    if _dig_cursor.y >= 1:
        var cursor_center := float(_dig_cursor.x) * World.TILE_ARC_LENGTH
        var cursor_u := cursor_center - _camera_arc - 6.0
        _painter.v_drop = Scenery.surface_drop(cursor_u + 6.0, World.RADIUS)
        var cursor_top := -float(_dig_cursor.y) * World.TILE_ARC_LENGTH
        var accent := Color(0.35, 0.95, 0.6) if _dig_cursor_kind == "dig" else Color(0.45, 0.75, 1.0)
        _painter.rect(cursor_u, cursor_top, 12.0, 12.0, Color(accent.r, accent.g, accent.b, 0.22 + 0.12 * pulse))
        _painter.outline(cursor_u, cursor_top, 12.0, 12.0, Color(accent.r, accent.g, accent.b, 0.7 + 0.3 * pulse), 2.0)


## Tiny icon inside an excavated cell for the facility built there.
func _draw_facility_icon(u: float, top: float, facility: String) -> void:
    match facility:
        "storm_shelter":
            _painter.rect(u + 2.0, top + 2.0, 8.0, 8.0, Color(0.2, 0.34, 0.5))
            _painter.rect(u + 3.0, top + 3.0, 6.0, 6.0, Color(0.34, 0.58, 0.82))
            _painter.rect(u + 5.0, top + 4.0, 2.0, 4.0, Color(0.92, 0.95, 1.0))
            _painter.rect(u + 4.0, top + 5.0, 4.0, 2.0, Color(0.92, 0.95, 1.0))
        "cold_vault":
            _painter.rect(u + 2.0, top + 2.0, 8.0, 8.0, Color(0.42, 0.34, 0.16))
            _painter.rect(u + 3.0, top + 3.0, 6.0, 6.0, Color(0.86, 0.7, 0.3))
            _painter.rect(u + 5.0, top + 5.0, 2.0, 2.0, Color(0.3, 0.24, 0.1))
        "geothermal_tap":
            var glow := 0.55 + 0.35 * sin(_time * 3.0)
            _painter.rect(u + 2.0, top + 2.0, 8.0, 8.0, Color(0.4, 0.14, 0.1))
            _painter.rect(u + 3.0, top + 3.0, 6.0, 6.0, Color(0.95, 0.4, 0.18))
            _painter.rect(u + 5.0, top + 4.0, 2.0, 4.0, Color(1.0, 0.85, 0.4))
            _painter.light(u + 2.0, top + 2.0, 8.0, 8.0, Color(1.0, 0.5, 0.2, glow * 0.6))


func _deposit_color(resource_id: String) -> Color:
    match resource_id:
        "stone": return Color(0.78, 0.78, 0.82)
        "ore": return Color(0.58, 0.68, 0.86)
        "timber": return Color(0.6, 0.42, 0.24)
    return Color(0.92, 0.78, 0.4)
