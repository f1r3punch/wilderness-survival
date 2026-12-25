class_name Player
extends CharacterBody3D
## The camper: a chunky cartoon character walked with WASD.

const SPEED := 4.2
const LIMIT := 27.0

var camera_yaw := 0.0
var _model := Node3D.new()
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _stride := 0.0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.5
	col.shape = shape
	col.position.y = 0.75
	add_child(col)
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(55.0)
	add_child(_model)

	var shirt := Make.mat(Color(0.85, 0.36, 0.20))
	var pants := Make.mat(Color(0.20, 0.28, 0.45))
	var skin := Make.mat(Color(0.95, 0.72, 0.53))
	var hair := Make.mat(Color(0.30, 0.17, 0.09))
	var boot := Make.mat(Color(0.28, 0.18, 0.12))
	var pack := Make.mat(Color(0.33, 0.45, 0.25))
	var black := Make.mat(Color(0.08, 0.06, 0.06), 0.3)

	Make.part(_model, Make.capsule(0.27, 0.68), shirt, Vector3(0, 0.84, 0))
	Make.part(_model, Make.sphere(0.31, 18), skin, Vector3(0, 1.38, 0))
	Make.part(_model, Make.sphere(0.33, 18), hair, Vector3(0, 1.47, -0.07), Vector3.ZERO, Vector3(1, 0.85, 1))
	for side in [-0.11, 0.11]:
		Make.part(_model, Make.sphere(0.04, 8), black, Vector3(side, 1.39, 0.29))
	Make.part(_model, Make.capsule(0.19, 0.5), pack, Vector3(0, 0.9, -0.3))

	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.13, 0.58, 0)
		_model.add_child(leg)
		Make.part(leg, Make.capsule(0.11, 0.55), pants, Vector3(0, -0.24, 0))
		Make.part(leg, Make.box(Vector3(0.21, 0.15, 0.32)), boot, Vector3(0, -0.5, 0.05))
		_legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.33, 1.07, 0)
		arm.rotation.z = side * 0.12
		_model.add_child(arm)
		Make.part(arm, Make.capsule(0.085, 0.5), shirt, Vector3(0, -0.2, 0))
		Make.part(arm, Make.sphere(0.085, 8), skin, Vector3(0, -0.46, 0))
		_arms.append(arm)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_yaw)
	velocity.x = move_toward(velocity.x, dir.x * SPEED, 30.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * SPEED, 30.0 * delta)
	velocity.y = -1.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()

	# Stay out of the deep water and inside the forest.
	var flat := Vector2(position.x, position.z)
	var from_pond := flat - Terrain.POND
	if from_pond.length() < Terrain.POND_RADIUS - 0.7:
		flat = Terrain.POND + from_pond.normalized() * (Terrain.POND_RADIUS - 0.7)
	flat = flat.limit_length(LIMIT)
	position.x = flat.x
	position.z = flat.y

	var moving := Vector2(velocity.x, velocity.z).length()
	if dir.length() > 0.1:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(dir.x, dir.z), 14.0 * delta)
	_stride += moving * delta * 2.6
	var swing := sin(_stride) * 0.7 * clampf(moving / SPEED, 0.0, 1.0)
	for i in 2:
		var sign_ := 1.0 if i == 0 else -1.0
		_legs[i].rotation.x = swing * sign_
		_arms[i].rotation.x = -swing * sign_ * 0.8
	_model.position.y = absf(swing) * 0.08
