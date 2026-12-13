extends Control
## La barre de segments d'une créature (4) ou d'un gardien (6).
## Un segment s'éteint à chaque bonne réponse ; une erreur n'y change rien.

const SEGMENT_SIZE := Vector2(46.0, 26.0)
const GAP := 8.0

var total: int = 4
var removed: int = 0

var _full: StyleBoxFlat
var _empty: StyleBoxFlat


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full = _make_style(Color(0.35, 0.86, 0.45), Color.WHITE)
	_empty = _make_style(Color(0.10, 0.16, 0.26, 0.45), Color(1, 1, 1, 0.55))
	setup(4)


func setup(p_total: int) -> void:
	total = maxi(p_total, 1)
	removed = 0
	custom_minimum_size = Vector2(total * SEGMENT_SIZE.x + (total - 1) * GAP, SEGMENT_SIZE.y)
	size = custom_minimum_size
	queue_redraw()


## Éteint les segments jusqu'à `count` retirés, avec un petit effet sur le dernier.
func set_removed(count: int) -> void:
	var previous := removed
	removed = clampi(count, 0, total)
	queue_redraw()

	if removed > previous:
		pivot_offset = size / 2.0
		var tween := create_tween()
		tween.tween_property(self, "scale", Vector2(1.15, 1.15), 0.08)
		tween.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	for i in total:
		var rect := Rect2(Vector2(i * (SEGMENT_SIZE.x + GAP), 0.0), SEGMENT_SIZE)
		draw_style_box(_full if i < total - removed else _empty, rect)


func _make_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(10)
	style.set_border_width_all(3)
	style.border_color = border
	return style
