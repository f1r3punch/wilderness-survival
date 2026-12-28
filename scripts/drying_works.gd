class_name DryingWorks
extends Node3D
## What hangs on a drying rack: it swings in the breeze, shrinks and darkens as it dries, and hops when it's hung up.
## On a fine day a robin comes to sit on top. It hops about, looks round, tugs at what hangs there, and flies off when
## the camper gets too close. The models are from Blender: tools/blender/make_drying.py.

enum Bird { AWAY, COMING, SITTING, LEAVING }

const PLACES := 5  # on each of the two poles
const APART := 0.27
const TOP := Vector3(0, 1.56, 0)
const LOW := Vector3(0, 0.936, 0.235)
const PERCH := 1.588  # the top of the upper pole
const DRY := {"meat": Color(0.44, 0.42, 0.36), "herb": Color(1.0, 0.76, 0.60)}  # what drying does to the colours
const TOO_CLOSE := 1.25

var rack: Structure
var player: Node3D  # set by the game; without her no bird comes
var fine := false  # daytime, outdoors and dry: set by the game
var bird := Bird.AWAY
var robin := Node3D.new()
var pegs: Array[Dictionary] = []  # {} or {"sort", "dry", "node", "paints", "swing", "speed", "pop"}
var _trunk := Node3D.new()  # all of it above the legs
var _head := MeshInstance3D.new()
var _legs := MeshInstance3D.new()
var _wings: Array[MeshInstance3D] = []
var _time := randf() * 9.0
var _wait := randf_range(1.5, 5.0)  # until it comes, or does something else
var _clock := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _hop := 1.0  # 0 to 1 along a hop
var _peck := 0.0
var _fluff := 0.0
var _squash := 0.0
var _look := Vector2.ZERO  # where the head turns: round, and tilted
var _faded := false


func _ready() -> void:
	for i in PLACES * 2:
		pegs.append({})
	_build_robin()
	_hang(true)


func _process(delta: float) -> void:
	_time += delta
	_hang(false)
	for i in pegs.size():
		var peg := pegs[i]
		if peg.is_empty():
			continue
		# A pendulum in a breeze that comes in puffs.
		var gust := (0.5 + 0.5 * sin(_time * 0.37 + rack.position.x)) * (1.0 if fine or rack.pot.wet else 0.35)
		peg["speed"] += (-34.0 * peg["swing"] + gust * 2.6 * sin(_time * 1.9 + i * 0.55)) * delta
		peg["speed"] *= exp(-1.5 * delta)
		peg["swing"] = clampf(peg["swing"] + peg["speed"] * delta, -0.7, 0.7)
		peg["pop"] = move_toward(peg["pop"], 1.0, delta * 2.4)
		var node: Node3D = peg["node"]
		node.rotation = Vector3(peg["swing"], 0, 0.05 * sin(_time * 1.3 + i * 1.9))
		var p: float = peg["pop"]
		var size := 1.0 + pow(1.0 - p, 2.0) * sin(p * 14.0) * 0.55 if p > 0.06 else p * 12.0
		node.scale = Vector3(1.0 - 0.20 * peg["dry"], 1.0 - 0.08 * peg["dry"], 1.0 - 0.20 * peg["dry"]) * maxf(size, 0.05)
	if rack.faded != _faded:
		_faded = rack.faded
		for peg in pegs:
			if not peg.is_empty():
				peg["node"].visible = not _faded
	_fly(delta)


## Keeps what hangs here the same as what's on the rack. Things stay in their place until they're taken.
func _hang(at_once: bool) -> void:
	for sort: String in DRY:
		var want: Array[float] = []
		for i in rack.pot.waiting.size():
			if (rack.pot.waiting[i] == "herb") == (sort == "herb"):
				want.append(rack.pot.part(i))
		for id: String in rack.pot.ready:
			if (id == "dried_herb") == (sort == "herb"):
				for i in int(rack.pot.ready[id]):
					want.append(1.0)
		want.sort()
		var have := pegs.filter(func(p: Dictionary) -> bool: return p.get("sort", "") == sort)
		have.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["dry"] < b["dry"])
		while have.size() > want.size():  # the driest was taken
			var gone: Dictionary = have.pop_back()
			gone["node"].queue_free()
			pegs[pegs.find(gone)] = {}
		while have.size() < want.size():  # something fresh was hung up
			var spot := pegs.find({})
			if spot < 0:
				break
			pegs[spot] = _new_peg(sort, spot, at_once)
			have.push_front(pegs[spot])
		for i in have.size():
			if have[i]["dry"] != want[i]:
				if want[i] >= 1.0 and have[i]["dry"] < 1.0 and not at_once:
					have[i]["pop"] = 0.12  # a happy little jump: it's ready
				have[i]["dry"] = want[i]
				for paint: StandardMaterial3D in have[i]["paints"]:
					paint.albedo_color = Color.WHITE.lerp(DRY[sort], want[i])


func _new_peg(sort: String, spot: int, at_once: bool) -> Dictionary:
	var node := Node3D.new()
	node.position = (TOP if spot < PLACES else LOW) + Vector3((spot % PLACES - (PLACES - 1) / 2.0) * APART, 0, 0)
	node.visible = not _faded
	add_child(node)
	var thing: Node3D
	if sort == "herb":  # upside down on a string
		thing = HeldTool.build("herb")
		thing.rotation = Vector3(0, spot * 1.7, PI)
		thing.position.y = -0.245
		var string := Make.mat(Color(0.80, 0.68, 0.46))
		Make.part(node, Make.cylinder(0.006, 0.006, 0.18, 5), string, Vector3(0, -0.10, 0))
		var loop := TorusMesh.new()
		loop.inner_radius = 0.034
		loop.outer_radius = 0.046
		loop.rings = 14
		loop.ring_segments = 6
		Make.part(node, loop, string, Vector3.ZERO, Vector3(0, 0, PI / 2.0))
	else:
		thing = HeldTool.build("rack_meat")
		thing.rotation.y = PI if spot % 3 == 1 else 0.0
	node.add_child(thing)
	var paints: Array[StandardMaterial3D] = []
	for mi: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var paint := mi.mesh.surface_get_material(s).duplicate() as StandardMaterial3D
			mi.set_surface_override_material(s, paint)
			paints.append(paint)
	return {"sort": sort, "dry": 0.0, "node": node, "paints": paints, "swing": 0.0 if at_once else 0.25, "speed": 0.0 if at_once else 2.2, "pop": 1.0 if at_once else 0.0}


func _build_robin() -> void:
	add_child(robin)
	robin.visible = false
	robin.scale = Vector3.ONE * 1.2
	robin.add_child(_trunk)
	_legs.mesh = HeldTool.mesh("robin_legs")
	robin.add_child(_legs)
	var body := MeshInstance3D.new()
	body.mesh = HeldTool.mesh("robin_body")
	_trunk.add_child(body)
	_head.mesh = HeldTool.mesh("robin_head")
	_head.position = Vector3(0, 0.168, 0.046)
	_trunk.add_child(_head)
	for side: float in [1.0, -1.0]:
		var wing := MeshInstance3D.new()
		wing.mesh = HeldTool.mesh("robin_wing_left" if side > 0.0 else "robin_wing_right")
		wing.position = Vector3(side * 0.056, 0.138, 0.026)
		_trunk.add_child(wing)
		_wings.append(wing)


func _start(new: Bird) -> void:
	bird = new
	_clock = 0.0


func _distance() -> float:
	var d := player.global_position - global_position
	return Vector2(d.x, d.z).length()


func _fly(delta: float) -> void:
	if player == null:
		return
	_clock += delta
	var welcome: bool = fine and not rack.pot.is_empty()
	var scared: bool = _distance() < (3.2 if player.running else TOO_CLOSE)
	match bird:
		Bird.AWAY:
			_wait -= delta
			if _wait <= 0.0 and welcome and _distance() > TOO_CLOSE + 0.5:
				_to = Vector3([-0.55, -0.14, 0.14, 0.55].pick_random(), PERCH, 0)
				_from = _to + Vector3.FORWARD.rotated(Vector3.UP, randf_range(-1.3, 1.3)) * 11.0 + Vector3(0, 5.5, 0)
				robin.visible = true
				_start(Bird.COMING)
			return
		Bird.COMING:
			var t := minf(_clock / 1.7, 1.0)
			_glide(t, ease(t, 0.5))
			if t >= 1.0:
				_squash = 1.0
				_hop = 1.0
				_wait = 0.7
				_nudge(_to.x, 1.6)
				robin.rotation.y = randf_range(-0.7, 0.7)
				_look = Vector2.ZERO
				_start(Bird.SITTING)
		Bird.SITTING:
			_sit(delta)
			if scared or not welcome:
				_from = robin.position
				var away := Vector3.FORWARD
				if player.global_position != global_position:
					away = global_basis.inverse() * ((global_position - player.global_position) * Vector3(1, 0, 1)).normalized()
				_to = _from + away.rotated(Vector3.UP, randf_range(-0.6, 0.6)) * 13.0 + Vector3(0, 7.0, 0)
				_nudge(_from.x, 1.4)
				_start(Bird.LEAVING)
		Bird.LEAVING:
			var t := minf(_clock / 1.9, 1.0)
			_glide(t, ease(t, 0.7))
			if t >= 1.0:
				robin.visible = false
				_wait = randf_range(7.0, 15.0)
				_start(Bird.AWAY)
	_pose(delta)


func _glide(t: float, high: float) -> void:
	robin.position = _from.lerp(_to, t)
	robin.position.y = lerpf(_from.y, _to.y, high) + 0.05 * sin(_clock * 13.0) * sin(t * PI)
	robin.rotation.y = atan2(_to.x - _from.x, _to.z - _from.z)


## Hops along the pole, looks round, fluffs itself up, or bends down to tug at what hangs under it.
func _sit(delta: float) -> void:
	_peck = maxf(_peck - delta * 1.6, 0.0)
	_fluff = maxf(_fluff - delta * 0.9, 0.0)
	if _hop < 1.0:
		_hop = minf(_hop + delta * 4.6, 1.0)
		robin.position = _from.lerp(_to, _hop) + Vector3(0, 0.085 * sin(_hop * PI), 0)
		if _hop >= 1.0:
			_squash = 0.7
	_wait -= delta
	if _wait > 0.0 or _hop < 1.0:
		return
	_wait = randf_range(0.35, 1.3)
	match randi() % 6:
		0, 1:
			_from = robin.position
			var step := randf_range(0.12, 0.24) * (1.0 if randf() < 0.5 else -1.0)
			if absf(_from.x + step) > 0.62:
				step = -step
			_to = Vector3(_from.x + step, PERCH, 0)
			_hop = 0.0
			robin.rotation.y = signf(step) * randf_range(0.7, 1.2)
		2:
			_peck = 1.0
			_wait = 0.9
			_nudge(robin.position.x, 1.9)
		3:
			_fluff = 1.0
			_wait = 1.3
		_:
			_look = Vector2(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5))


## Sets what hangs near there swinging.
func _nudge(x: float, hard: float) -> void:
	for i in PLACES:
		if not pegs[i].is_empty():
			pegs[i]["speed"] += hard * maxf(1.0 - absf(pegs[i]["node"].position.x - x) / 0.45, 0.0)


func _pose(delta: float) -> void:
	var flying := bird != Bird.SITTING
	_squash = maxf(_squash - delta * 4.0, 0.0)
	var dip := sin(_squash * PI) * 0.18
	var bob := 0.012 * sin(_time * 3.1)
	var puff := sin(_fluff * PI) * (0.16 + 0.03 * sin(_time * 48.0))
	_trunk.scale = Vector3(1.0 + dip * 0.6 + puff, 1.0 - dip + bob + puff * 0.6, 1.0 + dip * 0.6 + puff)
	var bend := sin(_peck * PI) * (0.85 + 0.12 * sin(_peck * 26.0))
	_trunk.rotation.x = lerp_angle(_trunk.rotation.x, 0.25 if flying else bend, 1.0 - exp(-22.0 * delta))
	_legs.visible = not flying or _clock < 0.15 or (bird == Bird.COMING and _clock > 1.4)
	var aim := Vector3(0, 0, 0) if flying else Vector3(bend * 0.5, _look.x, _look.y)
	_head.rotation = _head.rotation.lerp(aim, 1.0 - exp(-19.0 * delta))
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var open := flying or _hop < 0.7
		var beat := sin(_time * (38.0 if flying else 52.0)) * (0.95 if flying else 0.5) + 0.15
		var folded := Basis(Vector3.UP, side * 1.42) * Basis(Vector3.RIGHT, 1.25)
		_wings[i].basis = Basis(Vector3.BACK, side * beat) if open else folded
