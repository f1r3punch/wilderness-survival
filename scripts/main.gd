extends Node3D
## Puts the forest together and runs interaction, crafting, cooking, hunger and the camera.

const CAMERA_YAW := PI / 6.0
const PICK_RANGE := 1.8
const FIRE_RANGE := 2.4
const HUNGER_PER_SECOND := 0.22  # a full bar lasts about seven and a half minutes
const THIRST_PER_SECOND := 0.3  # a full bar lasts about five and a half minutes
const BUSH_SPOTS: Array[Vector2] = [
	Vector2(3.8, -2.8), Vector2(5.2, 1.6), Vector2(-1.8, -5.6), Vector2(-4.6, 6.0),
	Vector2(10.5, -6.0), Vector2(-9.0, -8.5), Vector2(8.0, 8.5), Vector2(-15.0, 6.0)]

var player := Player.new()
var inventory := Inventory.new()
var bushes: Array[BerryBush] = []
var scenery := Scenery.new()
var fishing := Fishing.new()
var hunger := 100.0
var thirst := 100.0
var hud := Hud.new()
var debug := DebugMenu.new()
var sounds := Sounds.new()
var _terrain := Terrain.new()
var _camera := Camera3D.new()
var _zoom := 1.0
var _target: Node3D  # the bush, pickup, tree or rock in reach
var _action := ""  # "bush", "pickup", "harvest", "fire", "fish", "drink" or ""
var _busy := 0.0  # short pause between swings
var _cooking: Dictionary = {}
var _cook_time := 0.0


func _ready() -> void:
	_setup_input()
	_setup_sky_and_sun()
	add_child(_terrain)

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
	add_child(fishing)

	player.position = Vector3(1.0, 0.2, 2.0)
	player.camera_yaw = CAMERA_YAW
	player.terrain = _terrain
	add_child(player)

	sounds.terrain = _terrain
	sounds.player = player
	sounds.scenery = scenery
	add_child(sounds)
	player.stepped.connect(sounds.footstep)
	fishing.bite.connect(func() -> void: sounds.play("bite", fishing.bobber_position(), -4.0))

	_camera.fov = 36.0
	add_child(_camera)
	_place_camera(1.0)
	hud.inventory = inventory
	add_child(hud)
	add_child(debug)
	debug.setup(self, hud)
	hud.craft_pressed.connect(craft)
	hud.cook_pressed.connect(start_cooking)
	hud.eat_pressed.connect(eat)
	hud.help_pressed.connect(_toggle_help)


func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_F], "bag": [KEY_TAB, KEY_I], "craft": [KEY_C], "help": [KEY_H], "run": [KEY_SHIFT], "debug": [KEY_F1], "close": [KEY_ESCAPE]}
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


func held_item() -> String:
	return inventory.id_at(hud.selected)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _process(delta: float) -> void:
	_place_camera(1.0 - exp(-8.0 * delta))
	_busy = maxf(_busy - delta, 0.0)

	var effort := Tuning.num("run_drain") if player.running else 1.0
	hunger = maxf(hunger - HUNGER_PER_SECOND * Tuning.num("food_drain") * effort * delta, 0.0)
	hud.set_hunger(hunger)
	thirst = maxf(thirst - THIRST_PER_SECOND * Tuning.num("water_drain") * effort * delta, 0.0)
	hud.set_thirst(thirst)
	player.speed_scale = (0.6 if hunger <= 0.0 or thirst <= 0.0 else 1.0) * Tuning.num("walk_speed")
	player.hold(held_item())

	_update_cooking(delta)

	# Moving away or putting the pole down ends fishing.
	if fishing.state != Fishing.State.IDLE and (held_item() != "rod" or Vector2(player.velocity.x, player.velocity.z).length() > 0.5):
		fishing.reel()
	fishing.update_line(player.rod_tip())
	player.body.fishing = fishing.state != Fishing.State.IDLE
	player.body.biting = fishing.state == Fishing.State.BITE

	_find_action()
	# Holding F keeps gathering whatever is lying around.
	if _action == "pickup" and _busy <= 0.0 and Input.is_action_pressed("interact") and not hud.menu_open():
		interact()


func _near_water(here: Vector3) -> bool:
	if _terrain.pond_distance(here.x, here.z) < Terrain.POND_RADIUS + 1.0:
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


## Works out what F would do right now and says so on screen.
func _find_action() -> void:
	_target = null
	_action = ""
	var here := player.position

	var near_pond := Vector2(here.x, here.z).distance_to(Terrain.POND) < Terrain.POND_RADIUS + 1.4
	if fishing.state != Fishing.State.IDLE:
		_action = "fish"
		hud.show_prompt("F  Reel in now!" if fishing.state == Fishing.State.BITE else "Waiting for a bite...   F  stop")
		return
	if near_pond and held_item() == "rod":
		_action = "fish"
		hud.show_prompt("F  Cast your line")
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
		if bush.ripe and d < best:
			best = d
			_target = bush
			_action = "bush"
	if _action == "" and _flat_distance(here, Vector3.ZERO) < FIRE_RANGE:
		_action = "fire"
	if _action == "":
		var closest := 0.0
		for h in scenery.harvestables:
			# How far inside its reach we are; the deepest one wins.
			var inside := h.reach - _flat_distance(h.position, here)
			if h.alive and inside > closest:
				closest = inside
				_target = h
				_action = "harvest"

	# At the water's edge you can drink, unless you're about to use a tool on something.
	if _action in ["", "harvest"] and _near_water(here):
		if _action == "" or held_item() != (_target as Harvestable).tool_needed():
			_action = "drink"

	match _action:
		"drink":
			hud.show_prompt("F  Drink water")
		"pickup":
			hud.show_prompt("F  Pick up %s" % {"stick": "sticks", "stone": "stones", "wood": "log"}[(_target as Pickup).item])
		"bush":
			hud.show_prompt("F  Pick berries")
		"fire":
			hud.show_prompt("F  Cook at the campfire")
		"harvest":
			var h := _target as Harvestable
			var verb := "Chop tree" if h.kind == "tree" else "Mine boulder"
			if held_item() == h.tool_needed():
				hud.show_prompt("F  " + verb)
			else:
				hud.show_prompt("%s: hold your %s" % [verb, Items.title(h.tool_needed()).to_lower()])
		_:
			hud.show_prompt("")


func interact() -> void:
	if hud.cooking_open():
		hud.set_cooking(false)
		return
	_find_action()
	match _action:
		"pickup":
			var p := _target as Pickup
			_busy = 0.3
			if _gain({p.item: p.amount}, p.position):
				player.face(p.position)
				player.play("pickup")
				sounds.play_later(0.12, "pick_stone" if p.item == "stone" else "pick_wood", p.position, -9.0)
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
		"fire":
			hud.set_cooking(true)
			sounds.play("open", Vector3.INF, -10.0)
		"harvest":
			_swing_at(_target as Harvestable)
		"fish":
			_fish()
		"drink":
			_drink()


func _swing_at(h: Harvestable) -> void:
	if held_item() != h.tool_needed():
		var need := Items.title(h.tool_needed()).to_lower()
		if inventory.count(h.tool_needed()) == 0:
			hud.message("You need %s. Press C to make one." % Items.a_title(h.tool_needed()))
		else:
			hud.message("Hold your %s first (number keys)." % need)
		return
	if _busy > 0.0:
		return
	_busy = 0.5
	player.face(h.position)
	player.swing()
	sounds.play_later(0.1, "whoosh", Vector3.INF, -14.0)
	# The blow lands part-way through the swing.
	await get_tree().create_timer(0.25).timeout
	if not h.alive:
		return
	sounds.play("chop" if h.kind == "tree" else "mine", h.position, -5.0)
	var loot := h.hit()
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
	if _terrain.pond_distance(player.position.x, player.position.z) < Terrain.POND_RADIUS + 1.0:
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
		player.face(Vector3(Terrain.POND.x, 0, Terrain.POND.y))
		player.swing()
		sounds.play_later(0.2, "whoosh", Vector3.INF, -10.0)
		await get_tree().create_timer(0.4).timeout
		if held_item() == "rod":
			fishing.cast(player.position)
			sounds.play("plop", fishing.bobber_position(), -6.0)
	elif fishing.reel():
		player.play("reel")
		sounds.play("catch", Vector3.INF, -5.0)
		_gain({"fish": 1}, player.position)
	else:
		player.play("reel")
		hud.message("Nothing on the line yet.")


## Puts items in the backpack and floats a "+3 Wood" note over the spot.
func _gain(loot: Dictionary, at: Vector3) -> bool:
	var lines: PackedStringArray = []
	for id: String in loot:
		var amount := int(loot[id] * Tuning.num("loot"))
		if not inventory.add(id, amount):
			hud.message("Your backpack is full.")
			return false
		lines.append("+%d %s" % [amount, Items.title(id)])
	var pop := Label3D.new()
	pop.text = "\n".join(lines)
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
	return true


func craft(recipe: Dictionary) -> void:
	if not inventory.make(recipe):
		return
	var id: String = recipe["makes"]
	hud.message("You made %s!" % Items.a_title(id))
	sounds.play("craft", Vector3.INF, -7.0, 0.03)
	# Put a new tool straight into the hotbar if it landed in the backpack.
	for i in range(Inventory.HOTBAR, Inventory.SIZE):
		if inventory.id_at(i) == id:
			for j in Inventory.HOTBAR:
				if inventory.id_at(j) == "":
					inventory.swap(i, j)
					return


func start_cooking(recipe: Dictionary) -> void:
	if _cooking.is_empty() and inventory.can_make(recipe):
		_cooking = recipe
		_cook_time = 0.0
		sounds.cooking(true)


func _update_cooking(delta: float) -> void:
	if hud.cooking_open() and _flat_distance(player.position, Vector3.ZERO) > FIRE_RANGE + 0.4:
		hud.set_cooking(false)
	if not hud.cooking_open():
		# Walking away cancels; nothing has been used up yet.
		sounds.cooking(false)
		_cooking = {}
		hud.set_cook_progress(0.0)
		return
	if _cooking.is_empty():
		return
	_cook_time += delta
	hud.set_cook_progress(minf(_cook_time / Tuning.num("cook_time"), 1.0))
	if _cook_time >= Tuning.num("cook_time"):
		if inventory.make(_cooking):
			hud.message("%s is ready!" % Items.title(_cooking["makes"]))
			sounds.play("pick_berries", Vector3.INF, -6.0)
		sounds.cooking(false)
		_cooking = {}
		hud.set_cook_progress(0.0)


func eat(id: String) -> void:
	if hunger > 99.0:
		hud.message("You're full.")
	elif inventory.remove(id, 1):
		player.eat(id)
		sounds.eating()
		hunger = minf(hunger + Items.food(id) * Tuning.num("food_gain"), 100.0)
		hud.message("You ate: %s" % Items.title(id).to_lower())


## Left click: eat food in hand, or swing the tool in hand.
func use_held() -> void:
	var id := held_item()
	if Items.food(id) > 0:
		eat(id)
	elif id == "rod":
		if _action == "fish":
			_fish()
	elif Items.is_tool_item(id) and _busy <= 0.0:
		if _action == "harvest" and (_target as Harvestable).tool_needed() == id:
			_swing_at(_target as Harvestable)
		else:
			_busy = 0.5
			sounds.play_later(0.1, "whoosh", Vector3.INF, -10.0)
			player.swing()


func _toggle_help() -> void:
	hud.show_help(not hud.help_open())
	debug.panel.visible = false
	sounds.play("open" if hud.help_open() else "close", Vector3.INF, -10.0)


func _menu_sound() -> void:
	sounds.play("open" if hud.menu_open() else "close", Vector3.INF, -10.0)


func _unhandled_input(event: InputEvent) -> void:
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
	elif event.is_action_pressed("debug"):
		debug.toggle()
	elif event.is_action_pressed("close"):
		if hud.menu_open() or hud.help_open():
			hud.close_menus()
			hud.show_help(false)
			_menu_sound()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(_zoom - 0.08, 0.55)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_zoom + 0.08, 1.45)
		elif event.button_index == MOUSE_BUTTON_LEFT and not hud.menu_open():
			use_held()
	else:
		for i in Inventory.HOTBAR:
			if event.is_action_pressed("slot_%d" % (i + 1)):
				hud.select(i)
				sounds.play("click", Vector3.INF, -12.0)
