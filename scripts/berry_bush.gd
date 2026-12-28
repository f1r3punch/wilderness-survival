class_name BerryBush
extends Node3D
## A bush you can pick, and push through. The berries grow back after a while.

const BERRIES_PER_PICK := 3
const WIDE := 0.85  # how close to its middle she is in among the leaves

static var winter := false  # bushes are bare all winter, and nothing grows on them; set by Weather

var berry_color := Color(0.90, 0.10, 0.18)
var ripe := true  # has berries, or will again as soon as winter is over
var _waited := 0.0
var _berries := Node3D.new()
var _leaves := Node3D.new()
var _lean := Vector2.ZERO  # how far it is pushed over, and which way
var _sway := Vector2.ZERO  # and how fast that is changing
var _push := Vector2.ZERO


func _ready() -> void:
	var leaf := Make.leaves(Color(0.20, 0.46, 0.18), 0.04)
	var berry := Make.mat(berry_color, 0.25)
	berry.emission_enabled = true
	berry.emission = berry_color
	berry.emission_energy_multiplier = 0.35
	add_child(_leaves)
	add_child(_berries)
	var clumps: Array = [
		[Vector3(0, 0.45, 0), 0.55], [Vector3(0.45, 0.3, 0.12), 0.38], [Vector3(-0.42, 0.32, -0.08), 0.4],
		[Vector3(0.05, 0.3, 0.42), 0.36], [Vector3(-0.05, 0.3, -0.42), 0.36]]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(position.x * 100.0 + position.z * 7.0)
	for clump in clumps:
		var centre: Vector3 = clump[0]
		var r: float = clump[1]
		Make.part(_leaves, Make.sphere(r, 10), leaf, centre)
		for i in 5:
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 1.0), rng.randf_range(-1, 1)).normalized()
			Make.part(_berries, Make.sphere(0.085, 8), berry, centre + dir * r)
	Make.bundle(_berries)


## How deep in the bush someone standing here is, 0 to 1.
func around(at: Vector3) -> float:
	return clampf((WIDE - Vector2(at.x - position.x, at.z - position.z).length()) / 0.35, 0.0, 1.0) if absf(at.y - position.y) < 0.8 else 0.0


## Someone is pushing through it this way: the branches go with them, then spring back.
func brush(way: Vector2) -> void:
	_push = way.limit_length(1.0) * 0.38


## Only worked out while it's moving.
func _bend(delta: float) -> void:
	if _push == Vector2.ZERO and _lean == Vector2.ZERO:
		return
	delta = minf(delta, 0.04)
	_sway += ((_push - _lean) * 130.0 - _sway * 9.0) * delta
	_lean += _sway * delta
	if _push == Vector2.ZERO and _lean.length() < 0.004 and _sway.length() < 0.03:
		_lean = Vector2.ZERO
		_sway = Vector2.ZERO
	_push = Vector2.ZERO  # she has to keep pushing
	for part: Node3D in [_leaves, _berries]:
		part.rotation = Vector3(_lean.y, 0, -_lean.x)


func can_pick() -> bool:
	return ripe and not winter


## Returns how many berries were picked (0 if the bush is bare).
func harvest() -> int:
	if not can_pick():
		return 0
	ripe = false
	_berries.visible = false
	var shake := create_tween()
	shake.tween_property(_leaves, "scale", Vector3(1.18, 0.82, 1.18), 0.08)
	shake.tween_property(_leaves, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_waited = 0.0
	return BERRIES_PER_PICK


## Already picked, `waited` seconds ago (from a saved game).
func restore_picked(waited: float) -> void:
	ripe = false
	_berries.visible = false
	_waited = waited


func _process(delta: float) -> void:
	_bend(delta)
	_berries.visible = can_pick()
	if ripe or winter:
		return
	_waited += delta
	if _waited >= Tuning.num("berry_regrow"):
		regrow()


func regrow() -> void:
	ripe = true
	_berries.visible = can_pick()
