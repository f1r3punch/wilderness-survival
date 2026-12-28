class_name Structure
extends Node3D
## Anything the player can build, put down and pack up again. Add new kinds to KINDS and give them a
## shape in _pieces() (or their own function, like the tent).
## House pieces snap together on squares CELL metres wide; Builder works out where they go.

const CELL := 2.5
const WALL := 2.7  # wall height: a good head and shoulders above the camper, who is 1.7 tall
const DOOR_WIDE := 1.2
const DOOR_TALL := 2.16
const RISE := 1.3  # how much a sloped roof climbs over one square
const CHEST_SLOTS := 16

## slot = how it's placed: "free" anywhere, "floor" next to other floors, "edge" on the side of a floor,
## "wall" hung on a wall, "roof" above a floor, "furniture" on a floor or the ground, "rug" flat on a floor, under everything else.
## footprint = how much room it needs (metres from its middle). half = half its width and length.
const KINDS := {
	"tent": {"slot": "free", "footprint": 1.45, "half": Vector2(1.3, 1.25), "spawn": true},
	"bed": {"slot": "furniture", "footprint": 1.1, "half": Vector2(0.55, 1.0), "spawn": true},
	"chest": {"slot": "furniture", "footprint": 0.7, "half": Vector2(0.5, 0.35)},
	"larder": {"slot": "furniture", "footprint": 0.8, "half": Vector2(0.6, 0.32)},
	"compost_bin": {"slot": "free", "footprint": 0.85, "half": Vector2(0.70, 0.53)},
	"stove": {"slot": "furniture", "footprint": 0.95, "half": Vector2(0.72, 0.48)},
	"worktable": {"slot": "furniture", "footprint": 1.0, "half": Vector2(0.8, 0.42)},
	"furnace": {"slot": "furniture", "footprint": 0.95, "half": Vector2(0.6, 0.55)},
	"bench": {"slot": "furniture", "footprint": 1.0, "half": Vector2(0.75, 0.42)},
	"loom": {"slot": "furniture", "footprint": 1.05, "half": Vector2(0.8, 0.45)},
	"tanning_rack": {"slot": "furniture", "footprint": 1.05, "half": Vector2(0.85, 0.62)},
	"drying_rack": {"slot": "furniture", "footprint": 1.05, "half": Vector2(0.92, 0.48)},
	"cauldron": {"slot": "furniture", "footprint": 0.85, "half": Vector2(0.70, 0.58)},
	"carpet": {"slot": "rug", "footprint": 1.0, "half": Vector2(1.13, 0.71)},
	"scarecrow": {"slot": "free", "footprint": 0.5, "half": Vector2(0.80, 0.38)},
	"candle": {"slot": "wall", "footprint": 0.05},
	"floor": {"slot": "floor", "footprint": 1.75},
	"wall": {"slot": "edge", "footprint": 1.3},
	"window": {"slot": "edge", "footprint": 1.3},
	"door": {"slot": "edge", "footprint": 1.3},
	"roof_slope": {"slot": "roof", "footprint": 1.6},
	"roof_flat": {"slot": "roof", "footprint": 1.6},
}

# Roofs of one sort or another, from before they shaped themselves to the house.
const OLD_ROOFS: Array[String] = ["roof_corner", "roof_inner", "roof_peak", "roof_point"]
# A roof with nothing round it: low all round, to a point in the middle.
const LONE_ROOF := {"high": [0.0, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0, 0.0, 0.0], "around": 0, "gable": 0, "flat": 0}

const POTS: Array[String] = ["furnace", "loom", "tanning_rack", "cauldron", "stove", "drying_rack"]  # these take a while and hold what's ready
const STATIONS: Array[String] = ["worktable", "furnace", "bench", "loom", "tanning_rack", "cauldron", "stove", "drying_rack"]  # these open a panel
const STORES := {"chest": CHEST_SLOTS, "larder": CHEST_SLOTS, "compost_bin": 8}  # these hold things: how many places
const SCULPTED: Array[String] = ["loom", "tanning_rack", "cauldron", "carpet", "stove", "larder", "compost_bin", "drying_rack"]  # whole models from Blender

static var _shapes := {}  # kind -> its mesh, shared by every one of them
static var _stubs := {}  # kind -> just its lowest log, shown while the rest is hidden
static var _leaf: ArrayMesh  # the part of a door that swings

var kind := "tent"
var footprint := 1.45
var ghost := false  # see-through preview while choosing a spot
var open := false  # doors
var items: Array[Dictionary] = []  # chests: like Inventory.slots
var turning := 0.0  # compost bins: how far the next thing has rotted, 0 to 1
var crumbs := 0  # and how many have, toward the next compost
var fuel := 0.0  # cauldrons and stoves: the wood in it, 0 to 100, just like the campfire's
var pot: Cooker  # furnaces and looms: what's being made
var faded := false
var hidden := false  # taken out of view so you can see inside
var ends := 0  # roofs: the sides that end in a triangle of logs instead of sloping down, a bit for each of Builder.SIDES
var roof := {}  # sloped roofs: the shape that fits the roofs round it (see Roofs)
var _stub: MeshInstance3D
var _tints: Array[StandardMaterial3D] = []
var _body: MeshInstance3D
var _hinge: Node3D
var _door: MeshInstance3D
var _door_block: CollisionShape3D
var _work := 0.0
var _work_time := 0.0
var _brew: StandardMaterial3D  # what's in a cauldron
var _embers: StandardMaterial3D
var _puffs: Array[GPUParticles3D] = []
var _glow: OmniLight3D
var _candle: Candle
var works: DryingWorks  # drying racks: what hangs on it, and the robin
var flue: Flue  # stoves: the chimney up through the roof of the house


static func slot_of(what: String) -> String:
	return KINDS[what]["slot"] if KINDS.has(what) else ""


static func create(new_kind: String, as_ghost := false) -> Structure:
	if new_kind in OLD_ROOFS:
		new_kind = "roof_slope"
	var s := Structure.new()
	s.kind = new_kind
	s.ghost = as_ghost
	s.footprint = KINDS[new_kind]["footprint"]
	if STORES.has(new_kind):
		for i in int(STORES[new_kind]):
			s.items.append({})
	elif new_kind in POTS:
		s.pot = Dryer.new() if new_kind == "drying_rack" else Cooker.new()
	return s


func slot() -> String:
	return KINDS[kind]["slot"]


func is_spawn() -> bool:
	return KINDS[kind].get("spawn", false)


func is_empty() -> bool:
	return items.all(func(i: Dictionary) -> bool: return i.is_empty()) and (pot == null or pot.is_empty())


## Is it hot enough to work? Only a cauldron and a stove need a fire of their own.
func lit() -> bool:
	return not burns() or fuel > 0.0


func burns() -> bool:
	return kind in ["cauldron", "stove"]


## Lets what's in a compost bin rot for so many seconds: every two foods make one compost. Gives how many that made.
func rot(seconds: float) -> int:
	var made := 0
	turning += seconds / Tuning.num("compost_time")
	while turning >= 1.0:
		var from := -1
		var to := -1
		for i in items.size():
			var id: String = items[i].get("id", "")
			if from < 0 and Items.rots(id):
				from = i
			if to < 0 and id == "compost" and int(items[i]["count"]) < Inventory.STACK:
				to = i
		for i in items.size():
			if to < 0 and (items[i].is_empty() or (i == from and int(items[i]["count"]) == 1)):
				to = i
		if from < 0 or to < 0:  # nothing left to rot, or no room for what it makes
			turning = 0.0
			break
		turning -= 1.0
		items[from]["count"] -= 1
		if items[from]["count"] <= 0:
			items[from] = {}
		crumbs += 1
		if crumbs >= 2:
			crumbs = 0
			made += 1
			if items[to].is_empty():
				items[to] = {"id": "compost", "count": 1}
			else:
				items[to]["count"] += 1
	return made


## False if there's no room for another log.
func add_log() -> bool:
	if fuel > 100.0 - Campfire.PER_LOG * 0.5:
		return false
	fuel = minf(fuel + Campfire.PER_LOG, 100.0)
	return true


## Where someone stands when they step out of it.
func front() -> Vector3:
	return position + basis.z * (footprint + 0.6)


## How high a roof's boards are over a spot on it, above the tops of the walls.
func roof_height(p: Vector3) -> float:
	return Roofs.height(roof, inside(p) / (CELL / 2.0)) if kind == "roof_slope" and not roof.is_empty() else 0.0


## Takes a stove's chimney up through the roof over it: how high the boards are over its middle and corners (see Flue).
func reach(over: Structure, high: Array[float]) -> void:
	if flue == null:
		if high.is_empty():
			return
		flue = Flue.new()
		flue.stove = self
		if ghost:
			flue.paint = _mat(Color.WHITE)
		add_child(flue)
	flue.fit(over, high)


## Gives a sloped roof the shape that fits the roofs round it.
func reshape(shape: Dictionary) -> void:
	if shape == roof:
		return
	roof = shape
	if _body == null:
		return
	var was := faded
	fade(false)
	_body.mesh = Roofs.mesh(roof)
	fade(was)


## A spot on the ground, seen from this piece: x across it, y along it.
func inside(p: Vector3) -> Vector2:
	var d := (p - position).rotated(Vector3.UP, -rotation.y)
	return Vector2(d.x, d.z)


## True if this square of floor (or roof) is over or under a spot.
func covers(p: Vector3, extra := 0.02) -> bool:
	var at := inside(p)
	return absf(at.x) <= CELL / 2.0 + extra and absf(at.y) <= CELL / 2.0 + extra


## Is this spot on the ground taken up by it?
func over(p: Vector3) -> bool:
	match slot():
		"floor":
			return covers(p, 0.1)
		"free", "furniture":
			return inside(p).length() < footprint
	return false


## Would an arrow at this spot hit it?
func stops(p: Vector3) -> bool:
	var at := inside(p)
	var high := p.y - position.y
	match kind:
		"tent":
			return at.length() < footprint - 0.25
		"wall":
			return absf(at.y) < 0.16 and absf(at.x) < CELL / 2.0 and high < WALL
		"window":
			return absf(at.y) < 0.16 and absf(at.x) < CELL / 2.0 and high < WALL and (absf(at.x) > 0.6 or high < 0.9 or high > DOOR_TALL)
		"door":
			return absf(at.y) < 0.16 and absf(at.x) < CELL / 2.0 and high < WALL and (not open or absf(at.x) > DOOR_WIDE / 2.0 or high > DOOR_TALL)
	return false


func _ready() -> void:
	set_process(kind in ["loom", "tanning_rack", "cauldron"] and not ghost)
	if kind == "tent":
		_tent()
	else:
		_build()
	if not ghost:
		add_to_group("structures")


func _mat(color: Color) -> StandardMaterial3D:
	var m := Make.mat(color)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ghost:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tints.append(m)
	return m


## Green when it can go here, red when it can't.
func tint(ok: bool) -> void:
	for m in _tints:
		m.albedo_color = Color(0.55, 1.0, 0.45, 0.45) if ok else Color(1.0, 0.3, 0.2, 0.45)


## Fades it while it stands between the camera and the camper.
func fade(on: bool) -> void:
	if faded == on or _body == null:
		return
	faded = on
	Make.fade(_body, on, 0.2)
	if _door:
		Make.fade(_door, on, 0.2)


## Hides it while the camper is indoors. Walls leave their lowest log, so you can tell where they are.
func hide_away(on: bool) -> void:
	if hidden == on or _body == null:
		return
	hidden = on
	_body.visible = not on
	if _candle:  # its light stays in the room
		_candle.show_flame(not on)
	if _door:
		_door.visible = not on
	if slot() == "edge":
		if _stub == null:
			if not _stubs.has(kind):
				_stubs[kind] = Make.merged(_lowest_log())
			_stub = MeshInstance3D.new()
			_stub.mesh = _stubs[kind]
			add_child(_stub)
		_stub.visible = on


func _lowest_log() -> Array:
	var tone := Make.wood(Color(0.62, 0.40, 0.23))
	var gap := DOOR_WIDE if kind == "door" else 0.0
	var length := (CELL - gap) / 2.0 + 0.14
	var out: Array = []
	for side in [-1.0, 1.0]:
		out.append([Make.cylinder(0.145, 0.145, length, 10), tone, Vector3(side * (gap / 2.0 + length / 2.0), 0.14, 0), Vector3(0, 0, PI / 2.0)])
	return out


func swing_door(now := false) -> void:
	open = not open
	_door_block.disabled = open
	var angle := -1.75 if open else 0.0
	if now:
		_hinge.rotation.y = angle
	else:
		create_tween().tween_property(_hinge, "rotation:y", angle, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A loom at work: the comb swings and packs the threads tight.
func _process(delta: float) -> void:
	if pot == null:
		return
	_work = lerpf(_work, (minf(0.45 + fuel / 60.0, 1.0) if fuel > 0.0 else 0.0) if kind == "cauldron" else 0.0 if pot.waiting.is_empty() else 1.0, 1.0 - exp(-6.0 * delta))
	_work_time += delta
	if kind == "tanning_rack":
		_door.visible = not pot.is_empty()
		return
	if kind == "cauldron":
		_simmer(delta)
		return
	if _hinge == null:
		return
	_hinge.rotation.x = _work * (0.10 - 0.42 * pow(0.5 + 0.5 * sin(_work_time * 5.0), 1.6))


## What's in the cauldron, the fire under it, bubbles and steam.
func _fill_pot() -> void:
	_brew = Make.mat(Color(0.16, 0.24, 0.26), 0.12)
	_door = Make.part(self, Make.cylinder(0.275, 0.275, 0.02, 24), _brew, Vector3(0, 0.80, 0))
	if ghost:
		return
	_embers = Make.mat(Color(0.10, 0.06, 0.05))
	_embers.emission_enabled = true
	_embers.emission = Color(1.0, 0.34, 0.06)
	_embers.emission_energy_multiplier = 0.0
	for i in 5:
		Make.part(self, Make.rock(i + 2, 0.07), _embers, Vector3(cos(i * 1.3) * 0.11, 0.05, sin(i * 1.3) * 0.11))
	var flame := Make.particles(16, 0.55, 0.34, PackedColorArray([Color(1.0, 0.62, 0.16, 0.0), Color(1.0, 0.52, 0.10, 0.7), Color(1.0, 0.26, 0.03, 0.45), Color(0.6, 0.05, 0.0, 0.0)]))
	_rise(flame, 0.13, 0.45, Vector3(0, 0.10, 0))
	var bubbles := Make.particles(14, 0.7, 0.085, PackedColorArray([Color(0.75, 1.0, 0.7, 0.0), Color(0.80, 1.0, 0.72, 0.9), Color(0.9, 1.0, 0.8, 0.0)]), false)
	_rise(bubbles, 0.20, 0.10, Vector3(0, 0.82, 0))
	var steam := Make.particles(12, 2.2, 0.42, PackedColorArray([Color(0.9, 1.0, 0.92, 0.0), Color(0.9, 1.0, 0.92, 0.22), Color(1, 1, 1, 0.0)]), false)
	_rise(steam, 0.16, 0.42, Vector3(0, 0.90, 0))
	_puffs = [flame, bubbles, steam]
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.55, 0.24)
	_glow.omni_range = 5.0
	_glow.light_energy = 0.0
	_glow.position = Vector3(0, 0.25, 0.0)
	add_child(_glow)


func _rise(p: GPUParticles3D, wide: float, speed: float, at: Vector3) -> void:
	var proc: ParticleProcessMaterial = p.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = wide
	proc.direction = Vector3.UP
	proc.spread = 12.0
	proc.gravity = Vector3.ZERO
	proc.initial_velocity_min = speed * 0.6
	proc.initial_velocity_max = speed * 1.2
	p.emitting = false
	p.position = at
	add_child(p)


## The brew is green and bubbling while it works, and still green while bottles wait in it.
func _simmer(delta: float) -> void:
	fuel = maxf(fuel - Campfire.BURN_PER_SECOND * Tuning.num("fire_burn") * delta, 0.0)
	var busy := lit() and not pot.waiting.is_empty()
	for i in _puffs.size():
		var on := lit() if i == 0 else busy  # the flames, then the bubbles and the steam
		if _puffs[i].emitting != on:
			_puffs[i].emitting = on
	_puffs[0].amount_ratio = 1.0 if fuel > 25.0 else 0.5
	_glow.visible = _work > 0.02
	_glow.light_energy = _work * (1.6 + 0.35 * sin(_work_time * 11.0) + 0.25 * sin(_work_time * 17.3))
	_embers.emission_energy_multiplier = _work * 2.6
	_brew.albedo_color = _brew.albedo_color.lerp(Color(0.16, 0.24, 0.26) if pot.is_empty() else Color(0.30, 0.72, 0.34), 0.05)


func _build() -> void:
	_body = MeshInstance3D.new()
	if kind == "roof_slope":  # every one has its own shape
		_body.mesh = Roofs.mesh(roof if not roof.is_empty() else LONE_ROOF)
	else:
		if not _shapes.has(kind):
			_shapes[kind] = HeldTool.mesh(kind) if kind in SCULPTED else Make.merged(_pieces())
		_body.mesh = _shapes[kind]
	add_child(_body)
	if kind == "door":
		if _leaf == null:
			_leaf = Make.merged(_door_pieces())
		_hinge = Node3D.new()
		_hinge.position = Vector3(-DOOR_WIDE / 2.0 + 0.04, 0, 0)
		add_child(_hinge)
		_door = MeshInstance3D.new()
		_door.mesh = _leaf
		_hinge.add_child(_door)
	if kind == "loom":  # the comb, which swings while it works
		_hinge = Node3D.new()
		_hinge.position = Vector3(0, 1.38, 0.10)
		add_child(_hinge)
		_door = MeshInstance3D.new()
		_door.mesh = HeldTool.mesh("loom_beater")
		_hinge.add_child(_door)
	if kind == "tanning_rack":  # the hide, there while something is being tanned
		_door = MeshInstance3D.new()
		_door.mesh = HeldTool.mesh("tanning_hide")
		add_child(_door)
	if kind == "cauldron":
		_fill_pot()
	if kind == "stove" and not ghost:
		var works := StoveWorks.new()
		works.stove = self
		add_child(works)
	if kind == "compost_bin" and not ghost:
		var works := CompostWorks.new()
		works.bin = self
		add_child(works)
	if kind == "drying_rack" and not ghost:
		works = DryingWorks.new()
		works.rack = self
		add_child(works)
	if kind == "candle" and not ghost:
		_candle = Candle.new()
		add_child(_candle)
	if ghost:
		var paint := _mat(Color.WHITE)
		_body.material_override = paint
		if _door:
			_door.material_override = paint
		return
	match kind:
		"wall", "window":
			_block(Vector3(CELL, WALL, 0.26), Vector3(0, WALL / 2.0, 0))
		"door":
			var side := (CELL - DOOR_WIDE) / 2.0
			for x in [-1.0, 1.0]:
				_block(Vector3(side, WALL, 0.26), Vector3(x * (CELL - side) / 2.0, WALL / 2.0, 0))
			_door_block = _block(Vector3(DOOR_WIDE, DOOR_TALL, 0.12), Vector3(0, DOOR_TALL / 2.0, 0))
		"bed":
			_block(Vector3(1.05, 0.5, 1.95), Vector3(0, 0.25, 0))
		"worktable":
			_block(Vector3(1.55, 0.86, 0.75), Vector3(0, 0.43, 0))
		"bench":
			_block(Vector3(1.45, 0.86, 0.75), Vector3(0, 0.43, 0))
		"loom":
			_block(Vector3(1.55, 1.4, 0.8), Vector3(0, 0.7, 0))
		"tanning_rack":
			_block(Vector3(1.6, 1.6, 0.6), Vector3(0, 0.8, -0.18))
			_block(Vector3(0.36, 0.3, 0.36), Vector3(0.50, 0.15, 0.34))
		"drying_rack":
			_block(Vector3(1.7, 1.55, 0.6), Vector3(0, 0.775, 0.02))
		"cauldron":
			_block(Vector3(1.32, 1.3, 0.95), Vector3(0, 0.65, 0))
		"furnace":
			_block(Vector3(1.15, 1.5, 1.0), Vector3(0, 0.75, 0))
		"stove":
			_block(Vector3(1.38, 1.0, 0.92), Vector3(0, 0.5, 0))
			_block(Vector3(0.7, 1.0, 0.36), Vector3(0, 1.45, -0.26))
		"larder":
			_block(Vector3(1.1, 1.75, 0.56), Vector3(0, 0.875, 0))
		"compost_bin":
			_block(Vector3(1.16, 0.86, 0.96), Vector3(0, 0.43, 0))
		"scarecrow":
			_block(Vector3(0.3, 1.6, 0.3), Vector3(0, 0.8, 0))
		"chest":
			_block(Vector3(0.95, 0.7, 0.62), Vector3(0, 0.35, 0))


func _block(size: Vector3, at: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.position = at
	body.add_child(col)
	add_child(body)
	return col


## Every shape that makes up this kind, for Make.merged().
func _pieces() -> Array:
	match kind:
		"floor":
			return _floor_pieces()
		"wall", "window", "door":
			return _wall_pieces()
		"bed":
			return _bed_pieces()
		"chest":
			return _chest_pieces()
		"worktable":
			return _table_pieces()
		"bench":
			return _bench_pieces()
		"furnace":
			return _furnace_pieces()
		"scarecrow":
			return _scarecrow_pieces()
		"candle":
			return Candle.pieces()
	return _roof_pieces()


## Boards side by side with a skirt below, down into the ground.
func _floor_pieces() -> Array:
	var tones: Array[Material] = [Make.wood(Color(0.80, 0.56, 0.33)), Make.wood(Color(0.72, 0.49, 0.28)), Make.wood(Color(0.85, 0.62, 0.38))]
	var dark := Make.wood(Color(0.46, 0.29, 0.17))
	var out: Array = []
	var wide := CELL / 6.0
	for i in 6:
		out.append([Make.box(Vector3(wide - 0.025, 0.09, CELL)), tones[i % 3], Vector3(-CELL / 2.0 + wide * (i + 0.5), -0.045, 0)])
	out.append([Make.box(Vector3(CELL - 0.06, 0.05, CELL - 0.06)), dark, Vector3(0, -0.08, 0)])
	for side in 4:
		out.append([Make.box(Vector3(0.07, 1.5, CELL - 0.02)), dark, Vector3(CELL / 2.0 - 0.05, -0.84, 0).rotated(Vector3.UP, side * PI / 2.0), Vector3(0, side * PI / 2.0, 0)])
	return out


## Logs lying on top of each other. Windows and doors leave a gap in the middle.
func _wall_pieces() -> Array:
	var tones: Array[Material] = [Make.wood(Color(0.62, 0.40, 0.23)), Make.wood(Color(0.70, 0.47, 0.27))]
	var cut := Make.mat(Color(0.88, 0.69, 0.44))
	var trim := Make.wood(Color(0.42, 0.26, 0.15))
	var out: Array = []
	var lying := Vector3(0, 0, PI / 2.0)
	var gap := 0.0 if kind == "wall" else DOOR_WIDE
	var first := 3 if kind == "window" else 0  # rows of logs with the gap in them
	for i in 10:
		var y := 0.14 + i * 0.27
		var tone := tones[i % 2]
		var over := 0.14
		if gap > 0.0 and i >= first and i < 8:
			var length := (CELL - gap) / 2.0 + over
			for side in [-1.0, 1.0]:
				out.append([Make.cylinder(0.145, 0.145, length, 10), tone, Vector3(side * (gap / 2.0 + length / 2.0), y, 0), lying])
		else:
			out.append([Make.cylinder(0.145, 0.145, CELL + over * 2.0, 10), tone, Vector3(0, y, 0), lying])
		for side in [-1.0, 1.0]:
			out.append([Make.cylinder(0.12, 0.12, 0.02, 10), cut, Vector3(side * (CELL / 2.0 + over + 0.005), y, 0), lying])
	if gap > 0.0:
		var low := 0.0 if kind == "door" else 0.86
		var tall := DOOR_TALL - low
		for side in [-1.0, 1.0]:
			out.append([Make.box(Vector3(0.1, tall, 0.36)), trim, Vector3(side * (gap / 2.0), low + tall / 2.0, 0)])
		out.append([Make.box(Vector3(0.36, 0.1, gap + 0.2)), trim, Vector3(0, DOOR_TALL, 0), Vector3(0, PI / 2.0, 0)])
		if kind == "window":
			out.append([Make.box(Vector3(0.46, 0.09, gap + 0.3)), trim, Vector3(0, low, 0), Vector3(0, PI / 2.0, 0)])
			out.append([Make.box(Vector3(0.06, tall, 0.06)), trim, Vector3(0, low + tall / 2.0, 0)])
			out.append([Make.box(Vector3(0.06, 0.06, gap)), trim, Vector3(0, low + tall / 2.0, 0), Vector3(0, PI / 2.0, 0)])
	return out


## The door itself, measured from its hinge.
func _door_pieces() -> Array:
	var tones: Array[Material] = [Make.wood(Color(0.82, 0.56, 0.31)), Make.wood(Color(0.75, 0.50, 0.27))]
	var trim := Make.wood(Color(0.42, 0.26, 0.15))
	var wide := DOOR_WIDE - 0.1
	var upright := Vector3(PI / 2.0, 0, 0)
	var out: Array = []
	for i in 4:
		out.append([Make.box(Vector3(wide / 4.0 - 0.015, 0.08, DOOR_TALL - 0.08)), tones[i % 2], Vector3(wide / 4.0 * (i + 0.5), DOOR_TALL / 2.0, 0), upright])
	for y in [0.4, 1.7]:
		out.append([Make.box(Vector3(0.14, 0.14, wide)), trim, Vector3(wide / 2.0, y, 0), Vector3(0, PI / 2.0, 0)])
	for z in [-0.09, 0.09]:
		out.append([Make.sphere(0.06, 8), Make.mat(Color(0.95, 0.75, 0.30), 0.4), Vector3(wide - 0.14, 1.05, z)])
	return out


## Rows of boards climbing a slope. The low edge is at +Z before turning by `yaw`; `span` gives how far
## a row reaches left and right, from the bottom (0) to the top (1).
## A flat roof's boards. Sloped roofs are shaped by Roofs.
func _roof_pieces() -> Array:
	var tones: Array[Material] = [Make.wood(Color(0.70, 0.31, 0.19)), Make.wood(Color(0.61, 0.25, 0.16)), Make.wood(Color(0.75, 0.36, 0.22))]
	var out: Array = []
	for i in 6:
		var wide := CELL / 6.0
		out.append([Make.box(Vector3(wide - 0.02, 0.1, CELL + 0.1)), tones[i % 3], Vector3(-CELL / 2.0 + wide * (i + 0.5), WALL + 0.07, 0)])
	return out


func _bed_pieces() -> Array:
	var wood := Make.wood(Color(0.55, 0.35, 0.20))
	var hide := Make.mat(Color(0.63, 0.39, 0.22))
	var fur := Make.mat(Color(0.90, 0.82, 0.70))
	var pillow := Make.mat(Color(0.98, 0.95, 0.88))
	var out: Array = [
		[Make.box(Vector3(1.0, 0.14, 1.9)), wood, Vector3(0, 0.26, 0)],
		[Make.box(Vector3(0.92, 0.16, 1.8)), hide, Vector3(0, 0.40, 0)],
		[Make.capsule(0.14, 0.7), pillow, Vector3(0, 0.55, -0.68), Vector3(0, 0, PI / 2.0), Vector3(1, 1, 1.3)],
		[Make.box(Vector3(0.12, 0.09, 1.0)), wood, Vector3(0, 0.85, -0.95), Vector3(0, PI / 2.0, 0)],
		[Make.box(Vector3(0.09, 0.09, 1.0)), wood, Vector3(0, 0.62, -0.95), Vector3(0, PI / 2.0, 0)]]
	for x in [-0.46, 0.46]:
		out.append([Make.cylinder(0.06, 0.07, 1.0, 8), wood, Vector3(x, 0.5, -0.95)])
		out.append([Make.cylinder(0.06, 0.07, 0.55, 8), wood, Vector3(x, 0.27, 0.95)])
	# A fluffy fur blanket over the foot end.
	for i in 5:
		for k in 4:
			out.append([Make.sphere(0.17, 8), fur, Vector3(-0.42 + k * 0.28, 0.48, -0.1 + i * 0.23), Vector3.ZERO, Vector3(1.1, 0.55, 1.1)])
	return out


func _chest_pieces() -> Array:
	var tones: Array[Material] = [Make.wood(Color(0.72, 0.47, 0.26)), Make.wood(Color(0.65, 0.41, 0.22))]
	var trim := Make.wood(Color(0.36, 0.22, 0.13))
	var gold := Make.mat(Color(1.0, 0.78, 0.30), 0.4)
	var sideways := Vector3(0, PI / 2.0, 0)
	var out: Array = []
	for i in 3:
		out.append([Make.box(Vector3(0.58, 0.155, 0.9)), tones[i % 2], Vector3(0, 0.09 + i * 0.16, 0), sideways])
	out.append([Make.cylinder(0.3, 0.3, 0.92, 12), tones[0], Vector3(0, 0.49, 0), Vector3(0, 0, PI / 2.0), Vector3(0.75, 1, 1)])
	for x in [-0.36, 0.36]:
		out.append([Make.box(Vector3(0.08, 0.5, 0.62)), trim, Vector3(x, 0.25, 0)])
		out.append([Make.cylinder(0.32, 0.32, 0.08, 12), trim, Vector3(x, 0.49, 0), Vector3(0, 0, PI / 2.0), Vector3(0.75, 1, 1)])
	out.append([Make.box(Vector3(0.16, 0.2, 0.06)), gold, Vector3(0, 0.46, 0.32)])
	return out


## A stout table with a shelf below, thick boards on top and tools lying about.
func _table_pieces() -> Array:
	var tones: Array[Material] = [Make.wood(Color(0.78, 0.54, 0.31)), Make.wood(Color(0.70, 0.47, 0.26))]
	var dark := Make.wood(Color(0.43, 0.27, 0.16))
	var iron := Make.mat(Color(0.52, 0.55, 0.62), 0.35)
	var out: Array = []
	for i in 4:
		out.append([Make.box(Vector3(0.19, 0.1, 1.6)), tones[i % 2], Vector3(0, 0.82, -0.3 + i * 0.2), Vector3(0, PI / 2.0, 0)])
	for x in [-0.66, 0.66]:
		for z in [-0.28, 0.28]:
			out.append([Make.box(Vector3(0.13, 0.78, 0.13)), dark, Vector3(x, 0.39, z)])
		out.append([Make.box(Vector3(0.09, 0.1, 0.6)), dark, Vector3(x, 0.7, 0)])
	out.append([Make.box(Vector3(0.52, 0.05, 1.36)), tones[1], Vector3(0, 0.24, 0), Vector3(0, PI / 2.0, 0)])
	out.append([Make.cylinder(0.08, 0.08, 1.0, 9), Make.wood(Color(0.55, 0.36, 0.2)), Vector3(-0.1, 0.35, -0.08), Vector3(0, 0, PI / 2.0)])
	# A back board with tools hung on it.
	out.append([Make.box(Vector3(0.06, 0.5, 1.6)), tones[1], Vector3(0, 1.14, -0.36), Vector3(0, PI / 2.0, 0)])
	for x in [-0.72, 0.72]:
		out.append([Make.box(Vector3(0.1, 0.62, 0.1)), dark, Vector3(x, 1.12, -0.37)])
	out.append([Make.cylinder(0.02, 0.022, 0.36, 7), dark, Vector3(-0.45, 1.1, -0.3)])
	out.append([Make.box(Vector3(0.2, 0.09, 0.08)), iron, Vector3(-0.45, 1.28, -0.29)])
	out.append([Make.box(Vector3(0.42, 0.13, 0.015)), iron, Vector3(0.12, 1.16, -0.31), Vector3(0, 0, -0.12)])
	out.append([Make.box(Vector3(0.12, 0.16, 0.04)), dark, Vector3(0.37, 1.13, -0.31), Vector3(0, 0, -0.12)])
	# A vice at one end, and a hammer left lying.
	out.append([Make.box(Vector3(0.12, 0.17, 0.2)), iron, Vector3(0.6, 0.95, 0.14)])
	out.append([Make.box(Vector3(0.05, 0.17, 0.2)), iron, Vector3(0.74, 0.95, 0.14)])
	out.append([Make.cylinder(0.018, 0.018, 0.2, 7), iron, Vector3(0.82, 0.93, 0.14), Vector3(0, 0, PI / 2.0)])
	out.append([Make.cylinder(0.022, 0.026, 0.4, 7), dark, Vector3(-0.3, 0.9, 0.12), Vector3(0, 0.5, PI / 2.0)])
	out.append([Make.box(Vector3(0.1, 0.09, 0.22)), iron, Vector3(-0.47, 0.92, 0.21), Vector3(0, 0.5, 0)])
	return out


## A bench with a round grindstone at one end, for sharpening and mending.
func _bench_pieces() -> Array:
	var tones: Array[Material] = [Make.wood(Color(0.72, 0.50, 0.30)), Make.wood(Color(0.64, 0.43, 0.25))]
	var dark := Make.wood(Color(0.38, 0.25, 0.16))
	var stone := Make.mat(Color(0.66, 0.64, 0.62), 0.9)
	var iron := Make.mat(Color(0.52, 0.55, 0.62), 0.35)
	var cloth := Make.mat(Color(0.74, 0.28, 0.20))
	var out: Array = []
	for i in 3:
		out.append([Make.box(Vector3(0.2, 0.09, 0.95)), tones[i % 2], Vector3(-0.26, 0.74, -0.21 + i * 0.21), Vector3(0, PI / 2.0, 0)])
	for x in [-0.66, 0.12]:
		for z in [-0.24, 0.24]:
			out.append([Make.box(Vector3(0.11, 0.7, 0.11)), dark, Vector3(x, 0.35, z)])
	# The grindstone in its frame.
	for z in [-0.17, 0.17]:
		out.append([Make.box(Vector3(0.09, 0.86, 0.08)), dark, Vector3(0.34, 0.41, z), Vector3(0, 0, 0.28)])
		out.append([Make.box(Vector3(0.09, 0.86, 0.08)), dark, Vector3(0.62, 0.41, z), Vector3(0, 0, -0.28)])
	out.append([Make.cylinder(0.34, 0.34, 0.15, 24), stone, Vector3(0.48, 0.8, 0), Vector3(PI / 2.0, 0, 0)])
	out.append([Make.cylinder(0.08, 0.08, 0.18, 12), dark, Vector3(0.48, 0.8, 0), Vector3(PI / 2.0, 0, 0)])
	out.append([Make.cylinder(0.02, 0.02, 0.5, 8), iron, Vector3(0.48, 0.8, 0.06), Vector3(PI / 2.0, 0, 0)])
	out.append([Make.box(Vector3(0.05, 0.22, 0.04)), iron, Vector3(0.48, 0.71, 0.31)])
	out.append([Make.cylinder(0.025, 0.025, 0.13, 8), dark, Vector3(0.48, 0.62, 0.37), Vector3(PI / 2.0, 0, 0)])
	# A half-mended axe, a rag and a pot of nails.
	out.append([Make.cylinder(0.02, 0.024, 0.55, 7), dark, Vector3(-0.32, 0.81, 0.08), Vector3(0, 0.25, PI / 2.0)])
	out.append([Make.box(Vector3(0.12, 0.04, 0.17)), iron, Vector3(-0.55, 0.815, 0.08), Vector3(0, 0.25, 0)])
	out.append([Make.box(Vector3(0.2, 0.025, 0.16)), cloth, Vector3(0.02, 0.8, 0.14), Vector3(0, 0.5, 0)])
	out.append([Make.cylinder(0.075, 0.06, 0.13, 12), Make.mat(Color(0.62, 0.36, 0.22)), Vector3(-0.05, 0.85, -0.2)])
	out.append([Make.cylinder(0.06, 0.06, 0.02, 10), iron, Vector3(-0.05, 0.91, -0.2)])
	return out


## Stones piled around a fire, with a chimney.
func _furnace_pieces() -> Array:
	var tones: Array[Material] = [Make.mat(Color(0.54, 0.52, 0.54)), Make.mat(Color(0.46, 0.44, 0.47)), Make.mat(Color(0.60, 0.55, 0.51))]
	var gap := Make.mat(Color(0.30, 0.27, 0.27))
	var soot := Make.mat(Color(0.06, 0.04, 0.04), 1.0)
	var ember := Make.mat(Color(1.0, 0.42, 0.10))
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.36, 0.08)
	ember.emission_energy_multiplier = 2.2
	var out: Array = [[Make.cylinder(0.42, 0.54, 1.0, 14), gap, Vector3(0, 0.5, 0)], [Make.cylinder(0.2, 0.4, 0.42, 12), gap, Vector3(0, 1.18, 0)]]
	var n := 0
	for ring in 5:
		var r := 0.54 - ring * 0.025
		for k in 11:
			var a := (k + 0.5 * (ring % 2)) * TAU / 11.0
			var mouth := absf(wrapf(a - PI / 2.0, -PI, PI)) < 0.42 and ring < 3
			if mouth:
				continue
			out.append([Make.rock(120 + n % 7, 0.17), tones[n % 3], Vector3(cos(a) * r, 0.12 + ring * 0.2, sin(a) * r), Vector3(0, -a, 0), Vector3(0.72, 0.68, 1.05)])
			n += 1
	for ring in 4:
		var r := 0.40 - ring * 0.055
		for k in 7:
			var a := (k + 0.5 * (ring % 2)) * TAU / 7.0
			out.append([Make.rock(120 + n % 7, 0.15), tones[n % 3], Vector3(cos(a) * r, 1.06 + ring * 0.15, sin(a) * r), Vector3(0, -a, 0), Vector3(0.75, 0.62, 1.1)])
			n += 1
	out.append([Make.cylinder(0.14, 0.14, 0.03, 12), soot, Vector3(0, 1.58, 0)])
	out.append([Make.sphere(0.25, 14), soot, Vector3(0, 0.3, 0.4), Vector3.ZERO, Vector3(0.95, 1.15, 0.6)])
	for k in 6:
		out.append([Make.rock(130 + k, 0.075), ember, Vector3(-0.15 + k * 0.06, 0.13 + (k % 2) * 0.04, 0.53)])
	# A lintel over the mouth and a hearth stone.
	out.append([Make.rock(141, 0.3), tones[2], Vector3(0, 0.67, 0.49), Vector3.ZERO, Vector3(1.2, 0.36, 0.5)])
	out.append([Make.rock(144, 0.36), tones[1], Vector3(0, 0.02, 0.62), Vector3.ZERO, Vector3(1.1, 0.2, 0.55)])
	return out


## Old clothes on a wooden cross, stuffed with straw.
func _scarecrow_pieces() -> Array:
	var pole := Make.wood(Color(0.55, 0.36, 0.21))
	var straw := Make.mat(Color(0.93, 0.78, 0.40))
	var sack := Make.mat(Color(0.90, 0.78, 0.55))
	var shirt := Make.mat(Color(0.78, 0.28, 0.20))
	var patch := Make.mat(Color(0.95, 0.72, 0.30))
	var hat := Make.mat(Color(0.36, 0.25, 0.18))
	var black := Make.mat(Color(0.10, 0.07, 0.06))
	var lying := Vector3(0, 0, PI / 2.0)
	var out: Array = [
		[Make.cylinder(0.05, 0.06, 1.7, 8), pole, Vector3(0, 0.8, 0)],
		[Make.cylinder(0.04, 0.04, 1.5, 8), pole, Vector3(0, 1.28, 0), lying],
		[Make.cylinder(0.17, 0.25, 0.62, 12), shirt, Vector3(0, 1.08, 0)],
		[Make.cylinder(0.1, 0.13, 1.06, 10), shirt, Vector3(0, 1.28, 0), lying],
		[Make.box(Vector3(0.15, 0.15, 0.03)), patch, Vector3(0.07, 1.0, 0.21), Vector3(-0.1, 0, 0.2)],
		[Make.sphere(0.21, 14), sack, Vector3(0, 1.62, 0)],
		[Make.cylinder(0.36, 0.38, 0.04, 16), hat, Vector3(0, 1.76, 0), Vector3(0.06, 0, 0.1)],
		[Make.cylinder(0.10, 0.21, 0.27, 12), hat, Vector3(-0.01, 1.9, 0), Vector3(0.06, 0, 0.1)],
		[Make.box(Vector3(0.18, 0.022, 0.03)), black, Vector3(0, 1.55, 0.2)],
		[Make.cylinder(0.0, 0.035, 0.1, 6), patch, Vector3(0, 1.62, 0.24), Vector3(PI / 2.0, 0, 0)]]
	for side in [-1.0, 1.0]:
		out.append([Make.sphere(0.034, 8), black, Vector3(side * 0.085, 1.68, 0.175)])
		for k in 5:
			out.append([Make.cylinder(0.006, 0.014, 0.24, 4), straw, Vector3(side * 0.62, 1.28 + (k - 2) * 0.035, (k % 2) * 0.05), Vector3(0, 0, side * (-PI / 2.0 + (k - 2) * 0.25))])
	for k in 9:
		var a := k * TAU / 9.0
		out.append([Make.cylinder(0.014, 0.006, 0.24, 4), straw, Vector3(cos(a) * 0.19, 0.72, sin(a) * 0.19), Vector3(sin(a) * -0.3, 0, cos(a) * 0.3)])
	return out


## A canvas ridge tent with its opening toward +Z.
func _tent() -> void:
	var canvas := _mat(Color(0.90, 0.78, 0.56))
	var shade := _mat(Color(0.74, 0.58, 0.38))
	var pole := _mat(Color(0.50, 0.32, 0.18))
	var half := 1.0  # half the width
	var tall := 1.55
	var deep := 1.15  # half the length
	var slope := atan2(half, tall)
	var side_length := Vector2(half, tall).length() + 0.12
	for side in [-1.0, 1.0]:
		Make.part(self, Make.box(Vector3(0.05, side_length, deep * 2.0)), canvas,
				Vector3(side * half * 0.5, tall * 0.5, 0), Vector3(0, 0, side * slope))
		# Darker hem along the ground.
		Make.part(self, Make.box(Vector3(0.07, 0.16, deep * 2.0 + 0.02)), shade,
				Vector3(side * (half - 0.04), 0.1, 0), Vector3(0, 0, side * slope))
		# Crossed poles poking out at both ends.
		for z in [-deep - 0.03, deep + 0.03]:
			Make.part(self, Make.cylinder(0.035, 0.045, side_length + 0.3, 7), pole,
					Vector3(side * half * 0.46, tall * 0.54, z), Vector3(0, 0, side * slope))
		# Door flaps, folded back.
		Make.part(self, _triangle(Vector3(side * half, 0, 0), Vector3(0, tall, 0), Vector3(side * half * 0.5, 0, 0.22)), shade,
				Vector3(0, 0, deep))
		for z in [-0.8, 0.8]:
			Make.part(self, Make.cylinder(0.025, 0.02, 0.24, 5), pole, Vector3(side * (half + 0.24), 0.08, z), Vector3(0, 0, side * -0.4))
	Make.part(self, Make.cylinder(0.04, 0.04, deep * 2.0 + 0.4, 7), pole, Vector3(0, tall + 0.03, 0), Vector3(PI / 2, 0, 0))
	Make.part(self, _triangle(Vector3(-half, 0, 0), Vector3(0, tall, 0), Vector3(half, 0, 0)), shade, Vector3(0, 0, -deep + 0.02))
	# Bedroll and pillow.
	Make.part(self, Make.box(Vector3(0.75, 0.1, 1.9)), _mat(Color(0.66, 0.27, 0.20)), Vector3(0, 0.07, 0.05))
	Make.part(self, Make.capsule(0.13, 0.6), _mat(Color(0.95, 0.90, 0.78)), Vector3(0, 0.17, -0.72), Vector3(0, 0, PI / 2))
	if not ghost:
		var shape := BoxShape3D.new()
		shape.size = Vector3(half * 1.8, 1.5, deep * 2.0)
		Make.solid(self, shape, Vector3(0, 0.75, 0))


func _triangle(a: Vector3, b: Vector3, c: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [a, b, c]:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()
