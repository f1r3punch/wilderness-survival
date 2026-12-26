class_name Bear
extends Animal
## The bear that lives in the cave. It minds its own business until someone walks into its territory:
## then it stands up and roars, which is the moment to run. It is quicker than walking and slower than
## running, gives up at the edge of its territory, and never comes near camp.
## It can't be killed. A few hits scare it back into its cave for a nap.

signal warned
signal bit
signal scared_off

enum State { ROAM, WARN, CHASE, BITE, REST, HOME, NAP }

const TERRITORY := 14.0  # walk this close to the cave, and near the bear, and it minds
const LEASH := 19.0  # it chases no further from the cave than this
const NOTICES := 10.5
const CAMP_SAFE := 21.0  # and it never gets closer to the campfire than this
const COURAGE := 3  # hits it takes before running home
const NAP_TIME := 45.0

var state := State.ROAM
var courage := COURAGE
var mouth := Vector2.ZERO  # the ground in front of the cave
var _clock := 0.0  # time spent in this state
var _calm := 0.0  # for this long it ignores people
var _heading := 0.0
var _wait := 2.0
var _grumble := 6.0
var _hit_done := false
var _speed := 0.0
var _stride := 0.0
var _time := 0.0
var _body := Node3D.new()  # turns around the hind feet when it stands up
var _head: Node3D
var _jaw: Node3D
var _legs: Array[Node3D] = []  # front left, back left, front right, back right
var _snore := Label3D.new()


func _ready() -> void:
	girth = 0.7
	tall = 2.2
	meat = 0
	mouth = Scenery.DEN - Scenery.DEN.normalized() * 4.6
	position = hunting.ground(mouth.x, mouth.y)
	var fur := Make.mat(Color(0.36, 0.22, 0.13))
	var light := Make.mat(Color(0.56, 0.38, 0.23))
	var black := Make.mat(Color(0.07, 0.05, 0.05), 0.3)
	var white := Make.mat(Color(0.97, 0.95, 0.90))
	var red := Make.mat(Color(0.62, 0.18, 0.18))
	_body.position = Vector3(0, 0.35, -0.55)
	add_child(_body)
	var trunk := pivot(_body, Vector3(0, -0.35, 0.55))
	Make.part(trunk, Make.sphere(0.62, 14), fur, Vector3(0, 0.95, -0.4), Vector3.ZERO, Vector3(1.0, 0.98, 1.1))
	Make.part(trunk, Make.sphere(0.6, 14), fur, Vector3(0, 1.02, 0.3), Vector3.ZERO, Vector3(1.0, 1.0, 1.1))
	Make.part(trunk, Make.sphere(0.34, 10), fur, Vector3(0, 1.45, 0.25))  # shoulder hump
	Make.part(trunk, Make.sphere(0.13, 8), fur, Vector3(0, 1.1, -1.08))
	_head = pivot(trunk, Vector3(0, 1.25, 0.85))
	Make.part(_head, Make.sphere(0.4, 14), fur, Vector3(0, 0.05, 0.1))
	Make.part(_head, Make.sphere(0.21, 12), light, Vector3(0, -0.04, 0.45), Vector3.ZERO, Vector3(1.0, 0.75, 1.2))
	Make.part(_head, Make.sphere(0.075, 8), black, Vector3(0, 0.05, 0.7))
	_jaw = pivot(_head, Vector3(0, -0.14, 0.3))
	Make.part(_jaw, Make.sphere(0.16, 10), light, Vector3(0, -0.03, 0.16), Vector3.ZERO, Vector3(0.95, 0.45, 1.3))
	Make.part(_jaw, Make.sphere(0.12, 8), red, Vector3(0, 0.02, 0.16), Vector3.ZERO, Vector3(0.9, 0.35, 1.3))
	for side in [-1.0, 1.0]:
		Make.part(_head, Make.sphere(0.13, 10), fur, Vector3(side * 0.28, 0.36, 0.02), Vector3.ZERO, Vector3(1, 1, 0.6))
		Make.part(_head, Make.sphere(0.075, 8), light, Vector3(side * 0.28, 0.36, 0.08), Vector3.ZERO, Vector3(1, 1, 0.5))
		Make.part(_head, Make.sphere(0.047, 8), black, Vector3(side * 0.16, 0.16, 0.42))
		Make.part(_head, Make.cylinder(0.025, 0.0, 0.09, 5), white, Vector3(side * 0.09, -0.16, 0.58))
		for z in [0.45, -0.55]:
			var hip := pivot(trunk, Vector3(side * 0.36, 0.72, z))
			Make.part(hip, Make.capsule(0.2, 0.75), fur, Vector3(0, -0.3, 0))
			Make.part(hip, Make.sphere(0.2, 10), fur, Vector3(0, -0.62, 0.08), Vector3.ZERO, Vector3(1, 0.55, 1.25))
			for claw in [-0.09, 0.0, 0.09]:
				Make.part(hip, Make.cylinder(0.0, 0.025, 0.1, 5), white, Vector3(claw, -0.65, 0.34), Vector3(PI / 2 + 0.3, 0, 0))
			_legs.append(hip)
	_snore.text = "z Z Z"
	_snore.font_size = 90
	_snore.outline_size = 22
	_snore.pixel_size = 0.006
	_snore.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_snore.visible = false
	add_child(_snore)


func _set_state(new: State) -> void:
	state = new
	_clock = 0.0
	_hit_done = false


func _flat() -> Vector2:
	return Vector2(position.x, position.z)


## True while the player is somewhere the bear is willing to follow.
func _may_follow(who: Vector2) -> bool:
	return who.distance_to(mouth) < LEASH and who.length() > CAMP_SAFE and not hunting.truce


func _give_up(calm: float) -> void:
	_calm = calm
	_set_state(State.HOME)


func _process(delta: float) -> void:
	_time += delta
	_clock += delta
	_calm = maxf(_calm - delta, 0.0)
	var who := Vector2(hunting.player.position.x, hunting.player.position.z)
	var d := _flat().distance_to(who)
	var toward := atan2(who.x - position.x, who.y - position.z)
	var pace := 0.0

	match state:
		State.ROAM, State.HOME:
			if _calm <= 0.0 and d < NOTICES and who.distance_to(mouth) < TERRITORY and _may_follow(who):
				_set_state(State.WARN)
				hunting.noise.emit("roar", position, 4.0, 14.0)
				warned.emit()
			elif state == State.HOME:
				pace = 5.5 if courage <= 0 else 2.4
				var back := mouth - _flat()
				_heading = atan2(back.x, back.y)
				if back.length() < 1.2:
					_set_state(State.NAP if courage <= 0 else State.ROAM)
			else:
				pace = _wander(delta)
			_grumble -= delta
			if _grumble <= 0.0:
				_grumble = randf_range(8.0, 15.0)
				if d < 24.0:
					hunting.noise.emit("growl", position, -5.0, 8.0)  # a hint that something is near
		State.WARN:
			rotation.y = lerp_angle(rotation.y, toward, 1.0 - exp(-8.0 * delta))
			if not _may_follow(who) or d > NOTICES + 5.0:
				_give_up(2.0)
			elif _clock > 1.8:
				_set_state(State.CHASE)
		State.CHASE:
			_heading = toward
			pace = Tuning.num("bear_speed")
			if not _may_follow(who) or d > 17.0 or _clock > 14.0:
				hunting.noise.emit("growl", position, 0.0, 9.0)
				_give_up(4.0)
			elif d < 1.8:
				pace = 0.0
				_set_state(State.BITE)
				hunting.noise.emit("roar", position, 3.0, 14.0)
		State.BITE:
			rotation.y = lerp_angle(rotation.y, toward, 1.0 - exp(-10.0 * delta))
			if _clock > 0.35 and not _hit_done:
				_hit_done = true
				if d < 2.6 and not hunting.truce:
					bit.emit()
			if _clock > 0.8:
				_set_state(State.REST)
		State.REST:
			# Time to get away.
			if _clock > 3.0:
				if _may_follow(who):
					_set_state(State.CHASE)
				else:
					_give_up(4.0)
		State.NAP:
			if _clock > NAP_TIME:
				courage = COURAGE
				_set_state(State.ROAM)

	if pace > 0.0 and not walk(_heading, pace, delta, 0.65):
		pace = 0.0
		_heading += PI * 0.6
	_pose(delta, pace)


## Ambling about in front of the cave.
func _wander(delta: float) -> float:
	_wait -= delta
	if _wait < -5.0:
		_wait = randf_range(1.5, 5.0)
		_heading = rotation.y + randf_range(-1.4, 1.4)
		var back := mouth - _flat()
		if back.length() > 7.0:
			_heading = atan2(back.x, back.y) + randf_range(-0.4, 0.4)
	return 1.2 if _wait < 0.0 else 0.0


func _pose(delta: float, pace: float) -> void:
	_speed = lerpf(_speed, pace, 1.0 - exp(-8.0 * delta))
	var before := _stride
	_stride += delta * _speed * 2.3
	if floorf(before / PI) != floorf(_stride / PI):
		hunting.noise.emit("step_dirt", position, -9.0 if _speed < 3.0 else -3.0, 7.0)
	var ease_ := 1.0 - exp(-9.0 * delta)
	var stand := state == State.WARN
	var swipe := state == State.BITE
	var nap := state == State.NAP
	var roaring := stand or swipe
	var run := clampf((_speed - 2.0) / 2.0, 0.0, 1.0)

	_body.rotation.x = lerpf(_body.rotation.x, -1.0 if stand else -0.55 if swipe else sin(_stride * 2.0) * 0.06 * run, ease_)
	_body.position.y = lerpf(_body.position.y, 0.0 if nap else 0.35 + absf(sin(_stride)) * 0.14 * run, ease_)
	_head.rotation.x = lerpf(_head.rotation.x, 0.7 if stand else 0.35 if swipe else 0.5 if nap else 0.15 + sin(_time * 1.3) * 0.12, ease_)
	_head.rotation.y = lerpf(_head.rotation.y, 0.0 if roaring or run > 0.2 or nap else sin(_time * 0.6) * 0.4, ease_)
	_jaw.rotation.x = lerpf(_jaw.rotation.x, 0.65 + sin(_time * 30.0) * 0.05 if roaring and _clock < 1.6 else 0.05, ease_ * 1.4)
	for i in 4:
		var front := i % 2 == 0
		var target := sin(_stride + (0.0 if (i == 0 or i == 3) else PI)) * lerpf(0.4, 0.75, run) * clampf(_speed, 0.0, 1.0)
		if stand:
			target = (-0.7 + sin(_time * 9.0 + i) * 0.2) if front else 1.0  # paws up, hind legs under it
		elif swipe:
			target = (-1.7 if _clock < 0.35 else 0.3) if i == 0 else -0.4 if front else 0.55
		elif nap:
			target = -1.35 if front else -1.2
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, target, ease_ * (1.0 if not swipe else 1.6))
	_snore.visible = nap
	_snore.position = Vector3(0, 2.0 + sin(_time * 1.5) * 0.15, 0.6)
	_snore.modulate.a = 0.6 + sin(_time * 1.5) * 0.4


func struck() -> void:
	if state == State.NAP:
		courage = COURAGE
	courage -= 1
	hunting.noise.emit("roar" if courage > 0 else "growl", position, 2.0, 12.0)
	if courage <= 0:
		_give_up(8.0)
		scared_off.emit()
	elif state != State.BITE and state != State.REST:
		var who := Vector2(hunting.player.position.x, hunting.player.position.z)
		if _may_follow(who):
			_set_state(State.WARN)


## Back to its cave as if nothing had happened, for instance after the player collapses.
func forget() -> void:
	if state != State.NAP:
		_give_up(20.0)
