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


static func leaves(color: Color, strength := 0.03) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SWAY
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("strength", strength)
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


## Fades every surface of a mesh made by merged(), or makes it solid again.
static func fade(what: MeshInstance3D, on: bool, how_solid := FADE) -> void:
	for i in what.mesh.get_surface_count():
		what.set_surface_override_material(i, faded(what.mesh.surface_get_material(i), how_solid) if on else null)


## Joins many shapes into one, so the whole thing is drawn in one go.
## Each piece is [mesh, material, position, rotation or Basis (optional), scale (optional)].
static func merged(pieces: Array) -> ArrayMesh:
	var by_material := {}
	for piece: Array in pieces:
		by_material.get_or_add(piece[1], []).append(piece)
	var out := ArrayMesh.new()
	for material: Material in by_material:
		var st := SurfaceTool.new()
		for piece: Array in by_material[material]:
			var how: Variant = piece[3] if piece.size() > 3 else Vector3.ZERO
			var turn: Basis = how if how is Basis else Basis.from_euler(how)
			var size: Vector3 = piece[4] if piece.size() > 4 else Vector3.ONE
			st.append_from(piece[0], 0, Transform3D(turn * Basis.from_scale(size), piece[2]))
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, material)
	return out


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


## A lumpy, faceted rock.
static func rock(noise_seed: int, radius: float) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = 0.9
	var arrays := sphere(1.0, 11).get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in indices:
		var v := verts[i]
		var push := 1.0 + noise.get_noise_3dv(v * 1.3) * 0.55
		st.add_vertex(v * push * radius)
	st.generate_normals()
	return st.commit()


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
