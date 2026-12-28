class_name Grass
extends Node3D
## The thick grass all over the forest. There is far too much of it to plant, so a carpet of clumps is laid
## where the camera is looking, and shaders/grass.gdshader gives each clump its place, height and colour from three
## pictures of the whole land that are kept here: how high the ground is, what colour, and where the grass is cut short.

const PATCH := 6.0  # the carpet is laid in squares, so the ones out of sight cost nothing
const ACROSS := 13  # squares along each side of the carpet
const REACH := 31.0
const MANY := 420  # clumps in a square with the slider at 100%
const CLOSE := 27.0  # further from the camera than this, simpler clumps are enough
const FINE := 0.25  # how finely the grass can be cut
const COPIES := 3.0  # metres round something new that are looked at again

static var density := -1.0  # the slider in the menu; below zero until someone has moved it

var terrain: Terrain
var scenery: Scenery
var player: Player
var camera: Camera3D
var bare_spots: Array = []  # [middle, how far, how short it is kept] for things that stand there for good

var _material := ShaderMaterial.new()
var _clumps := MultiMesh.new()
var _far_clumps := MultiMesh.new()
var _sorted_at := Vector3.INF  # where the camera was when the squares were last sorted into close and far
var _patches: Array[MultiMeshInstance3D] = []
var _wide := 0  # corners of the ground along each side of the land
var _heights: Image
var _paints: Image
var _trims: Image
var _height_map: ImageTexture
var _paint_map: ImageTexture
var _trim_map: ImageTexture
var _known := {}  # corners of the ground that are in the pictures
var _laid := Vector2i(9999, 9999)
var _stale := {}  # little squares to be cut again
var _trims_changed := false


## How thick it is: full on a computer, and thinner to begin with on the iPad.
static func thickness() -> float:
	return density if density >= 0.0 else 40.0 if TouchControls.on else 100.0


func _ready() -> void:
	var half := Terrain.HALF
	_wide = int(half * 2.0 / Terrain.FINE) + 1
	_heights = Image.create(_wide, _wide, false, Image.FORMAT_RH)
	_paints = Image.create(_wide, _wide, false, Image.FORMAT_RGBA8)
	var fine := int(half * 2.0 / FINE)
	_trims = Image.create(fine, fine, false, Image.FORMAT_R8)
	_trims.fill(Color.WHITE)
	_along_road()
	for p in scenery.pickups:
		_trim(Vector2(p.position.x, p.position.z), 0.55, 0.32)
	for spot: Array in bare_spots:
		_trim(spot[0], spot[1], spot[2])
	_height_map = ImageTexture.create_from_image(_heights)
	_paint_map = ImageTexture.create_from_image(_paints)
	_trim_map = ImageTexture.create_from_image(_trims)
	_material.shader = preload("res://shaders/grass.gdshader")
	_material.set_shader_parameter("heights", _height_map)
	_material.set_shader_parameter("paints", _paint_map)
	_material.set_shader_parameter("trims", _trim_map)
	_material.set_shader_parameter("lands", Vector4(-half, -half, half * 2.0, 1.0 / _wide))

	for lot: MultiMesh in [_clumps, _far_clumps]:
		lot.transform_format = MultiMesh.TRANSFORM_3D
		lot.mesh = clump(lot == _far_clumps)
		lot.instance_count = MANY * 2
	# Spread evenly however few are shown: each one takes the next step of a sequence that never bunches up.
	for i in MANY * 2:
		for lot: MultiMesh in [_clumps, _far_clumps]:
			lot.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(fposmod(i * 0.7548776662, 1.0) * PATCH, 0, fposmod(i * 0.5698402910, 1.0) * PATCH)))
	for i in ACROSS * ACROSS:
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = _clumps
		patch.material_override = _material
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.custom_aabb = AABB(Vector3(-0.4, -14, -0.4), Vector3(PATCH + 0.8, 34, PATCH + 0.8))
		add_child(patch)
		_patches.append(patch)
	thicken()


## A few broad leaves from one root. They are one unit tall; the shader decides how high they grow.
## Far off, fewer of them and a single triangle each are enough.
static func clump(simple := false) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 12
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var leaves := 3 if simple else 5
	for i in leaves:
		var a := i * TAU / leaves + dice.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)).rotated(Vector3.UP, dice.randf_range(-0.7, 0.7)) * 0.085 * dice.randf_range(0.8, 1.15) * (1.35 if simple else 1.0)
		var root := out * dice.randf_range(0.2, 1.0) * 0.1
		var long := dice.randf_range(0.62, 1.0)
		var tip := root + out * 0.3 * dice.randf_range(0.6, 1.2) + Vector3.UP * long * 0.9
		var belly := root.lerp(tip, 0.45) + Vector3.UP * long * 0.08
		var first := verts.size()
		for corner: Vector3 in ([root - side, root + side, tip] if simple else [root, belly - side, belly + side, tip]):
			verts.append(corner)
			uvs.append(Vector2(0.5, corner.y))  # how far up the leaf this corner is
		indices.append_array([first, first + 1, first + 2] if simple else [first, first + 1, first + 2, first + 1, first + 3, first + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Shows as much as the slider asks for.
func thicken() -> void:
	var much := thickness() / 100.0
	_clumps.visible_instance_count = clampi(int(MANY * much), 0, MANY * 2)
	_far_clumps.visible_instance_count = _clumps.visible_instance_count
	visible = much > 0.0


## The ruts of the road are bare, with short grass between them and longer at the edges.
func _along_road() -> void:
	var seen := {}
	for p in terrain.road_points():
		for j in range(-9, 10):
			for i in range(-9, 10):
				seen[Vector2i((p + Vector2(i, j) * FINE + Vector2.ONE * Terrain.HALF) / FINE)] = true
	for cell: Vector2i in seen:
		_trims.set_pixelv(cell, Color(_road_trim(cell), 0, 0))


func _road_trim(cell: Vector2i) -> float:
	var p := (Vector2(cell) + Vector2.ONE * 0.5) * FINE - Vector2.ONE * Terrain.HALF
	var place := terrain.road_place(p.x, p.y)
	var beside := absf(place.x)
	if beside > 1.9:
		return 1.0
	return maxf(smoothstep(0.85, 1.45, beside), 0.46 * smoothstep(0.24, 0.06, beside) * smoothstep(1.5, 5.0, place.y))


func _trim(middle: Vector2, far: float, to: float) -> void:
	var from := Vector2i((middle - Vector2.ONE * far + Vector2.ONE * Terrain.HALF) / FINE)
	var last := Vector2i((middle + Vector2.ONE * far + Vector2.ONE * Terrain.HALF) / FINE)
	for y in range(maxi(from.y, 0), mini(last.y + 1, _trims.get_height())):
		for x in range(maxi(from.x, 0), mini(last.x + 1, _trims.get_width())):
			var p := (Vector2(x, y) + Vector2.ONE * 0.5) * FINE - Vector2.ONE * Terrain.HALF
			var short := lerpf(to, 1.0, smoothstep(far * 0.55, far, p.distance_to(middle)))
			if short < _trims.get_pixel(x, y).r:
				_trims.set_pixel(x, y, Color(short, 0, 0))
	_trims_changed = true


## Something was built, dug, dropped or taken away here: cuts the grass round it again, once this frame is over.
func look_again(at: Vector3, far := COPIES) -> void:
	var from := Vector2i((Vector2(at.x - far, at.z - far) + Vector2.ONE * Terrain.HALF) / FINE)
	for y in int(far * 2.0 / FINE) + 1:
		for x in int(far * 2.0 / FINE) + 1:
			_stale[from + Vector2i(x, y)] = true


func _cut() -> void:
	var box := Rect2(Vector2(_stale.keys()[0]), Vector2.ZERO)
	for cell: Vector2i in _stale:
		box = box.expand(Vector2(cell))
	var area := Rect2(box.position * FINE - Vector2.ONE * Terrain.HALF, box.size * FINE).grow(3.0)
	var built: Array[Structure] = []
	for s: Structure in scenery.standing.call() if scenery.standing.is_valid() else []:
		if s.slot() in ["floor", "free", "furniture"] and area.has_point(Vector2(s.position.x, s.position.z)):
			built.append(s)
	var squares := {}  # the same things, by where they are
	for s in built:
		var reach := 2.0
		for y in range(floori((s.position.z - reach) / 2.0), floori((s.position.z + reach) / 2.0) + 1):
			for x in range(floori((s.position.x - reach) / 2.0), floori((s.position.x + reach) / 2.0) + 1):
				squares.get_or_add(Vector2i(x, y), []).append(s)
	for cell: Vector2i in _stale:
		if cell.x < 0 or cell.y < 0 or cell.x >= _trims.get_width() or cell.y >= _trims.get_height():
			continue
		var p := (Vector2(cell) + Vector2.ONE * 0.5) * FINE - Vector2.ONE * Terrain.HALF
		var short := _road_trim(cell)
		for s: Structure in squares.get(Vector2i(floori(p.x / 2.0), floori(p.y / 2.0)), []):
			var at := Vector3(p.x, s.position.y, p.y)
			if s.covers(at, 0.16) if s.slot() == "floor" else s.inside(at).length() < s.footprint * 0.85:
				short = 0.0
				break
		if short > 0.0 and scenery.bare.is_valid() and scenery.bare.call(p.x, p.y, 0.12):
			short = 0.0
		_trims.set_pixelv(cell, Color(short, 0, 0))
	_stale.clear()
	for p in scenery.pickups:
		if area.has_point(Vector2(p.position.x, p.position.z)):
			_trim(Vector2(p.position.x, p.position.z), 0.55, 0.32)
	for spot: Array in bare_spots:
		if area.has_point(spot[0]):
			_trim(spot[0], spot[1], spot[2])
	_trims_changed = true


## Copies one square of ground into the pictures.
func _learn(corner: Vector2) -> void:
	var sheet: Array = terrain.sheets[corner]
	var cells: int = sheet[0]
	var tops: PackedFloat32Array = sheet[1]
	var colors: PackedColorArray = sheet[2]
	var many := int(Terrain.CHUNK / Terrain.FINE)
	var step := many / cells  # corners of the picture for each corner of the ground: 1 where it's fine, else 2
	var from := Vector2i(((corner + Vector2.ONE * Terrain.HALF) / Terrain.FINE).round())
	for y in many + 1:
		var y0 := mini(y / step, cells)
		var y1 := mini(y0 + (1 if y % step else 0), cells)
		for x in many + 1:
			var x0 := mini(x / step, cells)
			var x1 := mini(x0 + (1 if x % step else 0), cells)
			var high := (tops[(y0 + 1) * (cells + 3) + x0 + 1] + tops[(y1 + 1) * (cells + 3) + x1 + 1]) * 0.5
			var paint := colors[y0 * (cells + 1) + x0]
			if x1 != x0 or y1 != y0:
				paint = paint.lerp(colors[y1 * (cells + 1) + x1], 0.5)
			paint.a = 0.0 if paint.a < 0.5 else green(paint)
			_heights.set_pixel(from.x + x, from.y + y, Color(high, 0, 0))
			_paints.set_pixel(from.x + x, from.y + y, paint)
	_known[corner] = true


## How much of a colour is grass: the same sum as season_green() in the shaders.
static func green(paint: Color) -> float:
	var c := paint.srgb_to_linear()
	return clampf((c.g - maxf(c.r, c.b)) / maxf(c.g, 0.001) * 5.0, 0.0, 1.0)


func _process(_delta: float) -> void:
	if not visible or camera == null:
		return
	# The carpet lies where the camera is looking.
	var eye := camera.global_position
	var way := -camera.global_basis.z
	var far := clampf((eye.y - player.position.y) / maxf(-way.y, 0.05), 4.0, 26.0)
	var look := Vector2(eye.x, eye.z) + Vector2(way.x, way.z) * far
	var ahead := Vector2(way.x, way.z).normalized() * 5.0
	lay(look + ahead)
	_material.set_shader_parameter("middle", Vector4(look.x + ahead.x, look.y + ahead.y, REACH, 0))
	# Squares of the carpet too far off to show aren't drawn at all.
	for patch in _patches:
		patch.visible = Vector2(patch.position.x + PATCH / 2.0, patch.position.z + PATCH / 2.0).distance_to(look + ahead) < REACH + PATCH * 0.71
	var feet := player.position
	_material.set_shader_parameter("tread", Vector4(feet.x, feet.y, feet.z, 1.0))
	if eye.distance_to(_sorted_at) > 1.5:
		_sorted_at = eye
		for patch in _patches:
			var gap := Vector3(patch.position.x + PATCH / 2.0, player.position.y, patch.position.z + PATCH / 2.0).distance_to(eye)
			patch.multimesh = _clumps if gap < CLOSE else _far_clumps
	if not _stale.is_empty():
		_cut()
	if _trims_changed:
		_trims_changed = false
		_trim_map.update(_trims)


func lay(middle: Vector2) -> void:
	var again := false
	for corner in terrain.changed:
		again = _known.erase(corner) or again
	terrain.changed.clear()
	var here := Vector2i((middle / PATCH).floor())
	if here != _laid or again:
		_laid = here
		_sorted_at = Vector3.INF
		for i in _patches.size():
			_patches[i].position = Vector3((here.x + i % ACROSS - ACROSS / 2) * PATCH, 0, (here.y + i / ACROSS - ACROSS / 2) * PATCH)
		var news := false
		var room := REACH + PATCH
		for corner: Vector2 in terrain.sheets:
			if not _known.has(corner) and Rect2(corner, Vector2.ONE * Terrain.CHUNK).grow(room).has_point(middle):
				_learn(corner)
				news = true
		if news:
			_height_map.update(_heights)
			_paint_map.update(_paints)
