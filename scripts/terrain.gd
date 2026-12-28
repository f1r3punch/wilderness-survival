class_name Terrain
extends Node3D
## Rolling forest ground with a flat camp clearing, a pond, and a river that drops off a cliff,
## runs through the pond and leaves the forest.

# Land sets these: where the water and the road are, and how far the ground goes. These are the first land's.
static var HALF := 102.0
const CHUNK := 17.0  # the ground is built in squares, so the ones out of sight cost nothing
const FINE := 0.5  # how detailed the ground is near camp and along the river, and further out
const COARSE := 1.0
const RIVER_CELL := 4.0
const RIVER_REACH := 13.0  # the river shapes the ground no further away than this
static var POND := Vector2(-8.0, 0.0)
static var POND_RADIUS := 4.6
const WATER_LEVEL := -0.22
static var FALLS := Vector2(-13.0, -9.0)  # foot of the waterfall, on the far side of the pond
const CLIFF_HEIGHT := 4.2
const TOP_HALF := 0.95  # half the width of the stream on the clifftop

## The faint dirt road from camp to the trader's stall.
static var ROAD: Array[Vector2] = [Vector2(0.0, -2.0), Vector2(0.9, -7.0), Vector2(1.4, -12.0), Vector2(-0.4, -18.0), Vector2(0.2, -23.0),
		Vector2(1.8, -28.0), Vector2(4.6, -34.0), Vector2(5.6, -39.0), Vector2(4.5, -44.4)]
static var INFLOW: Array[Vector2] = [FALLS - (FALLS - POND).normalized() * 0.05, Vector2(-11.6, -6.6), Vector2(-10.6, -4.6), Vector2(-9.7, -2.4)]
static var OUTFLOW: Array[Vector2] = [Vector2(-9.4, 2.6), Vector2(-10.6, 5.2), Vector2(-11.2, 9.0), Vector2(-13.8, 13.5),
		Vector2(-18.5, 17.5), Vector2(-22.5, 23.5), Vector2(-29.0, 28.5), Vector2(-34.0, 36.0), Vector2(-42.0, 44.0), Vector2(-52.0, 53.0), Vector2(-62.0, 63.0), Vector2(-74.0, 76.0), Vector2(-88.0, 88.0), Vector2(-104.0, 104.0)]
var _road := _smooth(ROAD)
var _road_box := Rect2(-4.0, -48.0, 13.0, 48.0)

# Cliff directions: "back" points away from the pond into the cliff, "side" runs along its face.
var _water: ShaderMaterial
var cliff_back := (FALLS - POND).normalized()
var cliff_side := cliff_back.orthogonal()
var inflow := _smooth(INFLOW)
var outflow := _smooth(OUTFLOW)
var _river_cells := {}  # square of the map -> the bits of river near it: [leaving, index]
const PAD_SLOPE := 0.8  # how steep the banks around levelled ground are; gentle enough to walk up
const PAD_EDGE := 0.75  # flat ground this far out from a floor
const PAD_REACH := 6.0  # nothing further than this from the middle of a floor is changed
const PAD_DEEP := 2.5  # the most the ground is dug away or filled in

var _pads := {}  # floor or soil -> [middle, direction it faces, ground height under it, half width, flat edge, reach]
var _pad_cells := {}  # square of the map -> the pads that shape it
var _chunks := {}  # corner -> its piece of ground
var _stale := {}  # corners to build again
var _material := ShaderMaterial.new()
var sheets := {}  # corner -> [cells along a side, heights with one extra row all round, colours]: what Grass grows on
var changed: Array[Vector2] = []  # corners built again since Grass last looked
var _last_spot := Vector2.INF
var _last_river := Vector3.ZERO

var _hills := FastNoiseLite.new()
var _patches := FastNoiseLite.new()


func _init() -> void:
	_hills.seed = Land.seed_for(7)
	_hills.frequency = 0.055
	_patches.seed = Land.seed_for(21)
	_patches.frequency = 0.14
	if Land.number != 0:
		_road_box = Rect2(_road[0], Vector2.ZERO)
		for p in _road:
			_road_box = _road_box.expand(p)
		_road_box = _road_box.grow(4.0)
	for leaving in [false, true]:
		var path := outflow if leaving else inflow
		for i in path.size() - 1:
			var low := path[i].min(path[i + 1]) - Vector2.ONE * RIVER_REACH
			var high := path[i].max(path[i + 1]) + Vector2.ONE * RIVER_REACH
			for cx in range(floori(low.x / RIVER_CELL), floori(high.x / RIVER_CELL) + 1):
				for cz in range(floori(low.y / RIVER_CELL), floori(high.y / RIVER_CELL) + 1):
					_river_cells.get_or_add(Vector2i(cx, cz), []).append([leaving, i])


## Distance to the pond centre, wobbled so the shore isn't a perfect circle.
## Tells the lake where she's swimming, so it doesn't foam over her. `much` is 0 when she's out of it.
func swims_at(at: Vector3, much: float) -> void:
	_water.set_shader_parameter("swimmer", Vector3(at.x, at.z, much))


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
	return CLIFF_HEIGHT - 0.2 + maxf(u - 1.4, 0.0) * (0.03 if Land.number == 0 else 0.012)


func top_bend(u: float) -> float:
	return sin(u * 0.28) * 1.6 * smoothstep(2.0, 9.0, u)


## Nearest bit of river: x = metres from its middle, y = its water level, z = its half width.
## Far from any river, x is just a very big number.
func river_at(x: float, z: float) -> Vector3:
	var p := Vector2(x, z)
	if p == _last_spot:
		return _last_river
	var best := Vector3(1e6, 0, 1)
	var from_falls := p - FALLS
	var u := from_falls.dot(cliff_back)
	if u > 0.0:
		best = Vector3(absf(from_falls.dot(cliff_side) - top_bend(u)), top_level(u), TOP_HALF)
	if (u <= 0.0 and x < 0.0) if Land.number == 0 else absf(from_falls.dot(cliff_side)) > 6.0 or u <= 0.0:
		for bit: Array in _river_cells.get(Vector2i(floori(x / RIVER_CELL), floori(z / RIVER_CELL)), []):
			var leaving: bool = bit[0]
			var i: int = bit[1]
			var path := outflow if leaving else inflow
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


## What someone standing here is walking on: "water", "sand", "stone", "dirt" or "grass".
func ground_kind(at: Vector3) -> String:
	var r := river_at(at.x, at.z)
	var pd := pond_distance(at.x, at.z)
	if (r.x < r.z + 0.3 and at.y < r.y - 0.04) or (pd < POND_RADIUS + 0.4 and at.y < WATER_LEVEL - 0.04):
		return "water"
	var from_falls := Vector2(at.x, at.z) - FALLS
	var u := from_falls.dot(cliff_back)
	if u > -0.4 and u < 1.7 and absf(from_falls.dot(cliff_side)) < 6.0:
		return "stone"
	if Vector2(at.x, at.z).length() < 3.2 or road_distance(at.x, at.z) < 0.7:
		return "dirt"
	if pd < POND_RADIUS + 1.0 or r.x < r.z + 0.7:
		return "sand"
	return "grass"


## How far a spot is from the middle of the road (a big number when nowhere near).
func road_distance(x: float, z: float) -> float:
	if x < _road_box.position.x or x > _road_box.end.x or z > _road_box.end.y or z < _road_box.position.y:
		return 100.0
	var p := Vector2(x, z)
	var best := 100.0
	for i in _road.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _road[i], _road[i + 1])))
	return best


## Levels the ground under a floor, with gentle banks around it, so a house can stand on a hillside.
func add_pad(key: Object, at: Vector3, turned: float, half := Structure.CELL / 2.0, edge := PAD_EDGE, under := 0.12, reach := PAD_REACH) -> void:
	var pad := [Vector2(at.x, at.z), Vector2.from_angle(turned), at.y - under, half, edge, reach]
	_pads[key] = pad
	for cell in _pad_squares(pad):
		_pad_cells.get_or_add(cell, []).append(pad)
	_reshape(pad[0])


func remove_pad(key: Object) -> void:
	if not _pads.has(key):
		return
	var pad: Array = _pads[key]
	_pads.erase(key)
	for cell in _pad_squares(pad):
		_pad_cells[cell].erase(pad)
		if _pad_cells[cell].is_empty():
			_pad_cells.erase(cell)
	_reshape(pad[0])


func _pad_squares(pad: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at: Vector2 = pad[0]
	var reach: float = pad[5]
	for cx in range(floori((at.x - reach) / RIVER_CELL), floori((at.x + reach) / RIVER_CELL) + 1):
		for cz in range(floori((at.y - reach) / RIVER_CELL), floori((at.y + reach) / RIVER_CELL) + 1):
			out.append(Vector2i(cx, cz))
	return out


## Builds the squares of ground around a spot again, once, at the end of this frame.
func _reshape(at: Vector2) -> void:
	if _stale.is_empty():
		_rebuild.call_deferred()
	for corner: Vector2 in _chunks:
		if Rect2(corner, Vector2.ONE * CHUNK).grow(PAD_REACH + 1.0).has_point(at):
			_stale[corner] = true


func _rebuild() -> void:
	for corner: Vector2 in _stale:
		_chunks[corner].free()
		_chunk(corner, _material)
	_stale.clear()


## The ground as it is now, levelled wherever something has been built.
func height(x: float, z: float) -> float:
	var h := natural_height(x, z)
	if _pad_cells.is_empty():
		return h
	var pads: Array = _pad_cells.get(Vector2i(floori(x / RIVER_CELL), floori(z / RIVER_CELL)), [])
	if pads.is_empty():
		return h
	var p := Vector2(x, z)
	var shaped := h
	var closest := 0.4
	var under := INF
	for pad: Array in pads:
		var from: Vector2 = p - pad[0]
		var way: Vector2 = pad[1]
		# Turning by rotation.y goes the other way round from Vector2's angles.
		var local: Vector2 = Vector2(from.x * way.x - from.y * way.y, from.x * way.y + from.y * way.x).abs() - Vector2.ONE * pad[3]
		var d: float = local.max(Vector2.ZERO).length()
		var spread := maxf(d - float(pad[4]), 0.0) * PAD_SLOPE
		shaped = clampf(shaped, pad[2] - spread, pad[2] + spread)
		if d < closest:
			closest = d
			under = pad[2]
	if under != INF:
		shaped = under
	# Leave the banks of the river and the pond alone.
	var r := river_at(x, z)
	var keep := smoothstep(r.z + 0.6, r.z + 1.9, r.x) * smoothstep(POND_RADIUS + 0.6, POND_RADIUS + 1.7, pond_distance(x, z))
	return lerpf(h, shaped, keep)


func natural_height(x: float, z: float) -> float:
	var camp := Vector2(x, z).length()
	var pd := pond_distance(x, z)
	var h := _hills.get_noise_2d(x, z) * 1.6
	h *= smoothstep(4.0, 12.0, camp) * smoothstep(POND_RADIUS + 0.5, POND_RADIUS + 6.0, pd)
	var from_falls := Vector2(x, z) - FALLS
	h *= smoothstep(3.0, 12.0, from_falls.length())
	h += smoothstep(Player.LIMIT - 3.0, Player.LIMIT + 16.0, camp) * 5.0
	var u := from_falls.dot(cliff_back)
	h += smoothstep(0.0, 1.2, u) * (1.0 - smoothstep(4.0, 10.0, absf(from_falls.dot(cliff_side)))) * CLIFF_HEIGHT
	# The lake's water is one flat square, a little bigger than the lake. No hollow in the hills under it may reach
	# down to the water, or the water shows there, on dry land. The first land has no such hollow, and stays as it was.
	if Land.number != 0:
		var off := maxf(absf(x - POND.x), absf(z - POND.y)) - POND_RADIUS
		h = maxf(h, lerpf(WATER_LEVEL + 0.12, -4.0, smoothstep(2.8, 6.0, off)))
	h -= (1.0 - smoothstep(POND_RADIUS - 2.99, POND_RADIUS + 0.4, pd)) * 1.5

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


## `road` leaves the road to the ground's own shader, which draws it finer than this could; the map wants it here.
func _color(x: float, z: float, road_too := true) -> Color:
	var n := _patches.get_noise_2d(x, z)
	var c := Color(0.29, 0.47, 0.19).lerp(Color(0.47, 0.60, 0.22), clampf(n * 1.6 + 0.5, 0.0, 1.0))
	c = c.lerp(Color(0.20, 0.35, 0.17), clampf(_patches.get_noise_2d(z * 0.6, x * 0.6) * 2.0, 0.0, 1.0))
	var dirt := 1.0 - smoothstep(1.8, 4.2, Vector2(x, z).length() + n * 1.8)
	c = c.lerp(Color(0.55, 0.39, 0.23), dirt)
	# Trodden bare in front of the trader's stall too.
	c = c.lerp(Color(0.55, 0.42, 0.26), 1.0 - smoothstep(1.7, 3.5, Vector2(x, z).distance_to(Trader.SPOT + Vector2(sin(Trader.FACING), cos(Trader.FACING)) * 0.8) + n * 1.4))
	var pd := pond_distance(x, z)
	c = c.lerp(Color(0.73, 0.62, 0.40), 1.0 - smoothstep(POND_RADIUS + 0.1, POND_RADIUS + 1.2, pd))
	var from_falls := Vector2(x, z) - FALLS
	var u := from_falls.dot(cliff_back)
	var v := absf(from_falls.dot(cliff_side))
	c = c.lerp(Color(0.44, 0.42, 0.43), smoothstep(-0.5, 0.1, u) * (1.0 - smoothstep(1.2, 1.9, u)) * (1.0 - smoothstep(5.0, 8.0, v)))
	# Worn earth along the road: patchy at the edges, with grass still poking through.
	var road := road_distance(x, z) if road_too else 100.0
	if road < 3.0:
		var worn := 1.0 - smoothstep(0.35, 1.15, road + _patches.get_noise_2d(x * 4.0, z * 4.0) * 0.45)
		c = c.lerp(Color(0.55, 0.42, 0.25), worn * (0.66 + n * 0.25))
	var r := river_at(x, z)
	c = c.lerp(Color(0.66, 0.57, 0.40), 1.0 - smoothstep(r.z + 0.1, r.z + 0.9, r.x))
	c = c.lerp(Color(0.36, 0.38, 0.33), 1.0 - smoothstep(r.z * 0.4, r.z, r.x))
	c = c.lerp(Color(0.22, 0.28, 0.24), 1.0 - smoothstep(POND_RADIUS - 2.76, POND_RADIUS - 0.6, pd))
	return c


## Where a spot is beside the road: how far from its middle (left is below zero), how far along it from camp, and
## whether it's near enough to matter, 1 to 0. That fades out past either end too.
func road_place(x: float, z: float) -> Vector3:
	if not _road_box.has_point(Vector2(x, z)):
		return Vector3(9.0, 0.0, 0.0)
	var p := Vector2(x, z)
	var best := Vector3(9.0, 0.0, 0.0)
	var gone := 0.0
	var last := _road.size() - 2
	for i in _road.size() - 1:
		var step := _road[i + 1] - _road[i]
		var t := (p - _road[i]).dot(step) / step.length_squared()
		var d := p.distance_to(_road[i] + step * clampf(t, 0.0, 1.0))
		if d < absf(best.x):
			var past := maxf(-t if i == 0 else 0.0, t - 1.0 if i == last else 0.0) * step.length()
			best = Vector3(d * (1.0 if step.cross(p - _road[i]) > 0.0 else -1.0), gone + clampf(t, 0.0, 1.0) * step.length(),
					(1.0 - smoothstep(2.0, 3.0, d)) * (1.0 - smoothstep(0.0, 0.9, past)))
		gone += step.length()
	return best


## The road from camp to the trader, as points a metre or two apart.
func road_points() -> PackedVector2Array:
	return _road


## Is this square close enough to camp or the river to need fine detail?
func _needs_detail(corner: Vector2) -> bool:
	for pad: Array in _pads.values():
		if Rect2(corner, Vector2.ONE * CHUNK).grow(PAD_REACH).has_point(pad[0]):
			return true
	var middle := corner + Vector2.ONE * CHUNK / 2.0
	if middle.length() < 45.0:
		return true
	for k in 25:
		var p := corner + Vector2(k % 5, k / 5) * CHUNK / 4.0
		if river_at(p.x, p.y).x < 5.0:
			return true
	return false


## One square of ground. Its edges hang down a little, which hides any crack between fine and coarse squares.
func _chunk(corner: Vector2, material: Material) -> void:
	var step := FINE if _needs_detail(corner) else COARSE
	var cells := int(CHUNK / step)
	var wide := cells + 3  # one extra row all round, to work out the slope at the edges
	var heights := PackedFloat32Array()
	heights.resize(wide * wide)
	for j in wide:
		for i in wide:
			heights[j * wide + i] = height(corner.x + (i - 1) * step, corner.y + (j - 1) * step)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var places := PackedVector2Array()  # beside the road
	var roads := PackedVector2Array()  # and whether it's near
	var indices := PackedInt32Array()
	var row := cells + 1
	for j in row:
		for i in row:
			var at := (j + 1) * wide + i + 1
			var x := corner.x + i * step
			var z := corner.y + j * step
			verts.append(Vector3(x, heights[at], z))
			normals.append(Vector3(heights[at - 1] - heights[at + 1], step * 2.0, heights[at - wide] - heights[at + wide]).normalized())
			var paint := _color(x, z, false)
			# See-through marks the bed of the river and the pond, where no snow lies.
			if heights[at] < WATER_LEVEL + 0.06 and (in_river(x, z, 0.3) or pond_distance(x, z) < POND_RADIUS + 0.8):
				paint.a = 0.0
			colors.append(paint)
			var beside := road_place(x, z)
			places.append(Vector2(beside.x, beside.y))
			roads.append(Vector2(beside.z, 0.0))
	for j in cells:
		for i in cells:
			var a := j * row + i
			indices.append_array([a, a + 1, a + row, a + 1, a + row + 1, a + row])
	sheets[corner] = [cells, heights, colors.duplicate()]
	if is_inside_tree():
		changed.append(corner)
	var faces := PackedVector3Array()
	for index in indices:
		faces.append(verts[index])
	for side in 4:
		var first := verts.size()
		for k in row:
			var from: int = [k, cells * row + cells - k, (cells - k) * row, k * row + cells][side]
			verts.append(verts[from] - Vector3(0, 0.5, 0))
			normals.append(normals[from])
			colors.append(colors[from])
			places.append(places[from])
			roads.append(roads[from])
			if k > 0:
				var before: int = [k - 1, cells * row + cells - k + 1, (cells - k + 1) * row, (k - 1) * row + cells][side]
				var low := first + k
				indices.append_array([before, low - 1, from, from, low - 1, low])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_TEX_UV2] = roads
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := MeshInstance3D.new()
	ground.mesh = mesh
	ground.material_override = material
	add_child(ground)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	Make.solid(ground, shape, Vector3.ZERO)
	_chunks[corner] = ground


## How bright the snow sparkles.
func glitter(much: float) -> void:
	_material.set_shader_parameter("snow_light", much)


func _ready() -> void:
	_material.shader = preload("res://shaders/ground.gdshader")
	for each: String in ["grass", "dirt"]:
		_material.set_shader_parameter(each + "_paint", load("res://textures/world/%s_paint.png" % each))
		_material.set_shader_parameter(each + "_bump", load("res://textures/world/%s_bump.png" % each))
	var across := int(HALF * 2.0 / CHUNK)
	for j in across:
		for i in across:
			_chunk(Vector2(-HALF + i * CHUNK, -HALF + j * CHUNK), _material)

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
	_water = wm
	water.position = Vector3(POND.x, WATER_LEVEL, POND.y)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	var river := River.new()
	river.terrain = self
	add_child(river)
