class_name Sounds
extends Node3D
## Everything you hear. Water and fire get louder as you approach, birds call from the trees
## around you, and play() handles one-off sounds such as footsteps and chopping.

const FOLDER := "res://sounds/"
const VOICES := 20

var terrain: Terrain
var player: Player
var scenery: Scenery
var campfire: Campfire
var day: DayNight
var weather: Weather
var played := {}  # name -> how many times it has been heard (used by the automatic test)
var loops := {}  # name -> its player

## Sounds that borrow another one until they have a recording of their own.
const BORROWED := {"jump": "whoosh"}

var _library := {}  # "chop" -> [chop_1, chop_2, ...]
var _last := {}  # so the same recording is never used twice in a row
var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice := 0
var _ears := AudioListener3D.new()
var _bird_wait := 2.0
var _ember_wait := 1.0
var _owl_wait := 12.0


func _ready() -> void:
	_make_buses()
	_load_library()
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.max_distance = 60.0
		add_child(voice)
		_voices.append(voice)
	add_child(_ears)
	_ears.make_current()

	_surround("forest", "Nature", -3.0)
	_surround("birds_far", "Nature", -5.0)
	_surround("crickets", "Crickets", 0.0)
	for name_: String in ["rain", "wind"]:
		if ResourceLoader.exists(FOLDER + name_ + ".ogg"):
			_surround(name_, "Weather", -80.0)
	_place("waterfall", Vector3(Terrain.FALLS.x, 0.8, Terrain.FALLS.y), 0.0, 4.5, 45.0)
	_place("river", Vector3.ZERO, -6.0, 2.2, 22.0)
	_place("lapping", Vector3.ZERO, -9.0, 1.6, 14.0)
	_place("campfire", Vector3(0, 0.4, 0), 2.0, 2.0, 18.0)
	_place("sizzle", Vector3(0, 0.5, 0), -2.0, 2.0, 15.0)
	loops["sizzle"].stream_paused = true
	_place("furnace", Vector3(0, 0.5, 0), -2.0, 2.0, 15.0)
	loops["furnace"].stream_paused = true
	_place("torch", Vector3.ZERO, -7.0, 1.2, 9.0, "torch" if ResourceLoader.exists(FOLDER + "torch.ogg") else "campfire")
	loops["torch"].stream_paused = true
	if ResourceLoader.exists(FOLDER + "ice_glide.ogg"):
		_place("ice_glide", Vector3.ZERO, -60.0, 5.0, 30.0)
		loops["ice_glide"].bus = "Effects"
		loops["ice_glide"].stream_paused = true
	for name_: String in ["loom", "tanning_rack", "cauldron"]:
		if ResourceLoader.exists(FOLDER + name_ + ".ogg"):
			_place(name_, Vector3.ZERO, -4.0, 2.0, 14.0)
			loops[name_].stream_paused = true


## Ears stand where the camper is, facing the way the camera does.
func _process(delta: float) -> void:
	_set_volume("Music", Tuning.num("music_volume"))
	_set_volume("Nature", Tuning.num("nature_volume"))
	_set_volume("Effects", Tuning.num("effects_volume"))
	_set_volume("Gear", Tuning.num("gear_volume"))
	_set_volume("Crickets", Tuning.num("cricket_volume"))
	_set_volume("Weather", Tuning.num("weather_volume"))
	var here := player.position
	_ears.global_transform = Transform3D(Basis(Vector3.UP, player.camera_yaw), here + Vector3(0, 1.3, 0))

	# The river and the shore are long, so their sound slides along to the closest bit.
	var flat := Vector2(here.x, here.z)
	var best := Vector2.INF
	for path: PackedVector2Array in [terrain.inflow, terrain.outflow]:
		for i in path.size() - 1:
			var near := Geometry2D.get_closest_point_to_segment(flat, path[i], path[i + 1])
			if near.distance_squared_to(flat) < best.distance_squared_to(flat):
				best = near
	loops["river"].position = Vector3(best.x, -0.2, best.y)
	var shore := Terrain.POND + (flat - Terrain.POND).limit_length(Terrain.POND_RADIUS)
	loops["lapping"].position = Vector3(shore.x, -0.2, shore.y)

	loops["lapping"].volume_db = -9.0 + linear_to_db(maxf(1.0 - weather.ice, 0.0001))
	loops["campfire"].volume_db = 2.0 + linear_to_db(maxf(campfire.strength(), 0.0001))

	_bird_wait -= delta
	if _bird_wait <= 0.0:
		_bird_wait = randf_range(2.5, 8.0)
		if day.darkness() < 0.3 and randf() > weather.strength * 0.9:
			_sing()
	# At night the birds go quiet, the wind drops and the crickets take over, with an owl now and then.
	var dark := day.darkness()
	# Rain and snow hush them all, and there are no crickets in winter.
	var wild := weather.strength
	loops["birds_far"].volume_db = -5.0 + linear_to_db(maxf((1.0 - dark) * (1.0 - 0.85 * wild), 0.0001))
	var raining: float = wild if weather._last == "rain" else 0.0
	if loops.has("rain"):
		loops["rain"].volume_db = linear_to_db(maxf(raining, 0.0001)) + (-7.0 if player.indoors() else 0.0)
	if loops.has("wind"):
		loops["wind"].volume_db = linear_to_db(maxf(maxf(wild - raining, day.chill * 0.35), 0.0001)) + (-6.0 if player.indoors() else 0.0)
	loops["forest"].volume_db = lerpf(-3.0, -9.0, dark)
	loops["crickets"].volume_db = lerpf(0.0, 8.0, dark) + linear_to_db(maxf((1.0 - wild) * (1.0 - day.chill), 0.0001))
	_owl_wait -= delta
	if _owl_wait <= 0.0:
		_owl_wait = randf_range(25.0, 65.0)
		if dark > 0.8:
			hoot()
	_ember_wait -= delta
	if _ember_wait <= 0.0 and campfire.lit():
		_ember_wait = randf_range(0.3, 2.2)
		play("ember", Vector3(0, 0.4, 0), randf_range(-16.0, -7.0), 0.25, "Nature", 2.0)


## Plays one of the recordings called `name_`. Leave `at` out for sounds with no place, like menus.
func play(name_: String, at := Vector3.INF, volume := 0.0, wobble := 0.06, bus := "Effects", reach := 6.0) -> void:
	var options: Array = _library.get(name_, _library.get(BORROWED.get(name_, ""), []))
	if options.is_empty():
		push_warning("No sound called " + name_)
		return
	var pick := randi() % options.size()
	if options.size() > 1 and pick == _last.get(name_, -1):
		pick = (pick + 1) % options.size()
	_last[name_] = pick
	played[name_] = played.get(name_, 0) + 1

	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stop()
	voice.stream = options[pick]
	voice.bus = bus
	voice.volume_db = volume
	voice.unit_size = reach
	voice.pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
	voice.position = at if at != Vector3.INF else player.position + Vector3(0, 1.3, 0)
	voice.play()


## Something she carries knocking against her: her "pack", a tool at her "hip" or the ones on her "back".
## `hard` is 0 for a gentle sway and 1 for landing from a jump.
func rattle(what: String, hard: float) -> void:
	if has("gear_" + what):
		if what == "back":  # straps and rings swing on for a moment after the step that shook them
			await get_tree().create_timer(randf_range(0.05, 0.14)).timeout
		play("gear_" + what, player.position, lerpf(-20.0, -11.0, hard) + {"hip": -2.0, "back": -4.0}.get(what, 0.0), 0.08, "Gear")


## For sounds that may not have been picked yet: plays it if it's there.
func maybe(name_: String, at := Vector3.INF, volume := 0.0) -> void:
	if has(name_):
		play(name_, at, volume)


func either(name_: String, otherwise: String, at := Vector3.INF, volume := 0.0) -> void:
	play(name_ if has(name_) else otherwise, at, volume)


## Same as play(), after a pause.
func play_later(wait: float, name_: String, at := Vector3.INF, volume := 0.0) -> void:
	await get_tree().create_timer(wait).timeout
	play(name_, at, volume)


func footstep(ground: String, running: bool) -> void:
	var volume: float = {"grass": -15.0, "dirt": -14.0, "sand": -15.0, "stone": -13.0, "wood": -16.0, "water": -10.0}[ground]
	if weather.snow > 0.5 and ground in ["grass", "dirt", "sand"] and has("step_snow"):
		play("step_snow", player.position, -14.0 + (4.0 if running else 0.0), 0.1)
		return
	play("step_" + ground, player.position, volume + (4.0 if running else 0.0), 0.1)


func eating() -> void:
	for wait in [0.2, 0.48, 0.76]:
		play_later(wait, "eat", Vector3.INF, -7.0)


## Coming down from a jump: both feet at once.
func landing(ground: String) -> void:
	footstep(ground, true)
	play("land", player.position, -9.0)


## Where food is cooking ("sizzle"), iron is melting ("furnace") or a "torch" is burning, or Vector3.INF if nothing is.
func working(what: String, at: Vector3) -> void:
	if not loops.has(what):
		return
	loops[what].stream_paused = at == Vector3.INF
	if at != Vector3.INF:
		loops[what].position = at + Vector3(0, 0.5, 0)


## Blades running over the ice: `much` is 0 for standing still and 1 for flat out.
func glide(at: Vector3, much: float) -> void:
	if not loops.has("ice_glide"):
		return
	loops["ice_glide"].stream_paused = much < 0.02
	loops["ice_glide"].position = at
	loops["ice_glide"].volume_db = -6.0 + linear_to_db(maxf(pow(much, 1.3), 0.0001))
	loops["ice_glide"].pitch_scale = lerpf(0.86, 1.10, much)


## A bird somewhere in the trees nearby.
func _sing() -> void:
	var perches := scenery.harvestables.filter(func(h: Harvestable) -> bool:
		var d := h.position.distance_to(player.position)
		return h.kind == "tree" and h.alive and d > 5.0 and d < 22.0)
	if not perches.is_empty():
		play("bird", perches.pick_random().position + Vector3(0, 4.0, 0), randf_range(-13.0, -6.0), 0.08, "Birds", 9.0)


## An owl, further off than the birds.
func hoot() -> void:
	var perches := scenery.harvestables.filter(func(h: Harvestable) -> bool:
		var d := h.position.distance_to(player.position)
		return h.kind == "tree" and h.alive and d > 12.0 and d < 30.0)
	if has("owl") and not perches.is_empty():
		play("owl", perches.pick_random().position + Vector3(0, 4.0, 0), randf_range(-12.0, -7.0), 0.05, "Birds", 12.0)


func has(name_: String) -> bool:
	return _library.has(name_)


func _load_library() -> void:
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".wav"):
			var name_ := file.get_basename()
			var parts := name_.rsplit("_", true, 1)
			if parts.size() == 2 and parts[1].is_valid_int():
				name_ = parts[0]
			_library.get_or_add(name_, []).append(load(FOLDER + file))


func _loop(name_: String) -> AudioStream:
	var stream: AudioStreamOggVorbis = load(FOLDER + name_ + ".ogg")
	stream.loop = true
	return stream


func _surround(name_: String, bus: String, volume: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _loop(name_)
	p.bus = bus
	p.volume_db = volume
	add_child(p)
	p.play(randf() * p.stream.get_length())
	loops[name_] = p


func _place(name_: String, at: Vector3, volume: float, reach: float, furthest: float, file := name_) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _loop(file)
	p.bus = "Nature"
	p.volume_db = volume
	p.unit_size = reach
	p.max_distance = furthest
	p.position = at
	add_child(p)
	p.play(randf() * p.stream.get_length())
	loops[name_] = p


func _make_buses() -> void:
	if AudioServer.get_bus_index("Nature") >= 0:
		return
	for bus: Array in [["Nature", "Master"], ["Effects", "Master"], ["Gear", "Effects"], ["Birds", "Nature"], ["Crickets", "Nature"], ["Weather", "Master"], ["Music", "Master"]]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus[0])
		AudioServer.set_bus_send(i, bus[1])
	# A little echo makes the birds sound far off among the trees.
	var echo := AudioEffectReverb.new()
	echo.room_size = 0.75
	echo.damping = 0.7
	echo.wet = 0.22
	echo.dry = 0.85
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Birds"), echo)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())


func _set_volume(bus: String, percent: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(percent / 100.0, 0.0001)))
