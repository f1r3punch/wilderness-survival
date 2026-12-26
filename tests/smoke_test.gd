extends SceneTree
## Automatic check: plays through gathering, crafting, chopping, mining, fishing,
## cooking and eating, saving screenshots along the way.
## Run with:  godot --path . -s res://tests/smoke_test.gd -- <folder for screenshots> [gather|camp|world|moves|sound|survive|discard|wild|save]
## Leave the last word off to run everything, or run the parts side by side to save time.

var _failures := 0
var _game: Node3D
var _folder := "user://"


func _initialize() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(file))


func _press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.12)


func _go(where: Vector3) -> void:
	_game.player.position = where
	await _wait(0.5)


func _click(control: Control, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = control.get_global_rect().get_center()
		e.pressed = down
		root.push_input(e, true)
		await _wait(0.12)


func _collect_drops() -> void:
	for drop in _game.scenery.pickups.filter(func(p): return p.once):
		if is_instance_valid(drop):
			await _go(drop.position + Vector3(0, 0.2, 0.2))
			await _press(KEY_F)


func _drag(a: Control, b: Control) -> void:
	var start := a.get_global_rect().get_center()
	var end := b.get_global_rect().get_center()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = start
	e.pressed = true
	root.push_input(e, true)
	for i in 9:
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.position = start.lerp(end, i / 8.0)
		m.relative = (end - start) / 8.0
		root.push_input(m, true)
		await _wait(0.03)
		if i == 5:
			await _shot("8_dragging.png")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = end
	root.push_input(up, true)
	await _wait(0.15)


func _finger(index: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	root.push_input(e, true)
	await _wait(0.12)


func _slide(index: int, from: Vector2, to: Vector2) -> void:
	for i in range(1, 9):
		var e := InputEventScreenDrag.new()
		e.index = index
		e.position = from.lerp(to, i / 8.0)
		e.relative = (to - from) / 8.0
		root.push_input(e, true)
		await _wait(0.03)


func _tap(name_: String, finger := 0) -> void:
	var all: Dictionary = _game.touch.buttons()
	if not all.has(name_):
		_check(false, name_ + " button is on screen")
		return
	await _finger(finger, all[name_]["at"], true)
	await _finger(finger, all[name_]["at"], false)


## The iPad controls. Run with --touch after the part name.
func _touching(inv) -> void:
	var touch = _game.touch
	_check(touch != null, "touch controls are on")
	if touch == null:
		return
	var size: Vector2 = root.get_visible_rect().size
	var player: CharacterBody3D = _game.player
	await _go(Vector3(1.0, 0.2, 3.0))
	await _shot("t1_start.png")

	var from := Vector2(220, size.y - 320)
	var start := player.position
	await _finger(0, from, true)
	await _slide(0, from, from + Vector2(100, 0))
	await _wait(0.6)
	_check(player.position.distance_to(start) > 1.0 and not player.running, "thumb stick walks")
	await _slide(0, from + Vector2(100, 0), from + Vector2(200, 0))
	await _wait(0.3)
	_check(player.running, "pushing far runs")
	await _shot("t2_running.png")

	var right := Vector2(size.x * 0.65, size.y * 0.4)
	var yaw: float = _game._yaw
	await _finger(1, right, true)
	await _slide(1, right, right + Vector2(-260, 0))
	_check(absf(_game._yaw - yaw) > 1.0, "a second finger looks around while walking")
	await _finger(1, right, false)
	await _finger(0, from, false)
	await _wait(0.6)
	start = player.position
	await _wait(0.4)
	_check(player.position.distance_to(start) < 0.05, "lifting the thumb stops")
	await _shot("t3_turned.png")

	var zoom: float = _game._zoom
	await _finger(0, right, true)
	await _finger(1, right + Vector2(100, 0), true)
	await _slide(1, right + Vector2(100, 0), right + Vector2(260, 0))
	_check(_game._zoom < zoom, "spreading two fingers zooms in")
	await _finger(0, right, false)
	await _finger(1, right, false)

	var bush = _game.bushes[0]
	await _go(bush.position + Vector3(0, 0.2, 1.0))
	var had: int = inv.count("berries")
	await _shot("t4_bush.png")
	await _tap("action")
	await _wait(0.5)
	_check(inv.count("berries") == had + 3, "big button picks berries")

	inv.add("axe", 1)
	var tree
	for h in _game.scenery.harvestables:
		if h.kind == "tree" and h.alive and Vector2(h.position.x, h.position.z).length() < 22.0:
			tree = h
			break
	await _go(tree.position + Vector3(1.2, 0.3, 0.0))
	_game.hud.select(5)
	await _wait(0.2)
	await _shot("t5_tree.png")
	_check(touch.buttons()["action"]["text"] == "Chop", "button says Chop by a tree")
	await _finger(0, touch.buttons()["action"]["at"], true)
	await _wait(4.0)
	await _finger(0, touch.buttons()["action"]["at"], false)
	_check(_game.held_item() == "axe", "axe comes out by itself")
	_check(not tree.alive, "holding the button fells the tree")

	await _tap("bag")
	_check(_game.hud.bag_open(), "Bag button opens the backpack")
	await _shot("t6_bag.png")
	await _tap("close")
	_check(not _game.hud.menu_open(), "Close button shuts it")
	await _tap("make")
	_check(_game.hud.craft_open(), "Make button opens crafting")
	await _tap("close")

	await _tap("menu")
	await _shot("t7_menu.png")
	var menu = _game.settings
	menu._grown.button_down.emit()
	await _wait(0.5)
	menu._grown.button_up.emit()
	_check(not menu._locked[1].visible, "a quick tap does not open settings")
	menu._grown.button_down.emit()
	await _wait(2.0)
	_check(menu._locked[0].visible and menu._locked[1].visible, "holding shows Controls and Debug sliders")
	menu.show_page("sound")
	await _wait(0.3)
	await _shot("t8_sound.png")
	menu._volume_sliders["effects_volume"].value = 60.0
	_check(Tuning.num("effects_volume") == 60.0 and FileAccess.file_exists(SettingsMenu.path), "volume changes and is saved")
	menu.show_page("keys")
	await _wait(0.3)
	await _shot("t8_keys.png")
	menu.bind("interact", KEY_E)
	_check(SettingsMenu.key_name("interact") == "E", "a key can be changed")
	menu.bind("run", KEY_E)
	_check(SettingsMenu.key_name("run") == "E" and SettingsMenu.key_name("interact") == "Shift", "taking a used key swaps them")
	menu.reset_keys()
	_check(SettingsMenu.key_name("interact") == "F" and SettingsMenu.key_name("run") == "Shift", "keys reset")
	menu.open_debug()
	await _wait(0.3)
	_check(_game.debug.panel.visible, "Debug sliders open from the menu")
	await _shot("t8_settings.png")
	await _tap("menu")
	_check(not _game.debug.panel.visible, "Menu closes them")

	inv.add("spear", 1)
	inv.add("tent", 1)
	await _go(Vector3(3.0, 0.2, 7.0))
	touch._take_out("spear")
	await _wait(0.3)
	await _tap("throw")
	await _wait(1.5)
	_check(inv.count("spear") == 0, "Throw button throws the spear")
	touch._take_out("tent")
	await _wait(0.5)
	await _shot("t9_tent.png")
	await _tap("turn")
	await _tap("action")
	await _wait(0.8)
	_check(_game.builder.structures.size() == 1, "big button places the tent")

	inv.add("bow", 1)
	inv.add("arrow", 3)
	touch._take_out("bow")
	await _wait(0.3)
	await _shot("t10_bow.png")
	await _tap("shoot")
	await _wait(1.0)
	_check(inv.count("arrow") == 2, "Shoot button fires an arrow")

	# Swap to mouse and keyboard from the menu, and back again.
	await _tap("menu")
	_game.settings._grown.button_down.emit()
	await _wait(2.0)
	await _shot("s1_touch_menu.png")
	await _click(_game.settings._switch)
	await _wait(0.5)
	_check(_game.touch == null and not TouchControls.on, "menu switches to mouse and keyboard")
	_check(_game.settings.is_open() and _game.hud.help_button.visible and _game.hud._slots[0].number == 1,
			"screen changes to mouse and keyboard style")
	await _shot("s2_mouse_menu.png")
	await _press(KEY_ESCAPE)
	await _shot("s3_mouse.png")
	var here := player.position
	Input.action_press("move_left")
	await _wait(0.8)
	Input.action_release("move_left")
	_check(player.position.distance_to(here) > 1.0, "keys walk after switching")
	await _click(_game.hud._menu_button)
	await _click(_game.settings._switch)
	await _wait(0.5)
	_check(_game.touch != null and TouchControls.on and not _game.hud.help_button.visible, "menu switches back to iPad controls")
	await _tap("menu")
	await _wait(0.3)
	await _tap("bag")
	_check(_game.hud.bag_open(), "touch buttons work after switching back")
	await _shot("s4_touch_again.png")
	var cfg := ConfigFile.new()
	_check(cfg.load(SettingsMenu.path) == OK and cfg.get_value("touch", "on") == true, "the choice is saved")


## Clicks the button for a recipe in whichever menu is open.
func _click_recipe(makes: String) -> void:
	for entry in _game.hud._recipe_buttons:
		if entry["recipe"]["makes"] == makes and entry["button"].is_visible_in_tree():
			await _click(entry["button"])
			return
	_check(false, makes + " has a visible button")


func _hold(id: String) -> void:
	for i in 8:
		if _game.inventory.id_at(i) == id:
			await _press(KEY_1 + i)
			return
	_check(false, id + " is in the hotbar")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_folder = args[0]
	# Never read or overwrite the player's own saved settings.
	SettingsMenu.path = _folder.path_join("test_settings.cfg")
	DirAccess.remove_absolute(SettingsMenu.path)
	SaveGame.path = _folder.path_join("test_save.dat")
	SaveGame.erase()
	var began := Time.get_ticks_msec()
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	print("LOAD ", Time.get_ticks_msec() - began, " ms")
	await _wait(3.0)
	await _shot("1_start.png")
	var player: CharacterBody3D = _game.player
	var inv = _game.inventory

	var start := player.position
	Input.action_press("move_right")
	await _wait(0.8)
	Input.action_release("move_right")
	_check(player.position.distance_to(start) > 1.5, "walking moves the camper")
	_check(absf(player.position.y) < 0.5, "camper stays on the ground")

	var part: String = args[1] if args.size() > 1 else "all"
	if part in ["camp", "moves"]:
		# Start with what the gathering half would have collected.
		for item in [["berries", 6], ["axe", 1], ["pickaxe", 1], ["stick", 6], ["stone", 6], ["wood", 4]]:
			inv.add(item[0], item[1])
	if part in ["all", "gather"]:
		await _gathering(inv)
	if part in ["all", "camp"]:
		await _camp_life(inv)
	if part in ["all", "world"]:
		await _world()
	if part in ["all", "moves"]:
		await _moves(inv)
	if part in ["all", "sound"]:
		await _sound()
	if part in ["all", "survive"]:
		await _survive(inv)
	if part in ["all", "discard"]:
		await _discarding(inv)
	if part in ["all", "wild"]:
		await _wild(inv)
	if part in ["all", "save"]:
		await _saving(inv)  # last: it swaps in a fresh game
	if part == "touch":
		await _touching(inv)
	print("FPS ", Engine.get_frames_per_second())
	print("RESULT: ", "OK" if _failures == 0 else "%d failures" % _failures)
	quit(_failures)


## Dragging things out of the backpack onto the ground.
func _discarding(inv) -> void:
	for i in inv.SIZE:
		inv.take_slot(i)
	await _go(Vector3(3, 0.2, 5))
	inv.add("berries", 7)
	inv.add("axe", 1)
	inv.add("tent", 1)
	inv.add("rod", 1)
	inv.add("cooked_fish", 2)
	var spot := Control.new()
	spot.position = Vector2(60, 200)
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(spot)
	var dropped := func(): return _game.scenery.pickups.filter(func(p): return p.discarded)
	await _press(KEY_TAB)
	await _drag(_game.hud._slots[0], _game.hud._bag.get_child(0).get_child(0))
	_check(inv.count("berries") == 7, "letting go on the backpack panel keeps the item")
	for i in 5:
		await _drag(_game.hud._slots[i], spot)
	_check(inv.count("berries") == 0 and inv.count("axe") == 0 and dropped.call().size() == 5, "dragging outside drops whole stacks")
	await _press(KEY_TAB)
	await _wait(0.4)
	await _shot("20_discarded.png")
	Tuning.values["loot"] = 3.0
	var tries := 0
	while dropped.call().size() > 1 and tries < 8:
		tries += 1
		await _press(KEY_F)
		await _wait(0.5)
	Tuning.values["loot"] = 1.0
	_check(dropped.call().size() == 1 and inv.count("berries") in [0, 7], "dropped things can be picked up, same amount")
	Tuning.values["drop_life"] = 5.0
	await _wait(6.0)
	_check(dropped.call().is_empty(), "dropped things vanish after a while")
	Tuning.values["drop_life"] = 120.0
	await _wait(0.5)


## Tent, rabbits, spear, campfire wood, health and collapsing.
func _survive(inv) -> void:
	var player = _game.player
	var build = _game.builder
	var hunt = _game.hunting
	_check(hunt.bunnies.size() >= 5, "rabbits live in the forest")
	inv.add("axe", 1)
	inv.add("spear", 1)
	inv.add("stick", 10)
	inv.add("wood", 14)

	await _press(KEY_C)
	await _click(_game.hud._tabs["Structures"])
	await _shot("s0_crafting.png")
	await _click_recipe("tent")
	await _press(KEY_C)
	_check(inv.count("tent") == 1 and inv.count("wood") == 6, "a tent can be made")
	await _hold("tent")
	await _go(Vector3(3.0, 0.2, 5.5))
	_game._aim_override = Vector3(0.0, 0.0, 0.5)
	await _wait(0.2)
	await _press(KEY_F)
	_check(build.structures.is_empty() and inv.count("tent") == 1, "it won't go on top of the campfire")
	await _shot("s1_blocked.png")
	_game._aim_override = Vector3(6.5, 0.0, 5.5)
	await _wait(0.2)
	await _press(KEY_R)
	await _shot("s2_ghost.png")
	await _press(KEY_F)
	await _wait(0.8)
	_check(build.structures.size() == 1 and inv.count("tent") == 0, "F puts the tent down")
	await _shot("s3_tent.png")
	await _go(build.structures[0].front() + Vector3(0, 0.2, 0))
	await _press(KEY_X)
	_check(build.structures.is_empty() and inv.count("tent") == 1, "X packs it up again")
	await _wait(0.6)
	await _go(Vector3(3.0, 0.2, 5.5))
	await _hold("tent")
	await _wait(0.2)
	_game.use_held()
	await _wait(0.5)
	_check(build.structures.size() == 1, "clicking places it too")

	# Rabbits: walking up makes them wary, running scares them off.
	var spot := Vector3(1.0, 0.2, 9.5)
	await _go(spot)
	await _hold("spear")
	var b = hunt.bunnies[0]
	_put(b, spot + Vector3(1.8, 0, 0))
	await _wait(0.15)
	await _shot("s4_bunny.png")
	await _press(KEY_F)
	await _wait(0.5)
	_check(not b.alive, "a jab gets a rabbit up close")
	await _collect_drops()
	_check(inv.count("meat") == 1, "it leaves meat")
	await _go(spot)
	b = hunt.bunnies[1]
	_put(b, spot + Vector3(6.0, 0, 0))
	_game._aim_override = b.position + Vector3(0.4, 0, 0.3)
	var slot: int = _game.hud.selected
	await _right_click()
	await _wait(0.12)
	await _shot("s5_throw.png")
	_check(inv.count("spear") == 0, "right click throws the spear")
	await _wait(1.0)
	_check(not b.alive, "a thrown spear gets a rabbit from afar")
	await _shot("s6_spear_landed.png")
	await _collect_drops()
	_check(inv.id_at(slot) == "spear" and inv.count("meat") == 2, "the spear comes back to the same slot")
	_game._aim_override = _pond_middle()
	await _go(Vector3(-2.6, 0.2, 0.5))
	await _right_click()
	await _wait(1.3)
	await _collect_drops()
	_check(inv.count("spear") == 1, "a spear thrown in the pond can be fetched")
	b = hunt.bunnies[2]
	await _go(spot)
	_put(b, spot + Vector3(5.5, 0, 0))
	Input.action_press("run")
	Input.action_press("move_right")
	await _wait(0.4)
	Input.action_release("move_right")
	Input.action_release("run")
	_check(b.fleeing, "running scares rabbits")
	var gap: float = b.position.distance_to(player.position)
	await _wait(1.2)
	_check(b.position.distance_to(player.position) > gap + 2.0, "and they get away")
	Tuning.values["bunny_return"] = 5.0
	await _wait(5.2)
	_check(hunt.bunnies[0].alive and hunt.bunnies[1].alive, "caught rabbits are replaced later")

	# Campfire wood.
	var fire = _game.campfire
	await _press(KEY_8)
	await _go(Vector3(1.4, 0.2, 1.2))
	fire.fuel = 0.0
	await _wait(1.5)
	await _shot("s7_fire_out.png")
	await _press(KEY_F)
	_game.start_cooking(Items.COOK[2])
	await _wait(0.3)
	_check(_game._cooking.is_empty(), "no cooking on a dead fire")
	var wood: int = inv.count("wood")
	await _click(_game.hud._fuel_button)
	_check(fire.lit() and inv.count("wood") == wood - 1, "adding wood lights it again")
	_game.start_cooking(Items.COOK[2])
	await _wait(1.0)
	await _shot("s8_campfire_menu.png")
	await _wait(1.6)
	_check(inv.count("cooked_meat") == 1, "meat gets cooked")
	await _press(KEY_F)

	# Health.
	_game.health = 50.0
	_game.hunger = 90.0
	_game.thirst = 90.0
	await _wait(1.0)
	_check(_game.health > 50.3, "being fed and watered heals")
	_game.hunger = 0.0
	_game.health = 4.0
	await _wait(1.0)
	_check(_game.health < 3.5, "an empty food bar hurts")
	await _shot("s9_starving.png")
	await _go(Vector3(-2.0, 0.2, 8.0))
	_game.health = 0.3
	await _wait(1.2)
	_check(_game.dead, "you collapse at zero health")
	await _wait(1.3)
	await _shot("s10_collapsed.png")
	await _wait(2.2)
	await _shot("s11_woke.png")
	_check(not _game.dead and _game.health > 90.0, "and wake up healthy")
	_check(player.position.distance_to(build.structures[0].front()) < 0.8, "next to the tent")
	_check(inv.count("axe") == 1 and inv.count("spear") == 1, "tools are kept")
	_check(inv.count("wood") + inv.count("stick") + inv.count("meat") + inv.count("cooked_meat") == 0, "food and materials are lost")
	build.pack_up(build.structures[0])
	_game.thirst = 0.0
	_game.health = 0.2
	await _wait(4.6)
	_check(not _game.dead and player.position.distance_to(_game.CAMP_SPAWN) < 0.8, "without a tent you wake at the campfire")


func _pond_middle() -> Vector3:
	return Vector3(Terrain.POND.x, 0, Terrain.POND.y)


func _put(b, at: Vector3) -> void:
	b.position = _game.hunting.ground(at.x, at.z)
	b._hop = 1.0
	b._wait = 3.0
	b.alarm = 0.0
	b.fleeing = false


func _right_click() -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_RIGHT
		e.position = Vector2(800, 300)
		e.pressed = down
		root.push_input(e, true)
		await _wait(0.15)


## Loudness on a bus over a moment, in decibels.
func _loudness(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	var total := 0.0
	for n in 40:
		await _wait(0.025)
		total += db_to_linear(maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0)))
	return linear_to_db(maxf(total / 40.0, 0.00001))


func _heard(what: String) -> int:
	return _game.sounds.played.get(what, 0)


## Is everything audible, does water get louder up close, and do actions make their sounds?
func _sound() -> void:
	var s = _game.sounds
	var inv = _game.inventory
	var spots := {"waterfall": Vector3(-10.4, 0.3, -6.4), "campfire": Vector3(1.4, 0.2, 1.2),
			"river": Vector3(-9.2, 0.3, 8.0), "deep forest": Vector3(15.0, 1.0, 12.0)}
	var level := {}
	for spot: String in spots:
		await _go(spots[spot])
		level[spot] = await _loudness("Nature")
		print("LEVEL %s %.1f dB" % [spot, level[spot]])
	_check(level["deep forest"] > -50.0, "the forest is never silent")
	_check(level["waterfall"] > level["deep forest"] + 5.0, "the waterfall is much louder up close")
	_check(level["river"] > level["deep forest"], "the river can be heard beside it")
	_check(level["campfire"] < -3.0 and level["waterfall"] < -3.0, "nothing is loud enough to distort")

	Tuning.values["nature_volume"] = 0.0
	await _wait(0.3)
	_check(await _loudness("Nature") < -60.0, "the nature slider can silence it")
	Tuning.values["nature_volume"] = 100.0

	s._sing()
	_check(_heard("bird") > 0, "birds call from the trees")
	await _go(Vector3(3.0, 0.2, 6.0))
	Input.action_press("move_right")
	await _wait(1.0)
	Input.action_release("move_right")
	_check(_heard("step_grass") + _heard("step_dirt") >= 2, "footsteps are heard")

	for id in ["axe", "pickaxe"]:
		inv.add(id, 1)
		await _hold(id)
		var kind := "tree" if id == "axe" else "rock"
		var target = _game.scenery.harvestables.filter(func(h): return h.kind == kind and h.alive and h.position.length() < 18.0)[0]
		await _go(target.position + Vector3(0, 0.3, target.reach - 0.25))
		for i in 3:
			_game._swing_at(target)
			await _wait(0.6)
		await _wait(0.8)
	_check(_heard("chop") == 3 and _heard("tree_fall") == 1 and _heard("logs_drop") == 1, "chopping, a falling tree and its logs")
	_check(_heard("mine") == 3 and _heard("rock_break") == 1 and _heard("stones_drop") == 1, "mining and a breaking boulder")
	inv.add("berries", 6)
	_game.hunger = 40.0
	_game.thirst = 40.0
	_game.eat("berries")
	await _wait(1.0)
	_check(_heard("eat") == 3, "eating crunches")
	await _go(Vector3(-3.4, 0.2, 1.0))
	_game._drink()
	_check(_heard("drink") == 1, "drinking")
	await _go(Vector3(1.6, 0.2, 1.2))
	_game.hud.set_cooking(true)
	_game.start_cooking(Items.COOK.filter(func(r): return r["needs"].has("berries"))[0])
	await _wait(0.5)
	_check(not s.loops["sizzle"].stream_paused, "food sizzles while cooking")
	await _wait(2.0)
	_check(s.loops["sizzle"].stream_paused, "the sizzle stops when it's done")
	_game.hud.close_menus()


## Running and every action's animation. Saves a strip of poses to look over.
func _moves(inv) -> void:
	var player = _game.player
	_game._zoom = 0.55
	var pace := {}
	for how in ["walk", "run"]:
		await _go(Vector3(-2.0, 0.2, 6.0))
		await _wait(0.4)
		if how == "run":
			Input.action_press("run")
		Input.action_press("move_right")
		await _wait(0.6)
		pace[how] = Vector2(player.velocity.x, player.velocity.z).length()
		await _pose_shot("m_" + how)
		Input.action_release("move_right")
		Input.action_release("run")
	_check(not _game.hud.help_open(), "the controls list starts hidden")
	await _click(_game.hud.help_button)
	_check(_game.hud.help_open(), "clicking the ? shows the controls")
	await _shot("m_help.png")
	await _press(KEY_F1)
	_check(_game.debug.panel.visible and not _game.hud.help_open(), "the debug menu takes its place")
	await _press(KEY_H)
	_check(_game.hud.help_open() and not _game.debug.panel.visible, "H opens it too")
	await _press(KEY_ESCAPE)
	_check(not _game.hud.help_open(), "Esc hides it")
	_check(pace["run"] > pace["walk"] * 1.5, "holding Shift makes you run")

	await _go(Vector3(2.0, 0.2, 5.5))
	player.body.rotation.y = 1.1
	await _wait(0.6)
	await _pose_shot("m_idle")
	for id in ["axe", "pickaxe", "spear", "rod"]:
		if inv.count(id) == 0:
			inv.add(id, 1)
		await _hold(id)
		await _wait(0.3)
		await _pose_shot("m_%s_hold" % id)
		var action: String = Player.SWINGS[id]
		var keys: Array = Camper.ACTIONS[action]["keys"]
		for i in 2:
			player.body.play(action)
			while player.body.acting() and player.body._progress < keys[i][0]:
				await process_frame
			await _pose_shot("m_%s_%d" % [id, i])
			await _wait(0.6)
	await _press(KEY_8)
	for action in ["pickup", "gather", "drink", "eat"]:
		var middle: float = Camper.ACTIONS[action]["keys"][1][0]
		if action == "eat":
			player.eat("cooked_fish")
		else:
			player.body.play(action)
		while player.body.acting() and player.body._progress < middle:
			await process_frame
		await _pose_shot("m_" + action)
		await _wait(1.2)
	_check(not player.body.acting(), "every action finishes and returns to idle")


## Just the area around the camper.
func _pose_shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.get_region(Rect2i(650, 260, 300, 330)).save_png(_folder.path_join(file + ".png"))


## The river, the waterfall and the debug menu.
func _world() -> void:
	var land = _game._terrain
	var wet := true
	var held_in := true
	for leaving in [false, true]:
		var path: PackedVector2Array = land.outflow if leaving else land.inflow
		for i in range(1, path.size() - 1):
			if path[i].distance_to(Terrain.POND) < Terrain.POND_RADIUS + 1.5:
				continue
			var t := float(i) / (path.size() - 1)
			var y: float = land.level(t, leaving)
			var side := (path[i + 1] - path[i - 1]).normalized().orthogonal()
			wet = wet and land.height(path[i].x, path[i].y) < y - 0.2
			for s in [-1.0, 1.0]:
				var b: Vector2 = path[i] + side * s * (land.half_width(t, leaving) + 0.5)
				held_in = held_in and land.height(b.x, b.y) > y
	_check(wet, "the river bed is under water all the way")
	_check(held_in, "the banks hold the river in")

	var views := {"w1_pond": Vector2(-6.0, 6.2), "w2_falls": Vector2(-8.6, -5.6), "w3_out": Vector2(-13.5, 10.0), "w4_top": Vector2(-13.0, -14.0)}
	for view: String in views:
		var at: Vector2 = views[view]
		await _go(Vector3(at.x, land.height(at.x, at.y) + 0.3, at.y))
		await _wait(1.0)
		await _shot(view + ".png")

	var bank: Vector2 = land.outflow[14]
	await _go(Vector3(bank.x + 1.6, land.height(bank.x + 1.6, bank.y) + 0.2, bank.y))
	_game.thirst = 40.0
	await _press(KEY_F)
	_check(_game.thirst > 60.0, "you can drink from the river too")
	Input.action_press("move_left")
	await _wait(1.6)
	Input.action_release("move_left")
	_check(_game.player.position.x < bank.x - 0.8, "you can wade across the river")

	await _press(KEY_F1)
	_check(_game.debug.panel.visible, "F1 opens the debug menu")
	var slider: HSlider = _game.debug.sliders["food_drain"]
	await _click(slider)
	_check(Tuning.num("food_drain") > 3.0, "clicking a slider changes the number")
	var food: float = _game.hunger
	await _wait(1.0)
	_check(food - _game.hunger > 0.7, "food really drains faster")
	await _shot("w5_debug.png")
	var tree = _game.scenery.harvestables.filter(func(h): return h.kind == "tree")[0]
	_game.debug.sliders["hits"].value = 1
	tree.hit()
	_check(not tree.alive, "one-hit chopping works from the slider")
	_game.regrow_everything()
	_check(tree.alive, "Regrow all brings it back")
	tree.hit()
	_game.debug.sliders["node_regrow"].value = 5
	_game.debug.sliders["game_speed"].value = 5
	await create_timer(1.6, true, false, true).timeout
	_check(tree.alive, "regrow time and game speed sliders work")
	_game.debug.reset()
	_check(Tuning.num("food_drain") == 1.0 and Engine.time_scale == 1.0, "Reset puts everything back to normal")
	await _press(KEY_F1)


func _gathering(inv) -> void:
	var bush = _game.bushes[0]
	await _go(bush.position + Vector3(0.2, 0.1, 1.1))
	await _press(KEY_F)
	_check(inv.count("berries") == 3, "F picks 3 berries")
	bush = _game.bushes[1]
	await _go(bush.position + Vector3(0.2, 0.1, 1.1))
	await _press(KEY_F)
	_check(inv.count("berries") == 6, "second bush adds 3 more")

	for item in _game.scenery.pickups.slice(0, 8):
		await _go(item.position + Vector3(0, 0.1, 0.3))
		await _press(KEY_F)
	_check(inv.count("stick") >= 10 and inv.count("stone") >= 6, "sticks and stones can be picked up")

	await _press(KEY_TAB)
	_check(_game.hud.bag_open(), "Tab opens the backpack")
	await _shot("2_backpack.png")
	await _press(KEY_C)
	_check(_game.hud.craft_open() and not _game.hud.bag_open(), "C swaps to the crafting menu")
	await _shot("2b_crafting.png")
	await _click_recipe("axe")
	await _click(_game.hud._tabs["Tools"])
	await _click_recipe("pickaxe")
	await _shot("2c_crafting_tools.png")
	_check(inv.count("axe") == 1 and inv.count("pickaxe") == 1, "axe and pickaxe can be made by clicking")
	await _press(KEY_C)
	_check(not _game.hud.menu_open(), "C closes it again")

	var tree = null
	var rock = null
	for h in _game.scenery.harvestables:
		if h.kind == "tree" and tree == null and Vector2(h.position.x, h.position.z).length() < 14.0:
			tree = h
		if h.kind == "rock" and rock == null:
			rock = h
	await _go(tree.position + Vector3(0.3, 0.2, 1.0))
	await _press(KEY_F)
	_check(tree.alive, "a tree needs the axe in hand")
	await _hold("axe")
	await _shot("3_axe.png")
	for i in 3:
		await _press(KEY_F)
		await _wait(0.5)
	_check(not tree.alive and inv.count("wood") == 0, "felled tree puts nothing straight in the backpack")
	await _wait(1.2)
	await _shot("3b_logs.png")
	var sticks: int = inv.count("stick")
	await _collect_drops()
	_check(inv.count("wood") == 4 and inv.count("stick") >= sticks + 2, "logs and sticks are picked up off the ground")
	await _hold("pickaxe")
	await _go(rock.position + Vector3(0.0, 0.3, rock.reach - 0.2))
	var before: int = inv.count("stone")
	for i in 3:
		await _press(KEY_F)
		await _wait(0.5)
	_check(not rock.alive and inv.count("stone") == before, "broken boulder puts nothing straight in the backpack")
	await _wait(0.8)
	await _shot("3c_stones.png")
	await _collect_drops()
	_check(inv.count("stone") >= before + 4, "its stones are picked up off the ground")


func _camp_life(inv) -> void:
	# Gather the rest of the sticks needed for the pole and spear.
	inv.add("stick", 8)
	inv.add("stone", 2)
	_game.craft(Items.CRAFT[2])
	_game.craft(Items.CRAFT[3])
	_check(inv.count("spear") == 1 and inv.count("rod") == 1, "spear and fishing pole can be made")

	_game.thirst = 40.0
	await _hold("spear")
	await _go(Vector3(Terrain.POND.x + Terrain.POND_RADIUS + 0.3, 0.3, Terrain.POND.y + 1.0))
	await _wait(0.8)
	await _shot("4a_drink.png")
	await _press(KEY_F)
	_check(_game.thirst > 60.0, "drinking from the pond fills the water bar")
	await _hold("rod")
	await _go(Vector3(Terrain.POND.x + Terrain.POND_RADIUS + 0.3, 0.3, Terrain.POND.y + 1.0))
	await _wait(1.0)
	await _press(KEY_F)
	await _wait(0.5)
	_check(_game.fishing.state == 1, "F casts the line")
	_game.fishing.force_bite()
	await _wait(0.3)
	await _shot("4_fishing.png")
	await _press(KEY_F)
	_check(inv.count("fish") == 1, "reeling in on a bite catches a fish")

	await _go(Vector3(0.3, 0.3, 1.7))
	await _press(KEY_F)
	_check(_game.hud.cooking_open(), "F at the campfire opens cooking")
	_game.start_cooking(Items.COOK[0])
	await _wait(1.0)
	await _shot("5_cooking.png")
	await _wait(1.5)
	_check(inv.count("cooked_fish") == 1 and inv.count("fish") == 0, "fish gets cooked")
	_game.start_cooking(Items.COOK[1])
	await _wait(2.5)
	_check(inv.count("roast_berries") == 1 and inv.count("berries") == 1, "berries get roasted")
	await _press(KEY_F)

	_game.hunger = 30.0
	await _hold("cooked_fish")
	_game.use_held()
	_check(_game.hunger > 70.0 and inv.count("cooked_fish") == 0, "eating fills the food bar")

	_game.hunger = 30.0
	await _press(KEY_TAB)
	_game.hud.eat_pressed.emit("roast_berries")
	_check(_game.hunger > 65.0 and inv.count("roast_berries") == 0, "food can be eaten from the backpack")
	await _shot("7_backpack_full.png")
	var from: String = inv.id_at(1)
	await _drag(_game.hud._slots[1], _game.hud._slots[20])
	_check(from != "" and inv.id_at(20) == from and inv.id_at(1) == "", "dragging moves an item to the backpack")
	await _drag(_game.hud._slots[20], _game.hud._slots[1])
	_check(inv.id_at(1) == from, "and back to the hotbar")
	await _press(KEY_TAB)

	await _hold("spear")
	await _wait(0.6)
	await _shot("6_spear.png")


func _ground(x: float, z: float) -> Vector3:
	return _game.hunting.ground(x, z) + Vector3(0, 0.2, 0)


## The bigger map, deer, the bow and the bear.
func _wild(inv) -> void:
	var player = _game.player
	var hunt = _game.hunting
	var bear = hunt.bear
	_check(hunt.deer.size() >= 5, "deer live in the forest")
	for view in [["x_meadow", Scenery.MEADOW], ["x_den", Vector2(17.5, -14.0)], ["x_far_west", Vector2(-34.0, -8.0)],
			["x_far_south", Vector2(-4.0, 36.0)], ["x_river_end", Vector2(-24.0, 29.0)], ["x_top", Vector2(-24.0, -28.0)]]:
		bear._calm = 30.0
		await _go(_ground(view[1].x, view[1].y))
		await _wait(1.0)
		await _shot(view[0] + ".png")
		_check(Vector2(player.position.x, player.position.z).distance_to(view[1]) < 1.0, "can stand at " + view[0])
	await _go(_ground(0.0, 38.0))
	Input.action_press("move_down")
	await _wait(1.5)
	Input.action_release("move_down")
	_check(Vector2(player.position.x, player.position.z).length() < Player.LIMIT + 0.2 and player.position.y > -3.0, "the edge of the forest holds")

	inv.add("stick", 10)
	inv.add("stone", 3)
	inv.add("wood", 2)
	await _go(Vector3(3.0, 0.2, 7.0))
	await _press(KEY_C)
	await _click(_game.hud._tabs["Weapons"])
	await _wait(0.2)
	await _shot("x_weapons.png")
	await _click_recipe("bow")
	await _click_recipe("arrow")
	await _press(KEY_C)
	_check(inv.count("bow") == 1 and inv.count("arrow") == 4, "a bow and four arrows can be made")
	await _hold("bow")
	await _wait(0.4)
	await _pose_shot("x_bow_hold")

	# A deer in the meadow.
	var spot: Vector3 = _ground(Scenery.MEADOW.x - 5.0, Scenery.MEADOW.y)
	await _go(spot)
	for d in hunt.deer:
		d.alarm = 0.0
		d.fleeing = false
	var deer = hunt.deer[0]
	for other in hunt.bunnies + hunt.deer:  # nothing else in the line of fire
		if other.position.distance_to(spot) < 16.0:
			other.position = hunt.ground(-20.0 - randf() * 5.0, 5.0 + randf() * 5.0)
			if other is Bunny:
				_put(other, other.position)
	deer.position = hunt.ground(spot.x + 9.0, spot.z)
	deer._wait = 9.0
	_game._aim_override = deer.position + Vector3(0.5, 0, 0.4)
	await _wait(0.2)
	await _shot("x_deer.png")
	_game.use_held()
	await _wait(0.28)
	await _pose_shot("x_bow_draw")
	await _wait(0.12)
	await _shot("x_arrow_flying.png")
	await _wait(0.8)
	_check(not deer.alive and inv.count("arrow") == 3, "an arrow gets a deer and is used up")
	await _wait(0.8)
	var had: int = inv.count("meat")
	await _collect_drops()
	_check(inv.count("meat") == had + 3, "a deer leaves three meat")
	_game._aim_override = _ground(3.0, 25.0)
	await _go(_ground(3.0, 15.0))
	await _wait(0.8)
	var lying: int = _game.scenery.pickups.size()
	_game.use_held()
	await _wait(1.5)
	_check(inv.count("arrow") == 2 and _game.scenery.pickups.size() == lying, "a missed arrow is gone too")
	deer = hunt.deer[1]
	await _go(spot)
	deer.position = hunt.ground(spot.x + 6.0, spot.z)
	deer.fleeing = false
	deer.alarm = 0.0
	Input.action_press("run")
	Input.action_press("move_right")
	await _wait(0.6)
	_check(deer.fleeing, "running scares deer")
	await _shot("x_deer_runs.png")
	Input.action_release("move_right")
	Input.action_release("run")

	# The bear: roars first, then chases, bites a little, and stays in its territory.
	bear._calm = 0.0
	bear._set_state(Bear.State.ROAM)
	bear.position = hunt.ground(bear.mouth.x, bear.mouth.y)
	var close: Vector2 = bear.mouth - bear.mouth.normalized() * 5.0
	_game.health = 100.0
	await _go(_ground(close.x, close.y))
	await _wait(0.3)
	_check(bear.state == Bear.State.WARN and _heard("roar") == 1, "the bear stands up and roars first")
	await _wait(0.4)
	await _shot("x_bear_warns.png")
	_check(_game.health > 99.0, "a warning doesn't hurt")
	var t := 0.0
	while _game.health > 99.0 and t < 6.0:
		await _wait(0.1)
		t += 0.1
	await _shot("x_bear_bites.png")
	_check(_game.health > 80.0 and _game.health < 90.0, "a bite takes a little health (%d left)" % _game.health)
	var after: float = _game.health
	await _wait(2.5)
	_check(_game.health >= after, "there's time to get away after a bite")
	# Walk home; the bear must not follow into camp.
	var nearest_camp := 99.0
	var home := Vector2(4.0, -6.0)
	t = 0.0
	while t < 12.0:
		var here := Vector2(player.position.x, player.position.z)
		var step := (home - here).limit_length(7.1 * 0.1)
		player.position = _ground(here.x + step.x, here.y + step.y)
		await _wait(0.1)
		t += 0.1
		nearest_camp = minf(nearest_camp, bear._flat().length())
	_check(nearest_camp > 15.0, "the bear stays away from camp (closest %.1f m)" % nearest_camp)
	_check(bear.state in [Bear.State.HOME, Bear.State.ROAM], "and goes home")
	_check(_game.health >= after, "running gets you away unhurt")
	bear._calm = 0.0
	bear.position = hunt.ground(bear.mouth.x, bear.mouth.y)
	bear._set_state(Bear.State.ROAM)
	inv.add("arrow", 5)
	bear._calm = 0.0
	await _go(_ground(close.x, close.y))
	for i in 3:
		_game._aim_override = bear.position
		_game._busy = 0.0
		_game.use_held()
		await _wait(0.75)
	_check(bear.courage <= 0 and bear.alive, "three arrows scare the bear off, unharmed")
	t = 0.0
	while bear.state != Bear.State.NAP and t < 8.0:
		await _wait(0.2)
		t += 0.2
	_check(bear.state == Bear.State.NAP, "it goes home for a nap")
	await _wait(1.0)
	await _shot("x_bear_naps.png")
	# Knocked out by the bear: nothing is lost.
	bear._set_state(Bear.State.ROAM)
	bear.courage = 3
	bear._calm = 0.0
	_game.health = 5.0
	var wood: int = inv.count("stone") + inv.count("wood") + inv.count("arrow")
	await _wait(0.2)
	_game._bitten()
	_check(_game.dead, "a bite at low health knocks you out")
	await _wait(4.6)
	_check(not _game.dead and inv.count("stone") + inv.count("wood") + inv.count("arrow") == wood, "you wake up with all your things")
	_check(player.position.distance_to(_game.CAMP_SPAWN) < 0.8, "back at camp")
	_game._aim_override = Vector3.INF


## Saving, coming back to a saved game, and starting over.
func _saving(inv) -> void:
	inv.add("axe", 1)
	inv.add("wood", 9)
	inv.add("arrow", 7)
	inv.add("tent", 1)
	inv.add("berries", 5)
	await _go(Vector3(3.0, 0.2, 5.5))
	await _hold("tent")
	_game._aim_override = Vector3(6.5, 0.0, 5.5)
	await _wait(0.2)
	await _press(KEY_F)
	await _wait(0.6)
	_game._aim_override = Vector3.INF
	_check(_game.builder.structures.size() == 1, "a tent is up")
	var tent_at: Vector3 = _game.builder.structures[0].position
	var tree = _game.scenery.harvestables.filter(func(h): return h.kind == "tree")[4]
	for i in 3:
		tree.hit()
	_game.bushes[0].harvest()
	var stick = _game.scenery.pickups[0]
	stick.take()
	_game.discard(inv.slots.find_custom(func(s): return s.get("id", "") == "berries"))
	_game.hunger = 61.0
	_game.thirst = 47.0
	_game.health = 72.0
	_game.campfire.fuel = 33.0
	await _go(_ground(12.0, 9.0))
	SaveGame.erase()
	_game._save_wait = 0.5
	await _wait(1.0)
	_check(SaveGame.exists(), "the game saves by itself")
	var lost_at: Vector3 = player_at()
	await _wait(0.2)

	# Close it and open it again.
	await _reopen()
	inv = _game.inventory
	await _shot("y_loaded.png")
	_check(player_at().distance_to(lost_at) < 0.6, "you come back where you were")
	_check(inv.count("axe") == 1 and inv.count("wood") == 9 and inv.count("arrow") == 7, "with the same backpack")
	_check(absf(_game.hunger - 61.0) < 3.0 and absf(_game.thirst - 47.0) < 3.0 and absf(_game.health - 72.0) < 5.0, "the same bars")
	_check(absf(_game.campfire.fuel - 33.0) < 3.0, "the same fire")
	_check(_game.builder.structures.size() == 1 and _game.builder.structures[0].position.distance_to(tent_at) < 0.1, "and the tent still up")
	_check(not _game.scenery.harvestables.filter(func(h): return h.kind == "tree")[4].alive, "the felled tree is still down")
	_check(_game.scenery.harvestables.filter(func(h): return not h.alive).size() == 1, "and only that one")
	_check(not _game.bushes[0].ripe and not _game.scenery.pickups[0].ready_to_take, "picked things are still picked")
	_check(_game.scenery.pickups.filter(func(p): return p.discarded and p.item == "berries" and p.amount == 5).size() == 1, "dropped things still lie there")

	# A broken file must not stop the game; the one before it is used.
	_game.save_game()
	_game.save_game()
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string("rubbish")
	f.close()
	await _reopen()
	_check(_game.inventory.count("wood") == 9, "a damaged save falls back to the one before")

	# Start over from the menu.
	await _press(KEY_ESCAPE)
	await _wait(0.3)
	await _shot("y_menu.png")
	for b in _game.settings._pages["main"].get_children():
		if b is Button and b.text == "Start over":
			await _click(b)
			break
	await _wait(0.3)
	await _shot("y_start_over.png")
	var yes: Button = _game.settings._pages["over"].get_child(3)
	_check(yes.is_visible_in_tree() and _game.inventory.count("wood") == 9, "it asks before starting over")
	await _click(yes)
	await _wait(4.0)
	_game = current_scene
	await _shot("y_new_game.png")
	_check(_game.inventory.count("wood") == 0 and _game.builder.structures.is_empty() and _game.hunger > 95.0, "starting over gives a fresh game")
	_check(player_at().distance_to(_game.CAMP_SPAWN) < 0.8, "at the campfire")
	await _press(KEY_ESCAPE)
	_check(_game.settings.is_open(), "and its menu works")
	_game.settings.reset_keys()
	_check(SettingsMenu.key_name("interact") == "F", "keys are still right")


func player_at() -> Vector3:
	return _game.player.position


func _reopen() -> void:
	_game._leaving = true
	_game.free()
	await _wait(0.3)
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	await _wait(1.0)
