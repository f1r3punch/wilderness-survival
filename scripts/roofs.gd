class_name Roofs
## The shape of one square of roof that fits itself to the squares around it. The whole roof climbs from the outer
## edge of the house, one RISE for each square inward and no higher than that, so wide houses are flat on top. Since
## nothing further than a square away can change a height, each square only has to look at the eight around it.
##
## A shape says how high the roof is at nine points of the square (its corners, the middles of its sides and its
## middle, row by row from the far left), which of the squares around have a roof too ("around", a bit for each of
## AROUND), which sides end in a triangle of logs ("gable") and which run into a flat roof ("flat"), a bit for each
## of Builder.SIDES. Builder works it out; this draws it.

const AROUND: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(-1, 1)]  # the first four are Builder.SIDES
const BANDS := 6  # rows of boards from the eaves to the top
const EAVE := 0.2  # how far the boards stick out past the walls
const OVER := 0.1  # and past a triangle of logs
const LIFT := 0.05  # each row is tipped up at its lower edge, over the one below
const DEEP := 0.07

static var _made := {}  # shape -> its mesh, shared by every square like it


static func mesh(shape: Dictionary) -> ArrayMesh:
	var key := [shape["high"], shape["around"], shape["gable"], shape["flat"]]
	if not _made.has(key):
		_made[key] = _build(shape)
	return _made[key]


## How high the boards are over a spot of the square, above the tops of the walls. `at` runs from -1 to 1 both ways.
static func height(shape: Dictionary, at: Vector2) -> float:
	var high: PackedFloat32Array = shape["high"]
	var x := clampf(at.x, -1.0, 1.0)
	var z := clampf(at.y, -1.0, 1.0)
	var corner := Vector2(signf(x) if x != 0.0 else 1.0, signf(z) if z != 0.0 else 1.0)
	var u := absf(x)
	var v := absf(z)
	var middle := high[4]
	var far := high[(int(corner.y) + 1) * 3 + int(corner.x) + 1]
	var side := high[3 + int(corner.x) + 1] if u > v else high[(int(corner.y) + 1) * 3 + 1]
	var out := maxf(u, v)
	var in_ := minf(u, v)
	return (middle + (side - middle) * (out - in_) + (far - middle) * in_) * Structure.RISE


static func _build(shape: Dictionary) -> ArrayMesh:
	var tones: Array[Material] = [Make.wood(Color(0.70, 0.31, 0.19)), Make.wood(Color(0.61, 0.25, 0.16)), Make.wood(Color(0.75, 0.36, 0.22))]
	var surfaces := {}  # material -> [corners, normals, places on the grain, indices]
	var half := Structure.CELL / 2.0
	var high: PackedFloat32Array = shape["high"]
	var around: int = shape["around"]
	var gable: int = shape["gable"]
	var at := func(i: int, j: int) -> Vector3:  # one of the nine points: x, height in squares, z
		return Vector3((i - 1) * half, high[j * 3 + i], (j - 1) * half)
	# Each quarter of the square is two flat triangles, split from the square's middle out to its corner.
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(2, 0), Vector2i(2, 2), Vector2i(0, 2)]:
		for side: Vector2i in [Vector2i(corner.x, 1), Vector2i(1, corner.y)]:
			_face(surfaces, tones, [at.call(1, 1), at.call(side.x, side.y), at.call(corner.x, corner.y)], gable)

	# The eaves, on the sides where the roof ends over a wall.
	for s in 4:
		if around & (1 << s) or gable & (1 << s) or shape["flat"] & (1 << s):
			continue
		var out := Vector3(AROUND[s].x, 0, AROUND[s].y)
		var ends: Array[float] = []
		var along := Vector3(out.z, 0, -out.x)
		for way: float in [-1.0, 1.0]:
			var next := AROUND.find(Vector2i(roundi(along.x * way), roundi(along.z * way)))
			var beyond := AROUND.find(AROUND[s] + AROUND[next])
			var more := 0.0
			if not around & (1 << next):
				more = OVER if gable & (1 << next) else EAVE  # round an outside corner
			elif around & (1 << beyond):
				more = -EAVE  # into an inside corner, where the eaves meet the next ones
			ends.append(more)
		var low := Structure.WALL + 0.06 - EAVE * Structure.RISE / Structure.CELL
		var top := Structure.WALL + 0.06
		_board(surfaces, tones[2], PackedVector3Array([out * half - along * half + Vector3.UP * top,
				out * half + along * half + Vector3.UP * top,
				out * (half + EAVE) + along * (half + ends[1]) + Vector3.UP * (low + LIFT),
				out * (half + EAVE) - along * (half + ends[0]) + Vector3.UP * (low + LIFT)]), along)

	# Triangles of logs under the ends that have them.
	var logs := Make.wood(Color(0.66, 0.44, 0.25))
	for s in 4:
		if not gable & (1 << s):
			continue
		var out := Vector3(AROUND[s].x, 0, AROUND[s].y)
		var along := Vector3(absf(out.z), 0, absf(out.x))
		# Boards behind the logs, right up to the roof, so nothing shows through between them.
		for way: float in [-1.0, 1.0]:
			var foot := out * (half - 0.02) + Vector3.UP * Structure.WALL
			var end := foot + along * way * half
			var near := out + along * way
			var up_end := Vector3.UP * (height(shape, Vector2(near.x, near.z)) + 0.04)
			var up_mid := Vector3.UP * (height(shape, Vector2(out.x, out.z)) + 0.04)
			var panel := PackedVector3Array([foot, end, end + up_end, foot + up_mid])
			_polygon(surfaces, logs, panel, along)
			panel.reverse()
			_polygon(surfaces, logs, panel, along)
		for i in 4:
			var y := 0.14 + i * 0.27
			var from := INF
			var to := -INF
			for k in 101:
				var t := k / 50.0 - 1.0
				var p := out + along * t
				if height(shape, Vector2(p.x, p.z)) >= y + 0.1:
					from = minf(from, t * half)
					to = maxf(to, t * half)
			if to - from > 0.15:
				_log(surfaces, logs, out * half + along * (from + to) / 2.0 + Vector3.UP * (Structure.WALL + y), to - from, along)

	var made := ArrayMesh.new()
	for material: Material in surfaces:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surfaces[material][0]
		arrays[Mesh.ARRAY_NORMAL] = surfaces[material][1]
		arrays[Mesh.ARRAY_TEX_UV] = surfaces[material][2]
		arrays[Mesh.ARRAY_INDEX] = surfaces[material][3]
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(made.get_surface_count() - 1, material)
	return made


## Covers one flat triangle of roof with rows of boards. Its corners hold the height in squares, not metres.
static func _face(surfaces: Dictionary, tones: Array[Material], corners: Array, gable: int) -> void:
	var a: Vector3 = corners[0]
	var b: Vector3 = corners[1]
	var c: Vector3 = corners[2]
	var level := is_equal_approx(a.y, b.y) and is_equal_approx(a.y, c.y)
	# What the rows go by: how high it is, or on the flat top, how far across.
	var by := func(p: Vector3) -> float:
		return (p.z + Structure.CELL / 2.0) / Structure.CELL if level else p.y
	var rise := Plane(Vector3(a.x, a.y * Structure.RISE, a.z), Vector3(b.x, b.y * Structure.RISE, b.z), Vector3(c.x, c.y * Structure.RISE, c.z)).normal
	var along := Vector3.RIGHT if level else Vector3(rise.z, 0, -rise.x).normalized()
	for band in BANDS:
		var lower := float(band) / BANDS
		var part := _cut(_cut(corners, by, lower, 1.0), by, lower + 1.0 / BANDS, -1.0)
		if part.size() < 3:
			continue
		var out := PackedVector3Array()
		for p: Vector3 in part:
			var up := clampf((by.call(p) - lower) * BANDS, 0.0, 1.0)
			var q := Vector3(p.x, Structure.WALL + 0.06 + p.y * Structure.RISE + (0.0 if level else LIFT * (1.0 - up)), p.z)
			# Past the logs at a pointed end, so they're under cover.
			for s in 4:
				var side := Vector3(AROUND[s].x, 0, AROUND[s].y)
				if gable & (1 << s) and p.dot(side) > Structure.CELL / 2.0 - 0.001:
					q += side * OVER
			out.append(q)
		_board(surfaces, tones[(band + 1) % tones.size()], out, along)


## The part of a flat polygon where by(corner) is above `limit` (way 1) or below it (way -1).
static func _cut(corners: Array, by: Callable, limit: float, way: float) -> Array:
	var out: Array = []
	for i in corners.size():
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % corners.size()]
		var da: float = (by.call(a) - limit) * way
		var db: float = (by.call(b) - limit) * way
		if da >= -0.0001:
			out.append(a)
		if (da > 0.0001 and db < -0.0001) or (da < -0.0001 and db > 0.0001):
			out.append(a.lerp(b, da / (da - db)))
	return out


## A slab under a flat, convex top. `along` is the way its grain runs.
static func _board(surfaces: Dictionary, material: Material, top: PackedVector3Array, along: Vector3) -> void:
	var area := 0.0
	for i in top.size():
		var a := top[i]
		var b := top[(i + 1) % top.size()]
		area += a.x * b.z - b.x * a.z
	if absf(area) < 0.002:
		return
	if area < 0.0:  # clockwise seen from above, which is the side that's drawn
		top.reverse()
	var down := Vector3(0, -DEEP, 0)
	var under := PackedVector3Array()
	for p in top:
		under.append(p + down)
	under.reverse()
	_polygon(surfaces, material, top, along)
	_polygon(surfaces, material, under, along)
	for i in top.size():
		var a := top[i]
		var b := top[(i + 1) % top.size()]
		if a.distance_to(b) > 0.01:
			_polygon(surfaces, material, PackedVector3Array([b, a, a + down, b + down]), along)


static func _polygon(surfaces: Dictionary, material: Material, corners: PackedVector3Array, along: Vector3) -> void:
	var into: Array = surfaces.get_or_add(material, [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()])
	var first: int = into[0].size()
	var normal := Vector3.ZERO
	for i in range(1, corners.size() - 1):
		normal += (corners[i + 1] - corners[0]).cross(corners[i] - corners[0])
	normal = normal.normalized()
	var across := normal.cross(along).normalized()
	for p in corners:
		into[0].append(p)
		into[1].append(normal)
		into[2].append(Vector2(p.dot(across), p.dot(along)) * 0.4)
	for i in range(1, corners.size() - 1):
		into[3].append_array([first, first + i, first + i + 1])


static func _log(surfaces: Dictionary, material: Material, at: Vector3, long: float, along: Vector3) -> void:
	var shape := Make._arrays(Make.cylinder(0.12, 0.12, long, 8))
	var basis := Basis.from_euler(Vector3(PI / 2.0, 0, 0) if absf(along.z) > 0.5 else Vector3(0, 0, PI / 2.0))
	var into: Array = surfaces.get_or_add(material, [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()])
	var first: int = into[0].size()
	into[0].append_array(Transform3D(basis, at) * (shape[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	into[1].append_array(Transform3D(basis, Vector3.ZERO) * (shape[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	into[2].append_array(shape[Mesh.ARRAY_TEX_UV])
	for index: int in shape[Mesh.ARRAY_INDEX]:
		into[3].append(first + index)
