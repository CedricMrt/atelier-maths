extends Control
## Les points à compter : une aide visuelle pour les additions et soustractions (jusqu'à 20).
## Addition : les points de a (turquoise) puis ceux de b (orange), sur des rangées de 10.
## Soustraction : tous les points de a, et les b derniers sont barrés.

const RADIUS := 13.0
const STEP := 36.0
const PER_ROW := 10

const COLOR_A := Color(0.10, 0.70, 0.72)
const COLOR_B := Color(1.0, 0.48, 0.10)
const COLOR_GONE := Color(0.55, 0.60, 0.68, 0.55)

var _visual: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `visual` : {a, b, op} (voir calc_generator.gd). Un dictionnaire vide efface les points.
func setup(visual: Dictionary) -> void:
	_visual = visual

	if visual.is_empty():
		custom_minimum_size = Vector2.ZERO
		queue_redraw()
		return

	var count := _count()
	var rows := int(ceil(float(count) / PER_ROW))
	var columns := mini(count, PER_ROW)
	custom_minimum_size = Vector2(columns * STEP, rows * STEP)
	queue_redraw()


func _count() -> int:
	if _visual.is_empty():
		return 0

	if _visual["op"] == "+":
		return int(_visual["a"]) + int(_visual["b"])

	return int(_visual["a"])


func _draw() -> void:
	if _visual.is_empty():
		return

	var a: int = _visual["a"]
	var b: int = _visual["b"]
	var adding: bool = _visual["op"] == "+"

	for i in _count():
		var center := Vector2((i % PER_ROW) * STEP + STEP / 2.0, (i / PER_ROW) * STEP + STEP / 2.0)

		if adding:
			draw_circle(center, RADIUS, COLOR_A if i < a else COLOR_B)
		elif i < a - b:
			draw_circle(center, RADIUS, COLOR_A)
		else:
			draw_circle(center, RADIUS, COLOR_GONE)
			var cross := RADIUS * 0.7
			draw_line(center + Vector2(-cross, -cross), center + Vector2(cross, cross), Color(0.85, 0.25, 0.25), 4.0, true)
			draw_line(center + Vector2(-cross, cross), center + Vector2(cross, -cross), Color(0.85, 0.25, 0.25), 4.0, true)
