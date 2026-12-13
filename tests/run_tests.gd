extends SceneTree
## Tests de la logique (sans interface). Lancer depuis la racine du projet :
##   godot --headless --path . --script tests/run_tests.gd
## Code de sortie 0 si tout passe, 1 sinon.

const ZonesTests = preload("res://tests/zones_tests.gd")
const CalcTests = preload("res://tests/calc_tests.gd")
const CombatTests = preload("res://tests/combat_tests.gd")
const ProfileTests = preload("res://tests/profile_tests.gd")

var failures := 0
var checks := 0


func check(condition: bool, label: String) -> void:
	checks += 1

	if condition:
		print("ok     : ", label)
	else:
		failures += 1
		printerr("ÉCHEC  : ", label)


func _init() -> void:
	ZonesTests.run(self)
	CalcTests.run(self)
	CombatTests.run(self)
	ProfileTests.run(self)

	print("")
	print("%d vérification(s), %d échec(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)
