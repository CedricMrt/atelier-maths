extends Control

const GemsScript = preload("res://scripts/ui/mana_gems.gd")
## Combat d'une zone : dix créatures puis le gardien, avec une courte course avant chaque rencontre.

signal map_requested
signal replay_requested(zone_id: String)

const Ui = preload("res://scripts/ui/ui.gd")
const SpellFx = preload("res://scripts/ui/spell_fx.gd")
const MUSIC_PATH := "res://assets/sons/battle.mp3"
const MUSIC_DB := -10.0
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

# Échelle du monde : 1 unité = WORLD_PPU pixels, pour le héros, les créatures et les gardiens.
const WORLD_PPU := 120.0
## Ligne de sol (y des pieds) propre à chaque décor : les personnages marchent sur le chemin.
const GROUNDS := {"village": 588.0, "foret": 576.0, "grotte": 580.0, "chateau": 625.0, "marais": 565.0}
const DEFAULT_GROUND := 625.0
const HERO_HEIGHT := 2.5
const HERO_MAX_WIDTH := 2.8
const CREATURE_HEIGHT := 1.5
const CREATURE_MAX_WIDTH := 2.3
const BOSS_HEIGHT := 3.2
const BOSS_MAX_WIDTH := 3.2

var profile_id := ""
var zone_id := ""
var run
var _profile: Dictionary
var _zone: Dictionary
var _bg: Node2D
var _dim: ColorRect
var _ui_root: Control
var _hero: ActorView
var _enemy: ActorView
var _question_label: Label
var _answer_grid: GridContainer
var _answer_buttons: Array = []
var _choices: Array = []
var _challenge: Label
var _feedback: Label
var _hint_label: Label
var _enemy_name: Label
var _enemy_role: Label
var _pips: HBoxContainer
var _speech: Label
var _stars: Label
var _encounter_label: Label
var _popup: Control
var _fx: Node2D
var _music: AudioStreamPlayer
var _locked := false

func setup(p_profile: String, p_zone: String) -> void:
	profile_id = p_profile
	zone_id = p_zone
	_profile = Profiles.get_profile(profile_id)
	_zone = Zones.get_zone(zone_id)
	run = ZoneRunScript.new(zone_id)
	_build()
	_update_encounter(false)
	_next_question()
	_play_intro(true)

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_background()
	_build_actors()
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui_root)
	_build_hud()
	_build_question_card()
	_fx = Node2D.new()
	_fx.z_index = 20
	add_child(_fx)
	_start_music()

func _build_background() -> void:
	var tex: Texture2D = load(String(BG_PATHS.get(zone_id, BG_PATHS["village"])))
	var s := 720.0 / float(tex.get_height())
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

func _ground_y() -> float:
	return float(GROUNDS.get(zone_id, DEFAULT_GROUND))

func _hero_hand() -> Vector2:
	return Vector2(255, _ground_y() - 145.0)

func _build_actors() -> void:
	_hero = ActorView.new()
	_hero.position = Vector2(-20, _ground_y() - 430.0)
	_hero.size = Vector2(340, 430)
	_hero.custom_minimum_size = Vector2(340, 430)
	var av: Dictionary = Avatars.get_avatar(String(_profile.get("avatar_id", "")))
	_hero.setup_model(String(av["model"]), HERO_HEIGHT, PI / 2.0, true, WORLD_PPU, HERO_MAX_WIDTH)
	add_child(_hero)
	_enemy = _make_enemy(run.current() as Encounter)
	add_child(_enemy)

## Un ennemi à la bonne taille : tout le monde est cadré à la même échelle (WORLD_PPU), donc une
## créature est vraiment plus petite que le héros, et le gardien plus grand que lui.
## Les pieds de tous les personnages reposent sur la même ligne (y = _ground_y()).
func _make_enemy(e: Encounter) -> ActorView:
	var view := ActorView.new()
	var boss := e.is_guardian()
	view.size = Vector2(400, 420) if boss else Vector2(300, 315)
	view.position = Vector2(860 if boss else 945, _ground_y() - view.size.y)
	view.custom_minimum_size = view.size
	view.setup_model(String(e.model), BOSS_HEIGHT if boss else CREATURE_HEIGHT, -PI / 2.0, false, WORLD_PPU, BOSS_MAX_WIDTH if boss else CREATURE_MAX_WIDTH)
	return view

func _build_hud() -> void:
	var quit := Ui.wood_button("QUITTER", 20)
	quit.position = Vector2(20, 18)
	quit.size = Vector2(150, 54)
	quit.pressed.connect(func() -> void: map_requested.emit())
	_ui_root.add_child(quit)

	# Le mana, en petit dans le coin : il se remplit à chaque gardien vaincu (jamais dépensé).
	var mana_plaque := PanelContainer.new()
	mana_plaque.position = Vector2(20, 82)
	mana_plaque.add_theme_stylebox_override("panel", Ui.wood_panel_style())
	_ui_root.add_child(mana_plaque)
	var mana_box := VBoxContainer.new()
	mana_box.add_theme_constant_override("separation", 0)
	mana_plaque.add_child(mana_box)
	var mana_caption := Ui.label("MANA", 12, Ui.GOLD)
	mana_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mana_box.add_child(mana_caption)
	var mana_gems = GemsScript.new(22.0)
	mana_gems.value = Profiles.mana(profile_id)
	mana_box.add_child(mana_gems)

	var header := PanelContainer.new()
	header.position = Vector2(285, -6)
	header.size = Vector2(710, 96)
	var header_style := Ui.bar_style()
	header_style.content_margin_top = 28
	header_style.content_margin_bottom = 10
	header.add_theme_stylebox_override("panel", header_style)
	_ui_root.add_child(header)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	header.add_child(hv)
	var zone_title := Ui.label(String(_zone["label"]).to_upper(), 25, Ui.DARK)
	zone_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(zone_title)
	_encounter_label = Ui.label("", 13, Ui.BROWN_TEXT)
	_encounter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(_encounter_label)
	_stars = Ui.label("★ %d" % int(_profile.get("stars", 0)), 30, Ui.GOLD)
	_stars.position = Vector2(1080, 18)
	_stars.size = Vector2(180, 45)
	_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui_root.add_child(_stars)

	var ep := PanelContainer.new()
	ep.position = Vector2(905, 62)
	ep.size = Vector2(345, 174)
	ep.add_theme_stylebox_override("panel", Ui.boss_panel_style())
	_ui_root.add_child(ep)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 1)
	ep.add_child(ev)
	_enemy_name = Ui.label("", 22, Ui.CREAM)
	ev.add_child(_enemy_name)
	_enemy_role = Ui.label("", 13, Ui.TEAL)
	ev.add_child(_enemy_role)
	_pips = HBoxContainer.new()
	_pips.alignment = BoxContainer.ALIGNMENT_CENTER
	_pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pips.add_theme_constant_override("separation", 5)
	ev.add_child(_pips)

	_speech = Ui.label("", 16, Ui.DARK)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sp := PanelContainer.new()
	sp.position = Vector2(915, 240)
	sp.size = Vector2(325, 76)
	sp.add_theme_stylebox_override("panel", Ui.bar_style())
	sp.add_child(_speech)
	_ui_root.add_child(sp)

func _build_question_card() -> void:
	var card := PanelContainer.new()
	card.position = Vector2(320, 104)
	card.size = Vector2(570, 455)
	card.add_theme_stylebox_override("panel", Ui.parchment_style())
	_ui_root.add_child(card)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	_challenge = Ui.label("", 16, Color(0.05,0.28,0.30))
	_challenge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_challenge)
	_question_label = Ui.label("", 68, Ui.DARK)
	_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question_label.custom_minimum_size = Vector2(0, 92)
	v.add_child(_question_label)
	var choose := Ui.label("Choisis une réponse", 16, Color(0.35,0.35,0.30))
	choose.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(choose)
	_answer_grid = GridContainer.new()
	_answer_grid.columns = 2
	_answer_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_answer_grid.add_theme_constant_override("h_separation", 10)
	_answer_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(_answer_grid)
	for i in 4:
		var b := Ui.answer_button(38)
		b.custom_minimum_size = Vector2(225, 80)
		b.pressed.connect(_on_answer.bind(i))
		_answer_buttons.append(b)
		_answer_grid.add_child(b)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	v.add_child(bottom)
	var hint := Ui.wood_button("INDICE", 18)
	hint.custom_minimum_size = Vector2(160, 54)
	hint.pressed.connect(_on_hint)
	bottom.add_child(hint)
	_hint_label = Ui.label("", 14, Color(0.32,0.38,0.34))
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(300, 30)
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_hint_label)
	_feedback = Ui.label("Choisis la bonne réponse pour lancer ton attaque.", 18, Ui.DARK)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fp := PanelContainer.new()
	fp.position = Vector2(430, 632)
	fp.size = Vector2(620, 70)
	fp.add_theme_stylebox_override("panel", Ui.bar_style())
	fp.add_child(_feedback)
	_ui_root.add_child(fp)

func _update_encounter(scroll: bool) -> void:
	var e: Encounter = run.current() as Encounter
	_enemy_name.text = String(e.label).to_upper()
	_enemy_role.text = "GARDIEN DE LA ZONE" if e.is_guardian() else "CRÉATURE"
	_speech.text = "\"Tu ne m’auras pas !\"" if e.is_guardian() else "\"Approche, petit malin !\""
	for c in _pips.get_children():
		c.queue_free()
	for i in int(e.total):
		var pip := PipView.new()
		pip.custom_minimum_size = Vector2(26, 26)
		pip.filled = i < int(e.segments_left())
		_pips.add_child(pip)
	_encounter_label.text = "NUMÉRIA · RENCONTRE %d / %d" % [int(run.index)+1, int(run.encounter_count())]
	_stars.text = "★ %d" % int(Profiles.get_profile(profile_id).get("stars", 0))
	if scroll:
		var new_enemy := _make_enemy(e)
		_enemy.queue_free()
		_enemy = new_enemy
		add_child(_enemy)
		move_child(_enemy, 3)

func _next_question() -> void:
	_locked = false
	var q: Dictionary = run.next_question()
	_choices = q["choices"]
	_question_label.text = String(q["text"])
	var e: Encounter = run.current() as Encounter
	_challenge.text = "DÉFI %d / %d" % [int(e.total) - int(e.segments_left()) + 1, int(e.total)]
	for i in _answer_buttons.size():
		_answer_buttons[i].text = str(_choices[i])
		_answer_buttons[i].disabled = false
	_hint_label.text = ""
	_feedback.text = "Choisis la bonne réponse pour lancer ton attaque."

func _enemy_center() -> Vector2:
	return _enemy.position + Vector2(_enemy.size.x * 0.5, _enemy.size.y * 0.55)

func _hero_glow() -> void:
	var tw := create_tween()
	tw.tween_property(_hero, "modulate", Color(1.5, 1.4, 1.1), 0.1)
	tw.tween_property(_hero, "modulate", Color.WHITE, 0.3)

## Bonne réponse : l'ennemi encaisse (éclair de lumière + petit recul).
func _enemy_struck() -> void:
	var base := _enemy.position
	var tw := create_tween()
	tw.tween_property(_enemy, "modulate", Color(2.4, 2.1, 1.6), 0.07)
	tw.parallel().tween_property(_enemy, "position:x", base.x + 22.0, 0.07)
	tw.tween_property(_enemy, "modulate", Color.WHITE, 0.25)
	tw.parallel().tween_property(_enemy, "position:x", base.x, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Mauvaise réponse : le sort s'éteint, l'ennemi esquive d'un petit saut (aucun dégât, aucune moquerie).
func _enemy_dodges() -> void:
	var base := _enemy.position.y
	var tw := create_tween()
	tw.tween_property(_enemy, "position:y", base - 26.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_enemy, "position:y", base, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _on_answer(index: int) -> void:
	if _locked or _popup != null:
		return
	var result: Dictionary = run.submit(int(_choices[index]))
	_locked = true
	_hero.play_attack()
	_hero_glow()
	if not result["correct"]:
		_feedback.text = "Presque ! Essaie encore, tu ne perds rien."
		await SpellFx.cast(_fx, _hero_hand(), _enemy_center(), false)
		_enemy_dodges()
		await get_tree().create_timer(0.25).timeout
		_locked = false
		return
	Profiles.add_stars(profile_id, Profiles.STARS_PER_CORRECT)
	_stars.text = "★ %d" % int(Profiles.get_profile(profile_id).get("stars", 0))
	_feedback.text = "Bien joué ! Ton attaque touche le gardien."
	await SpellFx.cast(_fx, _hero_hand(), _enemy_center(), true)
	_enemy_struck()
	_update_pips()
	await get_tree().create_timer(0.35).timeout
	if result["defeated"]:
		var boss: bool = run.is_last()
		_feedback.text = "Créature vaincue !" if not boss else "Le gardien s’incline !"
		if boss:
			_fade_music()
		await SpellFx.vanish(_fx, _enemy, _enemy_center(), boss)
		_enemy.visible = false
		await get_tree().create_timer(0.4).timeout
		if result["finished"]:
			_finish_zone()
			return
		run.advance()
		_update_encounter(true)
		_next_question()
		await _play_intro(false)
	else:
		_next_question()

# ---------- Musique du combat : du premier combat de la zone jusqu'au gardien ----------

func _start_music() -> void:
	var stream: AudioStream = null
	if ResourceLoader.exists(MUSIC_PATH):
		stream = load(MUSIC_PATH)
	elif FileAccess.file_exists(MUSIC_PATH):
		stream = AudioStreamMP3.load_from_file(MUSIC_PATH)
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.volume_db = -40.0
	add_child(_music)
	_music.play()
	create_tween().tween_property(_music, "volume_db", MUSIC_DB, 1.5)

func _fade_music() -> void:
	if _music == null:
		return
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -40.0, 1.6)
	tw.tween_callback(_music.stop)

func _update_pips() -> void:
	var e: Encounter = run.current() as Encounter
	var i := 0
	for c in _pips.get_children():
		(c as PipView).filled = i < int(e.segments_left())
		i += 1

func _on_hint() -> void:
	if _locked or _popup != null:
		return
	run.use_hint()
	_hint_label.text = "Indice : " + String(run.question.get("hint", "Compte sur tes doigts."))

func _play_intro(first: bool) -> void:
	_locked = true
	_ui_root.visible = false
	_enemy.visible = false
	_hero.visible = true
	_hero.position = Vector2(-320, _ground_y() - 430.0)
	_hero.play_run()
	var target_bg := -float(run.index) * 1280.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_hero, "position:x", -18.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_bg, "position:x", target_bg, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_hero.stop_run()
	_enemy.visible = true
	_enemy.modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(_enemy, "modulate:a", 1.0, 0.22)
	fade.parallel().tween_property(_ui_root, "modulate:a", 1.0, 0.18).from(0.0)
	_ui_root.visible = true
	_set_dim((run.current() as Encounter).is_guardian())
	_locked = false

func _set_dim(boss: bool) -> void:
	var tw := create_tween()
	tw.tween_property(_dim, "color:a", 0.22 if boss else 0.0, 0.5)

func _finish_zone() -> void:
	var correct := int(run.total_correct())
	var wrong := int(run.total_wrong())
	var accuracy := float(correct) / maxf(1.0, float(correct + wrong))
	var mana_before := Profiles.mana(profile_id)
	var was_cleared := Profiles.cleared_zones(profile_id).has(zone_id)
	Profiles.record_guardian_cleared(profile_id, zone_id, accuracy)
	_show_popup(mana_before, was_cleared)

func _show_popup(mana_before: int, was_cleared: bool) -> void:
	_popup = Control.new()
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_popup)
	_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_feedback.visible = false
	_feedback.get_parent().visible = false
	var dim := ColorRect.new(); dim.color = Color(0.01,0.07,0.09,0.64); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _popup.add_child(dim)
	var panel := PanelContainer.new(); panel.position = Vector2(270, 180); panel.size = Vector2(740, 340)
	panel.add_theme_stylebox_override("panel", Ui.parchment_style()); _popup.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); panel.add_child(v)
	v.add_child(Ui.label("ZONE LIBÉRÉE !", 48, Ui.ORANGE))
	v.add_child(Ui.label("Bravo %s ! Le gardien s’incline." % String(_profile["name"]), 22, Ui.DARK))
	var e: Encounter = run.current() as Encounter
	v.add_child(Ui.label("%d / %d au combat final" % [int(e.correct), int(e.total)], 18, Color(0.38,0.42,0.38)))
	# Le mana : les cristaux d'avant la victoire, puis le nouveau se remplit sous les yeux de l'enfant.
	var m := Profiles.mana(profile_id)
	var gems_row := HBoxContainer.new()
	gems_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gems_row.add_theme_constant_override("separation", 14)
	v.add_child(gems_row)
	gems_row.add_child(Ui.label("MANA", 20, Color(0.36, 0.20, 0.70)))
	var gems = GemsScript.new(40.0)
	gems.value = mana_before
	gems_row.add_child(gems)
	gems_row.add_child(Ui.label("%d / %d" % [m, Zones.COUNT], 22, Color(0.36, 0.20, 0.70)))
	if m > mana_before:
		get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if is_instance_valid(gems):
				gems.fill_to(m)
		)
	var idx := Zones.index_of(zone_id)
	if not was_cleared and idx >= 0 and idx + 1 < Zones.LIST.size():
		v.add_child(Ui.label("Nouvelle zone ouverte : " + String(Zones.LIST[idx+1]["label"]), 18, Color(0.30,0.38,0.34)))
	var actions := HBoxContainer.new(); actions.alignment = BoxContainer.ALIGNMENT_CENTER; actions.add_theme_constant_override("separation", 16); v.add_child(actions)
	var replay := Ui.wood_button("Rejouer", 22); replay.custom_minimum_size = Vector2(170, 52); replay.pressed.connect(func() -> void: replay_requested.emit(zone_id)); actions.add_child(replay)
	var map := Ui.wood_button("Carte des zones", 22); map.custom_minimum_size = Vector2(240, 52); map.pressed.connect(func() -> void: map_requested.emit()); actions.add_child(map)

func on_back() -> void:
	map_requested.emit()
