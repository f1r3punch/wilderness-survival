class_name Animal
extends Node3D
## What every wild animal has in common, so spears and arrows treat them all alike.

var hunting: Hunting
var alive := true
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


static func pivot(parent: Node3D, at: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = at
	parent.add_child(p)
	return p


## Walks toward `heading`, bending around whatever is in the way. False if it's boxed in.
func walk(heading: float, pace: float, delta: float, room: float) -> bool:
	for i in 12:
		var turn := ceilf(i / 2.0) * 0.45 * (1.0 if i % 2 == 0 else -1.0)
		var dir := Vector3(sin(heading + turn), 0, cos(heading + turn))
		var ahead := position + dir * maxf(pace * delta, 0.35)
		if not hunting.can_stand(ahead.x, ahead.z, room):
			continue
		var to := position + dir * pace * delta
		position = hunting.ground(to.x, to.z)
		rotation.y = lerp_angle(rotation.y, heading + turn, 1.0 - exp(-7.0 * delta))
		return true
	return false
