extends Control
## Choix du héros. Deux usages :
##   - « new » : un nouveau joueur donne son prénom et choisit son héros ;
##   - « change » : un joueur existant change de héros (ses héros achetés dans la boutique sont proposés aussi).
## Les héros sont ceux de Lettres en Quête.

signal confirmed(profile_id: String)
signal cancelled

const Ui = preload("res://scripts/ui/ui.gd")
const Avatars = preload("res://scripts/data/avatars.gd")
const ModelView = preload("res://scripts/ui/model_view.gd")

const MODE_NEW := "new"
const MODE_CHANGE := "change"

var mode: String = MODE_NEW
var profile_id: String = ""

var _selected_id: String = ""
var _stage
var _name_edit: LineEdit
var _confirm: Button
var _buttons := {}
var _colors := {}


## À appeler avant d'ajouter l'écran à l'arbre.
func setup(p_mode: String, p_profile_id: String = "") -> void:
	mode = p_mode
	profile_id = p_profile_id


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var sky := Ui.sky()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sky)

	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 40
	root.offset_right = -40
	root.offset_top = 30
	root.offset_bottom = -30
	root.add_theme_constant_override("separation", 30)
	add_child(root)

	# À gauche : l'aperçu du héros, qui tourne doucement sur lui-même.
	var preview := Panel.new()
	preview.custom_minimum_size = Vector2(430, 0)
	preview.clip_contents = true
	preview.add_theme_stylebox_override("panel", Ui.flat(Color(1, 1, 1, 0.16), 36, 0, Color.WHITE, false))
	root.add_child(preview)

	_stage = ModelView.new(3.6, 1.35, 4.0)
	preview.add_child(_stage)

	# À droite : prénom, héros, bouton.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 16)
	root.add_child(right)

	var heading := "Qui es-tu ?" if mode == MODE_NEW else "Change de héros"
	right.add_child(Ui.label(heading, 56, Ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT))

	if mode == MODE_NEW:
		_name_edit = LineEdit.new()
		_name_edit.placeholder_text = "Ton prénom"
		_name_edit.max_length = Profiles.MAX_NAME_LENGTH
		_name_edit.custom_minimum_size = Vector2(0, 86)
		_name_edit.add_theme_font_size_override("font_size", 44)
		_name_edit.add_theme_color_override("font_color", Ui.DARK_TEXT)
		_name_edit.add_theme_color_override("font_placeholder_color", Color(0.07, 0.14, 0.25, 0.45))
		_name_edit.add_theme_color_override("caret_color", Ui.ORANGE)
		var style := Ui.flat(Ui.CREAM, 28, 4, Color.WHITE, false)
		style.content_margin_left = 28
		style.content_margin_right = 28
		_name_edit.add_theme_stylebox_override("normal", style)
		_name_edit.add_theme_stylebox_override("focus", Ui.flat(Ui.CREAM, 28, 6, Ui.TURQUOISE, false))
		_name_edit.text_changed.connect(func(_text: String) -> void: _update_confirm())
		_name_edit.text_submitted.connect(func(_text: String) -> void: _name_edit.release_focus())
		right.add_child(_name_edit)
	else:
		var profile: Dictionary = Profiles.get_profile(profile_id)
		right.add_child(Ui.label(String(profile.get("name", "")), 44, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT))

	right.add_child(Ui.label("Choisis ton héros", 34, Ui.SOFT_TEXT, HORIZONTAL_ALIGNMENT_LEFT))

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	right.add_child(grid)

	for avatar in _available_heroes():
		var id: String = avatar["id"]
		var button := Ui.button(String(avatar["label"]), 24, Ui.TILE)
		button.custom_minimum_size = Vector2(150, 96)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.pressed.connect(func() -> void: _select(id))
		grid.add_child(button)
		_buttons[id] = button

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	right.add_child(row)

	var back := Ui.button("Retour", 36, Ui.NEUTRAL_BUTTON)
	back.custom_minimum_size = Vector2(220, 100)
	back.pressed.connect(func() -> void: cancelled.emit())
	row.add_child(back)

	_confirm = Ui.button("C'est parti !", 48, Ui.ORANGE)
	_confirm.custom_minimum_size = Vector2(0, 100)
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm.pressed.connect(_on_confirm)
	row.add_child(_confirm)

	var start_id := String(Avatars.LIST[0]["id"])

	if mode == MODE_CHANGE:
		start_id = String(Profiles.get_profile(profile_id).get("avatar_id", start_id))

	_select(start_id)


func _available_heroes() -> Array:
	var out: Array = Avatars.LIST.duplicate()

	if mode == MODE_CHANGE:
		var owned: Array = Profiles.get_profile(profile_id).get("owned", [])

		for avatar in Avatars.PAID:
			if owned.has(Avatars.owned_id(String(avatar["id"]))):
				out.append(avatar)

	return out


func _select(id: String) -> void:
	_selected_id = id
	var avatar := Avatars.get_avatar(id)
	_stage.set_model("hero", avatar["model"], 2.6, 0.0, 25.0, avatar["rig"] == "medium")
	_stage.set_spin("hero", 28.0)

	for hero_id in _buttons:
		var button: Button = _buttons[hero_id]
		var chosen: bool = hero_id == id
		var color: Color = Ui.ORANGE if chosen else Ui.TILE
		Ui.style_button(button, color)

		if chosen:
			var style := Ui.flat(color, 24, 6, Color.WHITE)
			style.content_margin_left = 12
			style.content_margin_right = 12
			style.content_margin_top = 12
			style.content_margin_bottom = 12
			for state in ["normal", "hover", "pressed"]:
				button.add_theme_stylebox_override(state, style)

	_update_confirm()


func _update_confirm() -> void:
	if _confirm == null:
		return

	if mode == MODE_NEW:
		_confirm.disabled = _name_edit.text.strip_edges().is_empty()
	else:
		_confirm.disabled = false


func _on_confirm() -> void:
	if mode == MODE_NEW:
		var profile: Dictionary = Profiles.create_profile(_name_edit.text, _selected_id)

		if profile.is_empty():
			return

		confirmed.emit(String(profile["id"]))
		return

	Profiles.set_avatar(profile_id, _selected_id)
	confirmed.emit(profile_id)
