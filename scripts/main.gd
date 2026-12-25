extends Node3D
## Puts the forest clearing together and runs berry picking and the camera.

const CAMERA_YAW := PI / 6.0
const PICK_RANGE := 1.8
const BUSH_SPOTS: Array[Vector2] = [
	Vector2(3.8, -2.8), Vector2(5.2, 1.6), Vector2(-1.8, -5.6), Vector2(-4.6, 6.0),
	Vector2(10.5, -6.0), Vector2(-9.0, -8.5), Vector2(8.0, 8.5), Vector2(-15.0, 6.0)]

var berries := 0
var player := Player.new()
var bushes: Array[BerryBush] = []
var _terrain := Terrain.new()
var _hud := Hud.new()
var _camera := Camera3D.new()
var _zoom := 1.0
var _nearby: BerryBush


func _ready() -> void:
	_setup_input()
	_setup_sky_and_sun()
	add_child(_terrain)

	var scenery := Scenery.new()
	scenery.terrain = _terrain
	scenery.reserve(0, 0, 5.0)
	for i in BUSH_SPOTS.size():
		var spot := BUSH_SPOTS[i]
		scenery.reserve(spot.x, spot.y, 1.4)
		var bush := BerryBush.new()
		if i % 3 == 2:
			bush.berry_color = Color(0.30, 0.28, 0.95)
		bush.position = Vector3(spot.x, _terrain.height(spot.x, spot.y), spot.y)
		bushes.append(bush)
		add_child(bush)
	add_child(scenery)

	add_child(Campfire.new())

	player.position = Vector3(1.0, 0.2, 2.0)
	player.camera_yaw = CAMERA_YAW
	add_child(player)

	_camera.fov = 36.0
	add_child(_camera)
	_place_camera(1.0)
	add_child(_hud)


func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN], "pick": [KEY_F]}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for code: Key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			InputMap.action_add_event(action, event)


func _setup_sky_and_sun() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.24, 0.48)
	sky_mat.sky_horizon_color = Color(0.95, 0.60, 0.42)
	sky_mat.ground_horizon_color = Color(0.55, 0.40, 0.38)
	sky_mat.ground_bottom_color = Color(0.12, 0.12, 0.16)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.52, 0.76)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 30.0
	env.fog_depth_end = 80.0
	env.fog_light_color = Color(0.55, 0.42, 0.50)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.72, 0.46)
	sun.light_energy = 1.25
	sun.rotation = Vector3(deg_to_rad(-34.0), deg_to_rad(-48.0), 0)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)


func _place_camera(weight: float) -> void:
	var offset := Vector3(0, 14.0, 17.0).rotated(Vector3.UP, CAMERA_YAW) * _zoom
	var target := player.position + Vector3(0, 0.6, 0)
	_camera.position = _camera.position.lerp(target + offset, weight)
	_camera.look_at(_camera.position - offset)


func _process(delta: float) -> void:
	_place_camera(1.0 - exp(-8.0 * delta))
	_nearby = null
	var best := PICK_RANGE
	for bush in bushes:
		var d := Vector2(bush.position.x - player.position.x, bush.position.z - player.position.z).length()
		if bush.ripe and d < best:
			best = d
			_nearby = bush
	_hud.show_prompt(_nearby != null)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pick") and _nearby:
		pick(_nearby)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(_zoom - 0.08, 0.55)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_zoom + 0.08, 1.45)


func pick(bush: BerryBush) -> void:
	var got := bush.harvest()
	if got == 0:
		return
	berries += got
	_hud.set_berries(berries)

	var pop := Label3D.new()
	pop.text = "+%d" % got
	pop.font_size = 96
	pop.outline_size = 24
	pop.pixel_size = 0.006
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.no_depth_test = true
	pop.position = bush.position + Vector3(0, 1.3, 0)
	add_child(pop)
	var t := create_tween().set_parallel()
	t.tween_property(pop, "position:y", pop.position.y + 1.0, 0.9)
	t.tween_property(pop, "modulate:a", 0.0, 0.9).set_delay(0.3)
	t.chain().tween_callback(pop.queue_free)
