extends Control
## La carte des cinq zones. Une zone s'ouvre quand le gardien de la précédente est vaincu ;
## les zones déjà ouvertes restent accessibles (et rejouables) à tout moment.
## La présentation (cartes alignées) est provisoire : l'apparence de la carte reste à décider.

signal zone_chosen(zone_id: String)
signal change_hero_requested
signal change_player_requested

const Ui = preload("res://scripts/ui/ui.gd")
const Zones = preload("res://scripts/data/zones.gd")
const Avatars = preload("res://scripts/data/avatars.gd")
const ManaBar = preload("res://scripts/ui/mana_bar.gd")

var profile_id: String = ""


## À appeler avant d'ajouter l'écran à l'arbre.
func setup(p_profile_id: String) -> void:
	profile_id = p_profile_id


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var sky := Ui.sky()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sky)

	var profile: Dictionary = Profiles.get_profile(profile_id)
	var cleared: Array = Profiles.cleared_zones(profile_id)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 40
	root.offset_right = -40
	root.offset_top = 28
	root.offset_bottom = -28
	root.add_theme_constant_override("separation", 22)
	add_child(root)

	# En haut : le nom du joueur, le mana et les étoiles.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	root.add_child(top)

	var avatar := Avatars.get_avatar(String(profile.get("avatar_id", "mage")))
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(Ui.label("Carte du royaume", 58, Ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	who.add_child(Ui.label("%s, le %s" % [profile.get("name", ""), String(avatar["label"]).to_lower()], 32, Ui.SOFT_TEXT, HORIZONTAL_ALIGNMENT_LEFT))
	top.add_child(who)

	var mana_box := VBoxContainer.new()
	mana_box.add_child(Ui.label("Mana", 26, Ui.SOFT_TEXT))
	var mana := ManaBar.new()
	mana.value = Profiles.mana(profile_id)
	mana_box.add_child(mana)
	top.add_child(mana_box)

	top.add_child(Ui.label("%d étoiles" % int(profile.get("stars", 0)), 36, Ui.GOLD))

	# Les cinq zones.
	var cards := HBoxContainer.new()
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 16)
	root.add_child(cards)

	for i in Zones.LIST.size():
		cards.add_child(_zone_card(i, Zones.LIST[i], cleared))

	# En bas : changer de héros ou de joueur.
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 20)
	root.add_child(bottom)

	var hero_button := Ui.button("Changer de héros", 32, Ui.NEUTRAL_BUTTON)
	hero_button.custom_minimum_size = Vector2(0, 84)
	hero_button.pressed.connect(func() -> void: change_hero_requested.emit())
	bottom.add_child(hero_button)

	var player_button := Ui.button("Changer de joueur", 32, Ui.NEUTRAL_BUTTON)
	player_button.custom_minimum_size = Vector2(0, 84)
	player_button.pressed.connect(func() -> void: change_player_requested.emit())
	bottom.add_child(player_button)


func _zone_card(index: int, zone: Dictionary, cleared: Array) -> Control:
	var zone_id: String = zone["id"]
	var unlocked := Zones.is_unlocked(zone_id, cleared)
	var done := cleared.has(zone_id)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(210, 0)

	var fill := Ui.CREAM if unlocked else Color(0.05, 0.16, 0.28, 0.55)
	var style := Ui.flat(fill, 32, 6 if done else 0, Ui.GOLD, unlocked)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	card.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)

	var text_color := Ui.DARK_TEXT if unlocked else Color(1, 1, 1, 0.55)

	box.add_child(Ui.label(str(index + 1), 54, Ui.ORANGE if unlocked else Color(1, 1, 1, 0.4)))

	var name_label := Ui.label(String(zone["label"]), 30, text_color)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(name_label)

	var guardian_label := Ui.label("Gardien : %s" % zone["guardian"]["label"], 22, text_color)
	guardian_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(guardian_label)

	var content := Ui.label(String(zone["content"]), 21, text_color)
	content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	box.add_child(content)

	var button_text := "Fermée"
	var button_color := Ui.NEUTRAL_BUTTON

	if unlocked:
		button_text = "Rejouer" if done else "Jouer"
		button_color = Ui.TURQUOISE if done else Ui.ORANGE

	var play := Ui.button(button_text, 34, button_color)
	play.custom_minimum_size = Vector2(0, 80)
	play.disabled = not unlocked
	play.pressed.connect(func() -> void: zone_chosen.emit(zone_id))
	box.add_child(play)

	if done:
		box.add_child(Ui.label("Gardien vaincu", 22, Color(0.75, 0.50, 0.0)))

	return card
