extends Control
## Carte du royaume : cinq zones, mana, étoiles, changement de héros/joueur.

signal zone_started(zone_id: String)
signal change_player

const Ui = preload("res://scripts/ui/ui.gd")
const Zones = preload("res://scripts/data/zones.gd")
const Avatars = preload("res://scripts/data/avatars.gd")

var profile_id := ""
var _profile: Dictionary
var _cards: HBoxContainer
var _title: Label
var _mana: Label
var _stars: Label
var _modal: Control

func setup(id: String) -> void:
	profile_id = id
	_build()
	_refresh()

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := Ui.sky()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(left)
	_title = Ui.label("Carte du royaume", 46, Ui.GOLD)
	left.add_child(_title)
	_mana = Ui.label("", 23, Ui.CREAM)
	left.add_child(_mana)
	var right := VBoxContainer.new()
	top.add_child(right)
	_stars = Ui.label("", 25, Ui.GOLD)
	_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_stars)
	var hint := Ui.label("Choisis une zone pour avancer.", 17, Ui.SOFT_TEXT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(hint)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 10)
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_cards)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	root.add_child(bottom)
	var hero := Ui.button("Changer de héros", 23, Ui.NEUTRAL_BUTTON)
	hero.pressed.connect(_open_heroes)
	bottom.add_child(hero)
	var player := Ui.button("Changer de joueur", 23, Ui.NEUTRAL_BUTTON)
	player.pressed.connect(func() -> void: change_player.emit())
	bottom.add_child(player)

func _refresh() -> void:
	_profile = Profiles.get_profile(profile_id)
	if _profile.is_empty():
		return
	var avatar: Dictionary = Avatars.get_avatar(String(_profile.get("avatar_id", "")))
	_title.text = "Carte du royaume"
	var m := Profiles.mana(profile_id)
	var mana_text := ""
	for i in Zones.COUNT:
		mana_text += "◆" if i < m else "◇"
	_mana.text = "%s, %s    Mana %s" % [String(_profile["name"]), String(avatar["label"]), mana_text]
	_stars.text = "★ %d" % int(_profile.get("stars", 0))
	for c in _cards.get_children():
		c.queue_free()
	var cleared: Array = Profiles.cleared_zones(profile_id)
	for i in Zones.LIST.size():
		_cards.add_child(_zone_card(i, Zones.LIST[i], cleared))

func _zone_card(index: int, zone: Dictionary, cleared: Array) -> PanelContainer:
	var unlocked := Profiles.is_zone_unlocked(profile_id, String(zone["id"]))
	var done := cleared.has(String(zone["id"]))
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(228, 380)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bg := Ui.CREAM if unlocked else Color(0.06, 0.20, 0.25, 0.72)
	var border := Ui.GOLD if done else Color(0,0,0,0)
	card.add_theme_stylebox_override("panel", Ui.flat(bg, 20, 3 if done else 0, border, true))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var number := Ui.label(str(index+1), 37, Ui.ORANGE if unlocked else Color(0.35,0.50,0.55))
	v.add_child(number)
	var name := Ui.label(String(zone["label"]), 23, Ui.DARK if unlocked else Color(0.72,0.82,0.84))
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size = Vector2(185, 58)
	v.add_child(name)
	var guardian := Ui.label("Gardien : " + String(zone["guardian"]["label"]), 16, Ui.DARK if unlocked else Color(0.60,0.74,0.78))
	guardian.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(guardian)
	var content := Ui.label(String(zone["content"]), 15, Color(0.20,0.24,0.23) if unlocked else Color(0.58,0.72,0.76))
	content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.custom_minimum_size = Vector2(190, 75)
	v.add_child(content)
	var spacer := Control.new(); spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(spacer)
	var b := Ui.button("Jouer" if unlocked else "Fermée", 22, Ui.ORANGE if unlocked else Color(0.10,0.20,0.25))
	b.disabled = not unlocked
	if unlocked:
		b.pressed.connect(func() -> void: zone_started.emit(String(zone["id"])))
	v.add_child(b)
	return card

func open_heroes() -> void:
	_open_heroes()

func _open_heroes() -> void:
	if _modal != null:
		return
	_modal = Control.new()
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new(); dim.color = Color(0.01,0.08,0.10,0.72); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _modal.add_child(dim)
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", Ui.flat(Ui.CREAM,26,5,Ui.GOLD,true)); panel.position=Vector2(160,80); panel.size=Vector2(960,560); _modal.add_child(panel)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation",8); panel.add_child(box)
	box.add_child(Ui.label("Choisir un héros", 38, Ui.DARK))
	var grid := GridContainer.new(); grid.columns=5; grid.add_theme_constant_override("h_separation",8); box.add_child(grid)
	for avatar in Avatars.LIST:
		var choice := Button.new(); choice.custom_minimum_size=Vector2(170,180); choice.focus_mode=Control.FOCUS_NONE; Ui.style_button(choice, Color(0.86,0.80,0.70), 15)
		var av := ActorView.new(); av.position=Vector2(22,4); av.size=Vector2(126,120); av.mouse_filter=Control.MOUSE_FILTER_IGNORE; av.setup_model(String(avatar["model"]),1.7,0.0,true); choice.add_child(av)
		var lab := Ui.label(String(avatar["label"]),17,Ui.DARK); lab.position=Vector2(4,132); lab.size=Vector2(160,28); choice.add_child(lab)
		choice.pressed.connect(func() -> void:
			Profiles.set_avatar(profile_id, String(avatar["id"]))
			_close_modal()
			_refresh()
		)
		grid.add_child(choice)
	var close := Ui.button("Annuler", 24, Ui.NEUTRAL_BUTTON); close.pressed.connect(_close_modal); box.add_child(close)

func _close_modal() -> void:
	if _modal: _modal.queue_free(); _modal=null

func on_back() -> void:
	change_player.emit()
