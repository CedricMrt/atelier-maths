extends RefCounted
## Tests des zones : ordre, déblocage, créatures et fichiers de modèles.

const Zones = preload("res://scripts/data/zones.gd")
const Avatars = preload("res://scripts/data/avatars.gd")


static func run(t) -> void:
	t.check(Zones.ids() == ["village", "foret", "grotte", "chateau", "marais"], "les cinq zones dans l'ordre de la progression")
	t.check(Zones.COUNT == 5 and Zones.LIST.size() == 5, "cinq zones, donc cinq parties de mana")
	t.check(Zones.get_zone("foret")["guardian"]["label"] == "Roi Champignon", "le gardien de la forêt est le Roi Champignon")
	t.check(Zones.get_zone("inconnue")["id"] == "village", "une zone inconnue retombe sur le village")
	t.check(Zones.index_of("marais") == 4 and Zones.index_of("x") == -1, "index des zones")

	t.check(Zones.is_unlocked("village", []), "le village est toujours ouvert")
	t.check(not Zones.is_unlocked("foret", []), "la forêt est fermée au départ")
	t.check(Zones.is_unlocked("foret", ["village"]), "vaincre le gardien du village ouvre la forêt")
	t.check(not Zones.is_unlocked("grotte", ["village"]), "la grotte reste fermée tant que la forêt n'est pas finie")
	t.check(Zones.is_unlocked("village", ["village", "foret"]), "une zone déjà ouverte reste accessible")
	t.check(not Zones.is_unlocked("zzz", ["village"]), "une zone inconnue n'est jamais ouverte")

	var first: Dictionary = Zones.creature_at("village", 0)
	var wrapped: Dictionary = Zones.creature_at("village", Zones.get_zone("village")["creatures"].size())
	t.check(first == wrapped, "la réserve de créatures reprend au début quand elle est épuisée")

	var missing: Array = []

	for zone in Zones.LIST:
		var models: Array = [zone["guardian"]["model"]]

		for creature in zone["creatures"]:
			models.append(creature["model"])

		for path in models:
			if not FileAccess.file_exists(path):
				missing.append(path)

		t.check(zone["creatures"].size() >= 3, "%s : au moins 3 créatures différentes" % zone["id"])
		t.check(not String(zone["guardian"]["label"]).is_empty(), "%s : le gardien a un nom" % zone["id"])

	t.check(missing.is_empty(), "tous les modèles de créatures et de gardiens existent " + str(missing))

	var missing_heroes: Array = []

	for avatar in Avatars.LIST:
		if not FileAccess.file_exists(avatar["model"]):
			missing_heroes.append(avatar["model"])

	for avatar in Avatars.PAID:
		if not FileAccess.file_exists(avatar["model"]):
			missing_heroes.append(avatar["model"])

	t.check(missing_heroes.is_empty(), "tous les modèles de héros existent " + str(missing_heroes))
	t.check(Avatars.LIST.size() == 10, "les 10 héros gratuits de Lettres en Quête")
