extends ScrollContainer

## Scroll container that follows a finger (or a mouse drag) even when the gesture starts on
## a button. Buttons inside it must use MOUSE_FILTER_PASS so the gesture reaches us. A swipe
## also tells the buttons not to treat the release as a tap (see just_swiped()).

const DEADZONE := 10.0
const TAP_GRACE_MSEC := 350

var _pressing := false
var _swiping := false
var _axis := -1
var _start_position := Vector2.ZERO
var _start_scroll := Vector2.ZERO
var _last_move_msec := -100000


## True while a swipe is under way and shortly after it ends. Tap handlers should ignore
## the button release that finishes a swipe.
func just_swiped() -> bool:
    return _swiping and (_pressing or Time.get_ticks_msec() - _last_move_msec < TAP_GRACE_MSEC)


func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
        if event.pressed:
            _pressing = true
            _swiping = false
            _axis = -1
            _start_position = event.position
            _start_scroll = Vector2(scroll_horizontal, scroll_vertical)
        else:
            _pressing = false
        return
    var moved: bool = event is InputEventScreenDrag or (event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0)
    if not moved or not _pressing:
        return
    var delta: Vector2 = event.position - _start_position
    if _axis < 0:
        var can_horizontal := horizontal_scroll_mode != SCROLL_MODE_DISABLED
        var can_vertical := vertical_scroll_mode != SCROLL_MODE_DISABLED
        if can_horizontal and absf(delta.x) >= DEADZONE and absf(delta.x) >= absf(delta.y):
            _axis = 0
        elif can_vertical and absf(delta.y) >= DEADZONE and absf(delta.y) > absf(delta.x):
            _axis = 1
        else:
            return
        _swiping = true
    if _axis == 0:
        scroll_horizontal = int(_start_scroll.x - delta.x)
    else:
        scroll_vertical = int(_start_scroll.y - delta.y)
    _last_move_msec = Time.get_ticks_msec()
    accept_event()
