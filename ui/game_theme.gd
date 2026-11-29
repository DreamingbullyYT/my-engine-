extends RefCounted
class_name DreamGameTheme

const TEXT := Color(0.9, 0.95, 0.9)
const TEXT_DIM := Color(0.58, 0.65, 0.64)
const ACCENT := Color(1.0, 0.82, 0.38)
const GOOD := Color(0.5, 0.9, 0.55)
const WARN := Color(1.0, 0.78, 0.3)
const BAD := Color(1.0, 0.4, 0.34)
const PANEL := Color(0.035, 0.075, 0.095, 0.94)

## Minimum touch target in logical pixels. The 960x540 base is roughly 0.77 dp
## per logical pixel on a 1080p phone, so 56 logical px is about 43 dp.
const TOUCH_MIN := 56.0


static func apply_panel(panel: Control, strong: bool = false) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = PANEL if strong else Color(0.045, 0.09, 0.105, 0.86)
    style.border_color = Color(0.26, 0.43, 0.42, 0.9)
    style.set_border_width_all(1)
    style.set_corner_radius_all(12)
    style.content_margin_left = 10.0
    style.content_margin_right = 10.0
    style.content_margin_top = 8.0
    style.content_margin_bottom = 8.0
    panel.add_theme_stylebox_override("panel", style)


static func apply_button(button: Button, primary: bool = false) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.15, 0.35, 0.34, 0.98) if primary else Color(0.085, 0.16, 0.19, 0.98)
    normal.border_color = Color(0.35, 0.63, 0.54, 0.9) if primary else Color(0.22, 0.39, 0.4, 0.9)
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(10)
    normal.content_margin_left = 12.0
    normal.content_margin_right = 12.0
    normal.content_margin_top = 8.0
    normal.content_margin_bottom = 8.0
    var hover := normal.duplicate()
    hover.bg_color = normal.bg_color.lightened(0.13)
    var pressed := normal.duplicate()
    pressed.bg_color = normal.bg_color.darkened(0.16)
    var disabled := normal.duplicate()
    disabled.bg_color = Color(0.07, 0.1, 0.12, 0.9)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("disabled", disabled)
    button.add_theme_color_override("font_color", TEXT)
    button.add_theme_color_override("font_disabled_color", TEXT_DIM)
    button.add_theme_font_size_override("font_size", 16)
    button.custom_minimum_size.y = TOUCH_MIN


static func apply_card(button: Button) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.07, 0.13, 0.16, 0.98)
    normal.border_color = Color(0.22, 0.39, 0.4, 0.9)
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(10)
    var hover := normal.duplicate()
    hover.bg_color = normal.bg_color.lightened(0.1)
    var pressed := normal.duplicate()
    pressed.bg_color = normal.bg_color.darkened(0.2)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func apply_label(label: Label, size: int = 15, color: Color = TEXT) -> void:
    label.add_theme_color_override("font_color", color)
    label.add_theme_font_size_override("font_size", size)
