class_name Camper
extends Node3D
## The camper's body and all its movement. Every frame it works out a target pose (walking,
## idling, or part-way through an action) and eases every joint toward it.
## The player is the woman modelled in tools/blender/make_camper.py (see Woman, which bends her
## bones), and the trader is the man from make_trader.py, moved the same way. Anyone given other
## `colors` has the simple body built here.

signal footstep(running: bool)

## Joint angles in radians. Forward is negative for arms and hips; knees and lean bend positive.
## ar/al = arm lift, er/el = elbow, or/ol = arm out to the side, yr/yl = arm across the body,
## hr/hl = hip, kr/kl = knee, lean/twist/roll = torso, nod/look = head, y = height,
## tool = which way the held tool points (0 = up, 1.57 = straight ahead).
const REST := {"ar": 0.0, "al": 0.0, "er": -0.15, "el": -0.15, "or": 0.0, "ol": 0.0, "yr": 0.0, "yl": 0.0,
		"hr": 0.0, "hl": 0.0, "kr": 0.0, "kl": 0.0, "lean": 0.0, "twist": 0.0, "roll": 0.0,
		"nod": 0.0, "look": 0.0, "y": 0.0, "tool": 0.3}

const CROUCH := {"hr": -1.25, "hl": -0.95, "kr": 2.1, "kl": 1.9, "y": -0.24}

## Each action: how long it takes, and poses at points through it (0 to 1).
## Joints a pose doesn't mention keep doing whatever walking or idling wants.
const ACTIONS := {
	"chop": {"time": 0.5, "keys": [
		[0.30, {"ar": -2.2, "er": -0.9, "al": -1.9, "el": -0.9, "yr": 0.2, "yl": -0.9, "twist": -0.75, "lean": -0.1, "tool": -1.2, "nod": -0.05}],
		[0.50, {"ar": -1.25, "er": -0.2, "al": -1.3, "el": -0.3, "yr": 0.5, "yl": -0.6, "twist": 0.55, "lean": 0.35, "tool": 1.5, "nod": 0.15, "y": -0.05}],
		[0.68, {"ar": -1.2, "er": -0.25, "al": -1.25, "el": -0.35, "yr": 0.5, "yl": -0.6, "twist": 0.45, "lean": 0.3, "tool": 1.45, "nod": 0.1, "y": -0.04}]]},
	"mine": {"time": 0.55, "keys": [
		[0.36, {"ar": -2.8, "er": -0.7, "al": -2.6, "el": -0.7, "yr": 0.4, "yl": -0.7, "lean": -0.25, "tool": -1.4, "nod": -0.2, "y": 0.04}],
		[0.52, {"ar": -0.95, "er": -0.2, "al": -0.95, "el": -0.25, "yr": 0.5, "yl": -0.7, "lean": 0.6, "tool": 1.9, "nod": 0.0, "y": -0.1, "kr": 0.4, "kl": 0.4, "hr": -0.25, "hl": -0.25}],
		[0.68, {"ar": -1.1, "er": -0.3, "al": -1.05, "el": -0.3, "yr": 0.5, "yl": -0.7, "lean": 0.5, "tool": 1.7, "y": -0.07}]]},
	"thrust": {"time": 0.45, "keys": [
		[0.32, {"ar": 0.7, "er": -1.7, "al": -0.9, "el": -0.5, "twist": -0.35, "lean": 0.05, "tool": 1.5, "hr": 0.25, "hl": -0.2, "y": -0.04}],
		[0.50, {"ar": -1.45, "er": -0.05, "al": 0.4, "el": -0.6, "twist": 0.6, "lean": 0.35, "tool": 1.55, "hr": 0.6, "hl": -0.65, "kl": 0.5, "y": -0.09}],
		[0.70, {"ar": -1.4, "er": -0.1, "al": 0.35, "el": -0.6, "twist": 0.5, "lean": 0.3, "tool": 1.55, "hr": 0.5, "hl": -0.5, "kl": 0.4, "y": -0.07}]]},
	"throw": {"time": 0.6, "keys": [
		[0.35, {"ar": -2.5, "er": -1.3, "al": -1.3, "el": -0.2, "twist": -0.7, "lean": -0.2, "tool": 1.35, "hr": 0.35, "hl": -0.3, "y": -0.03}],
		[0.52, {"ar": -1.5, "er": -0.05, "al": 0.4, "el": -0.6, "twist": 0.6, "lean": 0.4, "tool": 1.5, "hr": 0.5, "hl": -0.6, "kl": 0.5, "y": -0.08}],
		[0.75, {"ar": -0.8, "er": -0.2, "al": 0.3, "el": -0.5, "twist": 0.45, "lean": 0.3, "hr": 0.4, "hl": -0.4, "kl": 0.3, "y": -0.05}]]},
	"shoot": {"time": 0.65, "keys": [
		[0.18, {"ar": -1.5, "er": -0.05, "yr": 0.15, "al": -1.5, "el": -0.3, "yl": -0.7, "twist": 0.35, "tool": 0.0, "hr": 0.2, "hl": -0.2}],
		[0.46, {"ar": -1.55, "er": 0.0, "yr": 0.15, "al": -1.45, "el": -1.9, "yl": -0.3, "twist": 0.6, "lean": -0.08, "tool": 0.0, "hr": 0.25, "hl": -0.25, "y": -0.03}],
		[0.56, {"ar": -1.55, "er": 0.0, "yr": 0.15, "al": -1.2, "el": -1.6, "yl": 0.3, "ol": 0.6, "twist": 0.65, "tool": 0.15, "hr": 0.25, "hl": -0.25}],
		[0.80, {"ar": -1.3, "er": -0.2, "al": -0.7, "el": -0.9, "ol": 0.3, "twist": 0.3, "tool": 0.2}]]},
	"hurt": {"time": 0.5, "keys": [
		[0.20, {"ar": -0.9, "er": -1.2, "al": -0.9, "el": -1.2, "or": 0.7, "ol": 0.7, "lean": -0.45, "nod": -0.3, "y": -0.05}],
		[0.60, {"ar": -0.5, "er": -1.0, "al": -0.5, "el": -1.0, "or": 0.4, "ol": 0.4, "lean": 0.25, "nod": 0.2, "y": -0.08}]]},
	"pour": {"time": 0.8, "keys": [
		[0.25, {"ar": -1.25, "er": -0.35, "yr": 0.25, "lean": 0.2, "nod": 0.15, "tool": 0.4}],
		[0.45, {"ar": -1.2, "er": -0.3, "yr": 0.25, "lean": 0.3, "nod": 0.2, "tool": 1.15, "y": -0.04}],
		[0.80, {"ar": -1.2, "er": -0.3, "yr": 0.0, "lean": 0.3, "nod": 0.2, "tool": 1.2, "y": -0.04}]]},
	"cast": {"time": 0.7, "keys": [
		[0.38, {"ar": -2.3, "er": -1.0, "twist": -0.35, "lean": -0.15, "tool": -0.8, "nod": -0.1}],
		[0.58, {"ar": -1.3, "er": -0.15, "twist": 0.25, "lean": 0.25, "tool": 1.25}],
		[0.78, {"ar": -1.0, "er": -0.5, "lean": 0.1, "tool": 0.8}]]},
	"reel": {"time": 0.55, "keys": [
		[0.40, {"ar": -1.9, "er": -1.0, "al": -1.5, "el": -1.0, "yl": -0.8, "lean": -0.35, "tool": -0.35, "nod": -0.15, "y": 0.02}],
		[0.70, {"ar": -1.6, "er": -1.0, "al": -1.3, "el": -1.0, "yl": -0.8, "lean": -0.2, "tool": 0.0}]]},
	"pickup": {"time": 0.42, "keys": [
		[0.38, {"al": -0.75, "el": -0.1, "yl": -0.4, "ol": 0.0, "lean": 0.75, "nod": 0.1, "hr": -1.25, "hl": -0.95, "kr": 2.1, "kl": 1.9, "y": -0.24}],
		[0.62, {"al": -1.0, "el": -0.9, "yl": -0.5, "lean": 0.35, "hr": -0.6, "hl": -0.5, "kr": 1.1, "kl": 1.0, "y": -0.1}]]},
	"gather": {"time": 0.6, "keys": [
		[0.25, {"ar": -1.3, "er": -0.2, "al": -1.1, "el": -0.5, "yr": 0.4, "yl": -0.4, "lean": 0.4, "nod": 0.1, "y": -0.06, "tool": 0.9}],
		[0.50, {"ar": -1.0, "er": -0.7, "al": -1.35, "el": -0.2, "yr": 0.4, "yl": -0.4, "lean": 0.42, "nod": 0.1, "twist": 0.2, "y": -0.06, "tool": 0.9}],
		[0.75, {"ar": -0.7, "er": -1.4, "al": -0.8, "el": -1.4, "yl": -0.4, "lean": 0.1}]]},
	"drink": {"time": 1.15, "keys": [
		[0.25, {"ar": -0.8, "er": -0.1, "al": -0.8, "el": -0.1, "yr": 0.5, "yl": -0.5, "lean": 0.8, "nod": 0.15, "hr": -1.25, "hl": -0.95, "kr": 2.1, "kl": 1.9, "y": -0.24, "tool": 1.6}],
		[0.50, {"ar": -1.25, "er": -1.85, "al": -1.25, "el": -1.85, "yr": 0.9, "yl": -0.9, "lean": 0.1, "nod": -0.35, "hr": -1.25, "hl": -0.95, "kr": 2.1, "kl": 1.9, "y": -0.24, "tool": 0.6}],
		[0.80, {"ar": -1.35, "er": -1.9, "al": -1.35, "el": -1.9, "yr": 0.9, "yl": -0.9, "lean": 0.0, "nod": -0.5, "hr": -1.25, "hl": -0.95, "kr": 2.1, "kl": 1.9, "y": -0.24, "tool": 0.6}]]},
	"eat": {"time": 1.1, "keys": [
		[0.22, {"al": -1.10, "el": -1.85, "yl": -0.9, "nod": 0.12}],
		[0.36, {"al": -1.10, "el": -1.80, "yl": -0.9, "nod": -0.06}],
		[0.50, {"al": -1.10, "el": -1.88, "yl": -0.9, "nod": 0.12}],
		[0.64, {"al": -1.10, "el": -1.80, "yl": -0.9, "nod": -0.06}],
		[0.80, {"al": -1.05, "el": -1.85, "yl": -0.9, "nod": 0.10}]]},
	"potion": {"time": 1.45, "keys": [
		[0.16, {"al": -0.85, "el": -1.25, "yl": -0.6, "nod": 0.10}],
		[0.32, {"al": -1.35, "el": -1.75, "yl": -0.95, "nod": -0.05, "lean": -0.04}],
		[0.46, {"al": -1.62, "el": -1.70, "yl": -0.95, "nod": -0.42, "lean": -0.16}],
		[0.62, {"al": -1.68, "el": -1.70, "yl": -0.95, "nod": -0.50, "lean": -0.19}],
		[0.80, {"al": -1.66, "el": -1.70, "yl": -0.95, "nod": -0.46, "lean": -0.17}],
		[0.92, {"al": -0.70, "el": -1.30, "yl": -0.5, "nod": 0.10, "lean": 0.05}]]},
	"bandage": {"time": 1.8, "keys": [
		[0.14, {"ar": -0.75, "er": -1.05, "yr": 0.75, "or": 0.05, "nod": 0.38, "lean": 0.12, "look": -0.12}],
		[0.50, {"ar": -0.80, "er": -1.10, "yr": 0.75, "or": 0.05, "nod": 0.42, "lean": 0.14, "look": -0.16}],
		[0.86, {"ar": -0.75, "er": -1.05, "yr": 0.75, "or": 0.05, "nod": 0.38, "lean": 0.12, "look": -0.12}]]},
}

## One whole stride of one leg, as real legs do it: [how far through, hip, knee] in degrees, from the
## moment the foot lands. The knee gives as it takes the weight, straightens to push off, folds up
## to swing the foot through, then reaches out again. The other leg is half a stride behind.
const WALK_STRIDE: Array[Vector3] = [Vector3(0.00, -33, 7), Vector3(0.12, -27, 23), Vector3(0.30, -4, 12), Vector3(0.44, 16, 10),
		Vector3(0.54, 23, 27), Vector3(0.63, 10, 54), Vector3(0.74, -17, 68), Vector3(0.86, -36, 40), Vector3(0.95, -37, 12)]
const RUN_STRIDE: Array[Vector3] = [Vector3(0.00, -40, 24), Vector3(0.12, -30, 44), Vector3(0.24, -4, 36), Vector3(0.36, 26, 20),
		Vector3(0.45, 30, 44), Vector3(0.56, 10, 90), Vector3(0.68, -28, 112), Vector3(0.80, -58, 86), Vector3(0.91, -54, 42)]

const LEG_JOINTS: Array[String] = ["hr", "hl", "kr", "kl", "y"]

var model: PackedScene  # another body with the same bones, instead of the woman
var outfit := {}  # what she's wearing: part of the body -> item
var colors := {}  # clothes for the simple body; "hat" adds a straw hat and a moustache
var hand := Node3D.new()  # right hand, holds tools
var off_hand := Node3D.new()  # left hand, holds food
var forearm := Node3D.new()  # the right one, for a bandage to go round
var palm := Vector3.ZERO  # where the left hand is, seen from whatever `hand` hangs on
var winding := 0.0  # how far round the arm a bandage has gone
var tool_kind := ""  # "", "axe", "pickaxe", "spear", "bow" or "rod"
var holding_food := false
var fishing := false
var biting := false
var airborne := false
var rising := 0.0  # speed up or down while in the air

var _pose := REST.duplicate()
var _body := Node3D.new()
var _torso := Node3D.new()
var _head := Node3D.new()
var _eyes: Array[MeshInstance3D] = []
var _arm := {}  # "r" / "l" -> [shoulder, elbow]
var _leg := {}
var _stride := 0.0
var _run := 0.0  # 0 walking, 1 running, sliding between the two
var _time := 0.0
var _action := ""
var _progress := 0.0
var _blink := 2.0
var _glance := 0.0
var _glance_wait := 3.0
var _last_yaw := 0.0
var _turn := 0.0
var _woman: Woman
var _give := 0.0  # knees giving under her (up to about 1) and springing back, on every step and landing
var _give_speed := 0.0
var _was_going := 0.0


func wear(clothes: Dictionary) -> void:
	if clothes == outfit:
		return
	outfit = clothes
	if _woman and _woman.is_node_ready():
		_woman.wear(outfit)


func _ready() -> void:
	if colors.is_empty():
		_woman = Woman.new()
		if model:
			_woman.model = model
		add_child(_woman)
		_woman.add_child(hand)
		_woman.add_child(off_hand)
		_woman.add_child(forearm)
		_woman.wear(outfit)
		return
	var shirt := Make.mat(colors.get("shirt", Color(0.85, 0.36, 0.20)))
	var pants := Make.mat(colors.get("pants", Color(0.20, 0.28, 0.45)))
	var skin := Make.mat(Color(0.95, 0.72, 0.53))
	var hair := Make.mat(colors.get("hair", Color(0.30, 0.17, 0.09)))
	var boot := Make.mat(Color(0.28, 0.18, 0.12))
	var pack := Make.mat(colors.get("pack", Color(0.33, 0.45, 0.25)))
	var black := Make.mat(Color(0.08, 0.06, 0.06), 0.3)

	add_child(_body)
	_torso.position.y = 0.58
	_body.add_child(_torso)
	Make.part(_torso, Make.capsule(0.27, 0.68), shirt, Vector3(0, 0.26, 0))
	Make.part(_torso, Make.capsule(0.19, 0.5), pack, Vector3(0, 0.32, -0.3))
	Make.part(_torso, Make.cylinder(0.13, 0.13, 0.36, 10), Make.mat(Color(0.62, 0.42, 0.26)), Vector3(0, 0.58, -0.3), Vector3(0, 0, PI / 2))
	_head.position.y = 0.6
	_torso.add_child(_head)
	Make.part(_head, Make.sphere(0.31, 18), skin, Vector3(0, 0.2, 0))
	Make.part(_head, Make.sphere(0.33, 18), hair, Vector3(0, 0.29, -0.07), Vector3.ZERO, Vector3(1, 0.85, 1))
	for side in [-0.11, 0.11]:
		_eyes.append(Make.part(_head, Make.sphere(0.04, 8), black, Vector3(side, 0.21, 0.29)))

	if colors.has("hat"):
		var straw := Make.mat(colors["hat"])
		Make.part(_head, Make.cylinder(0.52, 0.56, 0.05, 18), straw, Vector3(0, 0.4, -0.02), Vector3(-0.08, 0, 0))
		Make.part(_head, Make.cylinder(0.22, 0.32, 0.24, 14), straw, Vector3(0, 0.52, -0.03), Vector3(-0.08, 0, 0))
		Make.part(_head, Make.cylinder(0.325, 0.33, 0.06, 14), Make.mat(Color(0.70, 0.22, 0.18)), Vector3(0, 0.44, -0.02), Vector3(-0.08, 0, 0))
		for side in [-1.0, 1.0]:
			Make.part(_head, Make.sphere(0.06, 8), hair, Vector3(side * 0.07, 0.1, 0.3), Vector3(0, 0, side * -0.35), Vector3(1.6, 0.75, 0.7))

	for key: String in ["r", "l"]:
		var side := -1.0 if key == "r" else 1.0
		var shoulder := Node3D.new()
		shoulder.position = Vector3(side * 0.33, 0.49, 0)
		_torso.add_child(shoulder)
		Make.part(shoulder, Make.capsule(0.09, 0.32), shirt, Vector3(0, -0.11, 0))
		var elbow := Node3D.new()
		elbow.position.y = -0.23
		shoulder.add_child(elbow)
		Make.part(elbow, Make.capsule(0.078, 0.29), shirt, Vector3(0, -0.1, 0))
		var palm := hand if key == "r" else off_hand
		palm.position.y = -0.24
		elbow.add_child(palm)
		Make.part(palm, Make.sphere(0.088, 8), skin)
		_arm[key] = [shoulder, elbow]

		var hip := Node3D.new()
		hip.position = Vector3(side * 0.13, 0.6, 0)
		_body.add_child(hip)
		Make.part(hip, Make.capsule(0.115, 0.36), pants, Vector3(0, -0.13, 0))
		var knee := Node3D.new()
		knee.position.y = -0.27
		hip.add_child(knee)
		Make.part(knee, Make.capsule(0.10, 0.32), pants, Vector3(0, -0.1, 0))
		Make.part(knee, Make.box(Vector3(0.2, 0.14, 0.32)), boot, Vector3(0, -0.26, 0.05))
		_leg[key] = [hip, knee]


## Coming down on her feet: `hard` is 1 for a whole jump.
func land(hard: float) -> void:
	_give_speed += 7.5 * hard


func play(action: String) -> void:
	_action = action
	_progress = 0.0


## The action being done, and how far through it is (0 to 1).
func doing() -> Array:
	return [_action, _progress]


func acting() -> bool:
	return _action != ""


## `speed` is 0 when still and about 1 at a normal walk.
func animate(delta: float, speed: float, running: bool, yaw: float) -> void:
	_time += delta
	_turn = lerpf(_turn, clampf(angle_difference(_last_yaw, yaw) / maxf(delta, 0.001), -8.0, 8.0), 1.0 - exp(-10.0 * delta))
	_last_yaw = yaw

	var target := _moving_pose(delta, speed, running)
	var snap := 16.0
	if _action != "":
		var before := _progress
		_progress += delta / float(ACTIONS[_action]["time"])
		if _action in ["chop", "mine", "thrust", "throw"]:
			var blow: float = ACTIONS[_action]["keys"][1][0]
			if before < blow and _progress >= blow:
				_give_speed += 2.6  # she feels the blow land
		if _progress >= 1.0:
			_action = ""
		else:
			target = _action_pose(target, speed)
			snap = 32.0
	var ease_ := 1.0 - exp(-snap * delta)
	# Easing would iron the bend out of quick steps, so moving legs follow almost at once.
	var quick := 1.0 - exp(-lerpf(snap, 75.0, clampf(speed, 0.0, 1.0)) * delta)
	var brisk := 1.0 - exp(-maxf(snap, lerpf(16.0, 26.0, clampf(speed, 0.0, 1.0))) * delta)
	for joint: String in _pose:
		_pose[joint] = lerpf(_pose[joint], target[joint], ease_ if airborne else quick if joint in LEG_JOINTS else brisk)
	if _woman:
		_blink -= delta
		if _blink < -0.13:
			_blink = randf_range(1.8, 4.5)
		_woman.bend(self, _springy(delta, speed), delta, clampf(speed, 0.0, 1.0), _blink < 0.0)
		return
	_apply()
	_blink_eyes(delta)


## The pose with some give in it: knees, back, arms and head soak up each step and landing, and bounce back.
func _springy(delta: float, speed: float) -> Dictionary:
	if _was_going > 0.5 and speed < 0.35:
		_give_speed += 2.0  # settles when she stops
		_was_going = 0.0
	_was_going = maxf(_was_going * (1.0 - delta), speed)
	for i in 2:
		var step := minf(delta, 0.05) / 2.0
		_give_speed += (-_give * 190.0 - _give_speed * 11.0) * step
		_give += _give_speed * step
	_give = clampf(_give, -0.35, 0.75)
	var p := _pose.duplicate()
	var bend := maxf(_give, 0.0) + minf(_give, 0.0) * 0.4
	for k: String in ["r", "l"]:
		p["h" + k] -= bend * 0.95
		p["k" + k] = maxf(p["k" + k] + bend * 1.75, 0.0)
		p["o" + k] += absf(_give) * 0.45
		if not (tool_kind != "" and k == "r") and _action == "":
			p["a" + k] += _give * 0.35
			p["e" + k] -= _give * 0.5
	p["lean"] += _give * 0.32
	p["nod"] += _give * 0.22
	return p


## In the air: knees up and arms out on the way up, legs reaching for the ground on the way down.
func _air_pose(p: Dictionary) -> void:
	var up := clampf(rising / 3.0, -1.0, 1.0) * 0.5 + 0.5
	p["hr"] = lerpf(-0.35, -1.05, up)
	p["kr"] = lerpf(0.55, 1.45, up)
	p["hl"] = lerpf(-0.10, 0.20, up)
	p["kl"] = lerpf(0.40, 1.00, up)
	p["lean"] = lerpf(0.16, 0.05, up)
	p["nod"] = lerpf(0.18, -0.12, up)
	p["twist"] = 0.0
	p["ol"] = lerpf(1.05, 0.65, up)
	p["al"] = lerpf(-0.35, -0.85, up)
	p["el"] = -0.7
	p["or"] = lerpf(0.65, 0.4, up)
	if tool_kind == "":
		p["or"] = p["ol"]
		p["ar"] = lerpf(-0.35, 0.35, up)
		p["er"] = -0.7


## The hip and knee, in radians, part-way through a stride.
static func _in_stride(keys: Array[Vector3], at: float) -> Vector2:
	var n := keys.size()
	var i := n - 1
	while i > 0 and keys[i].x > at:
		i -= 1
	var from := keys[i]
	var to := keys[(i + 1) % n]
	var before := keys[(i + n - 1) % n]
	var after := keys[(i + 2) % n]
	var t := (at - from.x) / (fposmod(to.x - from.x, 1.0))
	return Vector2(deg_to_rad(cubic_interpolate(from.y, to.y, before.y, after.y, t)),
			deg_to_rad(maxf(cubic_interpolate(from.z, to.z, before.z, after.z, t), 2.0)))


func _moving_pose(delta: float, speed: float, running: bool) -> Dictionary:
	var p := REST.duplicate()
	var go := clampf(speed, 0.0, 1.0)

	# Idle: breathing, small weight shifts and the odd look around.
	var still := 1.0 - go
	var breath := sin(_time * 2.1)
	_glance_wait -= delta
	if _glance_wait <= 0.0:
		_glance_wait = randf_range(1.6, 4.5)
		_glance = randf_range(-0.7, 0.7) if randf() < 0.65 else 0.0
	p["y"] = (breath * 0.008 - 0.008) * still
	p["look"] = _glance * still
	p["roll"] = sin(_time * 0.7) * (0.06 if _woman else 0.035) * still
	p["ar"] = breath * 0.04 * still
	p["al"] = -breath * 0.04 * still
	if _woman:  # never quite still: soft knees, and weight going from foot to foot
		var soft := (0.13 + sin(_time * 2.1 + 0.5) * 0.06) * still
		for k: String in ["r", "l"]:
			var lazy := soft + maxf(sin(_time * 0.7) * (1.0 if k == "l" else -1.0), 0.0) * 0.12 * still
			p["h" + k] = -lazy * 0.5
			p["k" + k] = lazy
		p["er"] = -0.28 + sin(_time * 2.1 - 0.6) * 0.05
		p["el"] = p["er"]
		p["twist"] = sin(_time * 0.7 + 0.8) * 0.05 * still
	p["or"] = 0.10 + breath * 0.02
	p["ol"] = 0.10 + breath * 0.02

	# Walking and running: opposite arms and legs, a hop in every step.
	var before := _stride
	_stride += speed * delta * (10.4 if not running else 8.0)
	if go > 0.3 and not airborne and floorf(before / PI + 0.5) != floorf(_stride / PI + 0.5):
		footstep.emit(running)
		_give_speed += 2.2 if running else 1.5
	var s := sin(_stride)
	var c := cos(_stride)
	_run = lerpf(_run, 1.0 if running else 0.0, 1.0 - exp(-9.0 * delta))
	var through := fposmod((_stride - PI / 2) / TAU, 1.0)  # since the right foot landed
	for k: String in ["r", "l"]:
		var at := through if k == "r" else fposmod(through + 0.5, 1.0)
		var leg := _in_stride(WALK_STRIDE, at).lerp(_in_stride(RUN_STRIDE, at), _run)
		p["h" + k] = p["h" + k] * still + leg.x * go
		p["k" + k] = p["k" + k] * still + leg.y * go
	if _woman:  # her hips follow her legs by themselves; running, she leaves the ground just before each foot lands
		p["y"] += sin(clampf((fposmod(through * 2.0, 1.0) - 0.68) / 0.32, 0.0, 1.0) * PI) * 0.13 * _run * go
	else:
		p["y"] += absf(c) * (0.07 if not running else 0.13) * go - 0.02 * go
	p["lean"] = (0.07 if not running else 0.26) * go
	p["twist"] = p["twist"] + s * (0.12 if not running else 0.2) * go
	p["nod"] = -p["lean"] * 0.6 + absf(s) * 0.04 * go
	p["roll"] += clampf(-_turn * 0.035, -0.2, 0.2) * go
	var swing := (0.6 if not running else 1.0) * go
	p["ar"] += s * swing
	p["al"] -= s * swing
	if _woman:  # shoulders dip and elbows swing with every step
		p["roll"] += s * 0.055 * go
		p["er"] -= maxf(-s, 0.0) * 0.55 * go
		p["el"] -= maxf(s, 0.0) * 0.55 * go
	if running:
		p["er"] = -1.45 + s * 0.2
		p["el"] = -1.45 - s * 0.2

	# Carrying things.
	if tool_kind != "":
		p["ar"] = -0.30 + s * swing * 0.35
		p["er"] = -0.95
		p["tool"] = 0.12 if tool_kind == "spear" else 0.35
		p["tool"] += absf(c) * 0.08 * go
		if tool_kind == "torch":  # held up and out, away from her face
			p.merge({"ar": -0.95 + s * swing * 0.12, "er": -0.95, "or": 0.32, "tool": 0.16 + sin(_time * 1.7) * 0.03 + absf(c) * 0.05 * go}, true)
	if holding_food:
		p["al"] = -0.35 - s * swing * 0.3
		p["el"] = -1.15
		p["yl"] = -0.2
	if fishing:
		var tug := sin(_time * 34.0) * 0.07 if biting else 0.0
		p.merge({"ar": -0.85 + tug, "er": -0.65, "al": -0.95 + tug, "el": -0.85, "yl": -0.95, "yr": 0.25,
				"lean": 0.08 if not biting else -0.12, "tool": 0.6 + sin(_time * 1.3) * 0.03 + tug * 2.0, "look": 0.0, "nod": 0.12}, true)
	if airborne and _woman:
		_air_pose(p)
	return p


func _action_pose(base: Dictionary, speed: float) -> Dictionary:
	# Find the two poses either side of now; the action starts and ends on the moving pose.
	var from := {}
	var to := {}
	var a := 0.0
	var b := 1.0
	for key: Array in ACTIONS[_action]["keys"]:
		if _progress < key[0]:
			b = key[0]
			to = key[1]
			break
		a = key[0]
		from = key[1]
	var t := smoothstep(a, b, _progress)
	var out := base.duplicate()
	var planted := 1.0 - clampf(speed, 0.0, 1.0)
	for joint: String in out:
		var v := lerpf(from.get(joint, base[joint]), to.get(joint, base[joint]), t)
		# Legs keep walking if you act on the move.
		out[joint] = lerpf(base[joint], v, planted) if joint in LEG_JOINTS else v
	return out


func _apply() -> void:
	_body.position.y = _pose["y"]
	_torso.rotation = Vector3(_pose["lean"], _pose["twist"], _pose["roll"])
	_head.rotation = Vector3(_pose["nod"], _pose["look"] - _pose["twist"] * 0.7, 0)
	for key: String in ["r", "l"]:
		var side := -1.0 if key == "r" else 1.0
		_arm[key][0].rotation = Vector3(_pose["a" + key], _pose["y" + key], side * _pose["o" + key])
		_arm[key][1].rotation.x = _pose["e" + key]
		_leg[key][0].rotation.x = _pose["h" + key]
		_leg[key][1].rotation.x = _pose["k" + key]
	# Keep the tool pointing where the pose says, whatever the arm is doing.
	hand.rotation.x = _pose["tool"] - _pose["ar"] - _pose["er"] - _pose["lean"]


func _blink_eyes(delta: float) -> void:
	_blink -= delta
	if _blink < -0.12:
		_blink = randf_range(1.8, 4.5)
	for eye in _eyes:
		eye.scale.y = 0.12 if _blink < 0.0 else 1.0
