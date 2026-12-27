class_name Bunny
extends Animal
## A rabbit that nibbles and hops about. Running scares it at once; walking up makes it wary
## first (ears up), so a direct approach leaves just enough time for a jab.

const HEARS_RUNNING := 7.0
const HEARS_WALKING := 4.5
const SAFE := 10.0

var far := false  # lives in the far woods
var alarm := 0.0  # 0 = calm, 1 = bolts
var fleeing := false
var _wait := 1.0
var _hop := 1.0  # progress through the current hop, 1 = on the ground
var _hop_time := 0.35
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _gone := 0.0
var _time := randf() * 10.0
var _body := Node3D.new()
var _head := Node3D.new()
var _ears: Array[Node3D] = []
var _legs: Array[Node3D] = []


func _ready() -> void:
	loot = {"meat": 1, "fur": 1}
	set_tough(2)
	bar_high = 1.0
	bar_wide = 0.8
	var tones: Array[Color] = [Color(0.72, 0.56, 0.40), Color(0.88, 0.84, 0.78), Color(0.55, 0.45, 0.38)]
	var tone := randi() % tones.size()
	var fur := Make.mat(tones[tone])
	var white := Make.mat(Color(0.97, 0.95, 0.92))
	var pink := Make.mat(Color(0.95, 0.66, 0.66))
	var black := Make.mat(Color(0.08, 0.06, 0.06), 0.3)
	add_child(_body)
	Make.part(_body, Make.sphere(0.2, 12), fur, Vector3(0, 0.2, -0.05), Vector3.ZERO, Vector3(0.95, 0.95, 1.3))
	Make.part(_body, Make.sphere(0.085, 8), white, Vector3(0, 0.24, -0.32))
	_head.position = Vector3(0, 0.34, 0.2)
	_body.add_child(_head)
	Make.part(_head, Make.sphere(0.145, 12), fur, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 0.95, 1.05))
	Make.part(_head, Make.sphere(0.07, 8), white, Vector3(0, -0.045, 0.1))
	Make.part(_head, Make.sphere(0.022, 6), pink, Vector3(0, -0.01, 0.165))
	for side in [-1.0, 1.0]:
		Make.part(_head, Make.sphere(0.027, 8), black, Vector3(side * 0.095, 0.04, 0.1))
		var ear := Node3D.new()
		ear.position = Vector3(side * 0.06, 0.1, -0.03)
		_head.add_child(ear)
		Make.part(ear, Make.sphere(0.055, 8), fur, Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(0.9, 2.9, 0.6))
		Make.part(ear, Make.sphere(0.032, 8), pink, Vector3(0, 0.14, 0.022), Vector3.ZERO, Vector3(0.8, 3.4, 0.5))
		_ears.append(ear)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.13, 0.1, -0.12)
		_body.add_child(leg)
		Make.part(leg, Make.sphere(0.085, 8), fur, Vector3(0, -0.02, 0.03), Vector3.ZERO, Vector3(0.8, 0.8, 1.5))
		_legs.append(leg)
		Make.part(_body, Make.sphere(0.05, 8), white, Vector3(side * 0.08, 0.045, 0.16), Vector3.ZERO, Vector3(0.9, 0.8, 1.4))
	Make.bundle(_body, "bunny %d" % tone)
	scale = Vector3.ONE * 1.25
	rotation.y = randf() * TAU
	_to = position


func _process(delta: float) -> void:
	if not alive:
		_gone += delta
		if _gone >= Tuning.num("bunny_return"):
			_come_back()
		return
	if out_of_sight():
		return
	_time += delta
	_listen(delta)

	if _hop < 1.0:
		_hop = minf(_hop + delta / _hop_time, 1.0)
		position = _from.lerp(_to, _hop)
		position.y += sin(_hop * PI) * (0.42 if fleeing else 0.25)
		if _hop >= 1.0:
			hunting.step("step_bunny", position, -10.0 if fleeing else -15.0)
	else:
		_wait -= delta
		if _wait <= 0.0:
			_next_hop()

	# Stretch out in the air, sit up when wary, dip to nibble when calm.
	var air := sin(_hop * PI) if _hop < 1.0 else 0.0
	var wary := alarm > 0.35 and not fleeing
	var nibble := 0.0 if wary or fleeing or _hop < 1.0 else maxf(sin(_time * 1.1), 0.0) * (0.35 + sin(_time * 17.0) * 0.06)
	var ease_ := 1.0 - exp(-14.0 * delta)
	_body.rotation.x = lerpf(_body.rotation.x, -0.3 * air if not wary else -0.35, ease_)
	_head.rotation.x = lerpf(_head.rotation.x, nibble if not wary else 0.25, ease_)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_ears[i].rotation.x = lerpf(_ears[i].rotation.x, (0.0 if wary else -0.35) - (0.7 if fleeing else 0.0), ease_)
		_ears[i].rotation.z = -side * (0.08 if wary else 0.22)
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, 0.9 * air, ease_)


func _listen(delta: float) -> void:
	var player := hunting.player
	var d := position.distance_to(player.position)
	var pace := Vector2(player.velocity.x, player.velocity.z).length()
	if fleeing:
		if d > SAFE:
			fleeing = false
			alarm = 0.3
		return
	if player.running and d < HEARS_RUNNING:
		alarm = 1.0
	elif pace > 0.5 and d < HEARS_WALKING:
		alarm += delta / 0.9
	elif d < 1.3:
		alarm += delta / 0.8
	else:
		alarm = maxf(alarm - delta * 0.35, 0.0)
	if alarm >= 1.0:
		startle()


func startle() -> void:
	alarm = 1.0
	fleeing = true
	_wait = 0.0


func _next_hop() -> void:
	if alarm > 0.35 and not fleeing:
		_wait = 0.1  # frozen, listening
		return
	var length := randf_range(0.45, 0.8)
	var heading := rotation.y + randf_range(-0.8, 0.8)
	_hop_time = 0.36
	_wait = 0.05 if randf() < 0.55 else randf_range(1.0, 4.5)
	if fleeing:
		var away := position - hunting.player.position
		heading = atan2(away.x, away.z) + randf_range(-0.45, 0.45)
		length = 1.5
		_hop_time = 0.27
		_wait = 0.0
	# Try straight on first, then wider and wider to either side.
	for i in 12:
		var turn := ceilf(i / 2.0) * 0.5 * (1.0 if i % 2 == 0 else -1.0)
		var x := position.x + sin(heading + turn) * length
		var z := position.z + cos(heading + turn) * length
		if hunting.can_stand(x, z):
			_from = position
			_to = hunting.ground(x, z)
			rotation.y = heading + turn
			_hop = 0.0
			return
	# Something has closed in on it: one good jump gets it out.
	_wait = 0.3
	var spot := hunting.clear_spot(position)
	if spot != Vector3.INF:
		_from = position
		_to = spot
		rotation.y = atan2(spot.x - position.x, spot.z - position.z)
		_hop_time = 0.4
		_hop = 0.0


## Bolts when hit; the second hit, it falls over and vanishes, and Hunting leaves the meat.
func struck() -> void:
	if hurt():
		startle()
		return
	alive = false
	_gone = 0.0
	position = hunting.ground(position.x, position.z)
	var t := create_tween()
	t.tween_property(_body, "rotation:z", 1.5, 0.18)
	t.tween_interval(0.25)
	t.tween_property(self, "scale", Vector3.ONE * 0.05, 0.2)
	t.tween_callback(func() -> void: visible = false)


func _come_back() -> void:
	var spot := hunting.random_spot(33.0, 74.0) if far else hunting.random_spot()
	if spot == Vector3.INF:
		return
	position = spot
	_from = spot
	_to = spot
	_hop = 1.0
	_wait = 1.0
	alarm = 0.0
	fleeing = false
	alive = true
	health = tough
	_body.rotation = Vector3.ZERO
	scale = Vector3.ONE * 1.25
	visible = true
