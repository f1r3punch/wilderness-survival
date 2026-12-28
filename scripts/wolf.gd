class_name Wolf
extends Animal
## A wolf. Wolves live in small packs far out in the wilderness (see WolfPack) and never come near the
## camp, the trader or anything that has been built. Meet one and the pack growls first: that's the moment
## to run. They're faster than walking and slower than running. Eight hits bring one down, and the rest
## of the pack loses its nerve for a while.

enum State { ROAM, WARN, CHASE, BITE, REST, HOME, SCARED }

const TOUGH := 8
const SPEED := 5.3
const WADING := 0.6  # how much of its speed is left in a river

static var _shapes := {}

var pack: WolfPack
var state := State.ROAM
var _clock := 0.0
var _heading := randf() * TAU
var _wait := randf_range(0.5, 4.0)
var _side := 1.0 if randf() < 0.5 else -1.0  # which way round it circles
var _hit_done := false
var _speed := 0.0
var _stride := randf() * 6.0
var _time := randf() * 10.0
var _gone := 0.0
var _body := Node3D.new()
var _head: Node3D
var _jaw: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []  # front left, back left, front right, back right


func _ready() -> void:
	girth = 0.4
	wades = true
	tall = 1.4
	loot = {"steak": 2, "pelt": 1, "hide": 1}
	set_tough(TOUGH)
	bar_high = 1.75
	bar_wide = 1.3
	if _shapes.is_empty():
		_make_shapes()
	add_child(_body)
	Make.part(_body, _shapes["body"], null)
	_head = pivot(_body, Vector3(0, 0.92, 0.55))
	Make.part(_head, _shapes["head"], null)
	_jaw = pivot(_head, Vector3(0, -0.06, 0.18))
	Make.part(_jaw, _shapes["jaw"], null)
	_tail = pivot(_body, Vector3(0, 0.82, -0.55))
	Make.part(_tail, _shapes["tail"], null)
	for side in [-1.0, 1.0]:
		for z in [0.36, -0.38]:
			var hip := pivot(_body, Vector3(side * 0.15, 0.62, z))
			Make.part(hip, _shapes["leg"], null)
			_legs.append(hip)
	scale = Vector3.ONE * 1.1
	rotation.y = _heading


func _make_shapes() -> void:
	var grey := Make.mat(Color(0.44, 0.46, 0.52))
	var dark := Make.mat(Color(0.29, 0.30, 0.36))
	var pale := Make.mat(Color(0.80, 0.80, 0.82))
	var black := Make.mat(Color(0.06, 0.06, 0.07), 0.3)
	var amber := Make.mat(Color(1.0, 0.76, 0.20), 0.4)
	var white := Make.mat(Color(0.98, 0.97, 0.93))
	_shapes["body"] = Make.merged([[Make.capsule(0.23, 1.1), grey, Vector3(0, 0.78, 0), Vector3(PI / 2, 0, 0)],
		[Make.sphere(0.29, 12), grey, Vector3(0, 0.82, 0.32), Vector3.ZERO, Vector3(0.95, 1.05, 1.0)],
		[Make.capsule(0.15, 1.0), dark, Vector3(0, 0.93, -0.02), Vector3(PI / 2, 0, 0)],
		[Make.sphere(0.2, 10), pale, Vector3(0, 0.70, 0.45)], [Make.capsule(0.15, 0.8), pale, Vector3(0, 0.68, -0.05), Vector3(PI / 2, 0, 0)]])
	var head: Array = [[Make.sphere(0.21, 12), grey, Vector3(0, 0.06, 0.06)], [Make.sphere(0.13, 10), pale, Vector3(0, -0.01, 0.24), Vector3.ZERO, Vector3(0.8, 0.65, 1.5)],
		[Make.sphere(0.12, 10), grey, Vector3(0, 0.04, 0.25), Vector3.ZERO, Vector3(0.65, 0.55, 1.5)], [Make.sphere(0.045, 8), black, Vector3(0, 0.03, 0.43)]]
	for side in [-1.0, 1.0]:
		head.append([Make.cylinder(0.0, 0.08, 0.22, 7), dark, Vector3(side * 0.12, 0.27, 0.0), Vector3(-0.1, 0, side * -0.15), Vector3(1, 1, 0.6)])
		head.append([Make.sphere(0.032, 8), amber, Vector3(side * 0.09, 0.11, 0.22)])
		head.append([Make.sphere(0.016, 6), black, Vector3(side * 0.09, 0.11, 0.247)])
		head.append([Make.sphere(0.12, 8), pale, Vector3(side * 0.13, -0.04, 0.03)])
		head.append([Make.cylinder(0.014, 0.0, 0.06, 5), white, Vector3(side * 0.045, -0.09, 0.38)])
	_shapes["head"] = Make.merged(head)
	_shapes["jaw"] = Make.merged([[Make.sphere(0.085, 8), pale, Vector3(0, -0.02, 0.1), Vector3.ZERO, Vector3(0.75, 0.4, 1.5)]])
	_shapes["tail"] = Make.merged([[Make.capsule(0.09, 0.5), grey, Vector3(0, -0.12, -0.16), Vector3(0.9, 0, 0)], [Make.sphere(0.08, 8), dark, Vector3(0, -0.28, -0.35)]])
	_shapes["leg"] = Make.merged([[Make.cylinder(0.085, 0.045, 0.56, 8), grey, Vector3(0, -0.27, 0)], [Make.sphere(0.07, 8), dark, Vector3(0, -0.57, 0.03), Vector3.ZERO, Vector3(1, 0.6, 1.3)]])


func set_state(new: State) -> void:
	state = new
	_clock = 0.0
	_hit_done = false


func flat() -> Vector2:
	return Vector2(position.x, position.z)


## Back home as if nothing had happened, wherever it was.
func settle_at(spot: Vector3) -> void:
	position = spot
	set_state(State.ROAM)


func _process(delta: float) -> void:
	if not alive:
		_gone += delta
		return
	if out_of_sight():
		return
	_time += delta
	_clock += delta
	var who := Vector2(hunting.player.position.x, hunting.player.position.z)
	var gap := who - flat()
	var d := gap.length()
	var toward := atan2(gap.x, gap.y)
	var pace := 0.0
	match state:
		State.ROAM:
			pace = _wander(delta)
		State.WARN:
			rotation.y = lerp_angle(rotation.y, toward, 1.0 - exp(-8.0 * delta))
			if _clock > 1.8:
				set_state(State.CHASE)
		State.CHASE:
			_heading = toward
			pace = SPEED
			if d < 3.2 and pack.bite_wait > 0.0:
				# One at a time: the others circle.
				_heading = toward + _side * 1.5
				pace = 2.6
			elif d < 1.6:
				pace = 0.0
				pack.bite_wait = 1.6
				set_state(State.BITE)
		State.BITE:
			rotation.y = lerp_angle(rotation.y, toward, 1.0 - exp(-12.0 * delta))
			if _clock > 0.3 and not _hit_done:
				_hit_done = true
				if d < 2.2 and pack.may_follow(who):
					hunting.wolf_bit.emit(self)
			if _clock > 0.6:
				set_state(State.REST)
		State.REST:
			_heading = toward + PI + _side * 0.7
			pace = 2.0 if _clock < 1.0 else 0.0
			if _clock > 2.2:
				set_state(State.CHASE)
		State.HOME, State.SCARED:
			var back := pack.home - flat()
			_heading = atan2(back.x, back.y) if state == State.HOME or _clock > 4.0 else toward + PI
			pace = 3.4 if state == State.HOME else 6.0
			if back.length() < 4.0 and _clock > 1.0:
				set_state(State.ROAM)
	if pace > 0.0:
		if in_water():
			pace *= WADING
		var next := flat() + Vector2(sin(_heading), cos(_heading)) * 0.6
		# Never a step closer to somebody's home.
		if hunting.is_wild(flat()) and not hunting.is_wild(next):
			if state in [State.CHASE, State.REST]:
				pack.give_up()
			pace = 0.0
			_heading += PI * 0.7
		elif not walk(_heading, pace, delta, 0.4):
			pace = 0.0
			_heading += PI * 0.6
	_pose(delta, pace)


func in_water() -> bool:
	return hunting.terrain.in_river(position.x, position.z, 0.0)


func _wander(delta: float) -> float:
	_wait -= delta
	if _wait < -4.0:
		_wait = randf_range(1.0, 5.0)
		_heading = rotation.y + randf_range(-1.2, 1.2)
		var back := pack.home - flat()
		if back.length() > 6.0:
			_heading = atan2(back.x, back.y) + randf_range(-0.4, 0.4)
	return 1.3 if _wait < 0.0 or in_water() else 0.0  # it doesn't stand about in a river


func _pose(delta: float, pace: float) -> void:
	_speed = lerpf(_speed, pace, 1.0 - exp(-9.0 * delta))
	var run := clampf((_speed - 2.0) / 3.0, 0.0, 1.0)
	var before := _stride
	_stride += delta * lerpf(_speed * 4.4, 15.0, run)
	if _speed > 0.3 and floorf(before / PI) != floorf(_stride / PI):
		hunting.step("step_water" if in_water() else "step_wolf", position, lerpf(-15.0, -10.0, run))
	var ease_ := 1.0 - exp(-10.0 * delta)
	var growling := state == State.WARN
	var lunge := state == State.BITE and _clock < 0.45
	for i in 4:
		var front := i % 2 == 0
		var phase := (0.0 if (i == 0 or i == 3) else PI) if run < 0.5 else (0.0 if front else 2.3)
		var target := sin(_stride + phase) * lerpf(0.42, 0.85, run) * clampf(_speed, 0.0, 1.0)
		if lunge:
			target = -0.9 if front else 0.7
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, target, ease_ * 1.6)
	_body.position.y = lerpf(_body.position.y, 0.22 if lunge else maxf(sin(_stride), 0.0) * 0.14 * run, ease_)
	_body.rotation.x = lerpf(_body.rotation.x, 0.12 if growling else -0.25 if lunge else 0.0, ease_)
	_head.rotation.x = lerpf(_head.rotation.x, 0.25 if growling else -0.1 if lunge or run > 0.3 else 0.2 + sin(_time * 1.2) * 0.15, ease_)
	_head.rotation.y = lerpf(_head.rotation.y, 0.0 if growling or run > 0.2 else sin(_time * 0.7) * 0.5, ease_)
	_jaw.rotation.x = lerpf(_jaw.rotation.x, 0.6 if lunge else 0.25 + sin(_time * 28.0) * 0.06 if growling else 0.0, ease_ * 1.5)
	_tail.rotation.x = lerpf(_tail.rotation.x, 0.7 if growling or run > 0.3 else -0.5 if state == State.SCARED else 0.0, ease_)


## An arrow landing close by wakes up the whole pack (unless they've already lost their nerve).
func startle() -> void:
	if state != State.SCARED:
		pack.anger()


func struck() -> void:
	if hurt():
		hunting.noise.emit("wolf_growl", position, 1.0, 9.0)
		pack.anger()
		return
	alive = false
	_gone = 0.0
	hunting.noise.emit("wolf_growl", position, -2.0, 9.0)
	pack.lose_nerve()
	var t := create_tween()
	t.tween_property(_body, "rotation:z", 1.5, 0.35).set_ease(Tween.EASE_IN)
	t.tween_interval(0.5)
	t.tween_property(self, "scale", Vector3.ONE * 0.05, 0.25)
	t.tween_callback(func() -> void: visible = false)


func come_back(spot: Vector3) -> void:
	health = tough
	alive = true
	_body.rotation = Vector3.ZERO
	scale = Vector3.ONE * 1.1
	visible = true
	settle_at(spot)
