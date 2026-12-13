extends Control
## Combat d'une zone : 10 créatures puis le gardien, fond panoramique répété en miroir.

signal map_requested
signal replay_requested(zone_id: String)
signal change_hero_requested

const Ui = preload("res://scripts/ui/ui.gd")
const Zones = preload("res://scripts/data/zones.gd")
const Avatars = preload("res://scripts/data/avatars.gd")
const ZoneRunScript = preload("res://scripts/logic/zone_run.gd")

const BG_PATHS := {
	"village": "res://assets/backgrounds/village_runes/Village_runes.png",
	"foret": "res://assets/backgrounds/foret_chiffres/Foret_chiffres.png",
	"grotte": "res://assets/backgrounds/grotte_cristaux/grotte_cristaux.png",
	"chateau": "res://assets/backgrounds/chateau_enigmes/chateau_enigmes.png",
	"marais": "res://assets/backgrounds/marais_brumes/marais_brumes.png",
}

var profile_id := ""
var zone_id := ""
var run
var _profile: Dictionary
var _zone: Dictionary
var _bg: Node2D
var _dim: ColorRect
var _hero: ActorView
var _enemy: ActorView
var _question_label: Label
var _answer_grid: GridContainer
var _answer_buttons: Array = []
var _challenge: Label
var _feedback: Label
var _hint_label: Label
var _enemy_name: Label
var _enemy_role: Label
var _pips: HBoxContainer
var _speech: Label
var _stars: Label
var _zone_title: Label
var _encounter_label: Label
var _popup: Control
var _locked := false

func setup(p_profile: String, p_zone: String) -> void:
	profile_id = p_profile
	zone_id = p_zone
	_profile = Profiles.get_profile(profile_id)
	_zone = Zones.get_zone(zone_id)
	run = ZoneRunScript.new(zone_id)
	_build()
	_update_encounter(true)
	_next_question()

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_background()
	_build_actors()
	_build_hud()
	_build_question_card()

func _build_background() -> void:
	var tex: Texture2D = load(String(BG_PATHS.get(zone_id, BG_PATHS["village"])))
	var h := float(tex.get_height())
	var s := 720.0 / h
	var w := float(tex.get_width()) * s
	_bg = Node2D.new()
	add_child(_bg)
	for i in 14:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		sp.scale = Vector2(s, s)
		sp.position = Vector2(i * w, 0)
		sp.flip_h = (i % 2) == 1
		_bg.add_child(sp)
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.08, 0.10, 0.0)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

func _build_actors() -> void:
	_hero = ActorView.new()
	_hero.position = Vector2(4, 225)
	_hero.size = Vector2(360, 440)
	_hero.custom_minimum_size = Vector2(360, 440)
	var av: Dictionary = Avatars.get_avatar(String(_profile.get("avatar_id", "")))
	_hero.setup_model(String(av["model"]), 1.7, PI / 2.0, true)
	add_child(_hero)
	_enemy = ActorView.new()
	_enemy.position = Vector2(910, 225)
	_enemy.size = Vector2(360, 440)
	_enemy.custom_minimum_size = Vector2(360, 440)
	_enemy.setup_model(String(run.current().model), 3.4 if run.current().is_guardian() else 1.8, -PI / 2.0, false)
	add_child(_enemy)

func _build_hud() -> void:
	var quit := Ui.button("QUITTER", 20, Color(0.03, 0.20, 0.25))
	quit.position = Vector2(20, 18)
	quit.size = Vector2(150, 54)
	quit.pressed.connect(func() -> void: map_requested.emit())
	add_child(quit)
	_zone_title = Ui.label(String(_zone["label"]).to_upper(), 30, Ui.DARK)
	_zone_title.position = Vector2(300, 12)
	_zone_title.size = Vector2(680, 40)
	add_child(_zone_title)
	_encounter_label = Ui.label("", 16, Color(0.08, 0.28, 0.30))
	_encounter_label.position = Vector2(300, 50)
	_encounter_label.size = Vector2(680, 25)
	add_child(_encounter_label)
	_stars = Ui.label("★ %d" % int(_profile.get("stars", 0)), 30, Ui.GOLD)
	_stars.position = Vector2(1080, 18)
	_stars.size = Vector2(180, 45)
	_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_stars)

	# panneau ennemi
	var ep := PanelContainer.new()
	ep.position = Vector2(905, 90)
	ep.size = Vector2(345, 130)
	ep.add_theme_stylebox_override("panel", Ui.flat(Color(0.03, 0.19, 0.23, 0.94), 18, 0, Color.WHITE, true))
	add_child(ep)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 2)
	ep.add_child(ev)
	_enemy_name = Ui.label("", 23, Ui.CREAM)
	ev.add_child(_enemy_name)
	_enemy_role = Ui.label("", 14, Ui.TEAL)
	ev.add_child(_enemy_role)
	_pips = HBoxContainer.new()
	_pips.add_theme_constant_override("separation", 5)
	ev.add_child(_pips)
	_speech = Ui.label("", 17, Ui.DARK)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sp := PanelContainer.new()
	sp.position = Vector2(925, 235)
	sp.size = Vector2(300, 70)
	sp.add_theme_stylebox_override("panel", Ui.flat(Ui.CREAM, 16, 0, Color.WHITE, true))
	sp.add_child(_speech)
	add_child(sp)

func _build_question_card() -> void:
	var card := PanelContainer.new()
	card.position = Vector2(300, 88)
	card.size = Vector2(585, 455)
	card.add_theme_stylebox_override("panel", Ui.flat(Ui.CREAM, 22, 0, Color.WHITE, true))
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	_challenge = Ui.label("", 16, Color(0.05,0.28,0.30))
	_challenge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_challenge)
	_question_label = Ui.label("", 72, Ui.DARK)
	_question_label.custom_minimum_size = Vector2(0, 100)
	v.add_child(_question_label)
	v.add_child(Ui.label("Choisis une réponse", 16, Color(0.35,0.35,0.30)))
	_answer_grid = GridContainer.new()
	_answer_grid.columns = 2
	_answer_grid.add_theme_constant_override("h_separation", 10)
	_answer_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(_answer_grid)
	for i in 4:
		var b := Ui.button("", 30, Ui.ORANGE)
		b.custom_minimum_size = Vector2(245, 70)
		b.pressed.connect(_on_answer.bind(i))
		_answer_buttons.append(b)
		_answer_grid.add_child(b)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	v.add_child(bottom)
	var hint := Ui.button("INDICE", 18, Ui.TEAL)
	hint.custom_minimum_size = Vector2(140, 45)
	hint.pressed.connect(_on_hint)
	bottom.add_child(hint)
	_hint_label = Ui.label("Sans chrono · une erreur ne coûte rien", 13, Color(0.32,0.38,0.34))
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_hint_label)
	_feedback = Ui.label("Choisis la bonne réponse pour lancer ton attaque.", 18, Ui.DARK)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fp := PanelContainer.new()
	fp.position = Vector2(430, 635)
	fp.size = Vector2(620, 62)
	fp.add_theme_stylebox_override("panel", Ui.flat(Color(1,0.97,0.88,0.96), 18, 0, Color.WHITE, true))
	fp.add_child(_feedback)
	add_child(fp)

func _update_encounter(scroll: bool) -> void:
	var e: Encounter = run.current() as Encounter
	_enemy_name.text = String(e.label).to_upper()
	_enemy_role.text = "GARDIEN DE LA ZONE" if e.is_guardian() else "CRÉATURE"
	_speech.text = "\"Tu ne m’auras pas !\"" if e.is_guardian() else "\"Approche, petit malin !\""
	var total := int(e.total)
	for c in _pips.get_children():
		c.queue_free()
	for i in total:
		var pip := Ui.label("◆", 22, Ui.TEAL if i < e.segments_left() else Color(0.14,0.35,0.36))
		_pips.add_child(pip)
	_encounter_label.text = "NUMÉRIA · RENCONTRE %d / %d" % [int(run.index)+1, int(run.encounter_count())]
	_stars.text = "★ %d" % int(Profiles.get_profile(profile_id).get("stars", 0))
	# nouvel ennemi
	if scroll:
		var new_enemy := ActorView.new()
		new_enemy.position = Vector2(910, 225)
		new_enemy.size = Vector2(360, 440)
		new_enemy.custom_minimum_size = Vector2(360, 440)
		new_enemy.setup_model(String(e.model), 3.4 if e.is_guardian() else 1.8, -PI / 2.0, false)
		_enemy.queue_free()
		_enemy = new_enemy
		add_child(_enemy)
		move_child(_enemy, 3)
		var target_x := -float(run.index) * 1280.0
		var tw := create_tween()
		tw.tween_property(_bg, "position:x", target_x, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var boss := e.is_guardian()
		var tw2 := create_tween()
		tw2.tween_property(_dim, "color:a", 0.22 if boss else 0.0, 0.7)

func _next_question() -> void:
	_locked = false
	var q: Dictionary = run.next_question()
	_question_label.text = String(q["text"])
	var e: Encounter = run.current() as Encounter
	_challenge.text = "DÉFI %d / %d" % [int(e.total) - int(e.segments_left()) + 1, int(e.total)]
	var choices: Array = q["choices"]
	for i in _answer_buttons.size():
		_answer_buttons[i].text = str(choices[i])
		_answer_buttons[i].disabled = false
	_hint_label.text = "Sans chrono · une erreur ne coûte rien"
	_feedback.text = "Choisis la bonne réponse pour lancer ton attaque."

func _on_answer(index: int) -> void:
	if _locked or _popup != null:
		return
	var result: Dictionary = run.submit(index)
	if not result["correct"]:
		_feedback.text = "Presque ! Essaie encore, tu ne perds rien."
		_enemy.play_hit()
		return
	_locked = true
	Profiles.add_stars(profile_id, Profiles.STARS_PER_CORRECT)
	_stars.text = "★ %d" % int(Profiles.get_profile(profile_id).get("stars", 0))
	_hero.play_attack()
	_feedback.text = "Bien joué ! Ton attaque touche le gardien."
	_update_pips()
	await get_tree().create_timer(0.45).timeout
	if result["defeated"]:
		_feedback.text = "Créature vaincue !" if not run.is_last() else "Le gardien s’incline !"
		await get_tree().create_timer(0.9).timeout
		if result["finished"]:
			_finish_zone()
			return
		run.advance()
		_update_encounter(true)
		_next_question()
	else:
		_next_question()

func _update_pips() -> void:
	var e: Encounter = run.current() as Encounter
	var i := 0
	for c in _pips.get_children():
		(c as Label).add_theme_color_override("font_color", Ui.TEAL if i < e.segments_left() else Color(0.14,0.35,0.36))
		i += 1

func _on_hint() -> void:
	if _locked:
		return
	run.use_hint()
	_hint_label.text = "Indice : " + String(run.question.get("hint", "Compte sur tes doigts."))

func _finish_zone() -> void:
	var correct := int(run.total_correct())
	var wrong := int(run.total_wrong())
	var accuracy := float(correct) / maxf(1.0, float(correct + wrong))
	Profiles.record_guardian_cleared(profile_id, zone_id, accuracy)
	_show_popup()

func _show_popup() -> void:
	_popup = Control.new()
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_popup)
	_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_feedback.visible = false
	_feedback.get_parent().visible = false
	var dim := ColorRect.new(); dim.color = Color(0.01,0.07,0.09,0.64); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _popup.add_child(dim)
	var panel := PanelContainer.new(); panel.position = Vector2(270, 205); panel.size = Vector2(740, 300)
	panel.add_theme_stylebox_override("panel", Ui.flat(Ui.CREAM, 28, 6, Ui.GOLD, true)); _popup.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); panel.add_child(v)
	v.add_child(Ui.label("ZONE LIBÉRÉE !", 48, Ui.ORANGE))
	v.add_child(Ui.label("Bravo %s ! Le gardien s’incline." % String(_profile["name"]), 22, Ui.DARK))
	var e: Encounter = run.current() as Encounter
	v.add_child(Ui.label("%d / %d au combat final" % [int(e.correct), int(e.total)], 18, Color(0.38,0.42,0.38)))
	var m := Profiles.mana(profile_id)
	var mana := ""
	for i in Zones.COUNT: mana += "◆" if i < m else "◇"
	v.add_child(Ui.label("Mana : %s" % mana, 19, Ui.DARK))
	var idx := Zones.index_of(zone_id)
	if idx >= 0 and idx + 1 < Zones.LIST.size():
		v.add_child(Ui.label("Nouvelle zone ouverte : " + String(Zones.LIST[idx+1]["label"]), 18, Color(0.30,0.38,0.34)))
	var actions := HBoxContainer.new(); actions.alignment = BoxContainer.ALIGNMENT_CENTER; actions.add_theme_constant_override("separation", 12); v.add_child(actions)
	var replay := Ui.button("Rejouer", 22, Ui.ORANGE); replay.custom_minimum_size = Vector2(150, 52); replay.pressed.connect(func() -> void: replay_requested.emit(zone_id)); actions.add_child(replay)
	var map := Ui.button("Carte des zones", 22, Ui.TEAL); map.custom_minimum_size = Vector2(220, 52); map.pressed.connect(func() -> void: map_requested.emit()); actions.add_child(map)
	var hero := Ui.button("Changer de héros", 22, Ui.NEUTRAL_BUTTON); hero.custom_minimum_size = Vector2(230, 52); hero.pressed.connect(func() -> void: change_hero_requested.emit()); actions.add_child(hero)

func on_back() -> void:
	map_requested.emit()
