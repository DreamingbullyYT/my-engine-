extends Control

## A labelled horizontal bar for needs and happiness factors. Colour is never the
## only signal: the percentage is always printed beside the bar.

const GameTheme = preload("res://ui/game_theme.gd")

var label_text: String = ""
var value: float = 0.0


func _init() -> void:
    custom_minimum_size = Vector2(0.0, 30.0)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(text_value: String, amount: float) -> void:
    label_text = text_value
    value = clampf(amount, 0.0, 1.0)
    queue_redraw()


func _draw() -> void:
    var font := get_theme_default_font()
    var bar_left := size.x * 0.46
    var bar_width := size.x - bar_left - 48.0
    draw_string(font, Vector2(0.0, size.y - 8.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, bar_left - 6.0, 15, GameTheme.TEXT)
    draw_rect(Rect2(bar_left, 8.0, bar_width, size.y - 16.0), Color(0.07, 0.12, 0.14, 1.0))
    var color := GameTheme.GOOD if value >= 0.6 else (GameTheme.WARN if value >= 0.3 else GameTheme.BAD)
    draw_rect(Rect2(bar_left + 1.0, 9.0, maxf(0.0, (bar_width - 2.0) * value), size.y - 18.0), color)
    draw_string(font, Vector2(size.x - 44.0, size.y - 8.0), "%d%%" % int(round(value * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, 44.0, 15, GameTheme.TEXT)
