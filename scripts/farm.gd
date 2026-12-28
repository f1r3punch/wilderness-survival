class_name Farm
extends Node3D
## The vegetable garden: plowing soil, planting, watering, picking, and the crow that comes for the crops.
## A new square clicks onto the side of one that's there, at the same height and facing the same way, so
## a field has no gaps. The first square of a field lines up with a house nearby, and R turns it.

const CELL := Soil.SIZE
const TURN := PI / 12.0  # how far R turns a new field
const REACH := 1.75  # how close you stand to do something with a square of soil
const CAN_FULL := 10  # how many squares one watering can waters
const SCARE := 9.0  # a scarecrow keeps crows this far away

signal crow_landed(at: Vector3)
signal crop_eaten(kind: String)

var terrain: Terrain
var scenery: Scenery
var builder: Builder
var player: Player
var campfire: Campfire
var bushes: Array[BerryBush] = []  # the game's own list
var crow: Crow
var plots := {}  # where it is, roughly -> its Soil
var water := 0  # left in the watering can
var problem := ""  # why the ground here can't be dug, or ""
var aimed: Soil  # the soil the hoe is pointing at, or null when it points at new ground
var spot := Vector3.ZERO  # where the hoe would dig
var spot_turn := 0.0  # which way that square would face
var _turns := 0
var _marker := MeshInstance3D.new()
var _marker_mat := StandardMaterial3D.new()
var _crow_wait := 0.0


func _ready() -> void:
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker.mesh = Make.box(Vector3(Soil.SIZE - 0.04, 0.14, Soil.SIZE - 0.04))
	_marker.material_override = _marker_mat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)


func _process(delta: float) -> void:
	for plot: Soil in plots.values():
		plot.grow(delta)
	if crow == null or crow.busy():
		return
	_crow_wait += delta
	if _crow_wait >= Tuning.num("crow_visit"):
		_crow_wait = 0.0
		var target := _tempting()
		if target:
			crow.visit(target)


static func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))


static func _key(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / CELL * 4.0), roundi(at.z / CELL * 4.0))


## The middle of a square of the map, on the ground.
func _middle(cell: Vector2i) -> Vector3:
	var x := cell.x * CELL
	var z := cell.y * CELL
	return Vector3(x, terrain.height(x, z), z)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The soil covering this spot, or null.
func plot_at(at: Vector3, extra := 0.0) -> Soil:
	var edge := Soil.SIZE / 2.0 + extra
	for plot: Soil in plots.values():
		if _flat(plot.position, at) < edge * 1.5:
			var p := plot.inside(at)
			if absf(p.x) <= edge and absf(p.y) <= edge:
				return plot
	return null


func soil_at(x: float, z: float, extra := 0.0) -> bool:
	return plot_at(Vector3(x, 0, z), extra) != null


func turn() -> void:
	_turns = (_turns + 1) % int(TAU / TURN)


## Which way a field faces when there's no soil to join: like the nearest house, else like the view.
func _field_turn(at: Vector3) -> float:
	var base := snappedf(player.camera_yaw, TURN)
	var closest := 16.0
	for s in builder.structures:
		if s.kind == "floor" and _flat(s.position, at) < closest:
			closest = _flat(s.position, at)
			base = s.rotation.y
	return base + _turns * TURN


## Works out where the hoe would dig when pointed at `aim`: onto the side of a field if one is close.
func point(aim: Vector3) -> void:
	aimed = plot_at(aim)
	if aimed:
		spot = aimed.position
		spot_turn = aimed.rotation.y
		return
	var best := CELL * 0.95
	var join: Soil = null
	for plot: Soil in plots.values():
		if _flat(plot.position, aim) > CELL * 2.5:
			continue
		for side: Vector3 in Builder.SIDES:
			var beside := plot.position + Basis(Vector3.UP, plot.rotation.y) * side * CELL
			var d := _flat(beside, aim)
			if d < best and not _taken(beside):
				best = d
				join = plot
				spot = beside
	if join:
		spot.y = join.position.y
		spot_turn = join.rotation.y
		return
	spot_turn = _field_turn(aim)
	spot = Vector3(aim.x, 0, aim.z)
	spot.y = _lie(spot, spot_turn)[0]


func _taken(at: Vector3) -> bool:
	return plots.values().any(func(p: Soil) -> bool: return _flat(p.position, at) < CELL * 0.7)


## The ground under a square: [average height, lowest, highest].
func _lie(at: Vector3, turned: float) -> Array:
	var total := 0.0
	var low := INF
	var high := -INF
	for i in 9:
		var p := at + Basis(Vector3.UP, turned) * Vector3((i % 3 - 1) * 0.62, 0, (i / 3 - 1) * 0.62)
		var y := terrain.height(p.x, p.z)
		total += y
		low = minf(low, y)
		high = maxf(high, y)
	return [total / 9.0, low, high]


## Shows where the hoe would dig, or hides it.
func preview(on: bool, aim: Vector3) -> void:
	_marker.visible = false
	if not on:
		return
	var away := Vector2(aim.x - player.position.x, aim.z - player.position.z).limit_length(2.0)
	point(player.position + Vector3(away.x, 0, away.y))
	problem = "This is soil already." if aimed else _why_not(spot, spot_turn)
	if aimed:
		return
	_marker.visible = true
	_marker.position = spot + Vector3(0, 0.06, 0)
	_marker.rotation.y = spot_turn
	_marker_mat.albedo_color = Color(0.55, 1.0, 0.45, 0.5) if problem == "" else Color(1.0, 0.3, 0.2, 0.5)


func _why_not(at: Vector3, turned := 0.0) -> String:
	var flat := Vector2(at.x, at.z)
	if flat.length() > Player.LIMIT - 2.0:
		return "That's too far into the woods."
	if flat.distance_to(Scenery.DEN) < 7.0:
		return "The ground is all rock here."
	if flat.distance_to(Trader.SPOT) < Trader.ROOM:
		return "The trader needs this spot."
	if _flat(at, campfire.position) < 2.4:
		return "That's too close to the fire."
	if terrain.pond_distance(at.x, at.z) < Terrain.POND_RADIUS + 1.6 or terrain.in_river(at.x, at.z, 1.6):
		return "It's too wet to dig here."
	for h in scenery.near(at.x, at.z):
		if h.kind == "tree" and _flat(h.position, at) < 1.1:
			return "Chop that tree down first." if h.alive else "Remove that stump first."
		if h.kind == "rock" and h.alive and _flat(h.position, at) < h.reach - 0.4:
			return "Mine that boulder first."
	for bush in bushes:
		if _flat(bush.position, at) < 1.3:
			return "Remove that bush first."
	for s in builder.structures:
		var close := s.covers(at, 0.65) if s.slot() == "floor" else s.slot() in ["free", "furniture"] and _flat(s.position, at) < s.footprint + 0.35
		if close:
			return "Something is in the way."
	for p: Soil in plots.values():
		if _flat(p.position, at) < CELL * 0.98:
			return "That's too close to the other soil. Point right beside it."
	# The ground is levelled to suit, so all that matters is that it isn't a bank or a cliff.
	var lie := _lie(at, turned)
	return "The ground is too steep here." if maxf(lie[2] - at.y, at.y - lie[1]) > 1.3 else ""


## Digs where the hoe points. Null if it can't.
func dig() -> Soil:
	return null if problem != "" else add_at(spot, spot_turn)


## Plows a square on a whole square of the map (the automatic test lays out fields this way).
func add_plot(cell: Vector2i) -> Soil:
	return add_at(_middle(cell), 0.0)


func add_at(at: Vector3, turned: float) -> Soil:
	var plot := Soil.new()
	plot.position = at
	plot.rotation.y = turned
	add_child(plot)
	plots[_key(at)] = plot
	builder.level_ground(at, func() -> void: terrain.add_pad(plot, at, turned, Soil.SIZE / 2.0, 0.3, 0.0, 3.5))
	builder.obstacles.append(plot)
	_join_up(at)
	for p in scenery.pickups:
		if not p.once and p.ready_to_take and _flat(p.position, plot.position) < 0.9:
			p.take()  # loose sticks and stones wait until there's room again
	scenery.settle(plot.position)
	return plot


## Tells the squares around here who their neighbours are now.
func _join_up(around: Vector3) -> void:
	for plot: Soil in plots.values():
		if _flat(plot.position, around) > CELL * 1.6:
			continue
		var sides := 0
		var bits := [[1, Vector3.RIGHT], [2, Vector3.LEFT], [4, Vector3.BACK], [8, Vector3.FORWARD]]
		for bit: Array in bits:
			var beside := plot.position + plot.basis * (bit[1] as Vector3) * CELL
			if plots.values().any(func(p: Soil) -> bool: return p != plot and _flat(p.position, beside) < 0.25):
				sides |= bit[0]
		plot.join(sides)


## Lets the ground go back to how it was.
func remove_plot(plot: Soil) -> void:
	var at := plot.position
	plots.erase(plots.find_key(plot))
	builder.obstacles.erase(plot)
	plot.remove_from_group("soil")
	builder.level_ground(at, func() -> void: terrain.remove_pad(plot))
	plot.queue_free()
	if crow and crow.target == plot:
		crow.startle()
	_join_up(at)
	scenery.settle(at)


## The seeds to plant: the ones in hand, otherwise the first in the backpack. "" if there are none.
func seeds(inventory: Inventory, held: String) -> String:
	if held.ends_with("_seed"):
		return held
	for s in inventory.slots:
		if s.get("id", "").ends_with("_seed"):
			return s["id"]
	return ""


## What could be done with a square right now: "pick", "water", "feed", "plant" or "".
func job(plot: Soil, has_seeds: bool, has_can: bool, has_compost := false) -> String:
	if plot.ripe():
		return "pick"
	if plot.plant == "":
		return "plant" if has_seeds else ""
	if plot.thirsty() and has_can and water > 0:
		return "water"
	return "feed" if has_compost and plot.hungry() and not Soil.winter else ""


## The square to work on: one close by where there's something to do, preferring what the camper faces.
func nearest(here: Vector3, facing: float, has_seeds: bool, has_can: bool, has_compost := false) -> Soil:
	var ahead := here + Vector3(sin(facing), 0, cos(facing)) * 0.7
	var best: Soil = null
	var score := INF
	for plot: Soil in plots.values():
		if _flat(plot.position, here) > REACH:
			continue
		var s := _flat(plot.position, ahead) + (0.0 if job(plot, has_seeds, has_can, has_compost) != "" else 5.0)
		if s < score:
			score = s
			best = plot
	return best


## Is there a scarecrow close enough to look after this spot?
func guarded(at: Vector3) -> bool:
	return builder.structures.any(func(s: Structure) -> bool: return s.kind == "scarecrow" and _flat(s.position, at) < SCARE)


## A plant a crow would like: well grown, with no scarecrow and nobody standing beside it.
func _tempting() -> Soil:
	var found: Array = plots.values().filter(func(p: Soil) -> bool:
		return p.plant != "" and p.growth > 0.25 and not guarded(p.position) and _flat(p.position, player.position) > 5.0)
	return null if found.is_empty() else found.pick_random()


func eaten(plot: Soil) -> void:
	var kind := plot.plant
	plot.clear()
	crop_eaten.emit(kind)


## Makes everything ripe (from the debug menu).
func ripen() -> void:
	for plot: Soil in plots.values():
		if plot.plant != "":
			plot.growth = 1.0
			plot._show()


func save() -> Array:
	var out: Array = []
	for p: Soil in plots.values():
		out.append([p.position, p.plant, p.growth, p.wet, p.rotation.y, p.fed])
	return out


func restore(saved: Array) -> void:
	for s: Array in saved:
		var at: Vector3
		if s[0] is Vector2i:  # a garden from before soil could be turned
			at = _middle(s[0])
			for p: Soil in plots.values():
				if _flat(p.position, at) < CELL * 1.1:
					at.y = p.position.y  # one level field, no steps
					break
		else:
			at = s[0]
		if plots.has(_key(at)):
			continue
		var plot := add_at(at, s[4] if s.size() > 4 else 0.0)
		if Soil.PLANTS.has(s[1]):
			plot.plant = s[1]
			plot.growth = s[2]
			plot.fed = s[5] if s.size() > 5 else false
		plot.wet = s[3]
		plot._show()
