extends Node

signal application_paused
signal application_resumed

var _was_paused := false

func _ready() -> void:
    get_tree().auto_accept_quit = false
    get_tree().root.focus_entered.connect(_on_focus_entered)
    get_tree().root.focus_exited.connect(_on_focus_exited)

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        SaveService.save_now()
        get_tree().quit()
    elif what == NOTIFICATION_APPLICATION_PAUSED:
        _pause_safely()
    elif what == NOTIFICATION_APPLICATION_RESUMED:
        _resume_safely()

func _on_focus_exited() -> void:
    _pause_safely()

func _on_focus_entered() -> void:
    _resume_safely()

func _pause_safely() -> void:
    if _was_paused:
        return
    _was_paused = true
    ColonySimulation.set_paused(true)
    SaveService.save_now()
    application_paused.emit()

func _resume_safely() -> void:
    if not _was_paused:
        return
    _was_paused = false
    ColonySimulation.set_paused(false)
    application_resumed.emit()
