extends Control

const GemsScript = preload("res://scripts/ui/mana_gems.gd")
## Démarrage de Numéria, avant « Qui joue ? ».
##   1. L'icône apparaît en grand, au centre, avec une onde de choc turquoise.
##   2. Elle glisse à gauche. À droite, le titre se forme : des chiffres défilent comme un compteur,
##      puis chaque lettre de NUMÉRIA « se résout » en lettre dorée, avec des étincelles.
##   3. Les 5 cristaux de mana s'allument au rythme du chargement (modèles 3D et fonds chargés en tâche
##      de fond, pour que le choix du héros et les combats s'ouvrent ensuite sans à-coup).
##   4. « Touche pour jouer ».
## Le chargement dure au moins MIN_SECONDS, même si tout est déjà prêt : l'animation a le temps de se jouer.

signal finished

const Ui = preload("res://scripts/ui/ui.gd")
const Avatars = preload("res://scripts/data/avatars.gd")

const ICON_PATH := "res://assets/images/logo_appli.png"
const TITLE := "NUMÉRIA"
const SUBTITLE := "L'AVENTURE DU CALCUL"
const FOOTNOTE := "Les gardiens des chiffres"

const MIN_SECONDS := 3.9
const TAP_DELAY_MS := 600

const ICON_HOLD := 0.95        # l'icône reste seule, en grand, avant de glisser
const ICON_SLIDE := 0.8
const ICON_SIZE := 440.0
const ICON_END_SCALE := 0.80

const ROLL_START := 1.2        # les chiffres commencent à défiler
const LOCK_START := 1.8        # la première lettre se révèle
const LOCK_STEP := 0.16
const ROLL_TICK := 14.0        # changements de chiffre par seconde

const TITLE_SIZE := 112
const TITLE_GOLD := Color(0.99, 0.74, 0.16)
const TITLE_OUTLINE := Color(0.04, 0.17, 0.22)
const DIGIT_TEAL := Color(0.30, 0.90, 0.84)

const BG_PATHS := [
	"res://assets/backgrounds/village_runes/Village_runes.png",
	"res://assets/backgrounds/foret_chiffres/Foret_chiffres.png",
	"res://assets/backgrounds/grotte_cristaux/grotte_cristaux.png",
	"res://assets/backgrounds/chateau_enigmes/chateau_enigmes.png",
	"res://assets/backgrounds/marais_brumes/marais_brumes.png",
]

## Coins arrondis de l'icône : l'image est un carré, on ne veut pas voir ses angles.
const ROUND_MASK_SHADER := """
shader_type canvas_item;
uniform float inset = 0.018;
uniform float radius = 0.15;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = abs(UV - vec2(0.5)) - vec2(0.5 - inset - radius);
	float d = length(max(p, vec2(0.0))) + min(max(p.x, p.y), 0.0) - radius;
	COLOR = vec4(c.rgb, c.a * (1.0 - smoothstep(0.0, 0.006, d)));
}
"""

## Les ressources chargées restent ici tant que l'appli tourne : sinon Godot les libérerait
## dès la fin de l'écran de démarrage et il faudrait les recharger.
static var kept_resources: Array = []

var _paths: Array = []
var _finished_paths := {}
var _loaded_ratio := 0.0
var _all_loaded := false
var _elapsed := 0.0
var _shown_progress := 0.0
var _waiting := false
var _tap_allowed_at := 0
var _leaving := false

var _sparkles: SparkleField
var _ring: Ring
var _icon: TextureRect
var _icon_end_center := Vector2.ZERO
var _cells: Array = []
var _labels: Array = []
var _locked: Array = []
var _last_tick: Array = []
var _subtitle: Label
var _gems
var _gems_row: Control
var _status: Label
var _tap_label: Label
var _view := Vector2(1280, 720)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view = get_viewport_rect().size
	_build_ui()
	_animate()
	_start_loading()


## Bouton « retour » d'Android : on quitte l'appli.
func on_back() -> void:
	get_tree().quit()


# ---------- Interface ----------

func _build_ui() -> void:
	var bg := Ui.sky()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_sparkles = SparkleField.new()
	add_child(_sparkles)
	_sparkles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sparkles.populate(_view)

	_ring = Ring.new()
	add_child(_ring)
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.center = _view / 2.0

	# Icône : au centre, en grand, comme l'image de lancement d'Android.
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_SCALE

	if ResourceLoader.exists(ICON_PATH):
		_icon.texture = load(ICON_PATH)

	var mask := Shader.new()
	mask.code = ROUND_MASK_SHADER
	var mask_material := ShaderMaterial.new()
	mask_material.shader = mask
	_icon.material = mask_material

	_icon.size = Vector2(ICON_SIZE, ICON_SIZE)
	_icon.pivot_offset = _icon.size / 2.0
	_icon.position = (_view - _icon.size) / 2.0
	_icon.scale = Vector2.ONE * 0.2
	_icon.modulate.a = 0.0
	add_child(_icon)
	_icon_end_center = Vector2(_view.x * 0.255, _view.y * 0.5)

	# Colonne de droite : titre, sous-titre, cristaux, état du chargement.
	var right := CenterContainer.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right)
	right.anchor_left = 0.47
	right.anchor_right = 1.0
	right.anchor_top = 0.0
	right.anchor_bottom = 1.0
	right.offset_left = 0.0
	right.offset_right = -_view.x * 0.02
	right.offset_top = 0.0
	right.offset_bottom = 0.0

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	right.add_child(column)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 2)
	column.add_child(title_row)

	var font := Ui.bold_font()
	var digit_width := font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x

	for i in TITLE.length():
		var letter: String = TITLE.substr(i, 1)
		var letter_width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
		var cell := Control.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.custom_minimum_size = Vector2(maxf(letter_width, digit_width) + 18.0, 132.0)
		cell.pivot_offset = cell.custom_minimum_size / 2.0
		cell.modulate.a = 0.0
		title_row.add_child(cell)

		var label := Ui.label(str(randi() % 10), TITLE_SIZE, DIGIT_TEAL)
		label.add_theme_color_override("font_outline_color", TITLE_OUTLINE)
		label.add_theme_constant_override("outline_size", 16)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		_cells.append(cell)
		_labels.append(label)
		_locked.append(false)
		_last_tick.append(-1)

	_subtitle = Ui.label(SUBTITLE, 32, Ui.CREAM)
	_subtitle.add_theme_color_override("font_outline_color", TITLE_OUTLINE)
	_subtitle.add_theme_constant_override("outline_size", 9)
	_subtitle.modulate.a = 0.0
	column.add_child(_subtitle)

	var gems_center := CenterContainer.new()
	gems_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gems_center.custom_minimum_size = Vector2(0.0, 64.0)
	column.add_child(gems_center)
	_gems = GemsScript.new(40.0)
	_gems.value = 0
	gems_center.add_child(_gems)
	_gems_row = gems_center
	_gems_row.modulate.a = 0.0

	# Même emplacement pour « Chargement… » et pour « Touche pour jouer ».
	var bottom := CenterContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.custom_minimum_size = Vector2(0.0, 70.0)
	column.add_child(bottom)

	_status = Ui.label("Chargement…", 26, Color(1.0, 1.0, 1.0, 0.85))
	_status.modulate.a = 0.0
	bottom.add_child(_status)

	_tap_label = Ui.label("Touche pour jouer", 46, Color.WHITE)
	_tap_label.add_theme_color_override("font_outline_color", TITLE_OUTLINE)
	_tap_label.add_theme_constant_override("outline_size", 10)
	_tap_label.visible = false
	bottom.add_child(_tap_label)

	var footnote := Ui.label(FOOTNOTE, 20, Color(0.72, 0.90, 0.90, 0.9))
	footnote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footnote)
	footnote.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 22)


# ---------- Animations ----------

func _animate() -> void:
	# 1. L'icône arrive en grand, avec une onde de choc.
	var pop := create_tween().set_parallel(true)
	pop.tween_property(_icon, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_icon, "modulate:a", 1.0, 0.25)

	var shock := create_tween().set_parallel(true)
	shock.tween_property(_ring, "radius", _view.x * 0.52, 1.0).set_delay(0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).from(ICON_SIZE * 0.3)
	shock.tween_property(_ring, "alpha", 0.0, 1.0).set_delay(0.3).from(0.75)

	# 2. Elle glisse à gauche en rétrécissant, puis respire doucement.
	var target_position := _icon_end_center - _icon.size / 2.0
	var slide := create_tween().set_parallel(true)
	slide.tween_property(_icon, "position", target_position, ICON_SLIDE).set_delay(ICON_HOLD).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	slide.tween_property(_icon, "scale", Vector2.ONE * ICON_END_SCALE, ICON_SLIDE).set_delay(ICON_HOLD).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	var breathe := create_tween()
	breathe.tween_interval(ICON_HOLD + ICON_SLIDE)
	breathe.tween_callback(_start_breathing)

	# 3. Le compteur de chiffres apparaît, puis le sous-titre et les cristaux.
	for cell in _cells:
		var show_cell := create_tween()
		show_cell.tween_interval(ROLL_START)
		show_cell.tween_property(cell, "modulate:a", 1.0, 0.3)

	var show_gems := create_tween().set_parallel(true)
	show_gems.tween_property(_gems_row, "modulate:a", 1.0, 0.4).set_delay(ROLL_START)
	show_gems.tween_property(_status, "modulate:a", 1.0, 0.4).set_delay(ROLL_START)

	var show_subtitle := create_tween()
	show_subtitle.tween_interval(LOCK_START + _cells.size() * LOCK_STEP)
	show_subtitle.tween_property(_subtitle, "modulate:a", 1.0, 0.5)


func _start_breathing() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(_icon, "scale", Vector2.ONE * ICON_END_SCALE * 1.03, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_icon, "scale", Vector2.ONE * ICON_END_SCALE, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Le chiffre qui défilait devient la lettre : elle grossit, se redresse et lance des étincelles.
func _lock_letter(i: int) -> void:
	_locked[i] = true
	var label: Label = _labels[i]
	var cell: Control = _cells[i]
	label.text = TITLE.substr(i, 1)
	label.add_theme_color_override("font_color", TITLE_GOLD)

	cell.scale = Vector2.ONE * 1.5
	cell.rotation = 0.12 if i % 2 == 0 else -0.12
	var settle := create_tween().set_parallel(true)
	settle.tween_property(cell, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	settle.tween_property(cell, "rotation", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	_sparkles.burst(cell.get_global_rect().get_center(), 9, TITLE_GOLD)

	# Quand toute la chaîne est révélée, les lettres se balancent doucement.
	if i == _cells.size() - 1:
		_start_wobble()


func _start_wobble() -> void:
	for i in _cells.size():
		var cell: Control = _cells[i]
		var amplitude := 0.03 if i % 2 == 0 else -0.03
		var tween := create_tween().set_loops()
		tween.tween_property(cell, "rotation", amplitude, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(cell, "rotation", -amplitude, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------- Chargement ----------

## Les modèles 3D des héros et les fonds de zone, pour que la suite s'ouvre sans à-coup.
func _paths_to_preload() -> Array:
	var paths: Array = []

	for avatar in Avatars.LIST:
		paths.append(String(avatar["model"]))

	paths.append_array(BG_PATHS)
	return paths


func _start_loading() -> void:
	for path in _paths_to_preload():
		if ResourceLoader.exists(path) and not _paths.has(path):
			if ResourceLoader.load_threaded_request(path, "", true) == OK:
				_paths.append(path)

	_poll_loading()


func _poll_loading() -> void:
	for path in _paths:
		if _finished_paths.has(path):
			continue

		var status := ResourceLoader.load_threaded_get_status(path)

		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue

		# Chargé, ou en échec : dans les deux cas on n'attend plus ce fichier.
		_finished_paths[path] = true

		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var resource: Resource = ResourceLoader.load_threaded_get(path)

			if resource != null:
				kept_resources.append(resource)

	_all_loaded = _finished_paths.size() >= _paths.size()
	_loaded_ratio = 1.0 if _paths.is_empty() else float(_finished_paths.size()) / float(_paths.size())


func _process(delta: float) -> void:
	if _leaving:
		return

	_elapsed += delta
	_update_title()

	if _waiting:
		return

	if not _all_loaded:
		_poll_loading()

	# La progression ne va jamais plus vite que le temps minimum, même si tout est déjà en cache.
	var by_time := clampf((_elapsed - ROLL_START) / (MIN_SECONDS - ROLL_START), 0.0, 1.0)
	var target := minf(_loaded_ratio, by_time)
	_shown_progress = move_toward(_shown_progress, target, delta * 1.0)

	var lit := int(floor(_shown_progress * GemsScript.COUNT + 0.001))

	if lit > _gems.value:
		_gems.fill_to(lit)

	if _all_loaded and _elapsed >= MIN_SECONDS and _shown_progress >= 0.999:
		_show_ready()


## Les chiffres défilent ; chaque lettre se révèle à son tour.
func _update_title() -> void:
	if _elapsed < ROLL_START:
		return

	var tick := int(_elapsed * ROLL_TICK)

	for i in _cells.size():
		if _locked[i]:
			continue

		if _elapsed >= LOCK_START + i * LOCK_STEP:
			_lock_letter(i)
		elif tick != _last_tick[i]:
			_last_tick[i] = tick
			(_labels[i] as Label).text = str((tick + i * 3 + randi() % 7) % 10)


func _show_ready() -> void:
	_waiting = true
	_tap_allowed_at = Time.get_ticks_msec() + TAP_DELAY_MS

	var hide_status := create_tween()
	hide_status.tween_property(_status, "modulate:a", 0.0, 0.2)
	hide_status.tween_callback(func() -> void: _status.visible = false)

	_tap_label.modulate.a = 0.0
	_tap_label.visible = true

	var pulse := create_tween()
	pulse.tween_interval(0.25)
	pulse.tween_property(_tap_label, "modulate:a", 1.0, 0.4)
	pulse.tween_callback(_start_pulse)

	# Tout est prêt : l'icône saute de joie et les étincelles jaillissent.
	var hop := create_tween()
	hop.tween_property(_icon, "position:y", _icon.position.y - 26.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(_icon, "position:y", _icon.position.y, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_sparkles.burst(_icon_end_center, 16, Color(0.55, 1.0, 0.95))
	_gems.pulse_next = false


func _start_pulse() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(_tap_label, "modulate:a", 0.5, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_tap_label, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------- Sortie ----------

## _input (et non _gui_input) : les Control plein écran absorberaient sinon la touche.
func _input(event: InputEvent) -> void:
	if not _waiting or _leaving:
		return

	if Time.get_ticks_msec() < _tap_allowed_at:
		return

	var mouse := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	var key := event as InputEventKey
	var tapped := (mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT) \
		or (touch != null and touch.pressed)
	var key_pressed := key != null and key.pressed and not key.echo

	if tapped or key_pressed:
		_leave()


func _leave() -> void:
	_leaving = true
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	tween.tween_callback(finished.emit)


# ---------- Décors animés ----------

## Petites étoiles à quatre branches qui montent doucement, plus des gerbes d'étincelles à la demande.
class SparkleField extends Control:
	var _stars: Array = []
	var _bursts: Array = []
	var _view := Vector2(1280, 720)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func populate(view: Vector2) -> void:
		_view = view
		var rng := RandomNumberGenerator.new()
		rng.randomize()

		for i in 30:
			_stars.append({
				"p": Vector2(rng.randf() * view.x, rng.randf() * view.y),
				"speed": rng.randf_range(10.0, 34.0),
				"size": rng.randf_range(3.0, 9.0),
				"phase": rng.randf() * TAU,
				"gold": rng.randf() < 0.3,
			})

	## Une gerbe de `count` étincelles qui partent de `at` (coordonnées de l'écran).
	func burst(at: Vector2, count: int, color: Color) -> void:
		for i in count:
			var angle := TAU * i / count + randf() * 0.5
			_bursts.append({
				"p": at,
				"v": Vector2(cos(angle), sin(angle)) * randf_range(90.0, 210.0),
				"age": 0.0,
				"life": randf_range(0.55, 0.95),
				"size": randf_range(5.0, 10.0),
				"color": color,
			})

	func _process(delta: float) -> void:
		for s in _stars:
			s["p"].y -= s["speed"] * delta
			s["phase"] += delta * 2.0

			if s["p"].y < -20.0:
				s["p"] = Vector2(randf() * _view.x, _view.y + 20.0)

		for b in _bursts:
			b["age"] += delta
			b["p"] += b["v"] * delta
			b["v"] *= 0.94

		_bursts = _bursts.filter(func(b: Dictionary) -> bool: return b["age"] < b["life"])
		queue_redraw()

	func _draw() -> void:
		for s in _stars:
			var twinkle := 0.5 + 0.5 * sin(s["phase"])
			var color := Color(1.0, 0.85, 0.40, 0.10 + 0.32 * twinkle) if s["gold"] else Color(0.40, 0.95, 0.90, 0.08 + 0.30 * twinkle)
			_star(s["p"], s["size"] * (0.7 + 0.5 * twinkle), color)

		for b in _bursts:
			var t: float = b["age"] / b["life"]
			var color: Color = b["color"]
			color.a = 1.0 - t
			_star(b["p"], b["size"] * (1.0 - 0.5 * t), color)

	func _star(p: Vector2, s: float, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.7), p + Vector2(s * 0.45, 0), p + Vector2(0, s * 1.7), p + Vector2(-s * 0.45, 0)]), color)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 1.7, 0), p + Vector2(0, -s * 0.45), p + Vector2(s * 1.7, 0), p + Vector2(0, s * 0.45)]), color)


## L'onde de choc qui part de l'icône à son arrivée.
class Ring extends Control:
	var center := Vector2.ZERO
	var radius := 0.0:
		set(v):
			radius = v
			queue_redraw()
	var alpha := 0.0:
		set(v):
			alpha = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if alpha <= 0.01 or radius <= 1.0:
			return

		draw_arc(center, radius, 0.0, TAU, 96, Color(0.30, 0.95, 0.88, alpha), 10.0, true)
		draw_arc(center, radius * 0.86, 0.0, TAU, 96, Color(0.99, 0.80, 0.30, alpha * 0.6), 5.0, true)
