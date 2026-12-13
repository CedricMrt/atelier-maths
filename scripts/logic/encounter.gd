class_name Encounter
extends RefCounted
## Une rencontre : une créature (4 segments) ou un gardien (6 segments).
## Une bonne réponse retire exactement un segment, une erreur ne retire rien, l'indice est gratuit.
## Aucun dégât pour le héros dans cette version.

const KIND_CREATURE := "creature"
const KIND_GUARDIAN := "guardian"

const CREATURE_SEGMENTS := 4
const GUARDIAN_SEGMENTS := 6

var kind: String = KIND_CREATURE
var label: String = ""
var model: String = ""
var total: int = CREATURE_SEGMENTS
var removed: int = 0
var correct: int = 0
var wrong: int = 0
var hints: int = 0


static func creature(p_label: String, p_model: String) -> RefCounted:
	var e = new()
	e.kind = KIND_CREATURE
	e.label = p_label
	e.model = p_model
	e.total = CREATURE_SEGMENTS
	return e


static func guardian(p_label: String, p_model: String) -> RefCounted:
	var e = new()
	e.kind = KIND_GUARDIAN
	e.label = p_label
	e.model = p_model
	e.total = GUARDIAN_SEGMENTS
	return e


func is_guardian() -> bool:
	return kind == KIND_GUARDIAN


func segments_left() -> int:
	return total - removed


func is_defeated() -> bool:
	return removed >= total


## Enregistre une réponse. Vrai si un segment a été retiré (bonne réponse sur une rencontre en cours).
func answer(is_correct: bool) -> bool:
	if is_defeated():
		return false

	if is_correct:
		correct += 1
		removed += 1
		return true

	wrong += 1
	return false


func use_hint() -> void:
	hints += 1
