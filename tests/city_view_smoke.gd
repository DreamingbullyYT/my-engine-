extends SceneTree

## World view behaviour: core-centred camera, square-tile hit boxes with stacking,
## tap-to-place with roof detection. Presentation reads colony data and never owns it.

const World = preload("res://world/home_world_definition.gd")

var checks := 0
var failures: Array[String] = []
var _selected: Array[String] = []
var _confirmed: Array = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await process_frame
    var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://colony/data/buildings.json"))["buildings"]
    var view_script: Script = load("res://rendering/world_view.gd")
    if view_script == null or not view_script.can_instantiate():
        push_error("WorldView failed to load; inspect the preceding Godot parser diagnostic.")
        quit(1)
        return
    var view = view_script.new()
    view.size = Vector2(960, 540)
    root.add_child(view)
    await process_frame

    var buildings: Array = [
        _building("habitat-low", "habitat", -12.0, 0, catalog),
        _building("habitat-high", "habitat", -12.0, 4, catalog),
        _building("warehouse-1", "warehouse", -6.0, 0, catalog),
        _building("farm-1", "farm", 0.0, 0, catalog),
        _building("park-1", "park", 12.0, 0, catalog),
    ]
    view.set_world(buildings, [], catalog, 0.25, [])
    view.building_selected.connect(func(id: String) -> void: _selected.append(id))
    view.placement_confirmed.connect(func(angle: float, type_name: String, elevation: int) -> void: _confirmed.append([angle, type_name, elevation]))
    await process_frame

    # Camera pivots around the world core: the tangent point sits on the ground line
    # and distant ground bends away on a circle centred on the core.
    var zoom: float = view.get_camera_zoom()
    var origin: Vector2 = view._frame_origin()
    view.focus_arc(0.0)
    var centre_frame: Dictionary = view._surface_frame(0.0)
    _check(centre_frame["position"].is_equal_approx(origin) and absf(float(centre_frame["rotation"])) < 0.000001, "camera tangent point is level with the surface at the screen centre")
    var core: Vector2 = origin + Vector2(0.0, World.RADIUS * zoom)
    var far_left: Dictionary = view._surface_frame(-900.0)
    var far_right: Dictionary = view._surface_frame(900.0)
    _check(absf((far_left["position"] - core).length() - World.RADIUS * zoom) < 0.5, "surface points lie on a circle around the world core")
    _check(float(far_left["rotation"]) < 0.0 and float(far_right["rotation"]) > 0.0 and absf(float(far_left["rotation"]) + float(far_right["rotation"])) < 0.000001, "ground tilts symmetrically away from the camera on both sides")
    view.focus_arc(300.0)
    _check(view._surface_frame(300.0)["position"].is_equal_approx(origin), "panning keeps the camera level on the surface under it")

    # Square hit boxes: stacked buildings are separate tiles at their own elevation.
    var tile := World.TILE_ARC_LENGTH
    var centre_arc: float = (World.tile_to_angle(-12.0) - World.CITY_CENTER_ANGLE) * World.RADIUS
    view.focus_arc(centre_arc)
    _selected.clear()
    view.handle_tap_at(origin + Vector2(0.0, -2.0 * tile * zoom))
    _check(_selected == ["habitat-low"], "tapping the lower tile selects the lower building")
    _selected.clear()
    view.handle_tap_at(origin + Vector2(0.0, -6.0 * tile * zoom))
    _check(_selected == ["habitat-high"], "tapping the stacked tile selects the building on top")
    _selected.clear()
    view.handle_tap_at(origin + Vector2(1.8 * tile * zoom, -2.0 * tile * zoom))
    _check(_selected == ["habitat-low"], "the hit box spans the full width of the square footprint")
    _selected.clear()
    view.handle_tap_at(origin + Vector2(2.6 * tile * zoom, -2.0 * tile * zoom))
    _check(_selected.is_empty(), "taps outside the footprint select nothing")
    _selected.clear()
    view.handle_tap_at(origin + Vector2(0.0, -9.5 * tile * zoom))
    _check(_selected.is_empty(), "air above the stack selects nothing")

    # Tap-to-place: tapping a roof stacks, tapping ground builds on the ground.
    view.begin_placement("habitat")
    view.handle_tap_at(origin + Vector2(0.0, -8.5 * tile * zoom))
    _check(view.get_ghost_elevation() == 8 and view.is_ghost_valid(), "tapping a stackable roof places the ghost on that roof")
    _check(is_equal_approx(view.get_ghost_angle(), World.tile_to_angle(-12.0)), "stacked ghost aligns with the roof below")
    view.focus_arc((World.tile_to_angle(20.0) - World.CITY_CENTER_ANGLE) * World.RADIUS)
    view.handle_tap_at(origin + Vector2(0.0, -0.5 * tile * zoom))
    _check(view.get_ghost_elevation() == 0 and view.is_ghost_valid(), "tapping open ground builds on the ground")
    view.focus_arc((World.tile_to_angle(12.0) - World.CITY_CENTER_ANGLE) * World.RADIUS)
    view.handle_tap_at(origin + Vector2(0.0, -3.5 * tile * zoom))
    _check(not view.is_ghost_valid(), "an open-air building does not give a valid stacking spot")
    view.focus_arc(centre_arc)
    view.handle_tap_at(origin + Vector2(0.0, -8.5 * tile * zoom))
    _confirmed.clear()
    view.handle_tap_at(origin + Vector2(0.0, -10.0 * tile * zoom))
    _check(_confirmed.size() == 1 and int(_confirmed[0][2]) == 8 and String(_confirmed[0][1]) == "habitat", "confirming a stacked ghost reports the elevation")
    view.cancel_placement()
    _check(not view.is_placing() and view.get_ghost_elevation() == 0, "cancel clears the stacked ghost")

    # The colony supplies the final rule through the validator, with elevation.
    var asked: Array = []
    view.set_placement_validator(func(type_name: String, angle: float, elevation: int) -> bool:
        asked.append([type_name, elevation])
        return elevation == 0)
    view.begin_placement("habitat")
    view.handle_tap_at(origin + Vector2(0.0, -8.5 * tile * zoom))
    _check(not asked.is_empty() and not view.is_ghost_valid(), "placement defers to the colony validator for stacked spots")
    view.cancel_placement()

    for i in range(3):
        await process_frame
    view.queue_free()
    await process_frame
    if failures.is_empty():
        print("CITY_VIEW_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("CITY_VIEW_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _building(id: String, type_name: String, tile: float, elevation: int, catalog: Dictionary) -> Dictionary:
    var definition: Dictionary = catalog[type_name]
    return {
        "id": id, "type": type_name, "angle": World.tile_to_angle(tile),
        "width_tiles": float(definition.get("width_tiles", 3)), "height_tiles": int(definition.get("height_tiles", 1)),
        "elevation_tiles": elevation, "supports_stacking": bool(definition.get("supports_stacking", false)),
        "workers": 0, "operational": true, "condition": 1.0
    }


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
