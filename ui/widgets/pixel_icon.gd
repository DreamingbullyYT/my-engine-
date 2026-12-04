extends Control

## Tiny 8x8 pixel icons drawn from text bitmaps, so the HUD needs no image files.
## Swap this widget's draw for the user's 32x32 textures later.

const ICONS: Dictionary = {
    "metal": {
        "rows": ["........", "..hhhh..", ".hggggd.", ".dddddd.", "hhhhhhhh", "gggggggd", "dddddddd", "........"],
        "colors": {"h": Color(0.88, 0.92, 0.97), "g": Color(0.64, 0.72, 0.82), "d": Color(0.4, 0.47, 0.58)}
    },
    "food": {
        "rows": ["....l...", "...ll...", ".rrrlrr.", "rrhrrrrr", "rrrrrrrr", "rrrrrrrd", ".rrrrrd.", "..rddd.."],
        "colors": {"l": Color(0.4, 0.78, 0.3), "r": Color(0.92, 0.28, 0.24), "h": Color(1.0, 0.7, 0.66), "d": Color(0.62, 0.16, 0.16)}
    },
    "water": {
        "rows": ["...b....", "...b....", "..bbb...", ".bbhbb..", "bbhbbbb.", "bbbbbbb.", ".bbbbbd.", "..ddd..."],
        "colors": {"b": Color(0.38, 0.7, 0.96), "h": Color(0.9, 0.97, 1.0), "d": Color(0.2, 0.42, 0.74)}
    },
    "energy": {
        "rows": ["....yy..", "...yy...", "..yyy...", ".yyyyyy.", "...yyy..", "...yy...", "..yy....", "..y....."],
        "colors": {"y": Color(1.0, 0.85, 0.25)}
    },
    "credits": {
        "rows": ["..yyyy..", ".yyhhyy.", "yyhyyyyd", "yyhyyyyd", "yyhyyyyd", "yyyyyydd", ".yyddyd.", "..dddd.."],
        "colors": {"y": Color(0.98, 0.8, 0.28), "h": Color(1.0, 0.95, 0.62), "d": Color(0.7, 0.5, 0.14)}
    },
    "timber": {
        "rows": ["..bbbb..", ".bwwwwb.", "bwwkkwwb", "bwkwwkwb", "bwkwwkwb", "bwwkkwwb", ".bwwwwb.", "..bbbb.."],
        "colors": {"b": Color(0.36, 0.24, 0.15), "w": Color(0.8, 0.62, 0.4), "k": Color(0.58, 0.4, 0.24)}
    },
    "stone": {
        "rows": ["........", "...hhh..", "..hggggd", ".hggggdd", "hggggddd", "ggggdddd", "gdddddd.", "........"],
        "colors": {"h": Color(0.86, 0.86, 0.88), "g": Color(0.66, 0.66, 0.7), "d": Color(0.44, 0.44, 0.5)}
    },
    "knowledge": {
        "rows": ["........", ".bbbbbb.", "bwwbwwwb", "bwwbwwwb", "bwwbwwwb", "bwwbwwwb", ".bbbbbb.", "........"],
        "colors": {"b": Color(0.3, 0.36, 0.7), "w": Color(0.92, 0.94, 1.0)}
    },
    "people": {
        "rows": ["..ssss..", "..ssss..", "...ss...", ".cccccc.", ".cccccc.", ".cc..cc.", ".pp..pp.", "........"],
        "colors": {"s": Color(0.96, 0.8, 0.64), "c": Color(0.32, 0.58, 0.92), "p": Color(0.22, 0.27, 0.42)}
    },
    "happy": {
        "rows": ["..yyyy..", ".yyyyyy.", "yykyykyy", "yyyyyyyy", "ykyyyyky", "yykkkkyy", ".yyyyyy.", "..yyyy.."],
        "colors": {"y": Color(1.0, 0.84, 0.3), "k": Color(0.28, 0.2, 0.1)}
    },
    "day": {
        "rows": ["y..yy..y", "..yyyy..", ".yyyyyy.", "yyyyyyyy", "yyyyyyyy", ".yyyyyy.", "..yyyy..", "y..yy..y"],
        "colors": {"y": Color(1.0, 0.86, 0.35)}
    },
    "menu": {
        "rows": ["........", ".gggggg.", "........", ".gggggg.", "........", ".gggggg.", "........", "........"],
        "colors": {"g": Color(0.9, 0.93, 0.97)}
    },
    "close": {
        "rows": ["gg....gg", "ggg..ggg", ".gggggg.", "..gggg..", "..gggg..", ".gggggg.", "ggg..ggg", "gg....gg"],
        "colors": {"g": Color(0.9, 0.93, 0.97)}
    },
    "warning": {
        "rows": ["...yy...", "...yy...", "..yyyy..", "..yyky..", ".yyyyyy.", ".yyykyy.", "yyyyyyyy", "yyykkyyy"],
        "colors": {"y": Color(1.0, 0.78, 0.2), "k": Color(0.2, 0.15, 0.08)}
    },
    "check": {
        "rows": ["........", ".......g", "......gg", "g....gg.", "gg..gg..", ".gggg...", "..gg....", "........"],
        "colors": {"g": Color(0.45, 0.95, 0.55)}
    },
    "pickaxe": {
        "rows": [".gggggg.", "g.ggggg.", "..ggd.gg", "...wd..g", "..w.....", ".w......", "w.......", "........"],
        "colors": {"g": Color(0.78, 0.82, 0.9), "d": Color(0.5, 0.55, 0.65), "w": Color(0.66, 0.46, 0.26)}
    },
    "cart": {
        "rows": ["........", "bbbbbbb.", "b.....b.", ".wwwwww.", ".wwwwww.", "..wwww..", "..k..k..", "........"],
        "colors": {"b": Color(0.7, 0.74, 0.8), "w": Color(0.68, 0.46, 0.26), "k": Color(0.15, 0.15, 0.18)}
    }
}

@export var kind: String = "metal":
    set(value):
        kind = value
        queue_redraw()

var tint: Color = Color(1.0, 1.0, 1.0, 1.0):
    set(value):
        tint = value
        queue_redraw()


func _init() -> void:
    custom_minimum_size = Vector2(24.0, 24.0)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


## Draws an icon into any CanvasItem, e.g. a button that paints its own contents.
static func paint(canvas: CanvasItem, icon_kind: String, position_value: Vector2, scale_value: float, modulate_color: Color = Color(1.0, 1.0, 1.0, 1.0)) -> void:
    if not ICONS.has(icon_kind):
        return
    var icon: Dictionary = ICONS[icon_kind]
    var rows: Array = icon["rows"]
    var colors: Dictionary = icon["colors"]
    for row_index in range(rows.size()):
        var row := String(rows[row_index])
        for column in range(row.length()):
            var key := row.substr(column, 1)
            if not colors.has(key):
                continue
            var color: Color = colors[key]
            canvas.draw_rect(Rect2(position_value + Vector2(float(column), float(row_index)) * scale_value, Vector2(scale_value, scale_value)),
                Color(color.r * modulate_color.r, color.g * modulate_color.g, color.b * modulate_color.b, color.a * modulate_color.a))


func _draw() -> void:
    var scale_value := maxf(1.0, floorf(minf(size.x, size.y) / 8.0))
    var origin := (size - Vector2(8.0, 8.0) * scale_value) * 0.5
    paint(self, kind, Vector2(floorf(origin.x), floorf(origin.y)), scale_value, tint)
