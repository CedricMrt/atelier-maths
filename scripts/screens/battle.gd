extends Control
## Le combat de calcul : une scène 2.5D fixe.
## Décor illustré, héros à gauche, créature ou gardien à droite, le calcul au centre, quatre réponses.
##
## Une bonne réponse : le héros lance une attaque et un segment s'éteint.
## Une erreur : rien ne se perd, un message d'encouragement, on réessaie.
## L'indice est gratuit. Aucun chronomètre, aucun dégât pour le héros.

signal exit_requested
signal replay_requested(zone_id: String)
signal map_requested
signal change_hero_requested

const Ui = preload("res://scripts/ui/ui.gd")
const Avatars = preload("res://scripts/data/avatars.gd")
const Zones = preload("res://scripts/data/zones.gd")
const ZoneRun = preload("res://scripts/logic/zone_run.gd")
const ModelView = preload("res://scripts/ui/model_view.gd")
const Scenery = preload("res://scripts/ui/scenery.gd")
const SegmentBar = preload("res://scripts/ui/segment_bar.gd")
const ManaBar = preload("res://scripts/ui/mana_bar.gd")
const DotsVisual = preload("res://scripts/ui/dots_visual.gd")

const HERO_X := -3.5
const ENEMY_X := 3.5
const HERO_HEIGHT := 2.4
const CREATURE_HEIGHT := 2.1
const GUARDIAN_HEIGHT := 3.2

const ORB_COLOR := Color(0.45, 0.95, 1.0)

const PRAISES := ["Bravo !", "Bien joué !", "Super !", "Excellent !", "Génial !", "Bravo, continue !"]
const ENCOURAGEMENTS := [
	"Presque ! Essaie encore.",
	"Pas grave, on réessaie !",
	"Réfléchis bien, tu peux y arriver !",
	"Essaie une autre réponse.",
	"Tu y es presque !",
]

var profile_id: String = ""
var zone_id: String = ""

var _run
var _zone: Dictionary = {}
var _locked := true
var _wrong_in_row := 0
var _rng := RandomNumberGenerator.new()

var _scenery
var _stage
var _zone_label: Label
var _progress_label: Label
var _stars_label: Label
var _mana
var _hint_button: Button
var _question_label: Label
var _dots
var _hint_label: Label
var _buttons: Array = []
var _segments
var _enemy_label: Label
var _message: Label


func _ready() -> void:
	_rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


## À appeler une fois l'écran ajouté à l'arbre.
func start(p_profile_id: String, p_zone_id: String) -> void:
	profile_id = p_profile_id
	zone_id = p_zone_id
	_zone = Zones.get_zone(zone_id)
	_run = ZoneRun.new(zone_id)

	_scenery.setup(zone_id)
	_zone_label.text = String(_zone["label"])
	_mana.value = Profiles.mana(profile_id)
	_refresh_stars()

	var profile: Dictionary = Profiles.get_profile(profile_id)
	var avatar := Avatars.get_avatar(String(profile.get("avatar_id", "mage")))
	_stage.set_model("hero", avatar["model"], HERO_HEIGHT, HERO_X, 55.0, avatar["rig"] == "medium")

	_begin_encounter()
	_next_question()


# ---------- Construction de l'écran ----------

func _build() -> void:
	_scenery = Scenery.new()
	add_child(_scenery)

	_stage = ModelView.new(6.0, 1.9, 6.0)
	add_child(_stage)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	column.add_child(_build_top_bar())

	var card_row := CenterContainer.new()
	column.add_child(card_row)
	card_row.add_child(_build_question_card())

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	column.add_child(_build_answers())

	# La barre de segments et le nom restent au-dessus de la créature.
	_enemy_label = Ui.label("", 30, Color.WHITE)
	_enemy_label.custom_minimum_size = Vector2(320, 40)
	_enemy_label.add_theme_constant_override("outline_size", 8)
	_enemy_label.add_theme_color_override("font_outline_color", Ui.DARK_TEXT)
	_enemy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_enemy_label)

	_segments = SegmentBar.new()
	add_child(_segments)

	_message = Ui.label("", 60, Color.WHITE)
	_message.anchor_left = 0.15
	_message.anchor_right = 0.85
	_message.anchor_top = 0.43
	_message.anchor_bottom = 0.53
	_message.add_theme_constant_override("outline_size", 14)
	_message.add_theme_color_override("font_outline_color", Ui.DARK_TEXT)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.modulate.a = 0.0
	add_child(_message)


func _build_top_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 18)

	var back := Ui.button("Retour", 28, Ui.NEUTRAL_BUTTON)
	back.custom_minimum_size = Vector2(150, 70)
	back.pressed.connect(func() -> void: exit_requested.emit())
	bar.add_child(back)

	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	_zone_label = Ui.label("", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_zone_label.add_theme_constant_override("outline_size", 8)
	_zone_label.add_theme_color_override("font_outline_color", Ui.DARK_TEXT)
	titles.add_child(_zone_label)
	_progress_label = Ui.label("", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_progress_label.add_theme_constant_override("outline_size", 6)
	_progress_label.add_theme_color_override("font_outline_color", Ui.DARK_TEXT)
	titles.add_child(_progress_label)
	bar.add_child(titles)

	_hint_button = Ui.button("Indice", 30, Ui.TURQUOISE)
	_hint_button.custom_minimum_size = Vector2(170, 70)
	_hint_button.pressed.connect(_on_hint)
	bar.add_child(_hint_button)

	_mana = ManaBar.new()
	_mana.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(_mana)

	_stars_label = Ui.label("", 32, Ui.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_stars_label.custom_minimum_size = Vector2(110, 0)
	_stars_label.add_theme_constant_override("outline_size", 8)
	_stars_label.add_theme_color_override("font_outline_color", Ui.DARK_TEXT)
	bar.add_child(_stars_label)

	return bar


func _build_question_card() -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	var style := Ui.flat(Ui.CREAM, 40, 6, Color.WHITE)
	style.content_margin_left = 30
	style.content_margin_right = 30
	style.content_margin_top = 14
	style.content_margin_bottom = 16
	card.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	_question_label = Ui.label("", 92, Ui.DARK_TEXT)
	box.add_child(_question_label)

	_dots = DotsVisual.new()
	_dots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_dots)

	_hint_label = Ui.label("", 30, Color(0.04, 0.45, 0.50))
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(500, 0)
	_hint_label.visible = false
	box.add_child(_hint_label)

	return card


func _build_answers() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)

	for i in ZoneRun.Calc.CHOICE_COUNT:
		var button := Ui.button("", 68, Ui.ORANGE)
		button.custom_minimum_size = Vector2(240, 120)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_choice.bind(i))
		row.add_child(button)
		_buttons.append(button)

	return row


func _process(_delta: float) -> void:
	if _stage == null or not _stage.has_slot("enemy"):
		return

	var point: Vector2 = _stage.screen_point("enemy", 0.3)
	_segments.position = Vector2(point.x - _segments.size.x / 2.0, point.y - 34.0)
	_enemy_label.position = Vector2(point.x - _enemy_label.custom_minimum_size.x / 2.0, point.y - 82.0)


# ---------- Déroulement ----------

func _begin_encounter() -> void:
	var enemy = _run.current()
	var height := GUARDIAN_HEIGHT if enemy.is_guardian() else CREATURE_HEIGHT
	_stage.set_model("enemy", enemy.model, height, ENEMY_X, -55.0, false)
	_stage.pop_in("enemy")

	_segments.setup(enemy.total)
	_enemy_label.text = String(enemy.label)

	if enemy.is_guardian():
		_progress_label.text = "Le gardien !"
	else:
		_progress_label.text = "Créature %d sur %d" % [_run.index + 1, ZoneRun.CREATURES_PER_ZONE]


func _next_question() -> void:
	var q: Dictionary = _run.next_question()
	_question_label.text = String(q["text"])
	_dots.setup(q["visual"] if q["visual_always"] else {})
	_hint_label.visible = false
	_wrong_in_row = 0

	for i in _buttons.size():
		var button: Button = _buttons[i]
		button.text = str(q["choices"][i])
		button.disabled = false

	_locked = false


func _on_choice(index: int) -> void:
	if _locked:
		return

	var q: Dictionary = _run.question
	var choice := int(q["choices"][index])
	_locked = true
	var result: Dictionary = _run.submit(choice)

	if not result["correct"]:
		# Une erreur ne coûte rien : le bouton se grise et l'enfant réessaie.
		(_buttons[index] as Button).disabled = true
		_wrong_in_row += 1
		_say(ENCOURAGEMENTS[_rng.randi() % ENCOURAGEMENTS.size()], Color(1.0, 0.93, 0.75))
		_stage.play_once("enemy", ["no"])

		if _wrong_in_row >= 2:
			_pulse_hint()

		_locked = false
		return

	Profiles.add_stars(profile_id, Profiles.STARS_PER_CORRECT)
	_refresh_stars()
	_say(PRAISES[_rng.randi() % PRAISES.size()], Color.WHITE)

	_stage.play_once("hero", ModelView.ANIM_ATTACK)
	await get_tree().create_timer(0.3).timeout
	await _stage.shoot("hero", "enemy", ORB_COLOR)

	_segments.set_removed(_run.current().removed)
	_stage.hit("enemy")
	await get_tree().create_timer(0.5).timeout

	if result["finished"]:
		await _finish_zone()
	elif result["defeated"]:
		await _next_encounter()
	else:
		_next_question()


func _next_encounter() -> void:
	await _stage.defeat("enemy")
	_stage.hop("hero")
	_stage.play_once("hero", ModelView.ANIM_CHEER)
	await get_tree().create_timer(0.5).timeout

	_run.advance()
	_begin_encounter()
	_next_question()


func _finish_zone() -> void:
	await _stage.defeat("enemy")
	_stage.hop("hero")
	_stage.play("hero", ModelView.ANIM_CHEER, true)

	var total: int = _run.total_correct() + _run.total_wrong()
	var accuracy := 1.0 if total == 0 else float(_run.total_correct()) / float(total)
	var mana_before: int = Profiles.mana(profile_id)
	var cleared_before: Array = Profiles.cleared_zones(profile_id)

	Profiles.record_guardian_cleared(profile_id, zone_id, accuracy)

	await get_tree().create_timer(0.7).timeout
	_show_victory(mana_before, cleared_before)


# ---------- Indice et messages ----------

func _on_hint() -> void:
	if _locked or _run == null or _run.question.is_empty():
		return

	if _hint_label.visible:
		return

	_run.use_hint()
	var q: Dictionary = _run.question
	_hint_label.text = String(q["hint"])
	_hint_label.visible = true

	if not (q["visual"] as Dictionary).is_empty():
		_dots.setup(q["visual"])


func _pulse_hint() -> void:
	var tween := create_tween().set_loops(3)
	tween.tween_property(_hint_button, "modulate", Color(1.5, 1.5, 1.5), 0.25)
	tween.tween_property(_hint_button, "modulate", Color.WHITE, 0.25)


func _say(text: String, color: Color) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	_message.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(0.9)
	tween.tween_property(_message, "modulate:a", 0.0, 0.4)


func _refresh_stars() -> void:
	_stars_label.text = "%d" % int(Profiles.get_profile(profile_id).get("stars", 0))


# ---------- Victoire ----------

func _show_victory(mana_before: int, cleared_before: Array) -> void:
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.08, 0.16, 0.55)
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(900, 0)
	var style := Ui.flat(Ui.CREAM, 44, 8, Ui.GOLD)
	style.content_margin_left = 40
	style.content_margin_right = 40
	style.content_margin_top = 28
	style.content_margin_bottom = 30
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)

	var profile: Dictionary = Profiles.get_profile(profile_id)
	var guardian = _run.encounters[_run.encounters.size() - 1]

	box.add_child(Ui.label("Zone libérée !", 84, Ui.ORANGE))
	box.add_child(Ui.label("Bravo %s ! %s s'incline." % [profile.get("name", ""), guardian.label], 38, Ui.DARK_TEXT))

	var hints: int = _run.total_hints()
	var summary := "%d bonnes réponses" % _run.total_correct()

	if hints > 0:
		summary += " · %d indice%s utilisé%s" % [hints, "s" if hints > 1 else "", "s" if hints > 1 else ""]

	box.add_child(Ui.label(summary, 28, Color(0.30, 0.38, 0.48)))

	var mana := ManaBar.new()
	mana.value = mana_before
	mana.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(mana)

	var mana_after: int = Profiles.mana(profile_id)
	box.add_child(Ui.label("Mana : %d sur %d" % [mana_after, Zones.COUNT], 30, Color(0.04, 0.45, 0.50)))

	var unlocked := _newly_unlocked(cleared_before)

	if not unlocked.is_empty():
		box.add_child(Ui.label("Nouvelle zone ouverte : %s" % unlocked, 32, Ui.DARK_TEXT))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)

	var replay := Ui.button("Rejouer", 36, Ui.ORANGE)
	replay.custom_minimum_size = Vector2(0, 96)
	replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay.pressed.connect(func() -> void: replay_requested.emit(zone_id))
	row.add_child(replay)

	var map_button := Ui.button("Carte des zones", 36, Ui.TURQUOISE)
	map_button.custom_minimum_size = Vector2(0, 96)
	map_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_button.pressed.connect(func() -> void: map_requested.emit())
	row.add_child(map_button)

	var hero_button := Ui.button("Changer de héros", 36, Ui.NEUTRAL_BUTTON)
	hero_button.custom_minimum_size = Vector2(0, 96)
	hero_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_button.pressed.connect(func() -> void: change_hero_requested.emit())
	row.add_child(hero_button)

	# Le cristal de mana se remplit sous les yeux de l'enfant.
	if mana_after > mana_before:
		await get_tree().create_timer(0.5).timeout
		mana.fill_to(mana_after)


## Le nom de la zone qui vient de s'ouvrir grâce à ce gardien, ou "" si aucune.
func _newly_unlocked(cleared_before: Array) -> String:
	var cleared_now: Array = Profiles.cleared_zones(profile_id)

	for zone in Zones.LIST:
		var id: String = zone["id"]

		if Zones.is_unlocked(id, cleared_now) and not Zones.is_unlocked(id, cleared_before):
			return String(zone["label"])

	return ""
