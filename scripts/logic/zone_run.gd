extends RefCounted
## Le parcours d'une zone : une série de créatures, puis le gardien.
## Les calculs sont générés tant que la rencontre n'est pas terminée (jamais de liste fixe).
## La difficulté monte doucement d'une créature à l'autre, et le gardien pose les calculs les plus durs de la zone.
##
## Durée visée : environ 20 minutes par zone (voir estimated_minutes()).

const Zones = preload("res://scripts/data/zones.gd")
const Encounter = preload("res://scripts/logic/encounter.gd")
const Calc = preload("res://scripts/logic/calc_generator.gd")

## Réglages de la durée. Pour une zone plus courte ou plus longue : changer CREATURES_PER_ZONE.
const CREATURES_PER_ZONE := 10
const SECONDS_PER_QUESTION := 22.0
const EXPECTED_ACCURACY := 0.85

## Difficulté de la dernière créature ; le gardien est à 1.0.
const LAST_CREATURE_DIFFICULTY := 0.85

var zone_id: String
var zone: Dictionary
var encounters: Array = []
var index: int = 0
var question: Dictionary = {}
var rng := RandomNumberGenerator.new()


## `seed_value` négatif : tirage au hasard. Sinon, le parcours est reproductible (tests).
func _init(p_zone_id: String = "village", seed_value: int = -1) -> void:
	zone_id = p_zone_id
	zone = Zones.get_zone(p_zone_id)

	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value

	for i in CREATURES_PER_ZONE:
		var c: Dictionary = Zones.creature_at(zone_id, i)
		encounters.append(Encounter.creature(c["label"], c["model"]))

	var g: Dictionary = zone["guardian"]
	encounters.append(Encounter.guardian(g["label"], g["model"]))


## Bonnes réponses nécessaires pour finir une zone (4 par créature, 6 pour le gardien).
static func needed_correct() -> int:
	return CREATURES_PER_ZONE * Encounter.CREATURE_SEGMENTS + Encounter.GUARDIAN_SEGMENTS


## Durée estimée d'une zone en minutes, avec le temps moyen par question et le taux de réussite attendus.
static func estimated_minutes() -> float:
	var questions := float(needed_correct()) / EXPECTED_ACCURACY
	return questions * SECONDS_PER_QUESTION / 60.0


func current() -> RefCounted:
	return encounters[index]


func encounter_count() -> int:
	return encounters.size()


func is_last() -> bool:
	return index >= encounters.size() - 1


## Difficulté (0 à 1) des calculs de la rencontre en cours.
func difficulty() -> float:
	if current().is_guardian():
		return 1.0

	if CREATURES_PER_ZONE <= 1:
		return 0.0

	return LAST_CREATURE_DIFFICULTY * float(index) / float(CREATURES_PER_ZONE - 1)


## Prépare (et retourne) le calcul suivant de la rencontre en cours.
func next_question() -> Dictionary:
	var previous: String = question.get("text", "")
	question = Calc.make(zone_id, difficulty(), rng, previous)
	return question


## Réponse de l'enfant. Retourne {correct, removed, defeated, finished} :
## `removed` : un segment est parti ; `defeated` : la rencontre est gagnée ;
## `finished` : c'était le gardien, la zone est terminée.
func submit(choice: int) -> Dictionary:
	var is_correct: bool = choice == int(question.get("answer", -1))
	var encounter := current()
	var removed: bool = encounter.answer(is_correct)
	var defeated: bool = encounter.is_defeated()

	return {
		"correct": is_correct,
		"removed": removed,
		"defeated": defeated,
		"finished": defeated and is_last(),
	}


func use_hint() -> void:
	current().use_hint()


## Passe à la rencontre suivante. Faux s'il n'y en a plus.
func advance() -> bool:
	if is_last():
		return false

	index += 1
	question = {}
	return true


# ---------- Bilan ----------

func total_correct() -> int:
	var n := 0

	for e in encounters:
		n += e.correct

	return n


func total_wrong() -> int:
	var n := 0

	for e in encounters:
		n += e.wrong

	return n


func total_hints() -> int:
	var n := 0

	for e in encounters:
		n += e.hints

	return n
