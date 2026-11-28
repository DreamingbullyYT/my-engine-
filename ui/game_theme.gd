extends RefCounted
class_name DreamGameTheme

static func apply_panel(panel: Control, strong: bool = false) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.035, 0.075, 0.095, 0.94) if strong else Color(0.045, 0.09, 0.105, 0.86)
    style.border_color = Color(0.26, 0.43, 0.42, 0.9)
    style.set_border_width_all(1)
    style.set_corner_radius_all(13)
    style.content_margin_left = 12.0
    style.content_margin_right = 12.0
    style.content_margin_top = 9.0
    style.content_margin_bottom = 9.0
    panel.add_theme_stylebox_override("panel", style)

static func apply_button(button: Button, primary: bool = false) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.15, 0.35, 0.34, 0.98) if primary else Color(0.085, 0.16, 0.19, 0.98)
    normal.border_color = Color(0.35, 0.63, 0.54, 0.9) if primary else Color(0.22, 0.39, 0.4, 0.9)
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(9)
    normal.content_margin_left = 10.0
    normal.content_margin_right = 10.0
    normal.content_margin_top = 7.0
    normal.content_margin_bottom = 7.0
    var hover := normal.duplicate()
    hover.bg_color = normal.bg_color.lightened(0.13)
    var pressed := normal.duplicate()
    pressed.bg_color = normal.bg_color.darkened(0.16)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("disabled", normal)
    button.add_theme_color_override("font_color", Color(0.92, 0.95, 0.89))
    button.add_theme_color_override("font_disabled_color", Color(0.55, 0.61, 0.58))
    button.add_theme_font_size_override("font_size", 14)
    button.custom_minimum_size.y = 42.0

static func apply_label(label: Label, size: int = 14, color: Color = Color(0.88, 0.93, 0.88)) -> void:
    label.add_theme_color_override("font_color", color)
    label.add_theme_font_size_override("font_size", size)
