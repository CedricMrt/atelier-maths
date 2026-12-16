extends Control

const GemsScript = preload("res://scripts/ui/mana_gems.gd")
## Carte du royaume : cinq tuiles illustrées par les fonds de zone.

signal zone_started(zone_id: String)
signal change_player

const Ui = preload("res://scripts/ui/ui.gd")
const Zones = preload("res://scripts/data/zones.gd")
const Avatars = preload("res://scripts/data/avatars.gd")

const BG_PATHS := {
	"village": "res://assets/backgrounds/village_runes/Village_runes.png",
	"foret": "res://assets/backgrounds/foret_chiffres/Foret_chiffres.png",
	"grotte": "res://assets/backgrounds/grotte_cristaux/grotte_cristaux.png",
	"chateau": "res://assets/backgrounds/chateau_enigmes/chateau_enigmes.png",
	"marais": "res://assets/backgrounds/marais_brumes/marais_brumes.png",
}

var profile_id := ""
var _profile: Dictionary
var _cards: HBoxContainer
var _title: Label
var _mana: Label
var _stars: Label
var _gems
var _mana_count: Label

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
	for side in ["left", "right", "top", "bottom"]:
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
	# Le mana : 5 cristaux, un par gardien vaincu. Le prochain à gagner bat doucement.
	var mana_row := HBoxContainer.new()
	mana_row.add_theme_constant_override("separation", 12)
	left.add_child(mana_row)
	mana_row.add_child(Ui.label("Mana", 22, Color(0.80, 0.70, 1.0)))
	_gems = GemsScript.new(34.0)
	mana_row.add_child(_gems)
	_mana_count = Ui.label("", 22, Color(0.80, 0.70, 1.0))
	mana_row.add_child(_mana_count)
	var right := VBoxContainer.new()
	top.add_child(right)
	_stars = Ui.label("", 25, Ui.GOLD)
	_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_stars)
	var hint := Ui.label("Choisis une zone pour avancer.", 17, Ui.SOFT_TEXT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(hint)
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 10)
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_cards)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 14)
	root.add_child(bottom)
	var player := Ui.button("Changer de joueur", 23, Ui.NEUTRAL_BUTTON)
	player.pressed.connect(func() -> void: change_player.emit())
	bottom.add_child(player)

func _refresh() -> void:
	_profile = Profiles.get_profile(profile_id)
	if _profile.is_empty():
		return
	var avatar: Dictionary = Avatars.get_avatar(String(_profile.get("avatar_id", "")))
	var m := Profiles.mana(profile_id)
	_mana.text = "%s, %s" % [String(_profile["name"]), String(avatar["label"])]
	_gems.value = m
	_gems.pulse_next = m < Zones.COUNT
	_mana_count.text = "%d / %d" % [m, Zones.COUNT]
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
	card.custom_minimum_size = Vector2(226, 380)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Fond arrondi : le décor et le voile sont découpés par un shader (clip_contents ne sait
	# découper qu'en rectangle), puis le liseré doré est dessiné PAR-DESSUS, coins compris.
	card.add_theme_stylebox_override("panel", Ui.flat(Color(0, 0, 0, 0), CARD_RADIUS, 0, Color(0, 0, 0, 0), true))

	# Le panneau « masque » (coins arrondis) découpe ses enfants : décor + voile.
	var mask := Panel.new()
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, CARD_RADIUS, 0, Color.WHITE, false))
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	card.add_child(mask)

	var tex := TextureRect.new()
	tex.texture = load(String(BG_PATHS.get(String(zone["id"]), BG_PATHS["village"])))
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(tex)
	var veil := ColorRect.new()
	veil.color = Color(0.01, 0.10, 0.12, 0.52 if unlocked else 0.76)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(veil)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	var number := Ui.label(str(index+1), 37, Ui.GOLD if unlocked else Color(0.40,0.56,0.60))
	v.add_child(number)
	var name := Ui.label(String(zone["label"]), 23, Ui.CREAM if unlocked else Color(0.54,0.70,0.73))
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size = Vector2(190, 58)
	v.add_child(name)
	var guardian := Ui.label("Gardien : " + String(zone["guardian"]["label"]), 16, Ui.GOLD if unlocked else Color(0.50,0.66,0.70))
	guardian.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(guardian)
	var content := Ui.label(String(zone["content"]), 15, Color(0.86,0.95,0.92) if unlocked else Color(0.50,0.65,0.68))
	content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.custom_minimum_size = Vector2(190, 70)
	v.add_child(content)
	var spacer := Control.new(); spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(spacer)
	var b := Ui.button("Jouer" if unlocked else "Fermée", 22, Ui.ORANGE if unlocked else Color(0.07,0.16,0.20))
	b.disabled = not unlocked
	if unlocked:
		b.pressed.connect(func() -> void: zone_started.emit(String(zone["id"])))
	v.add_child(b)

	if done:
		var ring := Panel.new()
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.add_theme_stylebox_override("panel", Ui.flat(Color(0, 0, 0, 0), CARD_RADIUS, 3, Ui.GOLD, false))
		card.add_child(ring)
	return card

const CARD_RADIUS := 22
