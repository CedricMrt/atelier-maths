extends Node
## Profils des joueurs, enregistrés sur l'appareil (user://profiles.json).
## Aucun compte, aucun serveur.
##
## Même principe que Lettres en Quête : un profil a un prénom, un héros, des étoiles et des objets
## achetés (boutique). Numéria y ajoute la progression par zone et le mana.
## Le mana n'est jamais dépensé : c'est simplement le nombre de gardiens vaincus (de 0 à 5).

signal changed

const Avatars = preload("res://scripts/data/avatars.gd")
const Zones = preload("res://scripts/data/zones.gd")

const VERSION := 1
const MAX_PROFILES := 12
const MAX_NAME_LENGTH := 14

## Étoiles gagnées par bonne réponse (monnaie de la boutique, comme dans Lettres en Quête).
const STARS_PER_CORRECT := 5

## Chaque profil : {id, name, avatar_id, base_avatar_id, created_at, stars, owned, equipped, shop_seen,
## zones: {zone_id: {cleared: bool, clears: int, best_accuracy: float}}}
var profiles: Array = []

## Modifiable pour les tests (un fichier à part, sans toucher aux vraies sauvegardes).
var save_path := "user://profiles.json"


func _ready() -> void:
	load_profiles()


func can_create_profile() -> bool:
	return profiles.size() < MAX_PROFILES


func get_profile(profile_id: String) -> Dictionary:
	for profile in profiles:
		if profile["id"] == profile_id:
			return profile
	return {}


## Retourne le profil créé, ou un dictionnaire vide si le prénom est vide ou s'il y a trop de profils.
func create_profile(player_name: String, avatar_id: String) -> Dictionary:
	var clean_name: String = " ".join(player_name.strip_edges().split(" ", false)).substr(0, MAX_NAME_LENGTH)

	if clean_name.is_empty() or not can_create_profile():
		return {}

	var base_id := avatar_id

	if Avatars.is_paid(base_id):
		base_id = String(Avatars.LIST[0]["id"])

	var profile := {
		"id": "%d-%d" % [int(Time.get_unix_time_from_system()), randi()],
		"name": clean_name,
		"avatar_id": base_id,
		"base_avatar_id": base_id,
		"created_at": int(Time.get_unix_time_from_system()),
		"stars": 0,
		"owned": [],
		"equipped": [],
		"shop_seen": false,
		"zones": {},
	}

	profiles.append(profile)
	_commit()
	return profile


func delete_profile(profile_id: String) -> void:
	profiles = profiles.filter(func(p): return p["id"] != profile_id)
	_commit()


## Change le héros joué : un héros gratuit, ou un pirate déjà acheté. Faux sinon.
func set_avatar(profile_id: String, avatar_id: String) -> bool:
	var profile := get_profile(profile_id)

	if profile.is_empty():
		return false

	if Avatars.is_paid(avatar_id) and not (profile["owned"] as Array).has(Avatars.owned_id(avatar_id)):
		return false

	profile["avatar_id"] = avatar_id

	if not Avatars.is_paid(avatar_id):
		profile["base_avatar_id"] = avatar_id

	_commit()
	return true


# ---------- Zones et mana ----------

## Les zones dont le gardien est vaincu, dans l'ordre de la progression.
func cleared_zones(profile_id: String) -> Array:
	var profile := get_profile(profile_id)
	var out: Array = []

	if profile.is_empty():
		return out

	var zones: Dictionary = profile.get("zones", {})

	for zone_id in Zones.ids():
		if zones.has(zone_id) and bool(zones[zone_id].get("cleared", false)):
			out.append(zone_id)

	return out


func is_zone_unlocked(profile_id: String, zone_id: String) -> bool:
	return Zones.is_unlocked(zone_id, cleared_zones(profile_id))


## Mana du joueur : une partie par gardien vaincu, de 0 à 5. Il ne baisse jamais.
func mana(profile_id: String) -> int:
	return mini(cleared_zones(profile_id).size(), Zones.COUNT)


## Gardien vaincu : la zone est terminée, la suivante s'ouvre, une partie de mana se remplit.
## `accuracy` (0 à 1) : la part de bonnes réponses sur le parcours. Rejouer une zone ne retire rien.
func record_guardian_cleared(profile_id: String, zone_id: String, accuracy: float) -> void:
	var profile := get_profile(profile_id)

	if profile.is_empty() or Zones.index_of(zone_id) < 0:
		return

	var zones: Dictionary = profile["zones"]
	var entry: Dictionary = zones.get(zone_id, {"cleared": false, "clears": 0, "best_accuracy": 0.0})

	entry["cleared"] = true
	entry["clears"] = int(entry.get("clears", 0)) + 1
	entry["best_accuracy"] = maxf(float(entry.get("best_accuracy", 0.0)), clampf(accuracy, 0.0, 1.0))
	zones[zone_id] = entry
	_commit()


# ---------- Étoiles et boutique ----------

## Ajoute des étoiles (une bonne réponse en rapporte STARS_PER_CORRECT).
func add_stars(profile_id: String, amount: int) -> void:
	var profile := get_profile(profile_id)

	if profile.is_empty() or amount <= 0:
		return

	profile["stars"] = int(profile["stars"]) + amount
	_commit()


## Achète un objet : retire `price` étoiles et l'ajoute aux objets possédés.
## Faux si le profil n'existe pas, si l'objet est déjà possédé ou s'il manque des étoiles.
func buy_item(profile_id: String, item_id: String, price: int) -> bool:
	var profile := get_profile(profile_id)

	if profile.is_empty() or price < 0 or int(profile["stars"]) < price:
		return false

	if (profile["owned"] as Array).has(item_id):
		return false

	profile["stars"] = int(profile["stars"]) - price
	(profile["owned"] as Array).append(item_id)
	_commit()
	return true


## Remplace la liste des pièces portées (noms de nœuds du modèle).
func set_equipped(profile_id: String, nodes: Array) -> void:
	var profile := get_profile(profile_id)

	if profile.is_empty():
		return

	profile["equipped"] = nodes.duplicate()
	_commit()


## Les pièces portées par ce joueur. Un pirate a déjà sa tenue complète : aucune pièce en plus.
func get_worn(profile_id: String) -> Array:
	var profile := get_profile(profile_id)

	if Avatars.is_paid(String(profile.get("avatar_id", ""))):
		return []

	return profile.get("equipped", [])


# ---------- Sauvegarde ----------

func _commit() -> void:
	save_profiles()
	changed.emit()


func save_profiles() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)

	if file == null:
		# Stockage indisponible : la partie en cours continue, sans sauvegarde.
		push_warning("Impossible d'écrire %s (erreur %d)" % [save_path, FileAccess.get_open_error()])
		return

	file.store_string(JSON.stringify({"version": VERSION, "profiles": profiles}))


func load_profiles() -> void:
	profiles = []

	if not FileAccess.file_exists(save_path):
		return

	var file := FileAccess.open(save_path, FileAccess.READ)

	if file == null:
		return

	# JSON.new().parse() ne fait pas de bruit sur un fichier abîmé (contrairement à parse_string).
	var json := JSON.new()

	if json.parse(file.get_as_text()) != OK:
		return

	var parsed: Variant = json.data

	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) != VERSION:
		return

	var raw: Variant = parsed.get("profiles", [])

	if typeof(raw) != TYPE_ARRAY:
		return

	for item in raw:
		if typeof(item) == TYPE_DICTIONARY and item.has("id") and item.has("name"):
			profiles.append(_sanitize(item))


## JSON rend tous les nombres décimaux : on remet les entiers en entiers, et on ignore les données douteuses.
func _sanitize(item: Dictionary) -> Dictionary:
	var zones := {}
	var raw_zones: Variant = item.get("zones", {})

	if typeof(raw_zones) == TYPE_DICTIONARY:
		for zone_id in raw_zones:
			var z: Variant = raw_zones[zone_id]

			if typeof(z) != TYPE_DICTIONARY or Zones.index_of(str(zone_id)) < 0:
				continue

			zones[str(zone_id)] = {
				"cleared": bool(z.get("cleared", false)),
				"clears": maxi(0, int(z.get("clears", 0))),
				"best_accuracy": clampf(float(z.get("best_accuracy", 0.0)), 0.0, 1.0),
			}

	# Le héros d'origine est toujours un héros gratuit. Un pirate non acheté
	# (sauvegarde modifiée ou restaurée) est remplacé par ce héros d'origine.
	var owned := _strings(item.get("owned", []))
	var avatar_id := str(item.get("avatar_id", "mage"))
	var base_id := str(item.get("base_avatar_id", avatar_id))

	if Avatars.is_paid(base_id):
		base_id = String(Avatars.LIST[0]["id"])

	if Avatars.is_paid(avatar_id) and not owned.has(Avatars.owned_id(avatar_id)):
		avatar_id = base_id

	return {
		"id": str(item["id"]),
		"name": str(item["name"]).substr(0, MAX_NAME_LENGTH),
		"avatar_id": avatar_id,
		"base_avatar_id": base_id,
		"created_at": int(item.get("created_at", 0)),
		"stars": maxi(0, int(item.get("stars", 0))),
		"owned": owned,
		"equipped": _strings(item.get("equipped", [])),
		"shop_seen": bool(item.get("shop_seen", false)),
		"zones": zones,
	}


func _strings(raw: Variant) -> Array:
	var out: Array = []

	if typeof(raw) == TYPE_ARRAY:
		for value in raw:
			out.append(str(value))

	return out
