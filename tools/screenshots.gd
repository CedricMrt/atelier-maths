extends SceneTree
## Outil de développement : joue le parcours de l'appli et enregistre des captures d'écran.
## À lancer avec un vrai rendu (pas --headless), par exemple sous Linux sans écran :
##   SHOT_DIR=/chemin/captures xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --script tools/screenshots.gd
## Variable SHOT_ONLY (facultative) : liste d'étapes à jouer, séparées par des virgules
##   (splash, who, create, map, village, boss, victory, foret, grotte, chateau, marais).
## Les sauvegardes utilisées sont à part (user://shots_profiles.json) : les vrais profils ne sont pas touchés.

const TEST_SAVE := "user://shots_profiles.json"

var _out := OS.get_environment("SHOT_DIR")
var _only := OS.get_environment("SHOT_ONLY")
var _profiles
var _main


func _initialize() -> void:
	_run()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _wanted(step: String) -> bool:
	return _only.is_empty() or _only.split(",").has(step)


func _shot(label: String) -> void:
	for i in 3:
		await process_frame

	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, label])
	print("capture : ", label)


func _run() -> void:
	if _out.is_empty():
		printerr("Indiquer le dossier avec SHOT_DIR=...")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(_out)
	_profiles = root.get_node("Profiles")

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	_profiles.save_path = TEST_SAVE
	_profiles.load_profiles()

	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _wait(0.3)   # laisse la racine se mettre en place (son _ready affiche le splash)

	if _wanted("splash"):
		for t in [0.3, 0.9, 1.5, 2.2, 3.0]:
			await _wait(0.6)
			await _shot("splash_%03d" % int(t * 10))

		await _wait(2.5)
		await _shot("splash_fin")

	_main._show_who_plays()
	await _wait(1.2)

	if _wanted("who"):
		await _shot("qui_joue_vide")

	var id := ""

	if _wanted("create") or true:
		var screen = _main._current
		screen._open_create()
		await _wait(1.6)

		if _wanted("create"):
			await _shot("creation_joueur")

		screen._name.text = "Léa"
		screen._name.text_changed.emit("Léa")
		var created: Dictionary = _profiles.create_profile("Léa", "knight")
		id = String(created["id"])
		screen._close_modal()
		screen._refresh()
		await _wait(1.2)

		if _wanted("who"):
			await _shot("qui_joue_profil")

	_main._show_map(id)
	await _wait(0.8)

	if _wanted("map"):
		await _shot("carte_debut")

	if _wanted("village"):
		_main._show_battle("village")
		await _wait(2.4)
		await _shot("combat_village")
		await _answer_wrong()
		await _wait(0.4)
		await _hint()
		await _wait(0.5)
		await _shot("combat_erreur_indice")
		await _answer()
		await _wait(0.22)
		await _shot("combat_sort_charge")
		await _wait(0.3)
		await _shot("combat_sort_en_vol")
		await _wait(0.22)
		await _shot("combat_sort_impact")
		await _wait(1.0)
		await _answer_wrong()
		await _wait(0.5)
		await _shot("combat_sort_rate")
		await _wait(1.0)

	if _wanted("boss") or _wanted("victory"):
		_main._show_battle("village")
		await _wait(2.4)
		var battle = _main._current
		battle.run.index = battle.run.encounter_count() - 1
		battle._update_encounter(true)
		battle._next_question()
		await _wait(0.6)
		battle._set_dim(true)
		await _wait(1.0)

		if _wanted("boss"):
			await _shot("combat_boss_village")

		if _wanted("victory"):
			for i in 6:
				await _answer()
				if i == 5:
					await _wait(1.0)
					await _shot("boss_disparait")
				await _wait(1.8)

			await _wait(1.5)
			await _shot("victoire")

	if _wanted("map") or _wanted("victory"):
		_main._show_map(id)
		await _wait(0.8)
		await _shot("carte_apres_victoire")

	for zone in ["foret", "grotte", "chateau", "marais"]:
		if _wanted(zone):
			_main._show_battle(zone)
			await _wait(2.4)
			await _shot("combat_" + zone)

			var b = _main._current
			b.run.index = b.run.encounter_count() - 1
			b._update_encounter(true)
			b._next_question()
			await _wait(0.6)
			b._set_dim(true)
			await _wait(1.0)
			await _shot("boss_" + zone)

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	quit(0)


func _answer() -> void:
	var battle = _main._current

	while battle._locked:
		await _wait(0.1)

	var q: Dictionary = battle.run.question
	battle._on_answer((battle._choices as Array).find(q["answer"]))


func _answer_wrong() -> void:
	var battle = _main._current
	var q: Dictionary = battle.run.question

	for i in 4:
		if int(battle._choices[i]) != int(q["answer"]):
			battle._on_answer(i)
			return


func _hint() -> void:
	_main._current._on_hint()
