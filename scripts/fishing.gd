class_name Fishing
extends Node3D
## Cast, wait for a bite, then reel in. Also the fish shadows swimming in the pond.

signal bite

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


func cast(from: Vector3, wait := 1.0) -> void:
	_wait = wait
	var toward := Vector2(from.x, from.z) - Terrain.POND
	var spot := Terrain.POND + toward.normalized() * Terrain.POND_RADIUS * 0.45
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
	for i in _fish.size():
		var a := _time * (0.25 + i * 0.07) * (1.0 if i % 2 == 0 else -1.0) + i * 1.7
		var r := 1.2 + i * 0.55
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
