extends RefCounted
## Effets de lumière du combat : sort lancé par le héros, impact, sort raté, disparition.
## Tout est fabriqué par code (dégradés + particules additives) : aucun fichier d'image,
## et assez léger pour un téléphone d'entrée de gamme.

const CORRECT := Color(0.45, 0.95, 1.0)     # turquoise lumineux
const SPARK := Color(1.0, 0.85, 0.35)       # or
const FIZZLE := Color(0.72, 0.66, 0.95)     # violet pâle : le sort s'éteint

static var _glow: Texture2D = null
static var _ring: Texture2D = null
static var _additive: CanvasItemMaterial = null


static func glow_texture() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_glow = t
	return _glow


static func ring_texture() -> Texture2D:
	if _ring == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.62, 0.82, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_ring = t
	return _ring


static func _add_material() -> CanvasItemMaterial:
	if _additive == null:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive


static func _light(host: Node, pos: Vector2, color: Color, size_px: float, ring := false) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ring_texture() if ring else glow_texture()
	s.material = _add_material()
	s.modulate = color
	s.position = pos
	s.scale = Vector2.ONE * (size_px / 128.0)
	host.add_child(s)
	return s


## Éclats qui partent dans toutes les directions, puis s'éteignent (se nettoient tout seuls).
static func burst(host: Node, pos: Vector2, color: Color, amount := 22, speed := 260.0, life := 0.7, size_px := 26.0, additive := true) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.texture = glow_texture()
	if additive:
		p.material = _add_material()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 220)
	p.damping_min = 60.0
	p.damping_max = 120.0
	p.scale_amount_min = size_px / 128.0 * 0.5
	p.scale_amount_max = size_px / 128.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	ramp.colors = PackedColorArray([color, Color(color.r, color.g, color.b, 0.7), Color(color.r, color.g, color.b, 0.0)])
	p.color_ramp = ramp
	host.add_child(p)
	p.emitting = true
	host.get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


static func shockwave(host: Node, pos: Vector2, color: Color, end_px := 260.0, time := 0.4) -> void:
	var r := _light(host, pos, color, 30.0, true)
	var tw := r.create_tween().set_parallel(true)
	tw.tween_property(r, "scale", Vector2.ONE * (end_px / 128.0), time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "modulate:a", 0.0, time)
	tw.finished.connect(r.queue_free)


## Le héros lance son sort : une boule de lumière part de `from` vers `to`.
## `good` : elle touche (éclat doré + onde). Sinon elle s'éteint en route, sans dégât ni drame.
## À attendre avec `await` : rend la main au moment de l'impact (ou de l'extinction).
static func cast(host: Node, from: Vector2, to: Vector2, good: bool) -> void:
	var color := CORRECT if good else FIZZLE
	var orb := _light(host, from, color, 10.0)
	var core := _light(host, from, Color(1, 1, 1, 0.95), 5.0)
	shockwave(host, from, color, 120.0, 0.3)
	burst(host, from, color, 10, 120.0, 0.4, 16.0)

	# la boule se charge
	var charge := orb.create_tween().set_parallel(true)
	charge.tween_property(orb, "scale", Vector2.ONE * (64.0 / 128.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	charge.tween_property(core, "scale", Vector2.ONE * (26.0 / 128.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await charge.finished

	# traînée d'étincelles accrochée à la boule
	var trail := CPUParticles2D.new()
	trail.texture = glow_texture()
	trail.material = _add_material()
	trail.amount = 22
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.direction = Vector2(-1, 0)
	trail.spread = 35.0
	trail.initial_velocity_min = 20.0
	trail.initial_velocity_max = 70.0
	trail.scale_amount_min = 0.08
	trail.scale_amount_max = 0.2
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(SPARK.r, SPARK.g, SPARK.b, 0.9) if good else color, Color(color.r, color.g, color.b, 0.0)])
	trail.color_ramp = ramp
	orb.add_child(trail)

	var reach := 1.0 if good else 0.62
	var arc := 70.0 if good else 40.0
	var end := from.lerp(to, reach)
	var fly := orb.create_tween()
	fly.tween_method(func(t: float) -> void:
		var p := from.lerp(end, t)
		p.y -= sin(t * PI) * arc
		orb.position = p
		core.position = p
	, 0.0, 1.0, 0.34 if good else 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await fly.finished

	trail.emitting = false
	if good:
		burst(host, end, SPARK, 26, 330.0, 0.75, 30.0)
		burst(host, end, CORRECT, 16, 200.0, 0.6, 22.0)
		shockwave(host, end, CORRECT, 300.0, 0.45)
		var flash := _light(host, end, Color(1, 1, 1, 0.9), 220.0)
		var fl := flash.create_tween()
		fl.tween_property(flash, "modulate:a", 0.0, 0.25)
		fl.finished.connect(flash.queue_free)
	else:
		# le sort s'éteint : petit nuage gris, sans éclat agressif
		burst(host, end, Color(0.78, 0.76, 0.86, 0.8), 12, 90.0, 0.8, 34.0, false)
		burst(host, end, FIZZLE, 8, 110.0, 0.5, 16.0)
	var out := orb.create_tween().set_parallel(true)
	out.tween_property(orb, "modulate:a", 0.0, 0.12)
	out.tween_property(core, "modulate:a", 0.0, 0.12)
	out.finished.connect(func() -> void:
		orb.queue_free()
		core.queue_free())


## L'adversaire vaincu rétrécit en tournant (comme les fantômes de Lettres en Quête),
## dans une gerbe d'étoiles. `view` est un Control ; `center` son centre à l'écran.
static func vanish(host: Node, view: Control, center: Vector2, big: bool) -> void:
	view.pivot_offset = view.size * 0.5
	burst(host, center, SPARK, 30 if big else 18, 360.0 if big else 260.0, 0.9, 34.0)
	burst(host, center, CORRECT, 20 if big else 12, 240.0, 0.8, 24.0)
	shockwave(host, center, SPARK, 420.0 if big else 280.0, 0.5)
	var tw := view.create_tween().set_parallel(true)
	tw.tween_property(view, "scale", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(view, "rotation", 0.9, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(view, "modulate:a", 0.0, 0.18).set_delay(0.34)
	await tw.finished
	if big:
		burst(host, center, Color(1, 1, 1, 1), 24, 420.0, 1.0, 28.0)
