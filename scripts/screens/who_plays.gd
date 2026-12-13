extends Control
## « Qui joue ? » : tuiles de profils, création et gestion (protégée par une question d'adulte).

signal selected(profile_id: String)

const Ui = preload("res://scripts/ui/ui.gd")
const Avatars = preload("res://scripts/data/avatars.gd")
const ActorView = preload("res://scripts/ui/actor_view.gd")

var _profile_row: HBoxContainer
var _manage_button: Button
var _managing := false
var _modal: Control
var _name: LineEdit
var _selected_avatar: String = String(Avatars.LIST[0]["id"])
var _create_button: Button
var _choice_views := {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := Ui.sky()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_manage_button = Ui.button("Gérer", 24, Color(0.04, 0.20, 0.25, 0.82))
	_manage_button.pressed.connect(_on_manage_pressed)
	top.add_child(_manage_button)
	col.add_child(Ui.label("Qui joue ?", 62, Ui.CREAM))
	col.add_child(Ui.label("Touche ton personnage pour retrouver ta partie.", 24, Ui.SOFT_TEXT))
	_profile_row = HBoxContainer.new()
	_profile_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_profile_row.add_theme_constant_override("separation", 22)
	_profile_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(_profile_row)
	_refresh()

func _refresh() -> void:
	for c in _profile_row.get_children():
		c.queue_free()
	_manage_button.text = "Terminé" if _managing else "Gérer"
	_manage_button.visible = not Profiles.profiles.is_empty()
	for profile in Profiles.profiles:
		_profile_row.add_child(_profile_tile(profile))
	if Profiles.can_create_profile():
		_profile_row.add_child(_add_tile())

func _profile_tile(profile: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(210, 250)
	b.focus_mode = Control.FOCUS_NONE
	Ui.style_button(b, Ui.TILE, 28)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	b.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	var av := ActorView.new()
	av.custom_minimum_size = Vector2(150, 150)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var avatar: Dictionary = Avatars.get_avatar(String(profile.get("avatar_id", "")))
	# Figé en pose de repos : une tuile par profil, on n'anime pas tous les héros en même temps.
	av.setup_model(String(avatar["model"]), 1.9, 0.0, true, 0.0, 0.0, false)
	box.add_child(av)
	box.add_child(Ui.label(String(profile["name"]), 30, Ui.CREAM))
	if _managing:
		var delete := Ui.label("Supprimer", 22, Color(1.0, 0.55, 0.50))
		delete.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(delete)
	else:
		box.add_child(Ui.label("★ %d" % int(profile.get("stars", 0)), 22, Ui.GOLD))
	Ui.ignore_mouse(box)
	b.pressed.connect(func() -> void: _on_profile_pressed(String(profile["id"])))
	return b

func _add_tile() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(210, 250)
	b.focus_mode = Control.FOCUS_NONE
	Ui.style_button(b, Color(1, 1, 1, 0.10), 28)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(Ui.label("+", 100, Ui.CREAM))
	box.add_child(Ui.label("Nouveau joueur", 23, Ui.CREAM))
	Ui.ignore_mouse(box)
	b.pressed.connect(_open_create)
	return b

func _on_profile_pressed(profile_id: String) -> void:
	if _managing:
		_open_delete(profile_id)
	else:
		selected.emit(profile_id)

func _on_manage_pressed() -> void:
	if _managing:
		_managing = false
		_refresh()
		return
	_open_adult_gate()

# ---------- Modales ----------

func _make_modal() -> PanelContainer:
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
	_modal.add_child(panel)
	return panel

func _close_modal() -> void:
	if _modal:
		_modal.queue_free()
		_modal = null

func _open_create() -> void:
	if _modal:
		return
	_choice_views.clear()
	var panel := _make_modal()
	panel.position = Vector2(190, 55)
	panel.size = Vector2(900, 610)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(Ui.label("Nouveau joueur", 40, Ui.DARK))
	_name = LineEdit.new()
	_name.placeholder_text = "Ton prénom"
	_name.max_length = Profiles.MAX_NAME_LENGTH
	_name.custom_minimum_size = Vector2(520, 58)
	_name.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_name.add_theme_font_override("font", Ui.bold_font())
	_name.add_theme_font_size_override("font_size", 30)
	_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_name)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	var group := ButtonGroup.new()
	for avatar in Avatars.LIST:
		var choice := Button.new()
		choice.toggle_mode = true
		choice.button_group = group
		choice.focus_mode = Control.FOCUS_NONE
		choice.custom_minimum_size = Vector2(130, 130)
		choice.button_pressed = String(avatar["id"]) == _selected_avatar
		choice.add_theme_stylebox_override("normal", Ui.flat(Color(0.88, 0.82, 0.74), 20, 0, Color.WHITE, false))
		choice.add_theme_stylebox_override("hover", Ui.flat(Color(0.92, 0.86, 0.78), 20, 0, Color.WHITE, false))
		choice.add_theme_stylebox_override("pressed", Ui.flat(Color(1.0, 0.85, 0.55), 20, 6, Ui.ORANGE, false))
		choice.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var av := ActorView.new()
		av.position = Vector2(4, 4)
		av.size = Vector2(122, 122)
		av.custom_minimum_size = Vector2(122, 122)
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Seul le héros choisi bouge ; les neuf autres restent figés en pose de repos.
		av.setup_model(String(avatar["model"]), 1.7, 0.0, true, 0.0, 0.0, String(avatar["id"]) == _selected_avatar)
		_choice_views[String(avatar["id"])] = av
		choice.add_child(av)
		choice.pressed.connect(func() -> void:
			_selected_avatar = String(avatar["id"])
			_wake_selected_hero()
		)
		grid.add_child(choice)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 18)
	box.add_child(actions)
	var cancel := Ui.button("Annuler", 26, Ui.NEUTRAL_BUTTON)
	cancel.pressed.connect(_close_modal)
	actions.add_child(cancel)
	_create_button = Ui.button("Créer le joueur", 26, Ui.ORANGE)
	_create_button.disabled = true
	_create_button.pressed.connect(_create_profile)
	actions.add_child(_create_button)
	_name.text_changed.connect(func(text: String) -> void:
		_create_button.disabled = text.strip_edges().is_empty()
	)
	_name.grab_focus()

## Anime le héros choisi, fige les autres.
func _wake_selected_hero() -> void:
	for id in _choice_views:
		var view = _choice_views[id]
		if is_instance_valid(view):
			view.set_active(String(id) == _selected_avatar)

func _create_profile() -> void:
	var p: Dictionary = Profiles.create_profile(_name.text, _selected_avatar)
	if p.is_empty():
		return
	var id := String(p["id"])
	_close_modal()
	selected.emit(id)

func _open_adult_gate() -> void:
	if _modal:
		return
	var a := randi_range(6, 9)
	var b := randi_range(6, 9)
	var answer := a * b
	var options: Array = [answer]
	while options.size() < 3:
		var wrong := answer + randi_range(-4, 4)
		if wrong != answer and not options.has(wrong):
			options.append(wrong)
	options.shuffle()
	var panel := _make_modal()
	panel.position = Vector2(310, 195)
	panel.size = Vector2(660, 300)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(Ui.label("Gérer les joueurs", 36, Ui.DARK))
	box.add_child(Ui.label("Question pour les grands : %d × %d = ?" % [a, b], 25, Ui.DARK))
	var err := Ui.label("", 20, Color(0.70, 0.14, 0.10))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	for option in options:
		var btn := Ui.button(str(option), 30)
		btn.pressed.connect(func() -> void:
			if option == answer:
				_close_modal()
				_managing = true
				_refresh()
			else:
				err.text = "Ce n’est pas la bonne réponse."
		)
		row.add_child(btn)
	err.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(err)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(actions)
	var cancel := Ui.button("Annuler", 24, Ui.NEUTRAL_BUTTON)
	cancel.custom_minimum_size = Vector2(190, 46)
	cancel.pressed.connect(_close_modal)
	actions.add_child(cancel)

func _open_delete(profile_id: String) -> void:
	if _modal:
		return
	var profile := Profiles.get_profile(profile_id)
	if profile.is_empty():
		return
	var panel := _make_modal()
	panel.position = Vector2(340, 235)
	panel.size = Vector2(600, 280)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(Ui.label("Supprimer %s ?" % String(profile["name"]), 34, Ui.DARK))
	box.add_child(Ui.label("Sa progression sera effacée définitivement.", 22, Ui.DARK))
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 18)
	box.add_child(actions)
	var keep := Ui.button("Garder", 26, Ui.NEUTRAL_BUTTON)
	keep.pressed.connect(_close_modal)
	actions.add_child(keep)
	var remove := Ui.button("Supprimer", 26, Color(0.78, 0.22, 0.20))
	remove.pressed.connect(func() -> void:
		Profiles.delete_profile(profile_id)
		_close_modal()
		_refresh()
	)
	actions.add_child(remove)

func on_back() -> void:
	if _modal:
		_close_modal()
	elif _managing:
		_managing = false
		_refresh()
	else:
		get_tree().quit()
