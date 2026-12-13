extends Control
## Écran « Qui joue ? » : profils existants ou création d'un joueur.

signal selected(profile_id: String)

const Ui = preload("res://scripts/ui/ui.gd")
const Avatars = preload("res://scripts/data/avatars.gd")

var _tiles: HFlowContainer
var _modal: Control
var _name: LineEdit
var _selected_avatar: String = String(Avatars.LIST[0]["id"])
var _choice_buttons: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := Ui.sky()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + side, 34)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)
	col.add_child(Ui.label("Qui joue ?", 64, Ui.CREAM))
	col.add_child(Ui.label("Touche ton personnage pour retrouver ta partie.", 24, Ui.SOFT_TEXT))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_tiles = HFlowContainer.new()
	_tiles.custom_minimum_size = Vector2(1200, 0)
	_tiles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tiles.alignment = FlowContainer.ALIGNMENT_CENTER
	_tiles.add_theme_constant_override("h_separation", 20)
	_tiles.add_theme_constant_override("v_separation", 20)
	scroll.add_child(_tiles)
	_refresh()

func _refresh() -> void:
	for c in _tiles.get_children():
		c.queue_free()
	for p in Profiles.profiles:
		_tiles.add_child(_profile_tile(p))
	if Profiles.can_create_profile():
		_tiles.add_child(_add_tile())

func _profile_tile(profile: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(220, 285)
	b.focus_mode = Control.FOCUS_NONE
	Ui.style_button(b, Ui.TILE, 28)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	b.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	var av := ActorView.new()
	av.custom_minimum_size = Vector2(150, 175)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var avatar: Dictionary = Avatars.get_avatar(String(profile.get("avatar_id", "")))
	av.setup_model(String(avatar["model"]), 1.9, 0.0, true)
	box.add_child(av)
	box.add_child(Ui.label(String(profile["name"]), 30, Ui.CREAM))
	box.add_child(Ui.label("★ %d" % int(profile.get("stars", 0)), 22, Ui.GOLD))
	Ui.ignore_mouse(box)
	b.pressed.connect(func() -> void: selected.emit(String(profile["id"])))
	return b

func _add_tile() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(220, 285)
	b.focus_mode = Control.FOCUS_NONE
	Ui.style_button(b, Color(1,1,1,0.10), 28)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(Ui.label("+", 110, Ui.CREAM))
	box.add_child(Ui.label("Nouveau joueur", 24, Ui.CREAM))
	Ui.ignore_mouse(box)
	b.pressed.connect(_open_create)
	return b

func _open_create() -> void:
	if _modal != null:
		return
	_modal = Control.new()
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.08, 0.10, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.flat(Ui.CREAM, 28, 5, Ui.GOLD, true))
	panel.position = Vector2(190, 55)
	panel.size = Vector2(900, 610)
	_modal.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := Ui.label("Nouveau joueur", 42, Ui.DARK)
	title.custom_minimum_size = Vector2(0, 55)
	box.add_child(title)
	_name = LineEdit.new()
	_name.placeholder_text = "Ton prénom"
	_name.max_length = Profiles.MAX_NAME_LENGTH
	_name.custom_minimum_size = Vector2(520, 62)
	_name.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_name.add_theme_font_override("font", Ui.bold_font())
	_name.add_theme_font_size_override("font_size", 30)
	_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_name)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	var group := ButtonGroup.new()
	_choice_buttons.clear()
	for avatar in Avatars.LIST:
		var choice := Button.new()
		choice.toggle_mode = true
		choice.button_group = group
		choice.focus_mode = Control.FOCUS_NONE
		choice.custom_minimum_size = Vector2(160, 190)
		choice.button_pressed = String(avatar["id"]) == _selected_avatar
		Ui.style_button(choice, Color(0.86,0.80,0.70), 15)
		var av := ActorView.new()
		av.custom_minimum_size = Vector2(120, 130)
		av.position = Vector2(18, 4)
		av.size = Vector2(124, 130)
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av.setup_model(String(avatar["model"]), 1.8, 0.0, true)
		choice.add_child(av)
		var choice_label := Ui.label(String(avatar["label"]), 18, Ui.DARK)
		choice_label.position = Vector2(5, 140)
		choice_label.size = Vector2(150, 35)
		choice.add_child(choice_label)
		choice.pressed.connect(func() -> void: _selected_avatar = String(avatar["id"]))
		_choice_buttons.append(choice)
		grid.add_child(choice)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 18)
	box.add_child(actions)
	var cancel := Ui.button("Annuler", 26, Ui.NEUTRAL_BUTTON)
	cancel.pressed.connect(_close_modal)
	actions.add_child(cancel)
	var create := Ui.button("Créer le joueur", 26, Ui.ORANGE)
	create.pressed.connect(_create_profile)
	actions.add_child(create)
	_name.grab_focus()

func _close_modal() -> void:
	if _modal:
		_modal.queue_free()
		_modal = null

func _create_profile() -> void:
	var p: Dictionary = Profiles.create_profile(_name.text, _selected_avatar)
	if p.is_empty():
		_name.placeholder_text = "Choisis un prénom"
		return
	var id := String(p["id"])
	_close_modal()
	selected.emit(id)

func on_back() -> void:
	if _modal:
		_close_modal()
	else:
		get_tree().quit()
