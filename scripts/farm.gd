class_name Farm
extends Node3D
## The vegetable garden: digging soil, planting, watering, picking, and the crow that comes for the crops.
## Soil sits on a grid, so squares dug next to each other line up in neat rows.

const CELL := 1.25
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
var plots := {}  # square of the grid -> its Soil
var water := 0  # left in the watering can
var problem := ""  # why the ground here can't be dug, or ""
var aimed := Vector2i.ZERO  # the square the hoe is pointing at
var _marker := MeshInstance3D.new()
var _marker_mat := StandardMaterial3D.new()
var _crow_wait := 0.0


func _ready() -> void:
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker.mesh = Make.box(Vector3(Soil.SIZE, 0.12, Soil.SIZE))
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


func _middle(cell: Vector2i) -> Vector3:
	var x := cell.x * CELL
	var z := cell.y * CELL
	return Vector3(x, terrain.height(x, z), z)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func soil_at(x: float, z: float, extra := 0.0) -> bool:
	if plots.is_empty():
		return false
	var cell := cell_at(Vector3(x, 0, z))
	var edge := Soil.SIZE / 2.0 + extra
	return plots.has(cell) and absf(x - cell.x * CELL) < edge and absf(z - cell.y * CELL) < edge


## Shows which square the hoe would dig, or hides it.
func preview(on: bool, aim: Vector3) -> void:
	_marker.visible = false
	if not on:
		return
	var away := Vector2(aim.x - player.position.x, aim.z - player.position.z).limit_length(2.0)
	aimed = cell_at(player.position + Vector3(away.x, 0, away.y))
	problem = _why_not(aimed)
	if plots.has(aimed):
		return
	_marker.visible = true
	_place(_marker, aimed)
	_marker_mat.albedo_color = Color(0.55, 1.0, 0.45, 0.5) if problem == "" else Color(1.0, 0.3, 0.2, 0.5)


## Lays something flat on the slope of the ground.
func _place(what: Node3D, cell: Vector2i) -> void:
	var at := _middle(cell)
	var h := func(x: float, z: float) -> float: return terrain.height(at.x + x, at.z + z)
	var up := Vector3(h.call(-0.5, 0) - h.call(0.5, 0), 1.0, h.call(0, -0.5) - h.call(0, 0.5)).normalized()
	var across := up.cross(Vector3.BACK).normalized()
	what.transform = Transform3D(Basis(across, up, across.cross(up)), at)


func _why_not(cell: Vector2i) -> String:
	var at := _middle(cell)
	var flat := Vector2(at.x, at.z)
	if plots.has(cell):
		return "This is soil already."
	if flat.length() > Player.LIMIT - 2.0:
		return "That's too far into the woods."
	if flat.distance_to(Scenery.DEN) < 7.0:
		return "The ground is all rock here."
	if flat.distance_to(Trader.SPOT) < Trader.ROOM:
		return "The trader needs this spot."
	if _flat(at, campfire.position) < 2.4:
		return "That's too close to the fire."
	if terrain.pond_distance(at.x, at.z) < Terrain.POND_RADIUS + 1.1 or terrain.in_river(at.x, at.z, 1.0):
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
	var low := at.y
	var high := at.y
	for corner: Vector2 in [Vector2(-0.6, -0.6), Vector2(0.6, -0.6), Vector2(-0.6, 0.6), Vector2(0.6, 0.6)]:
		var y := terrain.height(at.x + corner.x, at.z + corner.y)
		low = minf(low, y)
		high = maxf(high, y)
	return "The ground is too steep here." if high - low > 0.9 else ""


## Digs the square the hoe points at. Null if it can't.
func dig() -> Soil:
	return null if problem != "" else add_plot(aimed)


func add_plot(cell: Vector2i) -> Soil:
	var plot := Soil.new()
	add_child(plot)
	_place(plot, cell)
	plots[cell] = plot
	builder.obstacles.append(plot)
	for p in scenery.pickups:
		if not p.once and p.ready_to_take and _flat(p.position, plot.position) < 0.8:
			p.take()  # loose sticks and stones wait until there's room again
	scenery.settle(plot.position)
	return plot


## Lets the grass grow back over a square of soil.
func remove_plot(plot: Soil) -> void:
	var at := plot.position
	plots.erase(plots.find_key(plot))
	builder.obstacles.erase(plot)
	plot.remove_from_group("soil")
	plot.queue_free()
	if crow and crow.target == plot:
		crow.startle()
	scenery.settle(at)


## The seeds to plant: the ones in hand, otherwise the first in the backpack. "" if there are none.
func seeds(inventory: Inventory, held: String) -> String:
	if held.ends_with("_seed"):
		return held
	for s in inventory.slots:
		if s.get("id", "").ends_with("_seed"):
			return s["id"]
	return ""


## What could be done with a square right now: "pick", "water", "plant" or "".
func job(plot: Soil, has_seeds: bool, has_can: bool) -> String:
	if plot.ripe():
		return "pick"
	if plot.plant == "":
		return "plant" if has_seeds else ""
	return "water" if plot.thirsty() and has_can and water > 0 else ""


## The square to work on: one close by where there's something to do, preferring what the camper faces.
func nearest(here: Vector3, facing: float, has_seeds: bool, has_can: bool) -> Soil:
	var ahead := here + Vector3(sin(facing), 0, cos(facing)) * 0.7
	var best: Soil = null
	var score := INF
	for plot: Soil in plots.values():
		if _flat(plot.position, here) > REACH:
			continue
		var s := _flat(plot.position, ahead) + (0.0 if job(plot, has_seeds, has_can) != "" else 5.0)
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
	for cell: Vector2i in plots:
		var p: Soil = plots[cell]
		out.append([cell, p.plant, p.growth, p.wet])
	return out


func restore(saved: Array) -> void:
	for s: Array in saved:
		if plots.has(s[0]):
			continue
		var plot := add_plot(s[0])
		if Soil.PLANTS.has(s[1]):
			plot.plant = s[1]
			plot.growth = s[2]
		plot.wet = s[3]
		plot._show()
