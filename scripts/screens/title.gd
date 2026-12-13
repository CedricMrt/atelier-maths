extends Control
## Écran titre : on choisit son profil (prénom et héros) ou on crée un nouveau joueur.

signal profile_chosen(profile_id: String)
signal new_player_requested

const Ui = preload("res://scripts/ui/ui.gd")
const Avatars = preload("res://scripts/data/avatars.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var sky := Ui.sky()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sky)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 60
	box.offset_right = -60
	box.offset_top = 40
	box.offset_bottom = -40
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	add_child(box)

	var title := Ui.label("Numéria", 150, Ui.GOLD)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Ui.DARK_TEXT)
	box.add_child(title)
	box.add_child(Ui.label("L'aventure du calcul", 46, Ui.SOFT_TEXT))

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	box.add_child(gap)

	if Profiles.profiles.is_empty():
		box.add_child(Ui.label("Qui va jouer ?", 40, Color.WHITE))
	else:
		box.add_child(Ui.label("Qui joue ?", 40, Color.WHITE))
		box.add_child(_profile_list())

	var new_button := Ui.button("Nouveau joueur", 44, Ui.ORANGE)
	new_button.custom_minimum_size = Vector2(420, 100)
	new_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	new_button.disabled = not Profiles.can_create_profile()
	new_button.pressed.connect(func() -> void: new_player_requested.emit())
	box.add_child(new_button)


func _profile_list() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 190)
	scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.custom_minimum_size = Vector2(1100, 0)
	flow.add_theme_constant_override("h_separation", 20)
	flow.add_theme_constant_override("v_separation", 20)
	center.add_child(flow)

	for profile in Profiles.profiles:
		var avatar := Avatars.get_avatar(String(profile["avatar_id"]))
		var card := Ui.button("%s\n%s" % [profile["name"], avatar["label"]], 34, Ui.TILE)
		card.custom_minimum_size = Vector2(280, 150)
		var profile_id: String = profile["id"]
		card.pressed.connect(func() -> void: profile_chosen.emit(profile_id))
		flow.add_child(card)

	return scroll
