extends Control
## Le décor 2D d'une zone : ciel, soleil, collines et sol d'herbe, avec quelques éléments propres à la zone.
## C'est un décor provisoire dessiné par code, en attendant les vraies illustrations du cahier des charges
## (le jour venu, une image plein écran la remplacera sans rien changer au reste).

const Zones = preload("res://scripts/data/zones.gd")

var _zone: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func setup(zone_id: String) -> void:
	_zone = Zones.get_zone(zone_id)
	queue_redraw()


func _draw() -> void:
	if _zone.is_empty():
		return

	var w := size.x
	var h := size.y
	var horizon := h * 0.74
	var top: Color = _zone["sky_top"]
	var bottom: Color = _zone["sky_bottom"]
	var hill: Color = _zone["hill"]
	var ground: Color = _zone["ground"]

	# Ciel en dégradé.
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, horizon), Vector2(0, horizon)]),
		PackedColorArray([top, top, bottom, bottom]),
	)

	# Soleil (ou lune) doux.
	draw_circle(Vector2(w * 0.82, h * 0.16), h * 0.07, Color(1, 1, 1, 0.55))
	draw_circle(Vector2(w * 0.82, h * 0.16), h * 0.045, Color(1.0, 0.97, 0.80, 0.95))

	# Deux rangées de collines.
	_hills(w, horizon, h * 0.16, 0.9, hill.lightened(0.18), 1.3)
	_hills(w, horizon + h * 0.02, h * 0.10, 2.3, hill, 2.1)

	_decor(String(_zone["id"]), w, h, horizon)

	# Sol de premier plan.
	draw_rect(Rect2(0, horizon + h * 0.05, w, h), ground)
	draw_rect(Rect2(0, horizon + h * 0.05, w, 6), ground.lightened(0.18))


func _hills(w: float, base: float, amplitude: float, phase: float, color: Color, frequency: float) -> void:
	var points := PackedVector2Array()
	var steps := 48

	for i in steps + 1:
		var x := w * i / steps
		var y := base - amplitude * (0.55 + 0.45 * sin(phase + x / w * TAU * frequency / 2.0))
		points.append(Vector2(x, y))

	points.append(Vector2(w, base + 40))
	points.append(Vector2(0, base + 40))
	draw_colored_polygon(points, color)


## Quelques silhouettes qui donnent son caractère à la zone.
func _decor(zone_id: String, w: float, h: float, horizon: float) -> void:
	var dark: Color = _zone["hill"].darkened(0.35)

	match zone_id:
		"village":
			for x in [0.10, 0.31, 0.52, 0.73]:
				var base := Vector2(w * x, horizon - h * 0.02)
				var house := Rect2(base + Vector2(-34, -44), Vector2(68, 44))
				draw_rect(house, Color(0.93, 0.85, 0.70))
				draw_colored_polygon(
					PackedVector2Array([base + Vector2(-44, -44), base + Vector2(0, -80), base + Vector2(44, -44)]),
					Color(0.78, 0.32, 0.26),
				)
				draw_rect(Rect2(base + Vector2(-8, -24), Vector2(16, 24)), Color(0.45, 0.30, 0.20))
		"foret":
			for x in [0.06, 0.18, 0.40, 0.58, 0.68, 0.90]:
				var base := Vector2(w * x, horizon - h * 0.01)
				draw_rect(Rect2(base + Vector2(-7, -30), Vector2(14, 30)), Color(0.40, 0.28, 0.18))

				for level in 3:
					var y := -30.0 - level * 34.0
					var half := 52.0 - level * 12.0
					draw_colored_polygon(
						PackedVector2Array([base + Vector2(-half, y), base + Vector2(0, y - 56), base + Vector2(half, y)]),
						Color(0.16, 0.42, 0.24).lightened(level * 0.06),
					)
		"grotte":
			for x in [0.08, 0.22, 0.46, 0.62, 0.88]:
				var base := Vector2(w * x, horizon)
				var tall := 70.0 + 40.0 * fmod(x * 13.0, 1.0)
				draw_colored_polygon(
					PackedVector2Array([base + Vector2(-22, 0), base + Vector2(-8, -tall), base + Vector2(10, -tall * 0.8), base + Vector2(24, 0)]),
					Color(0.55, 0.85, 0.95, 0.9),
				)
				draw_colored_polygon(
					PackedVector2Array([base + Vector2(-8, -tall), base + Vector2(10, -tall * 0.8), base + Vector2(0, 0)]),
					Color(0.85, 0.98, 1.0, 0.7),
				)
		"chateau":
			var base := Vector2(w * 0.5, horizon)
			draw_rect(Rect2(base + Vector2(-120, -120), Vector2(240, 120)), dark)
			for tower_x in [-150.0, 110.0]:
				draw_rect(Rect2(base + Vector2(tower_x, -190), Vector2(40, 190)), dark)
				draw_colored_polygon(
					PackedVector2Array([base + Vector2(tower_x - 8, -190), base + Vector2(tower_x + 20, -240), base + Vector2(tower_x + 48, -190)]),
					Color(0.70, 0.28, 0.30),
				)
			draw_rect(Rect2(base + Vector2(-18, -50), Vector2(36, 50)), dark.darkened(0.4))
		"marais":
			for x in [0.05, 0.15, 0.33, 0.50, 0.64, 0.80, 0.95]:
				var base := Vector2(w * x, horizon + h * 0.03)

				for reed in 3:
					var dx := reed * 10.0 - 10.0
					draw_line(base + Vector2(dx, 0), base + Vector2(dx + 4, -60 - reed * 10), Color(0.30, 0.42, 0.22), 5.0, true)
					draw_circle(base + Vector2(dx + 4, -62 - reed * 10), 6.0, Color(0.45, 0.30, 0.20))

			draw_rect(Rect2(0, horizon - h * 0.05, w, h * 0.12), Color(1, 1, 1, 0.12))
