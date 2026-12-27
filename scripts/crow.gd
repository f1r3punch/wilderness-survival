class_name Crow
extends Animal
## A crow that flies in for the crops. It pecks for a while before it eats a plant, which is the time to
## run at it. A scarecrow keeps it away altogether.

enum State { AWAY, COMING, PECKING, LEAVING }

const PECKS := 12.0  # seconds before the plant is gone
const COMES_FROM := 26.0

var state := State.AWAY
var target: Soil
var _clock := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _time := 0.0
var _body := Node3D.new()
var _wings: Array[Node3D] = []


func _ready() -> void:
	alive = false  # it can only be hit while it's on the ground
	visible = false
	tall = 0.9
	loot = {"feather": 2}
	var black := Make.mat(Color(0.12, 0.12, 0.17), 0.6)
	var shine := Make.mat(Color(0.20, 0.22, 0.34), 0.45)
	var beak := Make.mat(Color(0.95, 0.68, 0.20))
	var white := Make.mat(Color(0.98, 0.98, 0.95))
	add_child(_body)
	Make.part(_body, Make.sphere(0.17, 12), black, Vector3(0, 0.28, 0), Vector3(-0.25, 0, 0), Vector3(0.9, 0.9, 1.45))
	Make.part(_body, Make.sphere(0.12, 12), black, Vector3(0, 0.45, 0.2))
	Make.part(_body, Make.cylinder(0.0, 0.045, 0.16, 7), beak, Vector3(0, 0.43, 0.37), Vector3(PI / 2, 0, 0))
	Make.part(_body, Make.box(Vector3(0.16, 0.03, 0.26)), shine, Vector3(0, 0.27, -0.32), Vector3(0.15, 0, 0))
	for side in [-1.0, 1.0]:
		Make.part(_body, Make.sphere(0.028, 7), white, Vector3(side * 0.08, 0.48, 0.28))
		Make.part(_body, Make.cylinder(0.012, 0.012, 0.16, 5), beak, Vector3(side * 0.06, 0.08, 0.02))
		var wing := pivot(_body, Vector3(side * 0.12, 0.33, 0.02))
		Make.part(wing, Make.box(Vector3(0.5, 0.025, 0.24)), shine, Vector3(side * 0.25, 0, -0.03))
		_wings.append(wing)
	Make.bundle(_body, "crow")
	scale = Vector3.ONE * 1.35


func busy() -> bool:
	return state != State.AWAY


func _start(new: State) -> void:
	state = new
	_clock = 0.0


func visit(plot: Soil) -> void:
	target = plot
	var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	_to = plot.position + Vector3(0, 0.12, 0)
	_from = _to + way * COMES_FROM + Vector3(0, 11.0, 0)
	position = _from
	visible = true
	_body.rotation = Vector3.ZERO
	scale = Vector3.ONE * 1.35
	_start(State.COMING)


func _process(delta: float) -> void:
	if state == State.AWAY:
		return
	_clock += delta
	_time += delta
	var flying := state != State.PECKING
	match state:
		State.COMING:
			var t := minf(_clock / 3.2, 1.0)
			_glide(_from, _to, t)
			if not _still_there() or hunting.farm.guarded(_to):
				_leave()
			elif t >= 1.0:
				alive = true
				_start(State.PECKING)
				hunting.farm.crow_landed.emit(position)
		State.PECKING:
			_body.rotation.x = maxf(sin(_time * 9.0), 0.0) * 0.75
			var who := hunting.player
			var d := position.distance_to(who.position)
			if not _still_there() or d < 2.8 or (who.running and d < 6.0) or hunting.farm.guarded(position):
				_leave()
			elif _clock >= PECKS:
				hunting.farm.eaten(target)
				_leave()
		State.LEAVING:
			var t := minf(_clock / 3.0, 1.0)
			_glide(_from, _to, t)
			if t >= 1.0:
				_go_away()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_wings[i].rotation.z = side * sin(_time * 17.0) * 0.8 if flying else side * -1.25
		_wings[i].rotation.y = 0.0 if flying else side * 0.7


func _still_there() -> bool:
	return is_instance_valid(target) and not target.is_queued_for_deletion() and target.plant != ""


func _glide(from: Vector3, to: Vector3, t: float) -> void:
	position = from.lerp(to, t)
	# Swoops: quick to climb, slow to settle.
	position.y = lerpf(from.y, to.y, ease(t, 0.55))
	rotation.y = atan2(to.x - from.x, to.z - from.z)
	_body.rotation.x = 0.0


func _leave() -> void:
	alive = false
	target = null
	var away := (position - hunting.player.position) * Vector3(1, 0, 1)
	if away.length() < 0.1:
		away = Vector3.FORWARD
	_from = position
	_to = position + away.normalized() * COMES_FROM + Vector3(0, 12.0, 0)
	hunting.noise.emit("wings", position, -10.0, 8.0)
	_start(State.LEAVING)


func _go_away() -> void:
	alive = false
	visible = false
	target = null
	_start(State.AWAY)


func startle() -> void:
	if state in [State.PECKING, State.COMING]:
		_leave()


func struck() -> void:
	alive = false
	target = null
	state = State.AWAY
	var t := create_tween()
	t.tween_property(_body, "rotation:z", 1.6, 0.2)
	t.tween_interval(0.3)
	t.tween_property(self, "scale", Vector3.ONE * 0.05, 0.2)
	t.tween_callback(func() -> void: visible = busy())
