class_name IceMarks
extends Node3D
## What skates do to the ice: thin lines that slowly fade, shaved ice flying from each push, a big spray when she
## stops, a glitter behind her when she's fast, and the sounds, cut from the user's own recordings by tools/sounds/foley.py.

const GROOVE := Color(0.25, 0.46, 0.64)  # blue, to be seen on ice and on powder alike
const SCRAPE := Color(0.62, 0.78, 0.89)
const LINES := 700  # the oldest are used again
const LASTS := 30.0
const LONG := 0.14  # metres of one piece

var player: Player
var sounds: Sounds
var shown := 0  # lines to be seen just now (for the automatic test)
var sprayed := 0
var _lines := MultiMeshInstance3D.new()
var _ages := PackedFloat32Array()
var _solid := PackedFloat32Array()
var _next := 0
var _wait := 0.0
var _last := {"r": Vector3.INF, "l": Vector3.INF}
var _chips: GPUParticles3D
var _cloud: GPUParticles3D
var _glitter: GPUParticles3D
var _flicks: Array[GPUParticles3D] = []
var _turn := 0
var _heard := 0.0


func _ready() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.render_priority = 2  # over the ice
	quad.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = LINES
	mm.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	_lines.multimesh = mm
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lines)
	_ages.resize(LINES)
	_solid.resize(LINES)
	for i in LINES:
		_ages[i] = -1.0
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	_chips = _spray(260, 0.085, 0.75, 1.0, 1.4, 4.4, 28.0, -8.5)
	_cloud = _spray(70, 0.60, 0.95, 0.75, 0.8, 2.6, 32.0, -0.8)
	_glitter = _spray(26, 0.045, 1.1, 0.95, 0.1, 0.5, 80.0, -0.5)
	for i in 3:
		var p := _spray(26, 0.065, 0.55, 0.95, 0.7, 1.9, 34.0, -7.0)
		p.one_shot = true
		p.explosiveness = 0.85
		_flicks.append(p)
	var skater := player.skater
	skater.pushed.connect(_pushed)
	skater.braked.connect(func() -> void:
		sprayed += 1
		sounds.maybe("ice_stop", player.position, lerpf(-9.0, -2.0, clampf(skater.speed / Skater.FAST, 0.0, 1.0))))
	skater.landed.connect(func() -> void:
		sounds.maybe("ice_land", player.position, -6.0)
		for side: String in ["r", "l"]:
			_flick(_foot(side), Vector3.UP))


func _spray(many: int, size: float, lasts: float, solid: float, slow: float, fast: float, wide: float, weight: float) -> GPUParticles3D:
	var p := Make.particles(many, lasts, size, PackedColorArray([Color(0.96, 0.98, 1.0, solid), Color(0.93, 0.97, 1.0, solid * 0.8), Color(0.9, 0.96, 1.0, 0.0)]), false)
	p.emitting = false
	p.preprocess = 0.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 4, 8))
	var proc: ParticleProcessMaterial = p.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.13
	proc.spread = wide
	proc.initial_velocity_min = slow
	proc.initial_velocity_max = fast
	proc.gravity = Vector3(0, weight, 0)
	proc.scale_min = 0.35
	add_child(p)
	return p


## Where a blade touches the ice.
func _foot(side: String) -> Vector3:
	var at := player.body.foot(side)
	return Vector3(at.x, Terrain.WATER_LEVEL + 0.035, at.z)


func _flick(at: Vector3, way: Vector3) -> void:
	var p := _flicks[_turn % 3]
	_turn += 1
	p.position = at
	(p.process_material as ParticleProcessMaterial).direction = way
	p.restart()


func _pushed(side: String) -> void:
	var skater := player.skater
	var out := Vector3(cos(player.body.rotation.y), 0, -sin(player.body.rotation.y)) * (1.0 if side == "l" else -1.0)
	sounds.maybe("ice_push", player.position, lerpf(-15.0, -7.0, clampf(skater.speed / Skater.FAST, 0.0, 1.0)))
	await get_tree().create_timer(0.16).timeout
	if player.skater.on:
		_flick(_foot(side), (out + Vector3.UP * 0.7).normalized())


func _process(delta: float) -> void:
	var skater := player.skater
	var glides := skater.on and not player.body.airborne and skater.speed > 0.4
	var going := Vector3(player.velocity.x, 0, player.velocity.z)
	var hard := skater.brake * clampf(skater.speed / 4.0, 0.0, 1.0) if glides else 0.0
	_chips.emitting = hard > 0.25
	_cloud.emitting = hard > 0.25
	if hard > 0.25:
		var at := (_foot("r") + _foot("l")) / 2.0 + going.normalized() * 0.15
		for p: GPUParticles3D in [_chips, _cloud]:
			p.position = at
			p.amount_ratio = clampf(hard, 0.2, 1.0)
			(p.process_material as ParticleProcessMaterial).direction = (going.normalized() + Vector3.UP * 0.75).normalized()
	_glitter.emitting = glides and skater.speed > Skater.CRUISE * 1.15
	_glitter.position = player.position + Vector3(0, 0.1, 0)
	for side: String in _last:
		if not glides or not skater.down[side]:
			_last[side] = Vector3.INF
			continue
		var at := _foot(side)
		if _last[side] == Vector3.INF:
			_last[side] = at
		var gone: Vector3 = at - _last[side]
		if gone.length() > 1.5:
			_last[side] = at
		elif gone.length() > LONG:
			_draw_line(_last[side], at, lerpf(0.020, 0.22, skater.brake), lerpf(0.80, 0.70, skater.brake))
			_last[side] = at
	# The blades' own hiss, louder the faster she goes.
	_heard = lerpf(_heard, clampf(skater.speed / Skater.FAST, 0.0, 1.0) * (1.0 - skater.brake * 0.6) if glides else 0.0, 1.0 - exp(-10.0 * delta))
	sounds.glide(player.position, _heard)
	_wait -= delta
	if _wait <= 0.0:
		_fade(0.25)


func _draw_line(a: Vector3, b: Vector3, wide: float, solid: float) -> void:
	var along := b - a
	var z := along.normalized()
	var turned := Basis(Vector3.UP.cross(z) * wide, Vector3.UP, along * 1.06)
	_lines.multimesh.set_instance_transform(_next, Transform3D(turned, (a + b) / 2.0))
	_ages[_next] = 0.0
	_solid[_next] = solid
	_lines.multimesh.set_instance_color(_next, Color(_tone(_next), solid))
	_next = (_next + 1) % LINES


func _tone(i: int) -> Color:
	return GROOVE if _solid[i] > 0.75 else SCRAPE


func _fade(step: float) -> void:
	_wait = step
	shown = 0
	for i in LINES:
		if _ages[i] < 0.0:
			continue
		_ages[i] += step if player.ice else step * 15.0
		if _ages[i] >= LASTS:
			_ages[i] = -1.0
			_lines.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
			continue
		shown += 1
		_lines.multimesh.set_instance_color(i, Color(_tone(i), _solid[i] * (1.0 - smoothstep(0.4, 1.0, _ages[i] / LASTS))))
