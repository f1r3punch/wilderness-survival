extends Node3D
## Puts the forest together and runs interaction, crafting, cooking, health, hunger and the camera.

const CAMERA_YAW := PI / 6.0
const CAMERA_PITCH := 0.6889  # how steeply the camera looks down
const CAMERA_DISTANCE := 22.02
const PICK_RANGE := 1.8
const FIRE_RANGE := 2.4
const CAMP_SPAWN := Vector3(1.0, 0.2, 2.0)
const SAVE_EVERY := 10.0
const HEALTH_PER_SECOND := 1.0  # lost for each empty bar: 100 seconds with one, 50 with both
const HEAL_PER_SECOND := 0.6
const HEAL_ABOVE := 40.0  # food and water both need to be over this to heal
const HUNGER_PER_SECOND := 0.22  # a full bar lasts about seven and a half minutes
const THIRST_PER_SECOND := 0.3  # a full bar lasts about five and a half minutes

var player := Player.new()
var inventory := Inventory.new()
var bushes: Array[BerryBush] = []
var scenery := Scenery.new()
var fishing := Fishing.new()
var campfire := Campfire.new()
var builder := Builder.new()
var hunting := Hunting.new()
var farm := Farm.new()
var trader := Trader.new()
var map := WorldMap.new()
var chosen_seed := ""  # picked in the seed selector
var health := 100.0
var dead := false
var hunger := 100.0
var thirst := 100.0
var _unzipped := false  # the backpack
var _reading := false  # the journal
var bleeding := 0.0  # seconds of it left
var warmth := 100.0
var energy := 100.0
var tired := false  # it ran out, and she hasn't rested enough since
var _yawn_wait := 0.0
var _belly_wait := 0.0  # seconds until her stomach growls again, while she's hungry
var _mouth_wait := 0.0
var _cold_hint := 0.0  # seconds until it may be mentioned again
var _breath_wait := 2.0
var _mending := 0.0  # health still on its way from a potion
var _drip_wait := 0.0
var hud := Hud.new()
var debug := DebugMenu.new()
var ring := WorkRing.new()  # how far along chopping or mining is
var settings := SettingsMenu.new()
var grass := Grass.new()
var sounds := Sounds.new()
var _terrain: Terrain
var day := DayNight.new()
var fireflies := Fireflies.new()
var footsteps := Footsteps.new()
var ice_marks := IceMarks.new()
var ambience := Ambience.new()
var weather := Weather.new()
var torches: Array[Torch] = []  # standing in the ground
var _camera := Camera3D.new()
const TURN_SPEED := 2.2  # radians a second
const SLEEP_HUNGER := 12.0  # what a night in bed costs
const SLEEP_THIRST := 15.0
const CHEST_RANGE := 15.0  # crafting can use what is in chests this close
const ENERGY_PER_SECOND := 100.0 / 1800.0  # a full bar lasts 30 minutes, three days
const RESTED := 20.0  # energy at which she can run again after being worn out
const PECKISH := 35.0  # food or water below which she can be heard to need it
const TORCH_WARMS := 2.5  # how close a torch has to be to feel it
const TORCH_HEAT := 0.5  # warmth it gives a second
var _zoom := 1.0
var _yaw := CAMERA_YAW  # turned with Q and E, or fingers on the iPad
var _pitch := CAMERA_PITCH
var _chests_seen := 0
var _spin := 0.0  # how fast Q or E is turning the camera
var touch: TouchControls
var _target: Node3D  # the bush, pickup, tree or rock in reach
var _rustle_wait := 0.0  # until the next rustle of a bush she is pushing through
var _action := ""  # "bush", "pickup", "harvest", "fire", "fish", "drink", "build", "hunt", "structure" or ""
var _aim_override := Vector3.INF  # the automatic test points here instead of using the mouse
var _was_starving := false
var _spear_slot := 0  # where the spear goes back to after a throw
var _spear_hint := true
var _busy := 0.0  # short pause between swings
var _bow_hint := true
var _torch_hint := true
var _burned := 0.0  # part of a second the torch in hand has burned
var _save_wait := SAVE_EVERY
var _rot_wait := 0.0  # seconds since food last grew older
var _leaving := false  # starting over: this game must not be saved again
var stage := false  # only the scenery behind the main menu: nobody plays and nothing is saved
var start_season := ""  # the season a new game begins in
var land := 0  # which land a new game is in (see Land); a saved one remembers its own
var music := Music.new()


func _ready() -> void:
	_setup_input()
	add_child(day)
	Land.lay(0 if stage else SaveGame.land_of(land))
	_terrain = Terrain.new()
	add_child(_terrain)

	scenery.terrain = _terrain
	scenery.reserve(0, 0, 5.0)
	for i in Scenery.BUSHES.size():
		var spot := Scenery.BUSHES[i]
		scenery.reserve(spot.x, spot.y, 1.4)
		var bush := BerryBush.new()
		if i % 3 == 2:
			bush.berry_color = Color(0.30, 0.28, 0.95)
		bush.position = Vector3(spot.x, _terrain.height(spot.x, spot.y), spot.y)
		bushes.append(bush)
		add_child(bush)
	add_child(scenery)
	for i in Scenery.OUTER_BUSHES.size():
		var spot := Scenery.OUTER_BUSHES[i]
		var bush := BerryBush.new()
		if i % 2 == 0:
			bush.berry_color = Color(0.30, 0.28, 0.95)
		bush.position = Vector3(spot.x, _terrain.height(spot.x, spot.y), spot.y)
		bushes.append(bush)
		add_child(bush)

	add_child(campfire)
	fishing.near = func() -> Vector3: return player.position
	var pool := Terrain.FALLS - _terrain.cliff_back * 1.5
	fishing.falls = Vector3(pool.x, _terrain.river_at(pool.x, pool.y).y, pool.y)
	fishing.falls_way = atan2(_terrain.cliff_back.x, _terrain.cliff_back.y)
	add_child(fishing)
	fishing.splashed.connect(func(at: Vector3, loud: float) -> void: sounds.either("fish_splash", "plop", at, -11.0 + 5.0 * loud))

	player.position = CAMP_SPAWN
	player.camera_yaw = CAMERA_YAW
	player.terrain = _terrain
	add_child(player)

	builder.terrain = _terrain
	builder.scenery = scenery
	builder.player = player
	player.floor_height = builder.floor_height
	player.log_height = campfire.log_top
	scenery.surface = builder.floor_height
	scenery.standing = func() -> Array: return builder.structures
	builder.obstacles.assign(bushes)
	builder.obstacles.append(campfire)
	builder.obstacles.append_array(scenery.landmarks)
	add_child(builder)
	hunting.terrain = _terrain
	hunting.scenery = scenery
	hunting.player = player
	hunting.builder = builder
	hunting.campfire = campfire
	hunting.farm = farm
	add_child(hunting)
	farm.terrain = _terrain
	farm.scenery = scenery
	farm.builder = builder
	farm.player = player
	farm.campfire = campfire
	farm.bushes = bushes
	farm.crow = hunting.crow
	scenery.bare = farm.soil_at
	grass.terrain = _terrain
	grass.scenery = scenery
	grass.player = player
	grass.camera = _camera
	grass.bare_spots = [[Trader.SPOT, 3.2, 0.0]]
	if Pier.built():
		for out in 5:
			grass.bare_spots.append([Pier.SPOT + Pier.WAY * (out - 0.6), 1.25, 0.0])
	scenery.lawn = grass
	add_child(grass)
	add_child(farm)
	farm.crow_landed.connect(_crow_came)
	farm.crop_eaten.connect(func(kind: String) -> void: hud.message("A crow ate %s! A scarecrow keeps them away." % _crop_name(kind)))
	trader.terrain = _terrain
	trader.scenery = scenery
	trader.builder = builder
	trader.player = player
	add_child(trader)
	hunting.wolves_warned.connect(func() -> void: hud.message("Wolves! Run back toward home!"))
	hunting.wolves_spooked.connect(func() -> void: hud.message("The wolves are afraid of your torch!"))
	hunting.torches = _burning_torches
	hunting.wolf_bit.connect(func(by: Wolf) -> void: _bitten(by, "wolf_bite", "wolves"))
	hunting.noise.connect(func(what: String, at: Vector3, volume: float, reach: float) -> void:
		sounds.play(what, at, volume, 0.08, "Effects", reach))
	hunting.stepped.connect(func(what: String, at: Vector3, volume: float) -> void:
		if sounds.has(what):
			sounds.play(what, at, volume, 0.1, "Effects", 3.5))
	hunting.bear.warned.connect(func() -> void: hud.message("A bear! This is its home. Run away!"))
	hunting.bear.bit.connect(func() -> void: _bitten())
	hunting.bear.beaten.connect(func() -> void: hud.message("You beat the bear!"))
	hunting.frozen = weather.frozen
	hunting.gator_warned.connect(func() -> void: hud.message("An alligator! Swim to the shore, quick!" if player.swimming else "An alligator! Step back from the water!"))
	hunting.gator_bit.connect(func(by: Gator) -> void: _bitten(by, "gator_bite", "alligator"))
	hunting.gator_beaten.connect(func() -> void: hud.message("You beat the alligator!"))
	hunting.landed.connect(func(at: Vector3) -> void: sounds.play("thud", at, -5.0))
	hunting.caught.connect(func(at: Vector3) -> void: sounds.play("hit_animal", at, -1.0))

	sounds.terrain = _terrain
	sounds.campfire = campfire
	sounds.player = player
	sounds.scenery = scenery
	sounds.day = day
	add_child(sounds)
	fireflies.terrain = _terrain
	fireflies.player = player
	fireflies.builder = builder
	fireflies.day = day
	fireflies.pond = scenery.flies
	add_child(fireflies)
	weather.player = player
	weather.builder = builder
	weather.farm = farm
	weather.scenery = scenery
	weather.day = day
	add_child(weather)
	footsteps.player = player
	footsteps.terrain = _terrain
	footsteps.weather = weather
	add_child(footsteps)
	ice_marks.player = player
	ice_marks.sounds = sounds
	add_child(ice_marks)
	player.trod.connect(footsteps.step)
	player.landed.connect(footsteps.land)
	ambience.player = player
	ambience.terrain = _terrain
	ambience.weather = weather
	ambience.day = day
	ambience.builder = builder
	ambience.scenery = scenery
	add_child(ambience)
	sounds.weather = weather
	weather.season_changed.connect(_season_came)
	weather.started.connect(func(kind: String) -> void:
		if not dead:
			hud.message("It's starting to rain. Your plants will like that." if kind == "rain" else "It's snowing!"))
	day.night_fell.connect(func() -> void:
		if not dead:
			hud.message("Night is falling. You can sleep in a tent or a bed." if builder.spawn_point() else "Night is falling. Make a tent and you can sleep till morning."))
	day.day_broke.connect(func() -> void:
		if not dead:
			hud.message("Good morning!"))
	player.stepped.connect(sounds.footstep)
	player.jumped.connect(func() -> void: sounds.play("jump", player.position, -15.0))
	player.landed.connect(sounds.landing)
	player.body.rattled.connect(sounds.rattle)
	player.body.pastimes.nibbled.connect(func() -> void: sounds.play("eat", player.position, -13.0))
	player.drew.connect(func() -> void: sounds.maybe("gear_draw", Vector3.INF, -15.0))
	player.dove.connect(func() -> void:
		sounds.play("swim_in", player.position, -5.0)
		footsteps.swim(1.0))
	player.stroked.connect(func(kind: String) -> void:
		sounds.play("tread" if kind == "tread" else "swim", player.position, {"tread": -13.0, "breast": -8.0, "crawl": -6.0}[kind], 0.08)
		footsteps.swim({"tread": 0.1, "breast": 0.25, "crawl": 0.5}[kind]))
	player.may_jump = func() -> bool: return not (hud.menu_open() or settings.is_open())
	fishing.bite.connect(func() -> void: sounds.play("bite", fishing.bobber_position(), -4.0))

	_camera.fov = 36.0
	add_child(_camera)
	_place_camera(1.0)
	hud.inventory = inventory
	hud.can_water = func() -> int: return farm.water
	hunting.spear_broke.connect(_broke)
	inventory.nearby = _chests_nearby
	inventory.changed.connect(func() -> void: player.body.wear(inventory.outfit()))
	add_child(hud)
	hud._root.add_child(ring)
	hud._root.move_child(ring, 0)  # under the menus
	add_child(debug)
	debug.setup(self, hud)
	add_child(settings)
	settings.setup(self, hud)
	hud.menu_pressed.connect(_toggle_settings)
	set_touch(settings.wants_touch())
	hud.craft_pressed.connect(craft)
	hud.page_turned.connect(func() -> void:
		if sounds.has("page_turn"):
			sounds.play("page_turn", Vector3.INF, -9.0, 0.05))
	hud.cook_pressed.connect(start_cooking)
	hud.smelt_pressed.connect(start_smelting)
	hud.repair_pressed.connect(repair)
	hud.eat_pressed.connect(consume)
	hud.wear_pressed.connect(change_clothes)
	hud.dressed.connect(func() -> void: sounds.either("clothes", "pick_berries", Vector3.INF, -9.0))
	hud.heart_beat.connect(func() -> void:
		if not dead:
			sounds.maybe("heartbeat", Vector3.INF, -9.0))
	hud.sell_pressed.connect(sell)
	hud.buy_pressed.connect(buy)
	hud.discard_pressed.connect(discard)
	hud.help_pressed.connect(_toggle_help)
	hud.seed_pressed.connect(func(id: String) -> void:
		chosen_seed = id
		sounds.play("click", Vector3.INF, -14.0))
	map.game = self
	add_child(map)
	hud.fuel_pressed.connect(feed_fire)
	hud.brew_fuel_pressed.connect(func() -> void: feed_cauldron(builder.usable(player.position)))
	hud.stove_fuel_pressed.connect(func() -> void: feed_stove(builder.usable(player.position)))
	hud.slot_clicked.connect(func() -> void: sounds.play("click", Vector3.INF, -14.0))
	if stage:
		music.first = 1.5
		music.gap = Vector2(12.0, 25.0)
		for each in hud._root.get_children():
			each.visible = false
		player.frozen = true
		hunting.truce = true
	elif SaveGame.restore(self):
		_place_camera(1.0)
		hud.message("Welcome back!")
	elif start_season != "":
		weather.begin(start_season)
	add_child(music)


## Swaps between the iPad controls and mouse and keyboard, also in the middle of a game.
func set_touch(on: bool) -> void:
	TouchControls.on = on
	if on and not touch and not stage:
		touch = TouchControls.new()
		touch.process_mode = Node.PROCESS_MODE_ALWAYS  # its Menu button closes the menu of a paused game
		add_child(touch)
		touch.setup(self, hud)
	elif not on and touch:
		touch._release_all()
		touch.queue_free()
		touch = null
	if not DisplayServer.is_touchscreen_available():
		Input.emulate_touch_from_mouse = on  # lets the mouse stand in for a finger on a PC
	hud.apply_controls()
	debug.apply_controls()
	grass.thicken()
	settings.rebuild()


func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_F], "jump": [KEY_SPACE], "bag": [KEY_TAB, KEY_I], "craft": [KEY_C], "help": [KEY_H], "run": [KEY_SHIFT], "debug": [KEY_F1], "close": [KEY_ESCAPE],
		"turn": [KEY_R], "pack": [KEY_X], "map": [KEY_M], "camera_left": [KEY_Q], "camera_right": [KEY_E]}
	for i in Inventory.HOTBAR:
		keys["slot_%d" % (i + 1)] = [KEY_1 + i]
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for code: Key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			InputMap.action_add_event(action, event)


func _camera_offset() -> Vector3:
	return Vector3(0, sin(_pitch), cos(_pitch)).rotated(Vector3.UP, _yaw) * CAMERA_DISTANCE * _zoom


## A finger dragging across the screen swings the camera around the camper.
func look(drag: Vector2) -> void:
	var before := _camera_offset()
	_yaw = wrapf(_yaw - drag.x * 0.006, -PI, PI)
	_pitch = clampf(_pitch + drag.y * 0.004, 0.45, 1.05)
	_camera.position += _camera_offset() - before
	player.camera_yaw = _yaw


## Swings the camera round the camper by an angle.
func turn_view(angle: float) -> void:
	look(Vector2(-angle / 0.006, 0.0))


## Q and E: speeds up and slows down gently.
func _turn_with_keys(delta: float) -> void:
	var push := 0.0
	if not dead and not settings.is_open():
		push = Input.get_axis("camera_right", "camera_left")
	_spin = lerpf(_spin, push * TURN_SPEED, 1.0 - exp(-10.0 * delta))
	if absf(_spin) > 0.01:
		turn_view(_spin * delta)


func zoom_by(factor: float) -> void:
	_zoom = clampf(_zoom * factor, 0.55, 1.45)


func _place_camera(weight: float) -> void:
	var offset := _camera_offset()
	var target := player.position + Vector3(0, 0.6, 0)
	_camera.position = _camera.position.lerp(target + offset, weight)
	_camera.look_at(_camera.position - offset)


func held_item() -> String:
	return inventory.id_at(hud.selected)


## What sort of tool is in hand, stone or iron: "axe", "bow" and so on, or "".
func held_kind() -> String:
	return "" if hands_full() else Items.kind_of(held_item())


## Swimming or sitting down: whatever she had in her hand is put away.
func hands_full() -> bool:
	return player.swimming or player.sitting


## The arrow the bow would shoot now: iron ones first.
func next_arrow() -> String:
	return "iron_arrow" if inventory.count("iron_arrow") > 0 else "arrow"


func can_holds() -> int:
	return Farm.CAN_FULL * Items.power(held_item())


## The tool in this slot has been used once. Says so when it's nearly done for, or when it breaks.
func _wear(index: int, id: String) -> void:
	if inventory.id_at(index) != id:
		return  # moved or thrown away meanwhile
	if inventory.wear_out(index):
		_broke(id)
	elif Items.uses(id) - int(inventory.slots[index]["wear"]) == maxi(Items.uses(id) / 8, 3):
		hud.message("Your %s is nearly worn out! Mend it at a repair bench." % Items.title(id).to_lower())


func _broke(id: String) -> void:
	hud.message("Your %s broke!" % Items.title(id).to_lower())
	sounds.play("tool_break", Vector3.INF, -6.0)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _process(delta: float) -> void:
	if stage:
		player.body.fishing = false
		return
	music.hush = hunting.danger()
	_turn_with_keys(delta)
	_place_camera(1.0 - exp(-8.0 * delta))
	ring.update(delta, _camera, player.position)
	# Stand still while the menu is up, so pressing a new key doesn't walk off.
	player.frozen = dead or settings.is_open()
	scenery.clear_view(player.position, _yaw)
	builder.clear_view(player.position, _yaw)
	_busy = maxf(_busy - delta, 0.0)
	hunting.truce = dead or settings.is_open()
	if dead:
		return
	_save_wait -= delta
	if _save_wait <= 0.0:
		save_game()

	var effort := Tuning.num("run_drain") if player.running else 1.0
	hunger = maxf(hunger - HUNGER_PER_SECOND * Tuning.num("food_drain") * Tuning.times("needs") * effort * delta, 0.0)
	hud.set_hunger(hunger)
	thirst = maxf(thirst - THIRST_PER_SECOND * Tuning.num("water_drain") * Tuning.times("needs") * effort * delta, 0.0)
	hud.set_thirst(thirst)
	_tire(delta)
	_body_sounds(delta)
	_keep_warm(delta)
	_update_health(delta)
	if dead:
		return
	player.speed_scale = (0.6 if hunger <= 0.0 or thirst <= 0.0 or warmth <= 0.0 else 1.0) * (0.65 if tired else 1.0) * Tuning.num("walk_speed")
	player.hold("" if hands_full() else held_item(), inventory.in_hotbar(player._held_id))
	_zip()
	_leaf()
	player.show_gear(inventory.on_show(-1 if hands_full() else hud.selected))
	hud.set_fuel(campfire.fuel)
	if hud.station_open() in ["cauldron", "stove"]:
		var brewer := builder.usable(player.position)
		hud.set_brew_fuel(brewer.fuel if brewer else 0.0)
	var pointer := aim_point()
	var above := _camera.position - pointer
	_rustle(delta)
	builder.sight = Vector3.ZERO if touch or _aim_override != Vector3.INF or above.y < 1.0 else Vector3(above.x, 0, above.z) / above.y
	builder.preview(held_item() if Items.is_structure(held_item()) and not hud.menu_open() and not hands_full() else "", pointer)
	farm.preview(held_kind() == "hoe" and not hud.menu_open(), aim_point())
	if held_kind() == "spear" and _spear_hint:
		_spear_hint = false
		hud.message("Tap Stab up close, or Throw from further away." if touch else "Left click to stab, right click to throw.")

	if held_kind() == "bow" and _bow_hint:
		_bow_hint = false
		hud.message("Tap Shoot to fire an arrow." if touch else "Left click to shoot where you point.")

	_burn_torches(delta)
	_update_cooking(delta)
	_rot_wait += delta
	if _rot_wait >= 1.0:
		_grow_old(_rot_wait)
		_rot_wait = 0.0
	if hud.craft_open() and _chests_nearby().size() != _chests_seen:
		_chests_seen = _chests_nearby().size()
		hud.refresh()
	if hud.station_open() != "" and _station_here() != hud.station_open():
		hud.close_menus()
	if hud.chest_open() and builder.usable(player.position) == null:
		hud.close_menus()  # walked away from it
	if hud.trade_open() and not trader.at_counter(player.position):
		hud.close_menus()

	# Moving away or putting the pole down ends fishing.
	fishing.frozen = weather.frozen()
	if fishing.state != Fishing.State.IDLE and (fishing.frozen or held_kind() != "rod" or Vector2(player.velocity.x, player.velocity.z).length() > 0.5):
		fishing.reel()
	fishing.update_line(player.rod_tip())
	player.body.fishing = fishing.state != Fishing.State.IDLE
	player.body.biting = fishing.state == Fishing.State.BITE

	_find_action()
	_update_seed_picker()
	# Holding F keeps gathering whatever is lying around.
	var keeps_going := _action == "pickup" or (_action == "plot" and _job(_target as Soil) in ["pick", "water"] and _can_do(_target as Soil))
	if keeps_going and _busy <= 0.0 and Input.is_action_pressed("interact") and not hud.menu_open():
		interact()


## Food goes bad, slowly: what she carries, what's in chests, and slowest in a larder. In a compost bin it's meant to.
func _grow_old(seconds: float) -> void:
	var days := seconds / Tuning.num("day_length")
	var spoiled := Inventory.ripen(inventory.slots, days)
	for s in builder.structures:
		match s.kind:
			"chest":
				Inventory.ripen(s.items, days)
			"larder":
				Inventory.ripen(s.items, days / Tuning.num("larder_keeps"))
			"drying_rack":
				_dry(s, days)
			"compost_bin":
				var had := s.items.map(func(i: Dictionary) -> int: return i.get("count", 0))
				s.rot(seconds)
				if hud.chest_open() and had != s.items.map(func(i: Dictionary) -> int: return i.get("count", 0)):
					hud.refresh()
	for p in scenery.pickups:
		if p.item == "bag":
			Inventory.ripen(p.contents, days)
	if spoiled.is_empty():
		hud.show_freshness()
		return
	inventory.changed.emit()
	if not dead:
		hud.message("Your %s went bad! Put it in a compost bin." % Items.title(spoiled[0]).to_lower() if spoiled.size() == 1 else "Some of your food went bad! Put it in a compost bin.")


## Lets what hangs on a rack dry, unless it's out in the rain.
func _dry(rack: Structure, days: float) -> void:
	var roofed := builder.structures.any(func(s: Structure) -> bool: return s.slot() == "roof" and s.covers(rack.position))
	var hanging := rack.pot as Dryer
	hanging.wet = weather.falling != "" and not roofed
	rack.works.fine = weather.falling == "" and not roofed and not day.is_night()
	var done := hanging.dry(days)
	if not done.is_empty() and not dead:
		hud.message("Your %s ready on the drying rack!" % ("dried herbs are" if not "dried_meat" in done else "dried meat is" if not "dried_herb" in done else "dried herbs and meat are"))


## Being up and about wears her out, slowly; running and swimming a bit faster. Sitting down brings it back.
func _tire(delta: float) -> void:
	if player.sitting:
		energy = minf(energy + Tuning.num("energy_rest") * delta, 100.0)
	else:
		var effort := 1.6 if player.running else 1.0
		if player.swimming:
			effort *= 1.5
		energy = maxf(energy - ENERGY_PER_SECOND * Tuning.num("energy_drain") * Tuning.times("needs") * effort * delta, 0.0)
	if energy <= 0.0 and not tired:
		tired = true
		_yawn_wait = 0.0
		hud.message("You're worn out! Sit on a log by the campfire, or sleep.")
	elif tired and energy >= RESTED:
		tired = false
		hud.message("That's better. You can run again.")
	player.tired = tired
	player.body.sleepy = energy < Vitals.SLEEPY
	player.body.pastimes.fire = campfire.lit()
	player.body.pastimes.winter = weather.season() == "Winter"
	hud.set_energy(energy)
	if energy < Vitals.SLEEPY:
		_yawn_wait -= delta
		if _yawn_wait <= 0.0 and not player.swimming and not player.sitting and not player.running and not player.body.acting() and fishing.state == Fishing.State.IDLE and _busy <= 0.0:
			_yawn_wait = randf_range(16.0, 28.0)
			player.play("yawn")


## Her stomach growls when she's hungry and her mouth sounds dry when she's thirsty, now and then until she eats or drinks.
func _body_sounds(delta: float) -> void:
	if hunger >= PECKISH:
		_belly_wait = 0.0
	else:
		_belly_wait -= delta
		if _belly_wait <= 0.0:
			_belly_wait = randf_range(35.0, 55.0) * lerpf(0.6, 1.0, hunger / PECKISH)
			sounds.play("belly", Vector3.INF, -7.0, 0.08)
	if thirst >= PECKISH:
		_mouth_wait = 1.5  # never both at once
	else:
		_mouth_wait -= delta
		if _mouth_wait <= 0.0:
			_mouth_wait = randf_range(35.0, 55.0) * lerpf(0.6, 1.0, thirst / PECKISH)
			sounds.play("dry_mouth", Vector3.INF, -7.0, 0.06)


func sit_down() -> void:
	var seat := campfire.seat_near(player.position)
	if seat.is_empty() or _busy > 0.0:
		return
	if hunting.chased():
		hud.message("You can't rest with danger so close!")
		return
	var at: Vector3 = seat[0]
	at.y = _terrain.height(at.x, at.z)
	player.sit(at, seat[1])
	sounds.either("clothes", "pick_berries", player.position, -14.0)


## Is she beside a log, and turned to it rather than to the fire?
func _by_seat(here: Vector3) -> bool:
	var seat := campfire.seat_near(here)
	if seat.is_empty():
		return false
	var fire := Vector2(campfire.position.x - here.x, campfire.position.z - here.z)
	var log_ := Vector2(seat[0].x - here.x, seat[0].z - here.z)
	if fire.length() > Vector2(campfire.position.x - seat[0].x, campfire.position.z - seat[0].z).length() - 0.1:
		return true  # behind it or at its end
	if log_.length() > 0.7:  # between the two, it's the fire unless she's right at the log
		return false
	var facing := Vector2(sin(player.body.rotation.y), cos(player.body.rotation.y))
	return facing.dot(log_.normalized()) > facing.dot(fire.normalized())


## Hunger and thirst hurt once their bars are empty; being well fed and watered heals.
func _update_health(delta: float) -> void:
	var empty := int(hunger <= 0.0) + int(thirst <= 0.0) + int(warmth <= 0.0)
	if empty > 0:
		health = maxf(health - HEALTH_PER_SECOND * empty * Tuning.num("health_drain") * delta, 0.0)
		if not _was_starving:
			hud.message("You're %s! Your health is dropping." % ("starving" if hunger <= 0.0 else "dying of thirst" if thirst <= 0.0 else "freezing"))
	elif hunger > HEAL_ABOVE and thirst > HEAL_ABOVE and bleeding <= 0.0:
		health = minf(health + HEAL_PER_SECOND * Tuning.num("health_heal") * delta, 100.0)
	_was_starving = empty > 0
	if _mending > 0.0:
		var some := minf(_mending, 45.0 * delta)
		_mending -= some
		health = minf(health + some, 100.0)
	_bleed(delta)
	hud.set_health(health)
	if health <= 0.0:
		_pass_out("bleeding" if bleeding > 0.0 and empty == 0 else "cold" if warmth <= 0.0 and hunger > 0.0 and thirst > 0.0 else "")


## How cold it is for her, from the weather, less her clothes, a roof and a torch. Below 0 is cosy.
func chill() -> float:
	var much := weather.cold() - inventory.clothes_give("warm")
	if player.swimming:
		much += 22.0
	if builder.indoors(player.position):
		much -= 25.0 + weather.strength * 10.0
	if _by_torch():
		much -= 12.0
	return much


## A lit torch in hand or standing close by gives a little heat.
func _by_torch() -> bool:
	return _burning_torches().any(func(at: Vector3) -> bool: return _flat_distance(at, player.position) < TORCH_WARMS)


## The campfire and warm clothes keep the cold away.
func _keep_warm(delta: float) -> void:
	var much := chill()
	var by_fire := campfire.lit() and _flat_distance(campfire.position, player.position) < 5.5
	if by_fire:
		warmth = minf(warmth + 7.0 * delta, 100.0)
	else:
		var gain := TORCH_HEAT if _by_torch() else 0.0
		gain += 1.2 if much <= 0.0 else -much * 0.0075 * Tuning.num("cold_drain") * Tuning.times("cold")
		warmth = clampf(warmth + gain * delta, 0.0, 100.0)
	hud.set_warmth(warmth)
	hud.set_season(weather.season(), weather.falling)
	_cold_hint -= delta
	if warmth < 30.0 and not by_fire and much > 0.0 and _cold_hint <= 0.0:
		_cold_hint = 60.0
		hud.message("You're getting cold! Warm up by the campfire." if inventory.covered() > 0.9 else "You're getting cold! Go to the campfire, and make warm clothes.")
	_breath_wait -= delta
	if _breath_wait <= 0.0:
		_breath_wait = randf_range(2.2, 3.4)
		if weather.cold() > 40.0:
			player.breathe()


func _season_came(name_: String) -> void:
	if dead:
		return
	hud.message({"Spring": "Spring is here! The snow melts away.", "Summer": "Summer is here! Warm days and warm nights.",
			"Autumn": "Autumn is here. It's getting colder: winter comes next!", "Winter": "Winter is here! The pond is frozen and nothing grows until spring. Stay warm!"}[name_])


## A bad bite keeps hurting for a while, then stops by itself. A bandage stops it at once.
func _bleed(delta: float) -> void:
	hud.set_bleeding(bleeding)
	if bleeding <= 0.0:
		return
	bleeding = maxf(bleeding - delta, 0.0)
	health = maxf(health - Tuning.num("bleed_drain") / Tuning.num("bleed_time") * delta, 0.0)
	_drip_wait -= delta
	if _drip_wait <= 0.0:
		_drip_wait = randf_range(0.35, 0.8)
		player.drip()
	if bleeding <= 0.0:
		hud.message("The bleeding has stopped.")


func start_bleeding() -> void:
	bleeding = Tuning.num("bleed_time")
	sounds.maybe("bleed", player.position, -5.0)
	player.drip(9)


## The bear or a wolf got you: it hurts, and knocks you away from it.
func _bitten(by: Animal = hunting.bear, how_hard := "bear_bite", who := "bear") -> void:
	if dead:
		return
	var bleeds_less := inventory.clothes_give("bleed")
	health = maxf(health - Tuning.num(how_hard) * Tuning.times("bites") * (1.0 - inventory.clothes_give("guard") / 100.0), 0.0)
	var torn := _wear_clothes_down()
	hud.set_health(health)
	hud.flash()
	hud.close_menus()
	sounds.play("body_hit", player.position, -1.0)
	player.off_seat()
	var away := (player.position - by.position) * Vector3(1, 0, 1)
	player.velocity += away.normalized() * (11.0 if who == "bear" else 7.0)
	player.play("hurt")
	if health <= 0.0:
		_pass_out(who)
	elif randf() * 100.0 < Tuning.num("bleed_chance") * (1.0 - bleeds_less / 100.0):
		start_bleeding()
		hud.message("You're bleeding! %s" % ("Use a bandage!" if inventory.count("bandage") > 0 else "It will stop soon. A bandage stops it at once."))
	elif torn != "":
		hud.message("Your %s got torn to rags!" % Items.title(torn).to_lower())
	else:
		hud.message("Ouch! Run away from the %s!" % who)


## A bite wears down everything she has on. Gives the last piece that fell apart, or "".
func _wear_clothes_down() -> String:
	var torn := ""
	for part: String in inventory.outfit():
		var i: int = Inventory.WORN[part]
		var id := inventory.id_at(i)
		if Items.is_pack(id):
			continue
		if inventory.wear_out(i):
			torn = id
	if torn != "":
		sounds.maybe("cloth_tear", player.position, -4.0)
	return torn


## Puts clothes on from a slot, swapping them with whatever was there, or takes them off.
func change_clothes(index: int) -> void:
	var id: String = hud.stack(index).get("id", "")
	var part := Items.clothes_part(id)
	if dead or part == "":
		return
	if part == "back":
		if inventory.change_pack(-1 if index == Inventory.BACK else index):
			sounds.either("backpack", "clothes" if sounds.has("clothes") else "pick_berries", Vector3.INF, -9.0)
		else:
			hud.message(Hud.NO_ROOM_BACK)
		return
	var to: int = Inventory.WORN[part]
	if index == to:
		to = -1
		for i: int in range(Inventory.HOTBAR, inventory.room()) + range(Inventory.HOTBAR):
			if to < 0 and inventory.id_at(i) == "":
				to = i
		if to < 0:
			_say_full()
			return
	inventory.swap(index, to)
	sounds.either("clothes", "pick_berries", Vector3.INF, -9.0)


## Saves now, so nothing is lost if the game is closed.
func save_game() -> void:
	_save_wait = SAVE_EVERY
	if not dead and not _leaving and not stage:
		SaveGame.write(self)


func _notification(what: int) -> void:
	# Closing the window, or leaving the app on the iPad.
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready():
		save_game()


## Throws the saved game away and begins again in a fresh forest.
func start_over() -> void:
	if _leaving:
		return
	_leaving = true
	SaveGame.erase()
	settings.close()
	player.frozen = true
	_swap("res://main.tscn", "Making a new land...")


## Saves, and goes back to the main menu.
func to_menu() -> void:
	if _leaving or dead:
		return
	save_game()
	_leaving = true
	settings.close()
	player.frozen = true
	_swap("res://menu.tscn", "Saving...")


func _swap(scene: String, words: String) -> void:
	hud.fade(true, words)
	await get_tree().create_timer(0.9, true, false, true).timeout
	var tree := get_tree()
	var fresh: Node = load(scene).instantiate()
	if scene == "res://main.tscn":
		fresh.land = Land.fresh_number()
	if touch:
		touch._release_all()
	tree.root.remove_child(self)
	tree.root.add_child(fresh)
	tree.current_scene = fresh
	queue_free()


## Fall over, fade out, and wake at the tent (or the campfire). Food and materials stay behind in a bag
## where the camper fell, shown on the map for a couple of minutes.
func _pass_out(knocked_by := "") -> void:
	dead = true
	player.off_seat()
	player.frozen = true
	settings.close()
	player.running = false
	hud.close_menus()
	hud.show_help(false)
	hud.show_prompt("")
	builder.preview("", Vector3.ZERO)
	farm.preview(false, Vector3.ZERO)
	_update_cooking(0.0)
	if fishing.state != Fishing.State.IDLE:
		fishing.reel()
		fishing.update_line(player.rod_tip())
	player.body.fishing = false
	player.body.biting = false
	sounds.play("body_fall", player.position, -3.0)
	var fall := create_tween().set_parallel()
	fall.tween_property(player.body, "rotation:x", -PI / 2, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(player.body, "position:y", 0.3, 0.6)
	var why := "hunger" if hunger <= 0.0 else "thirst"
	if hunger <= 0.0 and thirst <= 0.0:
		why = "hunger and thirst"
	hunting.forget()
	await get_tree().create_timer(1.0).timeout
	hud.fade(true, "You collapsed from bleeding. Bandages stop it!" if knocked_by == "bleeding" else "You got too cold. Fire and clothes keep you warm!" if knocked_by == "cold" else "The %s knocked you out." % knocked_by if knocked_by != "" else "You collapsed from %s." % why)
	await get_tree().create_timer(2.4).timeout

	# Whatever was being carried stays where the camper fell.
	var fell := player.position
	if terrain_wet(fell):
		fell = CAMP_SPAWN if Vector2(fell.x, fell.z).length() < 6.0 else _dry_spot(fell)
	var stacks := inventory.take_loot()
	if not stacks.is_empty():
		scenery.drop_bag(stacks, fell.x, fell.z)
	var tent := builder.spawn_point()
	player.velocity = Vector3.ZERO
	player.position = CAMP_SPAWN
	if tent:
		player.position = builder.wake_spot(tent)
		player.body.rotation.y = tent.rotation.y
	player.body.rotation.x = 0.0
	player.body.position.y = 0.0
	_place_camera(1.0)
	health = 100.0
	bleeding = 0.0
	_mending = 0.0
	warmth = 100.0
	hud.set_bleeding(0.0)
	player.unwrap()
	hunger = 60.0
	thirst = 60.0
	energy = maxf(energy, 60.0)
	hud.set_health(health)
	hud.set_hunger(hunger)
	hud.set_thirst(thirst)
	_was_starving = false
	player.frozen = false
	dead = false
	save_game()
	hud.fade(false)
	hud.message("You woke up %s.%s" % ["at your %s" % tent.kind if tent else "by the campfire",
			"" if stacks.is_empty() else " Your things are on the map!"])


## Lies down in a tent or bed at night: the screen goes dark and it's morning, a bit hungrier and thirstier.
func _sleep(where: Structure) -> void:
	if dead or _busy > 0.0:
		return
	if hunting.chased():
		hud.message("You can't sleep with danger so close!")
		return
	dead = true  # nothing can hurt or hunt someone who's asleep, and nothing else can be done
	hud.close_menus()
	hud.show_prompt("")
	builder.preview("", Vector3.ZERO)
	farm.preview(false, Vector3.ZERO)
	player.frozen = true
	player.running = false
	hud.fade(true, "Good night...")
	await get_tree().create_timer(2.6).timeout
	var slept := fposmod(DayNight.START * 0.4 - day.time, 1.0)
	day.days += 1
	day.set_time(DayNight.START * 0.4)
	_grow_old(slept * Tuning.num("day_length"))
	bleeding = 0.0
	warmth = 100.0
	energy = 100.0
	hunger = maxf(hunger - SLEEP_HUNGER, minf(hunger, 15.0))
	thirst = maxf(thirst - SLEEP_THIRST, minf(thirst, 15.0))
	hud.set_hunger(hunger)
	hud.set_thirst(thirst)
	player.velocity = Vector3.ZERO
	if is_instance_valid(where):
		player.position = builder.wake_spot(where)
		player.body.rotation.y = where.rotation.y
	_place_camera(1.0)
	player.frozen = false
	dead = false
	save_game()
	hud.fade(false)
	hud.message("Good morning! You slept well.")


func terrain_wet(at: Vector3) -> bool:
	return _terrain.pond_distance(at.x, at.z) < Terrain.POND_RADIUS + 0.3 or _terrain.in_river(at.x, at.z, 0.3)


## The closest dry ground on the way back to camp.
func _dry_spot(from: Vector3) -> Vector3:
	var p := from
	for i in 40:
		p = p.move_toward(Vector3(0, p.y, 0), 0.4)
		if not terrain_wet(p):
			break
	return p


## Picks up as much of a lost bag as fits.
func _pick_up_bag(bag: Pickup) -> void:
	var left: Array = []
	var lines: PackedStringArray = []
	for stack: Dictionary in bag.contents:
		if inventory.add(stack["id"], int(stack["count"]), int(stack.get("wear", 0)), float(stack.get("age", 0.0))):
			lines.append("+%d %s" % [stack["count"], Items.title(stack["id"])])
		else:
			left.append(stack)
	bag.contents = left
	if not lines.is_empty():
		_pop("\n".join(lines), bag.position)
		player.face(bag.position)
		player.play("pickup")
		sounds.play_later(0.12, "pick_wood", bag.position, -9.0)
	if left.is_empty():
		scenery.pickups.erase(bag)
		bag.take()
		hud.message("You got your things back!")
	else:
		_say_full()


## Every burning torch: those standing in the ground, and the one in hand.
func _burning_torches() -> Array:
	var all := torches.map(func(t: Torch) -> Vector3: return t.position)
	if held_kind() == "torch" and not dead:
		all.append(player.position)
	return all


## The torch in hand burns down a second at a time, and those in the ground by themselves.
func _burn_torches(delta: float) -> void:
	for t: Torch in torches.duplicate():
		if t.burnt_out():
			_puff_out(t.position + Vector3(0, 1.1, 0))
			_lose_torch(t)
	var nearest := Vector3.INF
	for at: Vector3 in _burning_torches():
		if nearest == Vector3.INF or player.position.distance_to(at) < player.position.distance_to(nearest):
			nearest = at
	sounds.working("torch", nearest)
	if held_kind() != "torch":
		return
	if _torch_hint:
		_torch_hint = false
		hud.message("Wolves are afraid of fire! %s to stick the torch in the ground." % ("Tap Stand" if touch else "Right click"))
	var slot := hud.selected
	_burned += delta
	while _burned >= 1.0:
		_burned -= 1.0
		var total := Items.uses("torch")
		if inventory.wear_out(slot):
			hud.message("Your torch burned out.")
			_puff_out(player.position + Vector3(0, 1.6, 0))
			return
		if total - int(inventory.slots[slot]["wear"]) == mini(20, total / 4):
			hud.message("Your torch is almost burned out!")
	player.burn(Inventory.left_in(inventory.slots[slot]))


func _puff_out(at: Vector3) -> void:
	var smoke := Make.particles(12, 1.4, 0.4, PackedColorArray([Color(0.5, 0.48, 0.48, 0.0), Color(0.5, 0.48, 0.48, 0.35), Color(0.6, 0.6, 0.62, 0.0)]), false)
	smoke.one_shot = true
	smoke.explosiveness = 0.7
	smoke.preprocess = 0.0
	var proc: ParticleProcessMaterial = smoke.process_material
	proc.direction = Vector3.UP
	proc.spread = 20.0
	proc.initial_velocity_min = 0.3
	proc.initial_velocity_max = 0.8
	proc.gravity = Vector3(0, 0.3, 0)
	smoke.position = at
	add_child(smoke)
	get_tree().create_timer(3.0).timeout.connect(smoke.queue_free)
	if sounds.has("torch_out"):
		sounds.play("torch_out", at, -6.0)


## Why a torch can't be stuck in the ground here, or "".
func _no_torch_here(at: Vector3) -> String:
	if terrain_wet(at):
		return "It would go out in the water."
	for h in scenery.near(at.x, at.z):
		if (h.alive or h.kind == "tree") and _flat_distance(h.position, at) < (0.45 if h.kind == "tree" else h.reach - 0.8):
			return "Something is in the way."
	for o in builder.obstacles:
		if _flat_distance(o.position, at) < (0.7 if not o is Torch else 0.45):
			return "Something is in the way."
	for s in builder.structures:
		if s.slot() in ["free", "furniture"] and _flat_distance(s.position, at) < s.footprint * 0.75:
			return "Something is in the way."
	return ""


## Sticks the torch in hand into the ground just ahead.
func _stand_torch() -> void:
	if _busy > 0.0 or held_kind() != "torch":
		return
	var at := player.position + Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y)) * 0.75
	var why := _no_torch_here(at)
	if why != "":
		hud.message(why)
		return
	_busy = 0.5
	var stack := inventory.take_slot(hud.selected)
	player.play("gather")
	sounds.play("thud", at, -8.0)
	add_torch(at, float(stack.get("wear", 0)))


func add_torch(at: Vector3, wear: float) -> Torch:
	var t := Torch.new()
	t.wear = wear
	at.y = maxf(_terrain.height(at.x, at.z), builder.floor_height(at.x, at.z))
	t.position = at
	add_child(t)
	torches.append(t)
	builder.obstacles.append(t)
	return t


func _lose_torch(t: Torch) -> void:
	torches.erase(t)
	builder.obstacles.erase(t)
	t.queue_free()


func _take_torch(t: Torch) -> void:
	if _busy > 0.0:
		return
	if not inventory.add("torch", 1, int(t.wear)):
		_say_full()
		return
	_busy = 0.4
	player.face(t.position)
	player.play("gather")
	sounds.play("pick_wood", t.position, -9.0)
	_lose_torch(t)


func _torch_here() -> Torch:
	for t in torches:
		if _flat_distance(t.position, player.position) < 1.3:
			return t
	return null


## The spot on the ground under the mouse.
func aim_point() -> Vector3:
	if _aim_override != Vector3.INF:
		return _aim_override
	if touch:
		return _touch_aim()
	var mouse := get_viewport().get_mouse_position()
	var from := _camera.project_ray_origin(mouse)
	var dir := _camera.project_ray_normal(mouse)
	var spot := player.position
	if dir.y > -0.05:
		return spot
	# Guess with flat ground, then correct for the real height a few times.
	for i in 4:
		spot = from + dir * ((spot.y - from.y) / dir.y)
		spot.y = _terrain.height(spot.x, spot.z)
	return spot


## With no mouse, things go just ahead of the camper, and a throw picks out a nearby rabbit.
func _touch_aim() -> Vector3:
	var ahead := Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y))
	if held_kind() == "spear":
		var bunny := hunting.nearest(player.position, 10.0)
		return bunny.position if bunny else player.position + ahead * 8.0
	if held_kind() == "bow":
		var animal := hunting.nearest(player.position, 17.0)
		return animal.position if animal else player.position + ahead * 14.0
	if held_kind() == "hoe":
		return player.position + ahead * 1.25
	match Structure.slot_of(held_item()):
		"edge", "roof":
			return player.position + ahead * 1.5
		"floor":
			return player.position + ahead * 2.4
		"furniture":
			return player.position + ahead * 1.7
	return player.position + ahead * 3.0


func _place_structure() -> void:
	var id := held_item()
	if _busy > 0.0:
		return
	if builder.place() == null:
		hud.message(builder.problem)
		return
	_busy = 0.35
	inventory.remove(id, 1)
	player.play("gather")
	sounds.play("hammer", Vector3.INF, -9.0)
	if id == "candle" and sounds.has("candle"):
		sounds.play_later(0.9, "candle", Vector3.INF, -9.0)
	hud.message("You'll wake up here if you collapse." if Structure.KINDS[id].get("spawn", false) else "%s placed." % Items.title(id))


## A stump or berry bush right beside the camper that X would remove, or null.
func _removable() -> Node3D:
	var best: Node3D = null
	var closest := 1.5
	for h in scenery.near(player.position.x, player.position.z):
		var d := _flat_distance(h.position, player.position)
		if h.kind == "tree" and not h.alive and h._waited > 1.0 and d < closest:
			closest = d
			best = h
	for bush in bushes:
		var d := _flat_distance(bush.position, player.position)
		if d < closest:
			closest = d
			best = bush
	return best


## Clears a stump or bush away for good, to make room for building.
func _remove(what: Node3D) -> void:
	if _busy > 0.0:
		return
	_busy = 0.6
	player.face(what.position)
	player.play("gather")
	sounds.play("pick_wood", what.position, -3.0)
	if what is BerryBush:
		_gain({"stick": 2}, what.position, false)
		clear_bush(what)
		hud.message("Bush removed.")
	else:
		_gain({"wood": 1}, what.position, false)
		scenery.remove(what)
		hud.message("Stump removed.")


## Pushing through bushes: they bend, rustle and slow her down a little.
func _rustle(delta: float) -> void:
	player.tangled = 0.0
	var way := Vector2(player.velocity.x, player.velocity.z)
	_rustle_wait = maxf(_rustle_wait - delta, 0.0)
	for bush in bushes:
		var deep := bush.around(player.position)
		if deep <= 0.0:
			continue
		player.tangled = maxf(player.tangled, deep)
		if way.length() < 0.4 or player.sitting:
			continue
		bush.brush(way.normalized() * deep)
		if _rustle_wait <= 0.0 and sounds.has("bush"):
			_rustle_wait = 0.38 if player.running else 0.55
			sounds.play("bush", bush.position, -6.0 if player.running else -9.0, 0.08)


func clear_bush(bush: BerryBush) -> void:
	scenery.cleared[SaveGame._spot(bush)] = true
	bushes.erase(bush)
	builder.obstacles.erase(bush)
	bush.queue_free()


func _pack_up() -> void:
	var waste := _removable()
	if waste:
		_remove(waste)
		return
	var s := builder.nearest(player.position)
	var soil := _soil_here()
	if soil and (s == null or held_kind() == "hoe"):
		_remove_soil(soil)
		return
	if s == null or _busy > 0.0:
		return
	var why := builder.stuck(s)
	if why != "":
		hud.message(why)
		return
	if not inventory.add(s.kind, 1):
		_say_full()
		return
	_busy = 0.6
	player.face(s.position)
	player.play("gather")
	sounds.play("pick_wood", s.position, -5.0)
	builder.pack_up(s)
	hud.message("%s packed up." % Items.title(s.kind))


## The seeds that would be planted now: in hand, else picked in the selector, else the first carried.
func seed_to_plant() -> String:
	var held := held_item()
	if not held.ends_with("_seed") and chosen_seed != "" and inventory.count(chosen_seed) > 0:
		return chosen_seed
	return farm.seeds(inventory, held)


## Every kind of seed being carried.
func _seeds_carried() -> Array[String]:
	var out: Array[String] = []
	for kind: String in Soil.PLANTS:
		if inventory.count(Soil.PLANTS[kind]["seed"]) > 0:
			out.append(Soil.PLANTS[kind]["seed"])
	return out


## The row of seeds to choose from, while standing at soil that's ready for planting.
func _update_seed_picker() -> void:
	var sowing := _action == "plot" and not hud.menu_open() and not dead and (_target as Soil).plant == ""
	if not sowing:
		hud.show_seeds([], "")
		return
	var list: Array = []
	for id in _seeds_carried():
		list.append([id, inventory.count(id)])
	hud.show_seeds(list, seed_to_plant())


## R at empty soil moves along to the next kind of seed.
func _next_seed() -> void:
	var all := _seeds_carried()
	if all.size() < 2:
		return
	chosen_seed = all[(all.find(seed_to_plant()) + 1) % all.size()]
	# A packet in the hand wins over the selector, so swap it too.
	if held_item().ends_with("_seed"):
		for i in Inventory.HOTBAR:
			if inventory.id_at(i) == chosen_seed:
				hud.select(i)
	sounds.play("click", Vector3.INF, -14.0)


## The square of soil beside the camper, or null.
func _soil_here() -> Soil:
	return farm.nearest(player.position, player.body.rotation.y, seed_to_plant() != "", inventory.count_kind("can") > 0, inventory.count("compost") > 0)


## Soil that X would dig up: only when it's empty, or with the hoe in hand, so plants are safe from a slip.
func _soil_to_remove() -> Soil:
	var soil := _soil_here()
	return soil if soil and (held_kind() == "hoe" or (soil.plant == "" and builder.nearest(player.position) == null)) else null


func _remove_soil(soil: Soil) -> void:
	if _busy > 0.0:
		return
	if soil.plant != "" and held_kind() != "hoe":
		hud.message("Something is growing here. Hold your hoe to dig it up.")
		return
	_busy = 0.6
	player.face(soil.position)
	player.swing()
	sounds.play_later(0.2, "dig", soil.position, 0.0)
	if soil.plant != "":
		# The plant goes first and gives its seeds back.
		_gain({Soil.PLANTS[soil.plant]["seed"]: 1}, soil.position, false)
		soil.clear()
		hud.message("Dug up. You got the seeds back.")
	else:
		farm.remove_plot(soil)
		hud.message("Soil removed.")


func _crop_name(kind: String) -> String:
	return {"carrot": "your carrots", "potato": "your potatoes", "pumpkin": "your pumpkins", "cotton": "your cotton"}[kind]


func _crow_came(at: Vector3) -> void:
	sounds.play("crow", at, -2.0)
	if _flat_distance(at, player.position) < 35.0:
		hud.message("A crow is after your garden! Chase it away!")


func _job(plot: Soil) -> String:
	return farm.job(plot, seed_to_plant() != "", inventory.count_kind("can") > 0, inventory.count("compost") > 0)


## Has the camper got the right thing in hand for it?
func _can_do(plot: Soil) -> bool:
	return _job(plot) != "water" or held_kind() == "can"


## What to say beside soil where there's nothing to do just now.
func _soil_news(plot: Soil) -> String:
	if Soil.winter and plot.plant != "":
		return "Nothing grows in winter. It waits for spring."
	if plot.plant == "":
		return "You need seeds. The trader sells them."
	if plot.thirsty():
		return "Thirsty! Make a watering can." if inventory.count_kind("can") == 0 else "Thirsty! Fill your can at the pond or river."
	return "%s growing%s: %d%%" % [_crop_name(plot.plant).trim_prefix("your ").capitalize(), " fast" if plot.fed else "", int(plot.growth * 100.0)]


func _dig() -> void:
	if _busy > 0.0:
		return
	farm.preview(true, aim_point())
	if farm.problem != "":
		hud.message(farm.problem)
		return
	_busy = 0.6
	var slot := hud.selected
	var tool := held_item()
	var at := farm.spot
	var turned := farm.spot_turn
	player.face(at)
	player.swing()
	sounds.play_later(0.1, "whoosh", Vector3.INF, -14.0)
	await get_tree().create_timer(Camper.blow("hoe")).timeout
	if dead or farm._taken(at):
		return
	farm.add_at(at, turned)
	_wear(slot, tool)
	sounds.play("dig", at, 2.0)


func _tend(plot: Soil) -> void:
	if _busy > 0.0:
		return
	match _job(plot):
		"pick":
			var kind := plot.plant
			if _gain({kind: Soil.PLANTS[kind]["gives"], Soil.PLANTS[kind]["seed"]: randi_range(1, 3)}, plot.position):
				_busy = 0.5
				player.face(plot.position)
				player.play("gather")
				sounds.play_later(0.12, "pick_berries", plot.position, -6.0)
				plot.clear()
		"plant":
			var seed_ := seed_to_plant()
			if inventory.remove(seed_, 1):
				_busy = 0.5
				player.face(plot.position)
				player.play("gather")
				sounds.play_later(0.12, "pick_berries", plot.position, -10.0)
				plot.sow(seed_.trim_suffix("_seed"))
				hud.message("%s planted. %s" % [Items.title(seed_), "Now water them!" if plot.wet <= 0.0 else ""])
		"feed":
			if inventory.remove("compost", 1):
				_busy = 0.6
				player.face(plot.position)
				player.play("gather")
				sounds.play_later(0.12, "dig", plot.position, -9.0)
				plot.feed()
				hud.message("Compost spread. %s will grow faster now!" % _crop_name(plot.plant).capitalize())
		"water":
			if held_kind() != "can":
				hud.message("Hold your watering can first.")
				return
			_busy = 0.7
			farm.water -= 1
			hud.refresh()
			player.face(plot.position)
			player.swing()
			_sprinkle(plot.position)
			sounds.play_later(0.2, "pour", plot.position, -4.0)
			plot.water()
			if farm.water == 0:
				hud.message("Your watering can is empty.")
			_wear(hud.selected, held_item())


## Drops of water falling on a plant.
func _sprinkle(at: Vector3) -> void:
	var drops := Make.particles(16, 0.5, 0.09, PackedColorArray([Color(0.6, 0.85, 1.0, 0.9), Color(0.6, 0.85, 1.0, 0.0)]), false)
	drops.one_shot = true
	drops.preprocess = 0.0
	var proc: ParticleProcessMaterial = drops.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(0.35, 0.05, 0.35)
	proc.gravity = Vector3(0, -7.0, 0)
	drops.position = at + Vector3(0, 0.95, 0)
	add_child(drops)
	get_tree().create_timer(1.5).timeout.connect(drops.queue_free)


func _fill_can() -> void:
	if _busy > 0.0:
		return
	_busy = 0.8
	farm.water = can_holds()
	hud.refresh()
	player.play("gather")
	sounds.play("plop", Vector3.INF, -4.0)
	hud.message("Your watering can is full.")


func sell(offer: Dictionary, all := false) -> void:
	var id: String = offer["id"]
	var lots := inventory.count(id) / int(offer["count"]) if all else 1
	if lots < 1 or inventory.count(id) < int(offer["count"]) * lots:
		return
	var before := inventory.slots.duplicate(true)
	inventory.remove(id, int(offer["count"]) * lots)
	if not inventory.add("coin", int(offer["coins"]) * lots):
		inventory.slots = before
		inventory.changed.emit()
		_say_full()
		return
	_traded()


func buy(offer: Dictionary) -> void:
	if inventory.count("coin") < int(offer["coins"]):
		return
	var before := inventory.slots.duplicate(true)
	inventory.remove("coin", int(offer["coins"]))
	if not inventory.add(offer["id"], int(offer["count"])):
		inventory.slots = before
		inventory.changed.emit()
		_say_full()
		return
	_traded()


func _traded() -> void:
	sounds.play("pick_stone", Vector3.INF, -8.0)
	trader.thank()


## Wood comes from her own things first, then from chests close by.
func feed_fire() -> void:
	_feed(campfire, "The fire has plenty of wood.")


func feed_cauldron(pot: Structure) -> void:
	if pot and pot.kind == "cauldron":
		_feed(pot, "The fire under it has plenty of wood.")


func feed_stove(stove: Structure) -> void:
	if stove and stove.kind == "stove":
		_feed(stove, "The stove has plenty of wood.")


func _feed(fire: Node3D, plenty: String) -> void:
	if inventory.in_reach("wood") == 0:
		hud.message("You need wood. Chop a tree with your axe.")
	elif not fire.add_log():
		hud.message(plenty)
	else:
		inventory.spend({"needs": {"wood": 1}})
		player.face(fire.position)
		player.play("gather")
		sounds.play("logs_drop", fire.position, -8.0)


func _stab() -> void:
	if _busy > 0.0:
		return
	_busy = 0.5
	var slot := hud.selected
	var spear := held_item()
	var bunny := hunting.nearest(player.position, Hunting.STAB_REACH + 0.6)
	if bunny:
		player.face(bunny.position)
	player.swing()
	sounds.play_later(0.1, "whoosh", Vector3.INF, -10.0)
	await get_tree().create_timer(Camper.blow("thrust")).timeout
	if not dead and hunting.stab(Items.power(spear)):
		_wear(slot, spear)


func _throw_spear() -> void:
	if _busy > 0.0 or hunting.flying():
		return
	_busy = 0.7
	_spear_slot = hud.selected
	var aim := aim_point()
	player.face(aim)
	player.play("throw")
	sounds.play_later(0.2, "whoosh", Vector3.INF, -7.0)
	await get_tree().create_timer(Camper.blow("throw")).timeout
	if dead or Items.kind_of(inventory.id_at(_spear_slot)) != "spear":
		return
	var spear := inventory.slots[_spear_slot]
	inventory.slots[_spear_slot] = {}
	inventory.changed.emit()
	hunting.throw(player.position + Vector3(0, 1.2, 0), aim, spear["id"], int(spear.get("wear", 0)))


func _shoot() -> void:
	if _busy > 0.0:
		return
	if inventory.count(next_arrow()) == 0:
		_busy = 0.4
		hud.message("No arrows left! Make more from sticks, stones and feathers.")
		return
	_busy = 0.75
	player.face(aim_point())
	player.play("shoot")
	await get_tree().create_timer(Camper.blow("shoot")).timeout
	var arrow := next_arrow()
	if dead or held_kind() != "bow" or not inventory.remove(arrow, 1):
		return
	var bow := held_item()
	var aim := aim_point()
	player.face(aim)
	sounds.play("bow", Vector3.INF, -3.0)
	hunting.shoot(player.position + Vector3(0, 1.15, 0), aim, arrow, Items.power(bow) + (1 if arrow == "iron_arrow" else 0))
	_wear(hud.selected, bow)


func _near_water(here: Vector3) -> bool:
	if not weather.frozen() and _terrain.pond_distance(here.x, here.z) < Terrain.POND_RADIUS + 1.0:
		return true
	var r := _terrain.river_at(here.x, here.z)
	return r.x < r.z + 0.6 and absf(here.y - r.y) < 1.0


func regrow_everything() -> void:
	for h in scenery.harvestables:
		h.regrow()
	for p in scenery.pickups:
		if not p.ready_to_take:
			p.regrow()
	for b in bushes:
		b.regrow()
	farm.ripen()


## Works out what F would do right now and says so on screen.
func _find_action() -> void:
	_target = null
	_action = ""
	var here := player.position
	if player.swimming:
		hud.show_prompt("")
		return
	if player.sitting:
		_action = "stand"
		hud.show_prompt("Resting...    F  Get up" if energy < 99.0 else "Well rested!    F  Get up")
		return

	var near_pond := Vector2(here.x, here.z).distance_to(Terrain.POND) < Terrain.POND_RADIUS + 1.4
	if fishing.state != Fishing.State.IDLE:
		_action = "fish"
		hud.show_prompt("F  Reel in now!" if fishing.state == Fishing.State.BITE else "Waiting for a bite...   F  stop")
		return
	if near_pond and held_kind() == "rod" and weather.frozen():
		hud.show_prompt("The pond is frozen. You can't fish until spring.")
		return
	if near_pond and held_kind() == "rod":
		_action = "fish"
		hud.show_prompt("F  Cast your line")
		return

	if Items.is_structure(held_item()):
		_action = "build"
		hud.show_prompt("F  Place %s     (R to turn it)" % Items.title(held_item()).to_lower() if builder.problem == "" else builder.problem)
		return
	if held_kind() == "spear" and hunting.nearest(here, Hunting.STAB_REACH):
		_action = "hunt"
		hud.show_prompt("F  Stab")
		return

	var best := PICK_RANGE
	for p in scenery.pickups:
		var d := _flat_distance(p.position, here)
		if p.ready_to_take and d < best:
			best = d
			_target = p
			_action = "pickup"
	for bush in bushes:
		var d := _flat_distance(bush.position, here)
		if bush.can_pick() and d < best:
			best = d
			_target = bush
			_action = "bush"
	if _action == "":
		var s := builder.usable(here)
		if s:
			_target = s
			_action = s.kind
	if _action == "" and day.is_night():
		var bed := builder.bed_near(here)
		if bed:
			_target = bed
			_action = "sleep"
	if _action == "" and trader.at_counter(here):
		_action = "trade"
	if _action == "" and held_item() != "wood" and _by_seat(here):
		_action = "sit"
	if _action == "" and _flat_distance(here, campfire.position) < FIRE_RANGE:
		_action = "fire"
	if _action == "" and _torch_here():
		_target = _torch_here()
		_action = "take_torch"
	var soil := _soil_here()
	if _action == "":
		if held_kind() == "hoe" and farm.aimed == null:
			_action = "till"
		elif held_kind() == "can" and farm.water < can_holds() and _near_water(here):
			_action = "fill"
		elif soil and _job(soil) != "":
			_action = "plot"
			_target = soil
	if _action == "":
		var closest := 0.0
		for h in scenery.near(here.x, here.z):
			# How far inside its reach we are; the deepest one wins.
			var inside := h.reach - _flat_distance(h.position, here)
			if h.alive and inside > closest:
				closest = inside
				_target = h
				_action = "harvest"

	# At the water's edge you can drink, unless you're about to use a tool on something.
	if _action in ["", "harvest"] and _near_water(here):
		if _action == "" or held_kind() != (_target as Harvestable).tool_needed():
			_action = "drink"

	if _action == "" and held_kind() == "torch":
		_action = "torch"
	if _action == "" and _removable():
		_target = _removable()
		_action = "remove"
	if _action == "" and builder.nearest(here) and not soil:
		_action = "structure"

	match _action:
		"trade":
			hud.show_prompt("F  Trade")
		"sit":
			hud.show_prompt("F  Sit down and rest")
		"take_torch":
			hud.show_prompt("F  Take the torch")
		"torch":
			hud.show_prompt("F  Stick your torch in the ground")
		"till":
			hud.show_prompt("F  Dig soil here     (R to turn it)" if farm.problem == "" else farm.problem)
		"fill":
			hud.show_prompt("F  Fill your watering can")
		"plot":
			match _job(soil):
				"pick":
					hud.show_prompt("F  Pick %s" % _crop_name(soil.plant))
				"plant":
					hud.show_prompt("F  Plant %s" % Items.title(seed_to_plant()).to_lower())
				"feed":
					hud.show_prompt("F  Spread compost")
				"water":
					hud.show_prompt("F  Water" if held_kind() == "can" else "Water it: hold your watering can")
		"structure":
			hud.show_prompt("X  Pack up %s" % Items.title(builder.nearest(here).kind).to_lower())
		"remove":
			hud.show_prompt("X  Remove %s" % ("bush" if _target is BerryBush else "stump"))
		"sleep":
			hud.show_prompt("F  Sleep until morning")
		"door":
			hud.show_prompt("F  %s the door" % ("Close" if (_target as Structure).open else "Open"))
		"chest":
			hud.show_prompt("F  Open the chest")
		"larder":
			hud.show_prompt("F  Open the larder")
		"compost_bin":
			hud.show_prompt("F  Open the compost bin")
		"worktable":
			hud.show_prompt("F  Use the crafting table")
		"cauldron", "stove" when held_item() == "wood" and (_target as Structure).pot.ready.is_empty():
			hud.show_prompt("F  Add wood to the fire")
		"furnace", "loom", "tanning_rack", "cauldron", "stove", "drying_rack":
			hud.show_prompt(_pot_prompt((_target as Structure).pot, "Use the " + Items.title(_action).to_lower()))
		"bench":
			hud.show_prompt("F  Use the repair bench")
		"drink":
			hud.show_prompt("F  Drink water")
		"pickup":
			hud.show_prompt("F  Pick up your things" if (_target as Pickup).item == "bag" else "F  Pick up %s" % {"stick": "sticks", "stone": "stones", "wood": "log", "spear": "spear", "herb": "healing herb"}.get((_target as Pickup).item, Items.title((_target as Pickup).item).to_lower()))
		"bush":
			hud.show_prompt("F  Pick berries     (X to remove the bush)")
		"fire":
			if held_item() == "wood" and campfire.pot.ready.is_empty():
				hud.show_prompt("F  Add wood to the fire")
			else:
				hud.show_prompt(_pot_prompt(campfire.pot, "Use the campfire" if campfire.lit() else "The fire is out"))
		"harvest":
			var h := _target as Harvestable
			var verb: String = {"tree": "Chop tree", "rock": "Mine boulder", "iron": "Mine iron"}[h.kind]
			if held_kind() == h.tool_needed():
				hud.show_prompt("F  " + verb)
			else:
				hud.show_prompt("%s: hold your %s" % [verb, h.tool_needed()])
		_:
			var icy := weather.frozen() and _terrain.pond_distance(here.x, here.z) < Terrain.POND_RADIUS + 0.8 and thirst < 60.0
			hud.show_prompt(_soil_news(soil) if soil else "The pond is frozen. Drink from the river." if icy else "")


func interact() -> void:
	if hud.cooking_open():
		hud.set_cooking(false)
		return
	if hud.chest_open() or hud.trade_open() or hud.station_open() != "":
		hud.close_menus()
		_menu_sound()
		return
	_find_action()
	match _action:
		"take_torch":
			_take_torch(_target as Torch)
		"torch":
			_stand_torch()
		"trade":
			hud.open_trade()
			sounds.play("open", Vector3.INF, -8.0)
		"till":
			_dig()
		"fill":
			_fill_can()
		"plot":
			_tend(_target as Soil)
		"pickup":
			var p := _target as Pickup
			_busy = 0.3
			if p.item == "bag":
				_pick_up_bag(p)
			elif _gain({p.item: p.amount}, p.position, not p.discarded, p.wear, p.age):
				if Items.kind_of(p.item) == "spear" and not p.discarded:
					_return_spear()
				player.face(p.position)
				player.play("pickup")
				if p.item == "herb" and sounds.has("pick_herb"):
					sounds.play_later(0.12, "pick_herb", p.position, -7.0)
				else:
					sounds.play_later(0.12, "pick_berries" if p.item in ["herb", "cotton", "linen", "bandage"] else "pick_stone" if p.item in ["stone", "iron_ore", "iron"] else "pick_wood", p.position, -9.0)
				if p.once:
					scenery.pickups.erase(p)
				p.take()
		"bush":
			var bush := _target as BerryBush
			if _gain({"berries": BerryBush.BERRIES_PER_PICK}, bush.position):
				player.face(bush.position)
				player.play("gather")
				sounds.play_later(0.12, "pick_berries", bush.position, -7.0)
				bush.harvest()
		"build":
			_place_structure()
		"sleep":
			_sleep(_target as Structure)
		"door":
			if _busy <= 0.0:
				_busy = 0.35
				(_target as Structure).swing_door()
				sounds.play("door_open" if (_target as Structure).open else "door_close", _target.position, -4.0)
		"chest", "larder", "compost_bin":
			hud.open_chest((_target as Structure).items, _action)
			sounds.play("open", _target.position, -5.0)
		"worktable", "furnace", "bench", "loom", "tanning_rack", "cauldron", "stove", "drying_rack":
			if _action in Structure.POTS and _collect((_target as Structure).pot, _target.position):
				return
			if _action == "cauldron" and held_item() == "wood":
				feed_cauldron(_target as Structure)
				return
			if _action == "stove" and held_item() == "wood":
				feed_stove(_target as Structure)
				return
			hud.open_station(_action)
			if not _leaf():
				sounds.play("open", _target.position, -7.0)
		"hunt":
			_stab()
		"sit":
			sit_down()
		"stand":
			player.stand()
		"fire":
			if _collect(campfire.pot, campfire.position):
				return
			if held_item() == "wood":
				feed_fire()
				return
			hud.set_cooking(true)
			sounds.play("open", Vector3.INF, -10.0)
		"harvest":
			_swing_at(_target as Harvestable)
		"fish":
			_fish()
		"drink":
			_drink()


func _swing_at(h: Harvestable) -> void:
	if held_kind() != h.tool_needed():
		var need := h.tool_needed()
		if inventory.count_kind(need) == 0:
			hud.message("You need %s. %s to make one." % [Items.a_title(h.tool_needed()), "Tap Make" if touch else "Press " + SettingsMenu.key_name("craft")])
		else:
			hud.message("Hold your %s first (number keys)." % need)
		return
	if _busy > 0.0:
		return
	_busy = 0.55
	var slot := hud.selected
	var tool := held_item()
	player.face(h.position)
	player.swing()
	sounds.play_later(0.1, "whoosh", Vector3.INF, -14.0)
	# The blow lands part-way through the swing.
	await get_tree().create_timer(Camper.blow(Player.SWINGS[held_kind()])).timeout
	if not h.alive:
		return
	sounds.play("chop" if h.kind == "tree" else "mine", h.position, -5.0)
	var loot := h.hit(Items.power(tool))
	ring.struck(h, tool)
	_wear(slot, tool)
	if loot.is_empty():
		return
	if h.kind == "tree":
		sounds.play("tree_fall", h.position, -1.0)
		# Wait for the tree to hit the ground, then leave its logs there.
		await get_tree().create_timer(0.7).timeout
		scenery.drop_from_tree(loot, h.position)
		sounds.play("logs_drop", h.position, -7.0)
	else:
		sounds.play("rock_break", h.position, -2.0)
		await get_tree().create_timer(0.25).timeout
		scenery.drop_from_boulder(loot, h.position)
		sounds.play("stones_drop", h.position, -7.0)


func _drink() -> void:
	if _busy > 0.0:
		return
	if thirst > 99.0:
		hud.message("You're not thirsty.")
		return
	if not weather.frozen() and _terrain.pond_distance(player.position.x, player.position.z) < Terrain.POND_RADIUS + 1.0:
		player.face(Vector3(Terrain.POND.x, 0, Terrain.POND.y))
	_busy = 0.8
	player.play("drink")
	sounds.play("drink", Vector3.INF, -6.0)
	thirst = minf(thirst + Tuning.num("water_gain"), 100.0)
	hud.message("Refreshing!")


func _fish() -> void:
	if fishing.state == Fishing.State.IDLE:
		if _busy > 0.0:
			return
		_busy = 0.7
		if not Pier.on(player.position.x, player.position.z, 0.2):
			player.face(Vector3(Terrain.POND.x, 0, Terrain.POND.y))
		elif Vector2(sin(player.body.rotation.y), cos(player.body.rotation.y)).dot(Pier.WAY) < -0.2:
			player.face(player.position + Vector3(Pier.WAY.x, 0, Pier.WAY.y))
		player.swing()
		sounds.play_later(0.2, "whoosh", Vector3.INF, -10.0)
		await get_tree().create_timer(Camper.blow("cast")).timeout
		if held_kind() == "rod" and not weather.frozen():
			fishing.cast(player.position, 1.0 / Items.power(held_item()), player.body.rotation.y)
			_wear(hud.selected, held_item())
			sounds.play("plop", fishing.bobber_position(), -6.0)
	elif fishing.reel():
		player.play("reel")
		sounds.play("reel", Vector3.INF, -8.0)
		sounds.play("catch", Vector3.INF, -5.0)
		_gain({"fish": 1}, player.position)
	else:
		player.play("reel")
		sounds.play("reel", Vector3.INF, -8.0)
		hud.message("Nothing on the line yet.")


func _say_full() -> void:
	hud.message("Your backpack is full." if inventory.room() > Inventory.HOTBAR else "You can't carry any more. Make a backpack!")


## Puts items in the backpack and floats a "+3 Wood" note over the spot.
func _gain(loot: Dictionary, at: Vector3, bonus := true, wear := 0, age := 0.0) -> bool:
	var lines: PackedStringArray = []
	var before := inventory.slots.duplicate(true)
	for id: String in loot:
		var amount := int(loot[id] * (1.0 if Items.wears(id) or not bonus or id.ends_with("_seed") else Tuning.num("loot")))
		if not inventory.add(id, amount, wear, age):
			if not lines.is_empty():  # all of it or none, or it could be picked twice
				inventory.slots = before
				inventory.changed.emit()
			_say_full()
			return false
		lines.append("+%d %s" % [amount, Items.title(id)])
	_pop("\n".join(lines), at)
	return true


## A note that floats up from a spot and fades.
func _pop(text: String, at: Vector3) -> void:
	var pop := Label3D.new()
	pop.text = text
	pop.font_size = 72
	pop.outline_size = 20
	pop.pixel_size = 0.006
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.no_depth_test = true
	pop.position = at + Vector3(0, 1.8, 0)
	add_child(pop)
	var t := create_tween().set_parallel()
	t.tween_property(pop, "position:y", pop.position.y + 1.0, 1.1)
	t.tween_property(pop, "modulate:a", 0.0, 1.1).set_delay(0.4)
	t.chain().tween_callback(pop.queue_free)


## Drops a whole slot on the ground just in front of the camper.
func discard(index: int) -> void:
	if dead or hud.stack(index).is_empty():
		return
	if index == Inventory.BACK:
		# It comes off first, if everything else fits without it.
		var id := inventory.id_at(index)
		if not inventory.change_pack(-1):
			hud.message(Hud.NO_ROOM_BACK)
			return
		index = range(Inventory.SIZE).filter(func(i: int) -> bool: return inventory.id_at(i) == id)[-1]
	var stack := hud.take(index)
	var at := player.position + Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y)).rotated(Vector3.UP, randf_range(-0.9, 0.9)) * randf_range(0.7, 1.1)
	if _terrain.pond_distance(at.x, at.z) < Terrain.POND_RADIUS + 0.3 or _terrain.in_river(at.x, at.z, 0.3):
		at = player.position  # not into the water
	var thrown := scenery.discard(stack["id"], int(stack["count"]), at.x, at.z)
	thrown.wear = int(stack.get("wear", 0))
	thrown.age = float(stack.get("age", 0.0))
	sounds.play("logs_drop", at, -12.0)


## Puts a picked-up spear back in the hotbar slot it was thrown from.
func _return_spear() -> void:
	if inventory.id_at(_spear_slot) != "":
		return
	for i in Inventory.SIZE:
		if Items.kind_of(inventory.id_at(i)) == "spear":
			inventory.swap(i, _spear_slot)
			return


## What's in every chest close enough to craft from, nearest first.
func _chests_nearby() -> Array:
	var chests := builder.structures.filter(func(s: Structure) -> bool:
		return s.kind in ["chest", "larder"] and _flat_distance(s.position, player.position) < CHEST_RANGE)
	chests.sort_custom(func(a: Structure, b: Structure) -> bool:
		return _flat_distance(a.position, player.position) < _flat_distance(b.position, player.position))
	return chests.map(func(s: Structure) -> Array: return s.items)


func craft(recipe: Dictionary) -> void:
	if not inventory.make(recipe):
		return
	var id: String = recipe["makes"]
	hud.message("You made %s!" % Items.made_title(recipe))
	sounds.play("craft", Vector3.INF, -7.0, 0.03)
	var part := Items.clothes_part(id)
	if part != "" and not inventory.outfit().has(part):  # straight on, if there's nothing there yet
		for i in Inventory.SIZE:
			if inventory.id_at(i) == id and not inventory.outfit().has(part):
				if part == "back":
					inventory.change_pack(i)
				else:
					inventory.swap(i, Inventory.WORN[part])
		hud.message("You made %s and put %s on!" % [Items.a_title(id), "them" if Items.INFO[id].has("pair") else "it"])
	if not Items.is_tool_item(id) and not Items.is_structure(id):
		return
	# Put a new tool straight into the hotbar if it landed in the backpack.
	for i in range(Inventory.HOTBAR, Inventory.SIZE):
		if inventory.id_at(i) == id:
			for j in Inventory.HOTBAR:
				if inventory.id_at(j) == "":
					inventory.swap(i, j)
					return


## The crafting table, furnace or repair bench beside the camper, or "".
func _station_here() -> String:
	var s := builder.usable(player.position)
	return s.kind if s else ""


func repair(index: int) -> void:
	var id := inventory.id_at(index)
	if inventory.repair(index):
		hud.message("Your %s %s as good as new!" % [Items.title(id).to_lower(), "are" if Items.INFO[id].has("pair") else "is"])
		sounds.play("craft", Vector3.INF, -7.0, 0.03)


func _pot_prompt(pot: Cooker, otherwise: String) -> String:
	if not pot.ready.is_empty():
		var left := "" if pot.waiting.is_empty() else ", %d still to go" % pot.waiting.size()
		return "F  Take what's ready (%d%s)" % [pot.count_ready(), left]
	return "F  " + otherwise + ("" if pot.waiting.is_empty() else "     (%d to go)" % pot.waiting.size())


## Takes whatever is ready off the fire or out of the furnace. False if there was nothing to take, or no room.
func _collect(pot: Cooker, at: Vector3) -> bool:
	if pot.ready.is_empty():
		return false
	var lines: PackedStringArray = []
	for id: String in pot.ready.keys():
		var some := inventory.add_some(id, pot.ready[id])
		if some > 0:
			lines.append("+%d %s" % [some, Items.title(id)])
			pot.ready[id] -= some
			if pot.ready[id] <= 0:
				pot.ready.erase(id)
	if lines.is_empty():
		_say_full()
		return false
	_pop("\n".join(lines), at)
	player.face(at)
	player.play("gather")
	sounds.play("pick_stone" if at != campfire.position else "pick_berries", at, -6.0)
	return true


## The campfire or furnace whose panel is open, or null.
func _open_pot() -> Cooker:
	if hud.cooking_open():
		return campfire.pot
	if hud.station_open() in Structure.POTS:
		var s := builder.usable(player.position)
		return s.pot if s else null
	return null


func start_smelting(recipe: Dictionary, all := false) -> void:
	var s := builder.usable(player.position)
	if hud.station_open() == "cauldron" and s and not s.lit():
		hud.message("There's no fire under it. Add some wood first.")
	elif hud.station_open() == "stove" and s and not s.lit():
		hud.message("The stove is cold. Add some wood first.")
	else:
		_put_on(recipe, all)


func start_cooking(recipe: Dictionary, all := false) -> void:
	if not campfire.lit():
		hud.message("The fire is out. Add some wood first.")
	else:
		_put_on(recipe, all)


## Puts one more on, or as many as there are things for and room.
func _put_on(recipe: Dictionary, all: bool) -> void:
	var pot := _open_pot()
	if pot == null:
		return
	if pot.room() <= 0:
		hud.message("There's no more room. Wait for some to be ready.")
		return
	for i in (pot.room() if all else 1):
		if not inventory.spend(recipe):
			break
		pot.put_on(recipe)


func _update_cooking(delta: float) -> void:
	if hud.cooking_open() and _flat_distance(player.position, campfire.position) > FIRE_RANGE + 0.4:
		hud.set_cooking(false)
	var open := _open_pot()
	var busy_at := {"sizzle": Vector3.INF, "furnace": Vector3.INF, "loom": Vector3.INF, "tanning_rack": Vector3.INF, "cauldron": Vector3.INF}  # the nearest of each at work, for its sound
	var pots: Array = [[campfire.pot, campfire.position, "sizzle"]] if campfire.lit() else []
	for s: Structure in builder.structures:
		if s.works:  # it dries by the day instead, in _grow_old
			s.works.player = player
		elif s.pot and s.lit():
			pots.append([s.pot, s.position, "sizzle" if s.kind == "stove" else s.kind])
	for each: Array in pots:
		var pot: Cooker = each[0]
		var id := pot.cook(delta)
		if id != "":
			if pot == open and inventory.add_some(id, 1) > 0:
				# Standing right there: straight into the backpack.
				pot.ready[id] -= 1
				if pot.ready[id] <= 0:
					pot.ready.erase(id)
				hud.message("%s is ready!" % Items.title(id))
				sounds.play("pick_stone" if id == "iron" else "pick_berries", Vector3.INF, -6.0)
			elif pot.waiting.is_empty() and not dead:
				hud.message({"iron": "Your iron is ready in the furnace!", "linen": "Your linen is ready on the loom!", "leather": "Your leather is ready on the rack!", "potion": "Your potion is ready in the cauldron!"}.get(id, "Your food is ready at the campfire!" if pot == campfire.pot else "Your meal is ready on the stove!"))
		var nearest: Vector3 = busy_at[each[2]]
		if not pot.waiting.is_empty() and (nearest == Vector3.INF or player.position.distance_to(each[1]) < player.position.distance_to(nearest)):
			busy_at[each[2]] = each[1]
	for what: String in busy_at:
		sounds.working(what, busy_at[what])
	hud.show_pot(open)


## Eats, drinks or wraps on whatever this is.
func consume(id: String) -> void:
	match Items.use_of(id):
		"potion":
			_drink_potion(id)
		"bandage":
			_put_on_bandage(id)
		_:
			eat(id)


func _drink_potion(id: String) -> void:
	if _busy > 0.0:
		return
	if health > 99.0:
		hud.message("You're already healthy. Save it for later.")
	elif inventory.remove(id, 1):
		_busy = 1.5
		hud.close_menus()
		player.sip(id)
		sounds.either("potion", "drink", Vector3.INF, -6.0)
		await get_tree().create_timer(0.95).timeout
		if dead:
			return
		_mending += Tuning.num("potion_heal")
		player.glow()
		hud.message("You feel much better!")


func _put_on_bandage(id: String) -> void:
	if _busy > 0.0:
		return
	if bleeding <= 0.0:
		hud.message("You're not bleeding. Save it for later.")
	elif inventory.remove(id, 1):
		_busy = 1.9
		hud.close_menus()
		player.bandage()
		sounds.either("bandage", "pick_berries", Vector3.INF, -6.0)
		await get_tree().create_timer(1.55).timeout
		if dead:
			return
		bleeding = 0.0
		hud.message("All wrapped up. The bleeding has stopped!")


func eat(id: String) -> void:
	if Items.is_drink(id):
		_drink_tea(id)
	elif hunger > 99.0:
		hud.message("You're full.")
	elif inventory.remove(id, 1):
		player.eat(id)
		sounds.eating()
		hunger = minf(hunger + Items.food(id) * Tuning.num("food_gain"), 100.0)
		var water := Items.water(id)
		thirst = clampf(thirst + water, 0.0, 100.0)
		energy = minf(energy + Items.energy(id), 100.0)
		hud.message("You ate: %s%s" % [Items.title(id).to_lower(),
				". That gives you energy!" if Items.energy(id) >= 10 else "" if water == 0 else ". Juicy!" if water > 0 else ". It made you a bit thirsty."])


## A hot drink: good against thirst, tiredness and the cold.
func _drink_tea(id: String) -> void:
	if _busy > 0.0:
		return
	if thirst > 99.0 and energy > 99.0 and warmth > 99.0:
		hud.message("You don't need it now. Save it for a cold day.")
	elif inventory.remove(id, 1):
		_busy = 1.5
		hud.close_menus()
		player.sip(id)
		sounds.play("drink", Vector3.INF, -6.0)
		await get_tree().create_timer(0.95).timeout
		if dead:
			return
		hunger = minf(hunger + Items.food(id), 100.0)
		thirst = minf(thirst + Items.water(id), 100.0)
		energy = minf(energy + Items.energy(id), 100.0)
		warmth = minf(warmth + Items.warmth(id), 100.0)
		hud.message("Mmm, %s! It warms you right through." % Items.title(id).to_lower())


## Left click: eat food in hand, or swing the tool in hand.
func use_held() -> void:
	var id := held_item()
	if hands_full() and Items.food(id) <= 0 and Items.use_of(id) == "":
		return
	var kind := held_kind()
	if Items.food(id) > 0 or Items.use_of(id) != "":
		consume(id)
	elif Items.clothes_part(id) != "":
		change_clothes(hud.selected)
	elif kind == "rod":
		if _action == "fish":
			_fish()
	elif Items.is_structure(id):
		_place_structure()
	elif kind == "spear":
		_stab()
	elif kind == "bow":
		_shoot()
	elif (kind == "hoe" and _action == "till") or (kind == "can" and _action in ["fill", "plot"]):
		interact()
	elif Items.is_tool_item(id) and _busy <= 0.0:
		if _action == "harvest" and (_target as Harvestable).tool_needed() == held_kind():
			_swing_at(_target as Harvestable)
		else:
			_busy = 0.5
			sounds.play_later(0.1, "whoosh", Vector3.INF, -10.0)
			player.swing()


func _toggle_help() -> void:
	hud.show_help(not hud.help_open())
	debug.panel.visible = false
	sounds.play("open" if hud.help_open() else "close", Vector3.INF, -10.0)


func _toggle_settings() -> void:
	if settings.is_open():
		settings.close()
	else:
		settings.open()
	sounds.play("open" if settings.is_open() else "close", Vector3.INF, -10.0)


## The backpack's zip, however it was opened or closed. True if it was heard just now.
func _zip() -> bool:
	var open := hud.bag_open() and not hud.chest_open()
	if open == _unzipped:
		return false
	_unzipped = open
	if dead or not inventory.outfit().has("back"):
		return false
	sounds.play("zip_open" if open else "zip_close", Vector3.INF, -13.0, 0.04)
	return true


## The journal opening or shutting, however it happened. True if it was heard just now.
func _leaf() -> bool:
	var open := hud.open_book() != null
	if open == _reading:
		return false
	_reading = open
	if dead or not sounds.has("book_open"):
		return false
	sounds.play("book_open" if open else "book_close", Vector3.INF, -9.0, 0.03)
	return true


func _menu_sound() -> void:
	if _leaf():
		_zip()
		return
	if _zip() and (hud.bag_open() or not hud.menu_open()):
		return
	sounds.play("open" if hud.menu_open() else "close", Vector3.INF, -10.0)


func _unhandled_input(event: InputEvent) -> void:
	if dead or stage:
		return
	if settings.is_open():
		return  # it listens for its own key
	if event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("bag"):
		hud.toggle_bag()
		_menu_sound()
	elif event.is_action_pressed("craft"):
		hud.toggle_crafting()
		_menu_sound()
	elif event.is_action_pressed("help"):
		_toggle_help()
	elif event.is_action_pressed("turn"):
		if Items.is_structure(held_item()):
			builder.turn(event is InputEventKey and event.shift_pressed)
		elif held_kind() == "hoe":
			farm.turn()
		elif _action == "plot":
			_next_seed()
	elif event.is_action_pressed("map"):
		hud.toggle_map()
		_menu_sound()
	elif event.is_action_pressed("pack"):
		if not hud.menu_open():
			_pack_up()
	elif event.is_action_pressed("debug") and not touch:
		debug.toggle()
	elif event.is_action_pressed("close"):
		if hud.split_open():
			hud.close_split()
			_menu_sound()
		elif hud.menu_open() or hud.help_open():
			hud.close_menus()
			hud.show_help(false)
			_menu_sound()
		elif debug.panel.visible:
			debug.toggle()
		else:
			_toggle_settings()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE and not hud.menu_open() and not touch:
		look(Vector2(event.relative.x, 0.0))  # like Q and E, by dragging the wheel button
	elif event is InputEventMouseButton and event.pressed:
		# On the iPad a tap on the world does nothing; the buttons do the work.
		if touch and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if not hud.menu_open():  # there it turns pages and scrolls lists
				_zoom = clampf(_zoom + (-0.08 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.08), 0.55, 1.45)
		elif event.button_index == MOUSE_BUTTON_LEFT and not hud.menu_open():
			use_held()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not hud.menu_open() and held_kind() == "spear":
			_throw_spear()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not hud.menu_open() and held_kind() == "torch":
			_stand_torch()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not hud.menu_open() and held_kind() == "bow":
			_shoot()
	else:
		for i in Inventory.HOTBAR:
			if event.is_action_pressed("slot_%d" % (i + 1)):
				hud.select(i)
				sounds.play("click", Vector3.INF, -14.0)
