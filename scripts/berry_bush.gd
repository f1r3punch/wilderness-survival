class_name BerryBush
extends Node3D
## A bush you can pick. The berries grow back after a while.

const BERRIES_PER_PICK := 3

static var winter := false  # bushes are bare all winter, and nothing grows on them; set by Weather

var berry_color := Color(0.90, 0.10, 0.18)
var ripe := true  # has berries, or will again as soon as winter is over
var _waited := 0.0
var _berries := Node3D.new()
var _leaves := Node3D.new()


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
	var shape := SphereShape3D.new()
	shape.radius = 0.55
	Make.solid(self, shape, Vector3(0, 0.4, 0))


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
	_berries.visible = can_pick()
	if ripe or winter:
		return
	_waited += delta
	if _waited >= Tuning.num("berry_regrow"):
		regrow()


func regrow() -> void:
	ripe = true
	_berries.visible = can_pick()
