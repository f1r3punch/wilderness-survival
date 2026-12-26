class_name DayNight
extends Node3D
## The sky, the sun and the moon. A whole day takes 20 minutes: 14 of daylight and 6 of night.
## One light does both jobs: it fades out at dusk and comes back up as the moon.

signal night_fell
signal day_broke

const START := 0.12  # a new game begins in the morning
const NIGHT := 0.70  # how far through the whole day the sun goes down
const DARK := 0.77  # and when it's properly night

## How everything looks through the day: [when, light colour, light strength, sky top, sky edge, haze, shade colour, shade strength].
const LOOKS: Array[Array] = [
	[0.00, Color(1.00, 0.62, 0.45), 0.75, Color(0.24, 0.28, 0.52), Color(0.98, 0.64, 0.52), Color(0.58, 0.46, 0.55), Color(0.52, 0.52, 0.75), 0.80],
	[0.08, Color(1.00, 0.78, 0.56), 1.15, Color(0.25, 0.38, 0.62), Color(0.95, 0.76, 0.60), Color(0.62, 0.54, 0.56), Color(0.54, 0.55, 0.76), 0.66],
	[0.30, Color(1.00, 0.89, 0.74), 1.18, Color(0.26, 0.47, 0.74), Color(0.78, 0.82, 0.80), Color(0.60, 0.62, 0.62), Color(0.58, 0.61, 0.76), 0.68],
	[0.46, Color(1.00, 0.82, 0.60), 1.24, Color(0.25, 0.38, 0.64), Color(0.90, 0.76, 0.62), Color(0.60, 0.54, 0.56), Color(0.55, 0.56, 0.76), 0.66],
	[0.58, Color(1.00, 0.70, 0.44), 1.22, Color(0.22, 0.24, 0.48), Color(0.95, 0.60, 0.42), Color(0.55, 0.42, 0.50), Color(0.52, 0.52, 0.76), 0.65],
	[0.67, Color(1.00, 0.50, 0.30), 0.80, Color(0.18, 0.17, 0.40), Color(0.92, 0.44, 0.36), Color(0.44, 0.31, 0.43), Color(0.47, 0.45, 0.72), 0.62],
	[0.725, Color(0.80, 0.52, 0.62), 0.00, Color(0.09, 0.10, 0.27), Color(0.42, 0.28, 0.42), Color(0.24, 0.21, 0.36), Color(0.42, 0.41, 0.72), 0.52],
	[0.78, Color(0.50, 0.62, 1.00), 0.30, Color(0.01, 0.02, 0.06), Color(0.05, 0.07, 0.16), Color(0.03, 0.045, 0.11), Color(0.24, 0.31, 0.74), 0.15],
	[0.93, Color(0.50, 0.62, 1.00), 0.30, Color(0.01, 0.02, 0.06), Color(0.05, 0.07, 0.16), Color(0.03, 0.045, 0.11), Color(0.24, 0.31, 0.74), 0.15],
	[0.975, Color(0.75, 0.66, 0.85), 0.00, Color(0.12, 0.14, 0.33), Color(0.55, 0.38, 0.45), Color(0.32, 0.28, 0.42), Color(0.46, 0.48, 0.74), 0.58],
]

var time := START  # 0 is sunrise, 1 is the next one
var stopped := false  # the automatic test holds the sun still for its pictures
var _env := Environment.new()
var _sky := ProceduralSkyMaterial.new()
var _light := DirectionalLight3D.new()
var _sky_at := -1.0  # when the sky was last painted; it's slow to do, so not every frame
var _was_night := false


func _ready() -> void:
	_sky.ground_bottom_color = Color(0.12, 0.12, 0.16)
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.7
	_env.glow_bloom = 0.05
	_env.ssao_enabled = true
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 30.0
	_env.fog_depth_end = 80.0
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)
	_light.shadow_enabled = true
	_light.shadow_blur = 1.5
	_light.directional_shadow_max_distance = 55.0
	add_child(_light)
	set_time(time)


func _process(delta: float) -> void:
	if stopped:
		return
	time = fposmod(time + delta / Tuning.num("day_length"), 1.0)
	_paint()
	if is_night() != _was_night:
		_was_night = is_night()
		if _was_night:
			night_fell.emit()
		else:
			day_broke.emit()


## Jumps to a moment without announcing nightfall or morning.
func set_time(to: float) -> void:
	time = fposmod(to, 1.0)
	_was_night = is_night()
	_sky_at = -1.0
	_paint()


func is_night() -> bool:
	return time > NIGHT and time < 0.97


## 0 by day, 1 in the middle of the night, and in between at dusk and dawn.
func darkness() -> float:
	return smoothstep(NIGHT - 0.02, DARK, time) * (1.0 - smoothstep(0.93, 0.985, time))


## How far the glowing bugs have come out: only once the last daylight has gone, and home again before dawn.
func bugs_out() -> float:
	return smoothstep(0.725, 0.785, time) * (1.0 - smoothstep(0.92, 0.96, time))


func _paint() -> void:
	var i := LOOKS.size() - 1
	while i > 0 and LOOKS[i][0] > time:
		i -= 1
	var a: Array = LOOKS[i]
	var b: Array = LOOKS[(i + 1) % LOOKS.size()]
	var t := smoothstep(0.0, 1.0, (time - a[0]) / fposmod(b[0] - a[0], 1.0))
	_light.light_color = (a[1] as Color).lerp(b[1], t)
	_light.light_energy = lerpf(a[2], b[2], t)
	_light.visible = _light.light_energy > 0.005
	_env.fog_light_color = (a[5] as Color).lerp(b[5], t)
	_env.ambient_light_color = (a[6] as Color).lerp(b[6], t)
	_env.ambient_light_energy = lerpf(a[7], b[7], t)
	if absf(time - _sky_at) > 0.003:
		_sky_at = time
		_sky.sky_top_color = (a[3] as Color).lerp(b[3], t)
		_sky.sky_horizon_color = (a[4] as Color).lerp(b[4], t)
		_sky.ground_horizon_color = _env.fog_light_color

	# The sun goes from one side to the other, low at both ends. The moon takes the same road at night.
	var dusk: float = LOOKS[6][0]
	var dawn: float = LOOKS[9][0]
	var moon := time > dusk and time < dawn
	var along := (time - dusk) / (dawn - dusk) if moon else fposmod(time - dawn, 1.0) / (dusk + 1.0 - dawn)
	var high := 24.0 + 20.0 * sin(along * PI) if moon else 20.0 + 38.0 * sin(along * PI)  # a lower moon throws longer shadows
	_light.rotation = Vector3(-deg_to_rad(high), deg_to_rad(lerpf(58.0, -72.0, along)), 0)
