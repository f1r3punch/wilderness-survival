class_name Make
## Small helpers for building the cartoon shapes used all over the game.

const SWAY := preload("res://shaders/sway.gdshader")


static func mat(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


static func leaves(color: Color, strength := 0.03) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SWAY
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("strength", strength)
	return m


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
