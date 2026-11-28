extends SceneTree

const World = preload("res://world/home_world_definition.gd")

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    await process_frame
    var view_script: Script = load("res://rendering/world_view.gd")
    if view_script == null or not view_script.can_instantiate():
        push_error("WorldView failed to load; inspect the preceding Godot parser diagnostic.")
        quit(1)
        return
    var view = view_script.new()
    view.size = Vector2(960, 540)
    root.add_child(view)
    await process_frame
    var buildings: Array = [{"id":"home-1","type":"habitat","angle":World.tile_to_angle(-8.0),"width_tiles":5.0,"workers":0,"operational":true}]
    var citizens: Array = [{"id":"citizen-1","home_id":"home-1","job_building_id":"","position_angle":World.CITY_CENTER_ANGLE}]
    var catalog := {"habitat":{"width_tiles":5.0}}
    var sample_cells: Array = [{"sector":-8,"depth":1,"excavated":true,"deposit_resource":"","deposit_remaining":0.0}]
    view.set_world(buildings, citizens, catalog, 0.25, sample_cells)
    _check(view.get_underground_cell_count() == 1, "world view consumes underground cell read models without owning terrain state")
    _check(view.get_presentation_context() == 0, "new world view begins in city context")
    view.begin_placement("habitat")
    _check(view.is_placing(), "touch placement mode can be entered")
    _check(view.get_camera_zoom() > 0.0, "camera has a valid local zoom")
    view.cancel_placement()
    _check(not view.is_placing(), "placement mode can be safely cancelled")
    view.set_presentation_context(1)
    _check(view.get_presentation_context() == 1, "future space UI receives an explicit presentation context")
    view.set_presentation_context(0)
    _check(view.get_presentation_context() == 0, "return to city restores the city presentation context")
    view.queue_free()
    await process_frame
    if failures.is_empty():
        print("PRESENTATION_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        quit(1)

func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
