extends SceneTree
## Tries out lighter kinds of grass beside the game's own, in a throwaway world. The game itself isn't changed.
## To walk about and switch between them:  godot --path . -s res://tools/grass_samples/grass_samples.gd
## To photograph and time them all:        ... -s res://tools/grass_samples/grass_samples.gd -- <folder>

const Switcher := preload("res://tools/grass_samples/switcher.gd")

var _game: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else ""
	# Never touch the player's own worlds or settings.
	SettingsMenu.path = "user://grass_samples_settings.cfg"
	SaveGame.path = "user://grass_samples_save.dat"
	DirAccess.remove_absolute(SettingsMenu.path)
	SaveGame.erase()
	_game = load("res://main.tscn").instantiate()
	_game.land = 2000000777  # a big new land, as every new game has
	_game.weather.held = true
	root.add_child(_game)
	await create_timer(1.0).timeout
	_game.day.stopped = true
	_game.day.set_time(0.4)
	var switcher := Switcher.new()
	switcher.grass = _game.grass
	_game.add_child(switcher)
	if folder == "":
		switcher.show_panel()
		switcher.pick(1)
	else:
		await _photograph(switcher, folder)
		SaveGame.erase()
		quit()


func _photograph(switcher: Node, folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	Engine.max_fps = 0
	_game.hud.visible = false
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var home: Vector3 = _game.player.position
	var places := {"camp": home, "forest": home + Vector3(16, 0, 14)}
	for place: String in places:
		var at: Vector3 = places[place]
		_game.player.position = _game.hunting.ground(at.x, at.z) + Vector3(0, 0.2, 0)
		await create_timer(2.0).timeout
		# Once round without timing, so the first one timed isn't slowed by things loading.
		for style in [4, 0, 1, 2, 3]:
			switcher.pick(style)
			for i in 30:
				await process_frame
		var times := {}
		var frames := {}
		for turn in 3:  # in turns, so a slow moment of the computer is shared out
			for style in 5:
				switcher.pick(style)
				for i in 30:
					await process_frame
				for i in 60:
					await process_frame
					times[style] = times.get(style, 0.0) + RenderingServer.viewport_get_measured_render_time_gpu(view)
					frames[style] = frames.get(style, 0.0) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
				if turn == 0:
					await RenderingServer.frame_post_draw
					var picture := root.get_texture().get_image()
					picture.save_png(folder.path_join("%s_%d.png" % [place, style]))
					_game._zoom = 0.55
					await create_timer(1.2).timeout
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().get_region(Rect2i(480, 270, 960, 600)).save_png(folder.path_join("%s_close_%d.png" % [place, style]))
					_game._zoom = 1.0
					await create_timer(1.2).timeout
		for style in 5:
			switcher.pick(style)
			await process_frame
			await process_frame
			var corners := RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			print("TIME %s | %s | graphics %.2f ms | triangles %d" % [place, Switcher.NAMES[style], times[style] / 180.0, corners])
