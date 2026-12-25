class_name Hunting
extends Node3D
## The rabbits, and stabbing or throwing the spear at them.

const HOW_MANY := 7
const STAB_REACH := 2.4
const THROW_RANGE := 13.0
const SPEAR_SPEED := 18.0

signal landed(at: Vector3)
signal caught(at: Vector3)

var terrain: Terrain
var scenery: Scenery
var player: Player
var builder: Builder
var campfire: Campfire
var bunnies: Array[Bunny] = []
var _spear: Node3D  # in the air
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flown := 0.0


func _ready() -> void:
	for i in HOW_MANY:
		var spot := random_spot()
		if spot == Vector3.INF:
			continue
		var b := Bunny.new()
		b.hunting = self
		b.position = spot
		add_child(b)
		bunnies.append(b)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.height(x, z), z)


func can_stand(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	if p.length() > Player.LIMIT - 2.0 or p.distance_to(Vector2(campfire.position.x, campfire.position.z)) < 1.8:
		return false
	if terrain.pond_distance(x, z) < Terrain.POND_RADIUS + 0.5 or terrain.in_river(x, z, 0.3):
		return false
	if p.distance_to(Terrain.FALLS) < 6.0:
		return false  # keep off the cliff
	return not _blocked(p, 0.3)


func _blocked(p: Vector2, room: float) -> bool:
	for h in scenery.harvestables:
		if h.alive and p.distance_to(Vector2(h.position.x, h.position.z)) < room + (0.35 if h.kind == "tree" else h.reach - 0.95):
			return true
	for s in builder.structures:
		if p.distance_to(Vector2(s.position.x, s.position.z)) < room + s.footprint - 0.3:
			return true
	return false


## Somewhere clear and out of the player's sight-line, or INF if unlucky.
func random_spot() -> Vector3:
	for i in 40:
		var a := randf() * TAU
		var d := randf_range(7.0, 21.0)
		var spot := ground(cos(a) * d, sin(a) * d)
		if spot.distance_to(player.position) > 9.0 and can_stand(spot.x, spot.z):
			return spot
	return Vector3.INF


func nearest(at: Vector3, within: float) -> Bunny:
	var best: Bunny = null
	for b in bunnies:
		var d := Vector2(b.position.x - at.x, b.position.z - at.z).length()
		if b.alive and d < within:
			within = d
			best = b
	return best


## The moment the jab lands. True if it got one.
func stab() -> bool:
	var ahead := player.position + Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y)) * 1.5
	var b := nearest(ahead, 1.2)
	if b == null:
		return false
	_catch(b)
	return true


func flying() -> bool:
	return _spear != null


func throw(from: Vector3, aim: Vector3) -> void:
	# A little help: a throw aimed close to a rabbit goes for the rabbit.
	var b := nearest(aim, 1.3)
	if b:
		aim = b.position
	var flat := Vector2(aim.x - from.x, aim.z - from.z).limit_length(THROW_RANGE)
	var end := (Vector2(from.x, from.z) + flat).limit_length(Player.LIMIT)
	_from = from
	_to = ground(end.x, end.y)
	_flown = 0.0
	_spear = HeldTool.build("spear")
	add_child(_spear)
	_move_spear(0.0)


func _path(t: float) -> Vector3:
	var p := _from.lerp(_to, t)
	p.y += sin(t * PI) * _from.distance_to(_to) * 0.07
	return p


func _move_spear(t: float) -> void:
	_spear.position = _path(t)
	var dir := (_path(t + 0.02) - _path(t)).normalized()
	if dir.length() > 0.5 and absf(dir.y) < 0.99:
		_spear.quaternion = Quaternion(Vector3.UP, dir)


func _process(delta: float) -> void:
	if _spear == null:
		return
	var distance := maxf(_from.distance_to(_to), 0.5)
	# Small steps, so a fast spear can't skip past a rabbit or a trunk.
	var left := SPEAR_SPEED * delta
	while left > 0.0:
		var step := minf(left, 0.3)
		left -= step
		_flown += step
		var t := minf(_flown / distance, 1.0)
		var p := _path(t)
		var b := nearest(p, 0.6)
		if b and p.y - b.position.y < 1.0:
			_catch(b)
			_land(p)
			return
		if t >= 1.0 or _blocked(Vector2(p.x, p.z), 0.05):
			_land(p)
			return
	_move_spear(minf(_flown / distance, 1.0))


func _land(at: Vector3) -> void:
	_spear.queue_free()
	_spear = null
	# Never out of reach in the middle of the pond.
	var flat := Vector2(at.x, at.z) - Terrain.POND
	if flat.length() < Terrain.POND_RADIUS - 0.7:
		flat = (flat if flat.length() > 0.1 else Vector2.RIGHT).normalized() * (Terrain.POND_RADIUS - 0.7)
		at = Vector3(Terrain.POND.x + flat.x, at.y, Terrain.POND.y + flat.y)
	scenery.leave("spear", 1, at.x, at.z)
	landed.emit(at)
	# The noise scares anything close by.
	for b in bunnies:
		if b.alive and b.position.distance_to(at) < 3.5:
			b.startle()


func _catch(b: Bunny) -> void:
	b.caught()
	scenery.leave("meat", 1, b.position.x + 0.25, b.position.z)
	caught.emit(b.position)
	for other in bunnies:
		if other.alive and other.position.distance_to(b.position) < 5.0:
			other.startle()
