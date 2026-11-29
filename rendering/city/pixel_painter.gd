extends RefCounted

## Draws blocky "pixel" shapes in a local frame where u runs along the ground and
## v runs up from it. The caller positions the frame on the canvas with
## set_frame(), so the same art code works for the world view (rotated to stay
## perpendicular to the radial surface) and for flat UI previews.
## Presentation only: it reads positions, it never changes simulation data.

var canvas: CanvasItem
var alpha: float = 1.0
var tint: Color = Color(1.0, 1.0, 1.0, 1.0)
var night: float = 0.0
var time: float = 0.0
## Extra downward offset (in units) used to follow the surface curvature.
var v_drop: float = 0.0

var _anchor_u: float = 0.0
var _xform: Transform2D = Transform2D.IDENTITY
var _lights: Array = []


func begin(canvas_item: CanvasItem) -> void:
    canvas = canvas_item
    _lights.clear()
    set_frame(Vector2.ZERO, 0.0, 1.0, 0.0)


## Places local u = anchor_u at canvas `position`, rotated by `rotation` radians
## (clockwise, y down) and scaled by `scale` canvas pixels per unit.
func set_frame(position: Vector2, rotation: float, scale: float, anchor_u: float = 0.0) -> void:
    _anchor_u = anchor_u
    _xform = Transform2D(rotation, Vector2(scale, scale), 0.0, position)
    canvas.draw_set_transform_matrix(_xform)


func reset_frame() -> void:
    canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func rect(u: float, v: float, w: float, h: float, color: Color) -> void:
    canvas.draw_rect(Rect2(Vector2(u - _anchor_u, -v - h + v_drop), Vector2(w, h)), _shaded(color))


## Filled polygon given as (u, v) points, used for roofs, panels and spokes.
func poly(points: Array, color: Color) -> void:
    var projected := PackedVector2Array()
    for point in points:
        var local: Vector2 = point
        projected.append(Vector2(local.x - _anchor_u, -local.y + v_drop))
    canvas.draw_colored_polygon(projected, _shaded(color))


func outline(u: float, v: float, w: float, h: float, color: Color, thickness: float = 1.0) -> void:
    rect(u, v, w, thickness, color)
    rect(u, v + h - thickness, w, thickness, color)
    rect(u, v, thickness, h, color)
    rect(u + w - thickness, v, thickness, h, color)


## Thin line as a quad, used for spokes, cables and rails.
func line(from: Vector2, to: Vector2, thickness: float, color: Color) -> void:
    var direction := (to - from).normalized()
    var normal := Vector2(-direction.y, direction.x) * thickness * 0.5
    poly([from + normal, to + normal, to - normal, from - normal], color)


## Marks a window or lamp that should glow after the night tint is applied.
func light(u: float, v: float, w: float, h: float, color: Color) -> void:
    if night < 0.25:
        return
    var strength := clampf((night - 0.25) / 0.5, 0.0, 1.0)
    var glow := Color(color.r, color.g, color.b, color.a * strength * alpha)
    _lights.append([Rect2(Vector2(u - _anchor_u, -v - h + v_drop), Vector2(w, h)), glow, _xform])


func flush_lights() -> void:
    for entry in _lights:
        canvas.draw_set_transform_matrix(entry[2])
        canvas.draw_rect(entry[0], entry[1])
    _lights.clear()
    canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func light_count() -> int:
    return _lights.size()


func _shaded(color: Color) -> Color:
    return Color(color.r * tint.r, color.g * tint.g, color.b * tint.b, color.a * tint.a * alpha)
