class_name Gator
extends Animal
## An alligator in the lake. It drifts about with only its eyes and back showing, and climbs out now and then to lie
## in the sun. Come close and it turns, opens its jaws and hisses: that's the moment to step back. Stay, and it
## lunges and bites, but it never goes more than a few steps from the water. Under the ice it sleeps.

enum State { SWIM, BASK, WARN, LUNGE, BITE, BACK }

const TOUGH := 6
const NOTICES := 5.6
const ASHORE := 2.6  # metres from the water's edge it will go after someone
const ASHORE_ANGRY := 4.6
const NOTICES_SWIMMER := 7.5
const CHASES := 3.3  # metres a second after someone swimming: a little quicker than she is
const GIVES_UP := 9.0  # and for this many seconds
const WARNS := 1.7  # seconds of hissing before it comes
const DRAUGHT := 0.25  # how deep it lies in the water
const RINGS := 14  # points round its body

const DARK := Color(0.20, 0.25, 0.14)
const HIDE := Color(0.33, 0.39, 0.20)
const BELLY := Color(0.74, 0.70, 0.48)
const MOUTH := Color(0.86, 0.52, 0.48)
const TOOTH := Color(0.97, 0.95, 0.86)

static var _shapes := {}
static var _dry: StandardMaterial3D  # its skin on land, where it needs a shadow

var state := State.SWIM
var angry := 0.0  # seconds of being cross left, after being hit
var calm := randf_range(1.0, 4.0)  # for this long it ignores people
var asleep := false
var _clock := 0.0
var _goal := Vector2.INF
var _rest := 0.0
var _lying := false
var _under := 0.0  # seconds it stays right under
var _deep := 0.0
var _hit_done := false
var _after_swimmer := false
var _speed := 0.0
var _time := randf() * 10.0
var _stride := randf() * TAU
var _gone := 0.0
var _was_wet := true
var _body := Node3D.new()
var _head: Node3D
var _jaw: Node3D
var _tail: Array[Node3D] = []
var _legs: Array[Node3D] = []  # front right, back right, front left, back left


func _ready() -> void:
	girth = 0.75
	tall = 0.9
	loot = {"steak": 2, "hide": 2}
	set_tough(TOUGH)
	bar_high = 1.25
	bar_wide = 1.3
	if _shapes.is_empty():
		_make_shapes()
	add_child(_body)
	Make.part(_body, _shapes["trunk"], null)
	_head = pivot(_body, Vector3(0, 0.17, 0.72))
	Make.part(_head, _shapes["head"], null)
	_jaw = pivot(_head, Vector3(0, -0.01, 0.0))
	Make.part(_jaw, _shapes["jaw"], null)
	var from: Node3D = _body
	for i in 4:
		var bit := pivot(from, Vector3(0, 0.15 if i == 0 else 0.0, -0.66 if i == 0 else -0.42))
		Make.part(bit, _shapes["tail%d" % i], null)
		_tail.append(bit)
		from = bit
	for side: float in [-1.0, 1.0]:
		for z: float in [0.45, -0.45]:
			var hip := pivot(_body, Vector3(side * 0.25, 0.15, z))
			Make.part(hip, _shapes["leg_r" if side < 0.0 else "leg_l"], null)
			_legs.append(hip)
	scale = Vector3.ONE * randf_range(0.86, 1.02)
	rotation.y = randf() * TAU
	come_back()


# --- its shape ---

## Runs a skin along rings of [z, half its width, top, bottom]: dark on top and pale underneath.
static func _skin(st: SurfaceTool, rings: Array, top := DARK, bottom := BELLY) -> void:
	var rows: Array = []
	for r: Array in rings:
		var row: Array = []
		var middle: float = (r[2] + r[3]) / 2.0
		var high: float = (r[2] - r[3]) / 2.0
		for k in RINGS:
			var a := TAU * k / RINGS
			var x := signf(cos(a)) * pow(absf(cos(a)), 0.8) * float(r[1])
			var y := middle + signf(sin(a)) * pow(absf(sin(a)), 0.8) * high
			var up := sin(a)
			var paint := HIDE.lerp(top, smoothstep(0.1, 0.8, up)) if up > -0.25 else bottom
			row.append([Vector3(x, y, r[0]), paint])
		rows.append(row)
	for i in rows.size() - 1:
		for k in RINGS:
			var n := (k + 1) % RINGS
			for at: Array in [rows[i][k], rows[i + 1][k], rows[i][n], rows[i][n], rows[i + 1][k], rows[i + 1][n]]:
				st.set_color(at[1])
				st.add_vertex(at[0])
	for end in [0, rows.size() - 1]:
		var middle := Vector3(0, (float(rings[end][2]) + float(rings[end][3])) / 2.0, rings[end][0])
		for k in RINGS:
			var n := (k + 1) % RINGS
			for at: Array in [[middle, HIDE], rows[end][k], rows[end][n]] if end == 0 else [[middle, HIDE], rows[end][n], rows[end][k]]:
				st.set_color(at[1])
				st.add_vertex(at[0])


## A pointed bump: the scales along its back, and its teeth.
static func _spike(st: SurfaceTool, at: Vector3, tip: Vector3, wide: Vector2, paint: Color) -> void:
	var base := [at + Vector3(wide.x, 0, wide.y), at + Vector3(wide.x, 0, -wide.y), at + Vector3(-wide.x, 0, -wide.y), at + Vector3(-wide.x, 0, wide.y)]
	var down := tip.y < at.y
	for k in 4:
		var a: Vector3 = base[k]
		var b: Vector3 = base[(k + 1) % 4]
		for p: Vector3 in [a, at + tip - at, b] if not down else [a, b, tip]:
			st.set_color(paint)
			st.add_vertex(p)


static func _ball(st: SurfaceTool, at: Vector3, size: Vector3, paint: Color, under := Color(0, 0, 0, 0)) -> void:
	for j in 6:
		for i in 8:
			var corner := func(a: int, b: int) -> Vector3:
				var up := PI * b / 6.0 - PI / 2
				var way := TAU * a / 8.0
				return Vector3(cos(up) * cos(way), sin(up), cos(up) * sin(way))
			for p: Vector3 in [corner.call(i, j), corner.call(i + 1, j), corner.call(i, j + 1), corner.call(i + 1, j), corner.call(i + 1, j + 1), corner.call(i, j + 1)]:
				st.set_color(under if under.a > 0.0 and p.y < -0.2 else paint)
				st.add_vertex(at + p * size)


static func _done(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	var paint := Make.mat(Color.WHITE, 0.55)  # wet
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	# Drawn just before the water instead of with everything solid, or the water would take it for a shore and foam all
	# over it. This way the parts under the surface are seen through the water.
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	paint.render_priority = -1
	mesh.surface_set_material(0, paint)
	if _dry == null:
		_dry = paint.duplicate()
		_dry.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_dry.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
		_dry.render_priority = 0
	return mesh


static func _new() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _make_shapes() -> void:
	var st := _new()
	_skin(st, [[-0.80, 0.15, 0.26, 0.07], [-0.55, 0.25, 0.31, 0.02], [-0.15, 0.335, 0.35, 0.0], [0.25, 0.325, 0.345, 0.0], [0.55, 0.25, 0.31, 0.04], [0.80, 0.18, 0.28, 0.07]])
	for i in 11:
		var z := -0.72 + i * 0.135
		var wide := 0.06 + 0.055 * sin(PI * (i + 1) / 12.0)
		for lane: float in [-1.5, -0.5, 0.5, 1.5]:
			var x := lane * wide * 1.35
			var y := 0.262 + 0.09 * sin(PI * clampf((z + 0.95) / 1.85, 0.0, 1.0)) - absf(lane) * 0.022
			_spike(st, Vector3(x, y - 0.01, z), Vector3(x, y + (0.05 if absf(lane) < 1.0 else 0.034), z - 0.035), Vector2(0.028, 0.05), DARK.darkened(0.15))
	_shapes["trunk"] = _done(st)

	st = _new()
	_skin(st, [[-0.14, 0.17, 0.12, -0.07], [0.04, 0.205, 0.135, -0.035], [0.20, 0.185, 0.115, -0.012], [0.36, 0.140, 0.072, 0.0], [0.56, 0.118, 0.055, 0.0], [0.74, 0.122, 0.060, 0.0], [0.84, 0.085, 0.050, 0.004]], DARK, MOUTH)
	for side: float in [-1.0, 1.0]:
		_ball(st, Vector3(side * 0.105, 0.135, 0.15), Vector3(0.056, 0.055, 0.075), DARK)
		_ball(st, Vector3(side * 0.128, 0.148, 0.168), Vector3(0.036, 0.034, 0.042), Color(0.88, 0.72, 0.20))
		_ball(st, Vector3(side * 0.150, 0.150, 0.182), Vector3(0.016, 0.027, 0.013), Color(0.04, 0.04, 0.03))
		_ball(st, Vector3(side * 0.045, 0.060, 0.775), Vector3(0.030, 0.022, 0.034), DARK)
		for i in 8:
			var z := 0.26 + i * 0.072
			_spike(st, Vector3(side * lerpf(0.158, 0.108, minf(i / 3.0, 1.0)), 0.016, z), Vector3(side * lerpf(0.162, 0.112, minf(i / 3.0, 1.0)), -0.034, z), Vector2(0.011, 0.012), TOOTH)
	_shapes["head"] = _done(st)

	st = _new()
	_skin(st, [[-0.12, 0.15, 0.0, -0.10], [0.10, 0.182, -0.004, -0.095], [0.34, 0.132, -0.006, -0.070], [0.56, 0.106, -0.006, -0.055], [0.74, 0.105, -0.006, -0.050], [0.81, 0.06, -0.008, -0.040]], MOUTH, BELLY)
	for side: float in [-1.0, 1.0]:
		for i in 7:
			var z := 0.30 + i * 0.073
			_spike(st, Vector3(side * lerpf(0.118, 0.090, minf(i / 3.0, 1.0)), -0.012, z), Vector3(side * lerpf(0.118, 0.090, minf(i / 3.0, 1.0)), 0.036, z), Vector2(0.010, 0.011), TOOTH)
	_shapes["jaw"] = _done(st)

	var widths := [0.165, 0.125, 0.085, 0.050, 0.012]
	var highs := [0.125, 0.105, 0.085, 0.066, 0.030]
	for i in 4:
		st = _new()
		var w: float = widths[i]
		var v: float = widths[i + 1]
		var h: float = highs[i]
		var g: float = highs[i + 1]
		_skin(st, [[-0.47, v * 0.9, g * 0.9, -g * 0.8], [-0.42, v, g, -g * 0.9], [-0.21, (w + v) / 2.0, (h + g) / 2.0, -(h + g) * 0.45], [0.0, w, h, -h * 0.9], [0.10, w * 0.96, h * 0.92, -h * 0.85]])
		for k in 4:
			var t := (k + 0.5) / 4.0
			var y := lerpf(h, g, t) - 0.012
			var tall_ := lerpf(0.060, 0.085, minf((i + t) / 2.5, 1.0)) * (1.0 - 0.35 * smoothstep(3.0, 4.0, i + t))
			for lane: float in ([-1.0, 1.0] if i < 2 else [0.0]):
				var x := lane * lerpf(w, v, t) * 0.45
				_spike(st, Vector3(x, y - absf(lane) * 0.012, -0.42 * t), Vector3(x * 1.1, y + tall_, -0.42 * t - 0.05), Vector2(0.018, 0.052), DARK.darkened(0.15))
		_shapes["tail%d" % i] = _done(st)

	for side: float in [-1.0, 1.0]:
		st = _new()
		_ball(st, Vector3(side * 0.09, -0.005, 0.0), Vector3(0.14, 0.078, 0.092), HIDE, BELLY)
		_ball(st, Vector3(side * 0.205, -0.065, 0.02), Vector3(0.062, 0.095, 0.064), HIDE)
		_ball(st, Vector3(side * 0.225, -0.130, 0.07), Vector3(0.072, 0.026, 0.092), DARK)
		for toe in 4:
			var a := (toe - 1.5) * 0.36
			var at := Vector3(side * 0.225 + sin(a) * 0.10, -0.134, 0.07 + cos(a) * 0.10)
			_ball(st, at, Vector3(0.020, 0.017, 0.045), DARK)
			_ball(st, at + Vector3(sin(a), 0, cos(a)) * 0.045, Vector3(0.009, 0.009, 0.022), TOOTH)
		_shapes["leg_r" if side < 0.0 else "leg_l"] = _done(st)


# --- what it does ---

func _flat() -> Vector2:
	return Vector2(position.x, position.z)


## Metres from the water's edge: below 0 is in the lake.
func _out(p: Vector2) -> float:
	return hunting.terrain.pond_distance(p.x, p.y) - Terrain.POND_RADIUS


func _set_state(new: State) -> void:
	state = new
	_clock = 0.0
	_hit_done = false
	_lying = false


func _may_go(p: Vector2) -> bool:
	var out := _out(p)
	if Pier.on(p.x, p.y, 0.7):
		return false
	return out < 0.3 or (out < (ASHORE_ANGRY if angry > 0.0 else ASHORE) + 0.4 and not hunting._blocked(p, 0.45))


## Is that someone it would go for?
func _minds(who: Vector2) -> bool:
	return not hunting.truce and not Pier.on(who.x, who.y, 0.1) and not hunting.builder.indoors(hunting.player.position) and _out(who) < (ASHORE_ANGRY if angry > 0.0 else ASHORE)


## Another place in the lake to drift to, away from people and the others.
func _wander() -> void:
	var who := Vector2(hunting.player.position.x, hunting.player.position.z)
	_goal = Terrain.POND
	for i in 14:
		var p := Terrain.POND + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * (Terrain.POND_RADIUS - 1.9)
		if p.distance_to(who) > 7.5 and p.distance_to(_flat()) > 3.0 and hunting.gators.all(func(g: Gator) -> bool: return g == self or g._goal.distance_to(p) > 3.0):
			_goal = p
			break
	_rest = randf_range(1.0, 6.0)


## Somewhere on the bank to lie in the sun. False if there's nowhere good.
func _find_bank() -> bool:
	var who := Vector2(hunting.player.position.x, hunting.player.position.z)
	for i in 16:
		var way := Vector2.from_angle(randf() * TAU)
		var p := Terrain.POND + way * (Terrain.POND_RADIUS + 1.4)
		if p.distance_to(who) > 9.0 and p.length() > 8.0 and not hunting._blocked(p, 1.3) and not hunting.terrain.in_river(p.x, p.y, 1.6) and p.distance_to(Terrain.FALLS) > 6.0 \
				and hunting.gators.all(func(g: Gator) -> bool: return g == self or g._flat().distance_to(p) > 3.5):
			_goal = p
			return true
	return false


func _process(delta: float) -> void:
	if not alive:
		_gone += delta
		if _gone >= Tuning.num("gator_return") and not asleep:
			come_back()
		return
	var frozen: bool = hunting.frozen.is_valid() and hunting.frozen.call()
	if frozen != asleep:
		_sleep(frozen)
	if asleep:
		return
	_time += delta
	_clock += delta
	angry = maxf(angry - delta, 0.0)
	calm = maxf(calm - delta, 0.0)
	_under = maxf(_under - delta, 0.0)
	var who := Vector2(hunting.player.position.x, hunting.player.position.z)
	var gap := who - _flat()
	var d := gap.length()
	var wet := _out(_flat()) < -0.2
	var pace := 0.0
	match state:
		State.SWIM, State.BASK:
			if calm <= 0.0 and d < (NOTICES + 3.0 if angry > 0.0 else NOTICES_SWIMMER if hunting.player.swimming else NOTICES if state == State.SWIM else NOTICES - 0.8) and _minds(who):
				_warn()
			elif _goal == Vector2.INF:
				_wander()
			elif _lying or (state == State.SWIM and _goal.distance_to(_flat()) < 0.7):
				_rest -= delta
				if _rest <= 0.0:
					_set_state(State.BASK if state == State.SWIM and randf() < 0.3 and _find_bank() else State.SWIM)
					if state == State.SWIM:
						_wander()
					else:
						_rest = randf_range(18.0, 45.0)
			elif state == State.BASK and _goal.distance_to(_flat()) < 0.3:
				_lying = true
				hunting.noise.emit("gator_growl", position, -9.0, 9.0)
			else:
				pace = 0.75 if wet else 0.55
				if _clock > 40.0:  # something's in the way
					_set_state(State.BACK)
		State.WARN:
			_turn_to(gap, delta, 5.0)
			if not _minds(who) or d > (NOTICES_SWIMMER if hunting.player.swimming else NOTICES) + 2.5:
				calm = 2.5
				_set_state(State.BACK if not wet else State.SWIM)
				_wander()
			elif _clock > (0.5 if angry > 0.0 else WARNS):
				_set_state(State.LUNGE)
				_after_swimmer = hunting.player.swimming
				hunting.noise.emit("gator_growl", position, 0.0, 12.0)
				if wet:
					hunting.noise.emit("fish_splash", position, -3.0, 10.0)
		State.LUNGE:
			_goal = who
			pace = CHASES if _after_swimmer else 6.2 if wet else 4.7
			if _after_swimmer and not hunting.player.swimming:  # she got out in time
				pace = 0.0
				_back_off(6.0)
			elif d < 1.95:
				pace = 0.0
				_set_state(State.BITE)
				hunting.noise.emit("gator_snap", position, 0.0, 10.0)
			elif not _minds(who) or _clock > (GIVES_UP if _after_swimmer else 2.4):
				_back_off(4.0)
		State.BITE:
			_turn_to(gap, delta, 9.0)
			if _clock > 0.18 and not _hit_done:
				_hit_done = true
				if d < 2.5 and not hunting.truce:
					hunting.gator_bit.emit(self)
			if _clock > 0.7:
				_back_off(9.0)
		State.BACK:
			pace = 1.7
			if _goal.distance_to(_flat()) < 0.9 or _clock > 9.0:
				_set_state(State.SWIM)
				_rest = randf_range(1.0, 3.0)
	if pace > 0.0:
		pace = _go(pace, delta)
	for g in hunting.gators:  # they keep out of each other's way
		var from := _flat() - g._flat()
		if g != self and g.alive and from.length() < 2.4 and wet:
			var to := _flat() + (from.normalized() if from.length() > 0.05 else Vector2.RIGHT) * delta * 0.8
			position.x = to.x
			position.z = to.y
	_place(delta, wet)
	_pose(delta, pace, wet)


func _warn() -> void:
	_set_state(State.WARN)
	hunting.noise.emit("gator_hiss", position, 0.0, 11.0)
	hunting.gator_warned.emit()


## Back into the water, and leaves people alone for a while.
func _back_off(rest: float) -> void:
	calm = rest
	_set_state(State.BACK)
	_wander()
	if _goal.distance_to(_flat()) < 1.0:
		_goal = Terrain.POND


func forget() -> void:
	angry = 0.0
	if alive and not asleep:
		_back_off(12.0)


func _turn_to(gap: Vector2, delta: float, quick: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(gap.x, gap.y), 1.0 - exp(-quick * delta))


## Moves on toward its goal the way it is facing, so it swims in curves. Gives how fast it really went.
func _go(pace: float, delta: float) -> float:
	var gap := _goal - _flat()
	var off := absf(angle_difference(rotation.y, atan2(gap.x, gap.y)))
	var quick := state == State.LUNGE
	rotation.y = rotate_toward(rotation.y, atan2(gap.x, gap.y), (7.0 if quick else 1.5) * delta)
	pace *= 1.0 - 0.75 * smoothstep(0.5, 1.8, off)
	var on := Vector2(sin(rotation.y), cos(rotation.y)) * pace * delta
	for turned: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var to := _flat() + on.rotated(turned)
		if _may_go(to) or (_out(to) < _out(_flat()) and not Pier.on(to.x, to.y, 0.7)) or Pier.on(_flat().x, _flat().y, 0.7):
			position.x = to.x
			position.z = to.y
			return pace
	if state != State.BACK:
		_back_off(3.0)
	return 0.0


## Floats in the water and lies on the ground, with a smooth way up the bank.
func _place(delta: float, wet: bool) -> void:
	_deep = lerpf(_deep, 0.42 if _under > 0.0 and wet else 0.0, 1.0 - exp(-3.0 * delta))
	var ground := hunting.terrain.height(position.x, position.z)
	var y := maxf(ground, Terrain.WATER_LEVEL - DRAUGHT - _deep)
	position.y = lerpf(position.y, y, 1.0 - exp(-9.0 * delta))
	# Its nose goes up as it climbs out.
	var ahead := Vector3(sin(rotation.y), 0, cos(rotation.y)) * 0.8
	var front := maxf(hunting.terrain.height(position.x + ahead.x, position.z + ahead.z), Terrain.WATER_LEVEL - DRAUGHT)
	var behind := maxf(hunting.terrain.height(position.x - ahead.x, position.z - ahead.z), Terrain.WATER_LEVEL - DRAUGHT)
	_body.rotation.x = lerpf(_body.rotation.x, -atan2(front - behind, 1.6), 1.0 - exp(-7.0 * delta))
	if wet != _was_wet:
		_was_wet = wet
		for part: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
			part.material_override = null if wet else _dry
		if state != State.BASK:
			hunting.noise.emit("fish_splash", position, -8.0, 8.0)


func _pose(delta: float, pace: float, wet: bool) -> void:
	_speed = lerpf(_speed, pace, 1.0 - exp(-7.0 * delta))
	var ease_ := 1.0 - exp(-9.0 * delta)
	var going := clampf(_speed / 0.7, 0.0, 1.0)
	var rush := clampf((_speed - 1.8) / 3.0, 0.0, 1.0)
	_stride += delta * (1.6 + _speed * (2.2 if wet else 5.0)) * maxf(going, 0.25)
	# The tail pushes it along, each piece a little behind the one before.
	var wag := (0.10 + 0.13 * going + 0.10 * rush) * (1.0 if wet else 0.6) * (0.25 if _lying else 1.0)
	for i in _tail.size():
		_tail[i].rotation.y = sin(_stride - i * 0.85) * wag * (0.7 + i * 0.35)
		_tail[i].rotation.x = lerpf(_tail[i].rotation.x, 0.0 if wet else -0.09 if i == 0 else 0.03, ease_)
	_body.rotation.y = -sin(_stride + 0.5) * 0.06 * going
	var gape := 0.0
	var lift := -0.09 if wet else 0.0  # nostrils out of the water
	match state:
		State.WARN:
			gape = 0.62 + sin(_time * 24.0) * 0.02
			lift = -0.30
		State.LUNGE:
			gape = 0.55
			lift = -0.18
		State.BITE:
			gape = 0.75 if _clock < 0.12 else 0.0
			lift = -0.35 if _clock < 0.12 else 0.05
		State.BASK:
			if _lying and sin(_time * 0.23) > 0.35:  # it lies with its mouth open to cool down
				gape = 0.42
				lift = -0.16
	_jaw.rotation.x = lerpf(_jaw.rotation.x, gape, 1.0 - exp(-(30.0 if state == State.BITE else 9.0) * delta))
	_head.rotation.x = lerpf(_head.rotation.x, lift, ease_)
	_head.rotation.y = sin(_stride - 0.6) * 0.10 * going
	_body.position.y = lerpf(_body.position.y, 0.0 if wet else -0.03 if _lying else 0.02 + 0.09 * going, ease_) + (sin(_time * 1.3) * 0.0012 if wet else 0.0)
	for i in 4:
		var front := i % 2 == 0
		var side := -1.0 if i < 2 else 1.0
		var step := sin(_stride * 1.2 + (0.0 if i in [0, 3] else PI))
		var way := Vector3.ZERO
		if wet:  # folded back along its sides
			way = Vector3(0.35, side * (1.05 if front else 1.25) + step * 0.06, 0.0)
		else:
			if _lying:  # sprawled, with its belly on the ground
				way = Vector3(0.0, side * (0.35 if front else -0.30), side * 0.10)
			else:
				way = Vector3(-maxf(cos(_stride * 1.2 + (0.0 if i in [0, 3] else PI)), 0.0) * 0.35 * going, -side * step * 0.55 * going, -side * 0.22 * going)
		_legs[i].rotation = _legs[i].rotation.lerp(way, ease_)


## An arrow plopping in close by, or a bump.
func startle() -> void:
	if not alive or asleep or state in [State.LUNGE, State.BITE, State.WARN]:
		return
	_under = 3.0
	_back_off(1.5)


func struck() -> void:
	if hurt():
		angry = 14.0
		calm = 0.0
		hunting.noise.emit("gator_hiss", position, 2.0, 12.0)
		var who := Vector2(hunting.player.position.x, hunting.player.position.z)
		if state in [State.LUNGE, State.BITE]:
			return
		if _minds(who) and who.distance_to(_flat()) < NOTICES + 3.0:
			_set_state(State.WARN)
		else:
			_under = 5.0
			_back_off(1.0)
			angry = 14.0
		return
	alive = false
	angry = 0.0
	_gone = 0.0
	hunting.gator_beaten.emit()
	hunting.noise.emit("fish_splash" if _was_wet else "thud", position, -2.0, 10.0)
	var t := create_tween()
	t.tween_property(_body, "rotation:z", PI * 0.96, 0.7).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_body, "position:y", 0.33, 0.7)
	t.tween_interval(0.9)
	t.tween_property(self, "scale", Vector3.ONE * 0.05, 0.35)
	t.tween_callback(func() -> void: visible = false)


func wants_bar() -> bool:
	return super() and not asleep


## Out of the way at the bottom while the lake is frozen.
func _sleep(on: bool) -> void:
	asleep = on
	visible = not on
	if on:
		position = Vector3(9000, -200, 9000)
	else:
		come_back()


func restore_gone(waited: float) -> void:
	alive = false
	visible = false
	_gone = waited


## One more moves into the lake.
func come_back() -> void:
	_wander()
	var at := _goal
	position = Vector3(at.x, Terrain.WATER_LEVEL - DRAUGHT, at.y)
	set_tough(TOUGH)
	alive = true
	asleep = false
	visible = true
	angry = 0.0
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	if scale.x < 0.5:
		scale = Vector3.ONE * randf_range(0.86, 1.02)
	_was_wet = true
	_goal = Vector2.INF
	_set_state(State.SWIM)
