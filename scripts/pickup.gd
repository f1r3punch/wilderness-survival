class_name Pickup
extends Node3D
## Something lying on the ground: loose sticks and stones, or what a felled tree or broken boulder leaves.

signal expired

const BLINK_TIME := 10.0  # seconds of flickering before a discarded item vanishes

var item := "stick"
var amount := 2
var wear := 0  # how used a tool is
var age := 0.0  # how far gone a food is, 0 to 1
var once := false  # dropped by a tree or boulder: gone for good once taken
var discarded := false  # thrown out of the backpack: vanishes after a while
var contents: Array = []  # a "bag": the stacks dropped when the camper was knocked out
var ready_to_take := true
var _waited := 0.0

static var _heaps := {}  # item -> its finished shape


func _ready() -> void:
	set_process(discarded)
	if item == "bag":
		_bag()
	elif item == "herb" and not (once or discarded):
		var plant := HeldTool.build("herb_plant")
		plant.rotation.y = fmod(absf(position.x) * 7.0, TAU)
		plant.scale = Vector3.ONE * (1.1 + fmod(absf(position.z) * 3.0, 0.3))
		add_child(plant)
	elif Items.is_modelled(item):
		var thing := HeldTool.build(item)
		thing.position.y = {"herb": 0.06, "dried_herb": 0.06, "dried_meat": 0.06, "cotton": 0.15, "linen": 0.1, "potion": 0.11, "bandage": 0.05, "leather": 0.08, "compost": 0.16, "herb_tea": 0.09, "stuffed_pumpkin": 0.11, "spoiled_food": 0.09}.get(item, 0.08)
		thing.scale = Vector3.ONE * 1.4
		if item in ["herb", "dried_herb", "dried_meat"]:  # lying on its side
			thing.rotation.x = -1.35
		elif item == "cotton":
			thing.rotation.x = -0.9
		add_child(thing)
	elif item == "ice_skates":
		var pair := HeldTool.build(item)
		pair.scale = Vector3.ONE * 1.4
		pair.rotation.y = 0.5
		add_child(pair)
	elif Items.clothes_part(item) != "":
		# Laid out flat on its back.
		var garment := Woman.garment(item)
		var box := garment.get_aabb()
		var flat := Node3D.new()
		for bit: MeshInstance3D in garment.get_children():  # its bedroll and trinkets
			box = box.merge(bit.transform * bit.get_aabb())
		if Items.is_pack(item):  # sitting up, its back to a tree that isn't there
			garment.position = -box.get_center() + Vector3(0, box.size.y / 2.0, 0)
			flat.rotation = Vector3(0.12, PI, 0)
			flat.scale = Vector3.ONE * 1.25
		elif item in ["linen_shoes", "leather_boots"]:
			garment.position = -box.get_center() * Vector3(1, 0, 1)
			flat.scale = Vector3.ONE * 1.4
		else:
			garment.position = -box.get_center()
			flat.rotation.x = -PI / 2
			flat.scale = Vector3(1.05, 1.05, 0.35)
			flat.position.y = box.size.z * 0.18 + 0.02
		flat.add_child(garment)
		add_child(flat)
	elif item == "pelt":
		_heap(Pickup.pelt_pieces)
	elif item == "stick":
		var bark := Make.mat(Color(0.62, 0.42, 0.22))
		Make.part(self, Make.cylinder(0.035, 0.05, 0.75, 6), bark, Vector3(0, 0.07, 0), Vector3(0, 0, PI / 2))
		Make.part(self, Make.cylinder(0.02, 0.03, 0.3, 5), bark, Vector3(0.12, 0.08, 0.1), Vector3(PI / 2, 0.6, 0))
		Make.part(self, Make.cylinder(0.03, 0.04, 0.55, 6), bark, Vector3(-0.05, 0.1, -0.12), Vector3(0, 0.5, PI / 2))
	elif item == "wood":
		var log_ := MeshInstance3D.new()
		log_.mesh = Make.dressed("logs", "wood", Campfire.wood_look())
		log_.position.y = 0.12
		add_child(log_)
	elif Items.kind_of(item) == "spear":
		# Stuck in the ground at a slant.
		var spear := HeldTool.build(item)
		spear.position = Vector3(0, 0.95, 0)
		spear.rotation = Vector3(PI - 0.45, 0, 0)
		add_child(spear)
	elif item in ["arrow", "iron_arrow"]:
		for i in 3:
			var arrow := HeldTool.build(item)
			arrow.position = Vector3(0, 0.07, (i - 1) * 0.13)
			arrow.rotation = Vector3(0, (i - 1) * 0.2, PI / 2)
			add_child(arrow)
	elif item == "meat":
		Make.part(self, Make.sphere(0.16), Make.mat(Color(0.80, 0.33, 0.28), 0.5), Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1.4, 0.8, 1.0))
		Make.part(self, Make.cylinder(0.035, 0.035, 0.3, 7), Make.mat(Color(0.97, 0.93, 0.85)), Vector3(0.26, 0.15, 0), Vector3(0, 0, PI / 2))
		Make.part(self, Make.sphere(0.055, 8), Make.mat(Color(0.97, 0.93, 0.85)), Vector3(0.41, 0.15, 0))
	elif Items.is_tool_item(item):
		var tool := HeldTool.build(item)
		tool.position = Vector3(0, 0.08, 0)
		tool.rotation = Vector3(0, 0, PI / 2)
		add_child(tool)
	elif Items.food(item) > 0:
		var food := HeldTool.build_food(item)
		food.position = Vector3(0, 0.14, 0)
		food.scale = Vector3.ONE * 1.4
		add_child(food)
	elif item == "fur":
		_heap(Pickup.fur_pieces)
	elif item == "hide":
		_heap(Pickup.hide_pieces)
	elif item.ends_with("_seed"):
		var cloth := Make.mat(Color(0.86, 0.72, 0.48))
		Make.part(self, Make.sphere(0.17, 10), cloth, Vector3(0, 0.13, 0), Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
		Make.part(self, Make.cylinder(0.1, 0.05, 0.12, 9), cloth, Vector3(0, 0.32, 0))
		Make.part(self, Make.cylinder(0.065, 0.065, 0.035, 9), Make.mat(Color(0.70, 0.24, 0.18)), Vector3(0, 0.265, 0))
	elif item == "iron_ore":
		_heap(Pickup.ore_pieces)
	elif item == "iron":
		_heap(Pickup.bar_pieces)
	elif item == "coin":
		for i in 4:
			Make.part(self, Make.cylinder(0.11, 0.11, 0.03, 14), Make.mat(Color(1.0, 0.78, 0.25), 0.3), Vector3([0.0, 0.02, 0.2, -0.12][i], [0.02, 0.05, 0.02, 0.02][i], [0.0, 0.02, 0.06, 0.18][i]))
	elif item == "feather":
		for i in 3:
			Make.part(self, Make.sphere(0.1, 8), Make.mat([Color(0.62, 0.42, 0.28), Color(0.96, 0.90, 0.78), Color(0.45, 0.30, 0.20)][i]), Vector3(i * 0.12 - 0.12, 0.05, (i % 2) * 0.12), Vector3(0, i * 0.7, 0), Vector3(0.45, 0.15, 2.0))
	elif Items.is_structure(item) and item != "tent":
		# A tied bundle of boards.
		for i in 3:
			Make.part(self, Make.box(Vector3(0.9, 0.07, 0.34)), Make.mat(Color(0.70, 0.48, 0.27).lightened(i * 0.06)), Vector3(0, 0.05 + i * 0.08, 0), Vector3(0, i * 0.05, 0))
		for side in [-0.25, 0.25]:
			Make.part(self, Make.box(Vector3(0.05, 0.27, 0.38)), Make.mat(Color(0.38, 0.23, 0.12)), Vector3(side, 0.13, 0))
	elif Items.is_structure(item):
		# Rolled up and tied.
		Make.part(self, Make.cylinder(0.2, 0.2, 0.9, 12), Make.mat(Color(0.80, 0.62, 0.38)), Vector3(0, 0.2, 0), Vector3(0, 0, PI / 2))
		for side in [-0.25, 0.25]:
			Make.part(self, Make.cylinder(0.215, 0.215, 0.05, 12), Make.mat(Color(0.38, 0.23, 0.12)), Vector3(side, 0.2, 0), Vector3(0, 0, PI / 2))
	else:
		var grey := Make.stone(Color(0.72, 0.72, 0.76))
		Make.part(self, Make.rock(3, 0.17), grey, Vector3(0, 0.08, 0))
		Make.part(self, Make.rock(8, 0.12), grey, Vector3(0.24, 0.06, 0.1))
		Make.part(self, Make.rock(11, 0.09), grey, Vector3(-0.1, 0.05, 0.22))
	Make.bundle(self, "pickup " + item)


## A shaggy rabbit skin: overlapping locks of hair combed toward the edges, with ears and a white tail.
static func fur_pieces() -> Array:
	var tones: Array[Material] = [Make.mat(Color(0.62, 0.48, 0.36)), Make.mat(Color(0.72, 0.58, 0.45)), Make.mat(Color(0.84, 0.72, 0.58)), Make.mat(Color(0.91, 0.82, 0.70))]
	var skin := Make.scaled(Make.pelt(true), 0.36)
	var pieces: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var lock := Make.cylinder(0.0, 0.034, 0.15, 5)
	for ring in 5:
		var size := 1.0 - ring * 0.21
		var step := 1 if ring < 3 else 2
		for i in range(0, skin.size(), step):
			var at := skin[i] * size * rng.randf_range(0.95, 1.03)
			var out := Vector3(at.x, 0, at.y).normalized()
			var way := (out + Vector3(rng.randf_range(-0.25, 0.25), 0.22, 0.35 + rng.randf_range(-0.2, 0.2))).normalized()
			var turn := Basis(Quaternion(Vector3.UP, way))
			pieces.append([lock, tones[mini(ring, 3) if rng.randf() < 0.75 else mini(ring + 1, 3)], Vector3(at.x, 0.045 + ring * 0.012, at.y), turn])
	for side in [-1.0, 1.0]:
		var ear := Vector3(side * 0.09, 0.05, -0.42)
		pieces.append([Make.sphere(0.07, 10), tones[1], ear, Vector3(0, side * -0.3, 0), Vector3(0.75, 0.5, 2.1)])
		pieces.append([Make.sphere(0.045, 8), Make.mat(Color(0.95, 0.70, 0.66)), ear + Vector3(0, 0.022, 0), Vector3(0, side * -0.3, 0), Vector3(0.7, 0.5, 2.3)])
	pieces.append([Make.sphere(0.08, 9), Make.mat(Color(1.0, 0.98, 0.94)), Vector3(0, 0.08, 0.31)])
	return pieces


static func hide_pieces() -> Array:
	var skin := Make.pelt(false)
	return [[Make.slab(Make.scaled(skin, 0.56), 0.04, 0.012), Make.mat(Color(0.33, 0.18, 0.09)), Vector3.ZERO],
		[Make.slab(Make.scaled(skin, 0.47), 0.055, 0.012), Make.mat(Color(0.60, 0.36, 0.20)), Vector3.ZERO],
		[Make.slab(Make.scaled(skin, 0.27), 0.065, 0.01), Make.mat(Color(0.68, 0.44, 0.26)), Vector3.ZERO]]


static func pelt_pieces() -> Array:
	var skin := Make.pelt(false)
	return [[Make.slab(Make.scaled(skin, 0.52), 0.05, 0.015), Make.mat(Color(0.30, 0.31, 0.37)), Vector3.ZERO],
		[Make.slab(Make.scaled(skin, 0.42), 0.075, 0.015), Make.mat(Color(0.52, 0.54, 0.60)), Vector3.ZERO],
		[Make.slab(Make.scaled(skin, 0.2), 0.09, 0.01), Make.mat(Color(0.76, 0.77, 0.80)), Vector3.ZERO]]


## Lumps of rusty rock with bright metal showing.
static func ore_pieces() -> Array:
	var stone := Make.stone(Color(0.44, 0.40, 0.42))
	var rust := Make.mat(Color(0.74, 0.37, 0.18), 0.6)
	var shine := Make.mat(Color(0.88, 0.72, 0.62), 0.25)
	shine.metallic = 0.5
	var out: Array = []
	for lump: Array in [[Vector3(-0.06, 0.12, 0), 0.19, 41], [Vector3(0.21, 0.09, 0.08), 0.14, 47], [Vector3(0.02, 0.07, 0.24), 0.11, 53]]:
		var at: Vector3 = lump[0]
		var size: float = lump[1]
		out.append([Make.rock(lump[2], size), stone, at])
		for k in 5:
			var way := Vector3(sin(k * 2.4 + size * 40.0), 0.35 + 0.4 * (k % 2), cos(k * 2.4 + size * 40.0)).normalized()
			out.append([Make.rock(lump[2] + k, size * 0.36), rust if k % 2 == 0 else shine, at + way * size * 0.78])
	return out


## Three cast bars, two below and one on top.
static func bar_pieces() -> Array:
	var metal := Make.mat(Color(0.66, 0.69, 0.75), 0.3)
	metal.metallic = 0.55
	var shape := Make.slab(PackedVector2Array([Vector2(-0.24, -0.085), Vector2(0.24, -0.085), Vector2(0.24, 0.085), Vector2(-0.24, 0.085)]), 0.11, 0.03)
	return [[shape, metal, Vector3(0, 0, -0.1)], [shape, metal, Vector3(0.02, 0, 0.11), Vector3(0, 0.06, 0)], [shape, metal, Vector3(0, 0.112, 0), Vector3(0, 0.5, 0)]]


static func bag_pieces() -> Array:
	var cloth := Make.mat(Color(0.72, 0.52, 0.30))
	var tie := Make.mat(Color(0.80, 0.22, 0.16))
	return [[Make.sphere(0.34, 14), cloth, Vector3(0, 0.27, 0), Vector3.ZERO, Vector3(1.0, 0.85, 1.0)],
		[Make.cylinder(0.17, 0.09, 0.2, 10), cloth, Vector3(0, 0.62, 0)],
		[Make.cylinder(0.11, 0.11, 0.06, 10), tie, Vector3(0, 0.54, 0)]]


## A tied sack with its name over it, easy to spot.
func _bag() -> void:
	_heap(Pickup.bag_pieces)
	var words := Label3D.new()
	words.text = "Your things"
	words.font_size = 56
	words.outline_size = 18
	words.outline_modulate = Look.INK
	words.modulate = Look.GOLD
	words.pixel_size = 0.007
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.position = Vector3(0, 1.15, 0)
	add_child(words)


## Seconds left before a thrown-out or lost thing vanishes.
func time_left() -> float:
	return Tuning.num("bag_life" if item == "bag" else "drop_life") - _waited


## Many small shapes as one, so it is quick to draw. Built once, then shared by all that lie around.
func _heap(pieces: Callable) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _heap_mesh(item, pieces)
	add_child(node)


static func _heap_mesh(id: String, pieces: Callable) -> ArrayMesh:
	if not _heaps.has(id):
		_heaps[id] = Make.merged(pieces.call())
	return _heaps[id]


## Builds what the animals and the iron leave while the game loads, so nothing hitches when one falls.
static func prepare() -> void:
	_heap_mesh("fur", fur_pieces)
	_heap_mesh("hide", hide_pieces)
	_heap_mesh("pelt", pelt_pieces)
	_heap_mesh("iron_ore", ore_pieces)


func take() -> void:
	ready_to_take = false
	visible = false
	if once:
		queue_free()
		return
	_waited = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_waited += delta
	if discarded:
		var left := time_left()
		visible = left > BLINK_TIME or fmod(left, 0.5) > 0.2
		if left <= 0.0:
			ready_to_take = false
			expired.emit()
			queue_free()
		return
	if _waited >= Tuning.num("herb_regrow" if item == "herb" else "loose_regrow"):
		regrow()


## Already taken, `waited` seconds ago (from a saved game).
func restore_taken(waited: float) -> void:
	take()
	_waited = waited


func regrow() -> void:
	for s: Structure in get_tree().get_nodes_in_group("structures"):
		if s.over(position):
			return  # something is built here; tries again next moment
	for plot: Node3D in get_tree().get_nodes_in_group("soil"):
		if plot.position.distance_to(position) < 0.9:
			return
	set_process(false)
	ready_to_take = true
	visible = true
