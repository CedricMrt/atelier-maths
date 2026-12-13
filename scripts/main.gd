extends Control
## Racine Numéria : splash -> qui joue ? -> carte -> combat.


var _current: Control
var _profile_id := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_show_splash()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(_current) and _current.has_method("on_back"):
			_current.on_back()

func _show(screen: Control) -> void:
	if is_instance_valid(_current):
		_current.queue_free()
	_current = screen
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.modulate.a = 0.0
	screen.create_tween().tween_property(screen, "modulate:a", 1.0, 0.18)

func _show_splash() -> void:
	var s: Control = load("res://scripts/screens/splash.gd").new()
	s.finished.connect(_show_who_plays)
	_show(s)

func _show_who_plays() -> void:
	var s: Control = load("res://scripts/screens/who_plays.gd").new()
	s.selected.connect(_show_map)
	_show(s)

func _show_map(profile_id: String) -> void:
	_profile_id = profile_id
	var s: Control = load("res://scripts/screens/map.gd").new()
	s.zone_started.connect(_show_battle)
	s.change_player.connect(_show_who_plays)
	_show(s)
	s.setup(profile_id)

func _show_battle(zone_id: String) -> void:
	if _profile_id.is_empty():
		_show_who_plays()
		return
	var s: Control = load("res://scripts/screens/battle.gd").new()
	s.map_requested.connect(_show_map.bind(_profile_id))
	s.replay_requested.connect(_show_battle)
	s.change_hero_requested.connect(_show_hero_choice)
	_show(s)
	s.setup(_profile_id, zone_id)

func _show_hero_choice() -> void:
	var s: Control = load("res://scripts/screens/map.gd").new()
	s.zone_started.connect(_show_battle)
	s.change_player.connect(_show_who_plays)
	_show(s)
	s.setup(_profile_id)
	s.call_deferred("open_heroes")
