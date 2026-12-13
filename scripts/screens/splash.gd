extends Control
## Splash interne : logo, chargement réel des héros et des fonds, touche pour jouer.

signal finished

const LOGO := "res://assets/images/logo_numeria.png"
const ICON := "res://assets/images/logo_appli.png"
const Ui = preload("res://scripts/ui/ui.gd")
const Avatars = preload("res://scripts/data/avatars.gd")
const Zones = preload("res://scripts/data/zones.gd")

const MIN_SECONDS := 3.2
const TAP_DELAY_MS := 600
const BG_PATHS := [
	"res://assets/backgrounds/village_runes/Village_runes.png",
	"res://assets/backgrounds/foret_chiffres/Foret_chiffres.png",
	"res://assets/backgrounds/grotte_cristaux/grotte_cristaux.png",
	"res://assets/backgrounds/chateau_enigmes/chateau_enigmes.png",
	"res://assets/backgrounds/marais_brumes/marais_brumes.png",
]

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

var _bar: ProgressBar
var _status: Label
var _pulse: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := Ui.sky()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var logo := TextureRect.new()
	logo.texture = load(LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(55, 165)
	logo.size = Vector2(760, 269)
	add_child(logo)

	var icon := TextureRect.new()
	icon.texture = load(ICON)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2(870, 125)
	icon.size = Vector2(330, 330)
	add_child(icon)

	_status = Ui.label("Chargement…", 26, Ui.SOFT_TEXT)
	_status.position = Vector2(60, 540)
	_status.size = Vector2(700, 40)
	add_child(_status)

	_bar = ProgressBar.new()
	_bar.position = Vector2(60, 600)
	_bar.size = Vector2(470, 16)
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override("background", Ui.flat(Color(0,0,0,0.35), 8, 0, Color.WHITE, false))
	_bar.add_theme_stylebox_override("fill", Ui.flat(Ui.ORANGE, 8, 0, Color.WHITE, false))
	add_child(_bar)

	var footnote := Ui.label("Les gardiens des chiffres", 20, Color(0.72,0.90,0.90))
	footnote.position = Vector2(60, 648)
	footnote.size = Vector2(600, 35)
	add_child(footnote)

	_start_loading()

func _paths_to_preload() -> Array:
	var paths: Array = []
	for a in Avatars.LIST:
		paths.append(String(a["model"]))
	paths.append_array(BG_PATHS)
	return paths

func _start_loading() -> void:
	_paths = _paths_to_preload()
	for p in _paths:
		var err := ResourceLoader.load_threaded_request(String(p))
		if err != OK:
			_finished_paths[String(p)] = true
	_loaded_ratio = 0.0 if not _paths.is_empty() else 1.0
	_all_loaded = _paths.is_empty()

func _poll_loading() -> void:
	for p in _paths:
		var path := String(p)
		if _finished_paths.has(path):
			continue
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var res = ResourceLoader.load_threaded_get(path)
			kept_resources.append(res)
			_finished_paths[path] = true
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_finished_paths[path] = true
	_loaded_ratio = 1.0 if _paths.is_empty() else float(_finished_paths.size()) / float(_paths.size())
	_all_loaded = _finished_paths.size() >= _paths.size()

func _process(delta: float) -> void:
	if _waiting or _leaving:
		return
	_elapsed += delta
	_poll_loading()
	var target := minf(_loaded_ratio, minf(1.0, _elapsed / MIN_SECONDS))
	_shown_progress = move_toward(_shown_progress, target, delta * 0.9)
	_bar.value = _shown_progress
	if _all_loaded and _elapsed >= MIN_SECONDS and _shown_progress >= 0.999:
		_show_ready()

func _show_ready() -> void:
	_waiting = true
	_tap_allowed_at = Time.get_ticks_msec() + TAP_DELAY_MS
	_status.text = "Touche pour jouer"
	_status.add_theme_color_override("font_color", Ui.CREAM)
	var tw := create_tween()
	tw.tween_property(_bar, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void: _bar.visible = false)
	_status.modulate.a = 0.0
	var pulse := create_tween().set_loops()
	pulse.tween_property(_status, "modulate:a", 1.0, 0.5)
	pulse.tween_property(_status, "modulate:a", 0.55, 0.8)
	_pulse = pulse

func _gui_input(event: InputEvent) -> void:
	if not _waiting or _leaving:
		return
	if Time.get_ticks_msec() < _tap_allowed_at:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_leave()
	elif event is InputEventScreenTouch and event.pressed:
		_leave()
	elif event is InputEventKey and event.pressed:
		_leave()

func _leave() -> void:
	_leaving = true
	if _pulse:
		_pulse.kill()
	finished.emit()

func on_back() -> void:
	get_tree().quit()
