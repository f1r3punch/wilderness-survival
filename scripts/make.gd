class_name Make
## Small helpers for building the cartoon shapes used all over the game.

const SWAY := preload("res://shaders/sway.gdshader")
const SWAY_FADED := preload("res://shaders/sway_faded.gdshader")
const FADE := 0.38  # how solid something looks when the camper is behind it


static func mat(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


## Wood with grain running along the length of a cylinder, or along the Z side of a box.
static var _grain: ImageTexture


static func wood(color: Color) -> StandardMaterial3D:
	if _grain == null:
		var noise := FastNoiseLite.new()
		noise.seed = 5
		noise.frequency = 1.0
		var image := Image.create(96, 96, true, Image.FORMAT_RGB8)
		for y in 96:
			for x in 96:
				var streak := noise.get_noise_2d(x * 0.16, y * 0.012) * 0.5 + noise.get_noise_2d(x * 0.5, y * 0.03 + 40.0) * 0.35
				var line := 0.26 if noise.get_noise_2d(x * 0.33, y * 0.008 + 90.0) > 0.42 else 0.0
				var v := clampf(0.86 + streak * 0.42 - line, 0.35, 1.0)
				image.set_pixel(x, y, Color(v, v * 0.98, v * 0.95))
		image.generate_mipmaps()
		_grain = ImageTexture.create_from_image(image)
	var m := mat(color)
	m.albedo_texture = _grain
	return m


static func leaves(color: Color, strength := 0.03, turns := 0.0, grassy := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SWAY
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("turns", turns)
	m.set_shader_parameter("grassy", grassy)
	return m


static var _faded := {}


## The see-through twin of a material, for things standing between the camera and the camper.
static func faded(solid_one: Material, how_solid := FADE) -> Material:
	if _faded.has(solid_one):
		return _faded[solid_one]
	var m: Material = solid_one.duplicate()
	if m is ShaderMaterial:
		m.shader = SWAY_FADED
		m.set_shader_parameter("fade", how_solid)
	elif m is StandardMaterial3D:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		m.albedo_color.a = how_solid
	_faded[solid_one] = m
	return m


static var frost: Material  # snow lying on things, while there is some; set by Weather


## Fades every surface of a mesh made by merged(), or makes it solid again.
static func fade(what: MeshInstance3D, on: bool, how_solid := FADE) -> void:
	if on:  # or the snow on it would still be in the way
		what.set_meta("faded", true)
		what.material_overlay = null
	elif what.has_meta("faded"):
		what.remove_meta("faded")
	for i in what.mesh.get_surface_count():
		what.set_surface_override_material(i, faded(what.mesh.surface_get_material(i), how_solid) if on else null)


## Joins many shapes into one, so the whole thing is drawn in one go.
## Each piece is [mesh, material, position, rotation or Basis (optional), scale (optional)].
## Done by hand rather than with SurfaceTool.append_from(), which fetches every shape back from the
## graphics card and makes the game wait a whole frame for each.
## `squashed` shades stretched pieces the way they look on their own, as bundle() needs.
static func merged(pieces: Array, squashed := false) -> ArrayMesh:
	var by_material := {}
	for piece: Array in pieces:
		by_material.get_or_add(piece[1], []).append(piece)
	var out := ArrayMesh.new()
	for material: Material in by_material:
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var paints := PackedColorArray()  # only if one of them has painted corners
		var indices := PackedInt32Array()
		for piece: Array in by_material[material]:
			var how: Variant = piece[3] if piece.size() > 3 else Vector3.ZERO
			var turn: Basis = how if how is Basis else Basis.from_euler(how)
			var size: Vector3 = piece[4] if piece.size() > 4 else Vector3.ONE
			var basis := turn * Basis.from_scale(size)
			var shape := _arrays(piece[0])
			var first := verts.size()
			var more: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
			verts.append_array(Transform3D(basis, piece[2]) * more)
			var tilt := basis.inverse().transposed() if squashed else basis
			normals.append_array(Transform3D(tilt, Vector3.ZERO) * (shape[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			if shape[Mesh.ARRAY_TEX_UV] != null:
				uvs.append_array(shape[Mesh.ARRAY_TEX_UV])
			uvs.resize(verts.size())
			if shape[Mesh.ARRAY_COLOR] != null:
				while paints.size() < first:
					paints.append(Color.WHITE)
				paints.append_array(shape[Mesh.ARRAY_COLOR])
			elif not paints.is_empty():
				while paints.size() < verts.size():
					paints.append(Color.WHITE)
			if shape[Mesh.ARRAY_INDEX] != null:
				for i: int in shape[Mesh.ARRAY_INDEX]:
					indices.append(first + i)
			else:
				for i in more.size():
					indices.append(first + i)
		for i in normals.size():
			normals[i] = normals[i].normalized()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		if not paints.is_empty():
			arrays[Mesh.ARRAY_COLOR] = paints
		arrays[Mesh.ARRAY_INDEX] = indices
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, material)
	return out


static var _bundles := {}


## Joins the plain parts under each joint of `root` into one shape, once they have all been put on with
## part(). Each part costs a draw of its own, and another for every shadow, so this keeps a busy forest
## quick. Things built alike pass the same `key` and share the shape. `still` is for things with no
## moving joints, which become a single shape.
static func bundle(root: Node3D, key := "", still := false) -> void:
	var parts: Array[MeshInstance3D] = []
	_find_parts(root, still, parts)
	if parts.size() > 1:
		var shape: ArrayMesh = _bundles.get(key)
		if shape == null:
			var pieces: Array = []
			for p in parts:
				var at := p.transform
				var up := p.get_parent() as Node3D
				while up != root:
					at = up.transform * at
					up = up.get_parent()
				pieces.append([p.mesh, p.material_override, at.origin, at.basis])
			shape = merged(pieces, true)
			if key != "":
				_bundles[key] = shape
		for p in parts:
			p.free()
		part(root, shape, null)
	if not still:
		for i in root.get_child_count():
			if root.get_child(i).get_class() == "Node3D":
				bundle(root.get_child(i), "%s/%d" % [key, i] if key != "" else "")


static func _find_parts(under: Node3D, deep: bool, parts: Array[MeshInstance3D]) -> void:
	for child in under.get_children():
		if child is MeshInstance3D and child.material_override is StandardMaterial3D and child.get_child_count() == 0:
			parts.append(child)
		elif deep and child.get_class() == "Node3D":
			_find_parts(child, true, parts)


## The corners of a shape, without asking the graphics card for them if it can be helped: that includes
## Godot's own balls, boxes and so on. A plain ball or box is a stretched copy of the first one asked about.
static func _arrays(mesh: Mesh) -> Array:
	if mesh.has_meta("arrays"):
		return mesh.get_meta("arrays")
	var arrays: Array
	if mesh is CylinderMesh:
		arrays = _cylinder_arrays(mesh)
	elif mesh is BoxMesh:
		arrays = _stretched("box", BoxMesh.new(), mesh.size)
	elif mesh is SphereMesh and is_equal_approx(mesh.height, mesh.radius * 2.0) and not mesh.is_hemisphere:
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = mesh.radial_segments
		ball.rings = mesh.rings
		arrays = _stretched("ball %d %d" % [ball.radial_segments, ball.rings], ball, Vector3.ONE * mesh.radius)
	else:
		arrays = mesh.surface_get_arrays(0)
	mesh.set_meta("arrays", arrays)
	return arrays


static var _plain := {}  # the first of each sort of ball and box, one unit big


static func _stretched(sort: String, unit: PrimitiveMesh, size: Vector3) -> Array:
	if not _plain.has(sort):
		_plain[sort] = unit.surface_get_arrays(0)
	var arrays: Array = _plain[sort].duplicate()
	arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(size), Vector3.ZERO) * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return arrays


## The same corners, in the same order, as Godot gives a CylinderMesh.
static func _cylinder_arrays(c: CylinderMesh) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var round_ := c.radial_segments
	var slope := (c.bottom_radius - c.top_radius) / c.height
	for j in c.rings + 2:
		var v := j / float(c.rings + 1)
		var r := lerpf(c.top_radius, c.bottom_radius, v)
		for i in round_ + 1:
			var a := (i % round_) * TAU / round_
			verts.append(Vector3(sin(a) * r, c.height * (0.5 - v), cos(a) * r))
			normals.append(Vector3(sin(a), slope, cos(a)).normalized())
			uvs.append(Vector2(i / float(round_), v * 0.5))
			if i > 0 and j > 0:
				var here := j * (round_ + 1) + i
				var above := here - round_ - 1
				indices.append_array([above - 1, above, here - 1, above, here, here - 1])
	for top: bool in [true, false]:
		var r := c.top_radius if top else c.bottom_radius
		if r <= 0.0 or not (c.cap_top if top else c.cap_bottom):
			continue
		var side := 1.0 if top else -1.0
		var middle := verts.size()
		verts.append(Vector3(0, c.height * 0.5 * side, 0))
		normals.append(Vector3(0, side, 0))
		uvs.append(Vector2(0.25 if top else 0.75, 0.75))
		for i in round_ + 1:
			var a := (i % round_) * TAU / round_
			verts.append(Vector3(sin(a) * r, c.height * 0.5 * side, cos(a) * r))
			normals.append(Vector3(0, side, 0))
			uvs.append(Vector2((sin(a) + 1.0) * 0.25 + (0.0 if top else 0.5), (1.0 + cos(a) * side) * 0.25 + 0.5))
			if i > 0:
				indices.append_array([middle, middle + i + 1, middle + i] if top else [middle, middle + i, middle + i + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Finishes a hand-built shape, keeping its corners at hand for merged().
static func _finish(st: SurfaceTool) -> ArrayMesh:
	var arrays := st.commit_to_arrays()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("arrays", arrays)
	return mesh


## A smooth closed outline through a few points.
static func smooth(points: Array, steps := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for i in n:
		for k in steps:
			out.append((points[i] as Vector2).cubic_interpolate(points[(i + 1) % n], points[(i + n - 1) % n], points[(i + 2) % n], k / float(steps)))
	return out


## A flat shape with some thickness, lying on the ground, with a softly rounded top edge.
## The outline is in metres: x across, y toward the viewer.
static func slab(outline: PackedVector2Array, height: float, bevel := 0.02) -> ArrayMesh:
	if Geometry2D.is_polygon_clockwise(outline):
		outline = outline.duplicate()
		outline.reverse()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := outline.size()
	var inner := PackedVector2Array()
	for i in n:
		var along := (outline[(i + 1) % n] - outline[(i + n - 1) % n]).normalized()
		inner.append(outline[i] - along.orthogonal() * bevel * (1.0 if Geometry2D.is_point_in_polygon(outline[i] - along.orthogonal() * 0.002, outline) else -1.0))
	var rings: Array = [[outline, 0.0], [outline, height - bevel], [inner, height]]
	for r in 2:
		for i in n:
			var j := (i + 1) % n
			var a := Vector3(rings[r][0][i].x, rings[r][1], rings[r][0][i].y)
			var b := Vector3(rings[r][0][j].x, rings[r][1], rings[r][0][j].y)
			var c := Vector3(rings[r + 1][0][i].x, rings[r + 1][1], rings[r + 1][0][i].y)
			var d := Vector3(rings[r + 1][0][j].x, rings[r + 1][1], rings[r + 1][0][j].y)
			var away := Vector3(b.z - a.z, 0.0, a.x - b.x).normalized()
			var probe := (outline[i] + outline[j]) / 2.0 + Vector2(away.x, away.z) * 0.002
			if Geometry2D.is_point_in_polygon(probe, outline):
				away = -away
			st.set_normal((away + Vector3.UP * r).normalized())
			# Godot shows the side whose corners run clockwise.
			var facing := (c - a).cross(b - a).dot(away) > 0.0
			for v: Vector3 in ([a, b, c, b, d, c] if facing else [a, c, b, b, c, d]):
				st.add_vertex(v)
	st.set_normal(Vector3.UP)
	for i in Geometry2D.triangulate_polygon(inner):
		st.add_vertex(Vector3(inner[i].x, height, inner[i].y))
	return _finish(st)


## The outline of an animal skin laid out flat, one unit from the middle to each end.
static func pelt(fluffy: bool) -> PackedVector2Array:
	var half: Array[Vector2] = [Vector2(0.0, -1.0), Vector2(0.20, -0.95), Vector2(0.27, -0.74), Vector2(0.46, -0.64), Vector2(0.80, -0.74), Vector2(0.90, -0.56),
			Vector2(0.68, -0.36), Vector2(0.60, 0.0), Vector2(0.66, 0.34), Vector2(0.92, 0.60), Vector2(0.80, 0.78), Vector2(0.48, 0.70), Vector2(0.14, 0.76), Vector2(0.07, 1.0)]
	if fluffy:  # a rabbit's: rounder, with stubby legs
		half = [Vector2(0.0, -0.86), Vector2(0.26, -0.80), Vector2(0.40, -0.58), Vector2(0.72, -0.56), Vector2(0.78, -0.32),
				Vector2(0.62, -0.10), Vector2(0.68, 0.18), Vector2(0.86, 0.46), Vector2(0.72, 0.70), Vector2(0.40, 0.68), Vector2(0.16, 0.80)]
	var all: Array = half.duplicate()
	for i in range(half.size() - 1, 0, -1):
		all.append(Vector2(-half[i].x, half[i].y))
	return smooth(all, 4)


## A T-bone steak seen from above, about one unit across: "fat", "meat", "loin" and "bone" outlines.
static func steak_shape(what: String) -> PackedVector2Array:
	match what:
		"fat":
			return smooth([Vector2(-0.98, -0.10), Vector2(-0.84, -0.56), Vector2(-0.40, -0.76), Vector2(0.10, -0.70), Vector2(0.62, -0.66), Vector2(0.96, -0.30),
					Vector2(0.92, 0.12), Vector2(0.56, 0.36), Vector2(0.30, 0.62), Vector2(0.02, 0.82), Vector2(-0.24, 0.66), Vector2(-0.62, 0.52), Vector2(-0.90, 0.26)])
		"meat":  # the big piece on the left of the bone
			return smooth([Vector2(-0.84, -0.08), Vector2(-0.72, -0.44), Vector2(-0.40, -0.52), Vector2(-0.10, -0.46), Vector2(-0.07, -0.05), Vector2(-0.06, 0.52), Vector2(-0.26, 0.50), Vector2(-0.58, 0.38), Vector2(-0.78, 0.20)])
		"loin":  # the small piece on the right
			return smooth([Vector2(0.12, -0.44), Vector2(0.54, -0.46), Vector2(0.80, -0.24), Vector2(0.76, 0.04), Vector2(0.44, 0.22), Vector2(0.18, 0.44), Vector2(0.12, 0.10)])
	return smooth([Vector2(-0.52, -0.72), Vector2(-0.10, -0.68), Vector2(0.40, -0.70), Vector2(0.58, -0.60), Vector2(0.40, -0.50), Vector2(0.12, -0.46), Vector2(0.08, -0.10), Vector2(0.10, 0.46), Vector2(0.02, 0.60),
			Vector2(-0.05, 0.46), Vector2(-0.04, -0.10), Vector2(-0.10, -0.50), Vector2(-0.44, -0.56)], 3)


static func scaled(shape: PackedVector2Array, by: float, stretch := 1.0) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(by, by * stretch), 0.0, Vector2.ZERO) * shape


static func part(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO,
		rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


## Identical shapes are shared, so the graphics card can draw them in one go.
static var _shapes := {}


static func sphere(radius: float, segments := 12) -> SphereMesh:
	var key := [0, radius, segments]
	if _shapes.has(key):
		return _shapes[key]
	var m := SphereMesh.new()
	_shapes[key] = m
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = maxi(segments / 2, 3)
	return m


static func cylinder(top: float, bottom: float, height: float, segments := 9) -> CylinderMesh:
	var key := [1, top, bottom, height, segments]
	if _shapes.has(key):
		return _shapes[key]
	var m := CylinderMesh.new()
	_shapes[key] = m
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	return m


static func capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 14
	m.rings = 4
	return m


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static var _models := {}  # file -> its shapes, by name


## A shape from models/world, made by tools/blender/make_world.py.
static func model(file: String, name_: String) -> ArrayMesh:
	if not _models.has(file):
		var all := {}
		var scene: Node = (load("res://models/world/%s.glb" % file) as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			all[str(mi.name)] = mi.mesh
		scene.free()
		_models[file] = all
	return _models[file][name_]


## The same shape with its surfaces painted: each one named in Blender gets the material of that name.
static func dressed(file: String, name_: String, materials: Dictionary) -> ArrayMesh:
	var mesh := model(file, name_)
	for i in mesh.get_surface_count():
		var called := mesh.surface_get_material(i).resource_name if mesh.surface_get_material(i) else ""
		if materials.has(called):
			mesh.surface_set_material(i, materials[called])
	return mesh


static var _surfaces := {}


## One of the painted surfaces in textures/world. `wrapped` lays it on from three sides, for shapes that have no
## picture of their own wrapped round them; `size` is then how many metres one picture covers.
static func surface(what: String, color: Color, wrapped := false, size := 1.0, bumpy := 1.0) -> StandardMaterial3D:
	var key := [what, color, wrapped, size, bumpy]
	if _surfaces.has(key):
		return _surfaces[key]
	var m := mat(Color(color.r * 2.0, color.g * 2.0, color.b * 2.0), 0.88)  # the pictures are half as bright as they should end up
	m.albedo_texture = load("res://textures/world/%s_paint.png" % what)
	m.normal_enabled = true
	m.normal_texture = load("res://textures/world/%s_bump.png" % what)
	m.normal_scale = bumpy
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if wrapped:
		m.uv1_triplanar = true
		m.uv1_triplanar_sharpness = 5.0
		m.uv1_scale = Vector3.ONE / size
	_surfaces[key] = m
	return m


static func stone(color: Color) -> StandardMaterial3D:
	return surface("rock", color.lightened(0.10), true, 1.9, 0.42)


## A material for shapes whose corners are painted already.
static func painted(roughness := 0.85) -> StandardMaterial3D:
	if not _surfaces.has(roughness):
		var m := mat(Color.WHITE, roughness)
		m.vertex_color_use_as_albedo = true
		_surfaces[roughness] = m
	return _surfaces[roughness]


static var _rocks := {}


## A rock with worn edges, cracks and a little moss: the big ones finely made, the small ones simply.
static func rock(noise_seed: int, radius: float) -> ArrayMesh:
	var name_ := ("big%d" if radius > 0.3 else "small%d") % posmod(noise_seed, 6)
	var key := [name_, snappedf(radius, 0.001)]
	if _rocks.has(key):
		return _rocks[key]
	var arrays: Array = _arrays(model("stones", name_)).duplicate()
	arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(Vector3.ONE * radius), Vector3.ZERO) * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("arrays", arrays)
	_rocks[key] = mesh
	return mesh


static func solid(parent: Node3D, shape: Shape3D, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = shape
	body.position = pos
	body.add_child(col)
	parent.add_child(body)


static func soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


## A puff of glowing (or smoky) particles. `colors` fade over each particle's life.
static func particles(amount: int, lifetime: float, size: float, colors: PackedColorArray,
		glow := true) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	var proc := ParticleProcessMaterial.new()
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	for i in colors.size():
		offsets.append(float(i) / float(colors.size() - 1))
	g.offsets = offsets
	g.colors = colors
	var ramp := GradientTexture1D.new()
	ramp.gradient = g
	proc.color_ramp = ramp
	proc.scale_min = 0.6
	proc.scale_max = 1.2
	p.process_material = proc
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if glow else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_dot()
	quad.material = m
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
