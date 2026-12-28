class_name River
extends Node3D
## The visible water: stream on the clifftop, the waterfall, and the river in and out of the pond.
## Terrain decides where the river runs and digs its channel; this draws it.

const SHADER := preload("res://shaders/river.gdshader")

var terrain: Terrain
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77
	_top_stream()
	_waterfall()
	_ribbon(terrain.inflow, false)
	_ribbon(terrain.outflow, true)
	_cliff_rocks()
	_mist()


func _material(speed: float, steepness := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("steepness", steepness)
	m.render_priority = 1  # draw over the pond where they meet
	return m


## Builds a strip from rows of {"at": Array[Vector3], "along": metres, "foam": 0-1, "fade": 0-1}.
func _strip(rows: Array[Dictionary], material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: int = rows[0]["at"].size()
	for row in rows:
		var at: Array = row["at"]
		var width: float = (at[0] as Vector3).distance_to(at[columns - 1])
		for c in columns:
			st.set_color(Color(row["foam"], 0, 0, row["fade"]))
			st.set_uv(Vector2((float(c) / (columns - 1) - 0.5) * width, row["along"]))
			st.add_vertex(at[c])
	for r in rows.size() - 1:
		for c in columns - 1:
			var a := r * columns + c
			for index in [a, a + 1, a + columns, a + 1, a + columns + 1, a + columns]:
				st.add_index(index)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _ribbon(path: PackedVector2Array, leaving: bool) -> void:
	var rows: Array[Dictionary] = []
	var along := 0.0
	for i in path.size():
		var t := float(i) / (path.size() - 1)
		var before := path[maxi(i - 1, 0)]
		var after := path[mini(i + 1, path.size() - 1)]
		var side := (after - before).normalized().orthogonal()
		if i > 0:
			along += path[i].distance_to(path[i - 1])
		var half := terrain.half_width(t, leaving) + 0.35
		var y := terrain.level(t, leaving)
		var at: Array[Vector3] = []
		for k in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var p: Vector2 = path[i] + side * half * k
			at.append(Vector3(p.x, y, p.y))
		# Fade out inside the pond so there is no visible seam.
		var pond := path[i].distance_to(Terrain.POND)
		var fade := smoothstep(Terrain.POND_RADIUS - 1.4, Terrain.POND_RADIUS - 0.1, pond)
		var foam := 0.0 if leaving else 1.0 - smoothstep(0.0, 0.4, t)
		rows.append({"at": at, "along": along, "foam": foam, "fade": fade})
	_strip(rows, _material(1.3))


func _top_stream() -> void:
	var rows: Array[Dictionary] = []
	var stops: Array[float] = []
	var start := 99.0 if Land.number == 0 else 180.0
	for i in 162 if Land.number == 0 else 297:
		stops.append(start - i * 0.6)
	stops.append_array([1.9, 1.6, 1.25])  # tucks under the top of the falls
	for u in stops:
		var y := terrain.top_level(u)
		var at: Array[Vector3] = []
		for k in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			at.append(terrain.cliff_point(u, terrain.top_bend(u) + k * (Terrain.TOP_HALF + 0.3), y))
		rows.append({"at": at, "along": start - u, "foam": 1.0 - smoothstep(1.4, 3.0, u), "fade": 1.0})
	_strip(rows, _material(1.6))


func _waterfall() -> void:
	for sheet in 2:
		var rows: Array[Dictionary] = []
		var top := terrain.top_level(1.4)
		var along := 0.0
		var last := Vector2(1.5, top)
		for i in 19:
			var t := i / 18.0
			var u := 1.5 - 2.0 * t - sheet * 0.12
			var y := top - (top + 0.15) * t * t + 0.02
			along += Vector2(u, y).distance_to(last)
			last = Vector2(u, y)
			var half := (Terrain.TOP_HALF + 0.15 + t * 0.35) * (1.0 - sheet * 0.35)
			var at: Array[Vector3] = []
			for c in 9:
				var k := c / 4.0 - 1.0
				# Middle bulges toward the viewer so it reads as a solid column of water.
				at.append(terrain.cliff_point(u - (1.0 - k * k) * 0.22 * t, k * half, y))
			var foam := maxf(smoothstep(0.6, 1.0, t), 0.35 * (1.0 - smoothstep(0.0, 0.2, t)))
			rows.append({"at": at, "along": along, "foam": foam, "fade": 1.0 - sheet * 0.45})
		_strip(rows, _material(4.5 + sheet * 1.4, 1.0))


func _cliff_rocks() -> void:
	var mats: Array[Material] = [Make.stone(Color(0.47, 0.46, 0.50)), Make.stone(Color(0.55, 0.49, 0.45)),
			Make.stone(Color(0.40, 0.42, 0.44))]
	# Stacked down both sides of the falls, thinning out toward the ends of the cliff.
	for i in 34:
		var side := -1.0 if i % 2 == 0 else 1.0
		var out := 1.75 + pow(_rng.randf(), 1.4) * 4.2
		var high := _rng.randf()
		var u := 0.15 + high * 0.75
		var size := _rng.randf_range(0.55, 1.0) * (1.15 if high < 0.4 else 0.9)
		var tall := Terrain.CLIFF_HEIGHT * (1.0 - smoothstep(4.0, 10.0, out))
		_rock(terrain.cliff_point(u, side * out, high * (tall - 0.4)), size, mats[i % 3])
	# Wet stones in the splash pool.
	for spot: Vector2 in [Vector2(-0.9, -1.9), Vector2(-1.5, 1.8), Vector2(-0.5, 2.1), Vector2(-2.3, -1.7)]:
		_rock(terrain.cliff_point(spot.x, spot.y, -0.1), _rng.randf_range(0.3, 0.5), mats[2])
	Make.bundle(self, "", true)


func _rock(at: Vector3, size: float, mat: Material) -> void:
	Make.part(self, Make.rock(_rng.randi() % 1000, size), mat, at, Vector3(0, _rng.randf() * TAU, 0), Vector3(1.1, 0.9, 1.0))
	var shape := SphereShape3D.new()
	shape.radius = size * 0.85
	Make.solid(self, shape, at)


func _mist() -> void:
	var mist := Make.particles(34, 2.6, 1.3, PackedColorArray([
			Color(0.95, 0.97, 1.0, 0.0), Color(0.95, 0.97, 1.0, 0.26), Color(0.95, 0.97, 1.0, 0.0)]), false)
	_spray(mist, Vector3(1.1, 0.1, 0.5), 0.3, 0.9, Vector3(0, -0.05, 0), 55.0)
	var drops := Make.particles(60, 0.7, 0.09, PackedColorArray([
			Color(1, 1, 1, 0.9), Color(0.85, 0.96, 1.0, 0.8), Color(0.8, 0.95, 1.0, 0.0)]), false)
	_spray(drops, Vector3(1.0, 0.05, 0.3), 1.4, 2.8, Vector3(0, -7.0, 0), 42.0)


func _spray(p: GPUParticles3D, extents: Vector3, slow: float, fast: float, gravity: Vector3, spread: float) -> void:
	var proc: ParticleProcessMaterial = p.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = extents
	proc.direction = Vector3.UP
	proc.spread = spread
	proc.initial_velocity_min = slow
	proc.initial_velocity_max = fast
	proc.gravity = gravity
	p.position = terrain.cliff_point(-0.75, 0.0, 0.0)
	# Line the spray up with the width of the falls.
	p.rotation.y = -terrain.cliff_side.angle()
	add_child(p)
