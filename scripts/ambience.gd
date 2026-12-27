class_name Ambience
extends Node3D
## The small things that make the forest feel alive: sunbeams and mist in the morning, petals, leaves and
## pollen on the wind, butterflies and dragonflies, splashing rain and powder blowing over the snow.
## Everything follows the camper about, and what isn't wanted just now is switched off and costs nothing.

const BEAMS := 24
const BEAM_FAR := 17.0
const PATCHES := 12  # of mist, over the grass
const FLIERS := 14  # butterflies
const DARTERS := 5  # dragonflies
const SPLASHES := 80
const WINGS: Array[Color] = [Color(1.0, 0.62, 0.16), Color(0.98, 0.95, 0.86), Color(0.45, 0.66, 1.0), Color(1.0, 0.84, 0.25), Color(0.92, 0.50, 0.78)]
const GLASS: Array[Color] = [Color(0.25, 0.75, 0.95), Color(0.30, 0.85, 0.55), Color(0.85, 0.35, 0.40)]

var player: Player
var terrain: Terrain
var weather: Weather
var day: DayNight
var builder: Builder
var scenery: Scenery

var beams := 0.0  # how strong each thing is just now, 0 to 1 (used by the automatic test too)
var mist := 0.0
var petals := 0.0
var leaves := 0.0
var pollen := 0.0
var wings := 0.0
var splashes := 0.0
var powder := 0.0

var _time := 0.0
var _beams: MultiMeshInstance3D
var _beam_paint: ShaderMaterial
var _beam_at := PackedVector3Array()
var _beam_age := PackedFloat32Array()
var _mist: MultiMeshInstance3D
var _mist_paint: ShaderMaterial
var _mist_at := PackedVector3Array()
var _mist_age := PackedFloat32Array()
var _petals: GPUParticles3D
var _leaves: GPUParticles3D
var _pollen: GPUParticles3D
var _powder: GPUParticles3D
var _paints: Array[ShaderMaterial] = []
var _pollen_paint: StandardMaterial3D
var _powder_paint: StandardMaterial3D
var _fliers: MultiMeshInstance3D
var _flowers := PackedVector3Array()
var _flies: Array[Dictionary] = []
var _rain: MultiMeshInstance3D
var _drop_age := PackedFloat32Array()
var _drop_at := PackedVector3Array()


func _ready() -> void:
	_make_beams()
	_make_mist()
	_petals = _drift(130, 9.0, Vector2(0.125, 0.125), 0.0, [Color(1.0, 0.72, 0.82), Color(1.0, 0.88, 0.93), Color(0.98, 0.62, 0.76)], Vector2(0.55, 0.95))
	_leaves = _drift(110, 7.5, Vector2(0.22, 0.22), 1.0, [Color(0.86, 0.42, 0.10), Color(0.92, 0.66, 0.16), Color(0.70, 0.22, 0.10)], Vector2(0.75, 1.25))
	_make_pollen()
	_make_powder()
	_make_wings()
	_make_splashes()


func _many(count: int, mesh: Mesh, paint: Material, data := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = data
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = paint
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visible = false
	add_child(out)
	return out


func _shader(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % file)
	return m


func _process(delta: float) -> void:
	_time += delta
	var t := day.time
	var clear := 1.0 - smoothstep(0.05, 0.45, day.clouds)
	var light := 1.0 - day.darkness()
	var year := weather.year()
	var here := player.position
	# Low sun, morning and evening, with a little left over at midday.
	var low := smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.17, 0.30, t)) + smoothstep(0.44, 0.56, t) * (1.0 - smoothstep(0.645, 0.695, t))
	var noon := smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.62, 0.69, t))
	beams = clear * maxf(low, noon * 0.28)
	mist = (smoothstep(0.93, 0.99, t) if t > 0.5 else 1.0 - smoothstep(0.08, 0.20, t)) * lerpf(1.0, 0.55, day.clouds)
	petals = _season(year, 0.0) * light * (1.0 - 0.7 * day.clouds)
	leaves = _season(year, 2.0) * lerpf(0.45, 1.0, light)
	pollen = _season(year, 1.0) * clear * (1.0 - smoothstep(0.62, 0.72, t)) * smoothstep(0.0, 0.05, t)
	wings = (1.0 - smoothstep(0.10, 0.30, day.clouds)) * (1.0 - smoothstep(0.25, 0.5, day.chill)) * smoothstep(0.03, 0.08, t) * (1.0 - smoothstep(0.60, 0.68, t))
	splashes = weather.strength if weather._last == "rain" else 0.0
	powder = smoothstep(0.45, 0.8, weather.snow) * (0.35 + 0.65 * maxf(sin(_time * 0.31) * sin(_time * 0.17 + 1.0), 0.0))
	_move_beams(delta, here)
	_move_mist(delta, here)
	var inside := builder.indoors(here)
	for each: Array in [[_petals, petals, 5.0], [_leaves, leaves, 6.0], [_pollen, pollen, 1.6], [_powder, 0.0 if inside else powder, 0.35]]:
		var p: GPUParticles3D = each[0]
		p.emitting = each[1] > 0.04
		p.visible = p.emitting or p.visible and each[1] > 0.0
		p.amount_ratio = clampf(each[1], 0.05, 1.0)
		p.position = here + Vector3(-1.5 if each[2] > 2.0 else 0.0, each[2], 0)
	var bright := lerpf(1.0, 0.24, day.darkness()) * lerpf(1.0, 0.75, day.clouds)
	for paint in _paints:
		paint.set_shader_parameter("light", bright)
	terrain.glitter(lerpf(1.3, 0.30, day.darkness()) * lerpf(1.0, 0.35, day.clouds))
	_powder_paint.albedo_color = Color(0.95, 0.97, 1.0, 1.0) * Color(bright, bright, bright, 1.0)
	_move_wings(delta, here)
	_move_splashes(delta, here)


## 1 in the middle of this season, and fading in and out at both ends of it.
func _season(year: float, which: float) -> float:
	var at := fposmod(year - which + 2.0, 4.0) - 2.0
	return smoothstep(-0.12, 0.08, at) * (1.0 - smoothstep(0.82, 1.0, at))


# ---- sunbeams

func _make_beams() -> void:
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0, 0.5, 0)
	_beam_paint = _shader("sunbeam")
	_beams = _many(BEAMS, quad, _beam_paint)
	_beam_at.resize(BEAMS)
	_beam_age.resize(BEAMS)
	for i in BEAMS:
		_beam_at[i] = Vector3.INF


func _move_beams(delta: float, here: Vector3) -> void:
	_beams.visible = beams > 0.01
	if not _beams.visible:
		return
	_beam_paint.set_shader_parameter("strength", beams)
	_beam_paint.set_shader_parameter("toward", day.sun_way())
	_beam_paint.set_shader_parameter("tint", day.sun_color())
	var trees: Array[Harvestable] = []
	for i in BEAMS:
		if _beam_at[i] == Vector3.INF or Vector2(_beam_at[i].x - here.x, _beam_at[i].z - here.z).length() > BEAM_FAR:
			if trees.is_empty():
				trees = scenery.near(here.x, here.z, 2).filter(func(h: Harvestable) -> bool: return h.kind == "tree" and h.alive and h.position.distance_to(here) < BEAM_FAR - 2.0)
			if trees.is_empty():
				_beam_at[i] = here + Vector3(0, -60, 0)
			else:
				# Just past a tree, where the light comes down beside its branches.
				var by: Harvestable = trees.pick_random()
				var spot := by.position + Vector3(randf_range(-2.6, 2.6), 0, randf_range(-2.6, 2.6))
				_beam_at[i] = Vector3(spot.x, terrain.height(spot.x, spot.z) - 0.1, spot.z)
				if builder.indoors(_beam_at[i]):
					_beam_at[i].y = -60.0
			_beam_age[i] = 0.0
			var wide := randf_range(1.2, 2.8)
			_beams.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, randf_range(8.0, 11.0), 1)), _beam_at[i]))
			_beams.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
		_beam_age[i] += delta
		var edge := 1.0 - smoothstep(BEAM_FAR - 5.0, BEAM_FAR, Vector2(_beam_at[i].x - here.x, _beam_at[i].z - here.z).length())
		var breath := 0.62 + 0.38 * sin(_time * (0.22 + (i % 5) * 0.05) + i * 2.4)
		_beams.multimesh.set_instance_color(i, Color(1, 1, 1, breath * edge * minf(_beam_age[i] * 0.5, 1.0)))


# ---- mist

func _make_mist() -> void:
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE
	_mist_paint = _shader("mist")
	_mist = _many(PATCHES + 4, flat, _mist_paint)
	_mist_at.resize(PATCHES)
	_mist_age.resize(PATCHES)
	for i in PATCHES:
		_mist_at[i] = Vector3.INF
	# Four thin layers over the pond, so it has some depth.
	for k in 4:
		var wide := Terrain.POND_RADIUS * 2.0 + [5.0, 4.2, 3.0, 1.5][k] as float
		_mist.multimesh.set_instance_transform(PATCHES + k, Transform3D(Basis.from_scale(Vector3(wide, 1, wide)), Vector3(Terrain.POND.x, Terrain.WATER_LEVEL + 0.30 + k * 0.22, Terrain.POND.y)))
		_mist.multimesh.set_instance_custom_data(PATCHES + k, Color(k * 0.21, 0, 0, 0))
		_mist.multimesh.set_instance_color(PATCHES + k, Color(1, 1, 1, [0.75, 0.65, 0.50, 0.35][k]))


func _move_mist(delta: float, here: Vector3) -> void:
	_mist.visible = mist > 0.01
	if not _mist.visible:
		return
	_mist_paint.set_shader_parameter("strength", mist)
	_mist_paint.set_shader_parameter("tint", day.haze().lerp(Color(1, 1, 1), 0.35))
	for i in PATCHES:
		if _mist_at[i] == Vector3.INF or Vector2(_mist_at[i].x - here.x, _mist_at[i].z - here.z).length() > 20.0:
			# The lowest of a few places: mist lies in the dips.
			var best := Vector3.INF
			for k in 5:
				var spot := Vector2(here.x, here.z) + Vector2.from_angle(randf() * TAU) * sqrt(randf_range(9.0, 340.0))
				var h := terrain.height(spot.x, spot.y)
				if h < best.y and spot.length() > 5.5:
					best = Vector3(spot.x, h, spot.y)
			if best == Vector3.INF or builder.structures.any(func(s: Structure) -> bool: return s.slot() == "floor" and s.position.distance_to(best) < 5.5):
				continue
			_mist_at[i] = best
			_mist_age[i] = 0.0
			var wide := randf_range(5.5, 9.0)
			_mist.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(wide, 1, wide * 0.65)), best + Vector3(0, randf_range(0.35, 0.6), 0)))
			_mist.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
		_mist_age[i] += delta
		var edge := 1.0 - smoothstep(14.0, 20.0, Vector2(_mist_at[i].x - here.x, _mist_at[i].z - here.z).length())
		_mist.multimesh.set_instance_color(i, Color(1, 1, 1, 0.50 * edge * minf(_mist_age[i] * 0.3, 1.0)))


# ---- on the wind

func _drift(many: int, lasts: float, size: Vector2, leaf: float, colors: Array, falls: Vector2) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = many
	p.lifetime = lasts
	p.preprocess = lasts
	p.local_coords = false
	p.emitting = false
	p.visible = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-24, -16, -24), Vector3(48, 26, 48))
	var how := _shader("drift")
	how.set_shader_parameter("fall", falls)
	how.set_shader_parameter("swing", 0.5 if leaf < 0.5 else 0.8)
	p.process_material = how
	var paint := _shader("petal")
	paint.set_shader_parameter("leaf", leaf)
	for i in 3:
		paint.set_shader_parameter("color_%d" % (i + 1), colors[i])
	_paints.append(paint)
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = paint
	p.draw_pass_1 = quad
	add_child(p)
	return p


func _soft(many: int, lasts: float, size: float, colors: PackedColorArray, box: Vector3, glow: bool) -> GPUParticles3D:
	var p := Make.particles(many, lasts, size, colors, glow)
	p.local_coords = false
	p.emitting = false
	p.visible = false
	p.visibility_aabb = AABB(Vector3(-24, -10, -24), Vector3(48, 20, 48))
	var proc: ParticleProcessMaterial = p.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = box
	add_child(p)
	return p


func _make_pollen() -> void:
	_pollen = _soft(70, 7.0, 0.075, PackedColorArray([Color(1.0, 0.92, 0.55, 0.0), Color(1.0, 0.93, 0.60, 0.75), Color(1.0, 0.90, 0.50, 0.55), Color(1.0, 0.92, 0.55, 0.0)]), Vector3(13, 1.5, 13), true)
	var proc: ParticleProcessMaterial = _pollen.process_material
	proc.direction = Vector3(1, 0.25, 0.4)
	proc.spread = 50.0
	proc.initial_velocity_min = 0.10
	proc.initial_velocity_max = 0.38
	proc.gravity = Vector3(0, 0.012, 0)
	proc.turbulence_enabled = true
	proc.turbulence_noise_strength = 0.5
	proc.turbulence_noise_scale = 3.0
	proc.turbulence_influence_min = 0.02
	proc.turbulence_influence_max = 0.06


func _make_powder() -> void:
	_powder = _soft(60, 2.4, 0.85, PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.20), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0.0)]), Vector3(14, 0.45, 14), false)
	_powder_paint = (_powder.draw_pass_1 as QuadMesh).material
	var proc: ParticleProcessMaterial = _powder.process_material
	proc.direction = Vector3(0.93, 0.05, 0.36)
	proc.spread = 9.0
	proc.initial_velocity_min = 1.8
	proc.initial_velocity_max = 3.6
	proc.gravity = Vector3(0, -0.05, 0)


# ---- wings

func _make_wings() -> void:
	# Two wings side by side, lying flat; the shader folds them and paints them.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_normal(Vector3.UP)
			st.set_uv(corner)
			st.add_vertex(Vector3(side * corner.x, 0, 0.5 - corner.y))
	var paint := _shader("wings")
	_paints.append(paint)
	_fliers = _many(FLIERS + DARTERS, st.commit(), paint)
	for flower in get_tree().get_nodes_in_group("flowers"):
		if flower is MultiMeshInstance3D:
			var mm: MultiMesh = flower.multimesh
			for i in mm.instance_count:
				_flowers.append(mm.get_instance_transform(i).origin)
	for i in FLIERS + DARTERS:
		_flies.append({"at": Vector3.INF, "to": Vector3.ZERO, "speed": Vector3.ZERO, "wait": 0.0, "out": 0.0, "sits": false})
		_fliers.multimesh.set_instance_color(i, WINGS[i % WINGS.size()] if i < FLIERS else GLASS[i % GLASS.size()])


## Somewhere to go: a flower not too far off, or for a dragonfly a place over the pond.
func _next_stop(i: int, from: Vector3, reach: float) -> Vector3:
	if i >= FLIERS:
		var over := Terrain.POND + Vector2.from_angle(randf() * TAU) * randf_range(1.0, Terrain.POND_RADIUS + 0.9)
		return Vector3(over.x, Terrain.WATER_LEVEL + randf_range(0.45, 1.15), over.y)
	var best := Vector3.INF
	for k in 24:
		if _flowers.is_empty():
			break
		var f := _flowers[randi() % _flowers.size()]
		if f.distance_to(from) < reach and not builder.indoors(f):
			best = f
			break
	return best


func _move_wings(delta: float, here: Vector3) -> void:
	_fliers.visible = wings > 0.01
	if not _fliers.visible:
		return
	for i in _flies.size():
		var f := _flies[i]
		var darts := i >= FLIERS
		var at: Vector3 = f["at"]
		if at == Vector3.INF or at.distance_to(here) > (30.0 if darts else 20.0):
			f["wait"] -= delta
			if f["wait"] > 0.0 or (darts and Vector2(here.x, here.z).distance_to(Terrain.POND) > 24.0):
				_fliers.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -60, 0)))
				f["at"] = Vector3.INF
				continue
			at = _next_stop(i, here, 15.0)
			if at == Vector3.INF:
				f["wait"] = randf_range(0.5, 1.5)
				continue
			at.y += 0.4
			f["to"] = at
			f["speed"] = Vector3.ZERO
			f["out"] = 0.0
			f["sits"] = false
			f["wait"] = randf_range(0.0, 2.0)
		f["out"] = minf(f["out"] + delta * 0.8, 1.0)
		f["wait"] -= delta
		var scared := not darts and at.distance_to(here + Vector3(0, 0.6, 0)) < 1.5
		if f["wait"] <= 0.0 or (scared and f["sits"]):
			f["sits"] = false
			var next := _next_stop(i, at, 9.0)
			f["to"] = next if next != Vector3.INF else at + Vector3(randf_range(-2, 2), 0.4, randf_range(-2, 2))
			f["wait"] = randf_range(0.7, 2.2) if darts else randf_range(4.0, 9.0)
		var speed: Vector3 = f["speed"]
		if not f["sits"]:
			var to: Vector3 = f["to"]
			var gap := to - at
			if darts:
				speed = speed.lerp(gap.limit_length(1.0) * 4.6, 1.0 - exp(-7.0 * delta))
				speed += Vector3(0, sin(_time * 5.0 + i) * 0.10, 0) * delta
			else:
				# In loops and dips, never straight there.
				var wander := Vector3(sin(_time * 2.3 + i * 1.9), sin(_time * 3.7 + i * 2.7) * 0.9, cos(_time * 1.9 + i * 3.1)) * minf(gap.length() * 0.8, 1.0)
				var aim := gap.limit_length(1.0) * 1.15 + wander * 0.85 + Vector3(0, 0.55 if gap.length() > 1.2 else 0.0, 0)
				if scared:
					aim += (at - here).normalized() * 1.6 + Vector3(0, 0.8, 0)
				speed = speed.lerp(aim, 1.0 - exp(-3.2 * delta))
				if gap.length() < 0.10 and not scared:
					f["sits"] = true
					at = to + Vector3(0, 0.05, 0)
					speed = Vector3.ZERO
			at += speed * delta
			at.y = maxf(at.y, terrain.height(at.x, at.z) + 0.12)
		f["at"] = at
		f["speed"] = speed
		var way := Vector2(speed.x, speed.z)
		if way.length() > 0.12:
			f["turn"] = lerp_angle(f.get("turn", 0.0), atan2(way.x, way.y), 1.0 - exp(-8.0 * delta))
		var size: float = (0.145 if darts else 0.125 + (i % 3) * 0.018) * maxf(f["out"] * wings, 0.01)
		_fliers.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, f.get("turn", i * 1.3)).scaled(Vector3.ONE * size), at))
		# how it beats: phase, speed, how far, and 1 for a dragonfly
		_fliers.multimesh.set_instance_custom_data(i, Color(i * 0.7, 60.0 if darts else 2.2 if f["sits"] else 17.0, 0.35 if darts else 1.0, 1.0 if darts else 0.0))


# ---- rain landing

func _make_splashes() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.24, 0.17)
	quad.center_offset = Vector3(0, 0.075, 0)
	var paint := _shader("splash")
	_paints.append(paint)
	_rain = _many(SPLASHES, quad, paint)
	_drop_age.resize(SPLASHES)
	_drop_at.resize(SPLASHES)
	for i in SPLASHES:
		_drop_age[i] = randf()


func _move_splashes(delta: float, here: Vector3) -> void:
	_rain.visible = splashes > 0.05
	if not _rain.visible:
		return
	for i in SPLASHES:
		_drop_age[i] += delta * 3.6
		if _drop_age[i] >= 1.0:
			_drop_age[i] = randf_range(-0.6, 0.0) - (1.0 - splashes) * 1.5
			var spot := Vector2(here.x, here.z) + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 12.0
			var ground := terrain.height(spot.x, spot.y)
			if terrain.pond_distance(spot.x, spot.y) < Terrain.POND_RADIUS:
				ground = maxf(ground, Terrain.WATER_LEVEL)
			var r := terrain.river_at(spot.x, spot.y)
			if r.x < r.z:
				ground = maxf(ground, r.y)
			_drop_at[i] = Vector3(spot.x, ground, spot.y)
			if is_finite(builder.floor_height(spot.x, spot.y)):
				_drop_at[i].y = -60.0
			_rain.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * randf_range(0.7, 1.25)), _drop_at[i]))
		_rain.multimesh.set_instance_custom_data(i, Color(clampf(_drop_age[i], 0.0, 1.0), i * 0.37, 0, 0))
