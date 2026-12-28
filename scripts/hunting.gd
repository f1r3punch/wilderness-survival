class_name Hunting
extends Node3D
## The rabbits, turkeys, deer, wolves, the bear, the alligators and the crow, and hitting them with a spear or an arrow.

const HOW_MANY := 18  # the first 10 live around camp, the rest in the far woods
const HOW_MANY_DEER := 14
const STAB_REACH := 2.4
const THROW_RANGE := 13.0
const SPEAR_SPEED := 18.0
const SHOT_RANGE := 21.0
const ARROW_SPEED := 30.0
const ARROW_STAYS := 6.0  # seconds a missed arrow sticks out of the ground

const HOW_MANY_FLOCKS := 6  # of three turkeys each
const PACKS: Array[int] = [2, 3, 3]  # how many wolves in each pack
const WILD_FROM := 40.0  # wolves never come closer to the campfire than this
const HOME_RANGE := 26.0  # nor this close to anything that has been built

const GUARDS := 2  # wolves living beside each iron mine out in the wilds

const GATORS := 3  # in the lake of every land but the first, where the pond is too small for them

const STEPS_HEARD := 13.0  # metres

signal spear_broke(item: String)
signal wolves_warned
signal wolves_spooked
signal wolf_bit(by: Wolf)
signal gator_warned
signal gator_bit(by: Gator)
signal gator_beaten
signal landed(at: Vector3)
signal caught(at: Vector3)
signal noise(name: String, at: Vector3, volume: float, reach: float)
signal stepped(name: String, at: Vector3, volume: float)  # an animal putting a foot down near the camper

var terrain: Terrain
var scenery: Scenery
var player: Player
var builder: Builder
var campfire: Campfire
var bunnies: Array[Bunny] = []
var deer: Array[Deer] = []
var bear := Bear.new()
var turkeys: Array[Turkey] = []
var wolves: Array[Wolf] = []
var packs: Array[WolfPack] = []
var crow := Crow.new()
var gators: Array[Gator] = []
var frozen: Callable  # is the lake under ice; set by the game
var farm: Farm
var torches: Callable  # where every burning torch is; set by the game
var truce := false  # the bear and the wolves leave people alone while they have collapsed or are in the menu
var _shots: Array[Dictionary] = []  # in the air: {"kind", "node", "from", "to", "flown"}


func _ready() -> void:
	Pickup.prepare()
	for i in HOW_MANY if Land.number == 0 else 26:
		var far := i >= 10
		var spot := random_spot(33.0, Land.far(74.0)) if far else random_spot()
		if spot == Vector3.INF:
			continue
		var b := Bunny.new()
		b.far = far
		b.hunting = self
		b.position = spot
		add_child(b)
		bunnies.append(b)
	for i in HOW_MANY_DEER if Land.number == 0 else 22:
		# Half of them live in the meadows, the rest anywhere in the outer woods.
		var spot := Vector3.INF
		if i % 2 == 0:
			var field: Vector2 = Scenery.MEADOW if i < 6 else Scenery.FAR_MEADOWS[(i / 2) % Scenery.FAR_MEADOWS.size()]
			spot = ground(field.x + (i % 6 - 2) * 1.8, field.y + (i % 3) * 2.0 - 2.0)
		else:
			spot = random_spot(22.0, Land.far(72.0))
		if spot == Vector3.INF:
			continue
		var one := Deer.new()
		one.hunting = self
		one.stag = i % 3 == 0
		one.home = Vector2(spot.x, spot.z)
		one.position = spot
		add_child(one)
		deer.append(one)
	bear.hunting = self
	add_child(bear)
	for i in HOW_MANY_FLOCKS if Land.number == 0 else 9:
		# Two flocks within a short walk, the others further out.
		var spot := random_spot(13.0, 26.0) if i < 2 else random_spot(28.0, Land.far(70.0))
		if spot == Vector3.INF:
			continue
		for k in 3:
			var t := Turkey.new()
			t.hunting = self
			t.tom = k == 0
			t.home = Vector2(spot.x, spot.z)
			var at := Vector2(spot.x, spot.z) + Vector2.from_angle(k * 2.1) * 1.1
			t.position = ground(at.x, at.y) if can_stand(at.x, at.y) else spot
			add_child(t)
			turkeys.append(t)
	crow.hunting = self
	add_child(crow)
	if Land.number != 0:
		for i in GATORS:
			var g := Gator.new()
			g.hunting = self
			gators.append(g)
			add_child(g)
	var mines := Scenery.MINES
	for i in PACKS.size() + mines.size():
		var many := PACKS[i] if i < PACKS.size() else GUARDS
		var pack := WolfPack.new()
		pack.hunting = self
		if i >= PACKS.size():
			pack.post = mines[i - PACKS.size()]
		packs.append(pack)
		for k in many:
			var w := Wolf.new()
			w.hunting = self
			w.pack = pack
			add_child(w)
			pack.wolves.append(w)
			wolves.append(w)
		pack.move_out()


## Out in the wilderness, away from the camp, the trader and everything that's been built?
func is_wild(p: Vector2, extra := 0.0) -> bool:
	if p.length() < WILD_FROM + extra or p.distance_to(Trader.SPOT) < 17.0 + extra:
		return false
	var far := (HOME_RANGE + extra) * (HOME_RANGE + extra)
	for s in builder.structures:
		if Vector2(s.position.x - p.x, s.position.z - p.y).length_squared() < far:
			return false
	return true


## Is there a burning torch close to this spot, in the ground or in the camper's hand?
func torchlit(p: Vector2) -> bool:
	return torches.is_valid() and torches.call().any(func(at: Vector3) -> bool: return Vector2(at.x, at.z).distance_to(p) < Torch.SCARES)


## Is the bear or a wolf after the player right now?
func chased() -> bool:
	if bear.alive and bear.state in [Bear.State.WARN, Bear.State.CHASE, Bear.State.BITE]:
		return true
	if gators.any(func(g: Gator) -> bool: return g.alive and g.state in [Gator.State.WARN, Gator.State.LUNGE, Gator.State.BITE]):
		return true
	return packs.any(func(p: WolfPack) -> bool: return p.wolves.any(func(w: Wolf) -> bool:
		return w.alive and w.state in [Wolf.State.WARN, Wolf.State.CHASE, Wolf.State.BITE]))


## Whether anything is after the player right now.
func danger() -> bool:
	return bear.state in [Bear.State.WARN, Bear.State.CHASE, Bear.State.BITE] or packs.any(func(p: WolfPack) -> bool: return p.hunting_you) \
			or gators.any(func(g: Gator) -> bool: return g.alive and g.state in [Gator.State.LUNGE, Gator.State.BITE])


## After the player collapses, everything that was chasing goes home.
func forget() -> void:
	bear.forget()
	for pack in packs:
		pack.give_up(30.0)
	for g in gators:
		g.forget()


func animals() -> Array[Animal]:
	var all: Array[Animal] = []
	all.append_array(bunnies)
	all.append_array(deer)
	all.append(bear)
	all.append_array(turkeys)
	all.append_array(wolves)
	all.append(crow)
	all.append_array(gators)
	return all


## An animal's soft footfall. Far ones are left out, so a busy forest doesn't use up all the voices.
func step(name_: String, at: Vector3, volume: float) -> void:
	if at.distance_to(player.position) < STEPS_HEARD:
		stepped.emit(name_, at, volume)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.height(x, z), z)


## `wades`: rivers are no obstacle to it.
func can_stand(x: float, z: float, room := 0.3, wades := false) -> bool:
	var p := Vector2(x, z)
	if p.length() > Player.LIMIT - 2.0 or p.distance_to(Vector2(campfire.position.x, campfire.position.z)) < 1.8:
		return false
	if terrain.pond_distance(x, z) < Terrain.POND_RADIUS + 0.5 or (not wades and terrain.in_river(x, z, 0.3)):
		return false
	if p.distance_to(Terrain.FALLS) < 6.0:
		return false  # keep off the cliff
	if p.distance_to(Scenery.DEN) < 3.4 + room or p.distance_to(Trader.SPOT) < 3.6 + room:
		return false
	return not _blocked(p, room)


func _blocked(p: Vector2, room: float) -> bool:
	for h in scenery.near(p.x, p.y):
		if h.alive and p.distance_to(Vector2(h.position.x, h.position.z)) < room + (0.35 if h.kind == "tree" else h.reach - 0.95):
			return true
	if room >= 0.4:  # the big ones go round bushes; rabbits hide in them
		for b in farm.bushes:
			if p.distance_to(Vector2(b.position.x, b.position.z)) < room + 0.6:
				return true
	for s in builder.structures:
		if p.distance_to(Vector2(s.position.x, s.position.z)) < room + s.footprint - 0.3:
			return true
	return false


## How far inside something this spot is, 0 when it's clear. An animal that has ended up in there (a tree
## grew back on top of it, or a chest was put down beside it) uses this to find the way out.
func how_deep(x: float, z: float, room := 0.3, wades := false) -> float:
	var p := Vector2(x, z)
	var deep := maxf(p.length() - Player.LIMIT + 2.0, 1.8 - p.distance_to(Vector2(campfire.position.x, campfire.position.z)))
	deep = maxf(deep, Terrain.POND_RADIUS + 0.5 - terrain.pond_distance(x, z))
	if not wades:
		var r := terrain.river_at(x, z)
		deep = maxf(deep, r.z + 0.3 - r.x)
	deep = maxf(deep, 6.0 - p.distance_to(Terrain.FALLS))
	deep = maxf(deep, maxf(3.4 + room - p.distance_to(Scenery.DEN), 3.6 + room - p.distance_to(Trader.SPOT)))
	for h in scenery.near(x, z):
		if h.alive:
			deep = maxf(deep, room + (0.35 if h.kind == "tree" else h.reach - 0.95) - p.distance_to(Vector2(h.position.x, h.position.z)))
	if room >= 0.4:
		for b in farm.bushes:
			deep = maxf(deep, room + 0.6 - p.distance_to(Vector2(b.position.x, b.position.z)))
	for s in builder.structures:
		if s.kind != "carpet":
			deep = maxf(deep, room + s.footprint - 0.3 - p.distance_to(Vector2(s.position.x, s.position.z)))
	return maxf(deep, 0.0)


## The nearest clear spot, or INF if there's none close by.
func clear_spot(from: Vector3, room := 0.3) -> Vector3:
	for ring in range(1, 16):
		for i in 12:
			var p := Vector2(from.x, from.z) + Vector2.from_angle(i * TAU / 12.0 + ring * 0.4) * ring * 0.4
			if can_stand(p.x, p.y, room):
				return ground(p.x, p.y)
	return Vector3.INF


## Has something in flight run into a trunk, a boulder or a wall? Windows and open doors let it through.
func _stopped(p: Vector3) -> bool:
	var flat := Vector2(p.x, p.z)
	for h in scenery.near(p.x, p.z):
		if h.alive and flat.distance_to(Vector2(h.position.x, h.position.z)) < 0.05 + (0.35 if h.kind == "tree" else h.reach - 0.95):
			return true
	return builder.structures.any(func(s: Structure) -> bool: return s.stops(p))


## Somewhere clear and out of the player's sight-line, or INF if unlucky.
func random_spot(nearest_camp := 7.0, furthest := 33.0, from_player := 9.0) -> Vector3:
	for i in 40:
		var a := randf() * TAU
		var d := sqrt(randf_range(nearest_camp * nearest_camp, furthest * furthest))
		var spot := ground(cos(a) * d, sin(a) * d)
		if spot.distance_to(player.position) > from_player and can_stand(spot.x, spot.z):
			return spot
	return Vector3.INF


func nearest(at: Vector3, within: float) -> Animal:
	var best: Animal = null
	for b in animals():
		var d := Vector2(b.position.x - at.x, b.position.z - at.z).length() - b.girth
		if b.alive and d < within:
			within = d
			best = b
	return best


## The moment the jab lands. True if it got one.
func stab(power := 1) -> bool:
	var ahead := player.position + Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y)) * 1.5
	var b := nearest(ahead, 1.2)
	if b == null:
		return false
	_catch(b, power)
	return true


## True while the spear is in the air.
func flying() -> bool:
	return _shots.any(func(s: Dictionary) -> bool: return s["kind"] == "spear")


func throw(from: Vector3, aim: Vector3, item := "spear", wear := 0) -> void:
	_launch("spear", from, aim, THROW_RANGE, item, Items.power(item), wear)


func shoot(from: Vector3, aim: Vector3, item := "arrow", power := 1) -> void:
	_launch("arrow", from, aim, SHOT_RANGE, item, power)


func _launch(kind: String, from: Vector3, aim: Vector3, furthest: float, item: String, power: int, wear := 0) -> void:
	# A little help: aiming close to an animal goes for the animal.
	var b := nearest(aim, 1.3)
	if b:
		aim = b.position
	var flat := Vector2(aim.x - from.x, aim.z - from.z).limit_length(furthest)
	if b == null and kind == "arrow" and flat.length() < furthest * 0.6:
		flat = flat.normalized() * furthest * 0.6  # an arrow doesn't drop at your feet
	var end := (Vector2(from.x, from.z) + flat).limit_length(Player.LIMIT)
	var node := HeldTool.build(item)
	add_child(node)
	var shot := {"kind": kind, "node": node, "from": from, "to": ground(end.x, end.y), "flown": 0.0, "item": item, "power": power, "wear": wear}
	_shots.append(shot)
	_place_shot(shot, 0.0)


func _path(shot: Dictionary, t: float) -> Vector3:
	var from: Vector3 = shot["from"]
	var to: Vector3 = shot["to"]
	var p := from.lerp(to, t)
	p.y += sin(t * PI) * from.distance_to(to) * (0.07 if shot["kind"] == "spear" else 0.03)
	return p


func _place_shot(shot: Dictionary, t: float) -> void:
	var node: Node3D = shot["node"]
	node.position = _path(shot, t)
	var dir := (_path(shot, t + 0.02) - _path(shot, t)).normalized()
	if dir.length() > 0.5 and absf(dir.y) < 0.99:
		node.quaternion = Quaternion(Vector3.UP, dir)


func _process(delta: float) -> void:
	for animal in animals():
		animal.tend(delta)
	for pack in packs:
		pack.update(delta)
	for shot in _shots.duplicate():
		_fly(shot, delta)


func _fly(shot: Dictionary, delta: float) -> void:
	var distance := maxf((shot["from"] as Vector3).distance_to(shot["to"]), 0.5)
	# Small steps, so it can't skip past a rabbit or a trunk.
	var left := (SPEAR_SPEED if shot["kind"] == "spear" else ARROW_SPEED) * delta
	while left > 0.0:
		var step := minf(left, 0.3)
		left -= step
		shot["flown"] += step
		var t := minf(shot["flown"] / distance, 1.0)
		var p := _path(shot, t)
		var b := nearest(p, 0.6)
		if b and p.y - b.position.y < b.tall:
			_catch(b, shot["power"])
			_land(shot, p, true)
			return
		if t >= 1.0 or _stopped(p):
			_place_shot(shot, t)
			_land(shot, p, false)
			return
	_place_shot(shot, minf(shot["flown"] / distance, 1.0))


func _land(shot: Dictionary, at: Vector3, hit: bool) -> void:
	_shots.erase(shot)
	var node: Node3D = shot["node"]
	if shot["kind"] == "spear":
		node.queue_free()
		if hit:
			shot["wear"] += 1
		if shot["wear"] >= Items.uses(shot["item"]):
			spear_broke.emit(shot["item"])
		else:
			_leave_spear(at, shot["item"], shot["wear"])
	elif hit:
		node.queue_free()
	else:
		# Arrows are used up. A miss sticks out of whatever it hit for a moment.
		get_tree().create_timer(ARROW_STAYS).timeout.connect(node.queue_free)
	landed.emit(at)
	# The noise scares anything close by.
	for b in animals():
		if b.alive and b.position.distance_to(at) < 3.5:
			b.startle()


func _leave_spear(at: Vector3, item: String, wear: int) -> void:
	at = _in_reach(at)
	scenery.leave(item, 1, at.x, at.z).wear = wear


## Never out of reach in the middle of the pond: it washes up at the edge.
func _in_reach(at: Vector3) -> Vector3:
	var flat := Vector2(at.x, at.z) - Terrain.POND
	if flat.length() < Terrain.POND_RADIUS - 0.7:
		flat = (flat if flat.length() > 0.1 else Vector2.RIGHT).normalized() * (Terrain.POND_RADIUS - 0.7)
		at = Vector3(Terrain.POND.x + flat.x, at.y, Terrain.POND.y + flat.y)
	return at


func _catch(b: Animal, power := 1) -> void:
	b.blow = power
	b.struck()
	b.blow = 1.0
	if not b.alive:
		var i := 0
		for item: String in b.loot:
			var at := _in_reach(b.position + Vector3(0.25 - i * 0.6, 0, i * 0.35))
			scenery.leave(item, b.loot[item], at.x + (i * 0.5 if b is Gator else 0.0), at.z)
			i += 1
	caught.emit(b.position)
	for other in animals():
		if other != b and other.alive and other.position.distance_to(b.position) < 5.0:
			other.startle()
