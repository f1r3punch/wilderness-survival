extends SceneTree
## Photographs a little 3D model of every item and saves it as icons/<id>.png.
## Run after changing a model (it needs a window, so not --headless):
##   godot --path . -s res://tools/make_icons.gd
##   godot --path . --headless --import
## Add `-- axe stew` to redo only some.

const SHOT := 512
const ICON := 128
const EXTRA := ["heart", "water"]  # not items: the meters and the Drink button

var _view := SubViewport.new()
var _camera := Camera3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	_set_up()
	DirAccess.make_dir_recursive_absolute("res://icons")
	var ids: Array = OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = Items.INFO.keys() + EXTRA
	await process_frame
	for id: String in ids:
		var model := _model(id)
		_view.add_child(model)
		await process_frame
		_frame(model)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await process_frame
		_finish(_view.get_texture().get_image()).save_png("res://icons/%s.png" % id)
		_view.remove_child(model)
		model.queue_free()
	print("made %d icons" % ids.size())
	quit()


func _set_up() -> void:
	_view.size = Vector2i(SHOT, SHOT)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	root.add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.80, 0.90)
	env.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, -0.65, 0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.directional_shadow_max_distance = 20.0
	_view.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(-0.2, 1.1, 0)
	fill.light_color = Color(0.75, 0.85, 1.0)
	fill.light_energy = 0.35
	_view.add_child(fill)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)


## Points the camera down at the model and fills the picture with it.
func _frame(model: Node3D) -> void:
	var tilt: float = model.get_meta("tilt", 0.55)
	var look := Basis(Vector3.RIGHT, -tilt)
	var low := Vector3.ONE * INF
	var high := -Vector3.ONE * INF
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := look.inverse() * (mi.global_transform * v)
				low = low.min(p)
				high = high.max(p)
	var mid := (low + high) / 2.0
	_camera.size = maxf(high.x - low.x, high.y - low.y) * 1.02
	_camera.transform = Transform3D(look, look * Vector3(mid.x, mid.y, high.z + 4.0))


## Shrinks the photo and gives it a dark outline and a soft shadow, so it reads on any background.
func _finish(shot: Image) -> Image:
	shot.convert(Image.FORMAT_RGBA8)
	shot.fix_alpha_edges()
	var inner := ICON - 12
	shot.resize(inner, inner, Image.INTERPOLATE_LANCZOS)
	var art := Image.create_empty(ICON, ICON, false, Image.FORMAT_RGBA8)
	art.blit_rect(shot, Rect2i(0, 0, inner, inner), Vector2i(6, 5))
	var out := Image.create_empty(ICON, ICON, false, Image.FORMAT_RGBA8)
	for y in ICON:
		for x in ICON:
			var edge := 0.0
			var shade := 0.0
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var d := Vector2(dx, dy).length()
					var p := Vector2i(x + dx, y + dy)
					if p.x >= 0 and p.y >= 0 and p.x < ICON and p.y < ICON:
						edge = maxf(edge, art.get_pixelv(p).a * clampf(3.2 - d, 0.0, 1.0))
					var q := p - Vector2i(1, 4)
					if q.x >= 0 and q.y >= 0 and q.x < ICON and q.y < ICON:
						shade += art.get_pixelv(q).a
			var base := Color(0, 0, 0, shade / 49.0 * 0.35)
			base = base.blend(Color(0.13, 0.07, 0.04, edge * 0.9))
			out.set_pixel(x, y, base.blend(art.get_pixel(x, y)))
	return out


# ---- little helpers for the models

func _mat(color: Color, roughness := 0.75) -> StandardMaterial3D:
	return Make.mat(color, roughness)


func _add(to: Node3D, mesh: Mesh, color: Variant, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var material: Material = color if color is Material else _mat(color)
	return Make.part(to, mesh, material, pos, rot, scl)


func _group(to: Node3D, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = rot
	n.scale = Vector3.ONE * scl
	to.add_child(n)
	return n


## A round shape spun from its side view: [radius, height] pairs from bottom to top.
func _lathe(profile: Array, segments := 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		for k in segments:
			var corners: Array[Vector3] = []
			for c: Array in [[i, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]:
				var a: float = TAU * c[1] / segments
				var p: Array = profile[c[0]]
				corners.append(Vector3(cos(a) * p[0], p[1], sin(a) * p[0]))
			for n: int in [0, 2, 1, 1, 2, 3]:
				st.add_vertex(corners[n])
	st.index()
	st.generate_normals()
	return st.commit()


## A rod from one point to another.
func _rod(to: Node3D, a: Vector3, b: Vector3, thick: float, color: Variant, thin := -1.0) -> void:
	var along := b - a
	var node := _add(to, Make.cylinder(thick if thin < 0 else thin, thick, along.length(), 14), color, (a + b) / 2.0)
	node.basis = Basis(Quaternion(Vector3.UP, along.normalized()))


## A flat cut-out facing the viewer, `thick` deep, from points drawn with y upward.
func _cutout(to: Node3D, points: Array, thick: float, color: Variant, pos := Vector3.ZERO, smooth := true) -> Node3D:
	var outline := PackedVector2Array()
	for p: Vector2 in (Make.smooth(points, 5) if smooth else PackedVector2Array(points)):
		outline.append(Vector2(p.x, -p.y))
	var holder := _group(to, pos - Vector3(0, 0, thick / 2.0))
	_add(holder, Make.slab(outline, thick, minf(thick * 0.3, 0.035)), color, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	return holder


func _rope(to: Node3D, at: Vector3, radius: float, turns: int, rot := Vector3.ZERO) -> void:
	var g := _group(to, at, rot)
	var ring := TorusMesh.new()
	ring.inner_radius = radius - 0.012
	ring.outer_radius = radius + 0.02
	for i in turns:
		_add(g, ring, Color(0.90, 0.78, 0.52), Vector3(0, (i - (turns - 1) / 2.0) * 0.032, 0))


func _handle(to: Node3D, a: Vector3, b: Vector3, thick := 0.055) -> void:
	_rod(to, a, b, thick, Make.wood(Color(0.62, 0.40, 0.21)), thick * 0.85)
	_add(to, Make.sphere(thick * 1.15, 14), Color(0.48, 0.30, 0.15), a)


func _leaf(to: Node3D, at: Vector3, length: float, rot: Vector3, color := Color(0.34, 0.60, 0.20)) -> void:
	var g := _group(to, at, rot)
	_cutout(g, [Vector2(0, 0), Vector2(length * 0.45, length * 0.27), Vector2(length, 0.02), Vector2(length * 0.45, -length * 0.27)], 0.02, color)
	_rod(g, Vector3(0, 0, 0.012), Vector3(length * 0.8, 0, 0.012), 0.006, color.lightened(0.3))


# ---- the models

func _model(id: String) -> Node3D:
	var m := Node3D.new()
	if Items.INFO.get(id, {}).get("structure", false) and id != "floor":
		var s := Structure.create(id)
		m.add_child(s)
		m.rotation.y = -0.6
		m.set_meta("tilt", 0.62 if id in ["bed", "chest"] else 0.45)
		return m
	var steel := _mat(Color(0.74, 0.77, 0.82), 0.3)
	steel.metallic = 0.45
	var edge := _mat(Color(0.95, 0.97, 1.0), 0.2)
	edge.metallic = 0.3
	var bone := Color(0.97, 0.93, 0.83)
	match id:
		"floor":  # a few boards nailed to two beams
			for side in [-0.34, 0.34]:
				_add(m, Make.box(Vector3(0.13, 0.11, 1.08)), Make.wood(Color(0.40, 0.25, 0.13)), Vector3(side, -0.09, 0))
			for i in 4:
				var z := -0.405 + i * 0.27
				_add(m, Make.box(Vector3(1.1, 0.09, 0.25)), Make.wood(Color(0.74, 0.50, 0.27).lightened((i % 2) * 0.1)), Vector3((i % 2) * 0.04 - 0.02, 0, z))
				for x in [-0.34, 0.34]:
					_add(m, Make.sphere(0.028, 8), Color(0.30, 0.28, 0.28), Vector3(x, 0.05, z))
			m.rotation.y = -0.6
			m.set_meta("tilt", 0.75)
		"stick":
			var bark := Make.wood(Color(0.55, 0.36, 0.20))
			_rod(m, Vector3(-0.55, -0.5, 0), Vector3(0.5, 0.45, 0), 0.075, bark, 0.055)
			_rod(m, Vector3(-0.1, -0.08, 0), Vector3(-0.38, 0.38, 0.05), 0.045, bark, 0.028)
			_rod(m, Vector3(0.22, 0.2, 0), Vector3(0.6, 0.17, 0.05), 0.035, bark, 0.022)
			for end: Array in [[Vector3(-0.55, -0.5, 0), 0.07], [Vector3(0.5, 0.45, 0), 0.052], [Vector3(-0.38, 0.38, 0.05), 0.027]]:
				_add(m, Make.sphere(end[1], 12), Color(0.87, 0.68, 0.43), end[0])
			_leaf(m, Vector3(0.6, 0.17, 0.05), 0.26, Vector3(0, 0, 0.5))
		"stone":
			var light := _mat(Color(0.66, 0.66, 0.70), 0.85)
			_add(m, Make.rock(3, 0.42), light, Vector3(-0.12, 0.08, -0.05), Vector3.ZERO, Vector3(1.1, 0.9, 1.0))
			_add(m, Make.rock(8, 0.28), Color(0.54, 0.54, 0.60), Vector3(0.36, -0.08, 0.14))
			_add(m, Make.rock(11, 0.19), Color(0.76, 0.74, 0.74), Vector3(-0.22, -0.18, 0.38))
		"wood":
			var bark := Make.wood(Color(0.46, 0.28, 0.15))
			for at: Vector3 in [Vector3(-0.23, 0, 0), Vector3(0.23, 0, 0), Vector3(0, 0.38, 0)]:
				_add(m, Make.cylinder(0.22, 0.22, 0.95, 20), bark, at, Vector3(PI / 2, 0, 0))
				for ring: Array in [[0.19, Color(0.90, 0.70, 0.44), 0.480], [0.13, Color(0.74, 0.52, 0.29), 0.486], [0.10, Color(0.90, 0.70, 0.44), 0.492], [0.04, Color(0.68, 0.45, 0.24), 0.498]]:
					_add(m, Make.cylinder(ring[0], ring[0], 0.012, 20), ring[1], at + Vector3(0, 0, ring[2]), Vector3(PI / 2, 0, 0))
			m.rotation.y = -0.6
		"berries", "roast_berries":
			var roast := id == "roast_berries"
			var skin := _mat(Color(0.58, 0.20, 0.12) if roast else Color(0.86, 0.07, 0.19), 0.22)
			if roast:
				_rod(m, Vector3(-0.62, -0.48, 0), Vector3(0.62, 0.48, 0), 0.028, Make.wood(Color(0.70, 0.50, 0.28)))
				for i in 4:
					var at := Vector3(-0.33, -0.25, 0).lerp(Vector3(0.42, 0.33, 0), i / 3.0)
					_add(m, Make.sphere(0.17, 20), skin, at)
					_add(m, Make.sphere(0.06, 10), Color(0.95, 0.55, 0.20), at + Vector3(0.05, 0.08, 0.12), Vector3.ZERO, Vector3(1.3, 0.7, 0.6))
			else:
				for at: Vector3 in [Vector3(-0.2, -0.05, 0), Vector3(0.2, -0.08, 0.02), Vector3(0, -0.3, 0.14), Vector3(0.02, 0.12, -0.05), Vector3(0, -0.04, 0.22)]:
					_add(m, Make.sphere(0.19, 24), skin, at)
					_add(m, Make.sphere(0.028, 8), Color(0.30, 0.04, 0.08), at + Vector3(0, 0.02, 0.188))
				_rod(m, Vector3(0, 0.22, 0), Vector3(0.06, 0.52, 0), 0.025, Color(0.42, 0.30, 0.14))
				_leaf(m, Vector3(0.04, 0.4, 0), 0.45, Vector3(0, 0, 0.25))
				_leaf(m, Vector3(0.04, 0.4, -0.02), 0.4, Vector3(0, 0, 2.7), Color(0.28, 0.50, 0.17))
		"fish", "cooked_fish":
			var cooked := id == "cooked_fish"
			var back := _mat(Color(0.74, 0.40, 0.11) if cooked else Color(0.24, 0.50, 0.68), 0.35)
			var belly := _mat(Color(0.95, 0.68, 0.28) if cooked else Color(0.82, 0.90, 0.93), 0.35)
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, 0.4))
			var body := _lathe([[0.0, -0.55], [0.07, -0.45], [0.13, -0.28], [0.27, 0.02], [0.28, 0.2], [0.2, 0.42], [0.08, 0.54], [0.0, 0.57]])
			_add(g, body, back, Vector3.ZERO, Vector3(0, 0, -PI / 2), Vector3(1, 1, 0.55))
			_add(g, body, belly, Vector3(0.02, -0.075, 0.02), Vector3(0, 0, -PI / 2), Vector3(0.72, 0.9, 0.55))
			_cutout(g, [Vector2(-0.48, 0.03), Vector2(-0.78, 0.3), Vector2(-0.7, 0), Vector2(-0.78, -0.3), Vector2(-0.48, -0.03)], 0.05, back, Vector3.ZERO, false)
			_cutout(g, [Vector2(-0.15, 0.2), Vector2(0.02, 0.43), Vector2(0.2, 0.22)], 0.04, back, Vector3.ZERO, false)
			_cutout(g, [Vector2(0.14, -0.04), Vector2(-0.08, -0.2), Vector2(0.1, -0.17)], 0.03, back, Vector3(0, 0, 0.17), false)
			_add(g, Make.sphere(0.065, 16), Color(1, 1, 1), Vector3(0.34, 0.06, 0.12))
			_add(g, Make.sphere(0.036, 12), Color(0.05, 0.04, 0.05), Vector3(0.355, 0.06, 0.175))
			for i in 4:
				if cooked:
					_rod(g, Vector3(-0.3 + i * 0.16, -0.13, 0.17), Vector3(-0.2 + i * 0.16, 0.14, 0.17), 0.022, Color(0.28, 0.12, 0.04))
				else:
					_add(g, Make.sphere(0.02, 8), Color(0.55, 0.78, 0.88), Vector3(-0.22 + i * 0.12, 0.05 - (i % 2) * 0.08, 0.16))
		"meat":  # a raw rabbit leg
			var flesh := _mat(Color(0.86, 0.36, 0.36), 0.35)
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, -0.75))
			_add(g, _lathe([[0.0, -0.45], [0.22, -0.38], [0.31, -0.16], [0.27, 0.05], [0.15, 0.25], [0.1, 0.4], [0.0, 0.43]]), flesh, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
			_rod(g, Vector3(0, 0.38, 0), Vector3(0, 0.66, 0), 0.05, bone)
			for side in [-1.0, 1.0]:
				_add(g, Make.sphere(0.075, 14), bone, Vector3(side * 0.055, 0.68, 0))
			for line: Array in [[Vector3(-0.16, -0.3, 0.19), Vector3(0.1, -0.06, 0.24)], [Vector3(-0.2, -0.06, 0.19), Vector3(0.03, 0.14, 0.17)]]:
				_rod(g, line[0], line[1], 0.015, Color(0.98, 0.74, 0.70))
		"cooked_meat":  # a golden drumstick
			var skin := _mat(Color(0.70, 0.36, 0.09), 0.25)
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, -0.75))
			_add(g, _lathe([[0.0, -0.5], [0.24, -0.43], [0.35, -0.2], [0.31, 0.02], [0.17, 0.22], [0.09, 0.38], [0.0, 0.4]]), skin)
			_rod(g, Vector3(0, 0.34, 0), Vector3(0, 0.66, 0), 0.055, bone)
			for side in [-1.0, 1.0]:
				_add(g, Make.sphere(0.085, 14), bone, Vector3(side * 0.062, 0.68, 0))
			_add(g, Make.sphere(0.12, 14), Color(0.93, 0.62, 0.22), Vector3(-0.12, -0.2, 0.25), Vector3.ZERO, Vector3(0.7, 1.4, 0.4))
		"venison", "cooked_venison":  # a thick chop on the bone
			var raw := id == "venison"
			var flesh := _mat(Color(0.62, 0.09, 0.17) if raw else Color(0.45, 0.20, 0.08), 0.3)
			_cutout(m, [Vector2(-0.6, 0.02), Vector2(-0.45, 0.38), Vector2(0, 0.42), Vector2(0.28, 0.16), Vector2(0.18, -0.24), Vector2(-0.16, -0.4), Vector2(-0.52, -0.28)], 0.3, flesh)
			_rod(m, Vector3(0.14, 0.02, 0), Vector3(0.62, -0.3, 0), 0.075, bone, 0.06)
			_add(m, Make.sphere(0.095, 14), bone, Vector3(0.64, -0.32, 0))
			var streak := Color(0.96, 0.66, 0.62) if raw else Color(0.17, 0.07, 0.03)
			for l: Array in ([[Vector2(-0.42, 0.12), Vector2(-0.18, 0.26)], [Vector2(-0.34, -0.14), Vector2(-0.02, 0.06)], [Vector2(-0.02, -0.24), Vector2(0.08, -0.08)]] if raw
					else [[Vector2(-0.48, 0.02), Vector2(-0.2, 0.3)], [Vector2(-0.36, -0.2), Vector2(0.04, 0.2)], [Vector2(-0.12, -0.3), Vector2(0.14, -0.02)]]):
				_rod(m, Vector3(l[0].x, l[0].y, 0.165), Vector3(l[1].x, l[1].y, 0.165), 0.022 if not raw else 0.014, streak)
			m.set_meta("tilt", 0.3)
		"steak", "cooked_steak":
			var g := HeldTool.build_food(id)
			g.position = Vector3.ZERO
			m.add_child(g)
			m.set_meta("tilt", 0.95)
		"fur", "hide", "pelt":
			var p := Pickup.new()
			p.item = id
			m.add_child(p)
			m.set_meta("tilt", 1.3)
		"bag":
			var cloth := _mat(Color(0.72, 0.50, 0.28))
			_add(m, _lathe([[0.0, -0.45], [0.36, -0.43], [0.46, -0.2], [0.40, 0.06], [0.22, 0.24], [0.12, 0.3], [0.17, 0.4], [0.25, 0.5], [0.0, 0.46]]), cloth)
			_rope(m, Vector3(0, 0.29, 0), 0.14, 2)
			_cutout(m, [Vector2(-0.13, -0.1), Vector2(0.14, -0.08), Vector2(0.11, -0.3), Vector2(-0.1, -0.31)], 0.04, Color(0.88, 0.70, 0.42), Vector3(0, 0, 0.45), false)
		"axe":
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, -0.55))
			_handle(g, Vector3(0, -0.75, 0), Vector3(0, 0.58, 0))
			_cutout(g, [Vector2(-0.12, 0.54), Vector2(0.1, 0.54), Vector2(0.44, 0.68), Vector2(0.52, 0.38), Vector2(0.44, 0.08), Vector2(0.1, 0.27), Vector2(-0.12, 0.27)], 0.13, steel, Vector3.ZERO, false)
			_cutout(g, [Vector2(0.38, 0.65), Vector2(0.52, 0.38), Vector2(0.38, 0.11), Vector2(0.44, 0.08), Vector2(0.58, 0.38), Vector2(0.44, 0.69)], 0.09, edge, Vector3.ZERO, false)
			_rope(g, Vector3(0, 0.2, 0), 0.06, 4)
			m.set_meta("tilt", 0.15)
		"pickaxe":
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, -0.55))
			_handle(g, Vector3(0, -0.75, 0), Vector3(0, 0.55, 0))
			_cutout(g, [Vector2(-0.68, 0.22), Vector2(-0.36, 0.56), Vector2(0, 0.67), Vector2(0.36, 0.56), Vector2(0.68, 0.22), Vector2(0.28, 0.44), Vector2(0, 0.46), Vector2(-0.28, 0.44)], 0.13, steel, Vector3.ZERO, false)
			_add(g, Make.box(Vector3(0.17, 0.26, 0.17)), Color(0.50, 0.53, 0.60), Vector3(0, 0.55, 0))
			_rope(g, Vector3(0, 0.34, 0), 0.06, 4)
			m.set_meta("tilt", 0.15)
		"hoe":
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, -0.55))
			_handle(g, Vector3(0, -0.78, 0), Vector3(0, 0.65, 0), 0.048)
			_add(g, Make.box(Vector3(0.34, 0.11, 0.11)), steel, Vector3(0.13, 0.62, 0))
			_cutout(g, [Vector2(0.24, 0.67), Vector2(0.37, 0.67), Vector2(0.52, 0.24), Vector2(0.17, 0.19)], 0.1, steel, Vector3.ZERO, false)
			_rod(g, Vector3(0.18, 0.2, 0.05), Vector3(0.51, 0.25, 0.05), 0.022, edge)
			_rope(g, Vector3(0, 0.52, 0), 0.055, 3)
			m.set_meta("tilt", 0.15)
		"spear":
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, -0.75))
			_handle(g, Vector3(0, -0.85, 0), Vector3(0, 0.45, 0), 0.04)
			var flint := _mat(Color(0.62, 0.66, 0.74), 0.3)
			_cutout(g, [Vector2(0, 0.9), Vector2(0.17, 0.57), Vector2(0.06, 0.4), Vector2(-0.06, 0.4), Vector2(-0.17, 0.57)], 0.08, flint, Vector3.ZERO, false)
			_rod(g, Vector3(0, 0.45, 0.045), Vector3(0, 0.84, 0.045), 0.012, edge)
			_rope(g, Vector3(0, 0.4, 0), 0.05, 4)
			for side in [-1.0, 1.0]:
				_cutout(g, [Vector2(0, 0.36), Vector2(side * 0.14, 0.2), Vector2(side * 0.12, 0.02), Vector2(side * 0.02, 0.18)], 0.02, Color(0.85, 0.22, 0.17), Vector3.ZERO, false)
			m.set_meta("tilt", 0.15)
		"bow":
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, -0.75))
			var wood := Make.wood(Color(0.58, 0.34, 0.16))
			var points: Array[Vector3] = []
			for i in 13:
				var a := lerpf(-1.15, 1.15, i / 12.0)
				points.append(Vector3(cos(a) * 0.62 - 0.4, sin(a) * 0.82, 0))
			for i in 12:
				_rod(g, points[i], points[i + 1], 0.062 - absf(i - 5.5) * 0.006, wood)
				_add(g, Make.sphere(0.06 - absf(i - 6.0) * 0.006, 10), wood, points[i])
			_rod(g, points[0], points[12], 0.012, Color(0.97, 0.95, 0.86))
			_rope(g, Vector3(0.22, 0, 0), 0.066, 7)
			m.set_meta("tilt", 0.15)
		"arrow":
			for k in 2:
				var g := _group(m, Vector3(k * 0.3 - 0.15, -k * 0.08, k * 0.08), Vector3(0, 0, -0.75 + k * 0.1))
				_handle(g, Vector3(0, -0.62, 0), Vector3(0, 0.55, 0), 0.028)
				_cutout(g, [Vector2(0, 0.82), Vector2(0.11, 0.54), Vector2(0, 0.6), Vector2(-0.11, 0.54)], 0.05, steel, Vector3.ZERO, false)
				for side in [-1.0, 1.0]:
					_cutout(g, [Vector2(side * 0.02, -0.28), Vector2(side * 0.15, -0.44), Vector2(side * 0.14, -0.66), Vector2(side * 0.02, -0.56)], 0.02,
							Color(0.62, 0.40, 0.24) if side < 0 else Color(0.95, 0.90, 0.80), Vector3.ZERO, false)
				_rope(g, Vector3(0, 0.5, 0), 0.032, 2)
			m.set_meta("tilt", 0.15)
		"rod":
			var wood := Make.wood(Color(0.66, 0.45, 0.23))
			_rod(m, Vector3(-0.68, -0.65, 0), Vector3(0.5, 0.68, 0), 0.05, wood, 0.015)
			_rod(m, Vector3(-0.68, -0.65, 0), Vector3(-0.42, -0.357, 0), 0.075, Color(0.30, 0.18, 0.10))
			_add(m, Make.cylinder(0.14, 0.14, 0.11, 20), steel, Vector3(-0.22, -0.28, 0.06), Vector3(PI / 2, 0, 0))
			_add(m, Make.cylinder(0.055, 0.055, 0.15, 14), Color(0.80, 0.22, 0.16), Vector3(-0.22, -0.28, 0.07), Vector3(PI / 2, 0, 0))
			_rod(m, Vector3(0.5, 0.68, 0), Vector3(0.58, -0.22, 0), 0.008, Color(0.97, 0.96, 0.90))
			_add(m, Make.sphere(0.11, 18), Color(0.90, 0.16, 0.13), Vector3(0.58, -0.3, 0))
			_add(m, Make.sphere(0.1, 18), Color(0.98, 0.96, 0.92), Vector3(0.58, -0.36, 0.02), Vector3.ZERO, Vector3(1.02, 0.7, 1.02))
			m.set_meta("tilt", 0.15)
		"can":
			var tin := _mat(Color(0.30, 0.60, 0.72), 0.3)
			tin.metallic = 0.3
			var rim := _mat(Color(0.20, 0.42, 0.54), 0.3)
			_add(m, _lathe([[0.0, -0.4], [0.37, -0.4], [0.39, -0.34], [0.33, 0.24], [0.36, 0.28], [0.31, 0.28], [0.29, 0.22], [0.0, 0.2]]), tin)
			for y in [-0.3, 0.14]:
				_add(m, Make.cylinder(0.395 if y < 0 else 0.355, 0.395 if y < 0 else 0.355, 0.05, 32), rim, Vector3(0, y, 0))
			_rod(m, Vector3(0.3, -0.18, 0), Vector3(0.76, 0.24, 0), 0.085, tin, 0.045)
			_rod(m, Vector3(0.72, 0.2, 0), Vector3(0.84, 0.31, 0), 0.06, rim, 0.13)
			var handle := TorusMesh.new()
			handle.inner_radius = 0.2
			handle.outer_radius = 0.28
			_add(m, handle, rim, Vector3(-0.36, -0.04, 0), Vector3(PI / 2, 0, 0))
			_add(m, handle, rim, Vector3(0, 0.28, 0), Vector3(PI / 2, 0, 0), Vector3(1.1, 1.0, 1.0))
			m.set_meta("tilt", 0.4)
		"carrot":
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, -0.8))
			var skin := _mat(Color(0.96, 0.46, 0.07), 0.45)
			_add(g, _lathe([[0.0, -0.75], [0.05, -0.62], [0.13, -0.2], [0.22, 0.25], [0.2, 0.36], [0.1, 0.42], [0.0, 0.4]]), skin)
			for y in [-0.42, -0.18, 0.04, 0.24]:
				var r: float = remap(y, -0.62, 0.25, 0.05, 0.22)
				_rod(g, Vector3(-r * 0.6, y, r * 0.82), Vector3(r * 0.15, y - 0.02, r * 1.0), 0.011, Color(0.74, 0.30, 0.03))
			for k in 5:
				var way := Vector3((k - 2) * 0.13, 0.36 - absf(k - 2) * 0.04, (k % 2) * 0.08)
				_rod(g, Vector3(0, 0.4, 0), Vector3(0, 0.4, 0) + way, 0.022, Color(0.30, 0.55, 0.16))
				_add(g, Make.sphere(0.07, 12), Color(0.32 + k % 2 * 0.08, 0.62, 0.18), Vector3(0, 0.4, 0) + way, Vector3(0, 0, -way.x * 1.6), Vector3(0.9, 1.8, 0.7))
			m.set_meta("tilt", 0.15)
		"potato", "baked_potato":
			var baked := id == "baked_potato"
			var skin := _mat(Color(0.56, 0.31, 0.13) if baked else Color(0.76, 0.56, 0.31), 0.85)
			var shape := _lathe([[0.0, -0.55], [0.25, -0.46], [0.34, -0.18], [0.33, 0.15], [0.36, 0.3], [0.24, 0.49], [0.0, 0.56]])
			_add(m, shape, skin, Vector3.ZERO, Vector3(0, 0, -PI / 2 + 0.25), Vector3(1.0, 1.0, 0.85))
			if baked:
				_cutout(m, [Vector2(-0.38, -0.02), Vector2(-0.14, 0.14), Vector2(0.22, 0.13), Vector2(0.4, 0.02), Vector2(0.12, -0.1), Vector2(-0.14, -0.06)], 0.08, Color(1.0, 0.88, 0.50), Vector3(0, 0.07, 0.27))
				_add(m, Make.box(Vector3(0.17, 0.13, 0.09)), Color(1.0, 0.80, 0.22), Vector3(0.03, 0.09, 0.34), Vector3(0.2, 0.3, 0.35))
				for at: Vector3 in [Vector3(-0.2, 0.08, 0.34), Vector3(0.22, 0.12, 0.33), Vector3(0.12, -0.0, 0.34)]:
					_add(m, Make.sphere(0.026, 8), Color(0.30, 0.55, 0.18), at)
			else:
				for at: Vector3 in [Vector3(-0.3, -0.02, 0.27), Vector3(0.08, 0.14, 0.28), Vector3(0.28, -0.02, 0.27), Vector3(-0.04, -0.18, 0.26)]:
					_add(m, Make.sphere(0.03, 8), Color(0.46, 0.30, 0.15), at, Vector3.ZERO, Vector3(1.5, 0.7, 0.6))
		"pumpkin", "roast_pumpkin":
			var roast := id == "roast_pumpkin"
			if roast:
				_add(m, _lathe([[0.0, -0.1], [0.6, -0.08], [0.72, 0.06], [0.66, 0.08], [0.55, -0.01], [0.0, -0.02]]), Make.wood(Color(0.62, 0.40, 0.21)), Vector3(0, -0.36, 0))
				var skin := _mat(Color(0.80, 0.38, 0.06), 0.45)
				for k in 3:
					var g := _group(m, Vector3((k - 1) * 0.3, -0.18, (k % 2) * 0.16), Vector3(0, 0, (1 - k) * 0.25))
					_cutout(g, [Vector2(-0.24, 0.2), Vector2(0.24, 0.2), Vector2(0.14, -0.08), Vector2(0, -0.14), Vector2(-0.14, -0.08)], 0.18, Color(1.0, 0.68, 0.18))
					_cutout(g, [Vector2(-0.27, 0.22), Vector2(-0.14, -0.1), Vector2(0, -0.17), Vector2(0.14, -0.1), Vector2(0.27, 0.22), Vector2(0.14, -0.04), Vector2(0, -0.09), Vector2(-0.14, -0.04)], 0.2, skin)
					_rod(g, Vector3(-0.12, 0.12, 0.11), Vector3(0.1, 0.02, 0.11), 0.018, Color(0.45, 0.20, 0.04))
			else:
				var mi := MeshInstance3D.new()
				mi.mesh = HeldTool.pumpkin(0.5, Color(0.95, 0.46, 0.06))
				m.add_child(mi)
				_leaf(m, Vector3(0.02, 0.45, 0.1), 0.42, Vector3(-0.3, 0, 0.35))
			m.set_meta("tilt", 0.45)
		"stew":
			var bowl := Make.wood(Color(0.62, 0.39, 0.20))
			_add(m, _lathe([[0.0, -0.3], [0.3, -0.3], [0.52, -0.14], [0.66, 0.12], [0.57, 0.14], [0.52, 0.06], [0.0, 0.04]]), bowl)
			_add(m, Make.cylinder(0.54, 0.54, 0.04, 32), _mat(Color(0.80, 0.40, 0.10), 0.2), Vector3(0, 0.07, 0))
			var bits := [Color(1.0, 0.58, 0.08), Color(0.97, 0.86, 0.52), Color(0.36, 0.62, 0.20), Color(0.55, 0.26, 0.12)]
			for k in 11:
				var a := k * 2.4
				var r := 0.08 + 0.033 * k
				_add(m, Make.rock(k + 2, 0.1 if k % 4 != 2 else 0.06), bits[k % 4], Vector3(cos(a) * r, 0.1, sin(a) * r * 0.9))
			_rod(m, Vector3(0.22, 0.08, 0.1), Vector3(0.74, 0.5, -0.1), 0.04, Make.wood(Color(0.80, 0.60, 0.34)))
			m.set_meta("tilt", 0.7)
		"turkey", "cooked_turkey":
			var raw := id == "turkey"
			var skin := _mat(Color(0.95, 0.70, 0.60) if raw else Color(0.72, 0.38, 0.09), 0.3)
			if not raw:
				_add(m, _lathe([[0.0, -0.06], [0.72, -0.05], [0.86, 0.06], [0.8, 0.07], [0.68, 0.01], [0.0, 0.0]]), Color(0.86, 0.84, 0.80), Vector3(0, -0.36, 0))
				for k in 5:
					_leaf(m, Vector3(cos(k * 1.3 + 0.2) * 0.45, -0.3, sin(k * 1.3 + 0.2) * 0.45), 0.3, Vector3(-PI / 2, -k * 1.3, 0))
			_add(m, Make.sphere(0.4, 28), skin, Vector3(0, 0, -0.02), Vector3.ZERO, Vector3(1.05, 0.82, 1.1))
			_add(m, Make.sphere(0.2, 18), skin, Vector3(0, 0.2, 0.08), Vector3.ZERO, Vector3(1.2, 0.8, 1.3))
			for side in [-1.0, 1.0]:
				_add(m, Make.sphere(0.17, 18), skin, Vector3(side * 0.32, -0.08, 0.24), Vector3(0.6, side * 0.5, 0), Vector3(0.95, 0.95, 1.6))
				_rod(m, Vector3(side * 0.36, 0.0, 0.4), Vector3(side * 0.5, 0.22, 0.56), 0.045, bone)
				_add(m, Make.sphere(0.068, 12), bone, Vector3(side * 0.51, 0.235, 0.57))
				_add(m, Make.sphere(0.13, 14), skin, Vector3(side * 0.42, -0.02, -0.14), Vector3(0, side * 0.3, 0), Vector3(0.5, 0.8, 1.7))
			if not raw:
				_add(m, Make.sphere(0.13, 14), Color(0.94, 0.63, 0.22), Vector3(-0.14, 0.31, 0.12), Vector3.ZERO, Vector3(1.0, 0.35, 1.4))
		"feather":
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, -0.65))
			_cutout(g, [Vector2(0, 0.85), Vector2(0.2, 0.62), Vector2(0.27, 0.2), Vector2(0.21, -0.25), Vector2(0.05, -0.45), Vector2(-0.19, -0.26), Vector2(-0.26, 0.2), Vector2(-0.17, 0.62)], 0.04, Color(0.60, 0.40, 0.25))
			for i in 4:
				var y := 0.52 - i * 0.24
				for side in [-1.0, 1.0]:
					_rod(g, Vector3(0, y - 0.14, 0.025), Vector3(side * 0.2, y, 0.025), 0.022 if i % 2 == 0 else 0.013, Color(0.95, 0.88, 0.74) if i % 2 == 0 else Color(0.36, 0.22, 0.13))
			_cutout(g, [Vector2(0, 0.86), Vector2(0.14, 0.7), Vector2(-0.12, 0.7)], 0.06, Color(0.97, 0.94, 0.86))
			_rod(g, Vector3(0, -0.8, 0.045), Vector3(0, 0.76, 0.045), 0.028, Color(0.98, 0.95, 0.85), 0.008)
			m.set_meta("tilt", 0.15)
		"coin":
			var gold := _mat(Color(1.0, 0.74, 0.16), 0.25)
			gold.metallic = 0.5
			var deep := _mat(Color(0.88, 0.58, 0.08), 0.3)
			deep.metallic = 0.5
			var g := _group(m, Vector3.ZERO, Vector3(0, -0.3, 0))
			_add(g, Make.cylinder(0.6, 0.6, 0.14, 40), gold, Vector3.ZERO, Vector3(PI / 2, 0, 0))
			_add(g, Make.cylinder(0.48, 0.48, 0.02, 40), deep, Vector3(0, 0, 0.07), Vector3(PI / 2, 0, 0))
			# A pine tree stamped on it.
			for tier in 3:
				_cutout(g, [Vector2(-0.29 + tier * 0.05, -0.16 + tier * 0.17), Vector2(0.29 - tier * 0.05, -0.16 + tier * 0.17), Vector2(0, 0.12 + tier * 0.15)], 0.05, gold, Vector3(0, 0, 0.09), false)
			_add(g, Make.box(Vector3(0.09, 0.15, 0.05)), gold, Vector3(0, -0.22, 0.09))
			m.set_meta("tilt", 0.1)
		"carrot_seed", "potato_seed", "pumpkin_seed":
			var paper := {"carrot_seed": Color(0.45, 0.62, 0.28), "potato_seed": Color(0.42, 0.52, 0.72), "pumpkin_seed": Color(0.62, 0.36, 0.58)}
			var g := _group(m, Vector3.ZERO, Vector3(0, 0, 0.12))
			_cutout(g, [Vector2(-0.48, -0.66), Vector2(0.48, -0.66), Vector2(0.48, 0.6), Vector2(-0.48, 0.6)], 0.14, Color(0.94, 0.84, 0.62), Vector3.ZERO, false)
			_cutout(g, [Vector2(-0.48, 0.38), Vector2(0.48, 0.38), Vector2(0.48, 0.66), Vector2(0.32, 0.58), Vector2(0.16, 0.66), Vector2(0, 0.58), Vector2(-0.16, 0.66), Vector2(-0.32, 0.58), Vector2(-0.48, 0.66)], 0.17, paper[id], Vector3.ZERO, false)
			_cutout(g, [Vector2(-0.38, -0.54), Vector2(0.38, -0.54), Vector2(0.38, 0.27), Vector2(-0.38, 0.27)], 0.03, (paper[id] as Color).lightened(0.55), Vector3(0, 0, 0.075), false)
			var crop := _model(id.trim_suffix("_seed"))
			crop.scale = Vector3.ONE * (0.55 if id == "carrot_seed" else 0.5)
			crop.position = Vector3(0, -0.14, 0.3)
			g.add_child(crop)
			m.set_meta("tilt", 0.15)
		"heart":
			var red := _mat(Color(0.93, 0.10, 0.14), 0.22)
			_cutout(m, [Vector2(0, 0.32), Vector2(0.2, 0.52), Vector2(0.5, 0.53), Vector2(0.68, 0.3), Vector2(0.63, 0.02), Vector2(0.34, -0.3),
					Vector2(0.07, -0.55), Vector2(-0.07, -0.55), Vector2(-0.34, -0.3), Vector2(-0.63, 0.02), Vector2(-0.68, 0.3), Vector2(-0.5, 0.53), Vector2(-0.2, 0.52)], 0.3, red)
			_add(m, Make.sphere(0.11, 14), Color(1.0, 0.65, 0.66), Vector3(-0.3, 0.2, 0.16), Vector3(0, 0, -0.7), Vector3(1.3, 0.75, 0.4))
			m.set_meta("tilt", 0.0)
		"water":
			var water := _mat(Color(0.14, 0.55, 0.95), 0.12)
			_add(m, _lathe([[0.0, -0.6], [0.22, -0.56], [0.4, -0.4], [0.47, -0.16], [0.42, 0.06], [0.28, 0.3], [0.12, 0.54], [0.0, 0.7]]), water)
			_add(m, Make.sphere(0.1, 14), Color(0.82, 0.94, 1.0), Vector3(-0.22, -0.16, 0.41), Vector3(0, -0.4, 0.4), Vector3(0.7, 1.5, 0.35))
			m.set_meta("tilt", 0.0)
		_:
			push_error("no model for " + id)
	return m
