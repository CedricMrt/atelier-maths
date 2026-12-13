extends SceneTree
## Outil de développement : joue un parcours complet de l'appli et enregistre des captures d'écran.
## À lancer avec un vrai rendu (pas --headless), par exemple sous Linux sans écran :
##   SHOT_DIR=/chemin/captures xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --script tools/screenshots.gd
## Les sauvegardes utilisées sont à part (user://shots_profiles.json) : les vrais profils ne sont pas touchés.

const TEST_SAVE := "user://shots_profiles.json"

var _out := OS.get_environment("SHOT_DIR")
var _profiles
var _main


func _initialize() -> void:
	_run()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(label: String) -> void:
	await _frames(3)
	var image := root.get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, label])
	print("capture : ", label)


func _run() -> void:
	if _out.is_empty():
		printerr("Indiquer le dossier avec SHOT_DIR=...")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(_out)

	_profiles = root.get_node_or_null("Profiles")

	if _profiles == null:
		_profiles = load("res://scripts/autoload/profiles.gd").new()
		_profiles.name = "Profiles"
		root.add_child(_profiles)

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	_profiles.save_path = TEST_SAVE
	_profiles.load_profiles()

	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)

	await _wait(0.5)
	await _shot("01_titre")

	_main.show_new_player()
	await _wait(1.5)
	await _shot("02_nouveau_joueur")

	var screen = _main._current
	screen._name_edit.text = "Léa"
	screen._name_edit.text_changed.emit("Léa")
	screen._select("knight")
	await _wait(1.0)
	await _shot("03_heros")
	screen._on_confirm()

	await _wait(0.6)
	await _shot("04_carte")

	_main.show_battle("village")
	await _wait(1.5)
	await _shot("05_combat_village")

	var battle = _main._current

	# Une erreur, puis l'indice.
	var q: Dictionary = battle._run.question
	for i in 4:
		if int(q["choices"][i]) != int(q["answer"]):
			battle._on_choice(i)
			break

	battle._on_hint()
	await _wait(0.8)
	await _shot("06_erreur_et_indice")

	# Bonne réponse : attaque en vol, puis la créature suivante.
	await _answer(battle)
	await _wait(0.55)
	await _shot("07_attaque")
	await _wait(1.0)
	await _answer(battle)
	await _answer(battle)
	await _answer(battle)
	await _wait(1.6)
	await _shot("08_creature_suivante")

	# On saute au gardien de la forêt.
	_main.show_battle("foret")
	await _wait(0.8)
	battle = _main._current
	battle._run.index = battle._run.encounter_count() - 1
	battle._begin_encounter()
	battle._next_question()
	await _wait(1.2)
	await _shot("09_gardien_foret")

	for i in 6:
		await _answer(battle)

	await _wait(3.0)
	await _shot("10_victoire")

	_main.show_map()
	await _wait(0.6)
	await _shot("11_carte_apres_victoire")

	_main.show_battle("marais")
	await _wait(0.8)
	battle = _main._current
	await _shot("12_combat_marais")

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	quit(0)


## Répond juste à la question en cours et attend la fin de l'animation.
func _answer(battle) -> void:
	var q: Dictionary = battle._run.question

	while battle._locked:
		await _wait(0.1)

	battle._on_choice((q["choices"] as Array).find(q["answer"]))
	await _wait(1.6)
