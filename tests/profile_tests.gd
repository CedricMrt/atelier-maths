extends RefCounted
## Tests des profils : création, sauvegarde locale, zones, mana, étoiles.

const ProfilesScript = preload("res://scripts/autoload/profiles.gd")

const TEST_PATH := "user://test_profiles.json"


static func _fresh():
	_remove_file()
	var p = ProfilesScript.new()
	p.save_path = TEST_PATH
	return p


static func _remove_file() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


static func run(t) -> void:
	_test_create(t)
	_test_mana_and_zones(t)
	_test_stars_and_shop(t)
	_test_save_and_load(t)
	_test_bad_files(t)
	_remove_file()


static func _test_create(t) -> void:
	var p = _fresh()
	t.check(p.create_profile("   ", "mage").is_empty(), "un prénom vide est refusé")
	var profile: Dictionary = p.create_profile("  Léa   la  brave  ", "knight")
	t.check(profile["name"] == "Léa la brave", "le prénom est nettoyé")
	t.check(p.create_profile("Prénomtroplongpourlenfant", "mage")["name"].length() == ProfilesScript.MAX_NAME_LENGTH, "le prénom est limité en longueur")
	t.check(profile["avatar_id"] == "knight" and profile["stars"] == 0 and profile["zones"].is_empty(), "héros choisi, zéro étoile, aucune zone vaincue")
	t.check(p.create_profile("Pirate", "anne")["avatar_id"] == "mage", "un héros payant ne peut pas être choisi à la création")

	while p.can_create_profile():
		p.create_profile("Joueur", "mage")

	t.check(p.profiles.size() == ProfilesScript.MAX_PROFILES and p.create_profile("Trop", "mage").is_empty(), "nombre de profils limité")
	p.free()


static func _test_mana_and_zones(t) -> void:
	var p = _fresh()
	var id: String = p.create_profile("Zoé", "mage")["id"]

	t.check(p.mana(id) == 0, "mana à 0 au départ")
	t.check(p.is_zone_unlocked(id, "village") and not p.is_zone_unlocked(id, "foret"), "seul le village est ouvert au départ")

	p.record_guardian_cleared(id, "village", 0.9)
	t.check(p.mana(id) == 1, "un gardien vaincu remplit une partie de mana")
	t.check(p.is_zone_unlocked(id, "foret") and not p.is_zone_unlocked(id, "grotte"), "vaincre le village ouvre la forêt")

	p.record_guardian_cleared(id, "village", 0.7)
	t.check(p.mana(id) == 1, "rejouer un gardien déjà vaincu ne remplit pas deux fois le mana")
	t.check(p.get_profile(id)["zones"]["village"]["clears"] == 2, "le nombre de victoires est compté")
	t.check(is_equal_approx(p.get_profile(id)["zones"]["village"]["best_accuracy"], 0.9), "on garde la meilleure précision")
	t.check(p.is_zone_unlocked(id, "village"), "les zones déjà vaincues restent accessibles")

	for zone_id in ["foret", "grotte", "chateau", "marais"]:
		p.record_guardian_cleared(id, zone_id, 1.0)

	t.check(p.mana(id) == 5, "5 gardiens vaincus : mana 5/5")
	p.record_guardian_cleared(id, "marais", 1.0)
	p.record_guardian_cleared(id, "zone_inconnue", 1.0)
	t.check(p.mana(id) == 5, "à 5/5, le mana reste plein")
	t.check(p.cleared_zones(id) == ["village", "foret", "grotte", "chateau", "marais"], "zones vaincues dans l'ordre")
	t.check(p.mana("inconnu") == 0, "profil inconnu : mana 0")
	p.free()


static func _test_stars_and_shop(t) -> void:
	var p = _fresh()
	var id: String = p.create_profile("Noé", "ranger")["id"]

	p.add_stars(id, ProfilesScript.STARS_PER_CORRECT * 4)
	t.check(p.get_profile(id)["stars"] == 20, "5 étoiles par bonne réponse")
	p.add_stars(id, -5)
	t.check(p.get_profile(id)["stars"] == 20, "on ne retire jamais d'étoiles en les ajoutant")

	t.check(not p.buy_item(id, "avatar:anne", 1500), "pas assez d'étoiles : achat refusé")
	t.check(not p.set_avatar(id, "anne"), "un pirate non acheté ne peut pas être équipé")
	p.add_stars(id, 2000)
	t.check(p.buy_item(id, "avatar:anne", 1500), "achat d'un pirate")
	t.check(p.get_profile(id)["stars"] == 520, "le prix est retiré")
	t.check(not p.buy_item(id, "avatar:anne", 1500), "pas de double achat")
	t.check(p.set_avatar(id, "anne") and p.get_profile(id)["avatar_id"] == "anne", "le pirate acheté peut être équipé")
	t.check(p.get_profile(id)["base_avatar_id"] == "ranger", "le héros d'origine est gardé")
	t.check(p.get_worn(id).is_empty(), "un pirate n'a pas de pièces en plus")
	p.free()


static func _test_save_and_load(t) -> void:
	var p = _fresh()
	var id: String = p.create_profile("Inès", "barbarian")["id"]
	p.add_stars(id, 35)
	p.record_guardian_cleared(id, "village", 0.8)
	p.record_guardian_cleared(id, "foret", 1.0)
	p.set_equipped(id, ["Barbarian_BearHat"])
	p.free()

	var again = ProfilesScript.new()
	again.save_path = TEST_PATH
	again.load_profiles()
	var loaded: Dictionary = again.get_profile(id)

	t.check(not loaded.is_empty() and loaded["name"] == "Inès" and loaded["avatar_id"] == "barbarian", "le profil est retrouvé après redémarrage")
	t.check(loaded["stars"] == 35 and typeof(loaded["stars"]) == TYPE_INT, "les étoiles sont des entiers après relecture")
	t.check(again.mana(id) == 2 and again.cleared_zones(id) == ["village", "foret"], "le mana et les zones sont sauvegardés")
	t.check(again.is_zone_unlocked(id, "grotte"), "la grotte reste ouverte après redémarrage")
	t.check(loaded["equipped"] == ["Barbarian_BearHat"], "les pièces portées sont sauvegardées")
	again.free()


static func _test_bad_files(t) -> void:
	var cases := {
		"fichier illisible": "pas du json",
		"mauvaise version": JSON.stringify({"version": 99, "profiles": [{"id": "a", "name": "A"}]}),
		"profils pas une liste": JSON.stringify({"version": 1, "profiles": "oups"}),
	}

	for label in cases:
		_remove_file()
		var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
		file.store_string(cases[label])
		file.close()

		var p = ProfilesScript.new()
		p.save_path = TEST_PATH
		p.load_profiles()
		t.check(p.profiles.is_empty(), "sauvegarde abîmée ignorée sans planter : " + label)
		p.free()

	# Sauvegarde modifiée : zone inconnue, pirate non acheté, valeurs hors limites.
	_remove_file()
	var raw := {
		"version": 1,
		"profiles": [{
			"id": "x", "name": "Test", "avatar_id": "henry", "base_avatar_id": "henry", "stars": -40,
			"owned": [], "zones": {"village": {"cleared": true, "clears": -3, "best_accuracy": 9.0}, "nulle_part": {"cleared": true}},
		}],
	}
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()

	var p = ProfilesScript.new()
	p.save_path = TEST_PATH
	p.load_profiles()
	var loaded: Dictionary = p.get_profile("x")
	t.check(loaded["avatar_id"] == "mage" and loaded["base_avatar_id"] == "mage", "un pirate non acheté est remplacé par un héros gratuit")
	t.check(loaded["stars"] == 0, "des étoiles négatives sont remises à zéro")
	t.check(not loaded["zones"].has("nulle_part") and loaded["zones"]["village"]["clears"] == 0 and loaded["zones"]["village"]["best_accuracy"] == 1.0, "zones inconnues et valeurs hors limites nettoyées")
	p.free()
