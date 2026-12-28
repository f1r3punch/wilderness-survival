class_name Footsteps
extends Node3D
## What her feet do to the ground: prints in snow, sand and mud that slowly fill in again, and a puff of
## powder, a kick of sand, a few blades of grass, dust or a splash, whichever suits what she's walking on.

const PRINTS := 110  # the oldest are used again
const LASTS := {"snow": 55.0, "sand": 22.0, "mud": 16.0}  # seconds until a print is gone
const INKS := {"snow": Color(0.92, 0.96, 1.0, 1.0), "sand": Color(0.80, 0.62, 0.40, 0.55), "mud": Color(0.34, 0.25, 0.17, 0.60)}

var player: Player
var terrain: Terrain
var weather: Weather
var shown := 0  # prints to be seen just now (used by the automatic test)
var last := ""  # what the last step kicked up

var _prints := MultiMeshInstance3D.new()
var _ages := PackedFloat32Array()
var _sorts := PackedStringArray()
var _next := 0
var _wait := 0.0
var _puffs := {}  # name -> its three emitters, used in turn
var _turn := 0
static var _sole: ImageTexture


func _ready() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.20, 0.38)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _print()
	m.roughness = 1.0
	m.render_priority = -1
	quad.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = PRINTS
	mm.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	_prints.multimesh = mm
	_prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_prints)
	_ages.resize(PRINTS)
	_sorts.resize(PRINTS)
	for i in PRINTS:
		_ages[i] = -1.0
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	# many, size, lasts, colour, how solid, up to this fast, how wide, weight
	_puffs["snow"] = _kick(14, 0.34, 0.85, Color(0.97, 0.98, 1.0), 0.80, 1.15, 62.0, -1.3)
	_puffs["clods"] = _kick(14, 0.07, 0.55, Color(0.93, 0.96, 1.0), 1.0, 2.0, 48.0, -7.5)
	_puffs["sand"] = _kick(12, 0.050, 0.50, Color(0.80, 0.66, 0.44), 1.0, 1.7, 55.0, -7.5)
	_puffs["dust"] = _kick(7, 0.32, 0.70, Color(0.72, 0.60, 0.42), 0.42, 0.8, 65.0, 0.25)
	_puffs["grass"] = _kick(7, 0.050, 0.60, Color(0.42, 0.58, 0.22), 1.0, 1.9, 45.0, -6.0)
	_puffs["drops"] = _kick(9, 0.045, 0.45, Color(0.82, 0.92, 1.0), 0.85, 1.7, 58.0, -7.5)
	_puffs["ring"] = _rings()


## The mark of one foot: pressed in and shaded at the toe end, with a pale rim where the ground was pushed up.
func _print() -> ImageTexture:
	if _sole:
		return _sole
	var image := Image.create(48, 96, true, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 48:
			var p := Vector2((x + 0.5) / 48.0 * 2.0 - 1.0, (y + 0.5) / 96.0 * 2.0 - 1.0)
			# Rounder at the ball, narrower at the heel, and pinched between them.
			var ball := Vector2(p.x / 0.72, (p.y + 0.32) / 0.50).length()
			var heel := Vector2(p.x / 0.52, (p.y - 0.50) / 0.34).length()
			var arch := maxf(absf(p.x) / 0.44, absf(p.y - 0.15) / 0.40)
			var d := minf(minf(ball, heel), arch * 1.02)
			var pressed := smoothstep(1.04, 0.86, d)
			var rim := smoothstep(1.34, 1.10, d) * (1.0 - pressed)
			var shade := lerpf(0.30, 0.52, clampf(p.y * 0.5 + 0.5 + p.x * 0.15, 0.0, 1.0))
			var c := Color(shade * 0.86, shade * 1.0, shade * 1.30) * pressed + Color(1.0, 1.0, 1.0) * rim
			var a := maxf(pressed * 0.92, rim * 0.42)
			var all := maxf(pressed + rim, 0.001)
			image.set_pixel(x, y, Color(c.r / all, c.g / all, c.b / all, a))
	image.generate_mipmaps()
	_sole = ImageTexture.create_from_image(image)
	return _sole


func _kick(many: int, size: float, lasts: float, color: Color, solid: float, fast: float, wide: float, weight: float) -> Array[GPUParticles3D]:
	var out: Array[GPUParticles3D] = []
	for i in 3:
		var p := Make.particles(many, lasts, size, PackedColorArray([Color(color, solid), Color(color, solid * 0.8), Color(color, 0.0)]), false)
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 0.95
		p.preprocess = 0.0
		p.local_coords = false
		p.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 3, 4))
		var proc: ParticleProcessMaterial = p.process_material
		proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		proc.emission_sphere_radius = 0.06
		proc.spread = wide
		proc.initial_velocity_min = fast * 0.35
		proc.initial_velocity_max = fast
		proc.gravity = Vector3(0, weight, 0)
		proc.scale_min = 0.45
		if size > 0.2:  # clouds spread as they go
			var grows := Curve.new()
			grows.add_point(Vector2(0, 0.45))
			grows.add_point(Vector2(1, 1.0))
			var how := CurveTexture.new()
			how.curve = grows
			proc.scale_curve = how
			proc.damping_min = 0.8
			proc.damping_max = 1.4
		add_child(p)
		out.append(p)
	return out


## A ring that spreads over the water round each step.
func _rings() -> Array[GPUParticles3D]:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 0.78, 0.92, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	var out: Array[GPUParticles3D] = _kick(1, 1.0, 1.1, Color(0.90, 0.97, 1.0), 0.55, 0.0, 0.0, 0.0)
	for p in out:
		var flat := PlaneMesh.new()
		flat.size = Vector2(1.25, 1.25)
		var m: StandardMaterial3D = (p.draw_pass_1 as QuadMesh).material
		m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		m.albedo_texture = t
		flat.material = m
		p.draw_pass_1 = flat
		var proc: ParticleProcessMaterial = p.process_material
		proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
		proc.scale_min = 1.0
	return out


func _burst(sort: String, at: Vector3, much := 1.0, way := Vector3.UP) -> void:
	var p: GPUParticles3D = _puffs[sort][_turn % 3]
	p.position = at
	p.amount_ratio = clampf(much, 0.05, 1.0)
	(p.process_material as ParticleProcessMaterial).direction = way
	p.restart()
	last = sort


## Splashes and rings round her as she swims: one stroke, or `hard` 1 for falling in.
func swim(hard: float) -> void:
	_turn += 1
	var way := Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y))
	var at := Vector3(player.position.x, Terrain.WATER_LEVEL, player.position.z) + way * (0.0 if hard > 0.9 else 0.35)
	if hard > 0.3:
		_burst("drops", at + Vector3(0, 0.04, 0), hard)
	_burst("ring", at + Vector3(0, 0.03, 0))


## One foot comes down. `ground` is from Player.ground_kind().
func step(ground: String, running: bool, side: String) -> void:
	_turn += 1
	var way := Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y))
	var foot := player.body.foot(side)
	var at := Vector3(foot.x, player.position.y, foot.z)
	var hard := 1.0 if running else 0.45
	var kicked := (Vector3.UP * 1.2 - way).normalized()  # back and up, off the toes
	if ground == "water":
		var top := _water_at(at)
		_burst("drops", Vector3(at.x, top + 0.03, at.z), hard)
		_burst("ring", Vector3(at.x, top + 0.02, at.z))
		return
	if ground == "wood":
		if running:
			_burst("dust", at + Vector3(0, 0.03, 0), 0.2)
		return
	if player.indoors():
		return
	var icy := ground == "stone" and player.on_ice()
	if not icy:
		at.y = terrain.height(at.x, at.z)
	if weather.snow > 0.35 and ground != "stone":
		_mark("snow", at, way, side)
		_burst("clods", at + Vector3(0, 0.04, 0), hard, kicked)
		_burst("snow", at + Vector3(0, 0.05, 0), hard * weather.snow)
		return
	if icy or (weather.snow > 0.35 and ground == "stone"):
		if weather.snow > 0.35:
			_burst("snow", at + Vector3(0, 0.05, 0), hard * 0.5)
		return
	var muddy := weather.wet > 0.5
	match ground:
		"sand":
			_mark("sand", at, way, side)
			_burst("sand", at + Vector3(0, 0.03, 0), hard, kicked)
		"dirt":
			if muddy:
				_mark("mud", at, way, side)
				_burst("drops", at + Vector3(0, 0.03, 0), hard * 0.8)
			else:
				_burst("dust", at + Vector3(0, 0.05, 0), hard)
		"grass":
			if muddy:
				_burst("drops", at + Vector3(0, 0.05, 0), hard * 0.6)
			if running:
				_burst("grass", at + Vector3(0, 0.05, 0), 0.8, kicked)
		"stone":
			if running and not muddy:
				_burst("dust", at + Vector3(0, 0.04, 0), 0.4)


## Both feet at once, after a jump.
func land(ground: String) -> void:
	step(ground, true, "l")
	step(ground, true, "r")


func _water_at(at: Vector3) -> float:
	if terrain.pond_distance(at.x, at.z) < Terrain.POND_RADIUS + 0.6:
		return Terrain.WATER_LEVEL
	return terrain.river_at(at.x, at.z).y


func _mark(sort: String, at: Vector3, way: Vector3, side: String) -> void:
	var e := 0.12
	var up := Vector3(terrain.height(at.x - e, at.z) - terrain.height(at.x + e, at.z), 2.0 * e, terrain.height(at.x, at.z - e) - terrain.height(at.x, at.z + e)).normalized()
	var ahead := way.rotated(Vector3.UP, 0.12 if side == "l" else -0.12)
	ahead = (ahead - up * ahead.dot(up)).normalized()
	var turned := Basis(up.cross(-ahead), up, -ahead)
	_prints.multimesh.set_instance_transform(_next, Transform3D(turned, at + up * 0.032))
	_ages[_next] = 0.0
	_sorts[_next] = sort
	_ink(_next)
	_next = (_next + 1) % PRINTS


func _ink(i: int) -> void:
	var c: Color = INKS[_sorts[i]]
	c.a *= 1.0 - smoothstep(0.45, 1.0, _ages[i] / float(LASTS[_sorts[i]]))
	_prints.multimesh.set_instance_color(i, c)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	shown = 0
	var fresh := weather.strength if weather.falling == "snow" else 0.0  # new snow fills them in
	for i in PRINTS:
		if _ages[i] < 0.0:
			continue
		var gone := _sorts[i] == "snow" and weather.snow < 0.25  # melted
		_ages[i] += 0.25 * (1.0 + 1.6 * fresh + (12.0 if gone else 0.0))
		if _ages[i] >= float(LASTS[_sorts[i]]):
			_ages[i] = -1.0
			_prints.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
			continue
		shown += 1
		_ink(i)
