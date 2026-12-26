class_name Terrain
extends Node3D
## Rolling forest ground with a flat camp clearing, a pond, and a river that drops off a cliff,
## runs through the pond and leaves the forest.

const HALF := 62.0
const STEP := 0.5
const POND := Vector2(-8.0, 0.0)
const POND_RADIUS := 4.6
const WATER_LEVEL := -0.22
const FALLS := Vector2(-13.0, -9.0)  # foot of the waterfall, on the far side of the pond
const CLIFF_HEIGHT := 4.2
const TOP_HALF := 0.95  # half the width of the stream on the clifftop

# Cliff directions: "back" points away from the pond into the cliff, "side" runs along its face.
var cliff_back := (FALLS - POND).normalized()
var cliff_side := cliff_back.orthogonal()
var inflow := _smooth([FALLS - cliff_back * 0.05, Vector2(-11.6, -6.6), Vector2(-10.6, -4.6), Vector2(-9.7, -2.4)])
var outflow := _smooth([Vector2(-9.4, 2.6), Vector2(-10.6, 5.2), Vector2(-11.2, 9.0), Vector2(-13.8, 13.5),
		Vector2(-18.5, 17.5), Vector2(-22.5, 23.5), Vector2(-29.0, 28.5), Vector2(-34.0, 36.0), Vector2(-42.0, 44.0), Vector2(-52.0, 53.0), Vector2(-62.0, 63.0)])
var _last_spot := Vector2.INF
var _last_river := Vector3.ZERO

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


static func _smooth(points: Array[Vector2]) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size() - 1:
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 2, points.size() - 1)]
		for k in 6:
			out.append(points[i].cubic_interpolate(points[i + 1], before, after, k / 6.0))
	out.append(points[-1])
	return out


## t runs 0 to 1 downstream.
func half_width(t: float, leaving: bool) -> float:
	return 1.2 if leaving else 1.1 + 0.9 * (1.0 - smoothstep(0.0, 0.4, t))


func level(t: float, leaving: bool) -> float:
	return lerpf(-0.17, -1.2, t * t) if leaving else lerpf(-0.05, -0.17, t)


## A spot measured from the falls: u metres back into the cliff, v metres along its face.
func cliff_point(u: float, v: float, y: float) -> Vector3:
	var p := FALLS + cliff_back * u + cliff_side * v
	return Vector3(p.x, y, p.y)


func top_level(u: float) -> float:
	return CLIFF_HEIGHT - 0.2 + maxf(u - 1.4, 0.0) * 0.03


func top_bend(u: float) -> float:
	return sin(u * 0.28) * 1.6 * smoothstep(2.0, 9.0, u)


## Nearest bit of river: x = metres from its middle, y = its water level, z = its half width.
func river_at(x: float, z: float) -> Vector3:
	var p := Vector2(x, z)
	if p == _last_spot:
		return _last_river
	var best := Vector3(INF, 0, 1)
	var from_falls := p - FALLS
	var u := from_falls.dot(cliff_back)
	if u > 0.0:
		best = Vector3(absf(from_falls.dot(cliff_side) - top_bend(u)), top_level(u), TOP_HALF)
	elif x < 0.0:
		for leaving in [false, true]:
			var path := outflow if leaving else inflow
			for i in path.size() - 1:
				var near := Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])
				var d := near.distance_to(p)
				if d < best.x:
					var t := (i + near.distance_to(path[i]) / path[i].distance_to(path[i + 1])) / (path.size() - 1)
					best = Vector3(d, level(t, leaving), half_width(t, leaving))
	_last_spot = p
	_last_river = best
	return best


## True where trees, grass and so on would be standing in the river or hiding the falls.
func in_river(x: float, z: float, margin: float) -> bool:
	var r := river_at(x, z)
	return r.x < r.z + margin


func hides_falls(x: float, z: float) -> bool:
	var p := Vector2(x, z) - FALLS
	var u := p.dot(cliff_back)
	return u > -8.0 and u < 3.0 and absf(p.dot(cliff_side)) < 5.0


## What someone standing here is walking on: "water", "stone", "dirt" or "grass".
func ground_kind(at: Vector3) -> String:
	var r := river_at(at.x, at.z)
	var pd := pond_distance(at.x, at.z)
	if (r.x < r.z + 0.3 and at.y < r.y - 0.04) or (pd < POND_RADIUS + 0.4 and at.y < WATER_LEVEL - 0.04):
		return "water"
	var from_falls := Vector2(at.x, at.z) - FALLS
	var u := from_falls.dot(cliff_back)
	if u > -0.4 and u < 1.7 and absf(from_falls.dot(cliff_side)) < 6.0:
		return "stone"
	if Vector2(at.x, at.z).length() < 3.2 or pd < POND_RADIUS + 1.0 or r.x < r.z + 0.7:
		return "dirt"
	return "grass"


func height(x: float, z: float) -> float:
	var camp := Vector2(x, z).length()
	var pd := pond_distance(x, z)
	var h := _hills.get_noise_2d(x, z) * 1.6
	h *= smoothstep(4.0, 12.0, camp) * smoothstep(POND_RADIUS + 0.5, POND_RADIUS + 6.0, pd)
	var from_falls := Vector2(x, z) - FALLS
	h *= smoothstep(3.0, 12.0, from_falls.length())
	h += smoothstep(37.0, 56.0, camp) * 5.0
	var u := from_falls.dot(cliff_back)
	h += smoothstep(0.0, 1.2, u) * (1.0 - smoothstep(4.0, 10.0, absf(from_falls.dot(cliff_side)))) * CLIFF_HEIGHT
	h -= (1.0 - smoothstep(POND_RADIUS * 0.35, POND_RADIUS + 0.4, pd)) * 1.5

	# Dig the river channel, with low banks that always hold the water in.
	var r := river_at(x, z)
	var half := r.z
	if r.x > half + 9.0:
		return h
	var channel := lerpf(r.y - 0.4, r.y + 0.24, smoothstep(half * 0.5, half + 0.4, r.x))
	if (u > 0.0 and u < 1.5) or pd < POND_RADIUS + 0.5:
		return minf(h, channel) if r.x < half + 0.6 else h
	var bank := 1.2 + maxf(h - r.y, 0.0) * 0.9
	return lerpf(channel, h, smoothstep(half + 0.6, half + 0.6 + bank, r.x))


func _color(x: float, z: float) -> Color:
	var n := _patches.get_noise_2d(x, z)
	var c := Color(0.29, 0.47, 0.19).lerp(Color(0.47, 0.60, 0.22), clampf(n * 1.6 + 0.5, 0.0, 1.0))
	c = c.lerp(Color(0.20, 0.35, 0.17), clampf(_patches.get_noise_2d(z * 0.6, x * 0.6) * 2.0, 0.0, 1.0))
	var dirt := 1.0 - smoothstep(1.8, 4.2, Vector2(x, z).length() + n * 1.8)
	c = c.lerp(Color(0.55, 0.39, 0.23), dirt)
	var pd := pond_distance(x, z)
	c = c.lerp(Color(0.73, 0.62, 0.40), 1.0 - smoothstep(POND_RADIUS + 0.1, POND_RADIUS + 1.2, pd))
	var from_falls := Vector2(x, z) - FALLS
	var u := from_falls.dot(cliff_back)
	var v := absf(from_falls.dot(cliff_side))
	c = c.lerp(Color(0.44, 0.42, 0.43), smoothstep(-0.5, 0.1, u) * (1.0 - smoothstep(1.2, 1.9, u)) * (1.0 - smoothstep(5.0, 8.0, v)))
	var r := river_at(x, z)
	c = c.lerp(Color(0.66, 0.57, 0.40), 1.0 - smoothstep(r.z + 0.1, r.z + 0.9, r.x))
	c = c.lerp(Color(0.36, 0.38, 0.33), 1.0 - smoothstep(r.z * 0.4, r.z, r.x))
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

	var river := River.new()
	river.terrain = self
	add_child(river)
