extends RefCounted
## Tests du combat : segments, rencontres, parcours d'une zone, durée.

const Encounter = preload("res://scripts/logic/encounter.gd")
const ZoneRun = preload("res://scripts/logic/zone_run.gd")


static func run(t) -> void:
	_test_creature(t)
	_test_guardian(t)
	_test_zone_run(t)
	_test_errors_and_hints(t)
	_test_duration(t)


static func _test_creature(t) -> void:
	var c = Encounter.creature("Blob", "res://x.gltf")
	t.check(c.total == 4 and c.segments_left() == 4 and not c.is_guardian(), "une créature a 4 segments")

	for i in 3:
		t.check(c.answer(true), "bonne réponse %d : un segment retiré" % (i + 1))

	t.check(c.segments_left() == 1 and not c.is_defeated(), "3 segments retirés : la créature tient encore")
	c.answer(true)
	t.check(c.is_defeated() and c.segments_left() == 0, "4 segments retirés : la créature s'incline")
	t.check(not c.answer(true) and c.removed == 4, "plus aucun segment à retirer une fois vaincue")


static func _test_guardian(t) -> void:
	var g = Encounter.guardian("Roi Champignon", "res://x.gltf")
	t.check(g.total == 6 and g.is_guardian(), "un gardien a 6 segments")

	for i in 5:
		g.answer(true)

	t.check(not g.is_defeated(), "5 segments retirés : le gardien tient encore")
	g.answer(true)
	t.check(g.is_defeated(), "6 segments retirés : le gardien s'incline")


static func _test_zone_run(t) -> void:
	var run = ZoneRun.new("foret", 5)
	t.check(run.encounter_count() == ZoneRun.CREATURES_PER_ZONE + 1, "des créatures, puis le gardien")
	t.check(run.encounters[run.encounter_count() - 1].is_guardian(), "le gardien est la dernière rencontre")
	t.check(run.encounters[run.encounter_count() - 1].label == "Roi Champignon", "le gardien de la forêt est le Roi Champignon")
	t.check(run.difficulty() == 0.0, "la première créature est la plus facile")

	var difficulties: Array = []
	var submits := 0
	var defeated_count := 0
	var finished := false
	var safety := 500

	while not finished and safety > 0:
		safety -= 1
		var q: Dictionary = run.next_question()

		if run.encounters[run.index].correct == 0:
			difficulties.append(run.difficulty())

		var result: Dictionary = run.submit(int(q["answer"]))
		submits += 1
		t.check(result["correct"] and result["removed"], "une bonne réponse retire un segment") if submits == 1 else null

		if result["defeated"]:
			defeated_count += 1

		if result["finished"]:
			finished = true
		elif result["defeated"]:
			run.advance()

	t.check(finished, "le parcours se termine quand le gardien s'incline")
	t.check(submits == ZoneRun.needed_correct(), "toutes réponses justes : %d réponses pour finir la zone" % ZoneRun.needed_correct())
	t.check(defeated_count == ZoneRun.CREATURES_PER_ZONE + 1, "toutes les rencontres sont gagnées")
	t.check(run.total_correct() == submits and run.total_wrong() == 0, "bilan du parcours")

	var increasing := true

	for i in range(1, difficulties.size()):
		if difficulties[i] < difficulties[i - 1]:
			increasing = false

	t.check(increasing, "la difficulté ne baisse jamais d'une rencontre à l'autre")
	t.check(difficulties[difficulties.size() - 1] == 1.0, "le gardien pose les calculs les plus durs")
	t.check(not run.advance(), "rien après le gardien")


static func _test_errors_and_hints(t) -> void:
	var run = ZoneRun.new("village", 3)
	var q: Dictionary = run.next_question()
	var wrong: int = -1

	for choice in q["choices"]:
		if choice != q["answer"]:
			wrong = choice
			break

	var result: Dictionary = run.submit(wrong)
	t.check(not result["correct"] and not result["removed"], "une erreur ne retire aucun segment")
	t.check(run.current().segments_left() == 4 and run.current().wrong == 1, "une erreur ne coûte rien d'autre")

	run.use_hint()
	run.use_hint()
	t.check(run.current().segments_left() == 4 and run.total_hints() == 2, "l'indice est gratuit et ne retire pas de segment")

	run.submit(int(q["answer"]))
	t.check(run.current().segments_left() == 3, "la bonne réponse retire exactement un segment")

	var again: Dictionary = run.next_question()
	t.check(again["text"] != q["text"], "le calcul suivant est différent")


static func _test_duration(t) -> void:
	t.check(ZoneRun.needed_correct() == ZoneRun.CREATURES_PER_ZONE * 4 + 6, "bonnes réponses nécessaires : 4 par créature, 6 pour le gardien")
	var minutes: float = ZoneRun.estimated_minutes()
	t.check(minutes >= 18.0 and minutes <= 22.0, "durée estimée d'une zone : %.1f minutes (objectif : 20)" % minutes)
