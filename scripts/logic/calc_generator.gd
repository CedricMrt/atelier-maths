extends RefCounted
## Génère les calculs de chaque zone, à l'infini, avec une difficulté de 0 (facile) à 1 (le plus dur de la zone).
##
## Un calcul est un dictionnaire :
##   text           : « 7 + 5 = ? »
##   answer         : la bonne réponse (entier)
##   choices        : 4 réponses différentes, dans le désordre, dont la bonne
##   hint           : l'indice à afficher (gratuit)
##   kind           : add, sub, mul, div, frac ou two_step
##   visual         : {a, b, op} pour dessiner des points (additions et soustractions jusqu'à 20), sinon vide
##   visual_always  : vrai si les points doivent toujours être montrés (Village), faux : seulement avec l'indice
##
## Tout passe par le générateur aléatoire `rng` donné : avec la même graine, mêmes calculs (tests).

const CHOICE_COUNT := 4


static func make(zone_id: String, difficulty: float, rng: RandomNumberGenerator, avoid_text: String = "") -> Dictionary:
	var d := clampf(difficulty, 0.0, 1.0)
	var q: Dictionary = {}

	# On évite de reposer deux fois de suite exactement le même calcul.
	for _try in 12:
		q = _make_once(zone_id, d, rng)

		if q["text"] != avoid_text:
			break

	q["choices"] = _choices(q, rng)
	return q


static func _make_once(zone_id: String, d: float, rng: RandomNumberGenerator) -> Dictionary:
	match zone_id:
		"village":
			return _village(d, rng)
		"foret":
			return _forest(d, rng)
		"grotte":
			return _cave(d, rng)
		"chateau":
			return _castle(d, rng)
		"marais":
			return _swamp(d, rng)

	return _village(d, rng)


# ---------- Zones ----------

## Jusqu'à 10, avec des points pour compter.
static func _village(d: float, rng: RandomNumberGenerator) -> Dictionary:
	var max_total := 5 + int(round(5.0 * d))

	if rng.randf() < 0.5:
		var a := _r(rng, 1, max_total - 1)
		var b := _r(rng, 1, max_total - a)
		var q := _addition(a, b)
		q["visual"] = {"a": a, "b": b, "op": "+"}
		q["visual_always"] = true
		return q

	var a := _r(rng, 2, max_total)
	var b := _r(rng, 1, a - 1)
	var q := _subtraction(a, b)
	q["visual"] = {"a": a, "b": b, "op": "-"}
	q["visual_always"] = true
	return q


## Jusqu'à 20, les points n'apparaissent qu'avec l'indice.
static func _forest(d: float, rng: RandomNumberGenerator) -> Dictionary:
	var max_total := 12 + int(round(8.0 * d))

	if rng.randf() < 0.5:
		var a := _r(rng, 3, max_total - 3)
		var b := _r(rng, 2, max_total - a)
		var q := _addition(a, b)
		q["visual"] = {"a": a, "b": b, "op": "+"}
		return q

	var a := _r(rng, 10, max_total)
	var b := _r(rng, 2, a - 1)
	var q := _subtraction(a, b)
	q["visual"] = {"a": a, "b": b, "op": "-"}
	return q


## Nombres à deux chiffres (sans retenue au début), et premières tables : 2, 5 et 10, puis 3 et 4.
static func _cave(d: float, rng: RandomNumberGenerator) -> Dictionary:
	var roll := rng.randf()

	if roll < 0.30:
		if d < 0.5:
			var units := _r(rng, 0, 8)
			var a := _r(rng, 1, 8) * 10 + units
			return _addition(a, _r(rng, 1, 9 - units))

		var a := _r(rng, 15, 80)
		return _addition(a, _r(rng, 10, 99 - a))

	if roll < 0.60:
		if d < 0.5:
			var units := _r(rng, 1, 9)
			var a := _r(rng, 1, 9) * 10 + units
			return _subtraction(a, _r(rng, 1, units))

		var a := _r(rng, 30, 99)
		return _subtraction(a, _r(rng, 10, a - 1))

	var tables: Array = [2, 5, 10] if d < 0.4 else [2, 3, 4, 5, 10]
	return _multiplication(tables[rng.randi() % tables.size()], _r(rng, 1, 10), rng)


## Multiplications et divisions simples ; les tables montent de 6 à 10 avec la difficulté.
static func _castle(d: float, rng: RandomNumberGenerator) -> Dictionary:
	var max_table := 6 + int(round(4.0 * d))
	var table := _r(rng, 2, max_table)

	if rng.randf() < 0.55:
		return _multiplication(table, _r(rng, 2, 10), rng)

	return _division(table * _r(rng, 2, 10), table)


## Opérations mixtes, fractions, et (plus on avance) des calculs en deux étapes.
static func _swamp(d: float, rng: RandomNumberGenerator) -> Dictionary:
	var roll := rng.randf()
	var two_step_share := 0.0 if d < 0.3 else 0.15 + 0.25 * d

	if roll < two_step_share:
		return _two_step(d, rng)

	var rest := rng.randf()

	if rest < 0.30:
		return _fraction(d, rng)

	if rest < 0.55:
		return _multiplication(_r(rng, 2, 10), _r(rng, 2, 10), rng)

	if rest < 0.75:
		var table := _r(rng, 2, 10)
		return _division(table * _r(rng, 2, 10), table)

	if rng.randf() < 0.5:
		var a := _r(rng, 15, 80)
		return _addition(a, _r(rng, 10, 99 - a))

	var a := _r(rng, 30, 99)
	return _subtraction(a, _r(rng, 10, a - 1))


# ---------- Types de calcul ----------

static func _addition(a: int, b: int) -> Dictionary:
	return {
		"kind": "add",
		"text": "%d + %d = ?" % [a, b],
		"answer": a + b,
		"hint": "Pars de %d et avance de %d." % [a, b],
		"traps": [absi(a - b)],
		"visual": {},
		"visual_always": false,
	}


static func _subtraction(a: int, b: int) -> Dictionary:
	return {
		"kind": "sub",
		"text": "%d - %d = ?" % [a, b],
		"answer": a - b,
		"hint": "Pars de %d et recule de %d." % [a, b],
		"traps": [a + b],
		"visual": {},
		"visual_always": false,
	}


## Le facteur `table` est celui de la table ; l'ordre affiché est tiré au sort (3 × 4 ou 4 × 3).
static func _multiplication(table: int, factor: int, rng: RandomNumberGenerator) -> Dictionary:
	var left := table
	var right := factor

	if rng.randf() < 0.5:
		left = factor
		right = table

	var hint := "Compte de %d en %d, %d fois." % [table, table, factor]

	if factor <= 5:
		var parts: Array = []

		for _i in factor:
			parts.append(str(table))

		hint = "%d fois %d, c'est " % [factor, table] + " + ".join(parts) + "."

	return {
		"kind": "mul",
		"text": "%d × %d = ?" % [left, right],
		"answer": table * factor,
		"hint": hint,
		"traps": [table + factor, table * factor + table],
		"visual": {},
		"visual_always": false,
	}


static func _division(dividend: int, divisor: int) -> Dictionary:
	return {
		"kind": "div",
		"text": "%d ÷ %d = ?" % [dividend, divisor],
		"answer": dividend / divisor,
		"hint": "Combien de fois %d dans %d ? Pense à la table de %d." % [divisor, dividend, divisor],
		"traps": [dividend - divisor, divisor],
		"visual": {},
		"visual_always": false,
	}


## La moitié, le tiers, le quart ou le cinquième d'un nombre (toujours un résultat entier).
static func _fraction(d: float, rng: RandomNumberGenerator) -> Dictionary:
	var denominators: Array = [2, 4] if d < 0.4 else [2, 3, 4, 5]
	var parts: int = denominators[rng.randi() % denominators.size()]
	var share := _r(rng, 1, 5 + int(round(5.0 * d)))
	var whole := parts * share
	var names := {2: "La moitié", 3: "Le tiers", 4: "Le quart", 5: "Le cinquième"}

	return {
		"kind": "frac",
		"text": "%s de %d = ?" % [names[parts], whole],
		"answer": share,
		"hint": "Partage %d en %d parts égales : combien dans une part ?" % [whole, parts],
		"traps": [whole - share, whole / 2 if parts != 2 else share + 1],
		"visual": {},
		"visual_always": false,
	}


## Défis plus longs : deux opérations à enchaîner.
static func _two_step(d: float, rng: RandomNumberGenerator) -> Dictionary:
	var form := rng.randi() % 3

	if form == 0:
		var a := _r(rng, 1, 6)
		var b := _r(rng, 1, 10 - a)
		var c := _r(rng, 2, 5)
		return {
			"kind": "two_step",
			"text": "(%d + %d) × %d = ?" % [a, b, c],
			"answer": (a + b) * c,
			"hint": "Calcule d'abord ce qui est entre parenthèses : %d + %d." % [a, b],
			"traps": [a + b * c, a + b + c],
			"visual": {},
			"visual_always": false,
		}

	if form == 1:
		var a := _r(rng, 2, 9)
		var b := _r(rng, 2, 9)
		var c := _r(rng, 1, 9)
		return {
			"kind": "two_step",
			"text": "%d × %d + %d = ?" % [a, b, c],
			"answer": a * b + c,
			"hint": "Calcule d'abord la multiplication : %d × %d." % [a, b],
			"traps": [a * (b + c), a + b + c],
			"visual": {},
			"visual_always": false,
		}

	var a := _r(rng, 2, 9)
	var b := _r(rng, 2, 9)
	var c := _r(rng, 1, mini(a * b - 1, 15 + int(round(10.0 * d))))
	return {
		"kind": "two_step",
		"text": "%d × %d - %d = ?" % [a, b, c],
		"answer": a * b - c,
		"hint": "Calcule d'abord la multiplication : %d × %d." % [a, b],
		"traps": [a * b + c, a * (b - c) if b > c else a + b],
		"visual": {},
		"visual_always": false,
	}


# ---------- Réponses proposées ----------

## 4 réponses différentes, positives, dont la bonne, dans le désordre.
## Les fausses réponses sont plausibles : un petit écart, ou l'erreur de calcul classique (`traps`).
static func _choices(q: Dictionary, rng: RandomNumberGenerator) -> Array:
	var answer: int = q["answer"]
	var wrong: Array = []

	var traps: Array = (q.get("traps", []) as Array).duplicate()
	_shuffle(traps, rng)

	# Au plus un piège « classique » : le reste, ce sont de petits écarts.
	for trap in traps:
		if _acceptable(int(trap), answer, wrong):
			wrong.append(int(trap))
			break

	var offsets: Array = [-1, 1, -2, 2, 3, -3]

	if answer >= 20:
		offsets.append_array([10, -10])

	_shuffle(offsets, rng)

	for offset in offsets:
		if wrong.size() >= CHOICE_COUNT - 1:
			break

		if _acceptable(answer + int(offset), answer, wrong):
			wrong.append(answer + int(offset))

	var step := 4

	while wrong.size() < CHOICE_COUNT - 1:
		if _acceptable(answer + step, answer, wrong):
			wrong.append(answer + step)

		step += 1

	var choices: Array = wrong.slice(0, CHOICE_COUNT - 1)
	choices.append(answer)
	_shuffle(choices, rng)
	return choices


static func _acceptable(value: int, answer: int, others: Array) -> bool:
	return value >= 0 and value != answer and not others.has(value)


# ---------- Outils ----------

## Entier entre a et b inclus (les bornes inversées sont remises dans l'ordre).
static func _r(rng: RandomNumberGenerator, a: int, b: int) -> int:
	return rng.randi_range(mini(a, b), maxi(a, b))


## Mélange sur place avec le générateur donné (Array.shuffle() utilise un autre générateur, non reproductible).
static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp
