extends SceneTree
## Automatic check: plays through gathering, crafting, chopping, mining, fishing,
## cooking and eating, saving screenshots along the way.
## Run with:  godot --path . -s res://tests/smoke_test.gd -- <folder for screenshots>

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
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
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
	_game.craft(Items.CRAFT[0])
	_game.craft(Items.CRAFT[1])
	_check(inv.count("axe") == 1 and inv.count("pickaxe") == 1, "axe and pickaxe can be made")
	await _press(KEY_TAB)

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
		await _wait(0.4)
	_check(not tree.alive and inv.count("wood") == 4, "axe fells the tree for wood")
	await _hold("pickaxe")
	await _go(rock.position + Vector3(0.0, 0.3, rock.reach - 0.2))
	var before: int = inv.count("stone")
	for i in 3:
		await _press(KEY_F)
		await _wait(0.4)
	_check(not rock.alive and inv.count("stone") == before + 4, "pickaxe breaks the boulder for stone")

	# Gather the rest of the sticks needed for the pole and spear.
	inv.add("stick", 8)
	inv.add("stone", 2)
	_game.craft(Items.CRAFT[2])
	_game.craft(Items.CRAFT[3])
	_check(inv.count("spear") == 1 and inv.count("rod") == 1, "spear and fishing pole can be made")

	await _hold("rod")
	await _go(Vector3(Terrain.POND.x + Terrain.POND_RADIUS + 0.3, 0.3, Terrain.POND.y + 1.0))
	await _wait(1.0)
	await _press(KEY_F)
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
	await _press(KEY_TAB)

	await _hold("spear")
	await _wait(0.6)
	await _shot("6_spear.png")
	print("FPS ", Engine.get_frames_per_second())
	print("RESULT: ", "OK" if _failures == 0 else "%d failures" % _failures)
	quit(_failures)
