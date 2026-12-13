class_name PipView
extends Control
## Losange de vie / mana, dessiné plutôt qu'écrit avec une police.

var filled := true:
	set(value):
		filled = value
		queue_redraw()

func _ready() -> void:
	custom_minimum_size = Vector2(26, 26)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.40
	var pts := PackedVector2Array([
		Vector2(c.x, c.y - r),
		Vector2(c.x + r, c.y),
		Vector2(c.x, c.y + r),
		Vector2(c.x - r, c.y),
	])
	if filled:
		draw_colored_polygon(pts, Color(0.13, 0.82, 0.76))
	else:
		draw_colored_polygon(pts, Color(0.06, 0.24, 0.27, 0.85))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.76, 1.0, 0.96, 0.9), 2.0)
