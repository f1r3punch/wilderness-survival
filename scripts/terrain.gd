class_name Terrain
extends Node3D
## Rolling forest ground with a flat camp clearing and a pond dug into it.

const HALF := 45.0
const STEP := 0.5
const POND := Vector2(-8.0, 0.0)
const POND_RADIUS := 4.6
const WATER_LEVEL := -0.22

var _hills := FastNoiseLite.new()
var _patches := FastNoiseLite.new()


func _init() -> void:
	_hills.seed = 7
	_hills.frequency = 0.055
	_patches.seed = 21
	_patches.frequency = 0.14


## Distance to the pond centre, wobbled so the shore isn't a perfect circle.
func pond_distance(x: float, z: float) -> float:
	var d := Vector2(x, z) - POND
	return d.length() + _patches.get_noise_2d(x * 2.0, z * 2.0) * 0.9


func height(x: float, z: float) -> float:
	var camp := Vector2(x, z).length()
	var pd := pond_distance(x, z)
	var h := _hills.get_noise_2d(x, z) * 1.6
	h *= smoothstep(4.0, 12.0, camp) * smoothstep(POND_RADIUS + 0.5, POND_RADIUS + 6.0, pd)
	h += smoothstep(24.0, 42.0, camp) * 5.0
	h -= (1.0 - smoothstep(POND_RADIUS * 0.35, POND_RADIUS + 0.4, pd)) * 1.5
	return h


func _color(x: float, z: float) -> Color:
	var n := _patches.get_noise_2d(x, z)
	var c := Color(0.29, 0.47, 0.19).lerp(Color(0.47, 0.60, 0.22), clampf(n * 1.6 + 0.5, 0.0, 1.0))
	c = c.lerp(Color(0.20, 0.35, 0.17), clampf(_patches.get_noise_2d(z * 0.6, x * 0.6) * 2.0, 0.0, 1.0))
	var dirt := 1.0 - smoothstep(1.8, 4.2, Vector2(x, z).length() + n * 1.8)
	c = c.lerp(Color(0.55, 0.39, 0.23), dirt)
	var pd := pond_distance(x, z)
	c = c.lerp(Color(0.73, 0.62, 0.40), 1.0 - smoothstep(POND_RADIUS + 0.1, POND_RADIUS + 1.2, pd))
	c = c.lerp(Color(0.22, 0.28, 0.24), 1.0 - smoothstep(POND_RADIUS * 0.4, POND_RADIUS - 0.6, pd))
	return c


func _ready() -> void:
	var count := int(HALF * 2.0 / STEP) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in count:
		for i in count:
			var x := -HALF + i * STEP
			var z := -HALF + j * STEP
			st.set_color(_color(x, z))
			st.add_vertex(Vector3(x, height(x, z), z))
	for j in count - 1:
		for i in count - 1:
			var a := j * count + i
			var b := a + 1
			var c := a + count
			var d := c + 1
			for index in [a, b, c, b, d, c]:
				st.add_index(index)
	st.generate_normals()

	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	ground.material_override = m
	add_child(ground)
	ground.create_trimesh_collision()

	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	var size := (POND_RADIUS + 1.6) * 2.0
	plane.size = Vector2(size, size)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	water.mesh = plane
	var wm := ShaderMaterial.new()
	wm.shader = preload("res://shaders/water.gdshader")
	water.material_override = wm
	water.position = Vector3(POND.x, WATER_LEVEL, POND.y)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
