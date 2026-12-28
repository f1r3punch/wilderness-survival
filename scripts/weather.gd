class_name Weather
extends Node3D
## The seasons, and the rain and snow that come with them. A season lasts a few days. This works out
## the weather, tells the shaders how everything should look, and says how cold it is.

signal season_changed(name: String)
signal started(kind: String)
signal stopped(kind: String)

const SEASONS: Array[String] = ["Spring", "Summer", "Autumn", "Winter"]
const TURNING := 0.82  # how far through a season the next one starts to show
const HIGH := 12.0  # how far above her the rain starts

## Each season: colour the grass turns and how much, the same for leaves, how cold it is by day and by
## night, and how likely it is to rain or snow once it's been dry for a while.
const LOOKS: Array[Dictionary] = [
	{"grass": Color(0.17, 0.27, 0.07, 0.28), "leaf": Color(0.30, 0.52, 0.16, 0.22), "day": 6.0, "night": 26.0, "falls": 0.65},
	{"grass": Color(0.2, 0.25, 0.07, 0.0), "leaf": Color(0.3, 0.5, 0.2, 0.0), "day": 0.0, "night": 12.0, "falls": 0.4},
	{"grass": Color(0.34, 0.21, 0.06, 0.62), "leaf": Color(0.86, 0.33, 0.06, 0.88), "day": 20.0, "night": 42.0, "falls": 0.75},
	{"grass": Color(0.27, 0.24, 0.14, 0.75), "leaf": Color(0.34, 0.22, 0.13, 0.85), "day": 52.0, "night": 80.0, "falls": 0.85},
]

var player: Player
var builder: Builder
var farm: Farm
var scenery: Scenery
var day: DayNight
var began := 0  # the day this game started on, counted from the first spring
var held := false  # the automatic test holds the weather still
var falling := ""  # "rain", "snow" or "" for dry
var strength := 0.0  # how hard it's coming down now, 0 to 1
var snow := 0.0  # how much lies on the ground, 0 to 1
var wet := 0.0  # how damp everything is
var ice := 0.0  # how frozen the pond is: it's hard enough to stand on from a half
var _most := 1.0  # how hard this shower gets
var _left := 200.0  # seconds until the weather changes
var _last := ""  # what is still dying down
var _season := -1
var _rain: GPUParticles3D
var _snow: GPUParticles3D
var _flurry: GPUParticles3D  # finer flakes, further off
var _near: GPUParticles3D  # big ones close to the camera
var _near_paint: ShaderMaterial
var _rain_paint: ShaderMaterial
var _snow_paint: ShaderMaterial
var _white: Array[GeometryInstance3D] = []  # stones and logs that snow lies on
var _frosted := false
var _check := 0.0


func _ready() -> void:
	_rain_paint = _paint(Color(0.80, 0.90, 1.0, 0.42), 0.0)
	_rain = _shower(1500, 0.75, Vector2(0.022, 0.85), _rain_paint)
	var falls: ParticleProcessMaterial = _rain.process_material
	falls.direction = Vector3(0.10, -1, 0.04)
	falls.spread = 1.5
	falls.initial_velocity_min = 17.0
	falls.initial_velocity_max = 20.0
	falls.gravity = Vector3.ZERO
	_rain.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	_snow_paint = _paint(Color(1, 1, 1, 0.95), 1.0)
	# Snow in three depths: a curtain of ordinary flakes, a fine flurry behind them, and a few big soft ones
	# that sweep past close to you.
	_snow = _flakes(2600, 5.8, 0.13, _snow_paint, Vector3(17, 2.0, 17), Vector2(1.9, 3.1), 0.55)
	_flurry = _flakes(1800, 5.2, 0.07, _snow_paint, Vector3(19, 2.0, 19), Vector2(2.2, 3.4), 0.30)
	_near_paint = _paint(Color(1, 1, 1, 0.55), 1.0)
	_near_paint.set_shader_parameter("close", 1.0)
	_near = _flakes(120, 3.4, 0.21, _near_paint, Vector3(9, 1.5, 9), Vector2(2.3, 3.4), 0.8)
	_season = int(year())
	_show()


func _paint(tint: Color, flake: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/falling.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("round_", flake)
	return m


func _shower(many: int, lasts: float, size: Vector2, paint: Material) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = many
	p.lifetime = lasts
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-22, -18, -22), Vector3(44, 30, 44))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(17, 1.5, 17)
	p.process_material = proc
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = paint
	p.draw_pass_1 = quad
	add_child(p)
	return p


func _flakes(many: int, lasts: float, size: float, paint: Material, area: Vector3, falls: Vector2, swing: float) -> GPUParticles3D:
	var p := _shower(many, lasts, Vector2(size, size), paint)
	var how := ShaderMaterial.new()
	how.shader = preload("res://shaders/snowfall.gdshader")
	how.set_shader_parameter("area", area)
	how.set_shader_parameter("fall_low", falls.x)
	how.set_shader_parameter("fall_high", falls.y)
	how.set_shader_parameter("swing", swing)
	p.process_material = how
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD
	return p


## Where in the year it is: 0 is the start of spring, 1 summer, 2 autumn, 3 winter.
func year() -> float:
	return fposmod((day.days + day.time) / Tuning.num("season_days"), 4.0)


func season() -> String:
	return SEASONS[int(year())]


## Something from LOOKS, sliding over into the next season's near the end of this one.
func _now(what: String) -> Variant:
	var at := year()
	return lerp(LOOKS[int(at)][what], LOOKS[(int(at) + 1) % 4][what], smoothstep(TURNING, 1.0, fmod(at, 1.0)))


## How cold it is out in the open, 0 (just right) to about 100.
func cold() -> float:
	return lerpf(_now("day"), _now("night"), day.darkness()) + strength * (10.0 if falling == "snow" else 18.0)


## 0 to 1: how much sky is covered.
func clouds() -> float:
	return strength


## Is the pond frozen over? The river keeps running.
func frozen() -> bool:
	return ice >= 0.5


func winter() -> bool:
	return season() == "Winter"


## Straight to the next season, or another sort of weather (from the debug menu).
func skip_season() -> void:
	var each := Tuning.num("season_days")
	day.days = ceili((floorf(year()) + 1.0) * each - day.time) + int(4.0 * each) * floori(day.days / (4.0 * each))


func change(to: String, hard := 1.0) -> void:
	if falling != "" and to != falling:
		stopped.emit(falling)
	if to != "" and to != falling:
		started.emit(to)
		if strength <= 0.05:
			_last = to
	falling = to
	_most = hard
	_left = randf_range(80.0, 160.0) if to != "" else Tuning.num("dry_time")


func _process(delta: float) -> void:
	if not held:
		_left -= delta
		if _left <= 0.0:
			if falling != "" or randf() > _now("falls"):
				change("")
			else:
				change("snow" if cold_enough() else "rain", randf_range(0.55, 1.0))
	if _last != falling and falling != "":  # rain turning to snow: one stops before the other starts
		strength = move_toward(strength, 0.0, delta * 0.2)
		if strength <= 0.0:
			_last = falling
	else:
		strength = move_toward(strength, _most if falling != "" else 0.0, delta * 0.12)
	var snowing := strength if _last == "snow" else 0.0
	var raining := strength if _last == "rain" else 0.0
	# Snow builds up as it falls, stays all winter and melts when it's over. Rain washes it away.
	if snowing > 0.1:
		snow = minf(snow + delta * 0.014 * snowing, 1.0)
	elif cold_enough():
		snow = move_toward(snow, maxf(snow * 0.999, 0.45), delta * 0.006)
	else:
		snow = maxf(snow - delta * (0.012 + 0.02 * raining), 0.0)
	wet = move_toward(wet, 1.0 if raining > 0.2 else 0.0, delta * (0.08 if raining > 0.2 else 0.02))
	ice = move_toward(ice, 1.0 if winter() else 0.0, delta / 40.0)
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		_lay_snow()
		if raining > 0.4:
			for plot: Soil in farm.plots.values():
				if plot.wet < 0.5:
					plot.water()
	if int(year()) != _season:
		_season = int(year())
		season_changed.emit(season())
	_show()


## Whether what falls is snow.
func cold_enough() -> bool:
	return _now("day") > 38.0


func _show() -> void:
	var snowing := strength if _last == "snow" else 0.0
	var raining := strength if _last == "rain" else 0.0
	for each: Array in [["snow", snow], ["rain", raining], ["wet", wet], ["ice", ice], ["season_grass", _linear(_now("grass"))], ["season_leaf", _linear(_now("leaf"))]]:
		RenderingServer.global_shader_parameter_set(each[0], each[1])
	player.ice = frozen()
	BerryBush.winter = winter()
	Soil.winter = winter()
	for pad: Node3D in get_tree().get_nodes_in_group("lilies"):
		pad.visible = ice < 0.3
	var here := player.position
	var inside := builder.indoors(here)
	RenderingServer.global_shader_parameter_set("shelter", Vector4(here.x, here.y, here.z, 3.4 if inside else 0.0))
	var light := lerpf(1.0, 0.30, day.darkness())
	_rain_paint.set_shader_parameter("light", light)
	_snow_paint.set_shader_parameter("light", light)
	_near_paint.set_shader_parameter("light", light)
	_rain.position = here + Vector3(-0.6, HIGH, 0)
	_rain.emitting = raining > 0.02
	_rain.amount_ratio = clampf(raining, 0.05, 1.0)
	for each: GPUParticles3D in [_snow, _flurry, _near]:
		each.position = here + Vector3(-2.2, HIGH * 0.85, -0.8)
		each.emitting = snowing > 0.02
		each.amount_ratio = clampf(snowing, 0.05, 1.0)
	# The close ones pass between her and the camera.
	var camera := get_viewport().get_camera_3d()
	if camera:
		_near.position = here.lerp(camera.global_position, 0.55) + Vector3(-1.5, 6.0, -0.5)
	day.clouds = strength
	day.chill = clampf((_now("day") - 20.0) / 32.0, 0.0, 1.0)


func _linear(c: Color) -> Vector4:
	return Vector4(c.r, c.g, c.b, c.a)


## Puts snow on stones, logs and roofs, and takes it off again.
func _lay_snow() -> void:
	var blooming := day.chill < 0.4 and snow < 0.35
	for flower: Node3D in get_tree().get_nodes_in_group("flowers"):
		flower.visible = blooming
	var on := snow > 0.03
	Make.frost = preload("res://shaders/frost.tres") if on else null
	if on != _frosted:
		_frosted = on
		if _white.is_empty():
			for mi: GeometryInstance3D in scenery.find_children("*", "MeshInstance3D", true, false):
				if _still(mi):
					_white.append(mi)
		for mi in _white:
			if is_instance_valid(mi):
				mi.material_overlay = Make.frost
	# Things get built all the time, so these are looked at again and again.
	if on or not get_tree().get_nodes_in_group("frosted").is_empty():
		for s: Structure in builder.structures:
			# Floors are kept swept, and between the logs of a wall it only looks stripy.
			if on and (s.slot() in ["floor", "edge", "wall"] or (s.slot() != "roof" and builder.indoors(s.position))):
				continue
			for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
				if mi.has_meta("faded") or mi.material_overlay == Make.frost:
					continue
				mi.material_overlay = Make.frost
				if on:
					mi.add_to_group("frosted")
				else:
					mi.remove_from_group("frosted")


## Leaves sway, so snow is painted on those by their own shader instead.
func _still(mi: MeshInstance3D) -> bool:
	if mi.global_position.y < Terrain.WATER_LEVEL + 0.2 and scenery.terrain.pond_distance(mi.global_position.x, mi.global_position.z) < Terrain.POND_RADIUS - 0.5:
		return false  # lily pads
	if mi.mesh == null or mi.material_override is ShaderMaterial:
		return false
	for i in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(i) is ShaderMaterial:
			return false
	return true


func save() -> Dictionary:
	return {"days": day.days, "each": Tuning.num("season_days"), "falling": falling, "strength": strength, "most": _most, "left": _left, "last": _last, "snow": snow, "wet": wet, "ice": ice}


func restore(from: Dictionary) -> void:
	day.days = from.get("days", 0)
	falling = from.get("falling", "")
	strength = from.get("strength", 0.0)
	_most = from.get("most", 1.0)
	_left = from.get("left", 200.0)
	_last = from.get("last", "")
	snow = from.get("snow", 0.0)
	wet = from.get("wet", 0.0)
	ice = from.get("ice", 1.0 if winter() else 0.0)
	_season = int(year())
	_show()


## A new game that begins in this season: "Winter" is already white and frozen.
func begin(name_: String) -> void:
	day.days = roundi(maxi(SEASONS.find(name_), 0) * Tuning.num("season_days"))
	began = day.days
	ice = 1.0 if winter() else 0.0
	snow = 0.75 if winter() else 0.0
	_season = int(year())
	_show()
