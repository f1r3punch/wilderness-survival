class_name Builder
extends Node3D
## Putting structures down and packing them up. While one is in hand, a see-through copy
## follows the mouse: green where it fits, red where it doesn't.

const REACH := 6.0

var terrain: Terrain
var scenery: Scenery
var player: Player
var obstacles: Array[Node3D] = []  # bushes and the campfire
var structures: Array[Structure] = []
var problem := ""  # why it can't go here, or ""
var _ghost: Structure
var _turn := 0.0


## Shows the preview of `kind` near `aim`, or hides it when kind is "".
func preview(kind: String, aim: Vector3) -> void:
	if _ghost and _ghost.kind != kind:
		_ghost.queue_free()
		_ghost = null
	if kind == "":
		return
	if _ghost == null:
		_ghost = Structure.create(kind, true)
		_turn = player.camera_yaw
		add_child(_ghost)
	# Within reach, but never on top of the camper.
	var away := Vector2(aim.x - player.position.x, aim.z - player.position.z)
	if away.length() < 0.1:
		away = Vector2(0, 0.1)
	away = away.normalized() * clampf(away.length(), _ghost.footprint + 0.5, REACH)
	var x := player.position.x + away.x
	var z := player.position.z + away.y
	_ghost.position = Vector3(x, terrain.height(x, z), z)
	_ghost.rotation.y = _turn
	problem = _check(_ghost)
	_ghost.tint(problem == "")


func turn() -> void:
	_turn = wrapf(_turn + PI / 4.0, 0.0, TAU)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _check(s: Structure) -> String:
	var at := s.position
	var r := s.footprint
	if Vector2(at.x, at.z).length() > Player.LIMIT - 2.0:
		return "That's too far into the woods."
	if Vector2(at.x, at.z).distance_to(Scenery.DEN) < 23.0:
		return "That's too close to the bear's cave."
	var low := at.y
	var high := at.y
	for i in 8:
		var p := at + Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)) * r
		var h := terrain.height(p.x, p.z)
		low = minf(low, h)
		high = maxf(high, h)
	for p: Vector3 in [at, s.front()]:
		var room := r if p == at else 0.4
		if terrain.pond_distance(p.x, p.z) < Terrain.POND_RADIUS + room or terrain.in_river(p.x, p.z, room):
			return "That's too close to the water."
		for h in scenery.harvestables:
			# Broken boulders leave clear ground; stumps are still in the way.
			if (h.alive or h.kind == "tree") and _flat(h.position, p) < room + (0.4 if h.kind == "tree" else h.reach - 0.9):
				return "Something is in the way."
		for o in obstacles:
			if _flat(o.position, p) < room + 0.8:
				return "Something is in the way."
		for other in structures:
			if _flat(other.position, p) < room + other.footprint:
				return "Something is in the way."
	if high - low > 0.9:
		return "The ground is too steep here."
	return ""


## Builds the previewed structure. Returns null if it doesn't fit.
func place() -> Structure:
	if _ghost == null or problem != "":
		return null
	var s := Structure.create(_ghost.kind)
	s.position = _ghost.position
	s.rotation = _ghost.rotation
	add_child(s)
	structures.append(s)
	s.scale = Vector3(1.0, 0.1, 1.0)
	s.create_tween().tween_property(s, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return s


## Puts back something built in a saved game.
func restore(kind: String, at: Vector3, turned: float) -> void:
	var s := Structure.create(kind)
	s.position = Vector3(at.x, terrain.height(at.x, at.z), at.z)
	s.rotation.y = turned
	add_child(s)
	structures.append(s)


func pack_up(s: Structure) -> void:
	structures.erase(s)
	s.remove_from_group("structures")
	s.queue_free()


## The structure close enough to pack up, or null.
func nearest(here: Vector3) -> Structure:
	var best: Structure = null
	var closest := INF
	for s in structures:
		var d := _flat(s.position, here) - s.footprint
		if d < 0.9 and d < closest:
			closest = d
			best = s
	return best


## The newest tent still standing, or null.
func spawn_point() -> Structure:
	for i in range(structures.size() - 1, -1, -1):
		if structures[i].is_spawn():
			return structures[i]
	return null
