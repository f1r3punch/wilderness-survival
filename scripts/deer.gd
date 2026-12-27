class_name Deer
extends Animal
## A deer that grazes and wanders. It hears people from further off than a rabbit does and outruns
## them, so it takes a bow, or a very good spear throw.

const HEARS_RUNNING := 13.0
const HEARS_WALKING := 6.5
const SAFE := 20.0
const WALK := 1.1
const GALLOP := 8.2

var home := Vector2.ZERO
var alarm := 0.0  # 0 = calm, 1 = bolts
var fleeing := false
var stag := false
var _heading := randf() * TAU
var _wait := randf_range(1.0, 5.0)  # above 0 it stands and grazes, below 0 it walks
var _stride := 0.0
var _speed := 0.0
var _time := randf() * 10.0
var _gone := 0.0
var _hoof := 0.0
var _body := Node3D.new()
var _neck: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []


func _ready() -> void:
	girth = 0.45
	tall = 1.9
	loot = {"venison": 3, "hide": 1}
	set_tough(4)
	bar_high = 2.5 if stag else 2.2
	var fur := Make.mat(Color(0.66, 0.42, 0.24) if not stag else Color(0.55, 0.34, 0.20))
	var cream := Make.mat(Color(0.96, 0.90, 0.78))
	var dark := Make.mat(Color(0.24, 0.16, 0.12))
	var black := Make.mat(Color(0.08, 0.06, 0.06), 0.3)
	add_child(_body)
	Make.part(_body, Make.capsule(0.27, 1.15), fur, Vector3(0, 0.95, 0), Vector3(PI / 2, 0, 0))
	Make.part(_body, Make.capsule(0.21, 0.85), cream, Vector3(0, 0.87, 0), Vector3(PI / 2, 0, 0))
	for spot: Vector3 in [Vector3(0.2, 1.1, -0.1), Vector3(0.17, 1.14, -0.32), Vector3(0.21, 1.08, 0.14),
			Vector3(-0.2, 1.1, -0.05), Vector3(-0.17, 1.14, -0.28), Vector3(-0.21, 1.08, 0.2)]:
		Make.part(_body, Make.sphere(0.045, 7), cream, spot)
	_tail = pivot(_body, Vector3(0, 1.08, -0.55))
	Make.part(_tail, Make.sphere(0.1, 8), cream, Vector3(0, -0.05, -0.05), Vector3.ZERO, Vector3(0.8, 1.4, 0.8))

	_neck = pivot(_body, Vector3(0, 1.08, 0.42))
	Make.part(_neck, Make.cylinder(0.11, 0.17, 0.62), fur, Vector3(0, 0.24, 0.1), Vector3(0.4, 0, 0))
	var head := pivot(_neck, Vector3(0, 0.55, 0.24))
	Make.part(head, Make.sphere(0.17, 12), fur, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 0.95, 1.1))
	Make.part(head, Make.sphere(0.11, 10), cream, Vector3(0, -0.05, 0.18), Vector3.ZERO, Vector3(0.9, 0.8, 1.2))
	Make.part(head, Make.sphere(0.04, 8), black, Vector3(0, -0.02, 0.31))
	for side in [-1.0, 1.0]:
		Make.part(head, Make.sphere(0.034, 8), black, Vector3(side * 0.13, 0.05, 0.1))
		Make.part(head, Make.sphere(0.08, 8), fur, Vector3(side * 0.2, 0.12, -0.05), Vector3(0, 0, side * -0.9), Vector3(0.55, 1.6, 0.4))
		if stag:
			var horn := pivot(head, Vector3(side * 0.07, 0.14, -0.03))
			horn.rotation.z = side * -0.45
			Make.part(horn, Make.cylinder(0.018, 0.03, 0.5, 6), cream, Vector3(0, 0.24, 0))
			Make.part(horn, Make.cylinder(0.01, 0.02, 0.24, 6), cream, Vector3(side * -0.07, 0.3, 0.04), Vector3(0.3, 0, side * 0.8))
			Make.part(horn, Make.cylinder(0.01, 0.02, 0.24, 6), cream, Vector3(side * 0.07, 0.4, 0), Vector3(-0.2, 0, side * -0.7))
		for z in [0.36, -0.36]:
			var hip := pivot(_body, Vector3(side * 0.15, 0.82, z))
			Make.part(hip, Make.cylinder(0.075, 0.04, 0.72, 7), fur, Vector3(0, -0.34, 0))
			Make.part(hip, Make.cylinder(0.045, 0.055, 0.12, 7), dark, Vector3(0, -0.75, 0))
			_legs.append(hip)
	Make.bundle(_body, "stag" if stag else "deer")
	if stag:
		scale = Vector3.ONE * 1.12
	rotation.y = _heading


func _process(delta: float) -> void:
	if not alive:
		_gone += delta
		if _gone >= Tuning.num("deer_return"):
			_come_back()
		return
	if out_of_sight():
		return
	_time += delta
	_listen(delta)

	var wary := alarm > 0.3 and not fleeing
	var pace := 0.0
	if fleeing:
		var away := position - hunting.player.position
		_heading = atan2(away.x, away.z) + sin(_time * 1.7) * 0.35
		pace = GALLOP * lerpf(0.55, 1.0, health / tough)  # hurt ones tire
	elif not wary:
		_wait -= delta
		if _wait < -4.0:
			_wait = randf_range(2.0, 7.0)
			_heading = rotation.y + randf_range(-1.2, 1.2)
			var back := home - Vector2(position.x, position.z)
			if back.length() > 7.0:
				_heading = atan2(back.x, back.y) + randf_range(-0.4, 0.4)
		pace = WALK if _wait < 0.0 else 0.0
	if pace > 0.0 and not walk(_heading, pace, delta, 0.4):
		pace = 0.0
		_heading += PI * 0.6
	_speed = lerpf(_speed, pace, 1.0 - exp(-8.0 * delta))

	# Legs: opposite pairs at a walk, front then back in a gallop.
	var gallop := clampf((_speed - 2.0) / 4.0, 0.0, 1.0)
	var before := _stride
	_stride += delta * lerpf(_speed * 4.6, 15.0, gallop)
	if not fleeing and _speed > 0.3 and floorf(before / PI) != floorf(_stride / PI):
		hunting.step("step_deer", position, -14.0)
	var ease_ := 1.0 - exp(-10.0 * delta)
	for i in 4:
		var front := i % 2 == 0
		var phase := (0.0 if (i == 0 or i == 3) else PI) if gallop < 0.5 else (0.0 if front else 2.4)
		_legs[i].rotation.x = sin(_stride + phase) * lerpf(0.42, 0.85, gallop) * clampf(_speed, 0.0, 1.0)
	_body.position.y = maxf(sin(_stride), 0.0) * 0.28 * gallop
	_body.rotation.x = -sin(_stride + 0.6) * 0.14 * gallop
	var graze := not wary and not fleeing and _speed < 0.3 and fmod(_time, 9.0) < 6.5
	_neck.rotation.x = lerpf(_neck.rotation.x, 1.75 + sin(_time * 5.0) * 0.05 if graze else 0.35 * gallop, ease_ * 0.5)
	_tail.rotation.x = lerpf(_tail.rotation.x, -1.5 if fleeing or wary else sin(_time * 7.0) * 0.12, ease_)
	if fleeing:
		_hoof -= delta
		if _hoof <= 0.0:
			_hoof = 0.21
			hunting.noise.emit("step_deer", position, -7.0, 6.0)


func _listen(delta: float) -> void:
	var player := hunting.player
	var d := position.distance_to(player.position)
	var pace := Vector2(player.velocity.x, player.velocity.z).length()
	if fleeing:
		if d > SAFE:
			fleeing = false
			alarm = 0.25
			_wait = 2.0
		return
	if player.running and d < HEARS_RUNNING:
		alarm += delta / 0.3
	elif pace > 0.5 and d < HEARS_WALKING:
		alarm += delta / 1.0
	elif d < 2.0:
		alarm += delta / 0.6
	else:
		alarm = maxf(alarm - delta * 0.3, 0.0)
	if alarm >= 1.0:
		startle()


func startle() -> void:
	alarm = 1.0
	fleeing = true


func struck() -> void:
	if hurt():
		startle()
		return
	alive = false
	_gone = 0.0
	var t := create_tween()
	t.tween_property(_body, "rotation:z", 1.5, 0.3).set_ease(Tween.EASE_IN)
	t.tween_interval(0.5)
	t.tween_property(self, "scale", Vector3.ONE * 0.05, 0.25)
	t.tween_callback(func() -> void: visible = false)


func _come_back() -> void:
	var spot := hunting.random_spot(24.0, 72.0, 16.0)
	if spot == Vector3.INF:
		return
	position = spot
	home = Vector2(spot.x, spot.z)
	alarm = 0.0
	fleeing = false
	_wait = 3.0
	alive = true
	health = tough
	_body.rotation = Vector3.ZERO
	scale = Vector3.ONE * (1.12 if stag else 1.0)
	visible = true
