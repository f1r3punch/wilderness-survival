class_name Animal
extends Node3D
## What every wild animal has in common, so spears and arrows treat them all alike.

const WADING := 0.6  # how much of its speed is left in a river

var hunting: Hunting
var alive := true
var wades := false  # crosses rivers instead of stopping at the bank
var girth := 0.0  # how much further out than a rabbit it can be hit
var tall := 1.0
var loot := {}  # left behind when it's caught: item -> how many
var tough := 1  # hits it takes
var health := 1.0
var blow := 1.0  # how hard the hit that is landing now is; iron hits harder
var mends := 40.0  # seconds without a hit before it starts to get better; 0 = looks after itself
var bar_high := 1.6  # how far above it the health bar floats
var bar_wide := 1.1
var _unhurt_for := 0.0
var _bar: Node3D
var _bar_fill: MeshInstance3D
var _round := 1.0  # which way round it's going past things: 1 or -1
var _mark := Vector3.INF  # where it was a second ago
var _mark_time := 0.0
var _meant := 0.0  # how far it should have come since
var _stuck := 0  # seconds of getting nowhere
var _detour := 0.0
var _detour_way := 0.0


func set_tough(hits: int) -> void:
	tough = hits
	health = hits


## Takes one hit. True if it's still going.
func hurt() -> bool:
	health -= blow
	_unhurt_for = 0.0
	return health > 0.01


## Keeps the health bar over it, and lets it get better once it's been left alone.
func tend(delta: float) -> void:
	_unhurt_for += delta
	if alive and mends > 0.0 and _unhurt_for > mends:
		health = minf(health + delta / 4.0, tough)
	var show := alive and visible and wants_bar()
	var camera := get_viewport().get_camera_3d() if show else null
	if camera == null:
		if _bar:
			_bar.visible = false
		return
	if _bar == null:
		_make_bar()
	_bar.visible = true
	_bar.global_transform = Transform3D(camera.global_basis, global_position + Vector3(0, bar_high, 0))
	var left := clampf(health / tough, 0.0, 1.0)
	_bar_fill.scale.x = maxf(left, 0.001)
	_bar_fill.position.x = -(bar_wide / 2.0 - 0.05) * (1.0 - left)


func wants_bar() -> bool:
	return health < tough - 0.05


func _make_bar() -> void:
	_bar = Node3D.new()
	_bar.top_level = true
	add_child(_bar)
	for part: Array in [[Vector2(bar_wide + 0.02, 0.2), Color(0.12, 0.06, 0.03), 0.0], [Vector2(bar_wide - 0.1, 0.11), Color(0.90, 0.22, 0.20), 0.02]]:
		var quad := QuadMesh.new()
		quad.size = part[0]
		var paint := Make.mat(part[1])
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.no_depth_test = true
		paint.render_priority = 5 if part[2] == 0.0 else 6
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bar_fill = Make.part(_bar, quad, paint, Vector3(0, 0, part[2]))


## Something loud or sudden happened close by.
func startle() -> void:
	pass


## A spear or an arrow landed on it.
func struck() -> void:
	pass


## Too far away to be seen, so it doesn't need to move.
func out_of_sight() -> bool:
	return position.distance_squared_to(hunting.player.position) > 70.0 * 70.0


func in_water() -> bool:
	return hunting.terrain.in_river(position.x, position.z, 0.0)


static func pivot(parent: Node3D, at: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = at
	parent.add_child(p)
	return p


## Walks toward `heading`, bending around whatever is in the way. False if it's boxed in.
## It keeps going round the same side until the way is clear, so it slides past a trunk instead of dithering
## in front of it, and one that gets nowhere for a while tries a clear direction for a moment.
func walk(heading: float, pace: float, delta: float, room: float) -> bool:
	_watch(pace, delta, room)
	if _detour > 0.0:
		_detour -= delta
		heading = _detour_way
	var stride := maxf(pace * delta, 0.35)
	var deep := -1.0  # only worked out if it's already standing in something
	for i in 12:
		var turn := ceilf(i / 2.0) * 0.45 * _round * (1.0 if i % 2 == 1 else -1.0)
		var dir := Vector3(sin(heading + turn), 0, cos(heading + turn))
		var ahead := position + dir * stride
		if not hunting.can_stand(ahead.x, ahead.z, room, wades):
			if deep < 0.0:
				deep = hunting.how_deep(position.x, position.z, room, wades)
			if deep <= 0.0 or hunting.how_deep(ahead.x, ahead.z, room, wades) > deep - stride * 0.4:
				continue
		if i > 0 and absf(turn) < 2.0:
			_round = signf(turn)
		var to := position + dir * pace * delta
		position = hunting.ground(to.x, to.z)
		rotation.y = lerp_angle(rotation.y, heading + turn, 1.0 - exp(-7.0 * delta))
		return true
	return false


## Notices when it has been walking without getting anywhere.
func _watch(pace: float, delta: float, room: float) -> void:
	_mark_time += delta
	_meant += pace * delta
	if _mark_time < 1.0 or _meant < 0.5:
		return
	if position.distance_to(_mark) < _meant * 0.3:
		_stuck += 1
		if _stuck >= 2:
			_detour = randf_range(0.8, 1.6)
			_detour_way = _clearest(room)
			_round = -_round
		if _stuck >= 5:  # nothing helps: put it beside whatever it's in
			var spot := hunting.clear_spot(position, room)
			if spot != Vector3.INF:
				position = spot
			_stuck = 0
	else:
		_stuck = 0
	_mark = position
	_mark_time = 0.0
	_meant = 0.0


## The direction it can go furthest in.
func _clearest(room: float) -> float:
	var best := randf() * TAU
	var furthest := 0.0
	var from := randf() * TAU
	for i in 10:
		var way := from + i * TAU / 10.0
		var far := 0.0
		for k in range(1, 7):
			if not hunting.can_stand(position.x + sin(way) * k * 0.5, position.z + cos(way) * k * 0.5, room, wades):
				break
			far = k * 0.5 + randf() * 0.4
		if far > furthest:
			furthest = far
			best = way
	return best
