extends RefCounted
## Tests du générateur de calculs : exactitude, choix de réponses, contenu de chaque zone.

const Calc = preload("res://scripts/logic/calc_generator.gd")

const SAMPLES := 400


## Évalue « 7 + 5 = ? » avec le moteur d'expressions de Godot, sans passer par notre générateur.
## Retourne NAN si le texte n'est pas une opération (les fractions s'écrivent avec des mots).
static func evaluate(text: String) -> float:
	var source := text.replace(" = ?", "").replace("×", "*").replace("÷", "/")
	var expression := Expression.new()

	if expression.parse(source) != OK:
		return NAN

	var result: Variant = expression.execute([], null, false)

	if expression.has_execute_failed():
		return NAN

	return float(result)


## Tous les entiers qui apparaissent dans le texte du calcul.
static func numbers_in(text: String) -> Array:
	var regex := RegEx.new()
	regex.compile("\\d+")
	var out: Array = []

	for m in regex.search_all(text):
		out.append(int(m.get_string()))

	return out


static func run(t) -> void:
	_test_all_zones(t)
	_test_village(t)
	_test_forest(t)
	_test_cave(t)
	_test_castle(t)
	_test_swamp(t)
	_test_reproducible(t)


static func _questions(zone_id: String, d: float, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var previous := ""

	for i in SAMPLES:
		var q: Dictionary = Calc.make(zone_id, d, rng, previous)
		previous = q["text"]
		out.append(q)

	return out


static func _test_all_zones(t) -> void:
	var wrong_answers := 0
	var bad_choices := 0
	var repeats := 0
	var missing_hint := 0
	var unparsed := 0
	var checked := 0

	for zone_id in ["village", "foret", "grotte", "chateau", "marais"]:
		for d in [0.0, 0.5, 1.0]:
			var previous := ""

			for q in _questions(zone_id, d, 7):
				var choices: Array = q["choices"]

				if choices.size() != 4 or not choices.has(q["answer"]):
					bad_choices += 1
				else:
					var unique := {}

					for c in choices:
						unique[c] = true
						if c < 0:
							bad_choices += 1

					if unique.size() != 4:
						bad_choices += 1

				if String(q["hint"]).is_empty():
					missing_hint += 1

				if q["text"] == previous:
					repeats += 1

				previous = q["text"]
				var value := evaluate(q["text"])

				if is_nan(value):
					if q["kind"] != "frac":
						unparsed += 1
				else:
					checked += 1

					if absf(value - float(q["answer"])) > 0.0001:
						wrong_answers += 1

	t.check(wrong_answers == 0, "la bonne réponse est toujours exacte (%d calculs vérifiés indépendamment)" % checked)
	t.check(unparsed == 0, "seules les fractions ne sont pas des opérations écrites")
	t.check(bad_choices == 0, "toujours 4 réponses différentes, positives, dont la bonne")
	t.check(repeats == 0, "jamais deux fois de suite le même calcul")
	t.check(missing_hint == 0, "chaque calcul a un indice")


static func _test_village(t) -> void:
	var ok_range := true
	var ok_kind := true
	var ok_visual := true

	for d in [0.0, 0.5, 1.0]:
		for q in _questions("village", d, 11):
			var numbers := numbers_in(q["text"])
			var biggest: int = numbers.max()

			if biggest > 10 or int(q["answer"]) < 1 or int(q["answer"]) > 10:
				ok_range = false

			if not (q["kind"] == "add" or q["kind"] == "sub"):
				ok_kind = false

			var visual: Dictionary = q["visual"]

			if visual.is_empty() or not q["visual_always"] or visual["a"] != numbers[0] or visual["b"] != numbers[1]:
				ok_visual = false

	t.check(ok_range, "village : nombres et résultats jusqu'à 10")
	t.check(ok_kind, "village : additions et soustractions seulement")
	t.check(ok_visual, "village : points à compter toujours montrés, et justes")


static func _test_forest(t) -> void:
	var ok_range := true
	var big_total := false
	var ok_visual := true

	for d in [0.0, 1.0]:
		for q in _questions("foret", d, 13):
			var numbers := numbers_in(q["text"])

			if numbers.max() > 20 or int(q["answer"]) < 1 or int(q["answer"]) > 20:
				ok_range = false

			if int(q["answer"]) > 10:
				big_total = true

			if q["visual_always"] or q["visual"].is_empty():
				ok_visual = false

	t.check(ok_range, "forêt : nombres et résultats jusqu'à 20")
	t.check(big_total, "forêt : on dépasse bien 10")
	t.check(ok_visual, "forêt : points seulement avec l'indice")


static func _test_cave(t) -> void:
	var kinds := {}
	var two_digit := false
	var ok_tables := true
	var only_easy_tables := true

	for q in _questions("grotte", 0.0, 17):
		kinds[q["kind"]] = true

		if q["kind"] == "mul":
			var numbers := numbers_in(q["text"])

			if not (numbers.has(2) or numbers.has(5) or numbers.has(10)):
				only_easy_tables = false

	for q in _questions("grotte", 1.0, 19):
		kinds[q["kind"]] = true

		if q["kind"] == "add" or q["kind"] == "sub":
			if numbers_in(q["text"]).max() >= 10:
				two_digit = true

		if q["kind"] == "mul":
			var numbers := numbers_in(q["text"])

			if not (numbers.has(2) or numbers.has(3) or numbers.has(4) or numbers.has(5) or numbers.has(10)):
				ok_tables = false

	t.check(kinds.has("add") and kinds.has("sub") and kinds.has("mul"), "grotte : additions, soustractions et tables de multiplication")
	t.check(two_digit, "grotte : nombres à deux chiffres")
	t.check(only_easy_tables, "grotte : au début, seulement les tables de 2, 5 et 10")
	t.check(ok_tables, "grotte : ensuite, tables de 2, 3, 4, 5 et 10")


static func _test_castle(t) -> void:
	var kinds := {}
	var exact_division := true

	for d in [0.0, 1.0]:
		for q in _questions("chateau", d, 23):
			kinds[q["kind"]] = true

			if q["kind"] == "div":
				var numbers := numbers_in(q["text"])

				if numbers[0] % numbers[1] != 0:
					exact_division = false

	t.check(kinds.has("mul") and kinds.has("div") and kinds.size() == 2, "château : multiplications et divisions seulement")
	t.check(exact_division, "château : les divisions tombent toujours juste")


static func _test_swamp(t) -> void:
	var kinds := {}
	var early_two_step := false

	for q in _questions("marais", 0.0, 29):
		if q["kind"] == "two_step":
			early_two_step = true

	for q in _questions("marais", 1.0, 31):
		kinds[q["kind"]] = true

	t.check(kinds.has("frac") and kinds.has("two_step") and kinds.has("mul") and kinds.has("div"), "marais : fractions, opérations mixtes et calculs en deux étapes")
	t.check(not early_two_step, "marais : pas de calcul en deux étapes au tout début")


static func _test_reproducible(t) -> void:
	var a := _questions("marais", 0.7, 99)
	var b := _questions("marais", 0.7, 99)
	var c := _questions("marais", 0.7, 100)
	t.check(a == b, "même graine, mêmes calculs")
	t.check(a != c, "une autre graine donne d'autres calculs")
