class_name Builder
extends Node3D
## Putting structures down and packing them up. While one is in hand, a see-through copy
## follows the mouse: green where it fits, red where it doesn't.
## House pieces click into place: floors beside floors, walls on the sides of floors, roofs above them.

const REACH := 6.0
const CLICKS := 2.6  # how close to a free place you need to point for a house piece to jump there
const LITTLE := PI / 12.0  # a small turn
const THICK := 0.15  # half the thickness of a log wall
const SIDES: Array[Vector3] = [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]

var terrain: Terrain
var scenery: Scenery
var player: Player
var obstacles: Array[Node3D] = []  # bushes and the campfire
var structures: Array[Structure] = []
var sight := Vector3.ZERO  # how far the pointer moves toward the camera for each metre up, set by the game
var problem := ""  # why it can't go here, or ""
var _ghost: Structure
var _opened := {}  # the walls and roofs hidden just now
var _opened_for: Structure
var _opened_count := 0
var _opened_yaw := 0.0
var _turn := 0.0
var _quarters := 0  # extra turns for house pieces
var _twist := 0.0  # how far furniture is turned from square with the house
var _edit: Structure  # the roof pointed at with a roof in hand, whose end R changes
var _edit_side := -1
var _reshaping := false


## Shows the preview of `kind` near `aim`, or hides it when kind is "".
func preview(kind: String, aim: Vector3) -> void:
	_edit = null
	if _ghost and _ghost.kind != kind:
		_ghost.queue_free()
		_ghost = null
	if kind == "":
		return
	if _ghost == null:
		_ghost = Structure.create(kind, true)
		_turn = player.camera_yaw
		_quarters = 0
		_twist = 0.0
		add_child(_ghost)
	var ground := aim
	var pointed := aim + sight * Candle.HIGH  # what the pointer is on at that height, instead of on the ground
	# Within reach.
	var away := Vector2(aim.x - player.position.x, aim.z - player.position.z).limit_length(REACH)
	aim = Vector3(player.position.x + away.x, 0, player.position.z + away.y)
	match _ghost.slot():
		"floor":
			problem = _aim_floor(aim)
		"edge":
			problem = _aim_edge(aim)
		"roof":
			problem = _aim_roof(aim, ground)
		"furniture":
			problem = _aim_furniture(aim)
			if _ghost.kind == "stove":
				_reach_roof(_ghost)
		"rug":
			problem = _aim_rug(aim)
		"wall":
			problem = _aim_wall(pointed)
		_:
			problem = _aim_free(aim)
	_ghost.tint(problem == "" or _edit != null)


## `little` turns furniture and tents by a small step, for fitting them in just so.
func turn(little := false) -> void:
	if _ghost and _ghost.kind == "roof_slope":  # it turns itself; R is for the ends
		if is_instance_valid(_edit) and _edit_side >= 0:
			switch_end(_edit, _edit_side)
		return
	_turn = wrapf(_turn + (LITTLE if little else PI / 4.0), 0.0, TAU)
	_twist = wrapf(_twist + LITTLE, 0.0, TAU) if little else wrapf((floorf(_twist / (PI / 2.0) + 0.01) + 1.0) * PI / 2.0, 0.0, TAU)
	if not little:
		_quarters = (_quarters + 1) % 48


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _of(slot: String) -> Array[Structure]:
	return structures.filter(func(s: Structure) -> bool: return s.slot() == slot)


## Something of this sort already standing at (almost) this exact spot, or null.
func _at(slot: String, spot: Vector3) -> Structure:
	for s in structures:
		if s.slot() == slot and _flat(s.position, spot) < 0.4:
			return s
	return null


## Never on top of the camper: moves the ghost out to at least `closest` metres away.
func _put_ghost(aim: Vector3, closest: float) -> void:
	var away := Vector2(aim.x - player.position.x, aim.z - player.position.z)
	if away.length() < 0.1:
		away = Vector2(sin(player.body.rotation.y), cos(player.body.rotation.y)) * 0.1
	away = away.normalized() * clampf(away.length(), closest, REACH)
	var x := player.position.x + away.x
	var z := player.position.z + away.y
	_ghost.position = Vector3(x, terrain.height(x, z), z)
	_ghost.rotation.y = _turn


## Anywhere flat outside. Close to a house it lines up with the wall, its back to it, and slides right up against it.
func _aim_free(aim: Vector3) -> String:
	_put_ghost(aim, _ghost.footprint + 0.5)
	var solids := _yard(_ghost.position)
	var side := _nearest_side(_ghost.position)
	if side < INF:
		_ghost.rotation.y = side + _twist
	if floor_under(_ghost.position) == null:
		_slide_out(solids)
		_ghost.position.y = terrain.height(_ghost.position.x, _ghost.position.z)
	var bad := _check(_ghost)
	return bad if bad != "" else "You're standing in the way." if _on_player() else ""


## The way out from the wall of a house within a step or two of here, or INF.
func _nearest_side(at: Vector3) -> float:
	var best := 2.0
	var out := INF
	for f in _of("floor"):
		var p := f.inside(at)
		var past := p.abs() - Vector2.ONE * Structure.CELL / 2.0
		var d := past.max(Vector2.ZERO).length()
		if d < best:
			best = d
			var i := (0 if p.y > 0.0 else 2) if past.y > past.x else (1 if p.x > 0.0 else 3)
			out = f.rotation.y + i * PI / 2.0
	return out


## What there is to bump into outside round here: houses, room for their doors to swing, and what stands about.
func _yard(here: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in structures:
		if _flat(s.position, here) > 5.0:
			continue
		match s.slot():
			"floor":
				var square := _square(s.position, s.rotation.y)
				square["half"] += Vector2.ONE * (THICK + 0.02)
				out.append(square)
			"edge":
				out.append(_wall_box(s))
				if s.kind == "door":
					out.append(_swing(s))
			"free", "furniture":
				if floor_under(s.position) == null:
					out.append(_box(s))
	return out


## Where a door needs to be free: all of its swing on one side of the wall, and a step on the other.
func _swing(door: Structure) -> Dictionary:
	var middle := door.position + door.basis.orthonormalized() * Vector3(-0.1, 0, 0.3)
	return {"at": Vector2(middle.x, middle.z), "half": Vector2(0.75, 1.0), "turn": door.rotation.y, "door": true}


## Slides the preview out of whatever it overlaps, so it ends up touching instead.
func _slide_out(solids: Array[Dictionary]) -> void:
	for i in 12:
		var clear := true
		# First what it squarely faces, then what it only clips with a corner.
		for facing in [true, false]:
			for solid in solids:
				if _faces(solid) != facing:
					continue
				var push := _overlap(_box(_ghost), solid, facing)
				if push != Vector2.ZERO:
					_ghost.position += Vector3(push.x, 0, push.y)
					clear = false
		if clear:
			break


func _on_player() -> bool:
	var here := _ghost.inside(player.position).abs()
	var half: Vector2 = Structure.KINDS[_ghost.kind]["half"]
	return here.x < half.x + 0.28 and here.y < half.y + 0.28


## Beside another floor if there's one to join, otherwise the start of a new house.
func _aim_floor(aim: Vector3) -> String:
	var best := CLICKS
	var snapped_to: Structure = null
	for f in _of("floor"):
		if _flat(f.position, aim) > REACH:
			continue
		for side in SIDES:
			var spot := f.position + f.basis * side * Structure.CELL
			var d := _flat(spot, aim)
			if d < best and _at("floor", spot) == null:
				best = d
				snapped_to = f
				_ghost.position = spot
	if snapped_to:
		_ghost.rotation.y = snapped_to.rotation.y
	else:
		_put_ghost(aim, 0.0)
	# The ground is levelled to suit, so all that matters is that it isn't a cliff.
	var low := INF
	var high := -INF
	var total := 0.0
	for i in 9:
		var p := _ghost.position + _ghost.basis * Vector3((i % 3 - 1) * 1.2, 0, (i / 3 - 1) * 1.2)
		var h := terrain.height(p.x, p.z)
		low = minf(low, h)
		high = maxf(high, h)
		total += h
	if snapped_to == null:
		_ghost.position.y = total / 9.0 + 0.12
		for f in _of("floor"):
			if _flat(f.position, _ghost.position) < Structure.CELL * 1.7:
				return "Point next to your other floor."
	if high > _ghost.position.y + Terrain.PAD_DEEP or low < _ghost.position.y - Terrain.PAD_DEEP:
		return "The ground is too steep here."
	var place := _bad_place(_ghost.position)
	if place != "":
		return place
	if Vector2(_ghost.position.x, _ghost.position.z).distance_to(Terrain.FALLS) < 9.0:
		return "That's too close to the waterfall."
	for i in 9:
		var p := _ghost.position + _ghost.basis * Vector3((i % 3 - 1) * 1.25, 0, (i / 3 - 1) * 1.25)
		if terrain.pond_distance(p.x, p.z) < Terrain.POND_RADIUS + 1.75 or terrain.in_river(p.x, p.z, 1.95):
			return "That's too close to the water."
	for h in scenery.near(_ghost.position.x, _ghost.position.z):
		if (h.alive or h.kind == "tree") and _ghost.covers(h.position, 0.3 if h.kind == "tree" else h.reach - 1.0):
			return _blocker(h)
	for o in obstacles:
		if _ghost.covers(o.position, 0.6):
			return _in_the_way(o)
	var boards := _square(_ghost.position, _ghost.rotation.y)
	boards["half"] += Vector2.ONE * THICK
	for s in structures:
		if s.slot() in ["free", "furniture"] and floor_under(s.position) == null and _overlap(_box(s), boards).length() > 0.01:
			return "Something is in the way."
	return ""


## Onto the nearest free side of a floor.
func _aim_edge(aim: Vector3) -> String:
	var best := CLICKS
	var found := false
	for f in _of("floor"):
		if _flat(f.position, aim) > REACH:
			continue
		for i in 4:
			var spot := f.position + f.basis * SIDES[i] * Structure.CELL / 2.0
			var d := _flat(spot, aim)
			if d < best and _at("edge", spot) == null:
				best = d
				found = true
				_ghost.position = spot
				_ghost.rotation.y = f.rotation.y + i * PI / 2.0 + _quarters * PI
	if found:
		var log_wall := _wall_box(_ghost)
		for s in _of("furniture"):
			if _flat(s.position, _ghost.position) < 3.0 and floor_under(s.position) and _overlap(_box(s), log_wall) != Vector2.ZERO:
				return "Move the furniture first."
		if _ghost.kind == "door":
			for s: Structure in _of("free") + _of("furniture"):
				if floor_under(s.position) == null and _overlap(_box(s), _swing(_ghost)).length() > 0.01:
					return "The door needs room to open."
		return ""
	_put_ghost(aim, 1.2)
	return "Build a wooden floor first. Walls go on its sides."


## Over the nearest square of floor without a roof. `ground` is where the pointer is on the ground, however far away.
## Pointing at a sloped roof that's already there instead picks the end of it that R changes.
func _aim_roof(aim: Vector3, ground: Vector3) -> String:
	var free := _of("floor").filter(func(f: Structure) -> bool: return _at("roof", f.position) == null and _holds_roof(f))
	var roofs := structures.filter(func(s: Structure) -> bool: return s.kind == "roof_slope" and _flat(s.position, player.position) < REACH + CLICKS)
	var base: Structure = null
	var there: Structure = null
	var spot := aim
	var under := free.filter(func(f: Structure) -> bool: return f.covers(aim))
	if not under.is_empty():
		base = under[0]
	else:
		# Pointing up at the roof, or at a gap in it: on the ground that is somewhere behind the house.
		for high: float in [Structure.WALL + Structure.RISE, Structure.WALL + Structure.RISE / 2.0, Structure.WALL]:
			var up := ground + sight * high
			var gap := free.filter(func(f: Structure) -> bool: return f.covers(up) and _flat(f.position, player.position) < REACH + CLICKS)
			var on := roofs.filter(func(r: Structure) -> bool: return r.covers(up))
			if not gap.is_empty():
				base = gap[0]
			elif _ghost.kind == "roof_slope" and not on.is_empty():
				there = on[0]
				spot = up
			if base or there:
				break
	if base == null and there == null and _ghost.kind == "roof_slope":
		var on := roofs.filter(func(r: Structure) -> bool: return r.covers(aim))
		there = on[0] if not on.is_empty() else null
	if base == null and there == null:
		var best := CLICKS
		for f: Structure in free:
			var d := _flat(f.position, aim)
			if d < best:
				best = d
				base = f
	if there:
		return _aim_end(there, spot)
	if base == null:
		_put_ghost(aim, 1.2)
		if _ghost.kind == "roof_slope":
			_ghost.reshape(Structure.LONE_ROOF)
		return "A roof needs a floor with a wall."
	_ghost.position = base.position
	_ghost.rotation.y = base.rotation.y
	if _ghost.kind == "roof_slope":
		_ghost.ends = _inherited(_ghost.position, _ghost.basis)
		_ghost.reshape(roof_shape(_ghost.position, _ghost.basis, _ghost.ends))
	return ""


## Shows which end of a roof R would change: the outside one nearest the pointer.
func _aim_end(roof: Structure, spot: Vector3) -> String:
	_edit = roof
	_edit_side = -1
	var on := roof.inside(spot)
	var closest := -INF
	for s in 4:
		if _roof_at(roof.position + roof.basis.orthonormalized() * SIDES[s] * Structure.CELL) == null:
			var near := on.dot(Vector2(SIDES[s].x, SIDES[s].z))
			if near > closest:
				closest = near
				_edit_side = s
	_ghost.position = roof.position + Vector3(0, 0.05, 0)
	_ghost.rotation.y = roof.rotation.y
	_ghost.reshape(roof.roof)
	if _edit_side < 0:
		return "This square is in the middle of the roof."
	return "%s makes this end pointed or sloped." % ("Turn" if TouchControls.on else "R")


## Changes an end of the house between a triangle of logs and a slope, all the way across it.
func switch_end(roof: Structure, side: int) -> void:
	var turn := roof.basis.orthonormalized()
	var out := turn * SIDES[side]
	var on := not roof.ends & (1 << side)
	var across: Array[Structure] = [roof]
	for way: float in [-1.0, 1.0]:
		var at := roof.position
		for i in 40:
			at += turn * SIDES[(side + 1) % 4] * way * Structure.CELL
			var next := _roof_at(at)
			if next == null or _roof_at(at + out * Structure.CELL) != null:
				break
			across.append(next)
	for r in across:
		var bit := 1 << _side_toward(r.basis, out)
		r.ends = r.ends | bit if on else r.ends & ~bit
	_shape_roofs()


## Which of SIDES, for a piece turned like this, looks the way `out` does.
func _side_toward(turned: Basis, out: Vector3) -> int:
	var own := turned.orthonormalized().inverse() * out
	var best := 0
	for s in 4:
		if SIDES[s].dot(own) > SIDES[best].dot(own):
			best = s
	return best


func _roof_at(spot: Vector3) -> Structure:
	for s in structures:
		if s.kind == "roof_slope" and _flat(s.position, spot) < 0.4 and absf(s.position.y - spot.y) < 0.6:
			return s
	return null


## A new square carries on the pointed ends of the roof it joins.
func _inherited(at: Vector3, turned: Basis) -> int:
	var turn := turned.orthonormalized()
	var out := 0
	for s in 4:
		var way := turn * SIDES[s]
		if _roof_at(at + way * Structure.CELL):
			continue
		var along := turn * SIDES[(s + 1) % 4]
		for from: Vector3 in [along, -along, -way]:
			var next := _roof_at(at + from * Structure.CELL)
			if next and next.ends & (1 << _side_toward(next.basis, way)):
				out |= 1 << s
	return out


## The shape of a sloped roof here: how high it is at nine points, and what is round it (see Roofs).
func roof_shape(at: Vector3, turned: Basis, ends: int) -> Dictionary:
	var turn := turned.orthonormalized()
	var block := {Vector2i.ZERO: ends}  # the squares here and round here with a sloped roof, and their pointed ends
	var around := 0
	var flat := 0
	for i in Roofs.AROUND.size():
		var cell := Roofs.AROUND[i]
		var spot := at + turn * Vector3(cell.x, 0, cell.y) * Structure.CELL
		var next := _roof_at(spot)
		if next:
			around |= 1 << i
			var theirs := 0
			for s in 4:
				if next.ends & (1 << s):
					theirs |= 1 << _side_toward(turn, next.basis.orthonormalized() * SIDES[s])
			block[cell] = theirs
		elif i < 4:
			var lid := _at("roof", spot)
			if lid and lid.kind == "roof_flat":
				flat |= 1 << i
	# The outer edges the roof climbs from, measured in squares from the middle of this one. Pointed ends aren't any.
	var edges: Array[Rect2] = []
	for cell: Vector2i in block:
		for s in 4:
			var way := Roofs.AROUND[s]
			var next: Vector2i = cell + way
			if block.has(next) or maxi(absi(next.x), absi(next.y)) > 1 or block[cell] & (1 << s):
				continue
			var middle := Vector2(cell) + Vector2(way) * 0.5
			var half := Vector2(absi(way.y), absi(way.x)) * 0.5
			edges.append(Rect2(middle - half, half * 2.0))
	var high: Array = []
	for j in 3:
		for i in 3:
			var p := Vector2(i - 1, j - 1) * 0.5
			var far := 1.0
			for edge in edges:
				var gap := (p - p.clamp(edge.position, edge.end)).abs()
				far = minf(far, maxf(gap.x, gap.y))
			high.append(far)
	var open := ~around & 15
	return {"high": high, "around": around, "gable": ends & open & ~flat, "flat": flat}


## Every sloped roof takes the shape that fits the others, and sits on the walls of its own floor.
func _shape_roofs() -> void:
	_reshaping = false
	var roofs := structures.filter(func(s: Structure) -> bool: return s.kind == "roof_slope")
	for r: Structure in roofs:
		for f in structures:
			if f.kind == "floor" and _flat(f.position, r.position) < 0.4:
				r.position.y = f.position.y  # one built higher up, before they shaped themselves, comes down
				r.rotation.y = f.rotation.y
				break
	for r: Structure in roofs:
		r.reshape(roof_shape(r.position, r.basis, r.ends))
	for s in structures:
		if s.kind == "stove":
			_reach_roof(s)


## Takes the chimney of a stove up through the roof over it, if there is one.
func _reach_roof(stove: Structure) -> void:
	var lids := _of("roof").filter(func(r: Structure) -> bool: return _flat(r.position, stove.position) < Structure.CELL * 1.6)
	var high: Array[float] = []
	var over: Structure = null
	for corner: Vector2 in [Vector2.ZERO] + Flue.CORNERS:
		var p := stove.position + Basis(Vector3.UP, stove.rotation.y) * Vector3(Flue.BASE.x + corner.x, 0, Flue.BASE.z + corner.y)
		var on := lids.filter(func(r: Structure) -> bool: return r.covers(p))
		if on.is_empty():
			if over == null:
				break
			high.append(high[0])  # past the edge of the roof
			continue
		if over == null:
			over = on[0]
		high.append(on[0].position.y + Structure.WALL + (0.10 if on[0].kind == "roof_slope" else 0.12) + on[0].roof_height(p) - stove.position.y)
	stove.reach(over, high)


func _shape_later() -> void:
	if not _reshaping:
		_reshaping = true
		_shape_roofs.call_deferred()


func _holds_roof(f: Structure) -> bool:
	for side in SIDES:
		if _at("edge", f.position + f.basis * side * Structure.CELL / 2.0) or _at("roof", f.position + f.basis * side * Structure.CELL):
			return true
	return false


## Beds and chests: anywhere on the floors of a house, right up against walls and other furniture and across
## the joins between floors, or anywhere flat outside.
func _aim_furniture(aim: Vector3) -> String:
	var home := floor_under(aim)
	if home == null:
		return _aim_free(aim)
	_ghost.position = Vector3(aim.x, home.position.y, aim.z)
	_ghost.rotation.y = home.rotation.y + _twist
	var solids := _solids(home)
	_slide_out(solids)
	var mine := _box(_ghost)
	for solid in solids:
		if _overlap(mine, solid).length() > 0.01:
			return "There isn't enough room here."
	if floor_under(_ghost.position) == null:
		return "There isn't enough room here."
	return "You're standing in the way." if _on_player() else ""


## On the near side of the wall pointed at, at the height of her eyes. Beside the opening of a window or door.
func _aim_wall(aim: Vector3) -> String:
	var best := CLICKS
	var host: Structure = null
	for w in _of("edge"):
		if _flat(w.position, player.position) > REACH:
			continue
		var at := w.inside(aim)
		var x := clampf(at.x, -0.98, 0.98) if w.kind == "wall" else 0.95 * (1.0 if at.x >= 0.0 else -1.0)
		var d := Vector2(at.x - x, at.y).length()
		if d < best:
			best = d
			host = w
			var side := 1.0 if w.inside(player.position).y >= 0.0 else -1.0
			_ghost.position = w.position + w.basis.orthonormalized() * Vector3(x, Candle.HIGH, side * (THICK - 0.008))
			_ghost.rotation.y = w.rotation.y + (0.0 if side > 0.0 else PI)
	if host == null:
		_put_ghost(aim, 1.0)
		_ghost.position.y += Candle.HIGH
		return "A candle goes on the wall of a house."
	for s in _of("wall"):
		if s.position.distance_to(_ghost.position) < 0.4:
			return "There's a candle here already."
	return ""


## The wall something hangs on, or null.
func hung_on(s: Structure) -> Structure:
	for w in _of("edge"):
		var at := w.inside(s.position).abs()
		if at.x < Structure.CELL / 2.0 and at.y < THICK + 0.1:
			return w
	return null


## Flat on the boards of a house, out from under the walls. Furniture can stand on it.
func _aim_rug(aim: Vector3) -> String:
	var home := floor_under(aim)
	if home == null:
		_put_ghost(aim, 0.0)
		return "A carpet goes on a wooden floor."
	var solids := _solids(home).filter(func(solid: Dictionary) -> bool: return solid.has("wall") or solid.has("edge"))
	# If it doesn't fit the way it's turned, it may fit the other way round.
	if not _lay_rug(aim, home, _twist, solids) and not _lay_rug(aim, home, _twist + PI / 2.0, solids):
		return "There isn't enough room here."
	var mine := _box(_ghost)
	for s in _of("rug"):
		if _overlap(mine, _box(s)) != Vector2.ZERO:
			return "There's a carpet here already."
	return ""


## Slides the carpet out from under the walls. True if it lies on the boards. Its fringe may touch a wall.
func _lay_rug(aim: Vector3, home: Structure, turned: float, solids: Array[Dictionary]) -> bool:
	_ghost.position = Vector3(aim.x, home.position.y, aim.z)
	_ghost.rotation.y = home.rotation.y + turned
	for i in 12:
		var clear := true
		for solid in solids:
			var push := _overlap(_rug_box(), solid, true)
			if push != Vector2.ZERO:
				_ghost.position += Vector3(push.x, 0, push.y)
				clear = false
		if clear:
			break
	return floor_under(_ghost.position) != null and not solids.any(func(solid: Dictionary) -> bool: return _overlap(_rug_box(), solid).length() > 0.01)


func _rug_box() -> Dictionary:
	var box := _box(_ghost)
	box["half"] -= Vector2(0.05, 0.03)
	return box


## Everything furniture can't go through around a square of floor: walls, the edge of the house and
## other furniture. Each is a box seen from above: middle, half its size, and which way it's turned.
func _solids(home: Structure) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var floors: Array[Structure] = []
	for s in structures:
		var away := _flat(s.position, home.position)
		if away > Structure.CELL * 2.2:
			continue
		match s.slot():
			"floor":
				if away < Structure.CELL * 1.5:
					floors.append(s)
			"edge":
				out.append(_wall_box(s))
			"furniture":
				out.append(_box(s))
	# Squares with no floor.
	var empty: Array[Vector3] = []
	for f in floors:
		for x in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				var spot: Vector3 = f.position + f.basis.orthonormalized() * Vector3(x, 0, z) * Structure.CELL
				if _at("floor", spot) == null and not empty.any(func(e: Vector3) -> bool: return _flat(e, spot) < 0.4):
					empty.append(spot)
					out.append(_square(spot, home.rotation.y))
	return out


func _box(s: Structure) -> Dictionary:
	return {"at": Vector2(s.position.x, s.position.z), "half": Structure.KINDS[s.kind]["half"], "turn": s.rotation.y}


## Walls reach a little past the corner, where their logs cross.
func _wall_box(s: Structure) -> Dictionary:
	return {"at": Vector2(s.position.x, s.position.z), "half": Vector2(Structure.CELL / 2.0 + 0.14, THICK), "turn": s.rotation.y, "wall": true}


func _square(at: Vector3, turned: float) -> Dictionary:
	return {"at": Vector2(at.x, at.z), "half": Vector2.ONE * Structure.CELL / 2.0, "turn": turned, "edge": true}


## Is the middle of the preview straight across from one of this box's sides?
func _faces(box: Dictionary) -> bool:
	var d: Vector2 = (Vector2(_ghost.position.x, _ghost.position.z) - box["at"]).rotated(box["turn"]).abs()
	return d.x <= box["half"].x or d.y <= box["half"].y


## The shortest way to move box `a` so it no longer overlaps box `b`, or zero if it doesn't.
## With `straight`, something beside a wall comes straight out from it, never sideways along it.
func _overlap(a: Dictionary, b: Dictionary, straight := false) -> Vector2:
	var best := INF
	var push := Vector2.ZERO
	var apart: Vector2 = a["at"] - b["at"]
	for turned: float in [a["turn"], b["turn"]]:
		for axis: Vector2 in [Vector2.RIGHT.rotated(-turned), Vector2.DOWN.rotated(-turned)]:
			var deep: float = _reach(a, axis) + _reach(b, axis) - absf(apart.dot(axis))
			if deep < 0.002:
				return Vector2.ZERO
			if deep < best - 0.0001:
				best = deep
				push = axis * (deep if apart.dot(axis) >= 0.0 else -deep)
	if straight and b.has("wall") and absf(apart.rotated(b["turn"]).x) <= Structure.CELL / 2.0:
		var out := Vector2.DOWN.rotated(-b["turn"])
		var deep: float = _reach(a, out) + _reach(b, out) - absf(apart.dot(out))
		push = out * (deep if apart.dot(out) >= 0.0 else -deep)
	return push


## How far a box stretches from its middle along a direction.
func _reach(box: Dictionary, axis: Vector2) -> float:
	var x := Vector2.RIGHT.rotated(-box["turn"])
	var y := Vector2.DOWN.rotated(-box["turn"])
	return box["half"].x * absf(x.dot(axis)) + box["half"].y * absf(y.dot(axis))


func _blocker(h: Harvestable) -> String:
	if h.kind == "tree":
		return "Chop that tree down first." if h.alive else "Remove that stump first."
	return "Mine that boulder first."


func _in_the_way(o: Node3D) -> String:
	return "Remove that bush first." if o is BerryBush else "Dig up that soil first." if o is Soil else "Something is in the way."


func _bad_place(at: Vector3) -> String:
	if Vector2(at.x, at.z).distance_to(Trader.SPOT) < Trader.ROOM + 1.5:
		return "The trader needs this spot."
	if Pier.on(at.x, at.z, 2.0):
		return "Leave the way to the pier free."
	if Vector2(at.x, at.z).length() > Player.LIMIT - 2.0:
		return "That's too far into the woods."
	if Vector2(at.x, at.z).distance_to(Scenery.DEN) < 23.0:
		return "That's too close to the bear's cave."
	return ""


func _check(s: Structure) -> String:
	var at := s.position
	var r := s.footprint
	var place := _bad_place(at)
	if place != "":
		return place
	var low := at.y
	var high := at.y
	var half: Vector2 = Structure.KINDS[s.kind]["half"]
	for i in 9:
		var p := at + Basis(Vector3.UP, s.rotation.y) * Vector3((i % 3 - 1) * half.x, 0, (i / 3 - 1) * half.y)
		var h := terrain.height(p.x, p.z)
		low = minf(low, h)
		high = maxf(high, h)
	for p: Vector3 in ([at] if s.kind == "scarecrow" else [at, s.front()]):
		var room := r if p == at else 0.4
		if terrain.pond_distance(p.x, p.z) < Terrain.POND_RADIUS + room or terrain.in_river(p.x, p.z, room):
			return "That's too close to the water."
		for h in scenery.near(p.x, p.z):
			# Broken boulders leave clear ground; stumps are still in the way.
			if (h.alive or h.kind == "tree") and _flat(h.position, p) < room + (0.4 if h.kind == "tree" else h.reach - 0.9):
				return _blocker(h)
		for o in obstacles:
			# A scarecrow can stand right beside the vegetables.
			if _flat(o.position, p) < room + (0.8 if not o is Soil else 0.25 if s.kind == "scarecrow" else 0.6):
				return _in_the_way(o)
	if high - low > 0.9 and maxf(high - at.y, at.y - low) > (0.65 if _nearest_side(at) < INF else 0.5):  # no corner may float or sink that much; a house makes a bank round itself
		return "The ground is too steep here."
	var mine := _box(s)
	var out := s.front()
	var step := {"at": Vector2(out.x, out.z), "half": Vector2.ONE * 0.27, "turn": s.rotation.y}
	for solid in _yard(at):
		if _overlap(mine, solid).length() > 0.01:
			return "The door needs room to open." if solid.has("door") else "Something is in the way."
		if s.is_spawn() and _overlap(step, solid) != Vector2.ZERO:
			return "Leave room to get out of it. R turns it."
	return ""


## Builds the previewed structure. Returns null if it doesn't fit.
func place() -> Structure:
	if _ghost == null or problem != "":
		return null
	var s := _add(_ghost.kind, _ghost.position, _ghost.rotation.y)
	if s.kind == "roof_slope":
		s.ends = _ghost.ends
	s.scale = Vector3(1.0, 0.1, 1.0)
	s.create_tween().tween_property(s, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return s


func _add(kind: String, at: Vector3, turned: float) -> Structure:
	var s := Structure.create(kind)
	s.position = at
	s.rotation.y = turned
	add_child(s)
	structures.append(s)
	_opened_count = -1
	if kind == "floor":
		_level(s, true)
	scenery.settle(at, s)
	if s.slot() in ["floor", "roof"] or kind == "stove":
		_shape_later()
	return s


## Levels the ground for a floor, or lets it go back to how it was.
func _level(s: Structure, on: bool) -> void:
	level_ground(s.position, func() -> void:
		if on:
			terrain.add_pad(s, s.position, s.rotation.y)
		else:
			terrain.remove_pad(s))


## Runs something that reshapes the ground around a spot. Whatever stands nearby moves with it.
func level_ground(at: Vector3, change: Callable) -> void:
	var moving: Array[Node3D] = []
	moving.append_array(scenery.near(at.x, at.z, 2))
	moving.append_array(obstacles.filter(func(o: Node3D) -> bool: return not o is Soil))  # soil keeps its level
	moving.append_array(scenery.pickups)
	for other in structures:
		if other.slot() in ["free", "furniture"] and floor_under(other.position) == null:
			moving.append(other)
	var before := {}
	for n in moving:
		if _flat(n.position, at) < Terrain.PAD_REACH:
			before[n] = terrain.height(n.position.x, n.position.z)
	change.call()
	for n: Node3D in before:
		n.position.y += terrain.height(n.position.x, n.position.z) - before[n]
	if _flat(player.position, at) < Terrain.PAD_REACH:
		player.position.y = maxf(player.position.y, terrain.height(player.position.x, player.position.z) + 0.05)


## Puts back something built in a saved game.
func restore(kind: String, at: Vector3, turned: float, extra: Dictionary) -> void:
	if kind in ["tent", "scarecrow"]:
		at.y = terrain.height(at.x, at.z)
	var s := _add(kind, at, turned)
	s.ends = extra.get("ends", 0)
	if extra.get("open", false) and kind == "door":
		s.swing_door(true)
	if s.pot:
		s.pot.restore(extra.get("pot", {}))
		s.fuel = extra.get("fuel", 0.0)
	s.turning = extra.get("turning", 0.0)
	s.crumbs = extra.get("crumbs", 0)
	var kept: Array = extra.get("items", [])
	for i in mini(kept.size(), s.items.size()):
		if Items.INFO.has(kept[i].get("id", "")):
			s.items[i] = SaveGame._spare(kept[i])


## Why this can't be packed up right now, or "".
func stuck(s: Structure) -> String:
	if not s.is_empty():
		return "Empty the %s first." % Items.title(s.kind).to_lower().trim_prefix("storage ") if Structure.STORES.has(s.kind) else "Take out what's in it first."
	if s.slot() == "edge" and _of("wall").any(func(c: Structure) -> bool: return hung_on(c) == s):
		return "Take down the candle first."
	if s.kind == "floor":
		for other in structures:
			if other == s or other.slot() in ["floor", "free", "wall"]:
				continue
			if other.slot() == "edge":
				# A wall shared with the next floor can stay standing on that one.
				var shared := _of("floor").any(func(f: Structure) -> bool: return f != s and f.covers(other.position, 0.1))
				if not s.covers(other.position, 0.1) or shared:
					continue
			elif other.slot() in ["furniture", "rug"]:
				# It may stand across two squares of floor.
				if floor_under(other.position) == null or _overlap(_box(other), _square(s.position, s.rotation.y)) == Vector2.ZERO:
					continue
			elif not s.covers(other.position, -0.05):
				continue
			return "Take down what's standing on it first."
	return ""


func pack_up(s: Structure) -> void:
	structures.erase(s)
	_opened_count = -1
	if _opened_for == s:
		_opened_for = null
	if s.kind == "floor":
		_level(s, false)
		scenery.settle(s.position)
	s.remove_from_group("structures")
	s.queue_free()
	if s.slot() in ["floor", "roof"]:
		_shape_later()


## The structure close enough to pack up, or null. Prefers what the camper is facing; roofs and floors
## come last, because you're nearly always near those indoors.
func nearest(here: Vector3) -> Structure:
	var ahead := here + Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y)) * 0.8
	var best: Structure = null
	var closest := INF
	for s in structures:
		var d := INF
		match s.slot():
			"free":
				d = _flat(s.position, here) - s.footprint
				if d > 0.9:
					continue
			"furniture":
				d = _flat(s.position, ahead) - s.footprint
				if d > 0.6:
					continue
			"edge":
				var at := s.inside(ahead)
				d = Vector2(maxf(absf(at.x) - Structure.CELL / 2.0, 0.0), at.y).length()
				if d > 0.9:
					continue
			"wall":
				d = _flat(s.position, ahead) - 0.75
				if d > 0.15:
					continue
			"rug":
				var on := s.inside(ahead).abs()
				var half: Vector2 = Structure.KINDS[s.kind]["half"]
				if on.x > half.x or on.y > half.y or absf(s.position.y - here.y) > 1.2:
					continue
				d = 1.5
			"roof", "floor":
				if not s.covers(ahead):
					continue
				d = 2.0 if s.slot() == "roof" else 3.0
		if d < closest:
			closest = d
			best = s
	return best


## The nearest door or chest within reach, or null.
func usable(here: Vector3) -> Structure:
	var best: Structure = null
	var closest := 1.7
	for s in structures:
		if s.kind == "door" or Structure.STORES.has(s.kind) or s.kind in Structure.STATIONS:
			var d := _flat(s.position, here)
			if d < closest:
				closest = d
				best = s
	return best


func floor_under(at: Vector3, extra := 0.02) -> Structure:
	for s in structures:
		if s.kind == "floor" and s.covers(at, extra):
			return s
	return null


## Height of the floor built here, or -INF where there is none.
func floor_height(x: float, z: float, extra := 0.02) -> float:
	var f := floor_under(Vector3(x, 0, z), extra)
	return f.position.y if f else Pier.TOP if Pier.on(x, z, extra) else -INF


## True under a roof, on a floor: the bear can't get you there.
func indoors(at: Vector3) -> bool:
	var f := floor_under(at)
	return f != null and _at("roof", f.position) != null


## All the floors joined to this one: the house the camper is standing in.
func _house_of(start: Structure) -> Array[Structure]:
	var found: Array[Structure] = [start]
	var left := _of("floor")
	left.erase(start)
	var i := 0
	while i < found.size():
		for f in left.duplicate():
			if _flat(f.position, found[i].position) < Structure.CELL * 1.1:
				found.append(f)
				left.erase(f)
		i += 1
	return found


## Works out which roofs and walls are between the camera and the inside of the camper's house.
func _open_up(home: Structure, toward: Vector2) -> void:
	_opened.clear()
	if home == null:
		return
	var house := _house_of(home)
	var inside_house := func(p: Vector3) -> bool: return house.any(func(f: Structure) -> bool: return f.covers(p, 0.0))
	for s in structures:
		if s.slot() == "roof" and inside_house.call(s.position):
			_opened[s] = true
		elif s.slot() == "edge":
			# In the way if there's a room on the far side of it.
			var across := Vector2(s.basis.z.x, s.basis.z.z).normalized()
			var facing := across.dot(toward)
			if absf(facing) > 0.3 and inside_house.call(s.position - Vector3(across.x, 0, across.y) * signf(facing) * 0.6):
				_opened[s] = true
	for s in _of("wall"):
		if _opened.has(hung_on(s)):
			_opened[s] = true


## Opens up the house the camper is in, and fades any other piece that hides them from the camera.
func clear_view(camper: Vector3, yaw: float) -> void:
	var toward := Vector2(sin(yaw), cos(yaw))
	var home := floor_under(camper)
	# Only worked out again when something has changed.
	if home != _opened_for or structures.size() != _opened_count or absf(angle_difference(yaw, _opened_yaw)) > 0.08:
		_opened_for = home
		_opened_count = structures.size()
		_opened_yaw = yaw
		_open_up(home, toward)
	for s in structures:
		var slot := s.slot()
		if slot == "wall":
			s.hide_away(_opened.has(s))
		if slot != "edge" and slot != "roof":
			continue
		s.hide_away(_opened.has(s))
		if s.hidden:
			continue
		var from := Vector2(s.position.x - camper.x, s.position.z - camper.z)
		var along := from.dot(toward)
		var beside := absf(from.cross(toward))
		if slot == "roof":
			s.fade(along > -1.0 and along < 6.5 and beside < 2.4)
		else:
			s.fade(along > 0.15 and along < 4.2 and beside < 2.0)


## The newest tent or bed still standing, or null.
func spawn_point() -> Structure:
	for i in range(structures.size() - 1, -1, -1):
		if structures[i].is_spawn():
			return structures[i]
	return null


## The tent or bed close enough to climb into, or null.
func bed_near(here: Vector3) -> Structure:
	for s in structures:
		if s.is_spawn() and _flat(s.position, here) < (2.5 if s.kind == "tent" else 1.9) and absf(s.position.y - here.y) < 1.2:
			return s
	return null


## A clear spot to stand beside a tent or bed.
func wake_spot(s: Structure) -> Vector3:
	var home := floor_under(s.position)
	if home:
		var half: Vector2 = Structure.KINDS[s.kind]["half"]
		var solids := _solids(home)
		for step: Vector2 in [Vector2(half.x + 0.4, 0), Vector2(-half.x - 0.4, 0), Vector2(0, half.y + 0.4), Vector2(half.x + 0.4, 0.6), Vector2(-half.x - 0.4, 0.6)]:
			var p := s.position + s.basis.orthonormalized() * Vector3(step.x, 0, step.y)
			if floor_under(p) == null:
				continue
			var me := {"at": Vector2(p.x, p.z), "half": Vector2(0.27, 0.27), "turn": s.rotation.y}
			if not solids.any(func(solid: Dictionary) -> bool: return _overlap(me, solid) != Vector2.ZERO):
				return p + Vector3(0, 0.05, 0)
	var at := s.front()
	return Vector3(at.x, maxf(terrain.height(at.x, at.z), floor_height(at.x, at.z)) + 0.2, at.z)
