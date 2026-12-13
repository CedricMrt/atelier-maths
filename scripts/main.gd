extends Control
## Chef d'orchestre : un seul écran à la fois, construit par code.
## Titre → (nouveau joueur) → carte des zones → combat → victoire.

const Ui = preload("res://scripts/ui/ui.gd")
const Title = preload("res://scripts/screens/title.gd")
const HeroSelect = preload("res://scripts/screens/hero_select.gd")
const ZoneMap = preload("res://scripts/screens/zone_map.gd")
const Battle = preload("res://scripts/screens/battle.gd")

enum Screen { TITLE, NEW_PLAYER, CHANGE_HERO, MAP, BATTLE }

var screen_kind: Screen = Screen.TITLE
var profile_id: String = ""

var _current: Control


func _ready() -> void:
	# Le bouton « retour » d'Android ne ferme pas l'appli : il remonte d'un écran.
	get_tree().set_auto_accept_quit(false)
	RenderingServer.set_default_clear_color(Ui.SKY_TOP)
	show_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


## Remonte d'un écran (bouton retour d'Android).
func go_back() -> void:
	match screen_kind:
		Screen.BATTLE, Screen.CHANGE_HERO:
			show_map()
		Screen.MAP, Screen.NEW_PLAYER:
			show_title()
		Screen.TITLE:
			get_tree().quit()


func _swap(next: Control, kind: Screen) -> void:
	if _current != null:
		_current.queue_free()

	_current = next
	screen_kind = kind
	add_child(next)


func show_title() -> void:
	profile_id = ""
	var screen := Title.new()
	screen.profile_chosen.connect(func(id: String) -> void:
		profile_id = id
		show_map()
	)
	screen.new_player_requested.connect(show_new_player)
	_swap(screen, Screen.TITLE)


func show_new_player() -> void:
	var screen := HeroSelect.new()
	screen.setup(HeroSelect.MODE_NEW)
	screen.confirmed.connect(func(id: String) -> void:
		profile_id = id
		show_map()
	)
	screen.cancelled.connect(show_title)
	_swap(screen, Screen.NEW_PLAYER)


func show_change_hero() -> void:
	var screen := HeroSelect.new()
	screen.setup(HeroSelect.MODE_CHANGE, profile_id)
	screen.confirmed.connect(func(_id: String) -> void: show_map())
	screen.cancelled.connect(show_map)
	_swap(screen, Screen.CHANGE_HERO)


func show_map() -> void:
	var screen := ZoneMap.new()
	screen.setup(profile_id)
	screen.zone_chosen.connect(show_battle)
	screen.change_hero_requested.connect(show_change_hero)
	screen.change_player_requested.connect(show_title)
	_swap(screen, Screen.MAP)


func show_battle(zone_id: String) -> void:
	var screen := Battle.new()
	screen.exit_requested.connect(show_map)
	screen.map_requested.connect(show_map)
	screen.replay_requested.connect(show_battle)
	screen.change_hero_requested.connect(show_change_hero)
	_swap(screen, Screen.BATTLE)
	screen.start(profile_id, zone_id)
