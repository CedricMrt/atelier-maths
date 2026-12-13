extends Control
## Splash interne : logo, chargement, touche pour jouer.

signal finished

const LOGO := "res://assets/images/logo_numeria.png"
const ICON := "res://assets/images/logo_appli.png"
const Ui = preload("res://scripts/ui/ui.gd")

var _ready_for_tap := false
var _leaving := false
var _tap: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := Ui.sky()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var logo := TextureRect.new()
	logo.texture = load(LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(55, 150)
	logo.size = Vector2(760, 269)
	add_child(logo)

	var icon := TextureRect.new()
	icon.texture = load(ICON)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2(870, 120)
	icon.size = Vector2(330, 330)
	add_child(icon)

	_tap = Ui.label("Chargement…", 25, Ui.SOFT_TEXT)
	_tap.position = Vector2(60, 540)
	_tap.size = Vector2(700, 40)
	add_child(_tap)

	var bar := ProgressBar.new()
	bar.position = Vector2(60, 600)
	bar.size = Vector2(470, 16)
	bar.max_value = 1.0
	bar.value = 0.55
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", Ui.flat(Color(0,0,0,0.35), 8, 0, Color.WHITE, false))
	bar.add_theme_stylebox_override("fill", Ui.flat(Ui.ORANGE, 8, 0, Color.WHITE, false))
	add_child(bar)

	var footnote := Ui.label("Les gardiens des chiffres", 20, Color(0.72,0.90,0.90))
	footnote.position = Vector2(60, 645)
	footnote.size = Vector2(600, 35)
	add_child(footnote)

	await get_tree().create_timer(1.4).timeout
	if is_instance_valid(_tap):
		_tap.text = "Touche pour jouer"
		_tap.add_theme_color_override("font_color", Ui.CREAM)
		_ready_for_tap = true

func _gui_input(event: InputEvent) -> void:
	if not _ready_for_tap or _leaving:
		return
	if event is InputEventMouseButton and event.pressed:
		_leave()
	elif event is InputEventScreenTouch and event.pressed:
		_leave()
	elif event is InputEventKey and event.pressed:
		_leave()

func _leave() -> void:
	_leaving = true
	finished.emit()

func on_back() -> void:
	get_tree().quit()
