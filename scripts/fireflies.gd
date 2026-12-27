class_name Fireflies
extends MultiMeshInstance3D
## Little glowing bugs that drift around the camper at night, most of all by the pond and the trees.
## They come out when night has fallen and go to bed before dawn.

const MANY := 64
const FAR := 19.0  # further off than this they come back somewhere closer
const LAMPS := 4  # the closest few really light up the grass
const GREEN := Color(0.80, 1.0, 0.32)
const AMBER := Color(1.0, 0.82, 0.30)

var terrain: Terrain
var player: Player
var builder: Builder
var day: DayNight
var pond: GPUParticles3D  # the small ones that stay over the water
var lit := 0  # how many are glowing right now (used by the automatic test)

var _homes := PackedVector3Array()
var _ages := PackedFloat32Array()  # since each one arrived, so it fades in
var _lamps: Array[OmniLight3D] = []
var _time := 0.0


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.42
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _glow()
	m.disable_fog = true
	quad.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MANY
	multimesh.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_homes.resize(MANY)
	_ages.resize(MANY)
	for i in MANY:
		_homes[i] = Vector3.INF
	for i in LAMPS:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 2.4
		lamp.light_color = GREEN
		lamp.light_energy = 0.0
		add_child(lamp)
		_lamps.append(lamp)
	visible = false


## A bright middle with a wide soft halo.
func _glow() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.10, 0.20, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 0.85, 1), Color(1, 1, 0.8, 1), Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


func _process(delta: float) -> void:
	var dark := day.bugs_out()
	visible = dark > 0.0
	pond.visible = visible
	pond.amount_ratio = maxf(dark, 0.05)
	lit = 0
	if not visible:
		return
	_time += delta
	var here := player.position
	var closest: Array = []
	for i in MANY:
		if _homes[i] == Vector3.INF or Vector2(_homes[i].x - here.x, _homes[i].z - here.z).length_squared() > FAR * FAR:
			_settle(i, here)
		_ages[i] += delta
		var p := _homes[i] + Vector3(sin(_time * 0.31 + i * 1.7) * 1.1 + sin(_time * 0.83 + i) * 0.3,
				sin(_time * 0.47 + i * 2.3) * 0.35 + sin(_time * 1.3 + i * 0.7) * 0.08, cos(_time * 0.27 + i * 2.1) * 1.1 + cos(_time * 0.71 + i) * 0.3)
		# Each glows slowly in its own time, with a rest in between; the later it gets, the more come out.
		var out := clampf(dark * 1.5 - float(i % 8) / 16.0, 0.0, 1.0)
		var glow := smoothstep(0.05, 0.75, sin(_time * (0.9 + (i % 5) * 0.12) + i * 2.6)) * out * minf(_ages[i], 1.0)
		if _homes[i].y < -50.0:
			glow = 0.0
		if glow > 0.05:
			lit += 1
			closest.append([p.distance_squared_to(here), p, glow, i])
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.75 + (i % 4) * 0.13)), p))
		multimesh.set_instance_color(i, (AMBER if i % 4 == 0 else GREEN) * Color(glow, glow, glow, 1.0))
	closest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in LAMPS:
		var lamp := _lamps[k]
		var has: bool = k < closest.size() and closest[k][0] < 100.0
		if has:
			# Follows one bug, and only jumps to another while it's dim.
			if lamp.light_energy < 0.03 or lamp.position.distance_squared_to(closest[k][1]) < 0.2:
				lamp.position = closest[k][1]
				lamp.light_energy = lerpf(lamp.light_energy, closest[k][2] * 0.55, 1.0 - exp(-6.0 * delta))
				continue
		lamp.light_energy = maxf(lamp.light_energy - delta * 1.5, 0.0)


## A new home nearby: over grass, never indoors, and rather by the pond if that's close.
func _settle(i: int, here: Vector3) -> void:
	_ages[i] = 0.0
	var spot := Vector2.from_angle(randf() * TAU) * sqrt(randf_range(4.0, FAR * FAR * 0.8))
	var at := Vector2(here.x, here.z) + spot
	if i % 3 == 0 and at.distance_to(Terrain.POND) < Terrain.POND_RADIUS + 9.4:
		at = Terrain.POND + Vector2.from_angle(randf() * TAU) * (Terrain.POND_RADIUS + randf_range(-1.5, 1.8))
	_homes[i] = Vector3(at.x, maxf(terrain.height(at.x, at.y), -0.3) + randf_range(0.5, 1.7), at.y)
	if builder.indoors(_homes[i]) or at.length() < 2.0:
		_homes[i].y = -100.0  # not this time: hidden until the camper has moved on
