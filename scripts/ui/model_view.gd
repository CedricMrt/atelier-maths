extends SubViewportContainer
## Une petite scène 3D sur fond transparent, posée devant le décor 2D : c'est le « 2.5D » de Numéria.
## Caméra orthographique fixe (pas de caméra libre), lumière douce, personnages low-poly.
## On y pose des personnages dans des « emplacements » nommés (hero, enemy…), qu'on peut animer.
##
## Les héros KayKit (rig « medium ») reçoivent les animations du pack KayKit_Character_Animations.
## Les monstres et les pirates ont leurs animations dans le modèle.

const RIG_ANIMS := "res://assets/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/"
const RIG_ANIMATION_FILES := [
	RIG_ANIMS + "Rig_Medium_General.glb",
	RIG_ANIMS + "Rig_Medium_CombatRanged.glb",
	RIG_ANIMS + "Rig_Medium_MovementBasic.glb",
	RIG_ANIMS + "Rig_Medium_Simulation.glb",
]

const ANIM_IDLE := ["idle_a", "idle"]
const ANIM_ATTACK := ["ranged_magic_shoot", "ranged_magic_spellcasting", "punch", "jump"]
const ANIM_CHEER := ["cheer", "wave", "yes", "dance"]
const ANIM_HIT := ["hit_a", "hitrec", "hitreact", "hit"]
const ANIM_DEATH := ["death_a", "death"]

var camera: Camera3D

var _viewport: SubViewport
var _world: Node3D
var _slots := {}
var _spin := {}


## `view_size` : hauteur visible en unités du monde (plus petit = personnages plus grands).
func _init(view_size: float = 6.0, camera_height: float = 1.9, pitch_degrees: float = 6.0) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.handle_input_locally = false
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	_world = Node3D.new()
	_viewport.add_child(_world)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = view_size
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.near = 0.1
	camera.far = 60.0
	camera.position = Vector3(0.0, camera_height, 14.0)
	camera.rotation_degrees = Vector3(-pitch_degrees, 0.0, 0.0)
	_world.add_child(camera)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, -30.0, 0.0)
	sun.light_energy = 1.15
	_world.add_child(sun)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 1.0, 1.0)
	environment.ambient_light_energy = 0.7
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_world.add_child(world_environment)


func _process(delta: float) -> void:
	for slot in _spin:
		if _slots.has(slot):
			var pivot: Node3D = _slots[slot]["pivot"]
			pivot.rotation_degrees.y += float(_spin[slot]) * delta


# ---------- Personnages ----------

## Pose un personnage dans un emplacement (remplace celui qui s'y trouvait).
## `height` : hauteur voulue en unités du monde ; `yaw_degrees` : 0 = de face, 60 = tourné vers la droite.
## `rig_medium` : ajoute les animations KayKit (héros KayKit et squelettes).
func set_model(slot: String, path: String, height: float, x: float, yaw_degrees: float, rig_medium: bool = false) -> void:
	clear_slot(slot)

	var model := _instantiate(path)
	var pivot := Node3D.new()
	pivot.position = Vector3(x, 0.0, 0.0)
	pivot.rotation_degrees.y = yaw_degrees
	pivot.add_child(model)
	_world.add_child(pivot)
	_fit(model, height)

	var player := _find_player(model)

	if rig_medium:
		player = _load_rig_animations(model)

	_slots[slot] = {"pivot": pivot, "model": model, "player": player, "height": height}
	play(slot, ANIM_IDLE, true)


func clear_slot(slot: String) -> void:
	_spin.erase(slot)

	if _slots.has(slot):
		(_slots[slot]["pivot"] as Node3D).queue_free()
		_slots.erase(slot)


func has_slot(slot: String) -> bool:
	return _slots.has(slot)


## Fait tourner le personnage sur lui-même (aperçu du héros). 0 : arrête.
func set_spin(slot: String, degrees_per_second: float) -> void:
	if degrees_per_second == 0.0:
		_spin.erase(slot)
	else:
		_spin[slot] = degrees_per_second


## Point de l'écran (dans ce contrôle) au-dessus d'un personnage, pour y poser un élément d'interface.
func screen_point(slot: String, extra_height: float = 0.0) -> Vector2:
	if not _slots.has(slot):
		return Vector2.ZERO

	var pivot: Node3D = _slots[slot]["pivot"]
	var top := Vector3(pivot.position.x, float(_slots[slot]["height"]) + extra_height, 0.0)
	return camera.unproject_position(top)


# ---------- Animations ----------

func has_anim(slot: String, keywords: Array) -> bool:
	return _find_anim(slot, keywords) != &""


## Joue la première animation dont le nom contient l'un des mots (dans l'ordre des mots).
## Retourne la durée de l'animation (0 si aucune ne correspond).
func play(slot: String, keywords: Array, loop: bool, speed: float = 1.0) -> float:
	var anim_name := _find_anim(slot, keywords)

	if anim_name == &"":
		return 0.0

	var player: AnimationPlayer = _slots[slot]["player"]
	var animation := player.get_animation(anim_name)
	animation.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	player.play(anim_name, 0.1, speed)
	return animation.length / maxf(speed, 0.01)


## Joue une animation une fois, puis revient au repos.
func play_once(slot: String, keywords: Array, speed: float = 1.0) -> float:
	var duration := play(slot, keywords, false, speed)

	if duration > 0.0:
		var player: AnimationPlayer = _slots[slot]["player"]
		player.animation_finished.connect(
			func(_name: StringName) -> void:
				if _slots.has(slot):
					play(slot, ANIM_IDLE, true),
			CONNECT_ONE_SHOT,
		)

	return duration


func _find_anim(slot: String, keywords: Array) -> StringName:
	if not _slots.has(slot) or _slots[slot]["player"] == null:
		return &""

	var player: AnimationPlayer = _slots[slot]["player"]

	for keyword in keywords:
		for anim_name in player.get_animation_list():
			if String(anim_name).to_lower().contains(String(keyword)):
				return anim_name

	return &""


# ---------- Effets ----------

## Le personnage apparaît en grossissant.
func pop_in(slot: String) -> void:
	if not _slots.has(slot):
		return

	var pivot: Node3D = _slots[slot]["pivot"]
	pivot.scale = Vector3.ONE * 0.05
	var tween := create_tween()
	tween.tween_property(pivot, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Un petit saut de joie.
func hop(slot: String) -> void:
	if not _slots.has(slot):
		return

	var pivot: Node3D = _slots[slot]["pivot"]
	var tween := create_tween()
	tween.tween_property(pivot, "position:y", 0.5, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(pivot, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Une boule magique part d'un personnage et touche l'autre. Attendre la fin avec await.
func shoot(from_slot: String, to_slot: String, color: Color, duration: float = 0.4) -> void:
	if not _slots.has(from_slot) or not _slots.has(to_slot):
		return

	var from_pivot: Node3D = _slots[from_slot]["pivot"]
	var to_pivot: Node3D = _slots[to_slot]["pivot"]
	var direction := signf(to_pivot.position.x - from_pivot.position.x)

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color

	var mesh := SphereMesh.new()
	mesh.radius = 0.3
	mesh.height = 0.6
	mesh.radial_segments = 16
	mesh.rings = 8
	mesh.material = material

	var orb := MeshInstance3D.new()
	orb.mesh = mesh
	orb.position = from_pivot.position + Vector3(0.9 * direction, 1.5, 0.8)
	_world.add_child(orb)

	var target := to_pivot.position + Vector3(-0.3 * direction, 1.3, 0.8)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(orb, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(orb, "scale", Vector3.ONE * 1.6, duration)
	await tween.finished
	orb.queue_free()


## Le personnage est touché : il se tasse un instant (et joue son animation de coup reçu).
func hit(slot: String) -> void:
	if not _slots.has(slot):
		return

	play_once(slot, ANIM_HIT)
	var pivot: Node3D = _slots[slot]["pivot"]
	var tween := create_tween()
	tween.tween_property(pivot, "scale", Vector3(1.12, 0.88, 1.12), 0.08)
	tween.tween_property(pivot, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## La créature s'incline, puis disparaît. Attendre la fin avec await.
func defeat(slot: String) -> void:
	if not _slots.has(slot):
		return

	var duration := play(slot, ANIM_DEATH, false)
	var pivot: Node3D = _slots[slot]["pivot"]
	var tween := create_tween()
	tween.tween_interval(clampf(duration, 0.4, 1.1))
	tween.tween_property(pivot, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await tween.finished


# ---------- Outils ----------

func _instantiate(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var res := load(path)

		if res is PackedScene:
			return (res as PackedScene).instantiate() as Node3D

	# Modèle introuvable : une forme simple, pour que le jeu reste jouable.
	push_warning("Modèle introuvable : " + path)
	var placeholder := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.5
	capsule.height = 1.8
	placeholder.mesh = capsule
	placeholder.position.y = 0.9
	var holder := Node3D.new()
	holder.add_child(placeholder)
	return holder


## Met le modèle à la hauteur voulue, les pieds au sol, centré sur son emplacement.
func _fit(model: Node3D, height: float) -> void:
	var boxes: Array = []
	_collect_boxes(model, Transform3D.IDENTITY, boxes)

	if boxes.is_empty():
		return

	var merged: AABB = boxes[0]

	for box in boxes:
		merged = merged.merge(box)

	if merged.size.y < 0.001:
		return

	var factor := height / merged.size.y
	var center := merged.get_center()
	model.scale = Vector3.ONE * factor
	model.position = Vector3(-center.x * factor, -merged.position.y * factor, -center.z * factor)


func _collect_boxes(node: Node, xf: Transform3D, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(xf * (node as MeshInstance3D).get_aabb())

	for child in node.get_children():
		if child is Node3D:
			_collect_boxes(child, xf * (child as Node3D).transform, out)


func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node

	for child in node.get_children():
		var found := _find_player(child)

		if found != null:
			return found

	return null


## Copie les animations du pack KayKit_Character_Animations (Rig_Medium) dans le personnage.
## Les pistes visent « Rig_Medium/Skeleton3D » : ça marche avec les héros KayKit Adventurers 2.0 et Skeletons.
func _load_rig_animations(root: Node3D) -> AnimationPlayer:
	var target := _find_player(root)

	if root.find_child("Skeleton3D", true, false) == null:
		push_warning("Pas de squelette dans le personnage : animations KayKit ignorées.")
		return target

	if target == null:
		target = AnimationPlayer.new()
		target.name = "RigAnimations"
		root.add_child(target)

	var library: AnimationLibrary

	if target.has_animation_library(&""):
		library = target.get_animation_library(&"")
	else:
		library = AnimationLibrary.new()
		target.add_animation_library(&"", library)

	for path in RIG_ANIMATION_FILES:
		if not ResourceLoader.exists(path):
			push_warning("Fichier d'animations introuvable ou non importé : " + path)
			continue

		var scene := load(path)

		if not (scene is PackedScene):
			continue

		var instance: Node = scene.instantiate()
		var source := _find_player(instance)

		if source != null:
			for anim_name in source.get_animation_list():
				if not library.has_animation(anim_name):
					library.add_animation(anim_name, source.get_animation(anim_name))

		instance.queue_free()

	return target
