extends Control

signal building_selected(building_id: String)
signal citizen_selected(citizen_id: String)
signal empty_tapped
signal placement_confirmed(angle: float, building_type: String)
signal placement_changed(valid: bool)
signal presentation_context_changed(context: int)

enum PresentationContext { CITY_LOCAL, SPACE_CONTEXT }

const World = preload("res://world/home_world_definition.gd")
const Placement = preload("res://colony/placement.gd")
const CONTEXT_CITY := 0
const TAP_SLOP := 14.0
const ZOOM_MIN := 0.55
const ZOOM_MAX := 2.4

var _buildings: Array[Dictionary] = []
var _citizens: Array[Dictionary] = []
var _catalog: Dictionary = {}
var _underground_cells: Array[Dictionary] = []
var _day_fraction := 0.2
var _camera_x := 0.0
var _zoom := 1.0
var _placement_type := ""
var _ghost_angle := NAN
var _selected_building := ""
var _selected_citizen := ""
var _presentation_context := CONTEXT_CITY
var _touch_points: Dictionary = {}
var _press_position := Vector2.ZERO
var _last_mouse_position := Vector2.ZERO
var _press_active := false
var _press_moved := false
var _last_pinch_distance := 0.0
var _mouse_pan := false
var _redraw_time := 0.0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    clip_contents = true
    set_process(true)
    queue_redraw()

func set_world(buildings: Array, citizens: Array, catalog: Dictionary, day_fraction: float, underground_cells: Array = []) -> void:
    _buildings.clear()
    for building in buildings:
        if building is Dictionary:
            _buildings.append(building.duplicate(true))
    _citizens.clear()
    for citizen in citizens:
        if citizen is Dictionary:
            _citizens.append(citizen.duplicate(true))
    _catalog = catalog.duplicate(true)
    _underground_cells.clear()
    for cell in underground_cells:
        if cell is Dictionary:
            _underground_cells.append(cell.duplicate(true))
    _day_fraction = day_fraction
    if not _placement_type.is_empty() and not is_nan(_ghost_angle):
        placement_changed.emit(_is_ghost_valid())
    queue_redraw()

func set_selection(building_id: String = "", citizen_id: String = "") -> void:
    _selected_building = building_id
    _selected_citizen = citizen_id
    queue_redraw()

func begin_placement(building_type: String) -> void:
    _placement_type = building_type
    _ghost_angle = World.local_to_angle(_camera_x)
    _selected_building = ""
    _selected_citizen = ""
    placement_changed.emit(_is_ghost_valid())
    queue_redraw()

func cancel_placement() -> void:
    _placement_type = ""
    _ghost_angle = NAN
    queue_redraw()

func is_placing() -> bool:
    return not _placement_type.is_empty()

func get_presentation_context() -> int:
    return _presentation_context

func set_presentation_context(context: int) -> void:
    if _presentation_context == context:
        return
    _presentation_context = context
    presentation_context_changed.emit(context)

func get_camera_zoom() -> float:
    return _zoom

func get_underground_cell_count() -> int:
    return _underground_cells.size()

func _process(delta: float) -> void:
    _redraw_time += delta
    if _redraw_time >= 0.033:
        _redraw_time = 0.0
        queue_redraw()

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
        _last_mouse_position = event.position
        if _press_active and _press_position.distance_to(event.position) > TAP_SLOP:
            _press_moved = true
            _pan(event.relative.x)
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
        _pan(event.relative.x)

func _begin_press(position: Vector2) -> void:
    _press_active = true
    _press_moved = false
    _press_position = position

func _is_tap(position: Vector2) -> bool:
    return _press_active and not _press_moved and _press_position.distance_to(position) <= TAP_SLOP

func _pan(delta_x: float) -> void:
    _camera_x = clampf(_camera_x - delta_x / maxf(_zoom, 0.01), -World.RADIUS * 0.12, World.RADIUS * 0.12)
    if is_placing():
        _ghost_angle = World.local_to_angle(_camera_x)
        placement_changed.emit(_is_ghost_valid())
    queue_redraw()

func _apply_zoom(factor: float) -> void:
    _zoom = clampf(_zoom * factor, ZOOM_MIN, ZOOM_MAX)
    queue_redraw()

func _handle_tap(position: Vector2) -> void:
    var local_x := _camera_x + (position.x - size.x * 0.5) / _zoom
    var angle := World.local_to_angle(local_x)
    if is_placing():
        _ghost_angle = angle
        placement_changed.emit(_is_ghost_valid())
        placement_confirmed.emit(angle, _placement_type)
        return
    var citizen_id := _citizen_at(position)
    if not citizen_id.is_empty():
        _selected_citizen = citizen_id
        _selected_building = ""
        citizen_selected.emit(citizen_id)
        queue_redraw()
        return
    var building_id := _building_at(position)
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

func _building_at(position: Vector2) -> String:
    var local_x := _camera_x + (position.x - size.x * 0.5) / _zoom
    for index in range(_buildings.size() - 1, -1, -1):
        var building: Dictionary = _buildings[index]
        var center := World.surface_to_local(float(building.get("angle", World.CITY_CENTER_ANGLE)))
        var width := float(building.get("width_tiles", 2.0)) * World.TILE_ARC_LENGTH
        var screen_x := size.x * 0.5 + (center.x - _camera_x) * _zoom
        var ground_y := _ground_screen_y(center.x)
        var height := _building_height(String(building.get("type", "")))
        if absf(position.x - screen_x) <= width * _zoom * 0.5 and position.y >= ground_y - height * _zoom and position.y <= ground_y + 8.0:
            return String(building.get("id", ""))
    return ""

func _citizen_at(position: Vector2) -> String:
    var best_id := ""
    var best_distance := 18.0
    for citizen in _citizens:
        var x := _citizen_world_x(citizen)
        var y := _ground_screen_y(x) - 13.0
        var screen := Vector2(size.x * 0.5 + (x - _camera_x) * _zoom, y)
        var distance := screen.distance_to(position)
        if distance < best_distance:
            best_distance = distance
            best_id = String(citizen.get("id", ""))
    return best_id

func _citizen_world_x(citizen: Dictionary) -> float:
    var home := _find_building(String(citizen.get("home_id", "")))
    var job := _find_building(String(citizen.get("job_building_id", "")))
    var home_x := World.surface_to_local(float(home.get("angle", World.CITY_CENTER_ANGLE))).x if not home.is_empty() else 0.0
    var work_x := World.surface_to_local(float(job.get("angle", World.CITY_CENTER_ANGLE))).x if not job.is_empty() else home_x
    var phase := fposmod(_day_fraction * 2.0 + float(absi(String(citizen.get("id", "")).hash()) % 100) / 100.0, 1.0)
    var commute := 0.0
    if phase < 0.25:
        commute = phase / 0.25
    elif phase < 0.7:
        commute = 1.0
    else:
        commute = 1.0 - (phase - 0.7) / 0.3
    return lerpf(home_x, work_x, clampf(commute, 0.0, 1.0))

func _find_building(building_id: String) -> Dictionary:
    for building in _buildings:
        if String(building.get("id", "")) == building_id:
            return building
    return {}

func _ground_screen_y(local_x: float) -> float:
    return size.y * 0.69 + World.ground_sagitta(local_x) * _zoom

func _is_ghost_valid() -> bool:
    if _placement_type.is_empty() or is_nan(_ghost_angle):
        return false
    var definition: Dictionary = _catalog.get(_placement_type, {})
    if definition.is_empty():
        return false
    return Placement.is_free(_ghost_angle, float(definition.get("width_tiles", 2.0)), _buildings)

func _draw() -> void:
    if size.x <= 0.0 or size.y <= 0.0:
        return
    var daylight := clampf(1.0 - absf(_day_fraction - 0.5) * 2.2, 0.0, 1.0)
    var night := 1.0 - daylight
    var sky := Color(0.055, 0.12, 0.18).lerp(Color(0.39, 0.67, 0.76), daylight)
    draw_rect(Rect2(Vector2.ZERO, size), sky)
    _draw_sky(daylight, night)
    _draw_hills(daylight)
    _draw_ground(daylight)
    _draw_underground()
    _draw_buildings(daylight)
    _draw_citizens(daylight)
    _draw_placement()
    if _selected_building.is_empty() and _selected_citizen.is_empty():
        draw_string(ThemeDB.fallback_font, Vector2(18, size.y - 126), "A living settlement • tap a building or resident to inspect", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.88, 0.92, 0.86, 0.82))

func _draw_sky(daylight: float, night: float) -> void:
    for index in range(34):
        var x := float((index * 127 + 41) % 997) / 997.0 * size.x
        var y := float((index * 73 + 19) % 251) / 251.0 * size.y * 0.52
        var alpha := night * (0.25 + float(index % 5) * 0.12)
        draw_rect(Rect2(Vector2(x, y), Vector2(2, 2)), Color(0.94, 0.96, 0.88, alpha))
    var sun_x := size.x * (0.1 + 0.8 * fposmod(_day_fraction, 1.0))
    var sun_y := size.y * (0.28 + 0.12 * sin(_day_fraction * TAU))
    draw_circle(Vector2(sun_x, sun_y), 19.0, Color(1.0, 0.84, 0.54, 0.88 * daylight + 0.08))
    draw_circle(Vector2(sun_x, sun_y), 26.0, Color(1.0, 0.86, 0.65, 0.12 * daylight))
    var moon_x := size.x - sun_x
    draw_circle(Vector2(moon_x, size.y * 0.2), 11.0, Color(0.83, 0.88, 0.91, 0.82 * night))

func _draw_hills(daylight: float) -> void:
    var far := PackedVector2Array()
    var near := PackedVector2Array()
    far.append(Vector2(0, size.y * 0.59))
    near.append(Vector2(0, size.y * 0.64))
    for index in range(0, 25):
        var x := size.x * float(index) / 24.0
        var y1 := size.y * 0.56 + sin(float(index) * 0.53) * 12.0 + cos(float(index) * 0.19) * 9.0
        var y2 := size.y * 0.62 + sin(float(index) * 0.71 + 1.2) * 13.0
        far.append(Vector2(x, y1))
        near.append(Vector2(x, y2))
    far.append(Vector2(size.x, size.y * 0.7))
    near.append(Vector2(size.x, size.y * 0.72))
    draw_colored_polygon(far, Color(0.12, 0.27, 0.28).lerp(Color(0.31, 0.49, 0.42), daylight))
    draw_colored_polygon(near, Color(0.14, 0.32, 0.29).lerp(Color(0.39, 0.55, 0.39), daylight))

func _draw_ground(daylight: float) -> void:
    var line := PackedVector2Array()
    var fill := PackedVector2Array()
    for index in range(49):
        var screen_x := size.x * float(index) / 48.0
        var local_x := _camera_x + (screen_x - size.x * 0.5) / _zoom
        var y := _ground_screen_y(local_x)
        line.append(Vector2(screen_x, y))
        fill.append(Vector2(screen_x, y))
    fill.append(Vector2(size.x, size.y))
    fill.append(Vector2(0, size.y))
    draw_colored_polygon(fill, Color(0.12, 0.28, 0.23).lerp(Color(0.27, 0.42, 0.27), daylight))
    draw_polyline(line, Color(0.73, 0.76, 0.55), 3.0, true)
    for layer in range(3):
        var y_offset := 18.0 + float(layer) * 17.0
        draw_line(Vector2(0, size.y * 0.69 + y_offset), Vector2(size.x, size.y * 0.69 + y_offset), Color(0.46 - layer * 0.08, 0.3, 0.19, 0.45), 2.0)

func _draw_underground() -> void:
    if _underground_cells.is_empty():
        return
    var cell_centers: Dictionary = {}
    for cell in _underground_cells:
        var sector := int(cell.get("sector", 0))
        var depth := int(cell.get("depth", 0))
        var local_x := World.surface_to_local(World.tile_to_angle(float(sector))).x
        var screen_x := size.x * 0.5 + (local_x - _camera_x) * _zoom
        var ground_y := _ground_screen_y(local_x)
        var depth_spacing := maxf(8.0, 14.0 * _zoom)
        cell_centers["%d:%d" % [sector, depth]] = Vector2(screen_x, ground_y + float(depth) * depth_spacing)

    for cell in _underground_cells:
        var sector := int(cell.get("sector", 0))
        var depth := int(cell.get("depth", 0))
        var center: Vector2 = cell_centers["%d:%d" % [sector, depth]]
        var right_key := "%d:%d" % [sector + 1, depth]
        var lower_key := "%d:%d" % [sector, depth + 1]
        if cell_centers.has(right_key):
            draw_line(center, cell_centers[right_key], Color(0.055, 0.095, 0.11, 0.98), maxf(3.0, 5.0 * _zoom), true)
        if cell_centers.has(lower_key):
            draw_line(center, cell_centers[lower_key], Color(0.055, 0.095, 0.11, 0.98), maxf(3.0, 5.0 * _zoom), true)

    for cell in _underground_cells:
        var sector := int(cell.get("sector", 0))
        var depth := int(cell.get("depth", 0))
        var center: Vector2 = cell_centers["%d:%d" % [sector, depth]]
        if center.x < -80.0 or center.x > size.x + 80.0 or center.y > size.y + 60.0:
            continue
        var width := maxf(7.0, World.TILE_ARC_LENGTH * 0.8 * _zoom)
        var height := maxf(6.0, 9.0 * _zoom)
        var box := Rect2(center - Vector2(width * 0.5, height * 0.5), Vector2(width, height))
        draw_rect(box, Color(0.055, 0.095, 0.11, 0.98))
        draw_rect(box, Color(0.42, 0.51, 0.46, 0.9), false, maxf(1.0, _zoom))
        if not String(cell.get("deposit_resource", "")).is_empty() and float(cell.get("deposit_remaining", 0.0)) > 0.0:
            draw_circle(center, maxf(1.5, 2.2 * _zoom), Color(0.74, 0.69, 0.42, 0.95))

func _draw_buildings(daylight: float) -> void:
    for building in _buildings:
        var center := World.surface_to_local(float(building.get("angle", World.CITY_CENTER_ANGLE)))
        var width := float(building.get("width_tiles", 2.0)) * World.TILE_ARC_LENGTH
        var screen_x := size.x * 0.5 + (center.x - _camera_x) * _zoom
        var ground_y := _ground_screen_y(center.x)
        if screen_x < -100.0 or screen_x > size.x + 100.0:
            continue
        var building_type := String(building.get("type", ""))
        var height := _building_height(building_type) * _zoom
        var visual_width := maxf(10.0, width * _zoom)
        var color := _building_color(building_type, daylight)
        draw_rect(Rect2(Vector2(screen_x - visual_width * 0.5, ground_y - height), Vector2(visual_width, height)), color)
        draw_rect(Rect2(Vector2(screen_x - visual_width * 0.5, ground_y - height - 4.0 * _zoom), Vector2(visual_width, 5.0 * _zoom)), color.lightened(0.18))
        var windows := maxi(1, int(visual_width / maxf(7.0, 10.0 * _zoom)))
        for window_index in range(windows):
            var wx := screen_x - visual_width * 0.5 + visual_width * (float(window_index) + 0.5) / float(windows)
            for floor_index in range(maxi(1, int(height / maxf(9.0, 12.0 * _zoom)))):
                var wy := ground_y - height + 10.0 * _zoom + float(floor_index) * 12.0 * _zoom
                if wy < ground_y - 4.0 * _zoom:
                    draw_rect(Rect2(Vector2(wx - 1.7 * _zoom, wy), Vector2(3.4 * _zoom, 4.2 * _zoom)), Color(0.91, 0.79, 0.49, 0.8))
        if String(building.get("id", "")) == _selected_building:
            draw_rect(Rect2(Vector2(screen_x - visual_width * 0.5 - 3.0, ground_y - height - 8.0), Vector2(visual_width + 6.0, height + 12.0)), Color(0.95, 0.79, 0.4, 0.9), false, 2.0)
        if not bool(building.get("operational", true)):
            draw_circle(Vector2(screen_x + visual_width * 0.36, ground_y - height - 7.0), 4.0, Color(0.92, 0.46, 0.29))

func _draw_citizens(daylight: float) -> void:
    for citizen in _citizens:
        var world_x := _citizen_world_x(citizen)
        var screen_x := size.x * 0.5 + (world_x - _camera_x) * _zoom
        if screen_x < -12.0 or screen_x > size.x + 12.0:
            continue
        var ground_y := _ground_screen_y(world_x)
        var stride := sin(float(Time.get_ticks_msec()) * 0.008 + float(absi(String(citizen.get("id", "")).hash()) % 31))
        var body := Color(0.83, 0.72, 0.55).lerp(Color(0.93, 0.79, 0.61), daylight)
        draw_rect(Rect2(Vector2(screen_x - 2.5, ground_y - 12.0 + absf(stride) * 1.2), Vector2(5.0, 7.0)), body)
        draw_rect(Rect2(Vector2(screen_x - 2.0, ground_y - 5.0), Vector2(4.0, 5.0)), Color(0.22, 0.48, 0.56))
        if String(citizen.get("id", "")) == _selected_citizen:
            draw_circle(Vector2(screen_x, ground_y - 17.0), 8.0, Color(0.97, 0.79, 0.34, 0.35))

func _draw_placement() -> void:
    if not is_placing() or is_nan(_ghost_angle):
        return
    var center := World.surface_to_local(_ghost_angle)
    var definition: Dictionary = _catalog.get(_placement_type, {})
    var width := float(definition.get("width_tiles", 2.0)) * World.TILE_ARC_LENGTH * _zoom
    var height := _building_height(_placement_type) * _zoom
    var x := size.x * 0.5 + (center.x - _camera_x) * _zoom
    var y := _ground_screen_y(center.x)
    var valid := _is_ghost_valid()
    var tint := Color(0.3, 0.83, 0.62, 0.45) if valid else Color(0.91, 0.33, 0.28, 0.48)
    draw_rect(Rect2(Vector2(x - width * 0.5, y - height), Vector2(width, height)), tint)
    draw_rect(Rect2(Vector2(x - width * 0.5, y - height), Vector2(width, height)), tint.lightened(0.45), false, 2.0)

func _building_height(building_type: String) -> float:
    if building_type in ["habitat","research_lab","civic_hall","community_center"]:
        return 62.0
    if building_type in ["generator","farm","well","park","path"]:
        return 28.0
    if building_type in ["warehouse","quarry","ore_mine","smelter","workshop","medicine_lab"]:
        return 46.0
    return 38.0

func _building_color(building_type: String, daylight: float) -> Color:
    var color := Color(0.48,0.57,0.56)
    match building_type:
        "habitat": color = Color(0.48,0.62,0.66)
        "generator": color = Color(0.78,0.67,0.4)
        "farm": color = Color(0.38,0.62,0.42)
        "well": color = Color(0.36,0.6,0.72)
        "warehouse": color = Color(0.55,0.47,0.37)
        "woodcutter": color = Color(0.48,0.42,0.3)
        "quarry","ore_mine": color = Color(0.52,0.53,0.5)
        "smelter","workshop","sawmill": color = Color(0.62,0.46,0.37)
        "clinic","medicine_lab": color = Color(0.66,0.74,0.7)
        "school","research_lab": color = Color(0.53,0.58,0.78)
        "park","community_center": color = Color(0.35,0.58,0.42)
        "security_post","civic_hall": color = Color(0.54,0.54,0.68)
        "sanitation": color = Color(0.48,0.58,0.47)
        "path": color = Color(0.52,0.46,0.34)
    return color.lerp(color.darkened(0.28), 1.0 - daylight)
