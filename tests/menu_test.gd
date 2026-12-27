extends SceneTree
## The main menu: worlds, seasons, difficulty, starting, coming back.
##   godot --path . -s res://tests/menu_test.gd -- <folder for pictures>
## Keeps its own saved games in that folder, so the player's are never touched.

var _folder := "."
var _failures := 0


func _initialize() -> void:
	_run()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _check(ok: bool, text: String) -> void:
	print("PASS  " if ok else "FAIL  ", text)
	_failures += 0 if ok else 1


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(name_))


func _press(b: Button) -> void:
	var at := b.get_global_transform_with_canvas() * (b.size / 2.0)
	at = root.get_final_transform() * at
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		root.push_input(e, true)
		await _wait(0.06)


func _find(text: String, under: Node = null) -> Button:
	for b: Button in (under if under else current_scene).find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(text):
			return b
	_check(false, "there's a button " + text)
	return Button.new()


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	SaveGame.folder = _folder
	SettingsMenu.path = _folder.path_join("menu_settings.cfg")
	DirAccess.remove_absolute(SettingsMenu.path)
	for n in [1, 2, 3]:
		SaveGame.pick(n)
		SaveGame.erase()
	var menu: Node = load("res://menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await _wait(3.0)
	await _shot("m1_first.png")
	_check(not SaveGame.used(1) and menu.stage.hud._root.get_children().all(func(c): return not c.visible), "the camp is only scenery: no bars, nothing saved")
	await _press(_find("Sound"))
	await _wait(0.3)
	await _shot("m2_sound.png")
	_check(menu.stage.settings.is_open(), "the sound page opens")
	await _press(_find("Back"))
	_check(not menu.stage.settings.is_open() and menu._page == "first", "and Back returns to the menu")
	await _press(_find("Play"))
	await _wait(0.2)
	await _shot("m3_worlds.png")
	await _press(_find("World 2"))
	_check(menu._page == "new", "an empty world asks for a season and a difficulty")
	for each in ["Autumn", "Winter"]:
		await _press(_find(each))
		await _wait(2.5)
		await _shot("m4_%s.png" % each.to_lower())
	_check(menu.stage.weather.winter() and menu.stage.weather.snow > 0.9, "picking winter snows on the camp behind")
	await _press(_find("Hard"))
	await _press(_find("Start"))
	await _wait(3.0)
	var game: Node = current_scene
	var land := Land.number
	_check(land != 0 and game.hunting.gators.size() == 3, "a new game gets a land of its own, with alligators")
	_check(game.get("stage") == false and game.weather.season() == "Winter" and Tuning.level == "hard" and is_equal_approx(Tuning.times("bites"), 1.4), "the game starts in winter, and hard")
	_check(game.inventory.room() == 8 and game.inventory.outfit().is_empty(), "with nothing on but underwear, and no backpack")
	await _shot("m5_game.png")
	game.inventory.add("axe", 1)
	game.settings.open()
	await _wait(0.3)
	await _shot("m6_game_menu.png")
	await _press(_find("Main menu"))
	await _wait(3.2)
	menu = current_scene
	_check(menu is MainMenu and SaveGame.used(2) and not SaveGame.used(1), "back to the main menu, saved in world 2")
	_check(SaveGame.tell(2) == "Winter, day 1, Hard", "which it describes (%s)" % SaveGame.tell(2))
	await _shot("m7_continue.png")
	Tuning.level = "normal"
	await _press(_find("Continue"))
	await _wait(3.0)
	game = current_scene
	_check(game.inventory.count("axe") == 1 and Tuning.level == "hard" and game.weather.season() == "Winter", "Continue carries on where it was")
	_check(Land.number == land, "in the same land")
	game.to_menu()
	await _wait(3.2)
	menu = current_scene
	await _press(_find("Worlds"))
	await _press(_find("World 1"))
	await _press(_find("Easy"))
	await _press(_find("Start"))
	await _wait(3.0)
	game = current_scene
	_check(game.weather.season() == "Spring" and Tuning.level == "easy" and game.inventory.count("axe") == 0, "world 1 is a separate game")
	_check(Land.number != land and Land.number != 0, "with another land")
	game.to_menu()
	await _wait(3.2)
	menu = current_scene
	await _press(_find("Worlds"))
	await _wait(0.2)
	await _shot("m8_worlds.png")
	await _press(_find("Start over"))
	_check(menu._page == "sure" and SaveGame.used(1), "starting over asks first")
	await _press(_find("Yes"))
	await _press(_find("Back"))
	_check(SaveGame.used(1) and SaveGame.used(2), "and nothing is thrown away until Start is pressed")
	for n in [1, 2, 3]:
		SaveGame.pick(n)
		SaveGame.erase()
	print("RESULT: ", "OK" if _failures == 0 else "%d failures" % _failures)
	quit(_failures)
