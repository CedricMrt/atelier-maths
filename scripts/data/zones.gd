extends RefCounted
## Les cinq zones de Numéria, dans l'ordre de la progression mathématique.
## Chaque zone a un gardien (boss) et une réserve de créatures de rencontre.
## Les gardiens sont des propositions provisoires (cahier des charges, section 6 : « à définir »),
## à valider ou à remplacer. Les modèles viennent du pack Ultimate Monsters (CC0).
## Les `id` sont enregistrés dans les profils : ne pas les changer une fois publiés.
## `content` : ce que travaille la zone (voir logic/calc_generator.gd).

const BIG := "res://assets/Ultimate Monsters/Big/glTF/"
const BLOB := "res://assets/Ultimate Monsters/Blob/glTF/"

const LIST := [
	{
		"id": "village",
		"label": "Village des Runes",
		"content": "Additions et soustractions jusqu'à 10",
		"guardian": {"label": "Chef Orc", "model": BIG + "Orc.gltf"},
		"creatures": [
			{"label": "Blob rose", "model": BLOB + "PinkBlob.gltf"},
			{"label": "Blob vert", "model": BLOB + "GreenBlob.gltf"},
			{"label": "Poulet", "model": BLOB + "Chicken.gltf"},
			{"label": "Chat", "model": BLOB + "Cat.gltf"},
		],
		"sky_top": Color(0.36, 0.67, 0.93),
		"sky_bottom": Color(0.75, 0.90, 0.98),
		"hill": Color(0.52, 0.76, 0.40),
		"ground": Color(0.38, 0.62, 0.30),
	},
	{
		"id": "foret",
		"label": "Forêt des Chiffres",
		"content": "Additions et soustractions jusqu'à 20",
		"guardian": {"label": "Roi Champignon", "model": BIG + "MushroomKing.gltf"},
		"creatures": [
			{"label": "Petit champignon", "model": BLOB + "Mushnub.gltf"},
			{"label": "Champignon costaud", "model": BLOB + "Mushnub_Evolved.gltf"},
			{"label": "Oiseau", "model": BLOB + "Birb.gltf"},
			{"label": "Chien", "model": BLOB + "Dog.gltf"},
		],
		"sky_top": Color(0.28, 0.58, 0.45),
		"sky_bottom": Color(0.66, 0.86, 0.62),
		"hill": Color(0.30, 0.55, 0.32),
		"ground": Color(0.22, 0.42, 0.24),
	},
	{
		"id": "grotte",
		"label": "Grotte des Cristaux",
		"content": "Nombres à deux chiffres, tables de multiplication",
		"guardian": {"label": "Yéti des Cristaux", "model": BIG + "Yeti.gltf"},
		"creatures": [
			{"label": "Blob piquant", "model": BLOB + "GreenSpikyBlob.gltf"},
			{"label": "Extraterrestre", "model": BLOB + "Alien.gltf"},
			{"label": "Petit yéti", "model": BLOB + "Yeti.gltf"},
			{"label": "Cactus", "model": BLOB + "Cactoro.gltf"},
		],
		"sky_top": Color(0.22, 0.20, 0.42),
		"sky_bottom": Color(0.48, 0.42, 0.72),
		"hill": Color(0.40, 0.36, 0.60),
		"ground": Color(0.28, 0.25, 0.44),
	},
	{
		"id": "chateau",
		"label": "Château des Énigmes",
		"content": "Multiplications et divisions simples",
		"guardian": {"label": "Ninja des Énigmes", "model": BIG + "Ninja.gltf"},
		"creatures": [
			{"label": "Sorcier", "model": BLOB + "Wizard.gltf"},
			{"label": "Ninja", "model": BLOB + "Ninja.gltf"},
			{"label": "Petit orc", "model": BLOB + "Orc.gltf"},
			{"label": "Pigeon", "model": BLOB + "Pigeon.gltf"},
		],
		"sky_top": Color(0.78, 0.50, 0.38),
		"sky_bottom": Color(0.98, 0.82, 0.60),
		"hill": Color(0.62, 0.52, 0.52),
		"ground": Color(0.46, 0.38, 0.40),
	},
	{
		"id": "marais",
		"label": "Marais des Brumes",
		"content": "Opérations mixtes et fractions",
		"guardian": {"label": "Roi Grenouille", "model": BIG + "Frog.gltf"},
		"creatures": [
			{"label": "Poisson", "model": BLOB + "Fish.gltf"},
			{"label": "Blob vert", "model": BLOB + "GreenBlob.gltf"},
			{"label": "Oiseau", "model": BLOB + "Birb.gltf"},
			{"label": "Extraterrestre", "model": BLOB + "Alien.gltf"},
		],
		"sky_top": Color(0.40, 0.52, 0.52),
		"sky_bottom": Color(0.74, 0.82, 0.74),
		"hill": Color(0.42, 0.52, 0.36),
		"ground": Color(0.28, 0.38, 0.28),
	},
]

## Le nombre de zones, et donc de parties de mana.
const COUNT := 5


static func ids() -> Array:
	var out: Array = []

	for zone in LIST:
		out.append(zone["id"])

	return out


static func index_of(zone_id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == zone_id:
			return i

	return -1


## La zone, ou la première zone si l'identifiant est inconnu.
static func get_zone(zone_id: String) -> Dictionary:
	var i := index_of(zone_id)
	return LIST[maxi(i, 0)]


## La créature de rencontre numéro `index` (en reprenant au début de la réserve quand elle est épuisée).
static func creature_at(zone_id: String, index: int) -> Dictionary:
	var creatures: Array = get_zone(zone_id)["creatures"]
	return creatures[index % creatures.size()]


## La première zone est toujours ouverte ; les autres s'ouvrent quand le gardien de la précédente est vaincu.
## `cleared` : identifiants des zones dont le gardien est vaincu.
static func is_unlocked(zone_id: String, cleared: Array) -> bool:
	var i := index_of(zone_id)

	if i < 0:
		return false

	if i == 0:
		return true

	return cleared.has(LIST[i - 1]["id"])
