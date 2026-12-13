class_name ManaGems
extends Control
## Le mana : 5 cristaux violets, un par gardien vaincu. Il ne se dépense jamais ; à 5/5 il reste plein.
##
## Pensé pour les enfants : de vraies gemmes (et non des losanges, que l'ennemi utilise déjà pour sa vie),
## qui se remplissent avec des étincelles. Le premier cristal vide peut battre doucement pour donner envie
## de le remplir (pulse_next).

const COUNT := 5
const GAP_RATIO := 0.22

const CROWN_FULL := Color(0.78, 0.62, 1.0)
const PAVILION_FULL := Color(0.52, 0.32, 0.92)
const CROWN_EMPTY := Color(0.20, 0.17, 0.32, 0.70)
const PAVILION_EMPTY := Color(0.12, 0.10, 0.22, 0.75)
const OUTLINE_FULL := Color(0.22, 0.10, 0.50)
const OUTLINE_EMPTY := Color(1.0, 1.0, 1.0, 0.40)
const SPARK := Color(1.0, 0.96, 0.70)

## Nombre de cristaux remplis (0 à 5).
var value: int = 0:
	set(v):
		value = clampi(v, 0, COUNT)
		queue_redraw()

## Taille d'un cristal en pixels.
var gem_size: float = 40.0:
	set(v):
		gem_size = v
		_update_size()
		queue_redraw()

## Le premier cristal vide bat doucement.
var pulse_next := false:
	set(v):
		pulse_next = v
		set_process(v)
		queue_redraw()

var _burst_index := -1
var _burst_t := 1.0
var _pop_index := -1
var _pop_t := 1.0
var _time := 0.0


func _init(p_gem_size: float = 40.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem_size = p_gem_size
	set_process(false)


func _update_size() -> void:
	custom_minimum_size = Vector2(COUNT * gem_size + (COUNT - 1) * gem_size * GAP_RATIO, gem_size * 1.25)
	size = custom_minimum_size
	pivot_offset = size / 2.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## Remplit les cristaux jusqu'à `new_value` : le dernier gagné grossit et lance des étincelles.
func fill_to(new_value: int) -> void:
	var previous := value
	value = new_value

	if value <= previous:
		return

	_burst_index = value - 1
	_pop_index = value - 1
	var tween := create_tween().set_parallel(true)
	tween.tween_method(_set_burst, 0.0, 1.0, 0.9)
	tween.tween_method(_set_pop, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_burst(t: float) -> void:
	_burst_t = t
	queue_redraw()


func _set_pop(t: float) -> void:
	_pop_t = t
	queue_redraw()


func _gem_center(i: int) -> Vector2:
	return Vector2(gem_size * 0.5 + i * gem_size * (1.0 + GAP_RATIO), size.y * 0.5)


func _draw() -> void:
	var first_empty := value if value < COUNT else -1

	for i in COUNT:
		var scale := 1.0

		if i == _pop_index and _pop_t < 1.0:
			scale = 0.55 + 0.45 * _pop_t + 0.35 * sin(_pop_t * PI)

		if pulse_next and i == first_empty:
			scale = 1.0 + 0.08 * sin(_time * 4.0)

		_draw_gem(_gem_center(i), gem_size * 0.5 * scale, i < value, pulse_next and i == first_empty)

	if _burst_index >= 0 and _burst_t < 1.0:
		_draw_sparks(_gem_center(_burst_index))


func _draw_gem(c: Vector2, r: float, full: bool, glow: bool) -> void:
	# Contour d'une gemme taillée : dessus plat, côtés qui s'évasent, pointe en bas.
	var tl := c + Vector2(-0.55, -0.80) * r
	var tr := c + Vector2(0.55, -0.80) * r
	var rt := c + Vector2(1.0, -0.20) * r
	var bt := c + Vector2(0.0, 1.0) * r
	var lf := c + Vector2(-1.0, -0.20) * r

	draw_colored_polygon(PackedVector2Array([lf, bt, rt]), PAVILION_FULL if full else PAVILION_EMPTY)
	draw_colored_polygon(PackedVector2Array([tl, tr, rt, lf]), CROWN_FULL if full else CROWN_EMPTY)

	var outline := OUTLINE_FULL if full else OUTLINE_EMPTY
	var width := maxf(2.0, r * 0.12)

	if full:
		# Facettes et reflet.
		draw_line(lf, rt, outline.lightened(0.25), width * 0.6, true)
		draw_line(tl, c + Vector2(-0.25, -0.20) * r, outline.lightened(0.3), width * 0.5, true)
		draw_line(tr, c + Vector2(0.25, -0.20) * r, outline.lightened(0.3), width * 0.5, true)
		draw_line(c + Vector2(-0.25, -0.20) * r, bt, outline.lightened(0.3), width * 0.5, true)
		draw_line(c + Vector2(0.25, -0.20) * r, bt, outline.lightened(0.3), width * 0.5, true)
		draw_colored_polygon(
			PackedVector2Array([c + Vector2(-0.45, -0.68) * r, c + Vector2(-0.12, -0.68) * r, c + Vector2(-0.30, -0.36) * r, c + Vector2(-0.62, -0.36) * r]),
			Color(1, 1, 1, 0.65),
		)

	if glow:
		outline = Color(1.0, 0.85, 0.30, 0.55 + 0.4 * sin(_time * 4.0))

	draw_polyline(PackedVector2Array([tl, tr, rt, bt, lf, tl]), outline, width, true)


func _draw_sparks(c: Vector2) -> void:
	for k in 8:
		var angle := TAU * k / 8.0 + 0.3
		var distance := gem_size * (0.5 + 1.1 * _burst_t)
		var p := c + Vector2(cos(angle), sin(angle)) * distance
		var s := gem_size * 0.22 * (1.0 - _burst_t) + 1.0
		var color := SPARK
		color.a = 1.0 - _burst_t
		draw_colored_polygon(
			PackedVector2Array([p + Vector2(0, -s * 1.6), p + Vector2(s * 0.5, 0), p + Vector2(0, s * 1.6), p + Vector2(-s * 0.5, 0)]),
			color,
		)
		draw_colored_polygon(
			PackedVector2Array([p + Vector2(-s * 1.6, 0), p + Vector2(0, -s * 0.5), p + Vector2(s * 1.6, 0), p + Vector2(0, s * 0.5)]),
			color,
		)
