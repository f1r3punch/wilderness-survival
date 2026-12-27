extends SceneTree
## Lays models out in a row under the game's light and saves a picture, to check them after changing them:
##   godot --path . -s res://tools/preview.gd -- <picture.png> <turn in degrees> axe iron_axe ...
## With clothes among them, "poses" and "stride" show her wearing those: ... 50 poses 0 leather_jacket leather_boots

func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ids := args.slice(2)
	var worn := {}
	for id in ids:
		if Items.clothes_part(id) != "" and ids[0] in ["poses", "stride"]:
			worn[Items.clothes_part(id)] = id
	await process_frame
	var view := SubViewport.new()
	view.size = Vector2i(230 * ids.size(), 640)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.45, 0.28)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.62, 0.80)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.light_energy = 1.3
	sun.rotation = Vector3(-0.6, -0.8, 0)
	sun.shadow_enabled = true
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.3
	camera.position = Vector3(0, 0.35, 10)
	view.add_child(camera)
	if ids[0] in ["camper", "trader"]:  # seen from all around, and her face
		view.size = Vector2i(1800, 900)
		camera.size = 1.8
		camera.position = Vector3(0.15, 0.87, 10)
		for i in 5:
			var her: Node3D = load("res://models/%s.glb" % ids[0]).instantiate()
			her.rotation.y = [0.0, 0.8, PI / 2, PI, 0.35][i]
			her.position = Vector3(-1.35 + i * 0.62, 0, 0)
			if i == 4:
				her.scale = Vector3.ONE * 4.6
				her.position = Vector3(1.28, -6.3, 0)
			view.add_child(her)
		ids = []
	if not ids.is_empty() and ids[0] == "poses":  # every action at three moments, with the tool it goes with
		var sheet := [["", ""], ["walk", ""], ["run", ""], ["walk", "axe"], ["chop", "axe"], ["mine", "iron_pickaxe"], ["thrust", "iron_spear"], ["throw", "spear"], ["shoot", "bow"],
				["fish", "iron_rod"], ["reel", "rod"], ["pour", "iron_can"], ["pickup", ""], ["gather", ""], ["drink", ""], ["eat", "berries"], ["hurt", ""], ["", "cooked_fish"],
				["jump", ""], ["jump", "axe"], ["land", ""], ["", ""], ["run", "spear"], ["walk", "bow"]]
		sheet = sheet.slice(int(ids[1]), int(ids[1]) + 6)
		view.size = Vector2i(1800, 1000)
		camera.size = 4.6
		camera.position = Vector3(0, 7.7, 10)
		camera.rotation.x = -0.55
		for i in sheet.size():
			for k in 3:
				var her := Camper.new()
				her.position = Vector3(-3.7 + (i % 3) * 2.85 + k * 0.85, 0.35, 1.2 - 3.4 * floorf(i / 3.0))
				her.rotation.y = deg_to_rad(float(args[1]))
				view.add_child(her)
				her.wear(worn)
				var id: String = sheet[i][1]
				her.tool_kind = Items.kind_of(id)
				her.holding_food = Items.food(id) > 0
				if her.tool_kind != "":
					her.hand.add_child(HeldTool.build(id))
				elif id != "":
					her.off_hand.add_child(HeldTool.build_food(id))
				var what: String = sheet[i][0]
				her.fishing = what == "fish"
				her.airborne = what == "jump"
				her.rising = 4.0 - k * 4.0
				for n in 60:
					if Camper.ACTIONS.has(what):
						var keys: Array = Camper.ACTIONS[what]["keys"]
						her._action = what
						her._progress = keys[mini(k, keys.size() - 1)][0] - 0.02
					her._stride = [0.0, 0.8, 1.57][k]
					her._glance_wait = 9.0
					if what == "land" and n == 57 - k * 4:
						her.land(1.0)
					her.animate(0.016, 0.0 if what not in ["walk", "run"] else Player.WALK if what == "walk" else 1.7, what == "run", 0.0)
		ids = []
	if not ids.is_empty() and ids[0] == "outfits":  # each piece with others, front and back
		var kits := [[], ["linen_shirt", "linen_trousers", "linen_shoes"], ["leather_jacket", "leather_trousers", "leather_boots"],
				["linen_backpack"], ["linen_shirt", "linen_trousers", "linen_shoes", "leather_backpack"], ["leather_jacket", "leather_trousers", "leather_boots", "small_backpack"],
				["linen_shirt", "leather_boots", "small_backpack"], ["leather_jacket", "linen_shoes", "linen_backpack"], ["leather_trousers", "leather_backpack"], ["linen_trousers", "leather_boots"]]
		view.size = Vector2i(2000, 1000)
		camera.size = 4.4
		camera.position = Vector3(0, 0.0, 10)
		for i in kits.size() * 2:
			var her := Camper.new()
			her.position = Vector3(-4.0 + (i % 10) * 0.88, 0.1 - 2.1 * (i / 10), 0)
			her.rotation.y = deg_to_rad(float(args[1])) + (PI if i % 2 else 0.0)
			view.add_child(her)
			var on := {}
			for id: String in kits[i / 2]:
				on[Items.clothes_part(id)] = id
			her.wear(on)
			for n in 40:
				her._glance_wait = 9.0
				her.animate(0.016, 0.0, false, 0.0)
		ids = []
	if not ids.is_empty() and ids[0] == "swing":  # a whole action in eight moments: swing chop axe
		view.size = Vector2i(1900, 620)
		camera.size = 2.6
		camera.position = Vector3(0, 1.1, 10)
		Make.part(_stand(view), Make.box(Vector3(12, 0.02, 1.5)), Make.mat(Color(0.5, 0.4, 0.3)), Vector3(0, -0.01, 0))
		for k in 8:
			var her := Camper.new()
			her.position = Vector3(-3.4 + k * 0.97, 0, 0)
			her.rotation.y = deg_to_rad(float(args[1]))
			view.add_child(her)
			her.tool_kind = Items.kind_of(ids[2])
			her.hand.add_child(HeldTool.build(ids[2]))
			for n in 40:
				her._glance_wait = 9.0
				her.animate(0.016, 0.0, false, 0.0)
			her.play(ids[1])
			while her._progress < [0.08, 0.2, 0.28, 0.33, 0.37, 0.48, 0.64, 0.82][k] and her.acting():
				her.animate(0.005, 0.0, false, 0.0)
			print("%.2f  left hand off the handle by %.0f cm" % [her._progress, 100.0 * her.palm.distance_to(her.hand.transform * Vector3(0, her._pose["along"], 0))])
		ids = []
	if not ids.is_empty() and ids[0] == "stride":  # one whole stride from the side: walking, jogging and sprinting
		view.size = Vector2i(1800, 1000)
		camera.size = 6.4
		camera.position = Vector3(0, -0.9, 10)
		for row in 3:
			Make.part(_stand(view), Make.box(Vector3(9, 0.02, 1.5)), Make.mat(Color(0.5, 0.4, 0.3)), Vector3(0, 0.3 - row * 2.3, 0))
			for k in 8:
				var her := Camper.new()
				her.position = Vector3(-3.5 + k, 0.31 - row * 2.3, 0)
				her.rotation.y = deg_to_rad(float(args[1]))
				view.add_child(her)
				her.wear(worn)
				var speed: float = [Player.WALK, 1.0, 1.7][row]
				her._stride = PI / 2 + k * TAU / 8.0 - 90 * 0.016 * TAU / Camper.gait(speed * Camper.PACE)["time"]
				for n in 90:
					her._glance_wait = 9.0
					her.animate(0.016, speed, row == 2, 0.0)
		ids = []
	if not ids.is_empty() and ids[0] == "gear":  # what she carries on her back and hips, standing, walking and running: gear axe bow ...
		view.size = Vector2i(1900, 1000)
		camera.size = 4.3
		camera.position = Vector3(0, 1.0, 10)
		var tools: Array = Array(ids.slice(1)).filter(func(id: String) -> bool: return Items.kind_of(id) != "")
		var on := {}
		for id in ids.slice(1):
			if Items.clothes_part(id) != "":
				on[Items.clothes_part(id)] = id
		for i in 12:
			var her := Camper.new()
			her.position = Vector3(-3.4 + (i % 6) * 1.36, 1.15 if i < 6 else -1.05, 0)
			her.rotation.y = [PI, PI * 0.75, PI / 2, -PI / 2, 0.0, PI * 1.2][i % 6] + deg_to_rad(float(args[1]))
			view.add_child(her)
			her.wear(on)
			her.carry(tools)
			for n in 90 + (i % 6) * 5:
				her._glance_wait = 9.0
				her.animate(0.016, 0.0 if i < 6 else Player.WALK if i % 2 == 0 else 1.7, i % 2 == 1, 0.0)
		ids = []
	if not ids.is_empty() and ids[0] in ["take", "put"]:  # reaching for each tool, seven moments of it: take spear bow iron_axe iron_pickaxe
		var tools: Array = Array(ids.slice(1)).filter(func(id: String) -> bool: return Items.kind_of(id) != "")
		var on := {}
		for id in ids.slice(1):
			if Items.clothes_part(id) != "":
				on[Items.clothes_part(id)] = id
		view.size = Vector2i(1900, 540 * tools.size())
		camera.size = 2.05 * tools.size()
		camera.position = Vector3(0, 0, 10)
		for j in tools.size():
			for i in 7:
				var her := Camper.new()
				her.position = Vector3(-3.0 + i * 1.0, (tools.size() / 2.0 - j) * 2.05 - 1.95, 0)
				her.rotation.y = deg_to_rad(float(args[1]))
				view.add_child(her)
				her.wear(on)
				var id: String = tools[j]
				var put: bool = ids[0] == "put"
				var away := tools.filter(func(t: String) -> bool: return t != id)
				her.carry(away if put else tools)
				if put:
					her.tool_kind = Items.kind_of(id)
					her.hand.add_child(HeldTool.build(id))
				for n in 60:
					her._glance_wait = 9.0
					her.animate(0.016, 0.0, false, 0.0)
				her.handle(id, Gear.place_for(id, tools), put)
				var moved := false
				while her.acting() and her._progress < [0.14, 0.30, 0.44, 0.52, 0.64, 0.78, 0.93][i]:
					her.animate(0.008, 0.0, false, 0.0)
					if her.handled() and not moved:
						moved = true
						if put:
							her.hand.get_child(0).free()
							her.tool_kind = ""
							her.carry(tools)
						else:
							her.tool_kind = Items.kind_of(id)
							her.hand.add_child(HeldTool.build(id))
							her.carry(away)
		ids = []
	if not ids.is_empty() and ids[0] == "trees":
		var all := ["fir1", "fir2", "fir3", "pine1", "oak1", "oak2", "maple1", "birch1", "birch2", "willow1", "snag1"]
		view.size = Vector2i(1800, 1200)
		camera.size = 13.0
		camera.position = Vector3(0, 7.7, 14)
		camera.rotation.x = -0.45
		Make.part(_stand(view), Make.box(Vector3(60, 0.02, 60)), Make.mat(Color(0.36, 0.50, 0.22)), Vector3.ZERO)
		for i in all.size():
			var tree := MeshInstance3D.new()
			tree.mesh = Scenery.tree_mesh(all[i])
			tree.position = Vector3(-7.2 + (i % 4) * 4.7 + (i / 4) * 0.4, 0, -5.5 + (i / 4) * 5.6)
			tree.rotation.y = deg_to_rad(float(args[1]))
			view.add_child(tree)
		ids = []
	for i in ids.size():
		var it := HeldTool.build(ids[i])
		it.position.x = (i - (ids.size() - 1) / 2.0) * 0.83
		it.rotation.y = deg_to_rad(float(args[1]))
		view.add_child(it)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(args[0])
	quit()


## Something to hang shapes on.
func _stand(view: Node) -> Node3D:
	var n := Node3D.new()
	view.add_child(n)
	return n
