class_name Pastimes
extends RefCounted
## What she does with herself when there's nothing to do. Standing about, she looks round, scratches, stretches,
## plays with her hair. On a log by the fire she toasts marshmallows and makes s'mores, or in winter warms her hands
## and rubs them together. It's all for show: it uses nothing up, and stops the moment she has something better to do.
##
## A habit is a stretch of time with poses in it (the joints are Camper's, see there) and places for her hands, which
## Woman.bend reaches for. A place is on a bone, given where it would be if she stood straight, or in the open
## when the bone is "".

signal nibbled  # she took a bite of her s'more

const HABITS := {"look": 4.2, "far": 3.6, "head": 2.9, "arm": 2.7, "hip": 2.6, "neck": 2.4, "tail": 3.4, "stretch": 3.3, "nails": 3.8, "kick": 2.6, "crick": 3.0, "straps": 2.4}  # and how long each takes
const EMPTY_HANDS: Array[String] = ["tail", "stretch", "nails", "straps"]  # not with a tool in her hand
const REST := [4.5, 10.0]  # seconds of nothing between two of them

# Making a s'more, in seconds from the start.
const TOASTED := 9.0
const BUILT := 12.6
const EATEN := 18.6
const SMORE := 21.0
const BITES := [13.7, 15.2, 16.7]
const TIP := Vector3(0.05, 0.60, 1.56)  # over the edge of the flames, from where she sits
const WARMING := 12.5  # seconds with her hands held out, then rubbing them, then blowing into them

var fire := true  # is it burning?
var winter := false
var now := ""  # what she's doing, or ""
var at := 0.0  # seconds into it
var _much := 0.0  # how far into it she is, 0 to 1
var _wait := 6.0
var _last := ""
var _hands := {}  # side -> where it goes now
var _leans := {}  # the same, while she's sitting down or getting up
var _stick: MeshInstance3D
var _sweet: MeshInstance3D  # the marshmallow
var _sweet_paint: StandardMaterial3D
var _under: Node3D  # the cracker with chocolate on it
var _over: Node3D  # and the one that goes on top
var _bites := 0


## Moves on. `idle` is whether she's standing or sitting with nothing to do.
func think(who: Camper, delta: float, idle: bool) -> void:
	if not idle:
		_much = move_toward(_much, 0.0, delta * 6.0)
		if _much <= 0.0:
			now = ""
			_wait = randf_range(REST[0], REST[1]) if not who.sitting else 1.0
		return
	if now == "":
		_wait -= delta
		if _wait <= 0.0:
			start(_choose(who))
		return
	at += delta
	var long := length()
	_much = minf(smoothstep(0.0, 0.40, at), smoothstep(long, long - 0.45, at))
	if now == "smore":
		for i in BITES.size():
			if at >= BITES[i] and _bites <= i:
				_bites = i + 1
				nibbled.emit()
	if at >= long:
		now = ""
		_much = 0.0
		_wait = randf_range(2.5, 6.0) if who.sitting else randf_range(REST[0], REST[1])


func start(what: String) -> void:
	now = what
	_last = what
	at = 0.0
	_bites = 0


func length() -> float:
	return SMORE if now == "smore" else WARMING if now == "warm" else float(HABITS.get(now, 5.0))


func _choose(who: Camper) -> String:
	if who.sitting:
		return "warm" if winter and fire else "smore" if fire and not winter else "nails"
	var can: Array = HABITS.keys().filter(func(h: String) -> bool:
		return h != _last and not (who.tool_kind != "" and h in EMPTY_HANDS) and not (h == "straps" and not who.outfit.has("back")) and not (h == "tail" and who.model != null))
	return can[randi() % can.size()]


## In at `a`, there from `b` to `c`, out again by `d`.
static func over(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))


func _hand(side: String, bone: String, where: Vector3, much: float, more := {}) -> void:
	var out := {"bone": bone, "at": where, "much": clampf(much, 0.0, 1.0) * _much, "fist": 0.25}
	out.merge(more, true)
	_hands[side] = out


## A flat hand: which way its fingers point and which way its palm looks.
static func flat(fingers: Vector3, palm: Vector3, fist := 0.10) -> Dictionary:
	return {"fingers": fingers.normalized(), "palm": palm.normalized(), "fist": fist}


## Sitting down or getting up: a hand on the log behind her, or both on her knees.
func lean_on(t: float, rises: bool) -> void:
	_leans = {}
	if rises:
		for k: String in ["r", "l"]:
			var side := -1.0 if k == "r" else 1.0
			_leans[k] = {"bone": "leg_" + k, "at": Vector3(side * 0.100, 0.590, 0.105), "much": over(1.0 - t, 0.0, 0.16, 0.45, 0.72), "fist": 0.20, "shaft": Vector3(-side, 0.15, 0.1), "elbow": Vector3(side * 0.9, -0.6, -0.4)}
	else:
		_leans["l"] = {"bone": "hips", "at": Vector3(0.235, 0.895, -0.060), "much": over(t, 0.15, 0.50, 0.86, 1.0), "fist": 0.20, "shaft": Vector3(0.3, 0.0, 1.0), "elbow": Vector3(0.6, -0.2, -1.0)}
		_leans["r"] = {"bone": "leg_r", "at": Vector3(-0.100, 0.600, 0.100), "much": over(t, 0.20, 0.55, 0.88, 1.0), "fist": 0.20, "shaft": Vector3(1.0, 0.15, 0.1), "elbow": Vector3(-0.9, -0.6, -0.4)}


## Changes the pose she'd otherwise have.
func shape(p: Dictionary, time: float) -> void:
	_hands = _leans
	_leans = {}
	if _much <= 0.0:
		return
	var to := {}
	var t := at
	match now:
		"look":  # over one shoulder, then the other
			var left := over(t, 0.2, 0.9, 1.7, 2.3)
			var right := over(t, 1.9, 2.6, 3.4, 4.0)
			to = {"look": (left - right) * 0.95, "twist": (left - right) * 0.34, "nod": -0.05 - 0.05 * sin(t * 2.0), "x": (left - right) * -0.03}
		"far":  # shading her eyes
			var scan := sin((t - 0.6) * 1.7) * 0.55
			to = {"look": scan, "twist": scan * 0.35, "nod": -0.06, "lean": 0.07, "z": 0.02, "fr": -0.10, "fl": 0.10}
			_hand("l", "head", Vector3(0.045, 1.625, 0.150), over(t, 0.1, 0.6, 3.0, 3.5), flat(Vector3(-0.92, 0.16, 0.10), Vector3(-0.1, -0.95, -0.25)))
		"head":  # scratching it, puzzled
			var rub := sin(t * 21.0) * over(t, 0.5, 0.7, 2.1, 2.3)
			to = {"nod": 0.10, "look": -0.20, "roll": 0.05}
			_hand("l", "head", Vector3(0.100 + rub * 0.008, 1.662 + rub * 0.017, -0.010), over(t, 0.1, 0.55, 2.2, 2.7), {"shaft": Vector3(0.2, 0.3, 1.0), "elbow": Vector3(1.0, -0.15, -0.1), "fist": 0.55 + rub * 0.12})
		"arm":  # an itch on her right arm
			var rub := sin(t * 19.0) * over(t, 0.5, 0.7, 2.0, 2.2)
			to = {"ar": -0.62, "er": -0.95, "yr": 0.35, "nod": 0.32, "look": -0.32, "lean": 0.05}
			_hand("l", "elbow_r", Vector3(-0.132, 1.000 + rub * 0.030, 0.034), over(t, 0.2, 0.6, 2.1, 2.5), {"shaft": Vector3(0.9, 0.2, 0.4), "fist": 0.5 + rub * 0.10})
		"hip":  # and one on her leg
			var rub := sin(t * 20.0) * over(t, 0.5, 0.7, 1.9, 2.1)
			to = {"lean": 0.36, "roll": -0.10, "twist": 0.10, "nod": 0.22, "look": 0.30, "sink": 0.05, "fl": -0.02, "fr": 0.05}
			_hand("l", "leg_l", Vector3(0.190, 0.700 + rub * 0.032, 0.030), over(t, 0.1, 0.55, 2.0, 2.4), {"shaft": Vector3(0.2, 0.2, 1.0), "fist": 0.5 + rub * 0.10})
		"neck":  # something bit her!
			var slap := smoothstep(0.35, 0.47, t)
			var see := over(t, 1.05, 1.45, 2.0, 2.35)
			to = {"roll": -0.09 * slap * (1.0 - see), "look": 0.25 * slap * (1.0 - see) + 0.10 * see, "nod": 0.12 * slap + 0.18 * see, "or": 0.18 * slap}
			_hand("l", "chest" if t > 1.0 else "head", Vector3(0.115, 1.475, -0.02).lerp(Vector3(0.10, 1.32, 0.27), see) + Vector3(0.10, 0.02, 0.06) * (1.0 - slap),
					over(t, 0.0, 0.32, 2.0, 2.35), flat(Vector3(-0.3, 0.6, -0.5).lerp(Vector3(-0.2, 0.9, 0.3), see), Vector3(-0.9, -0.1, 0.1).lerp(Vector3(-0.1, 0.3, -1.0), see)))
		"tail":  # running a hand down her ponytail
			var down := fposmod(maxf(t - 0.55, 0.0), 1.15) / 1.15 if t < 2.85 else 1.0
			to = {"look": 0.22, "roll": 0.05, "nod": 0.10, "or": 0.1}
			_hand("r", "head", Vector3(-0.155, 1.600, -0.075).lerp(Vector3(-0.225, 1.375, -0.020), smoothstep(0.05, 0.85, down)), over(t, 0.1, 0.55, 2.8, 3.3), {"shaft": Vector3(0.3, 1.0, 0.0), "elbow": Vector3(-1.0, -0.5, 0.1), "fist": 0.72})
		"stretch":  # right up on her toes
			var up := over(t, 0.2, 1.2, 2.2, 3.0)
			var sway := sin(t * 1.9) * 0.10
			to = {"ar": lerpf(0.0, -2.95, up), "al": lerpf(0.0, -2.88, up), "er": -0.30, "el": -0.36, "or": 0.16, "ol": 0.16, "lean": -0.13 * up, "nod": -0.24 * up, "roll": sway * up, "x": sway * 0.2}
		"nails":  # picking at her fingers
			var busy := sin(t * 9.0) * 0.007
			var turn := sin(t * 1.3) * 0.25
			to = {"nod": 0.42, "lean": p["lean"] + 0.04, "look": 0.05, "roll": 0.02, "twist": 0.0}
			_hand("r", "chest", Vector3(-0.032 + busy, 1.115 + busy, 0.255), 1.0, {"shaft": Vector3(0.5, 0.6, 0.5 + turn), "fist": 0.55 + busy * 14.0})
			_hand("l", "chest", Vector3(0.030, 1.095 - busy, 0.262), 1.0, {"shaft": Vector3(-0.5, 0.7, 0.4 - turn), "fist": 0.50 - busy * 14.0})
		"kick":  # scuffing at the ground with one toe
			var scuff := sin((t - 0.4) * 6.2) * over(t, 0.3, 0.6, 2.0, 2.3)
			to = {"fr": -0.13 - scuff * 0.11, "fl": 0.03, "x": 0.035, "nod": 0.36, "look": -0.08, "ar": 0.22, "al": 0.22, "er": -0.45, "el": -0.45, "toes": 0.0}
		"crick":  # rolling her head and shoulders
			var round_ := (t - 0.4) * 2.6
			var some := over(t, 0.2, 0.6, 2.3, 2.8)
			to = {"nod": sin(round_) * 0.30 * some, "look": cos(round_) * 0.30 * some, "roll": cos(round_) * 0.10 * some, "ar": 0.20 * some, "al": 0.20 * some, "or": 0.18 + 0.10 * sin(round_), "ol": 0.18 - 0.10 * sin(round_)}
		"straps":  # hitching her backpack up
			var hop := over(t, 0.75, 0.88, 0.95, 1.15) + over(t, 1.35, 1.48, 1.55, 1.75)
			to = {"sink": 0.055 * (1.0 - hop) * over(t, 0.5, 0.7, 1.6, 1.9), "lean": 0.12 - hop * 0.10, "nod": 0.06}
			for k: String in ["r", "l"]:
				var side := -1.0 if k == "r" else 1.0
				_hand(k, "chest", Vector3(side * 0.100, 1.285 + hop * 0.02, 0.098), over(t, 0.1, 0.5, 1.9, 2.3), {"shaft": Vector3(0, 1.0, 0.1), "elbow": Vector3(side * 0.7, -1.0, -0.2), "fist": 1.0})
		"smore":
			_make_smore(to, t, time)
		"warm":
			_warm_hands(to, t, time)
	for joint: String in to:
		p[joint] = lerpf(p[joint], to[joint], _much)


## Toasting, building and eating. The stick lies beside her until she takes it.
func _make_smore(to: Dictionary, t: float, time: float) -> void:
	var fetch := over(t, 0.1, 0.65, 0.75, 1.5)  # down beside her for the stick
	var hold := over(t, 0.7, 1.6, TOASTED - 0.4, TOASTED + 0.8)
	var peek := over(t, 5.0, 5.5, 6.1, 6.6)  # is it brown yet?
	var build := over(t, TOASTED - 0.2, TOASTED + 0.7, BUILT - 0.5, BUILT)
	var press := over(t, TOASTED + 1.3, TOASTED + 1.9, TOASTED + 2.3, TOASTED + 2.7)
	var eat := over(t, BUILT - 0.4, BUILT + 0.3, EATEN - 0.2, EATEN + 0.4)
	var bite := 0.0
	for when: float in BITES:
		bite = maxf(bite, over(t, when - 0.55, when - 0.10, when + 0.08, when + 0.45))
	var chew := sin(t * 11.0) * 0.022 * over(t, BITES[0], BITES[0] + 0.2, EATEN, EATEN + 0.8) * (1.0 - bite)
	var lick := over(t, EATEN + 0.2, EATEN + 0.7, SMORE - 0.9, SMORE - 0.4)
	to["lean"] = 0.20 + 0.16 * fetch + 0.08 * hold - 0.05 * peek - 0.06 * eat + 0.03 * sin(time * 1.9) * 0.4
	to["nod"] = 0.10 + 0.10 * fetch + 0.08 * hold + 0.26 * build + 0.06 * eat - 0.10 * bite + chew - 0.12 * lick
	to["look"] = -0.45 * fetch + 0.10 * sin(t * 0.9) * hold * (1.0 - peek) + 0.05 * build + 0.12 * sin(t * 0.7) * eat * (1.0 - bite)
	to["twist"] = -0.16 * fetch
	to["roll"] = 0.10 * fetch + 0.03 * sin(t * 0.8) * eat
	# Her right hand takes the stick, holds it out and turns it, then draws the marshmallow back to the crackers.
	var spot := Vector3(-0.30, 0.52, 0.16).lerp(Vector3(-0.13, 0.78, 0.47), smoothstep(0.6, 1.5, t))
	spot = spot.lerp(Vector3(-0.17, 0.93, 0.30), peek)
	spot = spot.lerp(Vector3(-0.34, 0.80, -0.02), smoothstep(TOASTED - 0.3, TOASTED + 0.7, t))
	var mouth := Vector3(0.0, 1.447, 0.140)
	if t < BUILT - 0.9:
		_hand("r", "", spot, over(t, 0.0, 0.6, BUILT - 1.6, BUILT - 0.9), {"shaft": _stick_way(spot), "fist": 1.0, "elbow": Vector3(-0.55, -1.0, -0.35)})
	else:  # both hands on the s'more, up to her mouth and down again
		var held := Vector3(-0.045, 1.13, 0.30).lerp(mouth + Vector3(-0.045, -0.02, 0.02), bite)
		_hand("r", "head" if bite > 0.5 else "chest", held, over(t, BUILT - 0.9, BUILT - 0.2, EATEN - 0.3, EATEN + 0.1), {"shaft": Vector3(0.2, 0.3, 1.0), "fist": 0.62, "elbow": Vector3(-0.8, -1.0, 0.0)})
	var plate := Vector3(0.045, 1.13, 0.30) + Vector3(-0.02, 0.0, 0.03) * build
	if lick > 0.0 and t > EATEN + 0.1:  # sticky fingers
		_hand("l", "head", mouth + Vector3(0.03 + 0.012 * sin(t * 9.0), 0.0, 0.02), lick, {"shaft": Vector3(-0.6, 0.6, 0.4), "fist": 0.45})
	else:
		_hand("l", "head" if bite > 0.5 else "chest", plate.lerp(mouth + Vector3(0.045, -0.02, 0.02), bite), over(t, TOASTED - 0.4, TOASTED + 0.5, EATEN - 0.2, EATEN + 0.1),
				{"shaft": Vector3(-0.2, 0.3, 1.0), "fist": 0.60 + 0.1 * press, "elbow": Vector3(0.8, -1.0, 0.0)})


## Which way the stick points when she holds it at `spot`: to the flames, and then to her other hand.
func _stick_way(spot: Vector3) -> Vector3:
	var back := smoothstep(TOASTED - 0.4, TOASTED + 0.9, at)
	var to := TIP + Vector3(sin(at * 0.7) * 0.03, sin(at * 1.1) * 0.02, 0.0)
	to = to.lerp(Vector3(-0.08, 1.02, 0.95), over(at, 5.0, 5.5, 6.1, 6.6))
	to = to.lerp(Vector3(0.03, 0.905, 0.46), back)
	return (to - spot).normalized()


## Palms to the flames, then rubbed together, then a warm breath into them, and round again.
func _warm_hands(to: Dictionary, t: float, time: float) -> void:
	var out := over(t, 0.0, 0.7, 5.2, 5.8)
	var rub := over(t, 5.3, 5.9, 8.6, 9.0)
	var blow := over(t, 8.7, 9.3, 11.6, 12.2)
	var puff := pow(maxf(sin((t - 9.2) * 2.6), 0.0), 2.0) * blow
	var shiver := sin(time * 31.0) * 0.006 * (1.0 - rub)
	to["lean"] = 0.24 + 0.14 * out + 0.10 * rub + 0.12 * blow + shiver
	to["nod"] = 0.04 + 0.12 * rub + 0.16 * blow + 0.05 * puff
	to["look"] = 0.08 * sin(t * 0.8) * out
	to["roll"] = 0.0
	to["or"] = 0.05
	to["ol"] = 0.05
	var turn := smoothstep(2.3, 2.9, t) * (1.0 - smoothstep(4.0, 4.6, t))  # the backs of them too
	var saw := sin(t * 17.0) * 0.040 * rub
	for k: String in ["r", "l"]:
		var side := -1.0 if k == "r" else 1.0
		var spread := Vector3(side * 0.135 + 0.01 * sin(t * 1.4 + side), 0.80, 0.56)
		var fingers := Vector3(side * -0.10, 0.62, 0.60).lerp(Vector3(side * -0.35, 0.35, 0.80), turn)
		var palm := Vector3(side * -0.15, -0.55, 0.85).lerp(Vector3(side * -0.35, 0.55, -0.55), turn)
		var where := spread
		where = where.lerp(Vector3(side * 0.020, 0.86 + saw * side, 0.40 + saw * side * 0.8), rub)
		fingers = fingers.lerp(Vector3(0.0, 0.62, 0.75), rub)
		palm = palm.lerp(Vector3(-side, 0.0, 0.0), rub)
		if blow > 0.0:
			where = where.lerp(Vector3(side * 0.036, 1.005, 0.40), blow)
			fingers = fingers.lerp(Vector3(-side * 0.25, 0.95, 0.10), blow)
			palm = palm.lerp(Vector3(-side * 0.75, 0.0, -0.65), blow)
		var how := flat(fingers, palm, 0.06 + 0.35 * blow + 0.20 * turn)
		how["elbow"] = Vector3(side * 0.55, -1.0, -0.1)
		_hand(k, "", where, maxf(out, maxf(rub, blow)), how)


## Where one of her hands goes just now, or {}: called by Woman.bend.
func hand(side: String) -> Dictionary:
	return _hands.get(side, {})


## The stick, the marshmallow and the crackers, once her arms are where they'll be.
func props(woman: Woman) -> void:
	var making := now == "smore" and _much > 0.05
	if _stick == null:
		if not making:
			return
		_make_props(woman)
	var t := at
	_stick.visible = making and t > 0.55 and t < BUILT - 1.0
	_sweet.visible = making and t > 0.55 and t < EATEN
	_under.visible = making and t > TOASTED + 0.1 and t < EATEN - 0.2
	_over.visible = making and t > TOASTED + 1.2 and t < EATEN - 0.2
	if not making:
		return
	# The stick runs through her right fist; its marshmallow turns over the flames and browns.
	var fist := woman.fist("r")
	var way := _stick_way(fist)
	var side := way.cross(Vector3.UP).normalized()
	var spin := Basis(way, t * 0.9)
	_stick.transform = Transform3D(spin * Basis(side, way, side.cross(way)), fist - way * 0.16)
	var tip := fist - way * 0.16 + way * 1.44
	var done := smoothstep(2.0, TOASTED - 1.0, t)
	_sweet_paint.albedo_color = Color(1.0, 0.97, 0.92).lerp(Color(0.86, 0.60, 0.33), done)
	_sweet_paint.emission_energy_multiplier = 0.25 * over(t, 2.0, 3.0, TOASTED - 0.5, TOASTED + 0.3)
	# The s'more sits between her hands: cracker, chocolate, marshmallow, cracker.
	var left := woman.fist("l")
	var middle := left + Vector3(-0.045, 0.045, 0.02)
	if t > BUILT - 0.6:
		middle = (left + woman.fist("r")) * 0.5 + Vector3(0, 0.035, 0.025)
	var tilt := Basis(Vector3.RIGHT, 0.25)
	var left_over := 1.0 - 0.26 * _bites  # it gets smaller with every bite
	var on := smoothstep(TOASTED + 0.9, TOASTED + 1.35, t)
	var squash := smoothstep(TOASTED + 1.7, TOASTED + 2.2, t)
	_under.transform = Transform3D(tilt.scaled_local(Vector3(1, 1, left_over)), middle)
	_over.transform = Transform3D(tilt.scaled_local(Vector3(1, 1, left_over)), middle + tilt.y * lerpf(0.14, 0.046 - 0.012 * squash, smoothstep(TOASTED + 1.2, TOASTED + 1.9, t)))
	var fat := Basis(side, way, side.cross(way)) if on < 0.5 else tilt
	_sweet.transform = Transform3D((spin * fat if on < 0.5 else fat).scaled_local(Vector3(1.0 + 0.35 * squash, 1.0 - 0.45 * squash, (1.0 + 0.35 * squash) * (left_over if on >= 1.0 else 1.0))),
			tip.lerp(middle + tilt.y * 0.030, on))


func _make_props(woman: Woman) -> void:
	_stick = MeshInstance3D.new()
	_stick.mesh = Make.merged([[Make.cylinder(0.006, 0.011, 1.44, 7), Make.surface("bark", Color(0.50, 0.36, 0.23)), Vector3(0, 0.72, 0)],
			[Make.cylinder(0.004, 0.007, 0.10, 5), Make.surface("bark", Color(0.50, 0.36, 0.23)), Vector3(0.02, 0.42, 0), Vector3(0, 0, -0.7)]])
	_sweet = MeshInstance3D.new()
	_sweet.mesh = Make.slab(Make.smooth([Vector2(0.034, 0), Vector2(0.024, 0.024), Vector2(0, 0.034), Vector2(-0.024, 0.024), Vector2(-0.034, 0), Vector2(-0.024, -0.024), Vector2(0, -0.034), Vector2(0.024, -0.024)], 2), 0.052, 0.012)
	_sweet_paint = Make.mat(Color.WHITE, 0.6)
	_sweet_paint.emission_enabled = true
	_sweet_paint.emission = Color(1.0, 0.45, 0.12)
	_sweet_paint.emission_energy_multiplier = 0.0
	_sweet.material_override = _sweet_paint
	var baked := Make.mat(Color(0.80, 0.56, 0.31), 0.8)
	var dots := Make.mat(Color(0.58, 0.37, 0.19), 0.9)
	var cocoa := Make.mat(Color(0.30, 0.16, 0.09), 0.35)
	var cracker: Array = [[Make.slab(PackedVector2Array([Vector2(-0.044, -0.044), Vector2(0.044, -0.044), Vector2(0.044, 0.044), Vector2(-0.044, 0.044)]), 0.012, 0.003), baked, Vector3.ZERO]]
	for i in 9:
		cracker.append([Make.sphere(0.0035, 5), dots, Vector3((i % 3 - 1) * 0.024, 0.012, (i / 3 - 1) * 0.024)])
	_over = Node3D.new()
	Make.part(_over, Make.merged(cracker), null)
	cracker.append([Make.slab(PackedVector2Array([Vector2(-0.036, -0.036), Vector2(0.036, -0.036), Vector2(0.036, 0.036), Vector2(-0.036, 0.036)]), 0.010, 0.003), cocoa, Vector3(0, 0.012, 0)])
	_under = Node3D.new()
	Make.part(_under, Make.merged(cracker), null)
	for each: Node3D in [_stick, _sweet, _under, _over]:
		woman.add_child(each)
