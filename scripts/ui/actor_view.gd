class_name ActorView
extends SubViewportContainer
## Affiche un personnage 3D KayKit dans un viewport transparent.
## Le modèle est mis à l'échelle et centré automatiquement. Pour les héros,
## les poses viennent de la bibliothèque d'animations Rig_Medium.

const ANIM_LIB := preload("res://assets/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/Rig_Medium_General.glb")
const MELEE_LIB := preload("res://assets/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/Rig_Medium_CombatMelee.glb")

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var pivot: Node3D
var model: Node3D
var skeleton: Skeleton3D
var source_model: Node3D
var source_skeleton: Skeleton3D
var source_player: AnimationPlayer
var animated := false
var _current_path := ""
var _current_facing := 0.0
var _current_height := 2.0
var _run_tween: Tween
var _pivot_base_y := 0.0
var _active := true
var _ready_to_pose := false

## Instant (en secondes) de l'animation de repos utilisé pour la pose figée des personnages inactifs.
const STILL_POSE_TIME := 0.5
## Marge sous les pieds, en unités du monde, pour que l'ombre et les orteils ne soient pas coupés.
const FEET_MARGIN := 0.12

## Affiche un personnage.
##   target_height : hauteur du personnage.
##   ppu           : si > 0, « échelle du monde » : 1 unité = ppu pixels, le même pour tous les personnages.
##                   Un petit monstre est alors vraiment plus petit qu'un boss, au lieu d'être agrandi
##                   pour remplir son cadre. Si 0 : le personnage est cadré pour remplir son cadre.
##   max_width     : en échelle du monde, largeur maximale (un monstre très large est réduit).
##   active        : faux = figé en pose de repos (rendu une seule fois, rien à calculer ensuite).
##                   On peut le réveiller ensuite avec set_active(true).
func setup_model(path: String, target_height := 2.0, facing := 0.0, use_animation := false, ppu := 0.0, max_width := 0.0, active := true) -> void:
	_current_path = path
	_current_facing = facing
	_current_height = target_height
	animated = use_animation
	_active = active or not use_animation
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(320, 380)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	viewport = SubViewport.new()
	var view_px: Vector2 = custom_minimum_size
	if get("size") is Vector2 and (get("size") as Vector2).x > 1.0 and (get("size") as Vector2).y > 1.0:
		view_px = get("size")
	viewport.size = Vector2i(int(view_px.x), int(view_px.y))
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if (animated and _active) else SubViewport.UPDATE_ONCE
	add_child(viewport)

	world = Node3D.new()
	viewport.add_child(world)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.82, 0.9)
	e.ambient_light_energy = 1.0
	env.environment = e
	world.add_child(env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, -25, 0)
	key.light_color = Color(1.0, 0.94, 0.82)
	key.light_energy = 2.3
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 145, 0)
	fill.light_color = Color(0.55, 0.72, 1.0)
	fill.light_energy = 0.55
	world.add_child(fill)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(camera)

	pivot = Node3D.new()
	world.add_child(pivot)

	model = load(path).instantiate()
	pivot.add_child(model)
	_prepare_model(model, facing)
	await Engine.get_main_loop().process_frame

	var bounds := _bounds(model)
	var size := bounds.size
	var scale_factor := target_height / maxf(size.y, 0.001)

	if ppu > 0.0 and max_width > 0.0:
		# Largeur vue de côté : le personnage est tourné de `facing` autour de l'axe vertical.
		var seen_width := absf(cos(facing)) * size.x + absf(sin(facing)) * size.z
		scale_factor = minf(scale_factor, max_width / maxf(seen_width, 0.001))

	pivot.scale = Vector3.ONE * scale_factor
	var center := bounds.get_center()
	pivot.position = Vector3(-center.x * scale_factor, -bounds.position.y * scale_factor, -center.z * scale_factor)
	pivot.rotation.y = facing
	_pivot_base_y = pivot.position.y

	if ppu > 0.0:
		# Échelle du monde : la caméra voit (hauteur du cadre en pixels / ppu) unités, pieds en bas.
		var visible_height := float(viewport.size.y) / ppu
		var center_y := visible_height * 0.5 - FEET_MARGIN
		camera.size = visible_height
		camera.position = Vector3(0, center_y, 6.0)
		camera.look_at(Vector3(0, center_y, 0))
	else:
		# cadre la caméra sur le personnage
		var width := size.x * scale_factor
		var aspect := float(viewport.size.x) / float(viewport.size.y)
		var ortho := maxf(target_height * 1.25, width / aspect * 1.12)
		camera.size = ortho
		camera.position = Vector3(0, target_height * 0.55, 6.0)
		camera.look_at(Vector3(0, target_height * 0.55, 0))

	if animated:
		_setup_animation()
	_ready_to_pose = true
	if animated and not _active:
		_show_still_pose()
	await Engine.get_main_loop().process_frame
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if (animated and _active) else SubViewport.UPDATE_ONCE
	set_process(animated and _active)

## Réveille ou endort le personnage. Endormi : pose de repos figée, plus aucun calcul par image
## (important sur un téléphone d'entrée de gamme quand plusieurs héros sont affichés ensemble).
func set_active(on: bool) -> void:
	if not animated or on == _active:
		return
	_active = on
	if not _ready_to_pose:
		return  # setup_model() lira _active quand il aura fini
	if on:
		if source_player and source_player.has_animation("Melee_Unarmed_Idle"):
			source_player.play("Melee_Unarmed_Idle")
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		set_process(true)
	else:
		set_process(false)
		_show_still_pose()
		await Engine.get_main_loop().process_frame
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

## Pose le squelette sur une image de l'animation de repos (au lieu de la « pose en T » du modèle brut).
func _show_still_pose() -> void:
	if source_player == null or source_skeleton == null or skeleton == null:
		return
	var idle := "Melee_Unarmed_Idle"
	if not source_player.has_animation(idle):
		return
	source_player.play(idle)
	source_player.pause()
	source_player.seek(minf(STILL_POSE_TIME, source_player.get_animation(idle).length), true)
	_copy_pose()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _bounds(root: Node) -> AABB:
	var aabb := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null:
			continue
		var b := mi.global_transform * mi.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	return aabb

func _prepare_model(node: Node, facing: float) -> void:
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for s in node.find_children("*", "Skeleton3D", true, false):
		skeleton = s as Skeleton3D
		break

func _setup_animation() -> void:
	if skeleton == null:
		return
	source_model = MELEE_LIB.instantiate()
	world.add_child(source_model)
	for m in source_model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visible = false
	var sk := source_model.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty():
		return
	source_skeleton = sk[0] as Skeleton3D
	var aps := source_model.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		return
	source_player = aps[0] as AnimationPlayer
	var idle_name := "Melee_Unarmed_Idle"
	if source_player.has_animation(idle_name):
		var anim := source_player.get_animation(idle_name)
		anim.loop_mode = Animation.LOOP_LINEAR
		if _active:
			source_player.play(idle_name)

func _process(_delta: float) -> void:
	_copy_pose()

## Recopie la pose du squelette « modèle d'animation » (caché) sur celui du personnage affiché.
func _copy_pose() -> void:
	if source_skeleton != null and skeleton != null:
		for i in range(source_skeleton.get_bone_count()):
			var name := source_skeleton.get_bone_name(i)
			var j := skeleton.find_bone(name)
			if j >= 0:
				skeleton.set_bone_pose_position(j, source_skeleton.get_bone_pose_position(i))
				skeleton.set_bone_pose_rotation(j, source_skeleton.get_bone_pose_rotation(i))
				skeleton.set_bone_pose_scale(j, source_skeleton.get_bone_pose_scale(i))

func play_attack() -> void:
	if source_player == null:
		return
	if source_player.has_animation("Melee_Unarmed_Attack_Punch_A"):
		source_player.play("Melee_Unarmed_Attack_Punch_A")
		if not source_player.animation_finished.is_connected(_back_to_idle):
			source_player.animation_finished.connect(_back_to_idle, CONNECT_ONE_SHOT)

func play_hit() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(1.0, 0.55, 0.55, 1.0), 0.08)
	tw.tween_property(self, "modulate", Color.WHITE, 0.18)

func _back_to_idle(_name: String) -> void:
	if source_player and source_player.has_animation("Melee_Unarmed_Idle"):
		source_player.play("Melee_Unarmed_Idle")

func play_victory() -> void:
	if source_player and source_player.has_animation("Melee_Unarmed_Attack_Punch_A"):
		source_player.play("Melee_Unarmed_Attack_Punch_A")

func play_run() -> void:
	stop_run()
	if pivot == null:
		return
	_run_tween = create_tween().set_loops()
	_run_tween.tween_property(pivot, "position:y", _pivot_base_y + 0.08, 0.15).set_trans(Tween.TRANS_SINE)
	_run_tween.tween_property(pivot, "position:y", _pivot_base_y, 0.15).set_trans(Tween.TRANS_SINE)

func stop_run() -> void:
	if _run_tween != null:
		_run_tween.kill()
		_run_tween = null
	if pivot != null:
		pivot.position.y = _pivot_base_y
