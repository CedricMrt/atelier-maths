extends Control
## Le mana : 5 cristaux, un par gardien vaincu. Il ne se dépense jamais ; à 5/5 il reste plein.

const GEM := 40.0
const GAP := 8.0
const COUNT := 5

var value: int = 0:
	set(v):
		value = clampi(v, 0, COUNT)
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(COUNT * GEM + (COUNT - 1) * GAP, GEM)


## Remplit un cristal de plus avec un petit éclat (victoire sur un gardien).
func fill_to(new_value: int) -> void:
	value = new_value
	pivot_offset = size / 2.0
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.2, 1.2), 0.12)
	tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	for i in COUNT:
		var center := Vector2(i * (GEM + GAP) + GEM / 2.0, GEM / 2.0)
		var r := GEM / 2.0 - 2.0
		var points := PackedVector2Array([
			center + Vector2(0, -r),
			center + Vector2(r * 0.8, 0),
			center + Vector2(0, r),
			center + Vector2(-r * 0.8, 0),
		])

		if i < value:
			draw_colored_polygon(points, Color(0.25, 0.88, 0.88))
			draw_colored_polygon(PackedVector2Array([points[0], points[1], center]), Color(0.75, 1.0, 1.0, 0.6))
		else:
			draw_colored_polygon(points, Color(0.08, 0.16, 0.28, 0.45))

		var outline := points.duplicate()
		outline.append(points[0])
		draw_polyline(outline, Color.WHITE if i < value else Color(1, 1, 1, 0.55), 3.0, true)
