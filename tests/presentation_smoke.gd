extends SceneTree

const World = preload("res://world/home_world_definition.gd")

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    await process_frame
    var view_script: Script = load("res://rendering/world_view.gd")
    if view_script == null:
        push_error("WorldView failed to load; inspect the preceding Godot parser diagnostic.")
        quit(1)
        return
    var view = view_script.new()
    root.add_child(view)
    await process_frame
    view.size = Vector2(960, 540)
    var buildings: Array = [{"id":"home-1","type":"habitat","angle":World.tile_to_angle(-8.0),"width_tiles":5.0,"workers":0,"operational":true}]
    var citizens: Array = [{"id":"citizen-1","home_id":"home-1","job_building_id":"","position_angle":World.CITY_CENTER_ANGLE}]
    var catalog := {"habitat":{"width_tiles":5.0}}
    view.set_world(buildings, citizens, catalog, 0.25)
    _check(view.get_presentation_context() == view_script.PresentationContext.CITY_LOCAL, "new world view begins in city context")
    view.begin_placement("habitat")
    _check(view.is_placing(), "touch placement mode can be entered")
    _check(view.get_camera_zoom() > 0.0, "camera has a valid local zoom")
    view.cancel_placement()
    _check(not view.is_placing(), "placement mode can be safely cancelled")
    view.set_presentation_context(view_script.PresentationContext.SPACE_CONTEXT)
    _check(view.get_presentation_context() == view_script.PresentationContext.SPACE_CONTEXT, "future space UI receives an explicit presentation context")
    view.set_presentation_context(view_script.PresentationContext.CITY_LOCAL)
    _check(view.get_presentation_context() == view_script.PresentationContext.CITY_LOCAL, "return to city restores the city presentation context")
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
