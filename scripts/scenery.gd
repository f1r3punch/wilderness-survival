class_name Scenery
extends Node3D
## Scatters trees, boulders, grass, flowers and pond decorations.
## The first forest (about 28 metres around camp) is planted by the functions near the top. The outer
## woods are added afterwards by _outer_woods(), so nothing in the first forest moves.

const NEEDLE_TREES: Array[String] = ["fir3", "fir1", "pine1", "fir2", "fir1", "pine1"]
const LEAFY_TREES: Array[String] = ["birch1", "birch2", "oak1", "oak2", "snag1", "maple1", "oak1"]
const CELL := 4.0
const FLOWER_TALL := 0.27
# Where these are is up to Land; this is the first land.
static var DEN := Vector2(22.0, -25.0)  # the bear's cave
static var DEN_WAY := -0.15  # which way it faces
static var MEADOW := Vector2(21.0, 24.0)  # an open field the deer like
static var FAR_MEADOWS: Array[Vector2] = [Vector2(-52.0, 14.0), Vector2(8.0, 62.0), Vector2(57.0, -14.0)]
static var MINES: Array[Vector2] = [Vector2(-60.0, -26.0), Vector2(62.0, 22.0), Vector2(-24.0, 64.0)]  # iron, each guarded by wolves
static var DEN_IRON: Array[Vector2] = [Vector2(25.0, -21.0), Vector2(17.8, -27.6)]  # and beside the bear
static var STONE_CIRCLE := Vector2(-6.0, -60.0)  # an old ring of standing stones to find
static var OUTER_BUSHES: Array[Vector2] = [Vector2(17.5, 27.5), Vector2(26.0, 19.5), Vector2(31.0, -6.0), Vector2(2.0, -31.0), Vector2(-3.0, 32.0),
		Vector2(-46.0, 18.0), Vector2(-57.0, 9.0), Vector2(13.0, 57.0), Vector2(3.0, 67.0), Vector2(52.0, -9.0), Vector2(62.0, -18.0),
		Vector2(-1.0, -55.0), Vector2(48.0, 38.0), Vector2(-38.0, -42.0), Vector2(44.0, -48.0), Vector2(-33.0, 58.0)]

static var BUSHES: Array[Vector2] = [
	Vector2(3.8, -2.8), Vector2(5.2, 1.6), Vector2(-1.8, -5.6), Vector2(-4.6, 6.0),
	Vector2(10.5, -6.0), Vector2(-9.0, -8.5), Vector2(8.0, 8.5), Vector2(-15.0, 6.0)]  # the ones near camp

var terrain: Terrain
var _rng := RandomNumberGenerator.new()
var _taken := {}  # square of the map -> [x, z, radius] of everything planted near it
var bare: Callable  # is (x, z) dug soil, where no grass grows; set by the game
var standing: Callable  # everything that has been built
var lawn: Grass  # the thick grass, which is cut short round things
var surface: Callable  # how high a built floor is at (x, z), or -INF; set by the game
var _faded: Array[Harvestable] = []
var harvestables: Array[Harvestable] = []
var flies: GPUParticles3D  # fireflies over the pond, which only Fireflies turns on
var pickups: Array[Pickup] = []
var landmarks: Array[Node3D] = []  # the lamps, signpost and fences along the road
var cleared := {}  # where trees, boulders and bushes were removed for good
var _meadows: Array[MultiMesh] = []  # all the grass
var _hidden := {}  # grass and flowers under a floor -> their size, to put back later
var _grid := {}  # square of the map -> the trees and boulders in it
var _groves := FastNoiseLite.new()  # where each kind of tree keeps together

static var _trees_made := {}  # kind -> its shape
static var _bark: StandardMaterial3D
static var _leaves: ShaderMaterial
static var _needles: ShaderMaterial  # firs and pines stay green all year


func _ready() -> void:
	_rng.seed = Land.seed_for(1234)
	_groves.seed = Land.seed_for(8)
	_groves.frequency = 0.035
	if Pier.built():
		add_child(Pier.new())
		for out: float in [-1.2, 0.0]:
			var end := Pier.SPOT + Pier.WAY * out
			reserve(end.x, end.y, 1.3)
	_boulders()
	_trees()
	_clear_river()
	_pond_details()
	_grass()
	_flowers()
	_loose_things()
	_outer_woods()
	_level_trading_post()
	_far_woods()
	_clear_trading_post()
	_clear_road()
	_iron()
	_roadside()
	for h in harvestables:
		_grid.get_or_add(_cell(h.position.x, h.position.z), []).append(h)
	_herbs()


## Trees between the camera and the camper fade, so you can see where you are and still feel the forest.
func clear_view(camper: Vector3, yaw: float) -> void:
	var toward := Vector2(sin(yaw), cos(yaw))
	var hiding: Array[Harvestable] = []
	# The trees in the way are all in a strip toward the camera.
	for h in near(camper.x + toward.x * 6.0, camper.z + toward.y * 6.0, 2):
		if h.tree == null or not h.alive:
			continue
		var from := Vector2(h.position.x - camper.x, h.position.z - camper.z)
		var along := from.dot(toward)
		if along > -0.5 and along < 9.0 and absf(from.cross(toward)) < 2.1:
			hiding.append(h)
			if not h.see_through:
				h.see_through = true
				Make.fade(h.tree, true)
	for h in _faded:
		if h not in hiding:
			h.see_through = false
			Make.fade(h.tree, false)
	_faded = hiding


## Marks a spot as used so nothing else is planted on top of it.
func reserve(x: float, z: float, radius: float) -> void:
	var r := radius + 1.5  # nothing asks for more room than this
	for cx in range(floori((x - r) / CELL), floori((x + r) / CELL) + 1):
		for cz in range(floori((z - r) / CELL), floori((z + r) / CELL) + 1):
			_taken.get_or_add(Vector2i(cx, cz), []).append(Vector3(x, z, radius))


func _free_spot(x: float, z: float, radius: float) -> bool:
	if terrain.pond_distance(x, z) < Terrain.POND_RADIUS + radius + 0.4:
		return false
	for t: Vector3 in _taken.get(_cell(x, z), []):
		if Vector2(x - t.x, z - t.y).length() < radius + t.z:
			return false
	return true


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.height(x, z), z)


## The ground, or the floor of a house if one has been built here.
func _on_top(x: float, z: float) -> Vector3:
	var at := _ground(x, z)
	if surface.is_valid():
		at.y = maxf(at.y, surface.call(x, z))
	return at


func _trees() -> void:
	var placed := 0
	var tries := 0
	while placed < 230 and tries < 6000:
		tries += 1
		var angle := _rng.randf() * TAU
		var dist := 8.0 + pow(_rng.randf(), 0.7) * 33.0
		var x := cos(angle) * dist
		var z := sin(angle) * dist
		# Keep the side nearest the camera open so trees don't block the view.
		if dist < 17.0 and Vector2(x, z).normalized().dot(Vector2(0.5, 0.87)) > 0.4:
			continue
		if not _free_spot(x, z, 1.4):
			continue
		placed += 1
		_tree(x, z)


func _tree(x: float, z: float) -> void:
	reserve(x, z, 1.4)
	var node := Harvestable.new()
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.35
	trunk.height = 3.0
	node.setup("tree", trunk, 1.5, 1.7)
	node.position = _ground(x, z)
	add_child(node)
	harvestables.append(node)
	var tree := node.visual
	tree.rotation.y = _rng.randf() * TAU
	tree.scale = Vector3.ONE * _rng.randf_range(0.8, 1.35)
	var needles := _rng.randf() < 0.68
	_rng.randi()  # used to choose the tree; still rolled, so nothing after it moves
	node.tree = MeshInstance3D.new()
	node.tree.mesh = tree_mesh(_kind_of_tree(x, z, needles))
	node.tree.visibility_range_end = 85.0  # the fog has swallowed it by then
	tree.add_child(node.tree)


## Which kind of tree grows here. The same kinds keep together a little, so there are birch groves and
## stands of pine, and willows grow by the water. Worked out from the spot itself, so it never changes.
func _kind_of_tree(x: float, z: float, needles: bool) -> String:
	var luck := fposmod(sin(x * 12.9898 + z * 78.233) * 43758.5453, 1.0)
	if (terrain.pond_distance(x, z) < Terrain.POND_RADIUS + 4.5 or terrain.in_river(x, z, 2.2)) and luck < 0.5:
		return "willow1"
	var place := clampf((_groves.get_noise_2d(x, z) * 1.6 + 1.0) * 0.5 + (luck - 0.5) * 0.7, 0.0, 0.999)
	var kinds: Array[String] = NEEDLE_TREES if needles else LEAFY_TREES
	return kinds[int(place * kinds.size())]


## A tree made by tools/blender/make_trees.py, in the game's own materials. Every tree of a kind shares
## one, which keeps a big forest quick to draw.
static func tree_mesh(kind: String) -> ArrayMesh:
	if _trees_made.has(kind):
		return _trees_made[kind]
	if _bark == null:
		_bark = Make.surface("bark", Color(0.52, 0.52, 0.52), true, 1.1, 0.55)
		_leaves = Make.leaves(Color(1.2, 1.2, 1.15), 0.014, 1.0)
		_needles = Make.leaves(Color(1.2, 1.2, 1.15), 0.014)
	var model: Node = (load("res://models/trees/%s.glb" % kind) as PackedScene).instantiate()
	var mesh: ArrayMesh = (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	model.free()
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, (_needles if kind.begins_with("fir") or kind.begins_with("pine") else _leaves) if mesh.surface_get_material(i).resource_name == "leaves" else _bark)
	_trees_made[kind] = mesh
	return mesh


## Everything beyond the first forest: more woods, a meadow for the deer and the bear's cave.
func _outer_woods() -> void:
	# Open up the meadow and the ground in front of the cave.
	for h in harvestables.duplicate():
		var at := Vector2(h.position.x, h.position.z)
		if at.distance_to(MEADOW) < 7.0 or at.distance_to(DEN) < 6.5:
			harvestables.erase(h)
			h.free()
	_den()
	reserve(MEADOW.x, MEADOW.y, 6.0)
	reserve(DEN.x, DEN.y, 5.5)
	for spot in OUTER_BUSHES:
		reserve(spot.x, spot.y, 1.4)

	var grey := Make.stone(Color(0.50, 0.49, 0.51))
	var warm := Make.stone(Color(0.56, 0.51, 0.45))
	for i in 34:
		var at := _outer_spot(27.0, 41.0)
		if _free_spot(at.x, at.y, 1.2) and not terrain.in_river(at.x, at.y, 1.5):
			_boulder(at.x, at.y, _rng.randf_range(0.5, 1.2), grey if i % 2 == 0 else warm)
	var placed := 0
	var tries := 0
	while placed < 240 and tries < 5000:
		tries += 1
		var at := _outer_spot(28.0, 57.0)
		if _free_spot(at.x, at.y, 1.4) and not terrain.in_river(at.x, at.y, 1.2):
			placed += 1
			_tree(at.x, at.y)
	for i in 34:
		var at := _outer_spot(19.0, 38.0)
		if _free_spot(at.x, at.y, 0.5) and not terrain.in_river(at.x, at.y, 0.5):
			_pickup("stick" if i % 5 < 3 else "stone", at.x, at.y)
	_outer_grass(5200, 28.0, 43.0)
	_meadow_flowers(MEADOW)


## Flowers all over an open field.
func _meadow_flowers(middle: Vector2) -> void:
	var heads := [[], [], []]
	for i in 90:
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * 7.0
		var x := middle.x + cos(a) * d
		var z := middle.y + sin(a) * d
		heads[i % 3].append([_ground(x, z) + Vector3(0, FLOWER_TALL, 0), Vector3(1.2, 0.7, 1.2)])
	_blossoms(heads)


## The furthest woods, from about 40 metres out to the edge of the world. Planted last of all, so
## everything closer in stays exactly where it was.
func _far_woods() -> void:
	for spot in FAR_MEADOWS:
		reserve(spot.x, spot.y, 6.0)
	reserve(STONE_CIRCLE.x, STONE_CIRCLE.y, 6.0)
	for i in range(5, OUTER_BUSHES.size()):
		reserve(OUTER_BUSHES[i].x, OUTER_BUSHES[i].y, 1.4)
	# Only trees from the ring before this one could be standing in the new clearings.
	for h in harvestables.duplicate():
		var at := Vector2(h.position.x, h.position.z)
		var clearings: Array[Vector2] = FAR_MEADOWS + ([STONE_CIRCLE] as Array[Vector2])
		if clearings.any(func(c: Vector2) -> bool: return at.distance_to(c) < 6.5) or \
				OUTER_BUSHES.slice(5 if Land.number == 0 else 0).any(func(c: Vector2) -> bool: return at.distance_to(c) < 1.8):
			harvestables.erase(h)
			h.free()
	_stone_circle()

	var grey := Make.stone(Color(0.50, 0.49, 0.51))
	var warm := Make.stone(Color(0.56, 0.51, 0.45))
	for i in Land.more(95):
		var at := _outer_spot(41.0, Land.far(80.0))
		if _free_spot(at.x, at.y, 1.2) and not terrain.in_river(at.x, at.y, 1.5):
			_boulder(at.x, at.y, _rng.randf_range(0.5, 1.4), grey if i % 2 == 0 else warm)
	var placed := 0
	var tries := 0
	while placed < Land.more(760) and tries < Land.more(6000):
		tries += 1
		var at := _outer_spot(42.0, Land.far(95.0))
		if _free_spot(at.x, at.y, 1.4) and not terrain.in_river(at.x, at.y, 1.2):
			placed += 1
			_tree(at.x, at.y)
	for i in Land.more(110):
		var at := _outer_spot(38.0, Land.far(78.0))
		if _free_spot(at.x, at.y, 0.5) and not terrain.in_river(at.x, at.y, 0.5):
			_pickup("stick" if i % 5 < 3 else "stone", at.x, at.y)
	_outer_grass(Land.more(10500), 42.0, Land.far(84.0))
	for spot in FAR_MEADOWS:
		_meadow_flowers(spot)


## Flat ground for the trader's stall.
func _level_trading_post() -> void:
	var at := _ground(Trader.SPOT.x, Trader.SPOT.y) + Vector3(0, 0.08, 0)
	for x in [-1.25, 1.25]:
		for z in [-1.0, 1.5]:
			terrain.add_pad(RefCounted.new(), at + Vector3(x, 0, z).rotated(Vector3.UP, Trader.FACING), Trader.FACING)


## Done last of all, so nothing else in the forest moves.
func _clear_trading_post() -> void:
	for h in harvestables.duplicate():
		if Vector2(h.position.x, h.position.z).distance_to(Trader.SPOT) < 6.5:
			harvestables.erase(h)
			h.free()
	for p in pickups.duplicate():
		if Vector2(p.position.x, p.position.z).distance_to(Trader.SPOT) < 4.0:
			pickups.erase(p)
			p.free()


## Keeps the road to the trader walkable. Also done last, so nothing else moves.
func _clear_road() -> void:
	for h in harvestables.duplicate():
		if terrain.road_distance(h.position.x, h.position.z) < (1.6 if h.kind == "tree" else h.reach - 0.2):
			harvestables.erase(h)
			h.free()
	for mm in _meadows:
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			if terrain.road_distance(t.origin.x, t.origin.z) < 0.75:
				t.basis = t.basis.scaled(Vector3.ONE * 0.001)
				mm.set_instance_transform(i, t)


## What makes the way to the trader a road people use: stones at its edges and pebbles in it, a signpost where it
## leaves camp, bits of old fence, and lamps that light it after dark. It has dice of its own, so nothing else moves.
func _roadside() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = Land.seed_for(501)
	var road := terrain.road_points()
	var spots := [[], [], [], []]
	var gone := 0.0
	var lamps := 7.0  # where along it the next lamp stands
	var fences := 12.0
	var signs := 4.6
	for i in road.size() - 1:
		var step := road[i + 1] - road[i]
		var way := step.normalized()
		var beside := way.orthogonal()
		for k in int(step.length() * 7.0):
			var off := dice.randf_range(0.8, 1.35) if dice.randf() < 0.72 else dice.randf_range(0.0, 0.8)
			var at := road[i] + step * dice.randf() + beside * off * (1.0 if dice.randf() < 0.5 else -1.0)
			if at.length() < 3.4 or at.distance_to(Trader.SPOT) < 2.2:
				continue
			var size := dice.randf_range(0.05, 0.13) * (1.5 if off > 0.95 and dice.randf() < 0.22 else 1.0) * (0.5 if off < 0.8 else 1.0)
			spots[dice.randi() % 4].append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(1.15, 0.7, 1.0) * size), _ground(at.x, at.y) + Vector3(0, size * 0.15, 0)))
		var before := gone
		gone += step.length()
		var turn := atan2(-way.y, way.x)
		if before <= signs and gone > signs:
			signs = INF
			var spot := _verge(road[i], beside, 1.75)
			if spot != Vector2.INF:
				_landmark("sign", spot, turn)
		if before <= lamps and gone > lamps:
			lamps += 15.0
			var side := 1.0 if int(lamps) % 2 == 0 else -1.0
			var spot := _verge(road[i], beside * side, 1.55)
			if spot != Vector2.INF:
				var lamp := _landmark("lamp", spot, atan2(-(road[i] - spot).y, (road[i] - spot).x))
				var candle := Candle.new()
				lamp.add_child(candle)
				candle.position = Vector3(0.34, 1.19, 0)
		if before <= fences and gone > fences:
			fences += dice.randf_range(9.0, 15.0)
			var side := 1.0 if dice.randf() < 0.5 else -1.0
			var spot := _verge(road[i], beside * side, 2.0)
			if spot != Vector2.INF:
				_landmark("fence%d" % (dice.randi() % 2), spot, turn + dice.randf_range(-0.1, 0.1))
	for k in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Make.rock(k, 0.29).duplicate()
		mm.mesh.surface_set_material(0, Make.stone([Color(0.56, 0.53, 0.50), Color(0.50, 0.48, 0.48), Color(0.62, 0.57, 0.50), Color(0.52, 0.46, 0.41)][k]))
		mm.instance_count = spots[k].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, (spots[k][i] as Transform3D).scaled_local(Vector3.ONE / 0.29))
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)


## Room for something beside the road here, or INF.
func _verge(middle: Vector2, beside: Vector2, off: float) -> Vector2:
	var at := middle + beside * off
	if at.distance_to(Trader.SPOT) < 3.6 or terrain.in_river(at.x, at.y, 0.6) or terrain.pond_distance(at.x, at.y) < Terrain.POND_RADIUS + 1.0 or terrain.road_distance(at.x, at.y) < off - 0.35:
		return Vector2.INF
	for h in harvestables:
		if Vector2(h.position.x, h.position.z).distance_to(at) < (1.5 if h.kind == "tree" else h.reach + 0.5):
			return Vector2.INF
	for p in pickups:
		if Vector2(p.position.x, p.position.z).distance_to(at) < 0.9:
			return Vector2.INF
	for bush in BUSHES + OUTER_BUSHES:
		if bush.distance_to(at) < 1.7:
			return Vector2.INF
	return at


func _landmark(what: String, at: Vector2, turn: float) -> Node3D:
	var node := Node3D.new()
	node.position = _ground(at.x, at.y)
	node.rotation.y = turn
	add_child(node)
	var look := Campfire.wood_look()
	look["wood"] = Make.surface("wood", Color(0.62, 0.55, 0.46))
	var mi := MeshInstance3D.new()
	mi.mesh = Make.dressed("road", what, look)
	node.add_child(mi)
	for x: float in ([-0.95, 0.95] if what.begins_with("fence") else [0.0]):
		var post := CylinderShape3D.new()
		post.radius = 0.09
		post.height = 1.2
		Make.solid(node, post, Vector3(x, 0.6, 0))
	landmarks.append(node)
	reserve(at.x, at.y, 0.6)
	return node


## Rusty veins of iron, only in dangerous places. Done last, so nothing else in the forest moves.
func _iron() -> void:
	var spots: Array[Vector2] = DEN_IRON.duplicate()
	for mine in MINES:
		for k in 3:
			spots.append(mine + Vector2.from_angle(0.6 + k * TAU / 3.0) * 2.3)
	for h in harvestables.duplicate():
		var at := Vector2(h.position.x, h.position.z)
		if MINES.any(func(m: Vector2) -> bool: return at.distance_to(m) < 5.2) or DEN_IRON.any(func(m: Vector2) -> bool: return at.distance_to(m) < 2.6):
			harvestables.erase(h)
			h.free()
	for p in pickups.duplicate():
		if spots.any(func(s: Vector2) -> bool: return s.distance_to(Vector2(p.position.x, p.position.z)) < 1.6):
			pickups.erase(p)
			p.free()
	for i in spots.size():
		_vein(spots[i], i)


func _vein(at: Vector2, which: int) -> void:
	var size := 0.85 + 0.12 * (which % 3)
	var shape := SphereShape3D.new()
	shape.radius = size * 0.95
	var node := Harvestable.new()
	node.setup("iron", shape, size * 0.3, size * 1.1 + 0.9)
	node.position = _ground(at.x, at.y)
	add_child(node)
	harvestables.append(node)
	var rock := MeshInstance3D.new()
	rock.mesh = vein_mesh(which % 3, size)
	rock.rotation.y = which * 1.9
	node.visual.add_child(rock)


## Dark rock split by seams of ore, rusty in places and bright in others.
static func vein_mesh(which: int, size: float) -> ArrayMesh:
	var ore := Make.surface("rock", Color(0.80, 0.78, 0.76), true, 1.1, 0.45)
	ore.metallic = 0.55
	ore.roughness = 0.38
	return Make.merged([[Make.model("iron", "vein%d" % which), Make.stone(Color(0.40, 0.37, 0.40)), Vector3(0, size * 0.32, 0), Vector3.ZERO, Vector3(1.1, 0.95, 1.0) * size],
			[Make.model("iron", "ore%d" % which), ore, Vector3(0, size * 0.32, 0), Vector3.ZERO, Vector3(1.1, 0.95, 1.0) * size]], true)


func _stone_circle() -> void:
	var grey := Make.stone(Color(0.50, 0.50, 0.54))
	for i in 9:
		var a := i * TAU / 9.0
		var x := STONE_CIRCLE.x + cos(a) * 4.2
		var z := STONE_CIRCLE.y + sin(a) * 4.2
		var fallen := i == 4
		var at := _ground(x, z) + Vector3(0, 0.25 if fallen else 0.9, 0)
		var lean := Vector3(PI / 2 if fallen else 0.06 * sin(i * 2.0), -a, 0.07 * cos(i * 3.0))
		Make.part(self, Make.rock(90 + i, 0.8), grey, at, lean, Vector3(0.6, 1.7, 0.95))
		var shape := SphereShape3D.new()
		shape.radius = 0.65
		Make.solid(self, shape, _ground(x, z) + Vector3(0, 0.6, 0))


## A random spot in the ring between two distances from camp, spread evenly.
func _outer_spot(near: float, far: float) -> Vector2:
	var d := sqrt(_rng.randf_range(near * near, far * far))
	return Vector2.from_angle(_rng.randf() * TAU) * d


## A pile of big rocks with a dark opening that faces the way people arrive from.
func _den() -> void:
	var den := Node3D.new()
	den.position = _ground(DEN.x, DEN.y)
	den.rotation.y = DEN_WAY
	add_child(den)
	var mats: Array[Material] = [Make.stone(Color(0.46, 0.45, 0.47)), Make.stone(Color(0.53, 0.48, 0.43))]
	var rocks: Array = [
		[Vector3(-2.1, 0.7, -1.2), 1.5], [Vector3(2.1, 0.7, -1.2), 1.5], [Vector3(-2.3, 0.35, 0.5), 0.85],
		[Vector3(2.3, 0.35, 0.5), 0.8], [Vector3(0, 2.2, -1.2), 1.7], [Vector3(-1.2, 2.0, -0.3), 0.95],
		[Vector3(1.25, 2.0, -0.35), 0.9], [Vector3(0, 0.9, -2.9), 1.8]]
	for i in rocks.size():
		var at: Vector3 = rocks[i][0]
		var size: float = rocks[i][1]
		Make.part(den, Make.rock(60 + i, size), mats[i % 2], at, Vector3(0, i * 1.3, 0), Vector3(1.1, 0.95, 1.0))
		var shape := SphereShape3D.new()
		shape.radius = size * 0.85
		Make.solid(den, shape, at)
	var dark := Make.mat(Color(0.04, 0.03, 0.04), 1.0)
	Make.part(den, Make.sphere(1.0, 16), dark, Vector3(0, 0.45, -0.1), Vector3.ZERO, Vector3(1.25, 1.35, 0.6))
	# A few old bones, so it's clear somebody lives here.
	var bone := Make.mat(Color(0.95, 0.91, 0.82))
	for spot: Vector3 in [Vector3(1.6, 0.06, 2.0), Vector3(-1.4, 0.06, 2.5), Vector3(0.5, 0.06, 3.2)]:
		var x := den.to_global(spot)
		spot.y = terrain.height(x.x, x.z) - den.position.y + 0.06
		Make.part(den, Make.capsule(0.05, 0.5), bone, spot, Vector3(0, spot.x * 2.0, PI / 2))
		for side in [-0.22, 0.22]:
			Make.part(den, Make.sphere(0.08, 7), bone, spot + Vector3(cos(spot.x * 2.0) * side, 0, -sin(spot.x * 2.0) * side))


func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


## The trees and boulders close to a spot (all those within CELL metres, and some a bit further).
func near(x: float, z: float, squares := 1) -> Array[Harvestable]:
	var out: Array[Harvestable] = []
	var c := _cell(x, z)
	for i in range(-squares, squares + 1):
		for j in range(-squares, squares + 1):
			out.append_array(_grid.get(c + Vector2i(i, j), []))
	return out


## Planted first and cleared after, so the rest of the forest stays exactly where it was.
## Takes a stump or boulder out of the world for good.
func remove(h: Harvestable) -> void:
	cleared["%.1f,%.1f" % [h.position.x, h.position.z]] = true
	harvestables.erase(h)
	_faded.erase(h)
	_grid[_cell(h.position.x, h.position.z)].erase(h)
	h.queue_free()


## Tidies up after a floor or anything else is built or taken away here: grass and flowers are hidden
## under boards and follow the ground when it is levelled, and loose things wait until there's room again.
func settle(at: Vector3, built: Structure = null) -> void:
	if lawn:
		lawn.look_again(at)
	if built:
		for p in pickups:
			if built.over(p.position):
				if p.once:
					p.position = _on_top(p.position.x, p.position.z)
				elif p.ready_to_take:
					p.take()
		if built.kind != "floor":
			return
	for k in _meadows.size():
		var mm := _meadows[k]
		var box := mm.get_aabb().grow(Terrain.PAD_REACH)
		if not Rect2(box.position.x, box.position.z, box.size.x, box.size.z).has_point(Vector2(at.x, at.z)):
			continue
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			if Vector2(t.origin.x - at.x, t.origin.z - at.z).length() > Terrain.PAD_REACH:
				continue
			var key := Vector2i(k, i)
			var covered: bool = is_finite(surface.call(t.origin.x, t.origin.z, 0.15)) or (bare.is_valid() and bare.call(t.origin.x, t.origin.z, 0.1))
			if covered and not _hidden.has(key):
				_hidden[key] = t.basis
				t.basis = t.basis.scaled(Vector3.ONE * 0.001)
			elif not covered and _hidden.has(key):
				t.basis = _hidden[key]
				_hidden.erase(key)
			t.origin.y = terrain.height(t.origin.x, t.origin.z) + (FLOWER_TALL if mm.has_meta("flowers") else 0.0)
			mm.set_instance_transform(i, t)


## One flower, with its head at the middle: a buttercup, a daisy or a bluebell-coloured aster, on a stalk with a leaf.
func _flower(which: int) -> ArrayMesh:
	var petals: Color = [Color(1.0, 0.82, 0.22), Color(0.98, 0.97, 0.93), Color(0.68, 0.50, 0.95)][which]
	var petal := Make.mat(petals, 0.7)
	petal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var heart := Make.mat([Color(0.93, 0.60, 0.12), Color(1.0, 0.78, 0.18), Color(1.0, 0.85, 0.35)][which], 0.8)
	var stalk := Make.mat(Color(0.28, 0.46, 0.16))
	var many: int = [5, 9, 7][which]
	var long: float = [0.052, 0.068, 0.060][which]
	var pieces: Array = [[Make.sphere(0.020, 7), heart, Vector3(0, 0.010, 0), Vector3.ZERO, Vector3(1, 0.7, 1)],
			[Make.cylinder(0.005, 0.007, FLOWER_TALL, 4), stalk, Vector3(0, -FLOWER_TALL / 2.0, 0)]]
	for i in many:
		var turn := Basis(Vector3.UP, i * TAU / many) * Basis(Vector3.RIGHT, [-0.55, -0.12, -0.30][which])
		pieces.append([Make.sphere(1.0, 6), petal, turn * Vector3(0, 0.004, long * 0.62), turn, Vector3(long * [0.55, 0.26, 0.34][which], 0.004, long * 0.55)])
	return Make.merged(pieces, true)


## Flower heads: one lot for each colour, as [position, size].
func _blossoms(by_color: Array) -> void:
	for c in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _flower(c)
		mm.set_meta("flowers", true)
		mm.instance_count = by_color[c].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 2.4) * Basis(Vector3.RIGHT, 0.12 + 0.16 * (i % 3)) * Basis.from_scale(Vector3.ONE * float(by_color[c][i][1].x) * (0.85 + 0.1 * (i % 4))), by_color[c][i][0]))
		_meadows.append(mm)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.add_to_group("flowers")  # which Weather hides in winter
		add_child(inst)


func _clear_river() -> void:
	for h in harvestables.duplicate():
		var x: float = h.position.x
		var z: float = h.position.z
		if terrain.in_river(x, z, 0.9) or (h.kind == "tree" and terrain.hides_falls(x, z)):
			harvestables.erase(h)
			h.free()


func _boulder(x: float, z: float, size: float, mat: Material) -> void:
	var pos := _ground(x, z) + Vector3(0, size * 0.25, 0)
	var shape := SphereShape3D.new()
	shape.radius = size * 0.95
	var node := Harvestable.new()
	node.setup("rock", shape, size * 0.25, size * 1.1 + 0.9)
	node.position = _ground(x, z)
	add_child(node)
	harvestables.append(node)
	Make.part(node.visual, Make.rock(_rng.randi(), size), mat, pos - node.position,
			Vector3(0, _rng.randf() * TAU, 0), Vector3(1.15, 0.75, 1.0))
	reserve(x, z, size * 1.2)


func _boulders() -> void:
	var grey := Make.stone(Color(0.50, 0.49, 0.51))
	var warm := Make.stone(Color(0.56, 0.51, 0.45))
	# A few near camp and pond where you can see them from the start.
	if Land.number == 0:
		_boulder(5.5, -5.0, 1.3, grey)
		_boulder(6.8, -4.0, 0.7, warm)
		_boulder(-12.6, -3.6, 1.2, warm)
		_boulder(-12.9, -1.9, 0.6, grey)
		_boulder(-2.0, -9.5, 0.9, warm)
	else:
		var made := 0
		for i in 80:
			var at := _outer_spot(7.0, 13.0)
			if made < 5 and _free_spot(at.x, at.y, 1.5) and not terrain.in_river(at.x, at.y, 1.5) and terrain.road_distance(at.x, at.y) > 2.5:
				_boulder(at.x, at.y, [1.3, 0.7, 1.2, 0.6, 0.9][made], grey if made % 2 == 0 else warm)
				made += 1
	for i in 30:
		var x := _rng.randf_range(-26.0, 26.0)
		var z := _rng.randf_range(-26.0, 26.0)
		if Vector2(x, z).length() > 10.0 and _free_spot(x, z, 1.2):
			_boulder(x, z, _rng.randf_range(0.4, 1.1), grey if i % 2 == 0 else warm)


func _pond_details() -> void:
	var pad := Make.mat(Color(0.25, 0.55, 0.22), 0.7)
	var petal := Make.mat(Color(1.0, 0.74, 0.82))
	var wide := Terrain.POND_RADIUS / 4.6
	for i in Land.more(9):
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(1.0, 3.0 * wide)
		var p := Vector3(Terrain.POND.x + cos(a) * d, Terrain.WATER_LEVEL + 0.04, Terrain.POND.y + sin(a) * d)
		var r := _rng.randf_range(0.22, 0.42)
		if Pier.on(p.x, p.z, 0.5):
			continue
		Make.part(self, Make.cylinder(r, r, 0.02, 12), pad, p).add_to_group("lilies")
		if i % 3 == 0:
			Make.part(self, Make.sphere(0.13, 8), petal, p + Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1, 0.65, 1)).add_to_group("lilies")
	var reed := Make.leaves(Color(0.45, 0.55, 0.20), 0.08)
	var cattail := Make.mat(Color(0.38, 0.22, 0.10))
	var stone := Make.stone(Color(0.52, 0.50, 0.47))
	var shore := Node3D.new()
	add_child(shore)
	var far_side := Terrain.POND.angle()
	for i in 70 if Land.number == 0 else 120:
		var a := _rng.randf() * TAU
		var d := Terrain.POND_RADIUS + _rng.randf_range(-0.35, 0.6)
		var x := Terrain.POND.x + cos(a) * d
		var z := Terrain.POND.y + sin(a) * d
		var wet := terrain.in_river(x, z, 0.2) or Pier.on(x, z, 0.35)
		# Reeds grow along the far bank only, leaving the near shore clear.
		if (sin(a) < 0.1 or cos(a) < -0.5) if Land.number == 0 else cos(a - far_side) > -0.35:
			var h := _rng.randf_range(0.5, 1.1)
			if wet:
				continue
			Make.part(self, Make.cylinder(0.0, 0.045, h, 5), reed, _ground(x, z) + Vector3(0, h * 0.45, 0))
			if i % 4 == 0:
				Make.part(shore, Make.capsule(0.06, 0.28), cattail, _ground(x, z) + Vector3(0, h, 0))
		else:
			var size := _rng.randf_range(0.1, 0.26)
			if wet:
				continue
			Make.part(shore, Make.rock(i, size), stone, _ground(x, z), Vector3.ZERO, Vector3(1, 0.6, 1))
	Make.bundle(shore)

	flies = Make.particles(40, 5.0, 0.14, PackedColorArray([
			Color(1.0, 0.9, 0.4, 0.0), Color(1.0, 0.9, 0.4, 1.0), Color(0.8, 1.0, 0.4, 0.0)]))
	var proc: ParticleProcessMaterial = flies.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(6.0 * wide, 0.6, 6.0 * wide)
	proc.gravity = Vector3.ZERO
	proc.direction = Vector3(1, 0.3, 0)
	proc.spread = 180.0
	proc.initial_velocity_min = 0.1
	proc.initial_velocity_max = 0.35
	flies.position = Vector3(Terrain.POND.x + 1.0, 1.1, Terrain.POND.y)
	flies.visible = false
	add_child(flies)


## Healing herbs, in little patches here and there: the first is a short walk from camp.
## They have dice of their own, so nothing that was here before them moves.
func _herbs() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = Land.seed_for(77)
	var patches: Array[Vector2] = []
	var tries := 0
	while patches.size() < (14 if Land.number == 0 else 22) and tries < 900:
		tries += 1
		var near := 13.0 if patches.size() < 2 else 20.0
		var far := 18.0 if patches.size() < 2 else Land.far(70.0)
		var at := Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf_range(near * near, far * far))
		if (patches.size() < 2 and Land.number != 0 and terrain.pond_distance(at.x, at.y) < Terrain.POND_RADIUS + 3.0) or patches.any(func(p: Vector2) -> bool: return p.distance_to(at) < 17.0) or at.distance_to(Trader.SPOT) < 9.0:
			continue
		var made := 0
		for i in 14:
			var spot := at + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(0.3, 2.6)
			var bush_near := OUTER_BUSHES.any(func(b: Vector2) -> bool: return b.distance_to(spot) < 1.6)
			if made < 3 and not bush_near and _free_spot(spot.x, spot.y, 0.45) and not terrain.in_river(spot.x, spot.y, 0.9):
				made += 1
				reserve(spot.x, spot.y, 0.45)
				_pickup("herb", spot.x, spot.y)
				pickups[-1].amount = 1
		if made > 0:
			patches.append(at)


func _loose_things() -> void:
	# A starter set close to camp, then more scattered through the clearing.
	var near := {"stick": [Vector2(2.8, 3.6), Vector2(-2.6, 3.0), Vector2(4.6, -0.4), Vector2(0.8, -3.6), Vector2(-3.4, 4.6)],
			"stone": [Vector2(-1.2, 4.2), Vector2(3.4, 3.4), Vector2(2.6, -4.2)]}
	for item: String in near:
		for spot: Vector2 in near[item]:
			_pickup(item, spot.x, spot.y)
	for i in 26:
		var x := _rng.randf_range(-18.0, 18.0)
		var z := _rng.randf_range(-18.0, 18.0)
		if Vector2(x, z).length() > 5.0 and _free_spot(x, z, 0.5) and not terrain.in_river(x, z, 0.5):
			_pickup("stick" if i % 5 < 3 else "stone", x, z)


## Scatters a felled tree's logs and sticks along where it landed.
func drop_from_tree(loot: Dictionary, at: Vector3) -> void:
	var pieces: Array[String] = []
	for i in int(loot.get("wood", 0)):
		pieces.append("wood")
	pieces.append("stick")
	for i in pieces.size():
		# Laid out along the fallen trunk.
		var x := at.x - 0.7 - i * 0.45
		if terrain.pond_distance(x, at.z) < Terrain.POND_RADIUS + 0.3:
			x = at.x + 0.7 + i * 0.45
		_drop(pieces[i], 1 if pieces[i] == "wood" else int(loot["stick"]), x, at.z + randf_range(-0.5, 0.5))


## Leaves a broken boulder's stones in small piles where it stood.
func drop_from_boulder(loot: Dictionary, at: Vector3) -> void:
	var piles: Array = []
	for item: String in loot:
		for i in (2 if int(loot[item]) >= 4 else 1):
			piles.append([item, int(loot[item]) / (2 if int(loot[item]) >= 4 else 1)])
	var turn := randf() * TAU
	for i in piles.size():
		var a := turn + i * TAU / piles.size()
		_drop(piles[i][0], piles[i][1], at.x + cos(a) * 0.45, at.z + sin(a) * 0.45)


func _drop(item: String, amount: int, x: float, z: float) -> void:
	var p := Pickup.new()
	p.item = item
	p.amount = amount
	p.once = true
	var ground := _on_top(x, z)
	p.position = ground + Vector3(0, 0.7, 0)
	p.rotation.y = randf() * TAU
	add_child(p)
	pickups.append(p)
	_short_grass(p)
	p.create_tween().tween_property(p, "position", ground, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Puts something on the ground without the bounce: meat, or a spear that has landed.
func leave(item: String, amount: int, x: float, z: float) -> Pickup:
	var p := Pickup.new()
	p.item = item
	p.amount = amount
	p.once = true
	p.position = _on_top(x, z)
	p.rotation.y = randf() * TAU
	add_child(p)
	pickups.append(p)
	_short_grass(p)
	return p


## Everything a knocked-out camper was carrying, in one sack.
func drop_bag(stacks: Array, x: float, z: float) -> Pickup:
	var p := discard("bag", 1, x, z)
	p.contents = stacks
	return p


## Something thrown out of the backpack. It vanishes if nobody picks it up again.
func discard(item: String, amount: int, x: float, z: float) -> Pickup:
	var p := Pickup.new()
	p.item = item
	p.amount = amount
	p.once = true
	p.discarded = true
	p.position = _on_top(x, z)
	p.rotation.y = randf() * TAU
	p.expired.connect(func() -> void: pickups.erase(p))
	add_child(p)
	pickups.append(p)
	_short_grass(p)
	return p


## Keeps the grass low round something dropped, so it's easy to find, until it has been picked up.
func _short_grass(p: Pickup) -> void:
	if lawn == null:
		return
	var at := Vector3(p.position.x, 0, p.position.z)
	lawn.look_again(at, 0.8)
	p.tree_exited.connect(func() -> void:
		if is_inside_tree():
			lawn.look_again(at, 0.8))


func _pickup(item: String, x: float, z: float) -> void:
	var p := Pickup.new()
	p.item = item
	p.position = _ground(x, z)
	p.rotation.y = _rng.randf() * TAU
	reserve(x, z, 0.5)
	add_child(p)
	pickups.append(p)


## A tall tuft that stands out of the thick grass: long blades that bow over, and a stalk or two gone to seed.
func _grass_tuft() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in 9:
		var a := i * 2.4
		var stalk := i >= 7
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * (0.004 if stalk else 0.013)
		var long := 0.46 if stalk else 0.27 + 0.13 * fposmod(i * 0.618, 1.0)
		var bow := 0.05 if stalk else 0.12 + 0.05 * (i % 3)
		var steps: Array = [[0.0, 1.0, Color(0.62, 0.66, 0.50)], [0.4, 0.95, Color(1.05, 1.08, 0.90)], [0.75, 0.7, Color(1.30, 1.28, 1.10)], [1.0, 0.1, Color(1.55, 1.40, 1.15)]]
		if stalk:  # the ear of seeds at the top
			steps = [[0.0, 1.0, Color(0.5, 0.5, 0.4)], [0.68, 1.0, Color(1.3, 1.0, 0.9)], [0.78, 4.2, Color(2.0, 1.12, 1.35)], [1.0, 0.5, Color(2.1, 1.2, 1.5)]]
		var first := verts.size()
		for step: Array in steps:
			var up: float = step[0]
			var at := out * (0.03 + bow * up * up) + Vector3.UP * long * (up - 0.18 * up * up)
			for way: float in [-1.0, 1.0]:
				verts.append(at + side * way * float(step[1]))
				normals.append((Vector3.UP + out * 0.5 * up).normalized())
				colors.append(step[2])
		for k in 3:
			var c := first + k * 2
			indices.append_array([c, c + 1, c + 2, c + 1, c + 3, c + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Grass for the outer woods, in squares so the ones out of sight cost nothing to draw.
func _outer_grass(tufts: int, inner: float, outer: float) -> void:
	var tuft := _grass_tuft()
	var leaf := Make.leaves(Color(0.42, 0.60, 0.20), 0.25, 0.0, 1.0)
	var squares := {}
	for i in tufts:
		var x := _rng.randf_range(-outer, outer)
		var z := _rng.randf_range(-outer, outer)
		if maxf(absf(x), absf(z)) < inner or terrain.in_river(x, z, 0.35):
			continue
		squares.get_or_add(Vector2i(floori(x / 14.0), floori(z / 14.0)), []).append(Vector2(x, z))
	for square: Vector2i in squares:
		var spots: Array = squares[square]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = tuft
		mm.instance_count = spots.size()
		for i in spots.size():
			var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.4))
			mm.set_instance_transform(i, Transform3D(b, _ground(spots[i].x, spots[i].y)))
			var shade := _rng.randf_range(0.8, 1.2)
			mm.set_instance_color(i, Color(shade, shade, shade * 0.9))
		_meadows.append(mm)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = leaf
		inst.visibility_range_end = 60.0
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)


func _grass() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _grass_tuft()
	var spots: Array[Transform3D] = []
	while spots.size() < 2600:
		var x := _rng.randf_range(-28.0, 28.0)
		var z := _rng.randf_range(-28.0, 28.0)
		if Vector2(x, z).length() < 3.8 or terrain.pond_distance(x, z) < Terrain.POND_RADIUS + 0.9:
			continue
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.4))
		spots.append(Transform3D(b, _ground(x, z)))
	mm.instance_count = spots.size()
	for i in spots.size():
		var at := spots[i].origin
		if terrain.in_river(at.x, at.z, 0.35):
			spots[i] = spots[i].scaled_local(Vector3.ONE * 0.001)  # no grass in the water
		mm.set_instance_transform(i, spots[i])
		var shade := _rng.randf_range(0.8, 1.2)
		mm.set_instance_color(i, Color(shade, shade, shade * 0.9))
	_meadows.append(mm)
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = Make.leaves(Color(0.42, 0.60, 0.20), 0.25, 0.0, 1.0)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


func _flowers() -> void:
	var heads := [[], [], []]
	for c in 26:
		var cx := _rng.randf_range(-18.0, 18.0)
		var cz := _rng.randf_range(-18.0, 18.0)
		for i in 7:
			var x := cx + _rng.randf_range(-1.0, 1.0)
			var z := cz + _rng.randf_range(-1.0, 1.0)
			if not terrain.in_river(x, z, 0.4) and Vector2(x, z).length() > 4.0 and terrain.pond_distance(x, z) > Terrain.POND_RADIUS + 0.8:
				heads[c % 3].append([_ground(x, z) + Vector3(0, FLOWER_TALL, 0), Vector3(1, 0.6, 1)])
	_blossoms(heads)
