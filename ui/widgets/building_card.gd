extends Button

## One tappable card in the build bar: live pixel preview, name and cost.
## It never changes colony state; it only reports that it was pressed.

const GameTheme = preload("res://ui/game_theme.gd")
const PainterScript = preload("res://rendering/city/pixel_painter.gd")
const BuildingArtScript = preload("res://rendering/city/building_art.gd")
const PixelIconScript = preload("res://ui/widgets/pixel_icon.gd")

const CARD_SIZE := Vector2(122.0, 96.0)
const PREVIEW_HEIGHT := 50.0

var building_type: String = ""
var display_name: String = ""
var width_units: float = 36.0
var height_tiles_value: int = -1
## Entries: {"kind": icon id, "amount": int, "ok": bool}
var costs: Array = []
var affordable: bool = true
var active: bool = false

var _painter = PainterScript.new()


func _init() -> void:
    custom_minimum_size = CARD_SIZE
    focus_mode = Control.FOCUS_NONE
    # PASS lets a swipe that starts on a card reach the scroll container behind it.
    mouse_filter = Control.MOUSE_FILTER_PASS
    clip_text = true
    GameTheme.apply_card(self)


func setup(type_name: String, label: String, cost_entries: Array, width_tiles: float, height_tiles: int = -1) -> void:
    building_type = type_name
    display_name = label
    costs = cost_entries
    width_units = width_tiles * 12.0
    height_tiles_value = height_tiles
    affordable = true
    for entry in costs:
        if not bool(entry.get("ok", true)):
            affordable = false
    queue_redraw()


func set_active(value: bool) -> void:
    if active == value:
        return
    active = value
    queue_redraw()


func _draw() -> void:
    if active:
        draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)), GameTheme.ACCENT, false, 3.0)
    var art_height := BuildingArtScript.height_of(building_type, height_tiles_value) + 6.0
    var scale_value := minf((PREVIEW_HEIGHT - 4.0) / art_height, (size.x - 16.0) / width_units)
    scale_value = clampf(scale_value, 0.5, 1.6)
    var baseline := Vector2(size.x * 0.5, PREVIEW_HEIGHT)
    _painter.begin(self)
    _painter.night = 0.0
    _painter.time = 0.0
    _painter.alpha = 1.0 if affordable else 0.45
    _painter.tint = Color(1.0, 1.0, 1.0, 1.0)
    _painter.set_frame(baseline, 0.0, scale_value, width_units * 0.5)
    BuildingArtScript.paint(_painter, building_type, {"width": width_units, "height_tiles": height_tiles_value, "workers": 1, "slots": 0, "time": 0.0, "seed": 5})
    _painter.reset_frame()

    var font := get_theme_default_font()
    var name_color := GameTheme.TEXT if affordable else GameTheme.TEXT_DIM
    var name_size := 14
    while name_size > 10 and font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_size).x > size.x - 8.0:
        name_size -= 1
    draw_string(font, Vector2(4.0, PREVIEW_HEIGHT + 17.0), display_name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8.0, name_size, name_color)
    var total := 0.0
    for entry in costs:
        total += 18.0 + font.get_string_size(str(int(entry.get("amount", 0))), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x + 5.0
    var cursor := floorf((size.x - total + 5.0) * 0.5)
    for entry in costs:
        var color := GameTheme.GOOD if bool(entry.get("ok", true)) else GameTheme.BAD
        PixelIconScript.paint(self, String(entry.get("kind", "metal")), Vector2(cursor, PREVIEW_HEIGHT + 22.0), 1.5)
        var amount_text := str(int(entry.get("amount", 0)))
        draw_string(font, Vector2(cursor + 15.0, PREVIEW_HEIGHT + 34.0), amount_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, color)
        cursor += 18.0 + font.get_string_size(amount_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x + 5.0
