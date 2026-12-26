class_name Turkey
extends Animal
## A wild turkey that struts about in a small flock, pecking at the ground. It hears you later than a deer
## does, but when it's frightened it flaps up and comes down again a good way off.

const HEARS_RUNNING := 9.0
const HEARS_WALKING := 4.2
const FLIGHT := 13.0  # metres it covers in one go
const FLY_TIME := 1.7
const GOBBLE_TIME := 1.3

static var _shapes := {}

var home := Vector2.ZERO
var tom := false  # the big one with the fanned tail
var alarm := 0.0
var flying := false
var _t := 0.0  # progress through the flight
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _heading := randf() * TAU
var _wait := randf_range(0.5, 4.0)
var _stride := 0.0
var _speed := 0.0
var _time := randf() * 10.0
var _gone := 0.0
var _gobble_wait := randf_range(6.0, 30.0)
var _gobbling := 0.0  # seconds left of it
var _body := Node3D.new()
var _neck: Node3D
var _legs: Array[Node3D] = []
var _wings: Array[Node3D] = []


func _ready() -> void:
	girth = 0.2
	tall = 1.3
	loot = {"turkey": 1, "feather": 3}
	set_tough(2)
	bar_high = 1.6
	bar_wide = 0.85
	var brown := Make.mat(Color(0.36, 0.24, 0.17))
	var bronze := Make.mat(Color(0.55, 0.36, 0.20))
	var cream := Make.mat(Color(0.93, 0.84, 0.68))
	var red := Make.mat(Color(0.86, 0.20, 0.17))
	var blue := Make.mat(Color(0.55, 0.68, 0.80))
	var horn := Make.mat(Color(0.95, 0.70, 0.28))
	var black := Make.mat(Color(0.06, 0.05, 0.05), 0.3)
	var key := "tom" if tom else "hen"
	if not _shapes.has(key):
		var pieces: Array = [[Make.sphere(0.27, 14), brown, Vector3(0, 0.5, 0), Vector3(-0.2, 0, 0), Vector3(1.0, 0.95, 1.25)],
			[Make.sphere(0.2, 12), bronze, Vector3(0, 0.46, 0.17)]]
		var feathers := 11 if tom else 5
		for i in feathers:
			var a := lerpf(-1.25, 1.25, i / (feathers - 1.0)) if tom else (i - 2) * 0.16
			var turn := Basis(Vector3(0, 0, 1), -a) * Basis(Vector3(1, 0, 0), -0.25 if tom else -1.15)
			var length := 0.5 if tom else 0.36
			pieces.append([Make.box(Vector3(0.12, length, 0.02)), bronze if i % 2 == 0 else brown, Vector3(0, 0.5, -0.26) + turn * Vector3(0, length / 2.0, 0), turn])
			pieces.append([Make.box(Vector3(0.125, 0.06, 0.024)), cream, Vector3(0, 0.5, -0.26) + turn * Vector3(0, length, 0), turn])
		_shapes[key] = Make.merged(pieces)
	if not _shapes.has("head"):
		_shapes["head"] = Make.merged([[Make.cylinder(0.055, 0.09, 0.36, 9), blue, Vector3(0, 0.15, 0.03), Vector3(0.15, 0, 0)],
			[Make.sphere(0.09, 10), blue, Vector3(0, 0.35, 0.07)], [Make.cylinder(0.0, 0.035, 0.12, 6), horn, Vector3(0, 0.34, 0.19), Vector3(PI / 2, 0, 0)],
			[Make.sphere(0.045, 8), red, Vector3(0, 0.24, 0.14), Vector3.ZERO, Vector3(0.8, 1.7, 0.8)],
			[Make.sphere(0.02, 6), black, Vector3(0.07, 0.38, 0.11)], [Make.sphere(0.02, 6), black, Vector3(-0.07, 0.38, 0.11)]])
		_shapes["leg"] = Make.merged([[Make.cylinder(0.022, 0.018, 0.3, 6), horn, Vector3(0, -0.15, 0)], [Make.box(Vector3(0.13, 0.025, 0.16)), horn, Vector3(0, -0.29, 0.04)]])
		_shapes["wing"] = Make.merged([[Make.sphere(0.2, 10), bronze, Vector3(0, -0.02, -0.05), Vector3.ZERO, Vector3(0.28, 0.8, 1.35)]])
	add_child(_body)
	Make.part(_body, _shapes[key], null)
	_neck = pivot(_body, Vector3(0, 0.6, 0.26))
	Make.part(_neck, _shapes["head"], null)
	for side in [-1.0, 1.0]:
		var leg := pivot(_body, Vector3(side * 0.1, 0.31, 0.02))
		Make.part(leg, _shapes["leg"], null)
		_legs.append(leg)
		var wing := pivot(_body, Vector3(side * 0.24, 0.58, 0))
		Make.part(wing, _shapes["wing"], null)
		_wings.append(wing)
	scale = Vector3.ONE * (1.25 if tom else 1.0)
	rotation.y = _heading


func _process(delta: float) -> void:
	if not alive:
		_gone += delta
		if _gone >= Tuning.num("turkey_return"):
			_come_back()
		return
	if out_of_sight():
		return
	_time += delta
	var ease_ := 1.0 - exp(-10.0 * delta)
	if flying:
		_t = minf(_t + delta / FLY_TIME, 1.0)
		position = _from.lerp(_to, _t)
		position.y += sin(_t * PI) * 2.6
		if _t >= 1.0:
			flying = false
			alarm = 0.3
			home = Vector2(position.x, position.z)
	else:
		_listen(delta)
		_strut(delta)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_wings[i].rotation.z = side * (1.3 + sin(_time * 26.0) * 0.8) if flying else lerpf(_wings[i].rotation.z, 0.0, ease_)
		_legs[i].rotation.x = 0.8 if flying else sin(_stride + i * PI) * 0.6 * clampf(_speed, 0.0, 1.0)
	var wary := alarm > 0.35 or flying
	_gobble(delta, wary)
	var peck := not wary and _speed < 0.3 and fmod(_time, 6.0) < 3.6
	if _gobbling > 0.0:  # neck stretched out and shaking
		_neck.rotation.x = lerpf(_neck.rotation.x, 0.75, ease_)
		_neck.rotation.z = sin(_time * 38.0) * 0.16 * smoothstep(0.0, 0.3, _gobbling)
		return
	_neck.rotation.z = 0.0
	_neck.rotation.x = lerpf(_neck.rotation.x, 1.7 + sin(_time * 11.0) * 0.25 if peck else -0.1 if wary else sin(_stride * 2.0) * 0.15, ease_)


## Now and then the tom gobbles, as long as nothing has worried him.
func _gobble(delta: float, wary: bool) -> void:
	if not tom:
		return
	_gobbling = 0.0 if wary else maxf(_gobbling - delta, 0.0)
	_gobble_wait -= delta
	if _gobble_wait <= 0.0:
		_gobble_wait = randf_range(18.0, 45.0)
		if not wary:
			_gobbling = GOBBLE_TIME
			hunting.noise.emit("gobble", position, -4.0, 9.0)


func _strut(delta: float) -> void:
	var pace := 0.0
	if alarm < 0.35:
		_wait -= delta
		if _wait < -3.0:
			_wait = randf_range(1.5, 5.0)
			_heading = rotation.y + randf_range(-1.3, 1.3)
			var back := home - Vector2(position.x, position.z)
			if back.length() > 4.0:
				_heading = atan2(back.x, back.y) + randf_range(-0.4, 0.4)
		pace = 0.8 if _wait < 0.0 else 0.0
	if pace > 0.0 and not walk(_heading, pace, delta, 0.3):
		pace = 0.0
		_heading += PI * 0.6
	_speed = lerpf(_speed, pace, 1.0 - exp(-8.0 * delta))
	var before := _stride
	_stride += delta * _speed * 9.0
	if _speed > 0.3 and floorf(before / PI) != floorf(_stride / PI):
		hunting.step("step_turkey", position, -17.0)


func _listen(delta: float) -> void:
	var player := hunting.player
	var d := position.distance_to(player.position)
	var pace := Vector2(player.velocity.x, player.velocity.z).length()
	if player.running and d < HEARS_RUNNING:
		alarm += delta / 0.25
	elif pace > 0.5 and d < HEARS_WALKING:
		alarm += delta / 1.0
	elif d < 1.4:
		alarm += delta / 0.7
	else:
		alarm = maxf(alarm - delta * 0.3, 0.0)
	if alarm >= 1.0:
		startle()


## Up and away, to the first clear landing spot.
func startle() -> void:
	if flying or not alive:
		return
	alarm = 1.0
	var away := position - hunting.player.position
	var heading := atan2(away.x, away.z) + randf_range(-0.4, 0.4)
	for i in 14:
		var turn := ceilf(i / 2.0) * 0.4 * (1.0 if i % 2 == 0 else -1.0)
		var x := position.x + sin(heading + turn) * FLIGHT
		var z := position.z + cos(heading + turn) * FLIGHT
		if hunting.can_stand(x, z):
			_from = position
			_to = hunting.ground(x, z)
			rotation.y = heading + turn
			_heading = rotation.y
			_t = 0.0
			flying = true
			hunting.noise.emit("wings", position, -8.0, 7.0)
			return


func struck() -> void:
	if hurt():
		startle()
		return
	alive = false
	flying = false
	_gone = 0.0
	position = hunting.ground(position.x, position.z)
	var t := create_tween()
	t.tween_property(_body, "rotation:z", 1.5, 0.25)
	t.tween_interval(0.4)
	t.tween_property(self, "scale", Vector3.ONE * 0.05, 0.2)
	t.tween_callback(func() -> void: visible = false)


func _come_back() -> void:
	var spot := hunting.random_spot(14.0, 70.0, 16.0)
	if spot == Vector3.INF:
		return
	position = spot
	home = Vector2(spot.x, spot.z)
	alarm = 0.0
	flying = false
	alive = true
	health = tough
	_body.rotation = Vector3.ZERO
	scale = Vector3.ONE * (1.25 if tom else 1.0)
	visible = true
