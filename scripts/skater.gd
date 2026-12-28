class_name Skater
extends RefCounted
## How she moves on ice skates. Going forwards she pushes off to the side with one leg while she glides on the bent knee
## of the other, crosses her feet over in bends, and stops by turning both blades sideways. Backwards she keeps both
## blades on the ice and cuts a C with one after the other. Pushing against the way she goes brakes her to a
## standstill first. A jump turns her half round. Player moves by this and Camper gets its poses from it.

signal pushed(side: String)
signal braked  # the blades turned sideways
signal landed

const CRUISE := 5.0  # metres a second
const FAST := 8.8
const BACKWARDS := 0.82  # of that
const PUSH := 5.2  # metres a second faster, every second, on average
const BRAKE := 10.0
const GRIP := 11.0  # how hard the edges can hold her in a bend
const LEAP := 4.1
const SPIN := 0.42  # seconds for the half turn
const PAUSE := 0.16  # stands still this long before setting off the other way
const BLADE := 0.060  # how high the blades lift her

var on := false:
	set(now):
		if now and not on:
			_fresh = true
			back = false
			braking = false
			_spin = 1.0
			_effort = 0.0
		on = now
var back := false  # going backwards
var braking := false
var much := 0.0  # how far into skating she is, 0 to 1
var brake := 0.0  # how far her blades are turned
var speed := 0.0
var bend := 0.0  # how fast she's turning, radians a second to her left
var down := {"r": true, "l": true}  # which blades are on the ice
var _fresh := true
var _side := 1.0  # the way she turns to stop or spin
var _halt := 0.0
var _effort := 0.0  # 1 while she's pushing along, 0 gliding
var _phase := 0.0
var _way := 0.0  # where she's heading
var _facing := 0.0
var _spin := 1.0
var _fast := 0.0
var _time := 0.0


## Her speed over the ice a moment later. `dir` is where the player wants to go.
func move(v: Vector2, dir: Vector2, fast: bool, delta: float, scale: float, grounded: bool) -> Vector2:
	_time += delta
	speed = v.length()
	var wants := dir.length() > 0.1
	var top := lerpf(CRUISE, FAST, 1.0 if fast else 0.0) * (BACKWARDS if back else 1.0) * scale * Tuning.num("skate_speed") * clampf(dir.length(), 0.35, 1.0)
	_fast = lerpf(_fast, 1.0 if fast and wants else 0.0, 1.0 - exp(-3.0 * delta))
	_halt = maxf(_halt - delta, 0.0)
	var turned := 0.0
	if not grounded:
		return v  # nothing to push against up there
	var against := wants and speed > 0.05 and v.normalized().dot(dir.normalized()) < (0.0 if braking else -0.35)
	if against and not braking and speed > 0.5:
		_side = 1.0 if randf() < 0.5 else -1.0
		if speed > 2.0:
			braked.emit()
	if against:
		braking = true
		speed = maxf(speed - BRAKE * lerpf(0.35, 1.0, brake) * delta, 0.0)
		v = v.normalized() * speed
		if speed < 0.12:
			v = Vector2.ZERO
			braking = false
			_halt = PAUSE
	else:
		braking = false
		if _halt > 0.0:
			v = Vector2.ZERO
		elif wants and speed < 0.3:
			v = v.move_toward(dir.normalized() * 0.32, 4.0 * delta)
		elif wants:
			var from := v.angle()
			turned = clampf(angle_difference(from, dir.angle()), -1.0, 1.0) * delta * minf(GRIP / maxf(speed, 1.0), 3.4)
			if absf(turned) > absf(angle_difference(from, dir.angle())):
				turned = angle_difference(from, dir.angle())
			if speed < top:
				speed = minf(speed + PUSH * (0.4 + 1.2 * _shove()) * (1.15 - 0.75 * pow(speed / top, 2.0)) * delta, top)
			else:
				speed = maxf(speed - 1.6 * delta, top)
			speed -= absf(turned) * 0.35 * speed / 6.0
			v = Vector2.from_angle(from + turned) * speed
		else:
			v = v.move_toward(Vector2.ZERO, (0.30 + 0.07 * speed) * delta)  # glides on and on
	speed = v.length()
	bend = lerpf(bend, -turned / maxf(delta, 0.001), 1.0 - exp(-7.0 * delta))  # angles of a Vector2 go the other way round
	var works := 1.0 if wants and not braking and _halt <= 0.0 else 0.0
	_effort = move_toward(_effort, works, delta * (3.5 if works > 0.0 else 2.0))
	if _effort > 0.05:
		var before := _phase
		_phase += delta / lerpf(1.45, 0.92, clampf(speed / FAST, 0.0, 1.0)) * (0.85 if back else 1.0)
		for k: String in ["r", "l"]:
			var starts := 0.27 if k == "r" else 0.77
			if works > 0.0 and floorf(before - starts) != floorf(_phase - starts):
				pushed.emit(k)
	return v


## How hard she's pushing at this moment of the stroke.
func _shove() -> float:
	return pow(sin(PI * fposmod(_phase * 2.0 - 0.45, 1.0)), 2.0)


## Off the ice, turning half round.
func leap() -> void:
	back = not back
	_side = 1.0 if randf() < 0.5 else -1.0
	_spin = 0.0
	braking = false


func touch_down() -> void:
	_spin = 1.0
	landed.emit()


## Which way her body faces.
func face(yaw: float, v: Vector2, dir: Vector2, delta: float) -> float:
	if _fresh:
		_fresh = false
		_facing = yaw
		_way = yaw
	if v.length() > 0.35:
		_way = atan2(v.x, v.y)
	elif dir.length() > 0.1 and _halt <= 0.0 and not braking:
		_way = atan2(dir.x, dir.y)
	brake = lerpf(brake, 1.0 if braking and speed > 0.3 else 0.0, 1.0 - exp(-(13.0 if braking else 6.0) * delta))
	if _spin < 1.0:
		if _spin == 0.0:
			_facing += _side * PI  # where she'll face when she comes down
		_spin = minf(_spin + delta / SPIN, 1.0)
	_facing = lerp_angle(_facing, _way + (PI if back else 0.0), 1.0 - exp(-9.0 * delta))
	return _facing - _side * PI * (1.0 - smoothstep(0.0, 1.0, _spin)) + _side * 1.35 * brake


## How her whole body leans: into a bend, and away from where she's sliding when she stops.
func lean() -> float:
	var into := clampf(bend * speed / 9.8 * 0.72, -0.44, 0.44) * (-1.0 if back else 1.0)
	return -into * (1.0 - brake) - _side * 0.34 * brake * clampf(speed / 4.0, 0.25, 1.0)


# ---- the poses

## Puts a foot `out` to the side, `ahead` and `under` her hip. Ankles, in metres.
func _foot(p: Dictionary, k: String, out: float, ahead: float, under: float, toe: float, sway: float) -> void:
	var side := -1.0 if k == "r" else 1.0
	var leg := Camper.bent(ahead, Vector2(out, under).length())
	p["h" + k] = lerpf(p["h" + k], leg.x, much)
	p["k" + k] = lerpf(p["k" + k], leg.y, much)
	p["w" + k] = (atan2(out, under) - 0.025 + side * sway / 0.845) * much
	p["t" + k] = toe * much


func shape(p: Dictionary, who: Camper) -> void:
	if much <= 0.0:
		return
	var pace := clampf(speed / FAST, 0.0, 1.0)
	var moving := smoothstep(0.1, 1.2, speed)
	var turn := clampf(bend / 1.3, -1.0, 1.0)
	var works := _effort * moving
	var breath := sin(_time * 2.0)
	# Gliding: both knees soft, one foot a little ahead, arms a bit out.
	var deep := lerpf(0.80, lerpf(0.745, 0.70, pace), moving)
	var feet := {}
	for k: String in ["r", "l"]:
		var lead := 0.07 if k == "l" else -0.05
		feet[k] = [lerpf(0.05, 0.015, moving), lead, deep, 0.05]
	var sway := 0.02 * sin(_time * 0.9) * moving
	var upper := {"lean": lerpf(0.06, 0.30, moving) + breath * 0.01, "twist": 0.05 * sin(_time * 0.9), "roll": 0.0, "nod": -0.22 * moving, "look": turn * 0.35 * moving,
			"ar": -0.18 + 0.05 * breath, "al": -0.22 - 0.05 * breath, "er": -0.55, "el": -0.60, "or": lerpf(0.22, 0.46, moving), "ol": lerpf(0.22, 0.44, moving), "yr": 0.0, "yl": 0.0}
	down = {"r": true, "l": true}
	if works > 0.0:
		var stride := _backward(pace) if back else _forward(pace, turn)
		for k: String in ["r", "l"]:
			for i in 4:
				feet[k][i] = lerpf(feet[k][i], stride[k][i], works)
			down[k] = works < 0.5 or stride[k][4]
		sway = lerpf(sway, stride["sway"], works)
		for joint: String in upper:
			upper[joint] = lerpf(upper[joint], stride["upper"][joint], works)
	if brake > 0.01:
		# Sideways on bent knees, the blades side by side, shoulders still facing where she was going.
		var hold := {"r": [0.08, 0.075 * _side, 0.64, 0.0], "l": [0.08, -0.075 * _side, 0.64, 0.0]}
		for k: String in ["r", "l"]:
			for i in 4:
				feet[k][i] = lerpf(feet[k][i], hold[k][i], brake)
		sway = lerpf(sway, 0.0, brake)
		var still := {"lean": 0.42, "twist": -0.62 * _side, "roll": 0.10 * _side, "nod": -0.30, "look": -0.30 * _side, "ar": -0.55, "al": -0.55, "er": -0.75, "el": -0.75, "or": 0.80, "ol": 0.80, "yr": 0.0, "yl": 0.0}
		for joint: String in upper:
			upper[joint] = lerpf(upper[joint], still[joint], brake)
	if who.airborne:
		_foot(p, "r", 0.03, 0.03, 0.70, 0.0, 0.0)  # legs together and arms drawn in, to spin
		_foot(p, "l", 0.03, -0.06, 0.62, 0.0, 0.0)
		upper.merge({"lean": 0.08, "nod": -0.05, "twist": 0.45 * _side * (1.0 - _spin), "ar": -0.75, "al": -0.75, "er": -1.55, "el": -1.55, "or": 0.22, "ol": 0.22, "yr": 0.45, "yl": -0.45, "roll": 0.0, "look": 0.5 * _side * (1.0 - _spin)}, true)
		sway = 0.0
		down = {"r": false, "l": false}
	else:
		for k: String in ["r", "l"]:
			_foot(p, k, feet[k][0], feet[k][1], feet[k][2], feet[k][3], sway)
	p["x"] = lerpf(p["x"], sway, much)
	for joint: String in ["in", "toes", "sink", "z", "fr", "fl", "y"]:
		p[joint] = lerpf(p[joint], 0.0, much)
	for joint: String in upper:
		if (who.tool_kind != "" and joint in ["ar", "er", "or", "yr"]) or (who.holding_food and joint in ["al", "el", "ol", "yl"]):
			continue
		p[joint] = lerpf(p[joint], upper[joint], much)


## The forward stride. For each foot: [out, ahead, under, toe out, is it on the ice].
func _forward(pace: float, turn: float) -> Dictionary:
	var out := {}
	var low := lerpf(0.715, 0.635, pace)
	var wide := lerpf(0.32, 0.45, pace)
	var arms := lerpf(0.45, 0.85, pace)
	var upper := {"lean": lerpf(0.40, 0.72, pace), "nod": -lerpf(0.28, 0.52, pace), "look": turn * 0.4}
	for k: String in ["r", "l"]:
		var side := -1.0 if k == "r" else 1.0
		var u := fposmod(_phase + (0.0 if k == "r" else 0.5), 1.0)
		var inner := maxf(turn * side, 0.0)  # this foot is on the inside of the bend
		var outer := maxf(-turn * side, 0.0)
		# Out to the side to push, or in a bend, the inside foot pushes away under her.
		var far := lerpf(wide, -0.20, inner)
		var lands := lerpf(-0.035, -0.17, outer)  # and the outside one steps over it
		var x := Camper._through(u, [[0.0, lands], [0.10, lerpf(-0.035, lands, 0.6)], [0.27, 0.01], [0.54, far], [0.70, lerpf(far, 0.0, 0.35)], [1.0, lands]])
		var z := Camper._through(u, [[0.0, 0.10 + 0.05 * outer], [0.27, 0.03], [0.54, -0.20 - 0.10 * inner], [0.68, -0.30], [1.0, 0.10 + 0.05 * outer]])
		var y := Camper._through(u, [[0.0, 0.0], [0.53, 0.0], [0.68, 0.13 + 0.05 * pace], [0.88, 0.06], [1.0, 0.0]])
		var under := low + 0.02 * sin(TAU * 2.0 * _phase)
		var toe := Camper._through(u, [[0.0, 0.06], [0.25, 0.10], [0.50, 0.58], [0.72, 0.35], [1.0, 0.06]]) * (1.0 - inner)
		out[k] = [x, z, under - y, toe, u < 0.55 or u > 0.985]
		var ahead := -cos(TAU * (u - 0.02))  # 1 when this leg has pushed right back: the arm on the same side is in front then
		upper["a" + k] = -0.12 - arms * ahead
		upper["e" + k] = -0.75 - 0.45 * ahead
		upper["o" + k] = 0.22 + 0.16 * (1.0 - ahead) * 0.5
		upper["y" + k] = -side * 0.42 * maxf(ahead, 0.0)
	var over := sin(TAU * (_phase - 0.02))  # 1 while the right foot carries her
	out["sway"] = -0.065 * over
	upper["roll"] = 0.09 * over
	upper["twist"] = 0.20 * cos(TAU * _phase)
	out["upper"] = upper
	return out


## Backwards: she sits low and upright, and each blade in turn cuts a C, out and forward, never leaving the ice.
func _backward(pace: float) -> Dictionary:
	var out := {}
	var low := lerpf(0.69, 0.63, pace)
	var glance := smoothstep(0.55, 0.85, sin(_time * 0.8))  # a look over her shoulder now and then
	var upper := {"lean": 0.24, "nod": -0.14, "look": -0.95 * glance, "yr": 0.12, "yl": -0.12}
	for k: String in ["r", "l"]:
		var u := fposmod(_phase + (0.0 if k == "r" else 0.5), 1.0)
		var c := Camper._through(u, [[0.0, 0.0], [0.24, 0.0], [0.50, 1.0], [0.78, 0.0], [1.0, 0.0]])
		var z := Camper._through(u, [[0.0, -0.04], [0.22, -0.08], [0.44, 0.10], [0.60, 0.20], [0.82, 0.03], [1.0, -0.04]])
		var toe := Camper._through(u, [[0.0, 0.0], [0.26, -0.50], [0.48, -0.10], [0.62, 0.34], [0.86, 0.0], [1.0, 0.0]])
		out[k] = [0.03 + lerpf(0.24, 0.32, pace) * c, z, low, toe, true]
		var ahead := -cos(TAU * (u - 0.05))
		upper["a" + k] = -0.42 - 0.20 * ahead
		upper["e" + k] = -0.85
		upper["o" + k] = 0.48
	var over := sin(TAU * (_phase + 0.02))
	out["sway"] = 0.05 * over
	upper["roll"] = -0.05 * over
	upper["twist"] = 0.16 * cos(TAU * _phase) - 0.35 * glance
	out["upper"] = upper
	return out
