class_name Player
extends CharacterBody3D
## Moves the camper around. Camper does the animating.

signal stepped(ground: String, running: bool)
signal jumped
signal landed(ground: String)

const SPEED := 4.2
const LIMIT := 80.0
const JUMP := 4.9  # clears logs, stumps and small rocks (about 80 cm)
const SWINGS := {"axe": "chop", "pickaxe": "mine", "spear": "thrust", "rod": "cast", "bow": "shoot", "hoe": "mine", "can": "pour", "torch": "chop"}

var camera_yaw := 0.0
var speed_scale := 1.0
var running := false
var frozen := false  # passed out
var terrain: Terrain
var floor_height: Callable  # height of a built floor at (x, z), or -INF; set by the game
var may_jump: Callable  # False while a menu is open; set by the game
var body := Camper.new()
var _air := 0.0  # how long since her feet were on something
var _leapt := false  # up there because of a jump, not a bump in the ground
var _wants_jump := 0.0  # pressed a moment too early still counts
var _tool: Node3D
var _fire: Torch.Fire  # on the torch in her hand
var _food: Node3D
var _held_id := ""
var _on_boards := false
var _dust: GPUParticles3D
var _splash: GPUParticles3D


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
	add_to_group("camper")
	add_child(body)
	body.footstep.connect(_on_footstep)
	_dust = _puff(Color(0.72, 0.60, 0.42), 0.32, Vector3(0, 0.3, 0))
	_splash = _puff(Color(0.90, 0.97, 1.0), 0.16, Vector3(0, -6.0, 0))


## A one-shot burst used under the feet.
func _puff(color: Color, size: float, gravity: Vector3) -> GPUParticles3D:
	var p := Make.particles(7, 0.5, size, PackedColorArray([Color(color, 0.0), Color(color, 0.5), Color(color, 0.0)]), false)
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.9
	p.preprocess = 0.0
	p.local_coords = false
	var proc: ParticleProcessMaterial = p.process_material
	proc.direction = Vector3.UP
	proc.spread = 65.0
	proc.initial_velocity_min = 0.4
	proc.initial_velocity_max = 1.0 if gravity.y > 0.0 else 2.2
	proc.gravity = gravity
	p.position.y = 0.08
	add_child(p)
	return p


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if frozen:
		input = Vector2.ZERO
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_yaw)
	running = Input.is_action_pressed("run") and dir.length() > 0.1
	var pace := SPEED * speed_scale * (Tuning.num("run_speed") if running else 1.0)
	velocity.x = move_toward(velocity.x, dir.x * pace, 30.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * pace, 30.0 * delta)
	var grounded := is_on_floor() or _on_boards
	if grounded and (_leapt or _air > 0.25) and velocity.y <= 0.0:
		landed.emit(ground_kind())
		body.land(1.0 if _leapt else 0.6)
		_dust.restart()
		_leapt = false
	_air = 0.0 if grounded else _air + delta
	velocity.y = -1.0 if grounded else velocity.y - (15.0 if velocity.y > 0.0 else 21.0) * delta
	if Input.is_action_just_pressed("jump"):
		jump()
	_wants_jump = maxf(_wants_jump - delta, 0.0)
	if _wants_jump > 0.0 and _air < 0.1 and not _leapt and not frozen:
		_wants_jump = 0.0
		_leapt = true
		velocity.y = JUMP
		body.land(0.35)  # a quick dip to push off from
		jumped.emit()
	body.rising = velocity.y
	body.airborne = _leapt or _air > 0.2
	move_and_slide()

	# Stay out of the deep water and inside the forest.
	var flat := Vector2(position.x, position.z)
	var from_pond := flat - Terrain.POND
	if from_pond.length() < Terrain.POND_RADIUS - 0.7:
		flat = Terrain.POND + from_pond.normalized() * (Terrain.POND_RADIUS - 0.7)
	flat = flat.limit_length(LIMIT)
	position.x = flat.x
	position.z = flat.y

	# Built floors: step up onto them instead of bumping into the edge.
	_on_boards = false
	if floor_height.is_valid():
		var boards: float = floor_height.call(position.x, position.z)
		if position.y < boards + 0.03 and boards - position.y < 1.6 and velocity.y <= 0.0:
			_on_boards = true
			position.y = move_toward(position.y, boards, 7.0 * delta)
			velocity.y = 0.0

	if dir.length() > 0.1:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), 14.0 * delta)
	body.animate(delta, Vector2(velocity.x, velocity.z).length() / SPEED, running, body.rotation.y)


func jump() -> void:
	if not frozen and (not may_jump.is_valid() or may_jump.call()):
		_wants_jump = 0.12


## What's underfoot: "water", "sand", "stone", "wood", "dirt" or "grass".
func ground_kind() -> String:
	if _on_boards:
		return "wood"
	return "grass" if terrain == null else terrain.ground_kind(position)


func _on_footstep(is_running: bool) -> void:
	var ground := ground_kind()
	stepped.emit(ground, is_running)
	if ground == "water":
		_splash.restart()
	elif is_running:
		_dust.restart()


func hold(id: String) -> void:
	if id == _held_id:
		return
	_held_id = id
	_fire = null
	if _tool:
		_tool.queue_free()
		_tool = null
	if _food:
		_food.queue_free()
		_food = null
	body.tool_kind = Items.kind_of(id)
	body.holding_food = Items.food(id) > 0
	if body.tool_kind != "":
		_tool = HeldTool.build(id)
		body.hand.add_child(_tool)
		if body.tool_kind == "torch":
			_fire = Torch.fire()
			_tool.add_child(_fire)
	elif body.holding_food:
		_food = HeldTool.build_food(id)
		body.off_hand.add_child(_food)


## How much of the torch in hand is left, 1 to 0. It burns low at the end.
func burn(left: float) -> void:
	if _fire:
		_fire.left = left


## Uses whatever is in hand.
func swing() -> void:
	body.play(SWINGS.get(Items.kind_of(_held_id), "gather"))


func play(action: String) -> void:
	body.play(action)


## Shows the food being eaten, even when it came straight out of the backpack.
func eat(id: String) -> void:
	body.play("eat")
	var bite := HeldTool.build_food(id)
	body.off_hand.add_child(bite)
	await get_tree().create_timer(0.9).timeout
	bite.queue_free()


func face(point: Vector3) -> void:
	body.rotation.y = atan2(point.x - position.x, point.z - position.z)


func rod_tip() -> Vector3:
	return _tool.to_global(HeldTool.ROD_TIP) if _tool else position + Vector3(0, 1.4, 0)
