extends SceneTree
## Automatic check: starts the game, walks, picks berries and saves screenshots.
## Run with:  godot --path . -s res://tests/smoke_test.gd -- <folder for screenshots>

var _failures := 0


func _initialize() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(folder: String, file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(file))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args.size() > 0 else "user://"
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _wait(3.0)
	await _shot(folder, "1_start.png")

	var player: CharacterBody3D = game.player
	var start := player.position
	Input.action_press("move_right")
	await _wait(0.8)
	Input.action_release("move_right")
	_check(player.position.distance_to(start) > 1.5, "walking moves the camper")
	_check(absf(player.position.y) < 0.5, "camper stays on the ground")

	var bush = game.bushes[0]
	player.position = bush.position + Vector3(0.2, 0.1, 1.1)
	await _wait(1.0)
	Input.parse_input_event(_key(KEY_E, true))
	await _wait(0.2)
	Input.parse_input_event(_key(KEY_E, false))
	_check(game.berries == 3, "pressing E picks 3 berries")
	_check(not bush.ripe, "picked bush is bare")
	await _shot(folder, "2_picked.png")

	player.position = Vector3(-3.2, 0.3, 1.5)
	await _wait(1.5)
	await _shot(folder, "3_pond.png")
	print("FPS ", Engine.get_frames_per_second())

	print("RESULT: ", "OK" if _failures == 0 else "%d failures" % _failures)
	quit(_failures)


func _key(code: Key, down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	return e
