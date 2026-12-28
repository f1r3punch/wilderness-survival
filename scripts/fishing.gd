class_name Fishing
extends Node3D
## Cast, wait for a bite, then reel in. Also the fish shadows swimming in the pond.

signal bite
signal splashed(at: Vector3, loud: float)  # a fish leaping out, or falling back in

enum State { IDLE, WAITING, BITE }

var state := State.IDLE
var _timer := 0.0
var _wait := 1.0  # an iron pole gets bites in half the time
var _time := 0.0
var _bobber := Node3D.new()
var _line: MeshInstance3D
var _bang := Label3D.new()
var _fish: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var frozen := false  # the pond is under ice; set by the game
var near: Callable  # where the camper is; set by the game
var falls := Vector3.ZERO  # the pool under the waterfall, which never freezes
var falls_way := 0.0  # which way the falls are from there
var _leaper := Node3D.new()
var _ring := TorusMesh.new()
var _leap := -1.0  # how far through its jump, or below 0 when it's under water
var _leap_wait := 6.0
var _leap_from := Vector3.ZERO
var _leap_way := Vector3.FORWARD
var _leap_high := 1.0
const LEAP_TIME := 0.95
const PIER_LUCK := 0.7  # how much of the wait is left when fishing from the pier


func _ready() -> void:
	_rng.randomize()
	Make.part(_bobber, Make.sphere(0.13), Make.mat(Color(0.95, 0.18, 0.15), 0.3), Vector3(0, 0.07, 0))
	Make.part(_bobber, Make.sphere(0.11), Make.mat(Color.WHITE, 0.3), Vector3.ZERO)
	_bang.text = "!"
	_bang.font_size = 160
	_bang.outline_size = 32
	_bang.pixel_size = 0.006
	_bang.modulate = Color(1.0, 0.85, 0.2)
	_bang.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bang.no_depth_test = true
	_bang.position.y = 0.9
	_bobber.add_child(_bang)
	add_child(_bobber)
	var thread := Make.mat(Color(0.95, 0.95, 1.0))
	thread.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line = Make.part(self, Make.box(Vector3(0.015, 0.015, 1.0)), thread)
	_stop()

	var shade := Make.mat(Color(0.02, 0.10, 0.16, 0.65))
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 4:
		var fish := Node3D.new()
		Make.part(fish, Make.sphere(0.16, 10), shade, Vector3.ZERO, Vector3.ZERO, Vector3(0.6, 0.12, 1.6))
		Make.part(fish, Make.cylinder(0.0, 0.13, 0.22, 3), shade, Vector3(0, 0, -0.33), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.15))
		add_child(fish)
		_fish.append(fish)

	_ring.inner_radius = 0.46
	_ring.outer_radius = 0.50
	_ring.rings = 28
	_ring.ring_segments = 4
	_leaper.add_child(HeldTool.build("leaping_fish"))
	_leaper.visible = false
	add_child(_leaper)


## A fish jumps clean out of the water, now and then, when there's someone to see it.
func _jump_about(delta: float) -> void:
	if _leap < 0.0:
		_leap_wait -= delta
		if _leap_wait <= 0.0:
			_leap_wait = _rng.randf_range(7.0, 22.0)
			var here: Vector3 = near.call() if near.is_valid() else Vector3.ZERO
			var by_falls := frozen or _rng.randf() < 0.35
			if here.distance_to(falls if by_falls else Vector3(Terrain.POND.x, 0, Terrain.POND.y)) < 21.4 + Terrain.POND_RADIUS:
				leap(by_falls)
		return
	_leap += delta / LEAP_TIME
	if _leap >= 1.0:
		_leap = -1.0
		_leaper.visible = false
		_splash_at(_leaper.position * Vector3(1, 0, 1) + Vector3(0, _leap_from.y, 0), 1.0)
		return
	var up := 4.0 * _leap * (1.0 - _leap)
	_leaper.position = _leap_from + _leap_way * _leap * 1.25 + Vector3(0, up * _leap_high - 0.12, 0)
	var climb := atan2(4.0 * (1.0 - 2.0 * _leap) * _leap_high, 1.25)
	_leaper.rotation = Vector3(-climb, atan2(_leap_way.x, _leap_way.z) + sin(_leap * 26.0) * 0.22, sin(_leap * 26.0 + 1.0) * 0.3)


func leap(by_falls := false) -> void:
	var a := _rng.randf() * TAU
	if by_falls:
		a = falls_way + _rng.randf_range(-0.35, 0.35)
		_leap_from = falls + Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4))
	else:
		var out := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.3, Terrain.POND_RADIUS - 2.2)
		_leap_from = Vector3(Terrain.POND.x + out.x, Terrain.WATER_LEVEL, Terrain.POND.y + out.y)
	_leap_way = Vector3(sin(a), 0, cos(a))
	_leap_high = _rng.randf_range(0.75, 1.15) + (0.35 if by_falls else 0.0)
	_leaper.scale = Vector3.ONE * _rng.randf_range(1.4, 2.0)
	_leap = 0.0
	_leaper.visible = true
	_splash_at(_leap_from, 0.6)


## Drops thrown up, and rings spreading out.
func _splash_at(at: Vector3, how_big: float) -> void:
	splashed.emit(at, how_big)
	var drops := Make.particles(int(26 * how_big) + 6, 0.65, 0.10, PackedColorArray([Color(0.95, 0.99, 1.0, 0.95), Color(0.75, 0.92, 1.0, 0.8), Color(0.75, 0.92, 1.0, 0.0)]), false)
	drops.one_shot = true
	drops.explosiveness = 0.95
	drops.preprocess = 0.0
	var proc: ParticleProcessMaterial = drops.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.10
	proc.direction = Vector3.UP
	proc.spread = 32.0
	proc.initial_velocity_min = 1.3
	proc.initial_velocity_max = 2.9 * (0.7 + 0.3 * how_big)
	proc.gravity = Vector3(0, -8.5, 0)
	drops.position = at + Vector3(0, 0.05, 0)
	add_child(drops)
	get_tree().create_timer(1.4).timeout.connect(drops.queue_free)
	for i in 2:
		var paint := Make.mat(Color(0.92, 0.98, 1.0, 0.75))
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ring := Make.part(self, _ring, paint, at + Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(0.2, 1, 0.2))
		var t := ring.create_tween().set_parallel()
		t.tween_property(ring, "scale", Vector3(1, 1, 1) * (1.0 + 0.5 * how_big), 1.1).set_delay(i * 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_property(paint, "albedo_color:a", 0.0, 1.1).set_delay(i * 0.22)
		t.chain().tween_callback(ring.queue_free)


## `facing` only matters on the pier, where she can cast whichever way she likes.
func cast(from: Vector3, wait := 1.0, facing := 0.0) -> void:
	_wait = wait
	var toward := Vector2(from.x, from.z) - Terrain.POND
	var spot := Terrain.POND + toward.normalized() * (Terrain.POND_RADIUS - 2.53)
	if Pier.on(from.x, from.z, 0.2):  # out over deep water, where there's more to catch
		var way := Vector2(sin(facing), cos(facing))
		spot = Vector2(from.x, from.z) + (way if way.dot(Pier.WAY) > -0.2 else Pier.WAY) * 2.7
		spot = Terrain.POND + (spot - Terrain.POND).limit_length(Terrain.POND_RADIUS - 2.0)
		_wait *= PIER_LUCK
	_bobber.position = Vector3(spot.x, Terrain.WATER_LEVEL + 0.05, spot.y)
	state = State.WAITING
	_timer = _rng.randf_range(0.4, 1.0) * _wait * Tuning.num("bite_time")
	_bobber.visible = true
	_bang.visible = false
	_line.visible = true


## Pulls the line in. Returns true if a fish was on it.
func reel() -> bool:
	var caught := state == State.BITE
	_stop()
	return caught


func _stop() -> void:
	state = State.IDLE
	_bobber.visible = false
	_line.visible = false


func bobber_position() -> Vector3:
	return _bobber.position


func force_bite() -> void:
	if state == State.WAITING:
		_timer = 0.0


func update_line(tip: Vector3) -> void:
	if state == State.IDLE:
		return
	var end := _bobber.position + Vector3(0, 0.15, 0)
	var length := tip.distance_to(end)
	_line.position = (tip + end) / 2.0
	_line.look_at(end)
	_line.scale = Vector3(1, 1, length)


func _process(delta: float) -> void:
	_time += delta
	_jump_about(delta)
	for i in _fish.size():
		_fish[i].visible = not frozen
		var wide := Terrain.POND_RADIUS / 4.6
		var a := _time * (0.25 + i * 0.07) / wide * (1.0 if i % 2 == 0 else -1.0) + i * 1.7
		var r := (1.2 + i * 0.55) * wide
		var fish := _fish[i]
		fish.position = Vector3(Terrain.POND.x + cos(a) * r, Terrain.WATER_LEVEL + 0.045, Terrain.POND.y + sin(a) * r)
		fish.rotation.y = -a if i % 2 == 0 else PI - a

	if state == State.IDLE:
		return
	_timer -= delta
	if state == State.WAITING:
		_bobber.position.y = Terrain.WATER_LEVEL + 0.05 + sin(_time * 3.0) * 0.015
		if _timer <= 0.0:
			state = State.BITE
			_timer = 1.6
			_bang.visible = true
			bite.emit()
	else:
		_bobber.position.y = Terrain.WATER_LEVEL - 0.03 + sin(_time * 22.0) * 0.06
		if _timer <= 0.0:
			# Too slow: the fish got away, but the line stays out.
			state = State.WAITING
			_timer = _rng.randf_range(0.4, 0.8) * _wait * Tuning.num("bite_time")
			_bang.visible = false
