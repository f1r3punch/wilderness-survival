extends SceneTree
## Automatic check: plays through gathering, crafting, chopping, mining, fishing,
## cooking and eating, saving screenshots along the way.
## Run with:  godot --path . -s res://tests/smoke_test.gd -- <folder for screenshots> [gather|camp|world|moves|sound|survive|discard|wild|bear|house|save|farm|trader|birds|wolves|iron|night|torch|heal|cotton|clothes|weather]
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
			for i in 3:  # something else close by may be picked up first
				await _press(KEY_F)
				await _wait(0.1)
				if not is_instance_valid(drop) or drop.is_queued_for_deletion():
					break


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


func _wheel(at: Vector2, down: bool) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		e.position = at
		e.pressed = pressed
		root.push_input(e, true)
	await _wait(0.6)


## The map uncovers all the way to the far side, the wheel only zooms when nothing is open, and berries quench a little.
func _small_fixes(inv) -> void:
	var map: WorldMap = _game.map
	_check(map._wide * WorldMap.FOG >= WorldMap.SPAN * 2.0 - WorldMap.FOG, "the fog covers the whole land (%d squares for %.0f m)" % [map._wide, WorldMap.SPAN * 2.0])
	var bad := 0
	for x: float in [-105.0, -60.0, 60.0, 80.0, 105.0]:
		for z: float in [-105.0, 0.0, 70.0, 105.0]:
			_game.player.position = Vector3(x, 0, z)  # only looking: nothing else gets to run
			map._look_around()
			var square := Vector2i(map._square(x), map._square(z))
			if not map.seen(x, z) or map._fog_image.get_pixelv(square).a > 0.0 or absf((square.x + 0.5) * WorldMap.FOG - WorldMap.SPAN - x) > WorldMap.FOG:
				bad += 1
	_check(bad == 0, "every corner of it gets uncovered")
	_game.player.position = Vector3(1.0, 0.2, 2.0)
	await _wait(0.4)
	_game.hud.toggle_map()
	await _wait(0.3)
	await _shot("small_map.png")
	_game.hud.close_menus()
	# A map saved before this was put right: 60 squares a side.
	map.explored.fill(0)
	var old := PackedByteArray()
	old.resize(3600)
	old[50 * 60 + 40] = 1
	map.remember(old)
	_check(map.seen(40.5 * 3.0 - WorldMap.SPAN, 50.5 * 3.0 - WorldMap.SPAN) and not map.seen(90.0, 90.0), "an older map keeps what it had uncovered, in the right place")

	var zoom: float = _game._zoom
	_game.hud.toggle_crafting()
	await _wait(0.4)
	var book: Book = _game.hud.open_book()
	var over := book.get_global_rect().get_center() + Vector2(120, 0)
	await _wheel(over, true)
	_check(book.spread == 1 and _game._zoom == zoom, "the wheel turns the page and leaves the view alone")
	await _wheel(Vector2(12, root.get_visible_rect().size.y / 2.0), true)
	_check(_game._zoom == zoom, "nor does it zoom beside the open book")
	_game.hud.close_menus()
	await _wait(0.3)
	await _wheel(Vector2(root.get_visible_rect().size) / 2.0, true)
	_check(_game._zoom > zoom, "with nothing open it still zooms")
	_game._zoom = zoom

	inv.add("berries", 2)
	_game.hunger = 50.0
	_game.thirst = 50.0
	_game.eat("berries")
	_check(_game.thirst > 52.0 and _game.thirst < 57.0, "berries quench a little thirst (%.1f)" % _game.thirst)
	inv.remove("berries", inv.count("berries"))
	inv.add("herb", 2)
	var bandage: Dictionary = Items.CRAFT.filter(func(r): return r["makes"] == "bandage")[0]
	_check(not inv.can_make(bandage), "two herbs are not enough for a bandage")
	inv.add("herb", 1)
	inv.make(bandage)
	_check(inv.count("bandage") == 1 and inv.count("herb") == 0, "three make one")


## The big button on the iPad, or F: whichever is being tested.
func _use() -> void:
	if _game.touch:
		await _tap("action")
	else:
		await _press(KEY_F)
	await _wait(0.35)


func _stand_by(s, far := 1.35) -> void:
	await _go(s.position + s.basis.z * far + Vector3(0, 0.2, 0))
	_game.player.face(s.position)
	await _wait(0.4)
	for p in _game.scenery.pickups:  # loose sticks beside it would come first
		if p.ready_to_take and not p.once and p.position.distance_to(_game.player.position) < 3.0:
			p.take()
	await _wait(0.2)


func _word() -> String:
	return _game.touch._plan()[0] if _game.touch else ""


## The stove and its dishes, food that spoils, the larder, the compost bin and fertilizer.
func _kitchen(inv) -> void:
	var hud = _game.hud
	var touch: bool = _game.touch != null
	_game._zoom = 0.6
	_game.hunting.truce = true
	_empty(inv)
	_check(Items.COOK.all(func(r): return r["needs"].size() == 1 and Items.food(r["makes"]) <= 45 and Items.energy(r["makes"]) < 10), "the campfire only cooks simple things")
	_check(Items.STOVE.filter(func(r): return r["needs"].size() >= 3).size() >= 5 and Items.STOVE.all(func(r): return r["makes"] == "herb_tea" or Items.food(r["makes"]) >= 50), "the stove cooks at least five big dishes")
	var spot := _open_ground(4.0)
	_check(await _build("stove", spot), "a stove is put down")
	var stove = _game.builder.structures[-1]
	var works = stove.find_children("*", "StoveWorks", true, false)
	_check(works.size() == 1, "with its moving parts")
	works = stove.get_children().filter(func(n): return n is StoveWorks)[0]
	await _stand_by(stove)
	_check(_game._action == "stove", "standing at the stove (%s)" % _game._action)
	if touch:
		_check(_word() == "Cook", "the big button says Cook")
	inv.add("wood", 6)
	for need in [["meat", 2], ["carrot", 6], ["potato", 4], ["fish", 2], ["venison", 1], ["berries", 9], ["turkey", 1], ["pumpkin", 3], ["steak", 1], ["dried_herb", 3]]:
		inv.add(need[0], need[1])
	hud.select(7)
	Tuning.values["cook_time"] = 2.0
	await _use()
	_check(hud.station_open() == "stove", "its menu opens")
	await _click_recipe("pot_pie")
	_check(stove.pot.is_empty() and inv.count("meat") == 2, "a cold stove cooks nothing")
	await _shot("k1_menu.png")
	for i in 3:
		await _click(hud.stations["stove"].fuel_button())
	_check(stove.lit() and inv.count("wood") == 3, "wood goes in")
	await _click_recipe("pot_pie")
	_check(stove.pot.waiting.size() == 1 and inv.count("meat") == 1 and inv.count("carrot") == 5, "a pie goes in the oven")
	await _wait(0.45)
	_check(works._swing > 0.4, "the oven door opens for it (%.2f)" % works._swing)
	hud.close_menus()
	await _go(stove.position + stove.basis.z * 2.6 + stove.basis.x * 1.4)
	_game.player.face(stove.position)
	await _shot("k2_door_open.png")
	await _wait(0.9)
	await _shot("k3_cooking.png")
	_check(works._flame.emitting and works._smoke.emitting and works._heat > 0.3, "fire, smoke and glow")
	await _wait(1.2)
	_check(stove.pot.ready.get("pot_pie", 0) == 1, "the pie is done and waits")
	await _wait(0.7)
	_check(works._swing > 0.7, "with the door open")
	await _shot("k4_ready.png")
	await _stand_by(stove)
	if touch:
		_check(_word() == "Take", "the big button says Take")
	await _use()
	_check(inv.count("pot_pie") == 1, "F takes it out")
	await _wait(0.5)
	await _use()
	for dish in ["fish_bake", "berry_venison", "turkey_roast", "stuffed_pumpkin", "herb_tea", "stew", "roast_pumpkin"]:
		await _click_recipe(dish)
	Tuning.values["cook_time"] = 0.5
	await _wait(0.3)
	await _shot("k5_menu_full.png")
	await _wait(4.5)
	var missing: Array = ["fish_bake", "berry_venison", "turkey_roast", "stuffed_pumpkin", "herb_tea", "stew", "roast_pumpkin"].filter(func(d): return inv.count(d) != 1)
	_check(missing.is_empty(), "every dish can be cooked %s" % [missing])
	hud.close_menus()
	await _wait(0.3)
	if not touch:
		await _press(KEY_TAB)
		await _wait(0.4)
		await _shot("k6_bag.png")
		await _press(KEY_TAB)
	_game.hunger = 10.0
	_game.energy = 50.0
	_game.eat("pot_pie")
	_check(_game.hunger > 80.0 and absf(_game.energy - 68.0) < 1.0, "a pie fills you up and gives some energy (%.0f, %.0f)" % [_game.hunger, _game.energy])
	inv.add("cooked_meat", 1)
	_game.hunger = 10.0
	_game.energy = 50.0
	_game.eat("cooked_meat")
	_check(_game.hunger < 45.0 and _game.energy < 56.0, "far more than roast rabbit does (%.0f, %.0f)" % [_game.hunger, _game.energy])
	_game.thirst = 40.0
	_game.warmth = 40.0
	_game.energy = 40.0
	_game._busy = 0.0
	_game.consume("herb_tea")
	await _wait(0.5)
	await _shot("k7_tea.png")
	await _wait(0.8)
	_check(_game.thirst > 65.0 and _game.energy > 53.0 and _game.warmth > 60.0 and inv.count("herb_tea") == 0, "herb tea quenches, wakes and warms (%.0f, %.0f, %.0f)" % [_game.thirst, _game.energy, _game.warmth])

	# Spoiling. The clock is moved by hand, and nothing moves by itself.
	_empty(inv)
	inv.add("meat", 2)
	inv.add("carrot", 2)
	inv.add("stew", 1)
	inv.add("stick", 3)
	var day_: float = Tuning.num("day_length")
	_game._grow_old(day_)
	var old := func(id: String) -> float: return inv.slots[inv.slots.find_custom(func(s): return s.get("id", "") == id)].get("age", 0.0)
	_check(absf(old.call("meat") - 0.5) < 0.01 and absf(old.call("carrot") - 0.25) < 0.01 and absf(old.call("stew") - 0.2) < 0.01, "after a day meat is half gone, vegetables a quarter, cooked food a fifth")
	inv.add("meat", 2)
	_check(absf(old.call("meat") - 0.25) < 0.01 and inv.count("meat") == 4, "fresh meat on top of old makes something between")
	await _wait(0.2)
	var bar = hud._slots.filter(func(s): return s.item == "meat" and s.index < 32)[0]
	_check(bar.fresh > 0.7 and bar.fresh < 0.8 and "good for" in bar.tooltip_text, "its place shows how fresh it is: %s" % bar.tooltip_text.replace("\n", " / "))
	_check(await _build("larder", _open_ground(2.5)), "a larder is put down")
	var larder = _game.builder.structures[-1]
	await _stand_by(larder)
	_check(_game._action == "larder" and (not touch or _word() == "Open"), "standing at the larder (%s, %s)" % [_game._action, _word()])
	hud.select(7)
	await _use()
	_check(hud.chest_open() and hud._chest_title.text == "Larder", "it opens")
	hud.send_across(inv.slots.find_custom(func(s): return s.get("id", "") == "stick"))
	_check(inv.count("stick") == 3, "it takes no sticks")
	hud.send_across(inv.slots.find_custom(func(s): return s.get("id", "") == "carrot"))
	_check(inv.count("carrot") == 0 and larder.items.any(func(s): return s.get("id", "") == "carrot"), "but it takes carrots")
	await _shot("k8_larder.png")
	hud.close_menus()
	inv.add("carrot", 1)
	_game._grow_old(day_)
	var kept: float = larder.items.filter(func(s): return s.get("id", "") == "carrot")[0]["age"]
	_check(absf(kept - 0.25 - 0.25 / 3.0) < 0.01, "food ages three times slower in there (%.2f)" % kept)
	_game._grow_old(day_)
	_check(inv.count("meat") == 0 and inv.count("spoiled_food") == 4 and "bad" in hud._toast.text, "the meat has gone bad: %s" % hud._toast.text)
	_check(inv.count("stew") == 1, "the stew is still good")

	# Compost.
	_check(await _build("compost_bin", _open_ground(2.5)), "a compost bin is put down")
	var bin = _game.builder.structures[-1]
	var rot = bin.get_children().filter(func(n): return n is CompostWorks)[0]
	await _stand_by(bin)
	_check(_game._action == "compost_bin" and (not touch or _word() == "Open"), "standing at the compost_bin (%s, %s)" % [_game._action, _word()])
	_check(rot.smell == 0.0 and not rot.heap.visible, "an empty bin doesn't smell")
	Tuning.values["compost_time"] = 100.0
	await _use()
	_check(hud._slots.filter(func(s): return s.index >= 100 and s.visible).size() <= 16, "it has fewer places")
	hud.send_across(inv.slots.find_custom(func(s): return s.get("id", "") == "stick"))
	hud.send_across(inv.slots.find_custom(func(s): return s.get("id", "") == "spoiled_food"))
	hud.send_across(inv.slots.find_custom(func(s): return s.get("id", "") == "stew"))
	_check(inv.count("stick") == 3 and inv.count("spoiled_food") == 0 and inv.count("stew") == 0, "spoiled and good food go in, sticks don't")
	await _shot("k9_bin_menu.png")
	hud.close_menus()
	await _wait(2.0)
	_check(rot.smell > 0.9 and rot.heap.visible, "now it smells")
	await _shot("k10_smell.png")
	_check("Empty" in _game.builder.stuck(bin), "it can't be packed up full: %s" % _game.builder.stuck(bin))
	bin.rot(250.0)
	var held := func(id: String) -> int: return bin.items.reduce(func(sum, s): return sum + (s["count"] if s.get("id", "") == id else 0), 0)
	_check(held.call("compost") == 1 and held.call("spoiled_food") + held.call("stew") == 3, "two foods rot into one compost")
	_game.save_game()
	var saved: Array = SaveGame._read(SaveGame.path)["built"].filter(func(s): return s[0] == "compost_bin")
	_check(saved.size() == 1 and saved[0][3]["turning"] > 0.3, "how far it has got is saved")
	await _reopen()
	_game.hunting.truce = true
	inv = _game.inventory
	hud = _game.hud
	_game._zoom = 0.6
	bin = _game.builder.structures.filter(func(s): return s.kind == "compost_bin")[0]
	larder = _game.builder.structures.filter(func(s): return s.kind == "larder")[0]
	stove = _game.builder.structures.filter(func(s): return s.kind == "stove")[0]
	_check(bin.items.any(func(s): return s.get("id", "") == "compost") and bin.turning > 0.3 and larder.items.any(func(s): return s.get("age", 0.0) > 0.4) and stove.fuel > 0.0, "all of it is still there after loading")

	# Fertilizer.
	inv.add("compost", 2)
	Tuning.values["crop_grow"] = 100.0
	var cell := _garden(3)
	var fed = _game.farm.add_plot(cell)
	var plain = _game.farm.add_plot(cell + Vector2i(1, 0))
	for plot in [fed, plain]:
		plot.sow("carrot")
		plot.water()
	await _go(fed.position + Vector3(0, 0.2, 1.0))
	_game.player.face(fed.position)
	hud.select(7)
	await _wait(0.4)
	_check(_game._action == "plot" and _game._job(_game._target) == "feed", "compost can be spread (%s)" % _game._action)
	if touch:
		_check(_word() == "Feed", "the big button says Feed")
	fed = _game._target
	plain = _game.farm.plots.values().filter(func(p): return p != fed)[0]
	await _use()
	_check(fed.fed and inv.count("compost") == 1, "one compost feeds one plant")
	for plot in [fed, plain]:
		plot.growth = 0.2
		plot.water()
	await _wait(3.0)
	_check((fed.growth - 0.2) > (plain.growth - 0.2) * 1.8, "it grows about twice as fast (%.3f and %.3f)" % [fed.growth - 0.2, plain.growth - 0.2])
	await _shot("k11_fertilized.png")
	_check(_game.farm.save().any(func(s): return s[5]), "and that is saved")
	fed.clear()
	_check(not fed.fed, "it's used up once picked")


## Every workshop station opens as a book, like the crafting table.
func _stations(inv) -> void:
	var hud = _game.hud
	_game.hunting.truce = true
	_game.weather.held = true
	_game.weather.falling = ""
	Tuning.values["cook_time"] = 30.0
	var spot := _open_ground(4.0)
	var verbs := {"furnace": 1, "loom": 1, "tanning_rack": 1, "cauldron": 1, "stove": 8, "drying_rack": 5, "bench": 0}
	for kind: String in Structure.STATIONS:
		for s in _game.builder.structures.duplicate():
			_game.builder.structures.erase(s)
			s.queue_free()
		_empty(inv)
		inv.slots[inv.BACK] = {"id": "leather_backpack", "count": 1}
		_game.builder._add(kind, spot, 0.0)
		var made = _game.builder.structures[-1]
		await _stand_by(made)
		for id in ["iron_ore", "wood", "cotton", "hide", "herb", "berries", "dried_herb", "carrot", "potato", "meat", "fish", "iron", "stick", "stone"]:
			inv.add(id, 12)
		inv.add("iron_axe", 1, 60)
		inv.add("spear", 1, 20)
		inv.add("ice_skates", 1, 5)
		inv.add("iron_pickaxe", 1, 30)
		await _use()
		var book: Book = hud.stations[kind]
		_check(hud.station_open() == kind and hud.open_book() == book and book is Book, "the %s opens as a book" % kind)
		if kind == "worktable":
			hud.close_menus()
			continue
		await _wait(0.3)
		if made.burns():
			await _click(book.fuel_button())
			_check(made.lit(), "wood goes on from its page")
			await _wait(0.1)
			_check(book._fuel_words != "" and book._fuel > 5.0, "and the page shows the fire")
		if kind == "bench":
			_check(book.cards.size() == 4 and book._spreads.size() == 2, "four worn things on two pairs of pages (%d, %d)" % [book.cards.size(), book._spreads.size()])
			await _shot("w_bench_0.png")
			var card: Dictionary = book.cards.filter(func(c): return c["recipe"]["makes"] == "iron_axe")[0]
			await _click(card["button"])
			await _wait(0.2)
			_check(book.cards.size() == 3 and book._spreads.size() == 1 and int(inv.slots[inv.best_of("axe")].get("wear", 0)) == 0, "a mended one leaves the book")
			await _shot("w_bench_1.png")
			hud.close_menus()
			_empty(inv)
			await _use()
			await _wait(0.3)
			await _shot("w_bench_2.png")
			_check(book.cards.is_empty(), "with nothing worn it says so")
			hud.close_menus()
			continue
		_check(book.cards.size() == verbs[kind], "with a card for everything it makes (%d)" % book.cards.size())
		var first: Dictionary = book.cards[0]
		await _click(first["button"])
		_check(made.pot.waiting.size() == 1, "a press on the card puts one on %s" % [made.pot.waiting])
		await _click(first["all"])
		var full: int = made.pot.waiting.size()
		_check(full > 2 or (kind == "drying_rack" and full == 10), "and All as many as there are things for (%d)" % full)
		if book.tabs.size() > 1:
			await _click(book.tabs.values()[1])
			await _wait(0.6)
			_check(book.spread == 1, "a bookmark turns the page")
			if made.burns():
				_check(book.fuel_button().is_visible_in_tree(), "the fire is on this page too")
		for i in book._spreads.size():
			book.go(i)
			book._settle()
			await _wait(0.15)
			await _shot("w_%s_%d.png" % [kind, i])
		book.go(0)
		hud.close_menus()


## Splits a stack: Shift and a click, or a finger held on it.
func _ask_split(slot) -> void:
	if _game.touch:
		var at: Vector2 = slot.get_global_rect().get_center()
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = at
			e.pressed = down
			root.push_input(e, true)
			await _wait(0.7 if down else 0.12)
		return
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_SHIFT
		e.keycode = KEY_SHIFT
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.1)
		if down:
			await _click(slot)


func _splitting(inv) -> void:
	var hud = _game.hud
	_game.hunting.truce = true
	_empty(inv)
	inv.slots[inv.BACK] = {"id": "small_backpack", "count": 1}
	inv.slots[8] = {"id": "meat", "count": 9, "age": 0.25}
	inv.slots[9] = {"id": "axe", "count": 1, "wear": 3}
	inv.slots[0] = {"id": "wood", "count": 20}
	inv.changed.emit()
	var slot := func(i: int): return hud._slots.filter(func(s): return s.index == i)[0]
	var button := func(text: String): return hud._split.find_children("*", "Button", true, false).filter(func(b): return b.text == text)[0]
	hud.toggle_bag()
	await _wait(0.4)
	await _ask_split(slot.call(8))
	_check(hud.split_open() and int(hud._split_slider.value) == 4 and inv.count("meat") == 9 and _game.hunger > 0.0, "a box opens, set to half (%s)" % hud._split_words.text)
	await _shot("s1_split.png")
	await _click(button.call("-"))
	_check(int(hud._split_slider.value) == 3 and hud._split_words.text == "Take 3, leave 6", "minus takes one less: %s" % hud._split_words.text)
	await _click(button.call("Split"))
	_check(not hud.split_open() and inv.slots[8]["count"] == 6 and inv.slots[10].get("count", 0) == 3 and inv.count("meat") == 9, "six stay and three are beside them")
	_check(absf(inv.slots[10].get("age", 0.0) - 0.25) < 0.02, "just as fresh")
	await _ask_split(slot.call(9))
	_check(not hud.split_open(), "one axe can't be split")
	await _ask_split(slot.call(0))
	_check(hud.split_open(), "a stack in the hotbar can")
	await _click(button.call("Cancel"))
	_check(not hud.split_open() and inv.count("wood") == 20 and inv.slots[0]["count"] == 20, "cancel changes nothing")
	if not _game.touch:
		await _ask_split(slot.call(0))
		await _press(KEY_ESCAPE)
		_check(not hud.split_open() and hud.bag_open(), "Esc closes only the box")
	hud._move(10, 8)
	_check(inv.slots[8]["count"] == 9 and inv.slots[10].is_empty(), "dragging one onto the other joins them again")
	for i in range(1, inv.room()):
		if inv.slots[i].is_empty():
			inv.slots[i] = {"id": "stone", "count": 1}
	inv.changed.emit()
	await _ask_split(slot.call(0))
	_check(not hud.split_open() and "empty place" in hud._toast.text, "with no room it says so")
	hud.close_menus()
	# In storage.
	_empty(inv)
	for kind in ["chest", "larder", "compost_bin"]:
		for s in _game.builder.structures.duplicate():
			_game.builder.pack_up(s)
		await _wait(0.2)
		_empty(inv)
		_game.builder._add(kind, _open_ground(4.0), 0.0)
		await _wait(0.2)
		var store = _game.builder.structures[-1]
		_empty(inv)
		store.items[0] = {"id": "carrot", "count": 11}
		await _stand_by(store)
		await _use()
		await _wait(0.3)
		await _ask_split(slot.call(100))
		_check(hud.split_open(), "the box opens in a %s" % kind)
		if kind == "chest":
			await _shot("s2_chest.png")
		if hud.split_open():
			await _click(button.call("Split"))
		var counts: Array = store.items.map(func(s): return int(s.get("count", 0))).filter(func(n): return n > 0)
		_check(counts.size() >= 2 and counts[0] == 6 and counts[1] == 5 and inv.count("carrot") == 0, "and it stays in the %s: %s" % [kind, counts])
		if kind == "chest":
			await _click(slot.call(101))
			_check(inv.count("carrot") == 5 and store.items[0]["count"] == 6, "a tap still moves one stack across")
		hud.close_menus()
		for i in store.items.size():
			store.items[i] = {}


## The drying rack: herbs and meat, over two days, and the robin.
func _drying(inv) -> void:
	var hud = _game.hud
	_game.hunting.truce = true
	_game.weather.held = true
	_game.weather.falling = ""
	_game._zoom = 0.55
	_empty(inv)
	inv.add("stick", 8)
	inv.add("wood", 2)
	inv.add("cotton", 1)
	var recipe: Dictionary = Items.CRAFT.filter(func(r): return r["makes"] == "drying_rack")[0]
	_check(inv.make(recipe) and inv.count("drying_rack") == 1 and inv.count("cotton") == 0, "a rack can be made, with cotton instead of fur")
	_check(await _build("drying_rack", _open_ground(4.0)), "and put down")
	var rack = _game.builder.structures[-1]
	var works = rack.works
	_empty(inv)
	inv.add("herb", 6)
	inv.add("meat", 2)
	inv.add("venison", 1)
	inv.add("steak", 1)
	await _stand_by(rack)
	_check(_game._action == "drying_rack", "standing at it (%s)" % _game._action)
	if _game.touch:
		_check(_word() == "Dry", "the big button says Dry")
	await _use()
	_check(hud.station_open() == "drying_rack", "its panel opens")
	await _shot("d1_menu.png")
	for entry in hud._recipe_buttons:
		if entry["recipe"] in Items.HANG:
			entry["book"].go(entry["spread"])
			entry["book"]._settle()
			await _wait(0.1)
			await _click(entry["all"])
	_check(rack.pot.waiting.size() == 10 and inv.count("herb") + inv.count("meat") + inv.count("venison") + inv.count("steak") == 0, "everything is hung up: %s" % [rack.pot.waiting])
	await _wait(0.3)
	_check(works.pegs.all(func(p): return not p.is_empty()), "and hangs there")
	await _shot("d2_full.png")
	hud.close_menus()
	await _go(rack.position + rack.basis.z * 2.6 + rack.basis.x * 0.6)
	_game.player.face(rack.position)
	await _wait(0.6)
	await _shot("d3_hung.png")
	var day: float = Tuning.num("day_length")
	_game._grow_old(day)
	_check(absf(rack.pot.part(0) - 0.5) < 0.05 and absf(rack.pot.part(9) - 0.5) < 0.05 and rack.pot.ready.is_empty(), "after a day all are half dry (%.2f, %.2f)" % [rack.pot.part(0), rack.pot.part(9)])
	await _wait(0.4)
	await _shot("d4_half.png")
	# The robin.
	var close := Camera3D.new()
	close.fov = 30.0
	_game.add_child(close)
	close.look_at_from_position(rack.global_transform * Vector3(0.9, 2.1, 4.2), rack.global_transform * Vector3(0, 1.15, 0))
	close.current = true
	works.robin.visible = false
	works._start(works.Bird.AWAY)
	works._wait = 0.0
	await _wait(1.0)
	_check(works.bird == works.Bird.COMING, "a robin comes flying")
	await _wait(0.35)
	await _shot("d5_robin_flies.png")
	await _wait(1.4)
	_check(works.bird == works.Bird.SITTING and absf(works.robin.position.y - works.PERCH) < 0.12, "and sits on the rack")
	close.fov = 13.0
	close.look_at_from_position(rack.global_transform * Vector3(0.9, 2.1, 4.2), works.robin.global_position + Vector3(0, 0.02, 0))
	works._wait = 9.0
	works.robin.rotation.y = 0.5
	await _wait(0.5)
	await _shot("d6_robin.png")
	works._wait = 9.0
	works._peck = 1.0
	await _wait(0.3)
	await _shot("d7_robin_pecks.png")
	var seen := 0
	for i in 24:
		await _wait(0.25)
		seen += 1 if works.bird == works.Bird.SITTING and absf(works.robin.position.x) < 0.75 and works.robin.position.y > 1.5 else 0
	close.queue_free()
	_game._camera.current = true
	_check(seen >= 23, "it stays up on its pole (%d of 24)" % seen)
	_game._zoom = 0.55
	# Rain stops the drying and sends it off.
	_game.weather.falling = "rain"
	_game._grow_old(1.0)
	var was: float = rack.pot.part(0)
	_game._grow_old(day)
	_check(rack.pot.part(0) == was and rack.pot.wet, "nothing dries in the rain")
	await _wait(0.4)
	_check(works.bird == works.Bird.LEAVING, "and the robin flies off")
	await _stand_by(rack)
	await _use()
	await _wait(0.2)
	_check("wet" in hud.stations["drying_rack"]._note, "the page says why: %s" % hud.stations["drying_rack"]._note)
	await _shot("d8_rain.png")
	hud.close_menus()
	_game.weather.falling = ""
	# It is remembered.
	await _reopen()
	hud = _game.hud
	inv = _game.inventory
	_game.hunting.truce = true
	_game.weather.held = true
	_game.weather.falling = ""
	rack = _game.builder.structures.filter(func(s): return s.kind == "drying_rack")[0]
	works = rack.works
	_check(rack.pot is Dryer and rack.pot.waiting.size() == 10 and absf(rack.pot.part(3) - was) < 0.05, "a saved game remembers it (%d, %.2f)" % [rack.pot.waiting.size(), rack.pot.part(3)])
	_game._grow_old(day * 1.1)
	_check(rack.pot.waiting.is_empty() and rack.pot.ready.get("dried_herb", 0) == 6 and rack.pot.ready.get("dried_meat", 0) == 4, "after two days it's all dry %s" % rack.pot.ready)
	_check("drying rack" in hud._toast.text, "and it says so: %s" % hud._toast.text)
	await _go(rack.position + rack.basis.z * 2.6 + rack.basis.x * 0.6)
	_game.player.face(rack.position)
	await _wait(0.8)
	close = Camera3D.new()
	close.fov = 30.0
	_game.add_child(close)
	close.look_at_from_position(rack.global_transform * Vector3(0.9, 2.1, 4.2), rack.global_transform * Vector3(0, 1.0, 0))
	close.current = true
	await _wait(0.2)
	await _shot("d9_ready.png")
	close.queue_free()
	_game._camera.current = true
	await _stand_by(rack)
	if _game.touch:
		_check(_word() == "Take", "the big button says Take")
	await _use()
	_check(inv.count("dried_herb") == 6 and inv.count("dried_meat") == 4 and rack.pot.is_empty(), "F takes them down")
	await _wait(0.3)
	_check(works.pegs.all(func(p): return p.is_empty()), "and the rack is bare")
	_game._grow_old(day * 30.0)
	_check(inv.count("dried_herb") == 6 and inv.count("dried_meat") == 4 and inv.count("spoiled_food") == 0, "a month later they are still good")
	_game.hunger = 40.0
	_game.thirst = 50.0
	_game.eat("dried_meat")
	_check(_game.hunger > 55.0 and _game.thirst < 50.0 and inv.count("dried_meat") == 3, "a strip fills her up and makes her thirsty (%.0f, %.0f)" % [_game.hunger, _game.thirst])
	var tea: Dictionary = Items.STOVE.filter(func(r): return r["makes"] == "herb_tea")[0]
	_check(inv.can_make(tea) and tea["needs"] == {"dried_herb": 3}, "tea is made from dried herbs")
	inv.remove("dried_herb", 6)
	inv.add("herb", 9)
	_check(not inv.can_make(tea), "and not from fresh ones")


## Things go right up against the outside of a house, without going through it.
func _against_walls() -> void:
	var b = _game.builder
	_game.hunting.truce = true
	_game.hud.select(7)
	for s in b.structures.duplicate():
		b.pack_up(s)
	var c := Structure.CELL
	var at := Vector3.INF
	for i in 9000:  # open and nearly flat
		var v := Vector2(cos(i * 0.7), sin(i * 0.7)) * (8.0 + i * 0.015)
		if not _clear_around(v, 5.0) or b._bad_place(_ground(v.x, v.y)) != "":
			continue
		var hs := range(16).map(func(k: int) -> float: return _ground(v.x + cos(k * TAU / 16) * 4.5, v.y + sin(k * TAU / 16) * 4.5).y)
		if hs.max() - hs.min() < 0.5:
			at = _ground(v.x, v.y) + Vector3(0, 0.12, 0)
			break
	_check(at != Vector3.INF, "found flat ground for a house")
	if at == Vector3.INF:
		return
	for x in [0, 1]:
		b._add("floor", at + Vector3(x * c - c / 2, 0, 0), 0.0)
		b._add("wall", at + Vector3(x * c - c / 2, 0, -c / 2), PI)
		b._add("door" if x == 0 else "window", at + Vector3(x * c - c / 2, 0, c / 2), 0.0)
	b._add("wall", at + Vector3(-c, 0, 0), -PI / 2)
	b._add("wall", at + Vector3(c, 0, 0), PI / 2)
	for x in [0, 1]:
		b._add("roof_slope", at + Vector3(x * c - c / 2, 0, 0), 0.0)
	_game._yaw = 0.3
	_game._zoom = 0.8
	await _wait(0.3)
	# How far a thing reaches past the outside of the logs: 0 is touching, less goes through.
	var gap := func(s) -> float:
		var box: Dictionary = b._box(s)
		var best := -INF
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			var half: float = (c if axis == Vector2.RIGHT else c / 2) + b.THICK
			best = maxf(best, absf((box["at"] - Vector2(at.x, at.z)).dot(axis)) - b._reach(box, axis) - half)
		return best
	await _go(_ground(at.x + 1.6, at.z + 4.9) + Vector3(0, 0.2, 0))
	await _wait(0.4)
	for kind in ["compost_bin", "chest", "larder", "stove", "worktable", "furnace", "bench", "loom", "tanning_rack", "cauldron", "bed", "tent", "scarecrow"]:
		var aim: Vector3 = at + Vector3(c * 0.55, 0, c / 2 + 0.35)
		b._turn = 0.0
		b._twist = 0.0
		b.preview(kind, aim)
		b._twist = 0.0
		b.preview(kind, aim)
		var g: float = gap.call(b._ghost)
		if kind == "tent" and b.problem == "":
			b._add("tent", b._ghost.position, b._ghost.rotation.y)
			b.preview("", Vector3.ZERO)
			await _wait(0.4)
			await _shot("b0_tent.png")
			b.pack_up(b.structures[-1])
			await _wait(0.2)
			b.preview(kind, aim)
		if "steep" in b.problem:
			for z in 9:
				print("      ground at ", z * 0.4, " from the wall: ", snappedf(_ground(b._ghost.position.x, at.z + c / 2 + z * 0.4).y, 0.01), " floor ", at.y)
		_check(b.problem == "" and g > -0.01 and g < 0.08, "%s goes right against the wall (%s%.2f m)" % [kind, b.problem + " " if b.problem else "", g])
		b.preview("", Vector3.ZERO)
	# All round the house, turned every way: never through the logs.
	var whole := {"at": Vector2(at.x, at.z), "half": Vector2(c, c / 2) + Vector2.ONE * b.THICK, "turn": 0.0}
	var through := 0
	var fits := 0
	for kind in ["compost_bin", "loom", "tent"]:
		b.preview(kind, at + Vector3(0, 0, 4))
		for turn in 6:
			b._twist = turn * PI / 12.0
			for i in 48:
				var way := Vector3(cos(i * TAU / 48), 0, sin(i * TAU / 48))
				_game.player.position = _ground(at.x + way.x * 6.5, at.z + way.z * 5.5)
				b.preview(kind, at + Vector3(way.x * 3.4, 0, way.z * 2.1))
				if b.problem == "" and b.floor_under(b._ghost.position) == null:
					fits += 1
					if b._overlap(b._box(b._ghost), whole).length() > 0.012:
						through += 1
	_check(through == 0 and fits > 300, "nothing goes through the house from any side (%d fit, %d through)" % [fits, through])
	b.preview("", Vector3.ZERO)
	# The door keeps its room.
	await _go(_ground(at.x - 1.2, at.z + 5.0) + Vector3(0, 0.2, 0))
	b._twist = 0.0
	b.preview("chest", at + Vector3(-c / 2, 0, c / 2 + 0.7))
	var swings: Dictionary = b._swing(b.structures.filter(func(s): return s.kind == "door")[0])
	_check(b.problem != "" or b._overlap(b._box(b._ghost), swings).length() < 0.011, "the door still has room to open")
	b.preview("", Vector3.ZERO)
	# Really built, side by side.
	await _go(_ground(at.x + 1.6, at.z + 4.4) + Vector3(0, 0.2, 0))
	_check(await _build("compost_bin", at + Vector3(c * 0.45, 0, c / 2 + 0.4)), "a compost bin is put down by the wall")
	_check(await _build("chest", at + Vector3(c * 0.45 + 1.0, 0, c / 2 + 0.4)), "and a chest beside it")
	var two: Array = b.structures.slice(-2)
	_check(b._overlap(b._box(two[0]), b._box(two[1])).length() < 0.011 and gap.call(two[0]) > -0.012 and gap.call(two[1]) > -0.012, "and they don't go through each other or the house")
	_game._aim_override = Vector3.INF
	await _wait(0.5)
	await _shot("b1_front.png")
	await _go(_ground(at.x + 5.8, at.z + 0.5) + Vector3(0, 0.2, 0))
	_check(await _build("tent", at + Vector3(c + 1.2, 0, -0.1)), "and a tent at the side")
	_game._aim_override = Vector3.INF
	await _wait(0.5)
	await _shot("b2_side.png")
	# Building on: the next floor is only stopped by what stands on its own square.
	await _go(_ground(at.x + 1.2, at.z + 5.4) + Vector3(0, 0.2, 0))
	b.preview("floor", at + Vector3(c / 2, 0, c))
	_check(b.problem != "", "no floor over the compost bin")
	b.preview("floor", at + Vector3(-c / 2, 0, c))
	_check(b.problem == "", "but one next to it is fine (%s)" % b.problem)
	b.preview("", Vector3.ZERO)


## A picture of the chimney from close by.
func _near_flue(stove, name_: String) -> void:
	var was := root.get_viewport().get_camera_3d()
	var eye := Camera3D.new()
	_game.add_child(eye)
	var at: Vector3 = stove.flue.global_position + stove.basis * Flue.BASE
	at.y = stove.position.y + stove.flue.top - 0.6
	eye.position = at + Vector3(1.6, 1.5, -2.6)
	eye.look_at(at)
	eye.fov = 45
	eye.make_current()
	await _wait(0.1)
	await _shot(name_)
	was.make_current()
	eye.queue_free()


## A stove's chimney goes up through whatever roof is over it.
func _chimney() -> void:
	var b = _game.builder
	_game.hunting.truce = true
	for s in b.structures.duplicate():
		b.pack_up(s)
	var c := Structure.CELL
	var at := _open_ground(5.4) + Vector3(-c, 0.3, -c / 2)
	for x in [0, 1, 2]:
		for z in [0, 1]:
			b._add("floor", at + Vector3(x, 0, z) * c, 0.0)
	for x in [0, 1, 2]:
		b._add("wall", at + Vector3(x * c, 0, -c / 2), 0.0)
		b._add("door" if x == 1 else "wall", at + Vector3(x * c, 0, c * 1.5), 0.0)
	for z in [0, 1]:
		b._add("wall", at + Vector3(-c / 2, 0, z * c), PI / 2)
		b._add("wall", at + Vector3(c * 2.5, 0, z * c), PI / 2)
	_game._yaw = 0.35
	_game._zoom = 0.9
	await _wait(0.3)
	var inside: Vector3 = at + Vector3(c, 0.1, c * 0.6)
	await _go(inside)
	await _wait(0.3)
	_check(await _build("stove", at + Vector3(0.9, 0, -0.5)), "a stove goes in the house")
	var stove = b.structures[-1]
	_game._aim_override = Vector3.INF
	stove.fuel = 100.0
	await _wait(0.4)
	_check(stove.flue == null or stove.flue.top == 0.0, "without a roof it keeps its short chimney")
	for x in [0, 1, 2]:
		for z in [0, 1]:
			b._add("roof_slope", at + Vector3(x, 0, z) * c, 0.0)
	await _wait(0.8)
	_check(stove.flue != null and stove.flue.top > Structure.WALL + 0.6, "with a roof it goes up through it (%.2f m)" % (stove.flue.top if stove.flue else 0.0))
	_check(stove.flue.away() and not stove.flue.smokes() and stove.flue._above.all(func(m): return not m.visible), "what is above the walls is out of the way indoors")
	await _shot("c1_inside.png")
	# The ghost of a stove shows its chimney too.
	b.preview("stove", at + Vector3(c * 2, 0, c * 0.9))
	_check(b._ghost.flue != null and b._ghost.flue.top > Structure.WALL, "you see the chimney before you put a stove down")
	b.preview("", Vector3.ZERO)
	await _go(_ground(at.x + c, at.z + c * 1.5 + 4.0) + Vector3(0, 0.2, 0))
	await _wait(2.6)
	_check(stove.flue.smokes() and stove.flue._above.all(func(m): return m.visible), "from outside it stands on the roof and smokes")
	await _shot("c2_slope.png")
	# Everywhere under the roof: it always comes out above the boards all round it.
	var fine := true
	for x in 11:
		for z in 7:
			for turn in 4:
				stove.position = Vector3(at.x - 0.6 + x * 0.6, stove.position.y, at.z - 0.6 + z * 0.6)
				stove.rotation.y = turn * PI / 2
				b._reach_roof(stove)
				var p: Vector3 = stove.position + Basis(Vector3.UP, stove.rotation.y) * Flue.BASE
				var most := -INF
				for r in b._of("roof"):
					for corner in Flue.CORNERS:
						var q: Vector3 = p + Basis(Vector3.UP, stove.rotation.y) * Vector3(corner.x, 0, corner.y)
						if r.covers(q):
							most = maxf(most, r.position.y + Structure.WALL + 0.06 + r.roof_height(q))
				if most > -INF and stove.position.y + stove.flue.top - Flue.POT < most + 0.3:
					fine = false
	_check(fine, "wherever it stands it clears the roof")
	for spot in [["ridge", Vector3(2.5, 0, 1.45), 0.0], ["corner", Vector3(-0.4, 0, 0.0), PI / 2], ["side", Vector3(4.6, 0, 1.0), -PI / 2]]:
		stove.position = Vector3(at.x, stove.position.y, at.z) + spot[1]
		stove.rotation.y = spot[2]
		b._reach_roof(stove)
		await _wait(1.6)
		await _near_flue(stove, "c3_%s.png" % spot[0])
	_game._yaw += PI
	await _go(_ground(at.x + c, at.z - c * 0.5 - 4.0) + Vector3(0, 0.2, 0))
	stove.position = Vector3(at.x + 0.9, stove.position.y, at.z - 0.5)
	stove.rotation.y = 0.0
	b._reach_roof(stove)
	await _wait(1.6)
	await _shot("c4_behind.png")
	await _near_flue(stove, "c4_near.png")
	# Pointed ends, then a flat roof.
	var tall: float = stove.flue.top
	b.switch_end(b._at("roof", at), 3)
	await _wait(0.8)
	await _near_flue(stove, "c5_pointed.png")
	for r in b._of("roof"):
		b.pack_up(r)
	await _wait(0.2)
	_check(stove.flue.top == 0.0 and stove.flue.get_child_count() == 0, "taking the roof away takes the chimney down")
	for x in [0, 1, 2]:
		for z in [0, 1]:
			b._add("roof_flat", at + Vector3(x, 0, z) * c, 0.0)
	await _wait(1.6)
	_check(stove.flue.top > Structure.WALL + 0.6, "a flat roof gets one too (%.2f m, on the slope %.2f)" % [stove.flue.top, tall])
	await _near_flue(stove, "c6_flat.png")
	_game.save_game()
	await _reopen()
	await _wait(1.0)
	var again = _game.builder.structures.filter(func(s): return s.kind == "stove")
	_check(again.size() == 1 and again[0].flue != null and again[0].flue.top > Structure.WALL, "and it's there again after loading")


## Holds the way she should go, in the world, with the keys or with a finger on the stick.
func _steer_to(way: Vector2, fast := false) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "run"]:
		Input.action_release(a)
	if way == Vector2.ZERO:
		return
	var d := Vector3(way.x, 0, way.y).rotated(Vector3.UP, -_game.player.camera_yaw)
	if d.x < -0.05: Input.action_press("move_left", minf(-d.x, 1.0))
	if d.x > 0.05: Input.action_press("move_right", minf(d.x, 1.0))
	if d.z < -0.05: Input.action_press("move_up", minf(-d.z, 1.0))
	if d.z > 0.05: Input.action_press("move_down", minf(d.z, 1.0))
	if fast:
		Input.action_press("run")


func _pace() -> float:
	return Vector2(_game.player.velocity.x, _game.player.velocity.z).length()


## Ice skates on the frozen lake: gliding, going fast, stopping before turning round, jumping backwards and forwards.
func _skating(inv) -> void:
	var player = _game.player
	var skater: Skater = player.skater
	var w = _game.weather
	var each: float = Tuning.num("season_days")
	_game.hunting.truce = true
	_empty(inv)
	for need in [["iron", 2], ["leather", 3], ["linen", 2]]:
		inv.add(need[0], need[1])
	var recipe: Dictionary = Items.TABLE.filter(func(r): return r["makes"] == "ice_skates")[0]
	_check(recipe["needs"] == {"iron": 2, "leather": 3, "linen": 2}, "skates cost 2 iron bars, 3 leather and 2 linen")
	_game.craft(recipe)
	await _wait(0.2)
	_check(inv.outfit().get("feet", "") == "ice_skates" and inv.count("iron") == 0, "and go straight on her feet")
	_game.day.days = int(3 * each + 1)
	w.ice = 1.0
	w.snow = 1.0
	_game.day.set_time(0.35)
	Tuning.values["cold_drain"] = 0.0
	_game._zoom = 0.22
	await _go(_ground(2.0, 6.0))
	await _wait(0.5)
	_check(not skater.on, "on land she just walks")
	await _shot("i0_land.png")
	var P := Terrain.POND
	var R := Terrain.POND_RADIUS
	var start := Vector3(P.x - R * 0.55, Terrain.WATER_LEVEL + 0.1, P.y)
	await _go(start)
	await _wait(0.6)
	_check(w.frozen() and skater.on, "on the ice she skates")
	await _shot("i1_stand.png")
	_steer_to(Vector2(1, 0))
	for i in 8:
		await _wait(0.16)
		await _shot("i2_stride_%d.png" % i)
	_check(_pace() > 3.0 and _pace() < 5.6, "she gets going (%.1f m/s)" % _pace())
	_steer_to(Vector2.ZERO)
	var v := _pace()
	await _wait(0.6)
	await _shot("i3_glide.png")
	_check(_pace() > v * 0.7, "and glides on when let go (%.1f, then %.1f)" % [v, _pace()])
	_check(_game.ice_marks.shown > 8, "leaving lines on the ice (%d)" % _game.ice_marks.shown)

	await _go(start)
	player.velocity = Vector3.ZERO
	_steer_to(Vector2(1, 0), true)
	await _wait(1.9)
	v = _pace()
	_check(v > 6.2, "shift is fast (%.1f m/s)" % v)
	await _shot("i4_fast.png")
	# Against it: she stops dead before she goes back.
	var from := player.position.x as float
	_steer_to(Vector2(-1, 0), true)
	var stood := false
	var early := false
	for i in 130:
		await physics_frame
		if i == 14 or i == 26:
			await _shot("i5_stop_%d.png" % i)
		if _pace() < 0.05:
			stood = true
		if player.velocity.x < -0.05 and not stood:
			early = true
		if stood and player.velocity.x < -1.0:
			break
	_check(stood and not early and _game.ice_marks.sprayed == 1, "she stops completely first, in %.1f m, with a spray" % (player.position.x - from))
	_check(player.velocity.x < -0.9, "then sets off the other way (%.1f)" % player.velocity.x)
	_steer_to(Vector2.ZERO)

	# A jump turns her half round.
	await _go(start)
	player.velocity = Vector3.ZERO
	await _wait(0.4)
	_steer_to(Vector2(1, 0))
	await _wait(1.3)
	var faces := func() -> float: return Vector2(sin(player.body.rotation.y), cos(player.body.rotation.y)).dot(Vector2(player.velocity.x, player.velocity.z).normalized())
	_check(faces.call() > 0.9 and not skater.back, "she faces the way she goes")
	var up := 0.0
	if _game.touch:
		await _tap("jump")
	else:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_SPACE
		e.pressed = true
		Input.parse_input_event(e)
	for i in 9:
		await _wait(0.05)
		up = maxf(up, player.position.y - Terrain.WATER_LEVEL)
		if i in [2, 4]:
			await _shot("i6_spin_%d.png" % i)
	if not _game.touch:
		await _press(KEY_SPACE) if false else Input.action_release("jump")
	await _wait(0.4)
	_check(up > 0.25, "she jumps (%.2f m)" % up)
	_check(skater.back and faces.call() < -0.9 and _pace() > 2.5, "and lands going backwards (%.2f, %.1f m/s)" % [faces.call(), _pace()])
	for i in 6:
		await _wait(0.17)
		await _shot("i7_back_%d.png" % i)
	player.jump()
	await _wait(0.9)
	_check(not skater.back and faces.call() > 0.9, "another jump and she's forwards again")
	_steer_to(Vector2.ZERO)

	# A wide bend.
	await _go(Vector3(P.x - R * 0.4, Terrain.WATER_LEVEL + 0.1, P.y + R * 0.35))
	player.velocity = Vector3.ZERO
	_steer_to(Vector2(1, 0), true)
	await _wait(1.0)
	for i in 12:
		_steer_to(Vector2(player.velocity.x, player.velocity.z).normalized().rotated(-0.9), true)
		await _wait(0.13)
		if i % 3 == 2:
			await _shot("i8_bend_%d.png" % (i / 3))
	_check(absf(skater.bend) > 0.5 and _pace() > 3.0, "she leans through a bend (%.1f rad/s at %.1f m/s)" % [skater.bend, _pace()])
	_steer_to(Vector2.ZERO)
	_check(_heard("ice_push") > 5 and _heard("ice_stop") == 1 and _heard("ice_land") == 2, "pushes, the stop and the landings are heard (%d, %d, %d)" % [_heard("ice_push"), _heard("ice_stop"), _heard("ice_land")])
	_check(_heard("step_stone") == 0, "and no footsteps on the ice")
	# Off the ice, and in ordinary boots.
	await _go(_ground(2.0, 6.0))
	await _wait(0.4)
	_check(not skater.on and skater.much == 0.0, "back on land she walks")
	inv.slots[inv.WORN["feet"]] = {}
	inv.changed.emit()
	await _go(start)
	await _wait(0.5)
	_check(not skater.on, "no skating without skates")
	Tuning.values.erase("cold_drain")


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

	# A finger drags something out of the hotbar and drops it. Fingers count as the mouse only when they come in by the front door.
	inv.slots[6] = {"id": "stone", "count": 4}  # materials would go to the backpack by themselves
	inv.changed.emit()
	var spare := 6
	var grab: Vector2 = root.get_final_transform() * _game.hud._slots[spare].get_global_rect().get_center()
	var let_go: Vector2 = root.get_final_transform() * Vector2(size.x * 0.5, size.y * 0.35)
	var tip := InputEventScreenTouch.new()
	tip.position = grab
	tip.pressed = true
	Input.parse_input_event(tip)
	await _wait(0.1)
	for i in range(1, 9):
		var slide := InputEventScreenDrag.new()
		slide.position = grab.lerp(let_go, i / 8.0)
		slide.relative = (let_go - grab) / 8.0
		Input.parse_input_event(slide)
		await _wait(0.04)
	tip = InputEventScreenTouch.new()
	tip.position = let_go
	Input.parse_input_event(tip)
	await _wait(0.2)
	var fallen: Array = _game.scenery.pickups.filter(func(p): return p.discarded)
	_check(inv.count("stone") == 0 and fallen.size() == 1, "a finger can drag things out of the hotbar")
	for p in fallen:
		p.position = Vector3(40, 0, 40)
		p._waited = 1e9
	await _wait(0.3)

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
	var was: float = _game._yaw
	await _slide(1, right + Vector2(260, 0), right + Vector2(150, 200))
	_check(angle_difference(was, _game._yaw) > 0.6, "twisting two fingers turns the view (%.2f)" % angle_difference(was, _game._yaw))
	await _slide(1, right + Vector2(150, 200), right + Vector2(260, 0))
	await _finger(0, right, false)
	await _finger(1, right, false)

	# Two fingers together in the middle of the screen: a map gesture, not walking.
	var middle := Vector2(size.x * 0.4, size.y * 0.5)
	start = player.position
	was = _game._yaw
	for k in 2:
		var e := InputEventScreenTouch.new()
		e.index = k
		e.position = middle + Vector2(k * 200, 0)
		e.pressed = true
		root.push_input(e, true)
	await _slide(1, middle + Vector2(200, 0), middle + Vector2(60, 190))
	_check(player.position.distance_to(start) < 0.1 and angle_difference(was, _game._yaw) > 0.6, "two fingers turn the view from anywhere")
	await _slide(1, middle + Vector2(60, 190), middle + Vector2(200, 0))
	await _finger(0, middle, false)
	await _finger(1, middle, false)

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
	menu._volume_sliders["effects_volume"].value = 45.0
	_check(Tuning.num("effects_volume") == 45.0 and FileAccess.file_exists(SettingsMenu.path), "volume changes and is saved")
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

	await _shot("t8b_jump.png")
	await _tap("jump")
	_check(player.body.airborne or _game.sounds.played.has("jump"), "Jump button jumps")
	await _wait(0.8)

	inv.add("spear", 1)
	inv.add("tent", 1)
	await _go(_open_ground(4.0))
	touch._take_out("spear")
	await _wait(0.3)
	await _tap("throw")
	await _wait(1.5)
	_check(inv.count("spear") == 0, "Throw button throws the spear")
	await _go(_open_ground(6.0))
	player.body.rotation.y = 0.0  # the throw may have turned the camper anywhere
	_pick_slot("tent")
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

	# House pieces, a door and clearing a bush with the buttons.
	inv.add("floor", 1)
	inv.add("door", 1)
	await _go(_open_ground(4.5))
	player.body.rotation.y = player.camera_yaw + PI  # the bow may have turned the camper anywhere
	_pick_slot("floor")
	await _wait(0.4)
	await _shot("t11_floor.png")
	await _tap("action")
	await _wait(0.6)
	_pick_slot("door")
	await _wait(0.4)
	await _shot("t12_door.png")
	await _tap("action")
	await _wait(0.6)
	var doors: Array = _game.builder.structures.filter(func(s): return s.kind == "door")
	_check(doors.size() == 1, "big button places a floor and a door")
	if doors.size() == 1:
		_game.hud.select(7)
		await _go(doors[0].position + doors[0].basis.z * 0.9)
		for i in 3:
			if not doors[0].open:
				await _tap("action")
				await _wait(0.5)
		_check(doors[0].open, "big button opens the door")
	var some_bush = _game.bushes[2]
	var how_many: int = _game.bushes.size()
	await _go(some_bush.position + Vector3(0, 0.2, 1.0))
	await _wait(0.3)
	await _shot("t13_remove.png")
	await _tap("pack")
	await _wait(0.3)
	_check(_game.bushes.size() == how_many - 1, "Remove button clears a bush")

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


## The Make menu and the crafting table as a book: bookmarks, turning pages, and making things from it.
func _journal(inv) -> void:
	var hud = _game.hud
	_empty(inv)
	inv.add("stick", 9)
	inv.add("stone", 4)
	inv.add("cotton", 1)
	if TouchControls.on:
		await _tap("make")
	else:
		await _press(KEY_C)
	await _wait(0.4)
	var book: Book = hud._craft
	_check(hud.open_book() == book and book.chapter == "Contents", "the journal opens at its contents")
	await _shot("j0_contents.png")
	var every: Array = Items.CRAFT + Items.TABLE + Items.COOK + Items.STOVE
	_check(every.all(func(r): return ResourceLoader.exists("res://icons/book/ink_%s.png" % r["makes"])), "everything has an ink drawing")
	_check(book.cards.size() == Items.CRAFT.size() + Items.COOK.size() + Items.STOVE.size() and hud.stations["worktable"].cards.size() == Items.TABLE.size(), "every recipe has a card")
	_check(root.get_visible_rect().encloses(book.get_global_rect()) and not hud._hotbar.get_global_rect().intersects(book.get_global_rect()), "the book fits above the hotbar %s" % [book.get_global_rect()])

	# A page caught half way over, first one way and then the other.
	book.turn_to("Tools")
	await _wait(0.14)
	await _shot("j1_lifting.png")
	await _wait(0.12)
	await _shot("j1_landing.png")
	await _wait(0.4)
	await _shot("j2_tools.png")
	var flips := [0]
	book.turned.connect(func(): flips[0] += 1)
	await _click(book.tabs["House"])
	_check(book.chapter == "House", "a bookmark opens its chapter")
	await _click(book.tabs["Tools"])
	_check(book.chapter == "Tools" and flips[0] == 2, "and the pages turn back")
	var axe: Dictionary = book.cards.filter(func(c): return c["recipe"]["makes"] == "axe")[0]
	await _click(axe["button"])
	_check(inv.count("axe") == 1 and inv.count("stick") == 6, "a card can be used while the page is still turning")
	await _wait(0.6)
	_check(book._going == null and book._spreads.filter(func(e): return e["left"].visible or e["right"].visible).size() == 1, "then the pages lie flat")
	var torch: Dictionary = book.cards.filter(func(c): return c["recipe"]["makes"] == "torch")[0]
	_check(not torch["button"].disabled, "cotton will do for a torch")
	for i in book._spreads.size():
		book.go(i)
		await _wait(0.55)
		await _shot("j3_page_%d.png" % i)
	_check(not book._next.visible, "the last page has no next")
	await _click(book._back)
	await _wait(0.5)
	_check(book.spread == book._spreads.size() - 2, "the arrow goes back a page")
	# Many quick taps never leave it stuck.
	for name_: String in ["Food", "Stove", "Tools", "House", "Contents", "Weapons"]:
		book.turn_to(name_)
		await _wait(0.05)
	await _wait(0.7)
	_check(book.chapter == "Weapons" and book._spreads[book.spread]["left"].visible and book._spreads[book.spread]["left"].material == null, "quick taps end on the right page")
	if TouchControls.on:
		await _tap("close")
	else:
		await _press(KEY_C)
	_check(hud.open_book() == null, "it shuts")
	inv.add("iron", 6)
	inv.add("wood", 9)
	inv.add("hide", 2)
	_game.set_process(false)  # nobody is standing at a table here, so the game would shut it
	hud.open_station("worktable")
	var table: Book = hud.stations["worktable"]
	await _wait(0.3)
	_check(hud.open_book() == table and table.chapter == "Contents", "the crafting table is a book too")
	_check(["book_open", "page_turn", "book_close", "candle"].all(func(n: String) -> bool: return _game.sounds.has(n)), "the book and the candle have their sounds")
	for i in table._spreads.size():
		table.go(i)
		table._settle()
		await RenderingServer.frame_post_draw
		await _shot("j4_table_%d.png" % i)
	hud.close_menus()
	_game.set_process(true)
	if TouchControls.on:
		await _tap("make")
	else:
		await _press(KEY_C)
	_check(book.chapter == "Weapons", "it opens where it was left")
	hud.close_menus()
	_empty(inv)


## Clicks the button for a recipe in whichever menu is open.
func _click_recipe(makes: String) -> void:
	for entry in _game.hud._recipe_buttons:
		if entry.has("book") and entry["recipe"]["makes"] == makes and not entry["info"] and entry["book"].is_visible_in_tree():
			entry["book"].go(entry["spread"])
			await _wait(0.1)
			entry["book"]._settle()  # the page is over
			await _wait(0.05)
		if entry["recipe"]["makes"] == makes and entry["button"].is_visible_in_tree():
			var up: Node = entry["button"]
			while up and not up is ScrollContainer:
				up = up.get_parent()
			if up:
				up.ensure_control_visible(entry["button"])
				await _wait(0.1)
			await _click(entry["button"])
			return
	_check(false, makes + " has a visible button")


## Makes something that needs a crafting table, without walking to one.
func _craft_at_table(makes: String) -> void:
	_game.craft(Items.TABLE.filter(func(r): return r["makes"] == makes)[0])


func _pick_slot(id: String) -> void:
	_game.hud.select(_game.inventory.slots.find_custom(func(s): return s.get("id", "") == id))
	_game.player.hold(id)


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
	_game.land = _land()
	_game.weather.held = true  # always dry, except where the weather is what's tested
	root.add_child(_game)
	print("LOAD ", Time.get_ticks_msec() - began, " ms")
	await _wait(3.0)
	await _shot("1_start.png")
	var player: CharacterBody3D = _game.player
	var inv = _game.inventory

	_check(inv.room() == inv.HOTBAR, "a new game begins without a backpack")
	inv.slots[inv.BACK] = {"id": "leather_backpack", "count": 1}  # the rest of the test carries a lot
	inv.changed.emit()

	var start := player.position
	Input.action_press("move_right")
	await _wait(0.8)
	Input.action_release("move_right")
	_check(player.position.distance_to(start) > 1.5, "walking moves the camper")
	_check(absf(player.position.y) < 0.5, "camper stays on the ground")

	var part: String = args[1] if args.size() > 1 else "all"
	Tuning.values["bleed_chance"] = 0.0  # chance has no place in a test; the healing part turns it on
	Tuning.values["cold_drain"] = 0.0  # the same for the cold, and the weather below
	# The rest of the test was written round these, whatever the game itself starts with.
	Tuning.values.merge({"hits": 3.0, "cook_time": 2.0, "drop_life": 600.0, "bear_speed": 6.0, "day_length": 1200.0, "bleed_drain": 20.0}, true)
	if part in ["camp", "moves"]:
		# Start with what the gathering half would have collected.
		for item in [["berries", 6], ["axe", 1], ["pickaxe", 1], ["stick", 6], ["stone", 6], ["wood", 4]]:
			inv.add(item[0], item[1])
	if part in ["all", "gather"]:
		await _gathering(inv)
	if part in ["all", "small"]:
		await _small_fixes(inv)
	if part in ["all", "kitchen"]:
		await _kitchen(inv)
	if part in ["all", "skate"]:
		await _skating(inv)
	if part in ["all", "chimney"]:
		await _chimney()
	if part in ["all", "stations"]:
		await _stations(_game.inventory)
	if part in ["all", "split"]:
		await _splitting(_game.inventory)
	if part in ["all", "dry"]:
		await _drying(_game.inventory)
	if part in ["all", "beside"]:
		await _against_walls()
	if part in ["all", "book"]:
		await _journal(inv)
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
	if part in ["all", "bear"]:
		await _bear(inv)
	if part in ["all", "house"]:
		await _house(inv)
	if part in ["all", "logs"]:
		await _over_logs()
	if part in ["all", "wade"]:
		await _wolves_wade()
	if part in ["all", "bearwade"]:
		await _bear_wades()
	if part in ["all", "habits"]:
		await _habits()
	if part in ["all", "bush"]:
		await _bush_walk()
	if part in ["all", "roof"]:
		await _roof_gap()
	if part in ["all", "wild"]:
		await _wild(inv)
	if part in ["all", "farm"]:
		await _farming(inv)
	if part in ["all", "trader"]:
		await _trading(inv)
	if part in ["all", "birds"]:
		await _birds(inv)
	if part in ["all", "wolves"]:
		await _wolves()
	if part in ["all", "iron"]:
		await _iron_age(inv)
	if part in ["all", "night"]:
		await _night(inv)
	if part in ["all", "torch"]:
		await _torches(inv)
	if part in ["all", "heal"]:
		await _healing(inv)
	if part in ["all", "cotton"]:
		await _cotton(inv)
	if part in ["all", "effects"]:
		await _effects(inv)
	if part in ["all", "land"]:
		await _new_land()
	if part in ["all", "lake"]:
		await _big_lake()
	if part in ["all", "packs"]:
		await _packs(inv)
	if part in ["all", "clothes"]:
		await _clothes(inv)
	if part in ["all", "weather"]:
		await _weather(inv)
	if part in ["all", "winter"]:
		_game.day.stopped = true
		await _winter_water(inv, Tuning.num("season_days"))
	if part in ["all", "stuck"]:
		await _stuck()
	if part == "irontouch":
		await _iron_touch(inv)
	if part == "farmtouch":
		await _farm_touch(inv)
	if part in ["all", "save"]:
		await _saving(inv)  # last: it swaps in a fresh game
	if part == "touch":
		await _touching(inv)
	await _wait(1.0)  # let the last pictures be saved first
	var frames := Engine.get_process_frames()
	var since := Time.get_ticks_usec()
	await _wait(3.0)
	print("FPS ", snappedf((Engine.get_process_frames() - frames) * 1000000.0 / (Time.get_ticks_usec() - since), 0.1))
	print("RESULT: ", "OK" if _failures == 0 else "%d failures" % _failures)
	quit(_failures)


## Left standing she fiddles with something, never with full hands or on the move.
func _habits() -> void:
	var player: Player = _game.player
	var habits: Pastimes = player.body.pastimes
	_let_go()
	await _press(KEY_8)
	await _go(_open_ground(2.0))
	await _wait(0.5)
	var seen := {}
	for i in 60:
		seen[habits._choose(player.body)] = true
	_check(seen.size() >= 9 and not seen.has("smore"), "she has plenty of idle habits (%d)" % seen.size())
	habits._wait = 0.2
	await _wait(1.2)
	_check(habits.now != "" and habits._much > 0.5, "left standing she fiddles with something (%s)" % habits.now)
	var was := habits.now
	habits.at = habits.length() - 0.1
	await _wait(0.5)
	_check(habits.now == "" and habits._choose(player.body) != was, "and stops, and does something else next")
	var foul := ""
	for id: String in Pastimes.HABITS:  # every one of them, at double speed
		habits.start(id)
		while habits.now == id:
			habits.at += 0.03
			await process_frame
			for k in ["r", "l"]:
				if not player.body._woman.fist(k).is_finite():
					foul = id
	_check(foul == "", "her hands stay sound through all of them %s" % foul)
	habits.start("arm")
	await _wait(0.6)
	_head_for(Vector2(player.position.x + 6.0, player.position.z))
	await _wait(0.6)
	_check(habits.now == "", "walking off stops it at once")
	_let_go()
	Grass.density = -1.0
	_game.set_touch(true)
	var thin := Grass.thickness()
	_game.set_touch(false)
	_check(thin < Grass.thickness() * 0.6, "the grass is thinner with iPad controls (%d and %d)" % [thin, Grass.thickness()])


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
	# Straight from the hotbar, with no backpack open.
	inv.slots[6] = {"id": "stone", "count": 4}  # materials would go to the backpack by themselves
	inv.changed.emit()
	var slot: Control = _game.hud._slots[6]
	var close := Control.new()
	close.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close.position = slot.get_global_rect().get_center() - Vector2(0, 62)
	root.add_child(close)
	await _drag(slot, close)
	_check(inv.count("stone") == 4 and dropped.call().is_empty(), "a tap that slips off the hotbar keeps the item")
	await _drag(slot, spot)
	_check(inv.count("stone") == 0 and dropped.call().size() == 1 and not _game.hud._drop_zone.visible, "dragging from the hotbar drops it, with the backpack closed")
	await _press(KEY_C)
	inv.slots[6] = {"id": "stone", "count": 4}  # materials would go to the backpack by themselves
	inv.changed.emit()
	await _drag(slot, spot)
	_check(inv.count("stone") == 0 and dropped.call().size() == 2, "and with the Make menu open")
	await _press(KEY_C)
	for p in dropped.call():
		p.position = Vector3(40, 0, 40)
		p._waited = 1e9
	await _wait(0.5)
	_check(dropped.call().is_empty(), "those are out of the way")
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
	_game.hud.select(7)  # so a picked-up tent isn't in her hands, ready to be put down
	var tries := 0
	while dropped.call().size() > 1 and tries < 8:
		tries += 1
		await _press(KEY_F)
		await _wait(0.5)
	Tuning.values["loot"] = 1.0
	print("      left: ", dropped.call().map(func(p): return [p.item, p.amount, p.position.distance_to(_game.player.position)]), " action ", _game._action, " berries ", inv.count("berries"))
	_check(dropped.call().size() == 1 and inv.count("berries") in [0, 7], "dropped things can be picked up, same amount")
	Tuning.values["drop_life"] = 5.0
	await _wait(6.0)
	_check(dropped.call().is_empty(), "dropped things vanish after a while")
	Tuning.values["drop_life"] = 600.0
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
	_check(not Items.CRAFT.any(func(r): return r["makes"] in ["tent", "bed", "carpet", "can", "rod", "small_backpack"]), "bigger things need a crafting table")
	await _press(KEY_C)
	_craft_at_table("tent")
	_check(inv.count("tent") == 1 and inv.count("wood") == 6, "a tent can be made")
	await _hold("tent")
	await _go(Vector3(3.0, 0.2, 5.5))
	_game._aim_override = Vector3(0.0, 0.0, 0.5)
	await _wait(0.2)
	await _press(KEY_F)
	_check(build.structures.is_empty() and inv.count("tent") == 1, "it won't go on top of the campfire")
	await _shot("s1_blocked.png")
	var room := _open_ground(3.5)
	await _go(room + Vector3(0, 0, 3.0))
	_game._aim_override = room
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
	await _go(_open_ground(6.0))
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
	_check(b.alive and b.health == 1.0, "one jab only hurts a rabbit")
	await _shot("s4_hurt.png")
	_put(b, spot + Vector3(1.6, 0, 0))
	await _wait(0.3)
	await _press(KEY_F)
	await _wait(0.5)
	_check(not b.alive, "a second jab gets it")
	await _collect_drops()
	_check(inv.count("meat") == 1 and inv.count("fur") == 1, "it leaves meat and fur")
	await _go(spot)
	b = hunt.bunnies[1]
	_put(b, spot + Vector3(6.0, 0, 0))
	_game._aim_override = b.position + Vector3(0.4, 0, 0.3)
	b.health = 1.0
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
	_check(_game.campfire.pot.is_empty(), "no cooking on a dead fire")
	var wood: int = inv.count("wood")
	await _click(_game.hud._fire["button"])
	_check(fire.lit() and inv.count("wood") == wood - 1, "adding wood lights it again")
	# With none on her, wood comes out of a chest close by.
	inv.remove("wood", inv.count("wood"))
	var stored := [{"id": "wood", "count": 3}]
	var nearby: Callable = inv.nearby
	inv.nearby = func() -> Array: return [stored]
	await _wait(0.2)
	_check("3 in chests" in _game.hud._fire["button"].text and not _game.hud._fire["button"].disabled, "the button counts the wood in chests")
	await _shot("s8_fire_chest.png")
	var had: float = fire.fuel
	await _click(_game.hud._fire["button"])
	_check(fire.fuel > had + 15.0 and stored[0]["count"] == 2, "wood from a chest feeds the fire")
	inv.nearby = nearby
	inv.add("wood", wood - 1)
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
	_check(inv.count("wood") + inv.count("stick") + inv.count("meat") + inv.count("cooked_meat") == 0, "food and materials are dropped")
	var bags: Array = _game.scenery.pickups.filter(func(p): return is_instance_valid(p) and p.item == "bag")
	_check(bags.size() == 1 and bags[0].position.distance_to(Vector3(-2.0, bags[0].position.y, 8.0)) < 0.5, "into a bag where you fell")
	await _go(bags[0].position + Vector3(0, 0.3, 0.9))
	await _press(KEY_M)
	await _wait(0.2)
	await _shot("s12_map_bag.png")
	_check(_game.hud.map_open() and _game.map.markers().any(func(m): return m[1] == "bag"), "the bag is on the map")
	await _press(KEY_M)
	await _wait(0.2)
	await _shot("s13_bag.png")
	await _press(KEY_F)
	await _wait(0.6)
	_check(inv.count("meat") + inv.count("cooked_meat") > 0 and not _game.scenery.pickups.any(func(p): return is_instance_valid(p) and p.item == "bag"), "picking it up gives everything back")
	Tuning.values["bag_life"] = 1.0
	_game.scenery.drop_bag([{"id": "wood", "count": 2}], 3.0, 9.0)
	await _wait(1.6)
	_check(not _game.scenery.pickups.any(func(p): return is_instance_valid(p) and p.item == "bag"), "a bag nobody finds vanishes")
	Tuning.values["bag_life"] = 120.0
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
	var spots := {"waterfall": _ground(Terrain.FALLS.x - s.terrain.cliff_back.x * 2.0, Terrain.FALLS.y - s.terrain.cliff_back.y * 2.0), "campfire": Vector3(1.4, 0.2, 1.2),
			"river": _ground(s.terrain.outflow[s.terrain.outflow.size() / 2].x, s.terrain.outflow[s.terrain.outflow.size() / 2].y), "deep forest": Vector3(15.0, 1.0, 12.0)}
	var level := {}
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Birds"), true)  # they sing at random, which upsets the measuring
	for spot: String in spots:
		await _go(spots[spot])
		for around in ["forest", "birds_far"]:  # the same moment of wind and birds everywhere, as gusts are loud
			s.loops[around].seek(20.0)
		await _wait(0.1)
		level[spot] = await _loudness("Nature")
		print("LEVEL %s %.1f dB" % [spot, level[spot]])
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Birds"), false)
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
	var shore := Vector3.INF
	for i in 120:
		var out := Terrain.POND + Vector2(0.0, Terrain.POND_RADIUS - 2.0 + i * 0.05)
		var spot := Vector3(out.x, s.terrain.height(out.x, out.y), out.y)
		if s.terrain.ground_kind(spot) == "sand":
			shore = spot
			break
	_check(shore != Vector3.INF, "the pond has a sandy shore")
	await _go(shore + Vector3(0, 0.2, 0))
	s.player._on_footstep(false)
	_check(_heard("step_sand") >= 1 and s._library.has("step_sand"), "sand has its own footsteps")

	for id in ["axe", "pickaxe"]:
		inv.add(id, 1)
		await _hold(id)
		var kind := "tree" if id == "axe" else "rock"
		var target = _game.scenery.harvestables.filter(func(h): return h.kind == kind and h.alive and h.position.length() < 18.0)[0]
		await _go(target.position + Vector3(0, 0.3, target.reach - 0.25))
		for i in 3:
			_game._swing_at(target)
			await _wait(0.6)
			if i == 0:
				_check(_game.ring.visible and _game.ring.share > 0.0 and _game.ring.share < 1.0, "a ring shows how far the %s is" % kind)
				await _shot("s_ring_%s.png" % kind)
		await _wait(0.8)
	await _wait(1.0)
	_check(not _game.ring.visible, "and goes away when it's done")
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

	for name_ in ["craft", "hammer", "owl", "step_bunny", "step_deer", "step_turkey", "step_wolf", "step_bear", "bleed", "heartbeat", "bandage", "potion", "pick_herb", "torch_out", "clothes", "cloth_tear", "backpack", "fish_splash", "step_snow"]:
		_check(s.has(name_), "the game has the sound " + name_)
	for name_ in ["rain", "wind", "torch", "loom", "tanning_rack", "cauldron"]:
		_check(s.loops.has(name_) and s.loops[name_].stream.loop and ResourceLoader.exists("res://sounds/%s.ogg" % name_), "%s goes round and round" % name_)
	_game.start_bleeding()
	_check(_heard("bleed") == 1, "she cries out when she starts to bleed")
	_game.bleeding = 0.0
	var tune: Music = _game.music
	_check(tune.first >= 20.0, "the forest starts without music")
	tune.stop()
	tune._wait = 0.0
	await _wait(0.5)
	_check(tune.playing and not tune.stream.loop and tune.stream.get_length() > 80.0, "a whole piece of music plays, once")
	tune.stop()
	await _wait(0.3)
	_check(not tune.playing and tune._wait > 60.0, "then it's quiet for more than a minute")
	await _go(_ground(3.0, 6.0))
	s.hoot()
	_check(_heard("owl") == 1, "an owl hoots from a tree")
	var beside: Vector3 = _ground(5.0, 6.0)
	for a in _game.hunting.animals():
		var name_: String = {"Bunny": "step_bunny", "Deer": "step_deer", "Turkey": "step_turkey", "Wolf": "step_wolf"}.get(a.get_script().get_global_name(), "")
		if name_ == "" or _heard(name_) > 0:
			continue
		var home_: Vector3 = a.position
		a.position = beside
		for i in 40:
			if name_ == "step_wolf":
				a._pose(0.05, 2.0)
			else:
				a._process(0.05)
		a.position = home_
	for name_ in ["step_bunny", "step_deer", "step_turkey", "step_wolf"]:
		_check(_heard(name_) > 0, "heard close by: %s (%d)" % [name_, _heard(name_)])
	var heard := _heard("step_deer")
	_game.hunting.step("step_deer", _ground(3.0, 6.0) + Vector3(20, 0, 0), -14.0)
	_check(_heard("step_deer") == heard, "animals far away are not heard walking")
	inv.add("tent", 1)
	for spot in [Vector2(3.0, 9.0), Vector2(1.0, 9.5), Vector2(4.5, 12.0), Vector2(-1.0, 10.0)]:
		await _go(_ground(spot.x, spot.y - 2.5))
		if await _build("tent", _ground(spot.x, spot.y)):
			break
	_check(_heard("hammer") == 1, "placing a structure hammers a nail")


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

	# Jumping: straight up, over the log by the fire, and not while a menu is open.
	await _go(Vector3(-2.0, 0.2, 6.0))
	await _wait(0.4)
	var ground: float = player.position.y
	var top := ground
	Input.action_press("jump")
	for i in 60:
		await process_frame
		top = maxf(top, player.position.y)
		if i == 6 or i == 18:
			await _pose_shot("m_jump_%d" % i)
	Input.action_release("jump")
	await _wait(0.5)
	_check(top - ground > 0.6 and top - ground < 1.0, "Space jumps (%.2f m)" % (top - ground))
	_check(absf(player.position.y - ground) < 0.05 and not player.body.airborne, "and comes back down")
	_check(_heard("land") == 1, "landing is heard once")
	await _press(KEY_TAB)
	await _press(KEY_SPACE)
	await _wait(0.1)
	_check(not player.body.airborne, "no jumping while the backpack is open")
	await _press(KEY_TAB)
	var yaw: float = _game._yaw
	_game.turn_view(-yaw)  # so that left is straight at the log
	await _go(Vector3(3.2, 0.2, 0.0))
	await _wait(0.4)
	Input.action_press("move_left")
	await _wait(1.0)
	_check(player.position.x < 1.9 and absf(player.position.z) < 1.0, "she steps over the log by the fire (%s)" % player.position)
	Input.action_release("move_left")
	_game.turn_view(yaw)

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
	_check(not slider.is_visible_in_tree(), "categories start folded away")
	await _click(_game.debug._groups["Food and water"][0])
	_check(slider.is_visible_in_tree(), "clicking a category opens it")
	await _click(slider)
	_check(Tuning.num("food_drain") > 0.45, "clicking a slider changes the number")
	var food: float = _game.hunger
	await _wait(1.0)
	_check(food - _game.hunger > 0.04, "food really drains (%.2f)" % (food - _game.hunger))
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
	_check(Tuning.num("food_drain") == Tuning.defaults()["food_drain"] and Engine.time_scale == 1.0, "Reset puts everything back to normal")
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
		if h.kind == "rock" and rock == null and _game.scenery.harvestables.all(func(o): return o == h or _game.builder._flat(o.position, h.position) > 4.0):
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
	for id in ["spear", "rod"]:
		_game.craft((Items.CRAFT + Items.TABLE).filter(func(r): return r["makes"] == id)[0])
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
	_check(_heard("reel") == 1 and _heard("catch") == 1, "the reel turns and the fish splashes")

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

	# Several at once, left on the fire and taken later.
	var pot = _game.campfire.pot
	inv.add("steak", 3)
	inv.add("fish", 12)
	await _wait(0.2)  # the menu catches up
	await _click_recipe("cooked_steak")
	await _click_recipe("cooked_steak")
	_check(pot.waiting.size() == 2 and inv.count("steak") == 1, "two steaks go on the fire")
	for entry in _game.hud._recipe_buttons:
		if entry["recipe"]["makes"] == "cooked_fish" and entry["all"]:
			await _click(entry["all"])
	_check(pot.waiting.size() + pot.count_ready() + inv.count("cooked_steak") == 10 and inv.count("fish") == 4, "All fills the fire up to ten")
	await _wait(0.6)
	await _shot("5b_many.png")
	await _press(KEY_F)
	await _go(Vector3(3.5, 0.2, 6.5))
	_check(not _game.hud.cooking_open(), "the panel closes")
	Tuning.values["cook_time"] = 0.5
	await _wait(5.5)
	_check(pot.waiting.is_empty() and pot.count_ready() + inv.count("cooked_steak") == 10, "it all cooks while you're away")
	Tuning.values["cook_time"] = 2.0
	await _go(Vector3(0.3, 0.3, 1.7))
	await _wait(0.3)
	await _shot("5c_ready.png")
	await _press(KEY_F)
	await _wait(0.3)
	_check(inv.count("cooked_fish") == 9 and inv.count("cooked_steak") == 2 and pot.is_empty() and not _game.hud.cooking_open(), "F takes everything that's ready")
	inv.remove("cooked_fish", 7)
	inv.remove("cooked_steak", 2)
	inv.remove("steak", 1)
	inv.remove("fish", 4)

	_game.hunger = 30.0
	await _hold("cooked_fish")
	_game.use_held()
	_check(_game.hunger > 53.0 and inv.count("cooked_fish") == 1, "eating fills the food bar")
	inv.remove("cooked_fish", 1)

	_game.hunger = 30.0
	await _press(KEY_TAB)
	_game.hud.eat_pressed.emit("roast_berries")
	_check(_game.hunger > 60.0 and inv.count("roast_berries") == 0, "food can be eaten from the backpack")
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


## The whole test plays in a big new land, as every new game has, and never in the small first one: the user asked for that.
## Another can be tried by putting its number in TEST_LAND.
const NEW_LAND := 2000000777


func _land() -> int:
	return int(OS.get_environment("TEST_LAND")) if OS.has_environment("TEST_LAND") else NEW_LAND


## Everything that makes one land different from another.
func _places() -> Array:
	return [Terrain.POND, Terrain.FALLS, Trader.SPOT, Scenery.DEN, Scenery.MEADOW, Scenery.MINES.duplicate(), Terrain.ROAD.duplicate(), _game.hunting.terrain.height(31.0, -22.0),
			_game.scenery.harvestables.size()]


func _open_land(number: int) -> void:
	_game._leaving = true
	_game.free()
	await _wait(0.2)
	_game = load("res://main.tscn").instantiate()
	_game.weather.held = true
	_game.land = number
	root.add_child(_game)
	await _wait(1.0)


## Holds the walking keys that take her from where she is towards `to`.
func _head_for(to: Vector2) -> void:
	_let_go()
	var d := (to - Vector2(_game.player.position.x, _game.player.position.z)).normalized()
	var keys := Vector3(d.x, 0, d.y).rotated(Vector3.UP, -_game.player.camera_yaw)
	if absf(keys.x) > 0.05:
		Input.action_press("move_right" if keys.x > 0.0 else "move_left", absf(keys.x))
	if absf(keys.z) > 0.05:
		Input.action_press("move_down" if keys.z > 0.0 else "move_up", absf(keys.z))


func _let_go() -> void:
	for key in ["move_left", "move_right", "move_up", "move_down", "run"]:
		Input.action_release(key)


## New games: twice the lake, its pier, swimming, sitting by the fire, getting tired, and the sounds that go with them.
func _big_lake() -> void:
	_check(Land.fresh_number() > Land.MIDDLE, "new games get the big lake")
	SaveGame.erase()
	await _open_land(2000000777)
	var player = _game.player
	var inv = _game.inventory
	_check(Terrain.POND_RADIUS == Land.BIG_LAKE, "with all its water (%.1f)" % Terrain.POND_RADIUS)
	_check(Pier.built() and Pier.SPOT.distance_to(Vector2.ZERO) < Terrain.POND.length(), "and a pier on camp's side")
	_game.day.stopped = true
	_game.day.set_time(0.4)
	_game.hunting.bear._calm = 900.0
	for g: Gator in _game.hunting.gators:
		g.calm = 900.0
	_empty(inv)
	inv.add("rod", 1)
	await _hold("rod")

	# Walking out along the pier.
	var start := Pier.SPOT - Pier.WAY * 1.3
	await _go(_ground(start.x, start.y))
	var end := Pier.SPOT + Pier.WAY * (Pier.LONG - 0.5)
	for i in 60:
		_head_for(end)
		await _wait(0.1)
		if Vector2(player.position.x, player.position.z).distance_to(end) < 0.4:
			break
	_let_go()
	await _wait(0.4)
	_check(absf(player.position.y - Pier.TOP) < 0.06 and player.ground_kind() == "wood" and not player.indoors(), "she walks out along it (height %.2f)" % player.position.y)
	_check(_game._action == "fish", "and can fish at its end")
	await _press(KEY_F)
	await _wait(0.3)
	_check(_game.fishing.state != Fishing.State.IDLE, "her line is out")
	await _shot("p1_pier.png")
	await _press(KEY_F)
	await _wait(0.8)
	var gator: Gator = _game.hunting.gators[0]
	gator.calm = 0.0
	_check(not gator._minds(end), "alligators can't reach her there")
	gator.calm = 900.0
	_game.builder.preview("", Vector3.ZERO)

	# In she goes, off the end.
	inv.add("spear", 1)
	await _hold("spear")
	var out := Pier.SPOT + Pier.WAY * (Pier.LONG + 2.5)
	for i in 40:
		_head_for(out)
		await _wait(0.1)
		if Vector2(player.position.x, player.position.z).distance_to(out) < 0.6:
			break
	_let_go()
	await _wait(0.6)
	_check(player.swimming and absf(player.position.y - (Terrain.WATER_LEVEL - Player.FLOATS)) < 0.12, "she swims in deep water (%.2f)" % player.position.y)
	_check(_heard("swim_in") > 0 and _heard("swim") + _heard("tread") > 0, "and can be heard")
	_check(_game.held_kind() == "", "with nothing in her hand")
	var steps := _heard("step_water") + _heard("step_wood")
	var from: Vector3 = player.position
	_head_for(Terrain.POND)
	await _wait(1.6)
	var slow := from.distance_to(player.position)
	Input.action_press("run")
	from = player.position
	_head_for(Terrain.POND + Pier.WAY * 6.0)
	Input.action_press("run")
	await _wait(1.6)
	var quick := from.distance_to(player.position)
	_check(slow > 1.2 and quick > slow * 1.2, "a front crawl is quicker (%.1f, %.1f)" % [slow, quick])
	_check(_heard("step_water") + _heard("step_wood") == steps, "no footsteps while she swims")
	await _shot("p2_swimming.png")
	var shore := Terrain.POND + (Pier.WAY.orthogonal() - Pier.WAY).normalized() * (Terrain.POND_RADIUS + 2.0)
	for i in 160:
		_head_for(shore)
		await _wait(0.1)
		if Vector2(player.position.x, player.position.z).distance_to(Terrain.POND) > Terrain.POND_RADIUS + 0.6:
			break
	_let_go()
	await _wait(0.8)
	_check(not player.swimming and not player.body.swimming and player.position.y > Terrain.WATER_LEVEL, "and she walks out at the shore")
	_check(player.body._woman.position.length() < 0.05 and _game.held_kind() == "spear", "upright, with her spear again")
	# Up onto the pier from the water.
	var side := Pier.SPOT + Pier.WAY * 5.0 + Pier.WAY.orthogonal() * 2.0
	await _go(Vector3(side.x, -0.5, side.y))
	for i in 40:
		_head_for(Pier.SPOT + Pier.WAY * 5.0)
		await _wait(0.1)
		if Pier.on(player.position.x, player.position.z, -0.4):
			break
	_let_go()
	await _wait(0.5)
	_check(absf(player.position.y - Pier.TOP) < 0.06 and not player.swimming, "she can climb onto the pier (%.2f)" % player.position.y)

	# An alligator hisses at a swimmer, then comes after her.
	var mid := Terrain.POND + Pier.WAY * 4.0
	for g: Gator in _game.hunting.gators:
		g.position = Vector3(Terrain.POND.x, 0, Terrain.POND.y) + Vector3(-Pier.WAY.y, 0, Pier.WAY.x) * 11.0
	gator.position = Vector3(mid.x, 0, mid.y) + Vector3(Pier.WAY.x, 0, Pier.WAY.y) * 5.0
	gator._set_state(Gator.State.SWIM)
	gator.calm = 0.0
	_game.health = 100.0
	var hisses := _heard("gator_hiss")
	var growls := _heard("gator_growl")
	await _go(Vector3(mid.x, -0.5, mid.y))
	await _wait(0.4)
	_check(_heard("gator_hiss") > hisses and _game.health == 100.0, "an alligator hisses at her first")
	for i in 60:
		await _wait(0.1)
		if _game.health < 100.0:
			break
	_check(_game.health < 100.0 and _heard("gator_growl") > growls, "then it comes growling and bites")
	_game.health = 100.0
	_game.bleeding = 0.0

	# A rest by the fire.
	var seat: Vector3 = _game.campfire.position + Campfire.SEATS[0][0]
	var behind: Vector3 = seat + (seat - _game.campfire.position).slide(Vector3.UP).normalized() * 0.7
	for p in _game.scenery.pickups.duplicate():  # nothing lying about to pick up instead
		if is_instance_valid(p) and p.position.distance_to(behind) < 3.0:
			p.position.y -= 50.0
			p.position.x += 60.0
	await _wait(0.5)
	player.velocity = Vector3.ZERO  # still sliding from the bite
	await _go(_ground(behind.x, behind.z))
	await _wait(0.5)
	_check(_game._action == "sit", "there's a log to sit on (%s)" % _game._action)
	_game.energy = 40.0
	await _press(KEY_F)
	await _wait(1.2)
	_check(player.sitting and _game.held_kind() == "", "she sits down")
	var had: float = _game.energy
	await _wait(1.5)
	_check(_game.energy > had + 2.5, "and gets her energy back (%.1f)" % (_game.energy - had))
	await _shot("p3_sitting.png")
	var habits: Pastimes = player.body.pastimes
	_game.campfire.fuel = 90.0
	await _wait(0.3)
	var cold: bool = _game.weather.season() == "Winter"
	if habits.now == "":
		habits.start(habits._choose(player.body))
	_check(habits.now == ("warm" if cold else "smore"), "she makes s'mores by the fire (%s)" % habits.now)
	habits.winter = true
	_check(habits._choose(player.body) == "warm", "in winter she warms her hands instead")
	var bag: Array = _game.inventory.slots.duplicate(true)
	var bites := [0]
	habits.nibbled.connect(func() -> void: bites[0] += 1)
	habits.start("smore")
	habits.at = 5.0
	await _wait(0.5)
	_check(habits._stick.visible and habits._sweet.visible, "a marshmallow on a stick")
	habits.at = Pastimes.BITES[0] - 0.2
	await _wait(0.6)
	_check(bites[0] == 1 and not habits._stick.visible and habits._under.visible, "and she bites into it")
	_check(str(bag) == str(_game.inventory.slots), "which costs her nothing")
	await _press(KEY_F)
	await _wait(1.2)
	_check(not player.sitting and _game.held_kind() == "spear", "F gets her up")
	await _press(KEY_F)
	await _wait(1.8)
	if player.sitting:
		_head_for(Vector2(behind.x, behind.z) * 2.0)
		await _wait(1.0)
		_let_go()
		_check(not player.sitting, "and so does walking off")

	# Worn out.
	_game.energy = 50.0
	await _wait(2.0)
	var spent: float = 50.0 - _game.energy
	_check(spent > 0.05 and spent < 0.6, "energy goes very slowly (%.2f in 2 s)" % spent)
	Tuning.values["energy_drain"] = 10.0
	_game.energy = 50.0
	await _wait(2.0)
	_check(50.0 - _game.energy > spent * 6.0, "and the slider changes how fast")
	Tuning.values["energy_drain"] = 1.0
	_game.health = 100.0
	_game.energy = 0.0
	var dark := 0.0
	for i in 60:
		await _wait(0.1)
		_game.energy = 0.0
		dark = maxf(dark, _game.hud.vitals.shut)
	_check(_game.tired and player.tired and dark > 0.9, "worn out, the screen goes dark now and then (%.2f)" % dark)
	_check(_game.health > 99.0, "but it doesn't hurt her")
	Input.action_press("move_up")
	Input.action_press("run")
	await _wait(0.4)
	_check(not player.running, "and she can't run")
	_let_go()
	_game.energy = 60.0
	await _wait(0.2)
	_check(not _game.tired and _game.hud.vitals.shut < 0.95, "rested, she can again")

	# Hungry and thirsty.
	var belly := _heard("belly")
	var mouth := _heard("dry_mouth")
	_game.hunger = 36.0
	_game.thirst = 36.0
	await _wait(0.5)
	_check(_heard("belly") == belly and _heard("dry_mouth") == mouth, "above 35% she's quiet")
	_game.hunger = 34.0
	_game.thirst = 34.0
	await _wait(2.5)
	_check(_heard("belly") == belly + 1 and _heard("dry_mouth") == mouth + 1, "below it her stomach growls and her mouth is dry")
	_game.hunger = 100.0
	_game.thirst = 100.0

	# It's all there again after loading.
	_game.energy = 42.0
	_game.save_game()
	_game._leaving = true
	_game.free()
	await _wait(0.2)
	_game = load("res://main.tscn").instantiate()
	_game.land = _land()
	_game.weather.held = true
	root.add_child(_game)
	await _wait(1.0)
	_check(absf(_game.energy - 42.0) < 1.0 and Pier.built() and Land.number == 2000000777, "energy, the pier and the land are remembered (%.1f)" % _game.energy)


## A new game's own land, its lake and the alligators in it.
func _new_land() -> void:
	SaveGame.erase()
	await _open_land(2000004242)
	var first := _places()
	_check(Land.number == 2000004242 and Player.LIMIT == Land.LIMIT, "a new land is the big size")
	_check(Terrain.POND_RADIUS == Land.BIG_LAKE, "with the big lake")
	SaveGame.erase()
	await _open_land(2000000778)
	_check(_places()[0] != first[0] and _places()[2] != first[2], "another new game is laid out differently")
	SaveGame.erase()
	await _open_land(2000004242)
	_check(_places() == first, "the same number gives the same land")
	var h: Hunting = _game.hunting
	_check(h.gators.size() == 3 and h.gators.all(func(g: Gator) -> bool: return g._out(g._flat()) < 0.0), "three alligators float in the lake")
	_game.day.stopped = true
	_game.day.set_time(0.4)
	h.bear._calm = 900.0
	_empty(_game.inventory)
	# Somewhere on the bank with nothing in the way.
	var way := Vector2.INF
	for i in 48:
		var a := Vector2.from_angle(i * TAU / 48.0)
		var p := Terrain.POND + a * (Terrain.POND_RADIUS + 0.8)
		if h.can_stand(p.x, p.y, 0.9) and h.can_stand(p.x + a.x * 6.0, p.y + a.y * 6.0) and h.can_stand(p.x + a.x * 3.0, p.y + a.y * 3.0) and p.distance_to(Terrain.FALLS) > 9.0:
			way = a
			break
	_check(way != Vector2.INF, "there's room on the bank")
	var bank := Terrain.POND + way * (Terrain.POND_RADIUS + 0.8)
	var g: Gator = h.gators[0]
	var ready := func(out: float) -> void:
		for other in [h.gators[1], h.gators[2]]:
			other.position = Vector3(Terrain.POND.x - way.x * 6.0, 0, Terrain.POND.y - way.y * 6.0)
			other.calm = 900.0
		var p := Terrain.POND + way * (Terrain.POND_RADIUS + out)
		g.position = Vector3(p.x, 0, p.y)
		g._set_state(Gator.State.SWIM)
		g.angry = 0.0
		g.calm = 0.0
	# It warns, then bites.
	await _go(_ground(bank.x, bank.y))
	_game.health = 100.0
	ready.call(-3.6)
	await _wait(0.6)
	_check(g.state == Gator.State.WARN and _game.health == 100.0, "it warns first")
	_game._zoom = 0.6
	await _wait(0.5)
	await _shot("n1_warn.png")
	var bitten := false
	for i in 40:
		await _wait(0.1)
		if g.state == Gator.State.LUNGE and i % 3 == 0:
			await _shot("n2_lunge.png")
		if _game.health < 99.0:
			bitten = true
			break
	await _shot("n3_bite.png")
	_check(bitten and not _game.dead, "stay, and it bites (%d health left)" % _game.health)
	await _wait(2.0)
	_check(g.state in [Gator.State.BACK, Gator.State.SWIM], "then goes back to the lake")
	# Step back in time and nothing happens.
	_game.health = 100.0
	_game.bleeding = 0.0
	await _go(_ground(bank.x, bank.y))
	ready.call(-3.6)
	await _wait(0.6)
	var warned := g.state == Gator.State.WARN
	var far := bank + way * 6.0
	await _go(_ground(far.x, far.y))
	var furthest := -9.0
	for i in 30:
		await _wait(0.1)
		furthest = maxf(furthest, g._out(g._flat()))
	_check(warned and _game.health > 99.0 and furthest < Gator.ASHORE + 0.5, "step back from the water and it leaves you alone")
	# Hunting it.
	ready.call(-1.5)
	g.calm = 900.0
	var hits := 0
	while g.alive and hits < 20:
		h._catch(g, 1)
		hits += 1
	_check(hits == Gator.TOUGH, "it takes %d hits" % hits)
	await _wait(0.9)
	await _shot("n4_beaten.png")
	var left: Array = _game.scenery.pickups.filter(func(p) -> bool: return p.item in ["steak", "hide"])
	_check(left.size() >= 2 and left.all(func(p) -> bool: return Vector2(p.position.x, p.position.z).distance_to(Terrain.POND) > Terrain.POND_RADIUS - 1.2), "its meat and hide wash up at the edge (%d)" % left.size())
	await _collect_drops()
	_check(_game.inventory.count("steak") == 2 and _game.inventory.count("hide") == 2, "and can be picked up (%d, %d)" % [_game.inventory.count("steak"), _game.inventory.count("hide")])
	# One on the bank, then the ice.
	var sunny: Gator = h.gators[1]
	var lies := bank + way * 0.6
	sunny.position = _ground(lies.x, lies.y)
	sunny.rotation.y = atan2(-way.x, -way.y) + 0.7
	sunny._set_state(Gator.State.BASK)
	sunny._goal = lies
	sunny._rest = 60.0
	await _go(_ground(bank.x + way.x * 5.5, bank.y + way.y * 5.5))
	await _wait(1.5)
	_check(sunny._lying, "one lies in the sun on the bank")
	var cam := Camera3D.new()  # past the leaves
	root.add_child(cam)
	cam.global_position = sunny.position + Vector3(2.2, 1.5, 2.4).rotated(Vector3.UP, sunny.rotation.y)
	cam.look_at(sunny.position)
	cam.current = true
	await _shot("n5_bask.png")
	cam.free()
	_game._camera.current = true
	SaveGame.path = _folder.path_join("test_save.dat")
	_game.save_game()
	var spot: Vector3 = _game.player.position
	await _open_land(2000000099)
	_check(Land.number == 2000004242 and _places().slice(0, 8) == first.slice(0, 8) and _game.player.position.distance_to(spot) < 1.0, "a saved game comes back in its own land")
	_check(_game.hunting.gators.filter(func(a: Gator) -> bool: return a.alive).size() == 2, "with the beaten alligator still gone")
	_game.hunting.frozen = func() -> bool: return true
	await _wait(0.3)
	_check(not _game.hunting.gators.any(func(a: Gator) -> bool: return a.visible), "under the ice they sleep")
	# A world from when seasons were 5 days: day 3 of a game begun in winter, late in the evening.
	var old := {"time": 0.9, "began": 15, "weather": {"days": 17}}
	SaveGame._keep_season(old)
	var at: float = (old["weather"]["days"] + 0.9) / Tuning.num("season_days")
	_check(int(at) == 3 and absf(at - 3.58) < 0.11 and old["weather"]["days"] - old["began"] == 2, "a world from when seasons were shorter keeps its season and its day")


## The bigger map, deer, the bow and the bear.
func _wild(inv) -> void:
	var player = _game.player
	var hunt = _game.hunting
	var bear = hunt.bear
	_check(hunt.deer.size() >= 5, "deer live in the forest")
	for view in [["x_meadow", Scenery.MEADOW], ["x_den", Vector2(17.5, -14.0)], ["x_far_west", Vector2(-34.0, -8.0)],
			["x_far_south", Vector2(-4.0, 36.0)], ["x_stones", Vector2(-6.0, -57.0)], ["x_field", Vector2(-52.0, 14.0)], ["x_edge", Vector2(70.0, 20.0)], ["x_river_end", Vector2(-24.0, 29.0)], ["x_top", Vector2(-24.0, -28.0)]]:
		bear._calm = 30.0
		await _go(_ground(view[1].x, view[1].y))
		await _wait(1.0)
		await _shot(view[0] + ".png")
		_check(Vector2(player.position.x, player.position.z).distance_to(view[1]) < 1.0, "can stand at " + view[0])
	await _go(_ground(0.0, 78.0))
	Input.action_press("move_down")
	await _wait(1.5)
	Input.action_release("move_down")
	_check(Vector2(player.position.x, player.position.z).length() < Player.LIMIT + 0.2 and player.position.y > -3.0, "the edge of the forest holds")

	inv.add("stick", 10)
	inv.add("stone", 3)
	inv.add("wood", 2)
	inv.add("feather", 1)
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
	_check(deer.alive and deer.health == 3.0 and inv.count("arrow") == 3, "an arrow hurts a deer and is used up")
	await _shot("x_deer_hurt.png")
	for i in 3:
		hunt._catch(deer)
	_check(not deer.alive, "four hits bring a deer down")
	await _wait(0.8)
	await _collect_drops()
	_check(inv.count("venison") == 3 and inv.count("hide") == 1, "a deer leaves venison and a hide")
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

	Input.action_release("run")
	_game._aim_override = Vector3.INF


## The bear on its own.
func _bear(inv) -> void:
	var player = _game.player
	var hunt = _game.hunting
	var bear = hunt.bear
	inv.add("bow", 1)
	inv.add("stone", 2)
	await _hold("bow")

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
	_check(_game.health > 45.0 and _game.health < 55.0, "a bear bite takes half your health (%d left)" % _game.health)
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
	await _fight(inv, close)
	# Knocked out by the bear: nothing is lost.
	bear.come_back()
	bear._calm = 0.0
	_game.health = 5.0
	var wood: int = inv.count("stone") + inv.count("wood") + inv.count("arrow")
	await _wait(0.2)
	_game._bitten()
	_check(_game.dead, "a bite at low health knocks you out")
	await _wait(4.6)
	_check(not _game.dead and inv.count("stone") + inv.count("wood") + inv.count("arrow") == 0, "your materials stay where you fell")
	var bag: Array = _game.scenery.pickups.filter(func(p): return p.item == "bag")
	var held := 0
	for stack: Dictionary in (bag[0].contents if bag.size() == 1 else []):
		if stack["id"] in ["stone", "wood", "arrow"]:
			held += int(stack["count"])
	_check(held == wood, "in a bag to go back for")
	_check(player.position.distance_to(_game.CAMP_SPAWN) < 0.8, "back at camp")
	_game._aim_override = Vector3.INF


## Fighting back: it turns angry, follows far beyond its territory, gives up, returns when shot, and can be beaten.
func _fight(inv, close: Vector2) -> void:
	var bear = _game.hunting.bear
	inv.add("arrow", 20)
	var far: Vector2 = bear.mouth - bear.mouth.normalized() * 10.0 + Vector2(-14.0, -8.0)
	_game.health = 100.0
	bear._calm = 30.0
	await _go(_ground(far.x, far.y))
	var gap: float = bear._flat().distance_to(far)
	_check(gap > Bear.NOTICES, "shooting from outside its notice (%.1f m)" % gap)
	# Straight at it: trees between them are not what this checks.
	bear.struck()
	await _wait(0.2)
	_check(bear.angry and bear.state in [Bear.State.WARN, Bear.State.CHASE], "a hit makes it angry")
	await _wait(1.6)
	await _shot("x_bear_angry.png")
	_check(bear._flat().distance_to(far) < gap - 3.0, "and it comes after you")
	# Get right away from it.
	await _go(_ground(far.x - 45.0, far.y))
	await _wait(0.3)
	_check(bear.state == Bear.State.HOME and not bear.angry, "it goes home once you're far away")
	await _go(_ground(far.x, far.y))
	bear.struck()
	await _wait(0.2)
	_check(bear.angry, "and attacks again when shot again")
	# A real shot from close by.
	bear.position = _ground(close.x + 1.0, close.y - 1.0)
	await _go(_ground(close.x - 5.0, close.y + 4.0))
	var before: float = bear.health
	_game.health = 100.0
	for i in 12:
		if not bear.alive:
			break
		_game.health = 100.0
		_game._aim_override = bear.position
		_game._busy = 0.0
		_game.use_held()
		await _wait(0.75)
		if i == 1:
			await _shot("x_bear_bar.png")
	_check(before <= 6.5 and not bear.alive, "arrows bring the bear down (%.1f left)" % bear.health)
	await _wait(1.8)
	await _shot("x_bear_loot.png")
	await _collect_drops()
	_check(inv.count("steak") == 4 and inv.count("hide") == 2, "it leaves steaks and hides")
	_game._aim_override = Vector3.INF
	bear._gone = Tuning.num("bear_return")
	await _wait(0.2)
	_check(bear.alive and bear.visible and bear.health == Bear.TOUGH, "another bear moves in later")


## Puts down whatever is named, pointing at a spot.
func _build(id: String, at: Vector3) -> bool:
	var inv = _game.inventory
	if inv.count(id) == 0:
		inv.add(id, 1)
	for i in 8:
		if inv.id_at(i) == id:
			_game.hud.select(i)
	_game._aim_override = at
	await _wait(0.12)
	var before: int = _game.builder.structures.size()
	_game._busy = 0.0
	_game._place_structure()
	await _wait(0.35)
	if _game.builder.structures.size() == before:
		print("      not built: ", id, " - ", _game.builder.problem)
	return _game.builder.structures.size() == before + 1


## Moves bushes, trees, boulders and things lying about out of the way of a spot by the camp, whichever land this is.
func _clear_ground(x: float, z: float, far := 7.0) -> void:
	for it in _game.bushes + _game.scenery.harvestables + _game.scenery.pickups:
		if is_instance_valid(it) and Vector2(it.position.x, it.position.z).distance_to(Vector2(x, z)) < far:
			it.position += Vector3(60.0, -50.0, 0.0)


## A two-room cabin, a bed and a chest.
func _house(inv) -> void:
	var player = _game.player
	var b = _game.builder
	inv.add("wood", 40)
	inv.add("stick", 10)
	inv.add("stone", 2)
	inv.add("hide", 2)
	inv.add("fur", 2)
	await _go(Vector3(3.0, 0.2, 7.0))
	await _press(KEY_C)
	await _click(_game.hud._tabs["House"])
	await _wait(0.2)
	await _shot("h_menu.png")
	for id in ["floor", "wall", "door"]:
		await _click_recipe(id)
	await _click(_game.hud._tabs["Structures"])
	await _wait(0.2)
	await _shot("h_menu2.png")
	_craft_at_table("bed")
	await _click_recipe("chest")
	await _press(KEY_C)
	_check(inv.count("floor") == 1 and inv.count("door") == 1 and inv.count("bed") == 1 and inv.count("chest") == 1, "house pieces, a bed and a chest can be made")

	_check(not await _build("wall", player.position + Vector3(2.0, 0, 0)), "a wall needs a floor")
	# Somewhere flat with room for two floors.
	var spot := Vector3.INF
	for i in 4000:
		var a := i * 0.7
		var c := Vector2(cos(a), sin(a)) * (7.0 + i * 0.015)
		if not _clear_around(c, 4.6):  # quick to rule out, and the new lands have a lot of trees
			continue
		await _go_quick(_ground(c.x, c.y + 4.0))
		_game._yaw = 0.0
		inv.add("floor", 1) if inv.count("floor") == 0 else null
		b._turn = 0.0
		b.preview("floor", _ground(c.x, c.y))
		b._turn = 0.0
		b.preview("floor", _ground(c.x, c.y))
		if b.problem == "":
			spot = _ground(c.x, c.y)
			break
	_check(spot != Vector3.INF, "found room for a house")
	if spot == Vector3.INF:
		return
	_check(await _build("floor", spot), "a first floor goes down")
	var f = b.structures[0]
	var side: Vector3 = f.basis.x * Structure.CELL
	_game._aim_override = f.position + side * 0.8
	_check(await _build("floor", f.position + side * 0.8), "a second one snaps beside it")
	var g = b.structures[1]
	_check(g.position.distance_to(f.position + side) < 0.01, "exactly in line")
	var back: Vector3 = f.basis.z * -Structure.CELL / 2.0
	for piece in [["wall", f.position + back], ["window", g.position + back], ["wall", f.position - side / 2.0], ["window", g.position + side / 2.0],
			["door", f.position - back], ["wall", g.position - back]]:
		_check(await _build(piece[0], piece[1]), "a %s snaps on" % piece[0])
	await _shot("h_walls.png")
	_check(b.structures.slice(2).all(func(s): return absf(fposmod(s.rotation.y - f.rotation.y + 0.01, PI / 2.0)) < 0.05), "walls are square with the floor")
	_check(Structure.WALL > 2.2 and Structure.DOOR_TALL > 2.0, "walls and doors are taller than the camper")

	# In through the door.
	var out: Vector3 = f.position - back * 2.2
	await _go(Vector3(out.x, _ground(out.x, out.z).y + 0.1, out.z))
	var door = b.structures.filter(func(s): return s.kind == "door")[0]
	await _walk_to(f.position, 1.2)
	_check(not f.covers(player.position, -0.3), "a shut door keeps you out")
	for i in 3:  # a stick lying by the door may come first
		if not door.open:
			await _press(KEY_F)
			await _wait(0.5)
	_check(door.open, "F opens the door")
	var wood_steps := _heard("step_wood")
	await _walk_to(f.position, 1.6)
	print("      camper ", player.position, " floor ", f.position)
	_check(f.covers(player.position) and absf(player.position.y - f.position.y) < 0.06, "you can walk in and stand on the floor")
	_check(_heard("step_wood") > wood_steps, "the floor sounds like wood")
	await _shot("h_inside.png")
	_check(await _build("bed", g.position + Vector3(0.5, 0, 0)), "a bed goes indoors")
	await _go(f.position + Vector3(0.4, 0.05, 0.3))
	_check(await _build("chest", f.position + back * 0.7 - side * 0.3), "a chest goes indoors")
	_check(await _build("roof_slope", f.position), "a sloped roof goes on")
	_check(await _build("roof_slope", g.position), "and another")
	_check(b.indoors(player.position), "now it's indoors")
	await _wait(0.4)
	await _shot("h_roof_inside.png")
	var roofs: Array = b.structures.filter(func(s): return s.slot() == "roof")
	_check(roofs.all(func(s): return not s._body.visible) and not door._body.visible, "indoors, the roof and front walls are out of the way")
	var far_wall = b._at("edge", f.position + back)
	_check(far_wall._body.visible, "the far wall stays")
	# A candle on the wall lights the room after dark.
	_check(Items.CRAFT.any(func(r): return r["makes"] == "candle"), "candles can be made")
	_check(await _build("candle", f.position + back * 0.9 + side * 0.2), "a candle goes on the wall")
	var candle = b.structures.back()
	_check(candle.position.y > f.position.y + 1.2 and b.hung_on(candle) == far_wall, "up on the far wall")
	_check(candle.basis.z.dot(-back.normalized()) > 0.99, "facing into the room")
	_check(not await _build("candle", candle.position), "two don't go in the same place")
	inv.remove("candle", 1)
	_check(b.stuck(far_wall) != "", "the wall can't go while a candle hangs on it")
	var by_day: float = _game.day.time
	await _wait(1.2)
	await _shot("h_candle_day.png")
	_game.day.set_time(0.85)
	await _wait(0.6)
	_check(candle._candle._light.light_energy > 1.2, "and it shines at night")
	await _shot("h_candle.png")
	_game._zoom = 0.45
	await _wait(1.0)
	await _shot("h_candle_near.png")
	_game._zoom = 1.0
	_game.day.set_time(by_day)
	_game.turn_view(-_game._yaw)
	await _wait(0.3)
	Input.action_press("camera_left")
	await _wait(1.4)
	Input.action_release("camera_left")
	await _wait(0.4)
	_check(absf(_game._yaw) > 2.0, "Q turns the camera (%.1f)" % _game._yaw)
	_check(not far_wall._body.visible and door._body.visible, "and the walls swap over")
	await _shot("h_turned.png")
	var turned: float = _game._yaw
	Input.action_press("camera_right")
	await _wait(0.5)
	Input.action_release("camera_right")
	await _wait(0.4)
	_check(angle_difference(turned, _game._yaw) < -0.5, "E turns it back")
	_game.turn_view(-_game._yaw)
	await _wait(0.5)
	await _press(KEY_F)
	await _wait(0.3)
	if not _game.hud.chest_open():
		_game.hud.open_chest(b.structures.filter(func(s): return s.kind == "chest")[0].items)
	var steaks_at := -1
	inv.add("steak", 5)
	for i in inv.slots.size():
		if inv.slots[i].get("id", "") == "steak":
			steaks_at = i
	await _wait(0.2)
	await _click(_game.hud._slots.filter(func(s): return s.index == steaks_at and s.is_visible_in_tree()).back())
	await _shot("h_chest.png")
	var chest = b.structures.filter(func(s): return s.kind == "chest")[0]
	_check(inv.count("steak") == 0 and chest.items.any(func(s): return s.get("id", "") == "steak" and s["count"] == 5), "a click puts things in the chest")
	_check(b.stuck(chest) != "", "a full chest can't be packed up")
	_game.hud.send_across(100 + chest.items.find_custom(func(s): return s.get("id", "") == "steak"))
	_check(inv.count("steak") == 5 and chest.is_empty(), "and it comes back out")
	# Crafting from the chest.
	chest.items[0] = {"id": "stone", "count": 4}
	chest.items[1] = {"id": "stick", "count": 9}
	inv.remove("stone", inv.count("stone"))
	inv.remove("stick", inv.count("stick"))
	inv.add("stick", 1)
	inv.add("feather", 1)
	_game.hud.close_menus()
	await _press(KEY_C)
	await _click(_game.hud._tabs["Weapons"])
	await _wait(0.2)
	await _shot("h_craft_chest.png")
	await _click_recipe("arrow")
	_check(inv.count("arrow") == 4 and inv.count("stick") == 0 and chest.items[0]["count"] == 3 and chest.items[1]["count"] == 8, "crafting uses the backpack first, then the chest")
	await _press(KEY_C)
	var stay: Vector3 = player.position
	await _go(_ground(stay.x + 24.0, stay.z))
	_check(inv.in_reach("stone") == 0, "a chest far away doesn't count")
	await _go(stay)
	chest.items[0] = {}
	chest.items[1] = {}
	inv.add("stone", 3)
	inv.add("stick", 8)
	_check(b.stuck(f) != "", "a floor with walls on it stays put")

	# From outside.
	await _go(Vector3(out.x, _ground(out.x, out.z).y + 0.1, out.z) + f.basis.z * 2.5)
	_game.hud.select(7)
	await _wait(0.5)
	await _shot("h_outside.png")

	# Asleep, awake: the bed is where you come back to.
	_game._pass_out()
	await _wait(4.8)
	_check(not _game.dead and g.covers(player.position, 0.6) or f.covers(player.position), "you wake up by the bed")
	await _shot("h_wake.png")

	# Making room: a tree with its stump, and a bush.
	var tree = _game.scenery.harvestables.filter(func(h): return h.kind == "tree" and h.alive and Vector2(h.position.x, h.position.z).length() < 25.0)[2]
	var where: Vector3 = tree.position
	var many: int = _game.scenery.harvestables.size()
	for i in 3:
		tree.hit()
	await _wait(1.2)
	await _go(where + Vector3(0.9, 0.3, 0))
	_game.hud.select(7)
	await _collect_drops()
	await _go(where + Vector3(0.9, 0.3, 0))
	await _shot("h_stump.png")
	_game._busy = 0.0
	await _press(KEY_X)
	await _wait(0.3)
	_check(_game.scenery.harvestables.size() == many - 1, "X removes a stump for good")
	var bush = _game.bushes[1]
	var bush_at: Vector3 = bush.position
	await _go(bush_at + Vector3(0, 0.3, 1.0))
	await _wait(0.4)
	await _shot("h_bush.png")
	var bush_count: int = _game.bushes.size()
	_game._busy = 0.0
	await _press(KEY_X)
	await _wait(0.3)
	_check(_game.bushes.size() == bush_count - 1, "X removes a bush for good")
	var stick = _game.scenery.pickups.filter(func(p): return not p.once and p.ready_to_take)[0]
	var hidden: int = _game.scenery._hidden.size()
	var over = b._add("floor", stick.position + Vector3(0, 0.3, 0), 0.0)
	_check(not stick.ready_to_take, "a floor clears the sticks under it")
	stick.regrow()
	_check(not stick.ready_to_take, "and none grow back through it")
	_check(_game.scenery._hidden.size() > hidden, "the grass under it is hidden (%d tufts)" % _game.scenery._hidden.size())
	b.pack_up(over)
	_check(_game.scenery._hidden.size() == hidden, "and comes back")
	stick.regrow()
	_check(stick.ready_to_take, "they return once it's packed up")

	var row := Vector3(f.position.x, 0, f.position.z)
	await _hillside()
	# A flat roof and a sloped one on their own, side by side.
	for s in b.structures.duplicate():
		b.pack_up(s)
	var kinds := ["roof_flat", "roof_slope"]
	for i in kinds.size():
		var at := row + Vector3(i * 3.4 - 1.7, 0, -2.0)
		at.y = _ground(at.x, at.z).y + 0.4
		b._add("floor", at, 0.0)
		b._add("wall", at + Vector3(0, 0, 1.25), 0.0)
		b._add(kinds[i], at, 0.0)
	await _go(Vector3(row.x, _ground(row.x, row.z + 4.0).y + 0.2, row.z + 4.0))
	_game._zoom = 1.45
	await _wait(1.0)
	await _shot("h_roofs.png")
	await _l_house(row)
	_game._aim_override = Vector3.INF


## Over both logs beside the fire, walking and running, from either side and along them.
func _over_logs() -> void:
	var player = _game.player
	var fire: Vector3 = _game.campfire.position
	for seat in Campfire.SEATS:
		var middle: Vector3 = fire + seat[0] * Vector3(1, 0, 1)
		var out := (middle - fire).normalized()
		var along := Vector3.RIGHT.rotated(Vector3.UP, seat[1])
		for run in [false, true]:
			# From outside to beside the fire, then back out again.
			await _go(middle + out * 1.8 + along * 0.4 + Vector3(0, 0.1, 0))
			for inward in [true, false]:
				var to: Vector3 = middle + along * 0.4 + out * (-0.75 if inward else 1.8)
				var highest := 0.0
				var shot := false
				var t := 0.0
				while t < 3.0 and Vector2(player.position.x - to.x, player.position.z - to.z).length() > 0.3:
					_head_for(Vector2(to.x, to.z))
					if run:
						Input.action_press("run")
					await physics_frame
					t += 1.0 / 60.0
					highest = maxf(highest, player.position.y - fire.y)
					if highest > 0.42 and not shot:
						shot = true
						_check(not player.indoors(), "a log isn't a house")
						if not run and inward:
							await _shot("log.png")
				_let_go()
				_check(t < (1.8 if run else 2.6), "she %s over a log (%.1f s)" % ["runs" if run else "walks", t])
				_check(highest > 0.3 and highest < 0.6, "stepping up onto it (%.2f m)" % highest)
				await _wait(0.4)
				_check(player.position.y - fire.y < 0.12, "and down again")
	await _go(fire + Campfire.SEATS[0][0] * 1.35)
	await _wait(0.3)
	await _press(KEY_F)
	await _wait(1.0)
	_check(player.sitting, "she can still sit on one")


## The bear follows her through a river when it's angry.
func _bear_wades() -> void:
	var hunt = _game.hunting
	var land = hunt.terrain
	for pack in hunt.packs:
		pack._leave()
	var found := []
	for path in [land.outflow, land.inflow]:
		for i in range(1, path.size() - 1):
			var p: Vector2 = path[i]
			var side: Vector2 = (path[i + 1] - path[i - 1]).normalized().orthogonal()
			if found.is_empty() and p.length() > 34.0 and p.length() < Player.LIMIT - 14.0 \
					and range(-14, 15).all(func(k): return hunt.can_stand(p.x + side.x * k * 0.5, p.y + side.y * k * 0.5, 0.65, true)):
				found = [p, side]
	_check(not found.is_empty(), "there's a clear bit of river")
	if found.is_empty():
		return
	var mid: Vector2 = found[0]
	var over: Vector2 = found[1]
	var bear = hunt.bear
	_game.health = 100.0
	await _go(_ground(mid.x - over.x * 5.0, mid.y - over.y * 5.0))
	bear.position = _ground(mid.x + over.x * 6.0, mid.y + over.y * 6.0)
	bear.angry = true
	bear._calm = 0.0
	bear._set_state(Bear.State.CHASE)
	var wet := false
	var t := 0.0
	while t < 9.0 and _game.health >= 100.0:
		await _wait(0.05)
		t += 0.05
		if bear.in_water() and not wet:
			wet = true
			await _shot("bear_wades.png")
	_check(wet, "the bear wades the river")
	_check(_game.health < 100.0, "and gets her on the other side (after %.1f s)" % t)
	bear._give_up(60.0)
	t = 0.0
	while t < 12.0 and (bear._flat() - mid).dot(over) < 3.0:
		await _wait(0.1)
		t += 0.1
	_check((bear._flat() - mid).dot(over) >= 3.0, "and wades back on its way home (%.1f s)" % t)


## Wolves come after her through a river, and go home through it again.
func _wolves_wade() -> void:
	var hunt = _game.hunting
	var player = _game.player
	var land = hunt.terrain
	hunt.bear._calm = 900.0
	# A straight bit of river far out, clear on both banks.
	var mid := Vector2.INF
	var over := Vector2.ZERO
	for path in [land.outflow, land.inflow]:
		for i in range(1, path.size() - 1):
			var p: Vector2 = path[i]
			var side: Vector2 = (path[i + 1] - path[i - 1]).normalized().orthogonal()
			if mid != Vector2.INF or not hunt.is_wild(p, 12.0) or p.length() > Player.LIMIT - 14.0:
				continue
			var clear := true
			for k in range(-14, 15):
				var q := p + side * k * 0.5
				if not hunt.can_stand(q.x, q.y, 0.4, true):
					clear = false
			if clear:
				mid = p
				over = side
	_check(mid != Vector2.INF, "there's a clear bit of river in the wild")
	if mid == Vector2.INF:
		return
	var pack = hunt.packs[1]
	for other in hunt.packs:
		if other != pack:
			other._leave()
	pack.settle(mid + over * 6.0)
	pack.calm = 60.0
	_game.health = 100.0
	var me := mid - over * 5.0
	await _go(_ground(me.x, me.y))
	pack.anger()
	var wet := {}
	var shot := false
	var stuck := 0.0
	var t := 0.0
	while t < 12.0 and _game.health >= 100.0:
		await _wait(0.05)
		t += 0.05
		for w in pack.wolves:
			if w.in_water():
				wet[w] = true
				stuck = maxf(stuck, land.river_at(w.position.x, w.position.z).y - w.position.y)
				if not shot:
					shot = true
					await _shot("wade.png")
	_check(wet.size() == pack.wolves.size(), "the whole pack wades the river (%d of %d)" % [wet.size(), pack.wolves.size()])
	_check(stuck < 0.6, "it's no deeper than their legs (%.2f m)" % stuck)
	_check(_game.health < 100.0, "and gets her on the other side (after %.1f s)" % t)
	pack.give_up(60.0)
	await _wait(9.0)
	_check(pack.wolves.all(func(w): return (w.flat() - mid).dot(over) > 1.0 and not w.in_water()), "they wade home again and don't stay in the water")
	var lake: Vector2 = Terrain.POND
	_check(not hunt.can_stand(lake.x, lake.y, 0.4, true), "the lake still stops them")


## Straight through a berry bush: it gives way, slows her a little and springs back.
func _bush_walk() -> void:
	var player = _game.player
	# One with nothing else beside it.
	var free: Array = _game.bushes.filter(func(b): return _game.bushes.all(func(o): return o == b or _game.builder._flat(o.position, b.position) > 4.0) \
			and _game.scenery.harvestables.all(func(h): return _game.builder._flat(h.position, b.position) > 4.0) and _game.builder._flat(_game.campfire.position, b.position) > 5.0)
	_check(not free.is_empty(), "a bush stands on its own")
	if free.is_empty():
		return
	var bush = free[0]
	_game._yaw = 0.0
	_game._zoom = 0.7
	for run in [false, true]:
		await _go(_ground(bush.position.x - 2.6, bush.position.z))
		var rustles := _heard("bush")
		var quick := 0.0
		var slow := INF
		var bent := 0.0
		var shot := false
		var t := 0.0
		while player.position.x < bush.position.x + 1.8 and t < 6.0:
			_head_for(Vector2(bush.position.x + 3.0, bush.position.z))
			if run:
				Input.action_press("run")
			await physics_frame
			t += 1.0 / 60.0
			var v := Vector2(player.velocity.x, player.velocity.z).length()
			if absf(player.position.x - bush.position.x) < 0.2:
				slow = minf(slow, v)
				if not shot:
					shot = true
					await _shot("b_through_%s.png" % ("run" if run else "walk"))
			else:
				quick = maxf(quick, v)
			bent = maxf(bent, bush._leaves.rotation.length())
		_let_go()
		_check(player.position.x > bush.position.x + 1.7 and absf(player.position.z - bush.position.z) < 0.4, "she %s straight through a bush" % ("runs" if run else "walks"))
		_check(slow < quick * 0.8 and slow > quick * 0.6, "it slows her a little (%.1f, then %.1f m a second)" % [quick, slow])
		_check(bent > 0.15 and bent < 0.8, "the branches bend (%.2f)" % bent)
		if _game.sounds.has("bush"):
			_check(_heard("bush") > rustles, "it rustles (%d)" % (_heard("bush") - rustles))
		await _wait(1.6)
		_check(bush._leaves.rotation == Vector3.ZERO and player.tangled == 0.0, "and it springs back up")
	await _go(bush.position + Vector3(0.0, 0.2, 0.0))
	var had: int = _game.inventory.count("berries")
	await _press(KEY_F)
	await _wait(0.6)
	_check(_game.inventory.count("berries") == had + 3, "berries can be picked from inside it")


## Roofs shape themselves to the house: flat on top where it's wide, sealed all round, pointed or sloped at the ends.
func _roof_gap() -> void:
	var b = _game.builder
	for s in b.structures.duplicate():
		b.pack_up(s)
	var c := Structure.CELL
	# Open ground near camp.
	var at := Vector3.INF
	for i in 6000:
		var v := Vector2(cos(i * 0.7), sin(i * 0.7)) * (9.0 + i * 0.015)
		if b._bad_place(_ground(v.x, v.y)) == "" and _game._terrain.pond_distance(v.x, v.y) > Terrain.POND_RADIUS + 7.0 and not _game._terrain.in_river(v.x, v.y, 7.0) and _clear_around(v, 5.4):
			at = _ground(v.x, v.y) + Vector3(0, 0.3, 0)
			break
	_check(at != Vector3.INF, "found room for a big house")
	if at == Vector3.INF:
		return
	for x in [-1, 0, 1]:
		for z in [-1, 0, 1]:
			b._add("floor", at + Vector3(x, 0, z) * c, 0.0)
	for i in 4:
		var turn := i * PI / 2.0
		for k in [-1, 0, 1]:
			b._add("window" if k == 0 else "wall", at + Vector3(k * c, 0, c * 1.5).rotated(Vector3.UP, turn), turn)
	for x in [-1, 0, 1]:
		for z in [-1, 0, 1]:
			if x != 0 or z != 0:
				b._add("roof_slope", at + Vector3(x, 0, z) * c, 0.0)
	_game._yaw = 0.0
	_game._zoom = 1.3
	await _go(_ground(at.x - 2.5, at.z + 5.2) + Vector3(0, 0.2, 0))
	await _wait(0.8)
	await _shot("r_gap.png")
	_check(await _build("roof_slope", at), "the last square goes in the middle")
	_game.inventory.remove("roof_slope", 9)
	_game._aim_override = Vector3.INF
	await _wait(0.4)
	var middle: Structure = b._at("roof", at)
	_check(middle != null and middle.roof["high"].all(func(h: float) -> bool: return h == 1.0), "a wide house is flat on top")
	var south: Structure = b._at("roof", at + Vector3(0, 0, c))
	var corner: Structure = b._at("roof", at + Vector3(c, 0, c))
	_check(south.roof["high"] == [1.0, 1.0, 1.0, 0.5, 0.5, 0.5, 0.0, 0.0, 0.0], "its sides slope down to the walls")
	_check(corner.roof["high"] == [1.0, 0.5, 0.0, 0.5, 0.5, 0.0, 0.0, 0.0, 0.0], "and the corners come down both ways")
	await _shot("r_hip.png")
	b.switch_end(south, 0)
	_check([-1, 0, 1].all(func(x: int) -> bool: return b._at("roof", at + Vector3(x * c, 0, c)).roof["gable"] == 1), "an end changes all the way across")
	_check(south.roof["high"] == [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], "and runs straight out to it")
	await _wait(0.4)
	await _shot("r_pointed.png")
	b.switch_end(south, 0)
	_check(south.ends == 0 and south.roof["gable"] == 0, "and changes back")
	# Holding a roof and pointing at the end of one, R changes that end.
	var spot := south.position + Vector3(0, 0, 0.9)
	b.sight = Vector3.ZERO
	b.preview("roof_slope", spot)
	_check(b._edit == south and b._edit_side == 0 and "pointed" in b.problem, "pointing at an end offers to change it (%s)" % b.problem)
	b.turn()
	_check(south.roof["gable"] == 1, "R makes it pointed")
	b.preview("", Vector3.ZERO)
	_game.save_game()
	var saved: Array = SaveGame._read(SaveGame.path)["built"].filter(func(s): return s[3].get("ends", 0) == 1)
	_check(saved.size() == 3, "pointed ends are saved (%d)" % saved.size())
	# Taking one square off the roof: the ones round it come down to the hole.
	b.pack_up(middle)
	await _wait(0.2)
	_check(b._at("roof", at + Vector3(c, 0, 0)).roof["high"] == [0.0, 0.5, 0.0, 0.0, 0.5, 0.0, 0.0, 0.5, 0.0], "a missing square leaves eaves round it, and no logs indoors")
	# A flat roof stays flat, and the slopes come down to meet it.
	_check(await _build("roof_flat", at), "a flat roof goes in the hole")
	_game.inventory.remove("roof_flat", 9)
	_game._aim_override = Vector3.INF
	await _wait(0.4)
	_check(b._at("roof", at + Vector3(c, 0, 0)).roof["flat"] == 8, "the roof beside knows it's flat there")
	# Roofs of the old sorts, some built higher up, take the new shape.
	for s in b.structures.duplicate():
		b.pack_up(s)
	await _wait(0.1)
	b.restore("floor", at, 0.0, {})
	b.restore("floor", at + Vector3(c, 0, 0), 0.0, {})
	b.restore("roof_peak", at + Vector3(0, Structure.RISE, 0), PI / 2.0, {})
	b.restore("roof_corner", at + Vector3(c, 0, 0), PI, {})
	await _wait(0.2)
	var old: Array = b.structures.filter(func(s): return s.slot() == "roof")
	_check(old.size() == 2 and old.all(func(s): return s.kind == "roof_slope" and absf(s.position.y - at.y) < 0.02), "old roofs become the new one, on the walls")
	var bag := {"slots": [{"id": "roof_inner", "count": 3}], "dropped": [["roof_point", 1]]}
	SaveGame._new_roofs(bag)
	_check(bag["slots"][0]["id"] == "roof_slope" and bag["dropped"][0][0] == "roof_slope", "and so do ones still carried")
	_game._aim_override = Vector3.INF


## A house shaped like an L: the roof closes over the inside corner, and furniture goes exactly where you point.
func _l_house(at: Vector3) -> void:
	var b = _game.builder
	for s in b.structures.duplicate():
		b.pack_up(s)
	await _wait(0.1)
	at = _ground(at.x, at.z) + Vector3(0, 0.3, 0)
	var c := Structure.CELL
	var side := Vector3(c, 0, 0)
	var near := Vector3(0, 0, c)
	var a = b._add("floor", at, 0.0)
	var corner = b._add("floor", at + side, 0.0)
	var wing = b._add("floor", at + side + near, 0.0)
	for w in [[Vector3(0, 0, -c / 2), 0.0], [Vector3(c, 0, -c / 2), 0.0], [Vector3(-c / 2, 0, 0), PI / 2], [Vector3(c * 1.5, 0, 0), PI / 2],
			[Vector3(c * 1.5, 0, c), PI / 2], [Vector3(c, 0, c * 1.5), 0.0], [Vector3(0, 0, c / 2), 0.0], [Vector3(c / 2, 0, c), PI / 2]]:
		b._add("wall", at + w[0], w[1])
	b._add("roof_slope", a.position, 0.0)
	b._add("roof_slope", wing.position, 0.0)
	await _go(at + Vector3(-1.0, 0.2, 4.6))
	_check(await _build("roof_slope", corner.position), "the corner's roof goes on")
	await _wait(0.2)
	var valley = b._at("roof", corner.position)
	_check(valley != null and valley.roof["around"] & 9 == 9 and valley.roof["high"][4] == 0.5, "and fits itself to the roofs beside it")
	_game._zoom = 1.0
	await _wait(0.8)
	await _shot("h_l_roof.png")
	b.pack_up(valley)
	for other in [wing, a]:
		b.pack_up(b._at("roof", other.position))

	# Furniture.
	await _go(wing.position + Vector3(0.6, 0.1, 0.8))
	b.preview("", Vector3.ZERO)
	var where := func(kind: String, aim: Vector3) -> Vector3:
		b.preview(kind, aim)
		return b._ghost.position
	var p: Vector3 = where.call("bed", at + Vector3(c / 2, 0, -0.1))
	_check(b.problem == "" and p.distance_to(at + Vector3(c / 2, 0, -0.1)) < 0.02, "a bed can stand across two floors, right where you point")
	p = where.call("bed", at + Vector3(0.3, 0, -1.2))
	_check(b.problem == "" and absf(p.x - at.x - 0.3) < 0.01 and absf(p.z - (at.z - c / 2 + 0.15 + 1.0)) < 0.01, "against a wall it touches the wall and doesn't slide sideways")
	p = where.call("bed", at + Vector3(1.2, 0, -1.2))
	_check(absf(p.x - at.x - 1.2) < 0.01, "not even at the end of the wall")
	b.turn()
	p = where.call("bed", at + Vector3(-1.2, 0, -1.2))
	_check(b.problem == "" and absf(p.x - (at.x - c / 2 + 1.15)) < 0.01 and absf(p.z - (at.z - c / 2 + 0.70)) < 0.01, "R turns it, and it tucks into the corner")
	var bed = b.place()
	await _wait(0.4)
	p = where.call("chest", bed.position + Vector3(0, 0, 0.5))
	_check(b.problem == "" and absf(p.z - (bed.position.z + 0.55 + 0.35)) < 0.01, "a chest goes right up against the bed, with no gap")
	b.turn(true)
	where.call("chest", corner.position)
	_check(b.problem == "" and absf(b._ghost.rotation.y - PI / 12) < 0.01, "Shift and R turns it a little")
	b.turn()
	where.call("chest", corner.position)
	_check(absf(b._ghost.rotation.y - PI / 2) < 0.01, "and R squares it up again")
	# Nowhere does it end up in a wall, off the floor or in other furniture without saying so.
	var bad := 0
	var fits := 0
	var slowest := 0
	for i in 400:
		var aim := at + Vector3(randf_range(-1.2, 3.7), 0, randf_range(-1.2, 3.7))
		if b.floor_under(aim) == null:
			continue
		b._twist = (i % 24) * PI / 12
		var kind: String = ["bed", "chest", "worktable", "furnace", "bench"][i / 80]
		if b._ghost == null or b._ghost.kind != kind:
			b.preview(kind, aim)  # making the shape the first time doesn't count
			b._twist = (i % 24) * PI / 12
		var began := Time.get_ticks_usec()
		b.preview(kind, aim)
		slowest = maxi(slowest, Time.get_ticks_usec() - began)
		if b.problem != "":
			continue
		fits += 1
		var half: Vector2 = Structure.KINDS[b._ghost.kind]["half"]
		for x in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				var spot: Vector3 = b._ghost.position + b._ghost.basis * Vector3(x * half.x, 0, z * half.y)
				var inside_bed: Vector2 = bed.inside(spot).abs()
				if b.floor_under(spot) == null or (inside_bed.x < 0.53 and inside_bed.y < 0.98):
					bad += 1
				for w in b._of("edge"):
					var off: Vector2 = w.inside(spot).abs()
					if off.x < c / 2 and off.y < 0.13:
						bad += 1
	print("      %d of the tries fit, slowest %d us" % [fits, slowest])
	_check(slowest < 8000, "and working it out is quick")
	_check(bad == 0 and fits > 150, "furniture never ends up in a wall, off the floor or in other furniture (%d)" % bad)
	b._twist = 0.0
	p = where.call("chest", at + Vector3(c / 2, 0, 0.5))
	b.place()
	await _wait(0.4)
	_check(b.stuck(corner) != "" and b.stuck(a) != "", "neither floor under it can be packed up")
	b.preview("wall", at + Vector3(c / 2, 0, 0))
	b.preview("wall", at + Vector3(c / 2, 0, 0))
	_check(b.problem != "", "and no wall can be built through it")
	b.preview("", Vector3.ZERO)
	var wake: Vector3 = b.wake_spot(bed)
	_check(b.floor_under(wake) != null, "you wake up on the floor beside the bed")
	await _shot("h_l_inside.png")


## A long floor on the steepest open ground there is: always level, nothing pokes through, and you can walk on.
func _hillside() -> void:
	var b = _game.builder
	var land = _game._terrain
	for s in b.structures.duplicate():
		b.pack_up(s)
	await _wait(0.1)
	var best := Vector2.INF
	var steepest := 0.0
	for i in 1500:
		var a := i * 2.4
		var c := Vector2(cos(a), sin(a)) * (12.0 + i * 0.035)
		if c.distance_to(Scenery.DEN) < 32.0 or c.distance_to(Terrain.FALLS) < 16.0 or land.river_at(c.x, c.y).x < 11.0 or not _clear_around(c, 3.6):
			continue
		var slope: float = absf(land.height(c.x + 2.0, c.y) - land.height(c.x - 2.0, c.y))
		if slope > steepest:
			steepest = slope
			best = c
	print("      hillside ", best, " rises ", steepest, " over 4 m")
	var natural: float = land.height(best.x + 3.0, best.y)
	await _go(_ground(best.x - 3.2, best.y + 3.0))
	_game._yaw = 0.0
	await _wait(0.3)
	await _shot("h_hill_before.png")
	inv_floor()
	b.preview("wall", _ground(best.x, best.y))
	b._turn = 0.0
	_check(await _build("floor", _ground(best.x, best.y)), "a floor goes on a hillside")
	if b.structures.is_empty():
		return
	var f = b.structures[0]
	for step in [1, -1, 2]:
		var at: Vector3 = f.position + f.basis.x * Structure.CELL * step
		b._add("floor", at, f.rotation.y)
	b._add("wall", f.position - f.basis.z * 1.25, f.rotation.y)
	b._add("door", f.position + f.basis.z * 1.25, f.rotation.y)
	await _wait(0.4)
	var worst := -INF
	var gap := 0.0
	for s in b.structures:
		if s.kind != "floor":
			continue
		for i in 49:
			var p: Vector3 = s.position + s.basis * Vector3((i % 7 - 3) * 0.41, 0, (i / 7 - 3) * 0.41)
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p - Vector3(0, 6, 0))
			ray.exclude = [_game.player.get_rid()]
			var hit: Dictionary = _game.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and land.is_ancestor_of(hit["collider"]):
				worst = maxf(worst, hit["position"].y - s.position.y)
				gap = maxf(gap, s.position.y - hit["position"].y)
	_check(worst < -0.02 and gap < 0.5, "no ground shows through the floors (%.2f below)" % -worst)
	await _shot("h_hill_after.png")
	var out: Vector3 = f.position + f.basis.z * 2.6
	await _go(Vector3(out.x, _ground(out.x, out.z).y + 0.2, out.z))
	_check(absf(_ground(out.x, out.z).y - f.position.y) < 0.9, "the door can be reached from outside")
	for s in b.structures.duplicate():
		b.pack_up(s)
	await _wait(0.2)
	_check(absf(land.height(best.x + 3.0, best.y) - natural) < 0.01, "the hill comes back when it's packed up")


func inv_floor() -> void:
	if _game.inventory.count("floor") == 0:
		_game.inventory.add("floor", 1)


func _go_quick(at: Vector3) -> void:
	_game.player.position = at


func _clear_around(c: Vector2, r: float) -> bool:
	for h in _game.scenery.harvestables:
		if Vector2(h.position.x, h.position.z).distance_to(c) < r:
			return false
	return c.length() > r + 1.0 and _game.scenery.landmarks.all(func(m): return Vector2(m.position.x, m.position.z).distance_to(c) > r + 1.0) and _game.bushes.all(func(b): return Vector2(b.position.x, b.position.z).distance_to(c) > r) \
			and _game._terrain.pond_distance(c.x, c.y) > maxf(7.0, Terrain.POND_RADIUS + 2.5) + r and _game._terrain.river_at(c.x, c.y).x > r + 2.0


## The nearest place to camp with nothing within `r` metres, in whichever land this is.
func _open_ground(r: float) -> Vector3:
	for i in 6000:
		var c := Vector2(cos(i * 0.7), sin(i * 0.7)) * (r + 1.1 + i * 0.015)
		if _clear_around(c, r) and _game.builder._bad_place(_ground(c.x, c.y)) == "" and _game.builder.structures.all(func(s): return Vector2(s.position.x, s.position.z).distance_to(c) > r + 1.5):
			return _ground(c.x, c.y)
	_check(false, "there's open ground somewhere")
	return _ground(0.0, 0.0)


## Walks with the keys, whichever way the camera faces.
func _walk_to(at: Vector3, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		var d: Vector3 = at - _game.player.position
		d.y = 0.0
		var flat := Vector2(d.x, d.z).rotated(_game._yaw)
		for pair in [["move_right", flat.x > 0.25], ["move_left", flat.x < -0.25], ["move_down", flat.y > 0.25], ["move_up", flat.y < -0.25]]:
			if pair[1]:
				Input.action_press(pair[0])
			else:
				Input.action_release(pair[0])
		await _wait(0.05)
		t += 0.05
	for key in ["move_right", "move_left", "move_down", "move_up"]:
		Input.action_release(key)


## Saving, coming back to a saved game, and starting over.
func _saving(inv) -> void:
	_game.builder._add("floor", _ground(-6.0, 7.0) + Vector3(0, 0.3, 0), 0.0)
	var box = _game.builder._add("chest", _ground(-6.0, 7.0) + Vector3(0, 0.3, 0), 0.0)
	box.items[3] = {"id": "steak", "count": 4}
	_game.hunting.bear.restore_gone(50.0)
	inv.add("axe", 1, 23)
	inv.add("wood", 9)
	inv.add("arrow", 7)
	inv.add("tent", 1)
	inv.add("berries", 5)
	var open := _open_ground(3.5)
	await _go(open + Vector3(0, 0, 3.0))
	await _hold("tent")
	_game._aim_override = open
	await _wait(0.2)
	await _press(KEY_F)
	await _wait(0.6)
	_game._aim_override = Vector3.INF
	_check(_game.builder.structures.size() == 3, "a tent is up")
	var tent_at: Vector3 = _game.builder.structures[2].position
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
	_game.campfire.pot.waiting.assign(["cooked_fish", "stew"])
	_game.campfire.pot.ready = {"cooked_steak": 3}
	_game.scenery.drop_bag([{"id": "pelt", "count": 2}], 5.0, 12.0)
	await _go(_ground(12.0, 9.0))
	var gone_tree = _game.scenery.harvestables[_game.scenery.harvestables.size() - 1]
	var gone_at: String = SaveGame._spot(gone_tree)
	_game.scenery.remove(gone_tree)
	_game.clear_bush(_game.bushes[3])
	var bush_count: int = _game.bushes.size()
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
	_check(inv.slots[inv.best_of("axe")].get("wear", 0) == 23, "and the axe is as worn as it was")
	var saved_bags: Array = _game.scenery.pickups.filter(func(p): return p.item == "bag")
	_check(saved_bags.size() == 1 and saved_bags[0].contents[0]["id"] == "pelt", "a lost bag is saved too")
	_check(_game.map.seen(12.0, 9.0) and not _game.map.seen(Trader.SPOT.x, Trader.SPOT.y), "the map remembers where you've been")
	_check(absf(_game.hunger - 61.0) < 3.0 and absf(_game.thirst - 47.0) < 3.0 and absf(_game.health - 72.0) < 5.0, "the same bars")
	_check(absf(_game.campfire.fuel - 33.0) < 3.0, "the same fire")
	var cooked: Cooker = _game.campfire.pot
	_check(cooked.waiting.size() + cooked.count_ready() == 5 and cooked.ready.get("cooked_steak", 0) == 3, "with the food still on it")
	_check(SaveGame._spare({"id": "axe", "count": 1, "wear": 58})["wear"] == 25, "a tool worn past the new limit keeps a few uses")
	_check(_game.builder.structures.size() == 3 and _game.builder.structures[2].position.distance_to(tent_at) < 0.1, "and the tent still up")
	_check(_game.builder.structures[1].items[3].get("count", 0) == 4, "the chest still holds its things")
	_check(not _game.hunting.bear.alive and _game.hunting.bear._gone > 49.0, "the bear is still gone")
	_check(not _game.scenery.harvestables.filter(func(h): return h.kind == "tree")[4].alive, "the felled tree is still down")
	_check(_game.scenery.harvestables.filter(func(h): return not h.alive).size() == 1, "and only that one")
	_check(not _game.bushes[0].ripe and not _game.scenery.pickups[0].ready_to_take, "picked things are still picked")
	_check(_game.scenery.pickups.filter(func(p): return p.discarded and p.item == "berries" and p.amount == 5).size() == 1, "dropped things still lie there")

	_check(_game.bushes.size() == bush_count and not _game.scenery.harvestables.any(func(h): return SaveGame._spot(h) == gone_at), "removed trees and bushes stay removed")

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
	await _wait(0.2)
	var before := [_game.day.time, _game.hunger, _game.campfire.fuel]
	await _wait(1.5)
	_check(paused and before == [_game.day.time, _game.hunger, _game.campfire.fuel], "the day, hunger and the fire stand still while the menu is up")
	await _press(KEY_ESCAPE)
	await _wait(1.0)
	_check(not paused and not _game.settings.is_open() and _game.day.time != before[0], "Escape again carries on")
	_game.settings.reset_keys()
	_check(SettingsMenu.key_name("interact") == "F", "keys are still right")


func player_at() -> Vector3:
	return _game.player.position


func _reopen() -> void:
	_game._leaving = true
	_game.free()
	await _wait(0.3)
	_game = load("res://main.tscn").instantiate()
	_game.land = _land()
	_game.weather.held = true  # always dry, except where the weather is what's tested
	root.add_child(_game)
	await _wait(1.0)


func _empty(inv) -> void:
	for i in inv.SIZE:
		inv.take_slot(i)
	inv.changed.emit()


## A clear, fairly flat patch near the camp that can be dug. Returns the square of the grid in its middle.
func _garden(squares: int) -> Vector2i:
	var farm = _game.farm
	for r in range(5, 26):
		for i in 40:
			var at := Vector2.from_angle(i * TAU / 40.0) * r
			var cell: Vector2i = Farm.cell_at(Vector3(at.x, 0, at.y))
			var fine := true
			for x in range(-1, squares):
				for z in [-1, 0, 1]:
					if farm._why_not(farm._middle(cell + Vector2i(x, z))) != "":
						fine = false
			if fine:
				for p in _game.scenery.pickups:  # nothing to pick up instead of digging
					if p.ready_to_take and not p.once and p.position.distance_to(farm._middle(cell)) < 7.0:
						p.take()
				return cell
	return Vector2i.ZERO


## The soil on that square of the map.
func _plot(cell: Vector2i) -> Soil:
	return _game.farm.plot_at(_game.farm._middle(cell))


func _beside(cell: Vector2i) -> Vector3:
	var at: Vector3 = _game.farm._middle(cell)
	return _ground(at.x, at.z + 1.2)


## Digging, planting, watering, growing, picking, saving.
func _farming(inv) -> void:
	var farm = _game.farm
	var player = _game.player
	_empty(inv)
	inv.add("stick", 8)
	inv.add("stone", 8)
	inv.add("wood", 8)
	await _go(Vector3(2.5, 0.2, 5.0))
	await _press(KEY_C)
	await _click_recipe("hoe")
	_craft_at_table("can")
	await _wait(0.2)
	await _shot("f1_tools.png")
	await _press(KEY_C)
	_check(inv.count("hoe") == 1 and inv.count("can") == 1, "a hoe and a watering can can be made")
	var cell := _garden(3)
	_check(cell != Vector2i.ZERO, "there's room for a garden near the camp")
	await _hold("hoe")
	farm._turns = -2  # square with the map, so the test can find each square again
	for i in 3:
		await _go(_beside(cell + Vector2i(i, 0)))
		_game._aim_override = farm._middle(cell + Vector2i(i, 0))
		await _wait(0.2)
		if i == 0:
			await _shot("f2_hoe.png")
		await _press(KEY_F)
		await _wait(0.8)
	_check(farm.plots.size() == 3, "three squares of soil dug (%d)" % farm.plots.size())
	var row: Array = farm.plots.values()
	_check(absf(row[1].position.distance_to(row[0].position) - Soil.SIZE) < 0.01 and row[1].position.y == row[0].position.y and row[2].rotation.y == row[0].rotation.y,
			"new squares click onto the last one, level and with no gap")
	_check(absf(_game._terrain.height(row[1].position.x + 0.4, row[1].position.z + 0.4) - row[1].position.y) < 0.03, "the ground under the field is levelled")
	await _go(Vector3(0.0, 0.2, 1.6))
	_game._aim_override = _game.campfire.position
	await _wait(0.2)
	_check(farm.problem != "", "can't dig right at the campfire: " + farm.problem)
	_game._aim_override = Vector3.INF

	inv.add("carrot_seed", 2)
	inv.add("potato_seed", 1)
	inv.add("pumpkin_seed", 1)
	for i in 3:
		var kind: String = ["carrot", "potato", "pumpkin"][i]
		for k in inv.SIZE:
			if inv.id_at(k) == kind + "_seed":
				inv.swap(k, 7)
				break
		_game.hud.select(7)
		await _go(_beside(cell + Vector2i(i, 0)))
		player.body.rotation.y = PI
		await _wait(0.2)
		await _press(KEY_F)
		await _wait(0.6)
		_check(_plot(cell + Vector2i(i, 0)).plant == kind, kind + " planted")
	_check(inv.count("carrot_seed") == 1, "planting uses one seed")
	await _shot("f3_planted.png")
	var plot = _plot(cell)
	Tuning.values["crop_grow"] = 10.0
	await _wait(1.0)
	_check(plot.growth == 0.0 and plot.thirsty(), "a dry plant waits")

	await _hold("can")
	await _press(KEY_F)
	_check(not farm.water, "an empty can waters nothing")
	await _go(_ground(-8.0, 5.5))
	await _wait(0.2)
	await _press(KEY_F)
	await _wait(1.0)
	_check(farm.water == Farm.CAN_FULL, "the can fills at the pond")
	for i in 3:
		await _go(_beside(cell + Vector2i(i, 0)))
		player.body.rotation.y = PI
		await _wait(0.15)
		await _press(KEY_F)
		await _wait(0.3)
		if i == 1:
			await _shot("f4_watering.png")
		await _wait(0.6)
	_check(farm.water == Farm.CAN_FULL - 3, "each square uses one can of water (%d left)" % farm.water)
	_check(plot.growth > 0.0, "a watered plant grows")
	await _wait(6.0)
	_check(plot.thirsty() and plot.growth > 0.4 and plot.growth < 0.6, "it needs water again half-way (%.2f)" % plot.growth)
	await _shot("f5_half.png")
	for c in farm.plots:
		farm.plots[c].water()
	await _wait(5.6)
	_check(farm.plots.values().all(func(p): return p.ripe()), "two waterings are enough to ripen")
	await _shot("f6_ripe.png")
	await _go(_beside(cell + Vector2i(1, 0)))
	await _shot("f7_ripe_close.png")
	for i in 3:
		await _go(_beside(cell + Vector2i(i, 0)))
		player.body.rotation.y = PI
		await _wait(0.2)
		await _press(KEY_F)
		await _wait(0.6)
	_check(inv.count("carrot") == 3 and inv.count("potato") == 3 and inv.count("pumpkin") == 2, "vegetables picked")
	var back := [inv.count("carrot_seed") - 1, inv.count("potato_seed"), inv.count("pumpkin_seed")]
	_check(back.all(func(n): return n >= 1 and n <= 3), "each plant gives 1 to 3 seeds back %s" % [back])
	_check(plot.plant == "" and farm.plots.size() == 3, "the soil stays after picking")
	await _press(KEY_TAB)
	await _wait(0.2)
	await _shot("f8_bag.png")
	await _press(KEY_TAB)

	# Cooking.
	_game.campfire.fuel = 200.0
	Tuning.values["cook_time"] = 1.0
	await _go(Vector3(0.0, 0.2, 2.2))
	await _press(KEY_F)
	await _wait(0.3)
	await _shot("f9_cooking.png")
	await _click_recipe("baked_potato")
	await _wait(1.6)
	_check(inv.count("baked_potato") == 1, "a potato can be baked")
	_game.hud.close_menus()

	# X gives the ground back; a growing plant is safe unless the hoe is out.
	plot.sow("carrot")
	await _go(_beside(cell))
	player.body.rotation.y = PI
	_game.hud.select(7)
	await _wait(0.2)
	await _press(KEY_X)
	await _wait(0.7)
	_check(plot.plant == "carrot" and farm.plots.size() == 3, "X doesn't dig up a plant by accident")
	var seeds: int = inv.count("carrot_seed")
	await _hold("hoe")
	_game._aim_override = farm._middle(cell)
	await _press(KEY_X)
	await _wait(0.7)
	_check(plot.plant == "" and inv.count("carrot_seed") == seeds + 1, "the hoe digs a plant up and gives the seeds back")
	await _press(KEY_X)
	await _wait(0.7)
	_check(farm.plots.size() == 2, "the hoe removes the soil")
	_game._aim_override = Vector3.INF

	# Saved and loaded.
	var other = _plot(cell + Vector2i(1, 0))
	other.sow("pumpkin")
	other.growth = 0.7
	other.wet = 0.0
	farm.water = 4
	SaveGame.write(_game)
	await _reopen()
	farm = _game.farm
	_check(farm.plots.size() == 2 and _plot(cell + Vector2i(1, 0)).plant == "pumpkin" and is_equal_approx(_plot(cell + Vector2i(1, 0)).growth, 0.7) and farm.water == 4, "the garden is saved")
	Tuning.values.erase("crop_grow")
	Tuning.values.erase("cook_time")


## The stall in the woods: selling and buying.
func _trading(inv) -> void:
	inv = _game.inventory
	var player = _game.player
	var trader = _game.trader
	_empty(inv)
	inv.add("fish", 3)
	inv.add("wood", 3)
	inv.add("steak", 1)
	inv.add("hide", 1)
	_check(not Items.BUY.any(func(b): return b["id"] in ["stick", "stone", "wood"]), "he doesn't sell sticks, stones or wood")
	_check(not _game.map.seen(Trader.SPOT.x, Trader.SPOT.y), "the trader isn't on the map yet")
	for i in [1, 3, 6]:
		var on_road: Vector2 = Terrain.ROAD[i]
		await _go(_ground(on_road.x, on_road.y))
		await _wait(0.4)
		await _shot("d1_road%d.png" % i)
	var front: Vector3 = trader.position + Vector3(sin(Trader.FACING), 0, cos(Trader.FACING)) * 2.2
	await _go(_ground(front.x, front.z))
	player.body.rotation.y = Trader.FACING + PI
	await _wait(0.6)
	await _shot("d2_stall.png")
	_check(_game.map.seen(Trader.SPOT.x, Trader.SPOT.y), "walking there puts the trader on the map")
	await _press(KEY_M)
	await _wait(0.3)
	await _shot("d2_map.png")
	await _press(KEY_M)
	_check(_game._action == "trade", "the trader offers to trade")
	_check(_game._terrain.height(front.x, front.z) - trader.position.y < 0.4, "the stall stands level")
	await _press(KEY_F)
	await _wait(0.3)
	await _shot("d3_trading.png")
	_check(_game.hud.trade_open(), "the trade window opens")
	var card := func(id: String) -> Dictionary: return _game.hud._offers.filter(func(o): return o["offer"]["id"] == id)[0]
	await _click(card.call("steak")["button"])
	_check(inv.count("coin") == 2 and inv.count("steak") == 0, "a steak sells for 2 coins")
	await _click(card.call("fish")["all"])
	_check(inv.count("coin") == 5 and inv.count("fish") == 0, "All sells every fish")
	await _click(card.call("hide")["button"])
	_check(inv.count("coin") == 9, "a hide sells for 4 coins")
	await _click(card.call("pumpkin_seed")["button"])
	_check(inv.count("pumpkin_seed") == 1 and inv.count("coin") == 4, "pumpkin seeds cost 5 coins")
	await _click(card.call("pumpkin_seed")["button"])
	_check(inv.count("pumpkin_seed") == 1, "can't buy without enough coins")
	inv.add("coin", 11)
	await _click(card.call("iron_ore")["button"])
	_check(inv.count("iron_ore") == 1 and inv.count("coin") == 0, "iron ore costs 15 coins")
	_check(not _game.hud._offers.any(func(o): return o["selling"] and o["offer"]["id"] in ["berries", "wood", "feather"]), "the trader no longer buys berries, wood or feathers")
	await _shot("d4_after.png")
	await _press(KEY_F)
	_check(not _game.hud.trade_open(), "F closes the trade window")
	await _press(KEY_F)
	await _go(Vector3(2, 0.2, 4))
	_check(not _game.hud.trade_open(), "walking away closes it too")
	await _go(_ground(front.x, front.z + 1.5))
	_check(not await _build("tent", _ground(front.x, front.z)) and _game.builder.problem == "The trader needs this spot.", "nothing can be built on the stall")
	inv.add("coin", 3)
	inv.take_loot()
	_check(inv.count("coin") == 3 and inv.count("pumpkin_seed") == 1 and inv.count("wood") == 0, "coins and seeds are kept after collapsing")


## Turkeys, crows and the scarecrow.
func _birds(inv) -> void:
	inv = _game.inventory
	var player = _game.player
	var hunt = _game.hunting
	var farm = _game.farm
	_empty(inv)
	_check(hunt.turkeys.size() >= 12, "turkeys live in the forest (%d)" % hunt.turkeys.size())
	hunt.bear._calm = 900.0
	var spot := Vector2(Scenery.MEADOW.x - 4.0, Scenery.MEADOW.y)
	await _go(_ground(spot.x, spot.y))
	for a in hunt.bunnies + hunt.deer:
		a.position = hunt.ground(-20.0 - randf() * 5.0, 5.0 + randf() * 5.0)
	for i in 3:
		var t = hunt.turkeys[i]
		t.position = hunt.ground(spot.x + 6.0 + i * 1.1, spot.y - 1.0 + i)
		t.home = Vector2(t.position.x, t.position.z)
		t.alarm = 0.0
		t._wait = 9.0
		t.rotation.y = 0.6 - i
	await _wait(0.8)
	await _shot("b1_turkeys.png")
	var tom = hunt.turkeys.filter(func(t): return t.tom)[0]
	tom.position = hunt.ground(spot.x + 7.0, spot.y - 3.0)
	tom.home = Vector2(tom.position.x, tom.position.z)
	tom.alarm = 0.0
	var gobbles := _heard("gobble")
	tom._gobble_wait = 0.0
	await _wait(0.4)
	_check(_heard("gobble") == gobbles + 1 and tom._gobbling > 0.0, "a tom gobbles as he wanders")
	await _shot("b1_gobble.png")
	tom.alarm = 0.9
	tom._gobble_wait = 0.0
	await _wait(0.1)
	_check(_heard("gobble") == gobbles + 1, "a worried one keeps quiet")
	tom.alarm = 0.0
	inv.add("bow", 1)
	inv.add("arrow", 5)
	await _hold("bow")
	var prey = hunt.turkeys[0]
	_game._aim_override = prey.position + Vector3(0, 0.4, 0)
	await _wait(0.2)
	_game.use_held()
	await _wait(0.6)
	_check(prey.alive and prey.health == 1.0, "one arrow only hurts a turkey")
	hunt._catch(prey)
	_check(not prey.alive, "a second brings it down")
	_check(hunt.turkeys[1].flying or hunt.turkeys[2].flying or hunt.turkeys[1].alarm > 0.0, "the others take fright")
	await _shot("b2_flying.png")
	_game._aim_override = Vector3.INF
	await _wait(0.8)
	await _collect_drops()
	_check(inv.count("turkey") == 1 and inv.count("feather") == 3, "a turkey leaves meat and feathers")
	Tuning.values["turkey_return"] = 0.5
	await _wait(1.5)
	Tuning.values.erase("turkey_return")
	_check(prey.alive, "turkeys come back")

	# A crow.
	for p in farm.plots.values().duplicate():
		farm.remove_plot(p)
	await _wait(0.1)
	var cell := _garden(3)
	for i in 3:
		var p = farm.add_plot(cell + Vector2i(i, 0))
		p.sow(["carrot", "potato", "pumpkin"][i])
		p.growth = 0.9
		p._show()
	var mid: Vector3 = farm._middle(cell + Vector2i(1, 0))
	await _go(_ground(mid.x, mid.z + 6.0))
	var target = farm._tempting()
	_check(target != null, "crops tempt a crow")
	var crow = hunt.crow
	crow.visit(target)
	await _wait(1.8)
	await _shot("b3_crow_coming.png")
	await _wait(2.2)
	_check(crow.state == Crow.State.PECKING, "the crow lands on a plant")
	await _shot("b4_crow.png")
	await _go(target.position + Vector3(0, 0.3, 1.4))
	await _wait(0.3)
	_check(crow.state == Crow.State.LEAVING and target.plant != "", "running up chases it away in time")
	await _shot("b5_crow_leaving.png")
	await _wait(3.5)
	await _go(_ground(mid.x, mid.z + 6.5))
	target = farm._tempting()
	crow.visit(target)
	await _wait(17.0)
	_check(target.plant == "", "a crow left alone eats the plant")
	await _wait(3.0)
	var made := false
	for d in [Vector2(0, -1.6), Vector2(0, 1.6), Vector2(-2.6, 0), Vector2(2.8, 0), Vector2(0, -2.4)]:
		await _go(_ground(mid.x + d.x, mid.z + d.y + 2.2))
		made = await _build("scarecrow", _ground(mid.x + d.x, mid.z + d.y))
		if made:
			break
	_check(made, "a scarecrow can stand beside the vegetables")
	_game._aim_override = Vector3.INF
	await _go(_ground(mid.x, mid.z + 7.0))
	await _shot("b6_scarecrow.png")
	_check(farm._tempting() == null, "crows leave a guarded garden alone")
	for p in farm.plots.values().duplicate():
		farm.remove_plot(p)


## The packs: far from everything, growl, chase, bite, and give up at the edge of the wild.
func _wolves() -> void:
	var hunt = _game.hunting
	var player = _game.player
	_check(hunt.packs.size() == 3 + Scenery.MINES.size() and hunt.wolves.size() == 8 + 2 * Scenery.MINES.size(), "three packs that roam, and one at each iron mine")
	var wild := true
	for i in 40:
		for pack in hunt.packs:
			pack.move_out()
			if pack.home != Vector2.INF and pack.home.length() < 45.0:
				wild = false
	_check(wild and hunt.packs.all(func(p): return p.home != Vector2.INF), "wolves only live far out")
	hunt.bear._calm = 900.0
	var pack = hunt.packs[1]
	var home := Vector2(-52.0, 14.0)
	for other in hunt.packs:
		if other != pack:
			other.settle(Vector2(60, -30))
	pack.settle(home)
	pack.calm = 5.0
	_game.health = 100.0
	await _go(_ground(home.x + 7.0, home.y + 2.0))
	await _wait(0.8)
	await _shot("w1_pack.png")
	pack.calm = 0.0
	await _wait(0.7)
	_check(pack.hunting_you and pack.wolves[0].state == Wolf.State.WARN, "they growl first")
	await _shot("w2_growl.png")
	await _wait(3.2)
	await _shot("w3_bite.png")
	_check(_game.health < 100.0, "wolves bite (%d health left)" % _game.health)
	_check(_game.health >= 60.0, "but not all at once")

	# Running toward home shakes them off, and they never follow into it.
	_game.health = 100.0
	pack.anger()
	var closest := INF
	Input.action_press("run")
	var t := 0.0
	while t < 14.0:
		var d := Vector2(0.0, 6.0) - Vector2(player.position.x, player.position.z)
		var flat: Vector2 = d.rotated(_game._yaw)
		for pair in [["move_right", flat.x > 0.25], ["move_left", flat.x < -0.25], ["move_down", flat.y > 0.25], ["move_up", flat.y < -0.25]]:
			if pair[1]:
				Input.action_press(pair[0])
			else:
				Input.action_release(pair[0])
		await _wait(0.05)
		t += 0.05
		for w in pack.wolves:
			closest = minf(closest, w.flat().length())
	for key in ["move_right", "move_left", "move_down", "move_up", "run"]:
		Input.action_release(key)
	_check(not pack.hunting_you, "running home shakes them off")
	_check(closest > Hunting.WILD_FROM - 1.0, "no wolf came nearer to camp than %.1f m" % closest)

	# A house far out: the pack keeps away from it, even in the middle of a chase.
	pack.settle(home)
	pack.calm = 0.0
	await _go(_ground(home.x + 6.0, home.y))
	await _wait(0.6)
	_check(pack.hunting_you, "the pack is hunting again")
	_game.builder.restore("tent", _ground(home.x + 9.0, home.y + 3.0), 0.0, {})
	await _wait(0.5)
	_check(not pack.hunting_you and not hunt.is_wild(home), "building something makes a place safe")
	player.position = Vector3(0, 0.2, 5)
	await _wait(0.8)
	_check(pack.home == Vector2.INF or hunt.is_wild(pack.home), "and the pack moves somewhere wilder")

	# Fighting back.
	pack = hunt.packs[0]
	home = Vector2(8.0, 62.0)
	pack.settle(home)
	_check(hunt.is_wild(home), "the southern field is wild")
	await _go(_ground(home.x + 5.0, home.y))
	var wolf = pack.wolves[0]
	wolf.struck()
	_check(wolf.alive and pack.hunting_you, "one hit makes them angry")
	for i in 6:
		wolf.struck()
	await _wait(0.1)
	await _shot("w4_bars.png")
	_check(wolf.alive, "seven hits aren't enough")
	hunt._catch(wolf)
	_check(not wolf.alive and pack.wolves[1].state == Wolf.State.SCARED, "the eighth brings it down and the rest run")
	await _collect_drops()
	_check(_game.inventory.count("steak") == 2 and _game.inventory.count("pelt") == 1, "a wolf leaves steaks and a wolf pelt")
	await _wait(0.4)
	await _shot("w4_scared.png")

	# Knocked out by wolves: things are left in a bag.
	pack.calm = 0.0
	pack.wolves[1].position = player.position + Vector3(1.0, 0, 0)
	_game.inventory.add("berries", 5)
	var had: int = _game.inventory.count("berries")
	_game.health = 4.0
	await _wait(6.0)
	if not _game.dead:
		_game._bitten(pack.wolves[1], "wolf_bite", "wolves")
	await _wait(5.0)
	_check(_game.inventory.count("berries") == 0 and _game.scenery.pickups.any(func(p): return p.item == "bag"), "being knocked out by wolves drops your %d berries in a bag" % had)


## The new things with the big iPad button.
func _farm_touch(inv) -> void:
	var farm = _game.farm
	var touch = _game.touch
	_check(touch != null, "touch controls are on")
	_empty(inv)
	inv.add("hoe", 1)
	inv.add("can", 1)
	inv.add("carrot_seed", 3)
	var cell := _garden(2)
	await _go(_beside(cell))
	_game.player.body.rotation.y = PI
	await _hold("hoe")
	await _wait(0.3)
	print("      ", touch._plan())
	_check(touch._plan()[0] == "Dig", "big button digs")
	var faced: float = farm.spot_turn
	await _tap("turn")
	await _wait(0.3)
	_check(absf(angle_difference(farm.spot_turn, faced + Farm.TURN)) < 0.01, "the Turn button turns the new square")
	await _shot("ft1_dig.png")
	await _tap("action")
	await _wait(0.9)
	_check(farm.plots.size() == 1, "soil dug by touch")
	var plot = farm.plots.values()[0]
	await _go(plot.position + Vector3(0, 0.3, 1.0))
	_game.player.body.rotation.y = PI
	await _wait(0.3)
	print("      ", touch._plan())
	_check(touch._plan()[0] == "Plant", "big button plants")
	await _tap("action")
	await _wait(0.8)
	_check(plot.plant == "carrot", "planted by touch")
	_game.hud.select(7)
	await _go(_ground(-8.0, 5.5))
	await _wait(0.3)
	_check(touch._plan()[0] == "Fill" or touch._plan()[0] == "Drink", "at the pond: " + touch._plan()[0])
	await _shot("ft2_pond.png")
	await _tap("action")
	await _wait(1.0)
	_check(farm.water > 0, "the can is filled by touch")
	await _go(plot.position + Vector3(0, 0.3, 1.0))
	_game.player.body.rotation.y = PI
	await _wait(0.3)
	_check(touch._plan()[0] == "Water", "big button waters: " + touch._plan()[0])
	await _shot("ft3_water.png")
	await _tap("action")
	await _wait(1.0)
	_check(plot.wet > 0.0, "watered by touch")
	plot.growth = 1.0
	await _wait(0.3)
	_check(touch._plan()[0] == "Pick", "big button picks")
	await _tap("action")
	await _wait(0.8)
	_check(inv.count("carrot") == 3, "picked by touch")
	_check(touch.buttons().has("pack"), "there's a Remove button for soil")
	_game.hud.select(6)
	await _wait(0.2)
	await _shot("ft4_remove.png")
	await _tap("pack")
	await _wait(0.8)
	_check(farm.plots.is_empty(), "soil removed by touch")
	inv.add("carrot", 1)
	var front: Vector3 = _game.trader.position + Vector3(sin(Trader.FACING), 0, cos(Trader.FACING)) * 2.2
	await _go(_ground(front.x, front.z))
	await _wait(0.3)
	_check(touch._plan()[0] == "Trade", "big button trades")
	await _tap("action")
	await _wait(0.4)
	await _shot("ft5_trade.png")
	_check(_game.hud.trade_open(), "trade window opens by touch")
	var berries: Dictionary = _game.hud._offers.filter(func(o): return o["offer"]["id"] == "carrot")[0]
	var at: Vector2 = berries["button"].get_global_rect().get_center()
	await _finger(0, at, true)
	await _finger(0, at, false)
	await _click(berries["button"])
	_check(inv.count("coin") >= 1, "selling works on the iPad (%d coins)" % inv.count("coin"))


## Puts up a crafting table, a furnace and a repair bench in a row by the camp.
func _workshop() -> void:
	var open := _open_ground(5.0)
	for p in _game.scenery.pickups.duplicate():  # nothing lying about for F to pick up instead
		if is_instance_valid(p) and p.position.distance_to(open) < 7.0:
			p.position += Vector3(60, -50, 0)
	for thing in [["worktable", -3.0], ["furnace", 0.0], ["bench", 3.0]]:
		await _go(_ground(open.x + thing[1], open.z - 2.0))
		_check(await _build(thing[0], _ground(open.x + thing[1], open.z)), thing[0] + " can be put up")
	_game._aim_override = Vector3.INF


func _stand_at(kind: String) -> void:
	for p in _game.scenery.pickups:
		if p.item == "herb" and p.ready_to_take:
			p.take()  # none close by to pick instead
	var at: Vector3 = _game.builder.structures.filter(func(s): return s.kind == kind)[0].position
	await _go(_ground(at.x, at.z + 1.25))


## Wear, the crafting table, the furnace, the repair bench, iron veins and their guards.
func _iron_age(inv) -> void:
	var hunt = _game.hunting
	var hud = _game.hud
	hunt.bear._calm = 900.0
	_check(not Items.CRAFT.any(func(r): return Items.is_iron(r["makes"])), "the Make menu only has stone tools")
	for list in [Items.CRAFT, Items.TABLE]:
		_check(list.all(func(r): return not Items.is_tool_item(r["makes"]) or r["makes"] == "torch" or not Items.repair_cost(r["makes"]).is_empty()), "every tool can be mended for something")

	# Wear: a stone axe is good for so many blows, and then it's gone.
	_empty(inv)
	inv.add("axe", 1)
	inv.add("iron_axe", 1)
	var trees: Array = _game.scenery.harvestables.filter(func(h): return h.kind == "tree" and h.alive and h.position.length() < 24.0)
	var tree = trees[0]
	await _go(tree.position + Vector3(1.2, 0.3, 0.0))
	await _hold("axe")
	_game._busy = 0.0
	await _game._swing_at(tree)
	_check(inv.slots[0].get("wear", 0) == 1, "a blow wears the axe")
	var needed: int = tree.hits_needed()
	await _hold("iron_axe")
	var tree2 = trees[1]
	await _go(tree2.position + Vector3(1.2, 0.3, 0.0))
	var blows := 0
	while tree2.alive and blows < 20:
		_game._busy = 0.0
		await _game._swing_at(tree2)
		blows += 1
	_check(blows == ceili(needed / 2.0), "an iron axe needs %d blows, not %d" % [blows, needed])
	inv.slots[0]["wear"] = Items.uses("axe") - 1
	inv.changed.emit()
	await _wait(0.3)
	await _shot("i1_worn.png")
	await _hold("axe")
	var tree3 = trees[2]
	await _go(tree3.position + Vector3(1.2, 0.3, 0.0))
	_game._busy = 0.0
	await _game._swing_at(tree3)
	_check(inv.count("axe") == 0 and inv.count("iron_axe") == 1, "a worn-out axe breaks for good")
	await _wait(0.2)
	await _shot("i2_broke.png")

	# Iron in the wild.
	var veins: Array = _game.scenery.harvestables.filter(func(h): return h.kind == "iron")
	_check(veins.size() >= 11, "%d iron veins" % veins.size())
	_check(veins.all(func(h): return Vector2(h.position.x, h.position.z).length() > 25.0), "none near camp")
	for mine: Vector2 in Scenery.MINES:
		var guards: Array = hunt.packs.filter(func(p): return p.post == mine)
		_check(guards.size() == 1 and hunt.is_wild(mine) and guards[0].home.distance_to(mine) < 12.0, "a pack guards the iron at %s" % mine)
	for p in hunt.packs:
		p.calm = 900.0
	var mine_: Vector2 = Scenery.MINES[0]
	await _go(_ground(mine_.x + 3.0, mine_.y + 4.0))
	await _wait(1.0)
	await _shot("i3_mine.png")
	_empty(inv)
	inv.add("pickaxe", 1)
	await _hold("pickaxe")
	var vein = veins.filter(func(h): return Vector2(h.position.x, h.position.z).distance_to(mine_) < 6.0)[0]
	await _go(vein.position + Vector3(1.3, 0.3, 0.6))
	blows = 0
	while vein.alive and blows < 30:
		_game._busy = 0.0
		await _game._swing_at(vein)
		blows += 1
	await _wait(0.7)
	await _shot("i4_ore.png")
	await _collect_drops()
	_check(inv.count("iron_ore") == 4, "a vein gives 4 iron ore after %d blows" % blows)

	# The workshop.
	_empty(inv)
	await _workshop()
	await _wait(0.4)
	await _shot("i5_workshop.png")
	_empty(inv)
	inv.add("iron_ore", 4)
	inv.add("wood", 6)
	inv.add("hide", 2)
	await _stand_at("furnace")
	await _press(KEY_F)
	_check(hud.station_open() == "furnace", "F opens the furnace")
	for i in 2:
		await _click_recipe("iron")
		await _wait(Tuning.num("cook_time") * 0.5)
		if i == 0:
			await _shot("i6_furnace.png")
		await _wait(Tuning.num("cook_time") * 0.5 + 0.4)
	_check(inv.count("iron") == 2 and inv.count("iron_ore") == 0 and inv.count("wood") == 4, "ore melts into bars")
	inv.add("iron_ore", 4)
	for entry in hud._recipe_buttons:
		if entry["recipe"]["makes"] == "iron" and entry["all"]:
			await _click(entry["all"])
	var furnace = _game.builder.structures.filter(func(s): return s.kind == "furnace")[0]
	_check(furnace.pot.waiting.size() == 2 and inv.count("iron_ore") == 0, "All loads the furnace")
	await _wait(0.1)
	_check(not _game.sounds.loops["furnace"].stream_paused and _game.sounds.loops["sizzle"].stream_paused, "the furnace roars while it melts, and doesn't sizzle")
	_check(_game.builder.stuck(furnace) != "", "a furnace in use can't be packed up")
	await _stand_at("worktable")
	_check(hud.station_open() == "", "walking off closes it")
	await _wait(Tuning.num("cook_time") * 2.0)
	_check(furnace.pot.count_ready() == 2, "the furnace works on alone")
	_check(_game.sounds.loops["furnace"].stream_paused, "it goes quiet when it's done")
	await _stand_at("furnace")
	await _press(KEY_F)
	_check(inv.count("iron") == 4 and hud.station_open() == "", "F takes the bars out")
	inv.remove("iron", 2)
	inv.add("wood", 2)
	await _stand_at("worktable")
	await _press(KEY_F)
	_check(hud.station_open() == "worktable", "F opens the crafting table")
	await _shot("i7_table.png")
	await _click_recipe("iron_axe")
	await _wait(0.2)
	_check(inv.count("iron_axe") == 1 and inv.count("iron") == 0, "an iron axe is made at the table")
	inv.add("spear", 1, 40)
	inv.slots[inv.best_of("axe")]["wear"] = 200
	inv.add("iron", 1)
	inv.add("stick", 9)
	inv.add("stone", 9)
	await _stand_at("bench")
	await _press(KEY_F)
	await _wait(0.2)
	_check(hud.station_open() == "bench" and hud.repair_buttons.size() == 2, "the repair bench lists worn tools")
	await _shot("i8_bench.png")
	for b in hud.repair_buttons:
		if inv.id_at(b.get_meta("slot")) == "iron_axe":
			await _click(b)
			break
	await _wait(0.2)
	_check(inv.slots[inv.best_of("axe")].get("wear", 0) == 0 and inv.count("iron") == 0, "mending costs half the iron")
	_check(hud.repair_buttons.size() == 1, "and only the spear is left on the list")
	await _press(KEY_ESCAPE)
	_check(hud.station_open() == "", "Esc closes it")

	# Iron hurts more.
	var wolf = hunt.packs[0].wolves[0]
	hunt.packs[0].settle(Vector2(8.0, 62.0))
	hunt._catch(wolf, 2)
	hunt._catch(wolf, 3)
	hunt._catch(wolf, 2)
	_check(wolf.alive, "seven points of harm aren't enough for a wolf")
	hunt._catch(wolf, 2)
	_check(not wolf.alive, "four hits with iron weapons are")

	# A look at every iron tool in her hands.
	_empty(inv)
	await _go(Vector3(2.0, 0.2, 5.5))
	_game.player.body.rotation.y = 0.9
	for id in ["iron_axe", "iron_pickaxe", "iron_spear", "iron_bow", "iron_hoe", "iron_rod", "iron_can"]:
		inv.add(id, 1)
		await _hold(id)
		await _wait(0.35)
		await _pose_shot("i9_" + id)


## A whole day going by: the light, the fireflies, the night sounds, and sleeping till morning.
func _night(inv) -> void:
	inv = _game.inventory
	_empty(inv)
	var day = _game.day
	await _go(Vector3(2.0, 0.2, 5.0))
	_check(not day.is_night() and not _game.fireflies.visible, "a new game starts by day, without fireflies")
	day.stopped = true
	for at in [["01dawn", 0.02], ["10morning", 0.12], ["30noon", 0.32], ["57evening", 0.57], ["67sunset", 0.67], ["72dusk", 0.72], ["85night", 0.85]]:
		day.set_time(at[1])
		await _wait(0.35)
		await _shot("n1_%s.png" % at[0])
		var bugs: bool = _game.fireflies.visible or _game.scenery.flies.visible
		_check(bugs == (at[0] == "85night"), "glowing bugs only at night: %s" % at[0])
	await _wait(5.0)
	await _shot("n2_camp.png")
	_check(day.is_night() and day.darkness() > 0.95, "it's dark at night")
	_check(_game.fireflies.visible and _game.fireflies.lit > 8, "fireflies glow at night (%d lit)" % _game.fireflies.lit)
	_check(_game.sounds.loops["crickets"].volume_db > 6.0 and _game.sounds.loops["birds_far"].volume_db < -40.0, "crickets take over from the birds")
	await _go(_ground(-2.6, 4.2))
	await _wait(3.0)
	await _shot("n3_pond.png")
	await _go(_ground(16.0, 10.0))
	await _wait(3.0)
	await _shot("n4_woods.png")

	inv.add("tent", 1)
	var up := false
	var clear := _open_ground(4.0)
	for spot in [Vector2(clear.x, clear.z)]:  # the first with room for it
		await _go(_ground(spot.x, spot.y - 2.5))
		if await _build("tent", _ground(spot.x, spot.y)):
			up = true
			break
	_check(up, "a tent goes up at night")
	if not up:
		return
	var tent = _game.builder.structures.back()
	await _go(_game.builder.wake_spot(tent))
	await _wait(0.4)
	_check(_game._action == "sleep", "you can sleep at a tent at night (%s)" % _game._action)
	await _shot("n5_sleep.png")
	_game.hunger = 80.0
	_game.thirst = 80.0
	var before: float = day.time
	_game.save_game()
	day.stopped = false
	await _press(KEY_F)
	await _wait(1.5)
	await _shot("n6_dark.png")
	await _wait(3.0)
	_check(not day.is_night() and day.time < 0.1 and not _game.dead and not _game.player.frozen, "sleeping brings the morning (%.2f to %.2f)" % [before, day.time])
	_check(_game.hunger < 70.0 and _game.thirst < 67.0, "a night's sleep makes you hungry and thirsty")
	await _shot("n7_morning.png")
	_check(_game._action != "sleep", "no sleeping by day")
	Tuning.values["day_length"] = 60.0
	day.set_time(0.695)
	await _wait(1.0)
	_check(day.is_night(), "night falls by itself")
	Tuning.values["day_length"] = 1200.0
	_game.save_game()
	var data: Dictionary = SaveGame._read(SaveGame.path)
	_check(absf(data["time"] - day.time) < 0.01, "the time of day is saved")


## Carrying a torch, standing it in the ground, wolves keeping away, and burning out.
func _torches(inv) -> void:
	inv = _game.inventory
	_empty(inv)
	var day = _game.day
	var player = _game.player
	day.stopped = true
	day.set_time(0.85)
	inv.add("stick", 2)
	inv.add("fur", 1)
	await _press(KEY_C)
	await _click(_game.hud._tabs["Tools"])
	await _click_recipe("torch")
	await _press(KEY_C)
	_check(inv.count("torch") == 1 and inv.count("stick") == 0 and inv.count("fur") == 0, "a torch is made from sticks and fur")
	var recipe: Dictionary = Items.CRAFT.filter(func(r): return r["makes"] == "torch")[0]
	inv.remove("torch", 1) if inv.has_method("remove") else inv._use("torch", 1)
	inv.add("stick", 2)
	_check(not inv.can_make(recipe), "not from sticks alone")
	inv.add("cotton", 2)
	_check(inv.make(recipe) and inv.count("cotton") == 1 and inv.count("stick") == 0 and inv.count("torch") == 1, "cotton does as well as fur")
	inv._use("cotton", 1)
	await _go(_ground(14.0, 12.0))
	await _hold("torch")
	await _wait(2.5)
	await _shot("f1_carried.png")
	_check(player._fire != null and player._fire._light.light_energy > 2.0, "it lights up the dark in the hand")
	var worn: int = inv.slots[_game.hud.selected].get("wear", 0)
	_check(worn >= 1 and worn <= 5, "and burns down while it's held (%d s)" % worn)
	_game._zoom = 0.6
	player.body.rotation.y = player.camera_yaw + 0.4
	await _wait(1.0)
	await _shot("f2_close.png")
	Input.action_press("move_right")
	await _wait(0.7)
	await _shot("f3_walking.png")
	Input.action_release("move_right")
	_game._zoom = 1.0
	var other := 1 if _game.hud.selected == 0 else 0
	_game.hud.select(other)
	await _wait(0.3)
	worn = inv.slots[inv.best_of("torch")].get("wear", 0)
	await _wait(1.6)
	_check(inv.slots[inv.best_of("torch")].get("wear", 0) == worn, "put away, it doesn't burn")
	await _hold("torch")
	await _wait(0.3)
	await _right_click()
	await _wait(0.8)
	_check(_game.torches.size() == 1 and inv.count("torch") == 0, "right click stands it in the ground")
	await _shot("f4_standing.png")
	_check(_game._action == "take_torch", "it can be taken again (%s)" % _game._action)
	_game.save_game()
	var data: Dictionary = SaveGame._read(SaveGame.path)
	_check(data["torches"].size() == 1 and data["torches"][0][1] > 1.0, "a standing torch is saved")
	await _press(KEY_F)
	await _wait(0.6)
	_check(_game.torches.is_empty() and inv.count("torch") == 1 and int(inv.slots[inv.best_of("torch")]["wear"]) >= worn, "taking it back keeps how far it has burned")

	# Wolves.
	var hunt = _game.hunting
	hunt.bear._calm = 900.0
	var pack = hunt.packs[1]
	for p in hunt.packs:
		if p != pack:
			p.settle(Vector2(60, -30))
	var home := Vector2(-52.0, 14.0)
	pack.settle(home)
	_game.health = 100.0
	_game.hud.select(other)
	pack.calm = 6.0
	await _go(_ground(home.x + 10.0, home.y + 2.0))
	pack.calm = 0.0
	await _wait(1.2)
	_check(pack.hunting_you, "without the torch out, the wolves come")
	await _hold("torch")
	await _wait(0.8)
	await _shot("f5_wolves.png")
	_check(not pack.hunting_you and pack.wolves.all(func(w): return w.state == Wolf.State.SCARED), "holding it up sends them running")
	await _wait(6.0)
	var near := INF
	for w in pack.wolves:
		near = minf(near, w.flat().distance_to(Vector2(player.position.x, player.position.z)))
	_check(_game.health >= 100.0 and not pack.hunting_you, "and they don't bite (nearest %.1f m)" % near)
	await _right_click()
	await _wait(0.6)
	pack.calm = 0.0
	await _wait(3.0)
	_check(_game.torches.size() == 1 and not pack.hunting_you, "a torch in the ground keeps them away too")

	# Burning out.
	Tuning.values["torch_life"] = 10.0
	await _wait(1.0)
	_check(_game.torches.is_empty(), "a torch in the ground burns out")
	await _go(_ground(2.0, 6.0))
	inv.add("torch", 1, 7)
	await _hold("torch")
	await _wait(1.0)
	await _shot("f6_low.png")
	await _wait(3.2)
	_check(inv.count("torch") == 0 and not _game.dead, "and so does one in the hand")
	Tuning.values["torch_life"] = 240.0


## The workshop with the big iPad button.
## The seasons, rain and snow, and keeping warm.
## What she carries shows on her and swings, her feet mark the ground, and the forest is alive.
func _effects(inv) -> void:
	inv = _game.inventory
	var w = _game.weather
	var day = _game.day
	var player = _game.player
	var amb = _game.ambience
	var steps = _game.footsteps
	var gear = player.body.gear
	_empty(inv)
	_game.hunting.bear._calm = 900.0
	day.stopped = true
	w.held = true
	var each := Tuning.num("season_days")
	day.days = int(each + 1)
	day.set_time(0.35)
	await _go(_ground(3.0, 12.0))
	# Tools on her back and hips.
	var carried := ["axe", "iron_pickaxe", "spear", "bow", "iron_axe", "torch"]
	for i in carried.size():
		inv.slots[i] = {"id": carried[i], "count": 1}
	inv.slots[inv.WORN["back"]] = {"id": "leather_backpack", "count": 1}
	inv.changed.emit()
	_game.hud.select(7)
	await _wait(0.5)
	_check(gear.hanging.has("back_a") and gear.hanging["back_a"].id == "spear" and gear.hanging["back_b"].id == "bow", "the spear and the bow are crossed on her back")
	_check(gear.hanging["hip_l"].id == "iron_axe" and gear.hanging["hip_r"].id == "iron_pickaxe", "the best axe and pickaxe hang at her hips")
	_check(gear.hanging.has("pack"), "and the backpack is on")
	_check(gear.hanging.has("on_pack_leather_roll") and gear.hanging.has("on_pack_charm_mug") and gear.hanging.keys().filter(func(k): return k.begins_with("on_pack")).size() == 4, "with its bedroll underneath and three trinkets")
	for pack: String in ["small_backpack", "linen_backpack", "leather_backpack"]:
		inv.slots[inv.WORN["back"]] = {"id": pack, "count": 1}
		inv.changed.emit()
		await _wait(0.15)
		var on_it: Array = gear.hanging.keys().filter(func(k): return k.begins_with("on_pack"))
		_check(on_it.size() == 4 and gear.hanging.has("on_pack_" + pack.replace("backpack", "roll")), "the %s has only its own things on it" % pack.replace("_", " "))
	inv.slots[inv.WORN["back"]] = {}
	inv.changed.emit()
	await _wait(0.15)
	_check(not gear.hanging.keys().any(func(k): return "pack" in k), "and they come off with it")
	inv.slots[inv.WORN["back"]] = {"id": "leather_backpack", "count": 1}
	inv.changed.emit()
	await _wait(0.2)
	_game.hud.select(2)
	await _wait(0.12)
	_check(gear.hanging.has("back_a") and player._tool == null and player.body.handling(), "she reaches for the spear first")
	await _wait(0.8)
	_check(not gear.hanging.has("back_a") and player.body.tool_kind == "spear" and not player.body.handling(), "the spear is off her back while it's in her hand")
	_game.hud.select(4)
	await _wait(0.15)
	_check(player.body.tool_kind == "spear" and gear.hanging.has("hip_l"), "for another tool, the first one is still in her hand")
	await _wait(0.45)
	_check(player._tool == null and gear.hanging.has("back_a") and gear.hanging.has("hip_l"), "then it's put away")
	await _wait(1.0)
	_check(player._in_hand == "iron_axe" and not gear.hanging.has("hip_l"), "and the axe comes off her belt")
	_game.hud.select(1)
	await _wait(0.1)
	player.swing()
	_check(player._in_hand == "iron_pickaxe" and gear.hanging.has("hip_l") and not gear.hanging.has("hip_r"), "a swing doesn't wait for it")
	await _wait(1.0)
	_game.hud.select(3)
	await _wait(0.1)
	_game.hud.select(5)
	await _wait(0.1)
	_game.hud.select(2)
	await _wait(1.8)
	_check(player.body.tool_kind == "spear" and gear.hanging.keys().filter(func(k): return not k.begins_with("on_pack")).size() == 4 and player.body.hand.get_child_count() == 1, "changing her mind quickly leaves one tool in her hand and the rest in their places")
	inv.take_slot(2)
	await _wait(0.1)
	_check(player._tool == null and not gear.hanging.has("back_a") and not player.body.handling(), "a thrown spear isn't put away")
	inv.slots[2] = {"id": "spear", "count": 1}
	inv.changed.emit()
	_game.hud.select(7)
	await _wait(1.0)
	var still: Vector3 = gear.hanging["hip_l"].way
	var from: Vector3 = player.position
	var most := 0.0
	var pack_most := 0.0
	var roll_still: Vector3 = gear.hanging["on_pack_leather_roll"].way
	var mug_still: Vector3 = gear.hanging["on_pack_charm_mug"].way
	var roll_most := 0.0
	var mug_most := 0.0
	_game._zoom = 0.45
	var quiet: int = _heard("gear_pack")
	Input.action_press("move_right")
	await _wait(1.6)
	_check(_heard("gear_pack") > quiet, "her backpack rustles as she walks (%d)" % (_heard("gear_pack") - quiet))
	var walked: float = Vector2(player.velocity.x, player.velocity.z).length()
	await _shot("e1_walk.png")
	for i in 2:  # she reaches for a tool and puts it back without breaking her step
		_game.hud.select([2, 7][i])
		for j in 4:
			await _wait(0.13)
			await _shot("e0_%s%d.png" % [["take", "put"][i], j])
		await _wait(0.4)
	Input.action_press("run")
	for i in 24:
		await _wait(0.05)
		most = maxf(most, still.angle_to(gear.hanging["hip_l"].way))
		pack_most = maxf(pack_most, absf(gear._bob))
		roll_most = maxf(roll_most, roll_still.angle_to(gear.hanging["on_pack_leather_roll"].way))
		mug_most = maxf(mug_most, mug_still.angle_to(gear.hanging["on_pack_charm_mug"].way))
	await _shot("e2_run.png")
	Input.action_release("run")
	Input.action_release("move_right")
	_check(_heard("gear_hip") > 0 and _heard("gear_back") > 0, "her tools clink and jingle (%d, %d)" % [_heard("gear_hip"), _heard("gear_back")])
	_check(absf(walked - Player.SPEED * Player.WALK) < 0.3, "she walks at a stroll (%.1f m/s)" % walked)
	_check(most > 0.10 and pack_most > 0.002, "things swing as she goes (%.2f, pack %.3f)" % [most, pack_most])
	_check(roll_most > 0.12 and mug_most > 0.12, "her bedroll and trinkets dangle (%.2f, %.2f)" % [roll_most, mug_most])
	await _wait(3.0)
	_check(still.angle_to(gear.hanging["hip_l"].way) < 0.15, "and settle when she stops")
	_check(roll_still.angle_to(gear.hanging["on_pack_leather_roll"].way) < 0.12 and mug_still.angle_to(gear.hanging["on_pack_charm_mug"].way) < 0.15, "and so do they")
	await _shot("e3_stand.png")
	quiet = _heard("gear_pack") + _heard("gear_hip") + _heard("gear_back")
	await _wait(1.0)
	_check(_heard("gear_pack") + _heard("gear_hip") + _heard("gear_back") == quiet, "standing still is quiet")
	var closes: int = _heard("close")
	await _press(KEY_TAB)
	await _wait(0.3)
	_check(_heard("zip_open") == 1 and _heard("zip_close") == 0, "the backpack unzips when it opens")
	await _press(KEY_TAB)
	await _wait(0.3)
	_check(_heard("zip_close") == 1 and _heard("close") == closes, "and zips shut")
	# Footprints.
	for place in [["sand", Vector2(-8.0, 5.4), 0.0], ["snow", Vector2(3.0, 12.0), 1.0]]:
		w.snow = place[2]
		await _go(_ground(place[1].x, place[1].y))
		await _wait(0.4)
		var before: int = steps.shown
		Input.action_press("move_right")
		for i in 12:
			await _wait(0.1)
			if i == 9:
				await _shot("e4_%s.png" % place[0])
		Input.action_release("move_right")
		await _wait(0.4)
		_check(steps.shown > before and steps._sorts.has(place[0]), "she leaves prints in the %s (%d)" % [place[0], steps.shown])
	day.days = int(3 * each + 1)
	w.ice = 1.0
	day.set_time(0.3)
	_game._zoom = 0.7
	Input.action_press("move_left")
	Input.action_press("run")
	await _wait(1.4)
	await _shot("e5_snow_run.png")
	Input.action_release("move_left")
	Input.action_release("run")
	await _wait(1.5)
	_check(amb.powder > 0.2 and amb._powder.emitting and amb.wings < 0.01, "powder blows over the snow, and the butterflies are gone")
	await _shot("e6_winter.png")
	w.snow = 0.0
	w.ice = 0.0
	# The rest of the year.
	_game._zoom = 1.0
	day.days = int(1)
	day.set_time(0.03)
	await _go(_ground(-3.0, 3.6))
	await _wait(4.0)
	_check(amb.mist > 0.8 and amb._mist.visible and amb.beams > 0.4 and amb._beams.visible, "mist and sunbeams at dawn")
	await _shot("e7_dawn.png")
	day.set_time(0.3)
	await _wait(4.0)
	_check(amb.petals > 0.8 and amb._petals.emitting and not amb._leaves.emitting, "petals drift about in spring")
	_check(amb._fliers.visible and amb._flies.filter(func(f): return f["at"] != Vector3.INF).size() > 5 and amb.mist < 0.01, "butterflies are out, and the mist has gone")
	await _shot("e8_spring.png")
	var near_one = amb._flies.filter(func(f): return f["at"] != Vector3.INF)[0]["at"]
	await _go(_ground(near_one.x, near_one.z + 2.0))
	_game._zoom = 0.4
	await _wait(1.2)
	await _shot("e9_butterfly.png")
	_game._zoom = 0.9
	day.days = int(each + 1)
	day.set_time(0.55)
	await _go(_ground(6.0, 9.0))
	await _wait(4.0)
	_check(amb.pollen > 0.3 and amb._pollen.emitting, "pollen floats in the summer sun")
	await _shot("e10_summer_evening.png")
	day.days = int(2 * each + 1)
	day.set_time(0.35)
	await _wait(3.0)
	_check(amb.leaves > 0.8 and amb._leaves.emitting and not amb._petals.emitting, "leaves come down in autumn")
	await _shot("e11_autumn.png")
	w.change("rain")
	w.strength = 1.0
	w.wet = 1.0
	await _wait(1.5)
	_check(amb.splashes > 0.8 and amb._rain.visible and amb.wings < 0.01, "rain splashes on the ground")
	_game._zoom = 0.55
	await _wait(1.2)
	await _shot("e12_rain.png")
	w.change("")
	w.strength = 0.0
	w._last = ""
	w.wet = 0.0


func _weather(inv) -> void:
	inv = _game.inventory
	var w = _game.weather
	var day = _game.day
	var player = _game.player
	_empty(inv)
	_game.hunting.bear._calm = 900.0
	day.stopped = true
	var each := Tuning.num("season_days")
	await _go(_ground(2.0, 7.0))
	_game._zoom = 1.0
	for i in 4:
		day.days = int(i * each + 1)
		day.set_time(0.35)
		if i == 3:
			w.snow = 1.0
		await _wait(0.8)
		_check(w.season() == ["Spring", "Summer", "Autumn", "Winter"][i], "day %d is in %s" % [day.days + 1, w.season()])
		await _shot("s%d_%s.png" % [i + 1, w.season().to_lower()])
	_check(w.cold_enough(), "it snows in winter")
	w.change("snow")
	w.strength = 0.9
	await _wait(7.0)
	day.set_time(0.35)
	await _wait(0.2)
	await _shot("s5_snowing.png")
	_check(w._snow.emitting and not w._rain.emitting, "snow falls")
	_game._zoom = 0.4
	await _wait(1.2)
	await _shot("s6_snow_close.png")
	day.set_time(0.85)
	await _wait(0.6)
	_game._zoom = 0.9
	await _wait(0.8)
	await _shot("s7_snow_night.png")
	# Cold.
	Tuning.values["cold_drain"] = 1.0
	_game.warmth = 60.0
	await _go(_ground(3.0, 12.0))
	var bare: float = _game.chill()
	_game.warmth = 60.0
	await _wait(2.0)
	var lost: float = 60.0 - _game.warmth
	_check(bare > 80.0 and lost > 0.9 and lost < 2.0, "a winter night in underwear is very cold (chill %d, lost %.1f in 2 s)" % [bare, lost])
	for part in ["shirt", "trousers", "shoes"]:
		inv.slots[inv.WORN[{"shirt": "body", "trousers": "legs", "shoes": "feet"}[part]]] = {"id": "linen_" + part, "count": 1}
	inv.changed.emit()
	_check(absf(bare - _game.chill() - 45.0) < 0.5, "linen clothes keep out much of it")
	_game.warmth = 10.0
	day.set_time(0.35)
	await _wait(2.0)
	await _shot("s8_frozen.png")
	_check(_game.hud.vitals._ice > 0.4, "frost creeps over the screen when she's freezing")
	await _go(_ground(2.2, 2.6))
	_game.warmth = 10.0
	await _wait(1.5)
	_check(_game.warmth > 18.0, "the campfire warms her up (%d)" % _game.warmth)
	Tuning.values["cold_drain"] = 0.0
	_game.warmth = 0.0
	Tuning.values["cold_drain"] = 1.0
	await _go(_ground(3.0, 12.0))
	_game.warmth = 0.0
	_game.health = 50.0
	await _wait(1.5)
	_check(_game.health < 49.2, "freezing takes health")
	_game.health = 100.0
	_game.warmth = 100.0
	# A roof.
	inv.add("wood", 40)
	var spot := _open_ground(3.5)
	await _go(spot + Vector3(0, 0.3, 4.0))
	var built: bool = await _build("floor", spot)
	var room = _game.builder.structures[-1]
	var back: Vector3 = room.position - room.basis.z * Structure.CELL * 0.5
	built = built and await _build("wall", back) and await _build("roof_flat", room.position)
	_check(built, "a small house is built")
	_game._zoom = 0.7
	await _go(room.position + Vector3(0, 0.3, 0))
	var out_: float = w.cold()
	_check(_game.builder.indoors(player.position) and _game.chill() < out_ - 45.0 - 25.0, "a roof keeps the cold off")
	await _wait(1.0)
	await _shot("s9_indoors.png")
	await _go(spot + Vector3(0, 0.3, 4.5))
	await _wait(1.0)
	await _shot("s10_snowy_roof.png")
	# Rain, in autumn.
	day.days = int(2 * each + 1)
	w.snow = 0.0
	w.change("rain")
	w.strength = 0.0
	w._last = "rain"
	w.strength = 1.0
	w.wet = 1.0
	inv.add("cotton_seed", 1)
	var plot = _game.farm.add_plot(Vector2i(-6, 8))
	await _go(Vector3(1.0, 0.2, 5.0))
	_game._zoom = 0.7
	await _wait(1.6)
	day.set_time(0.35)
	await _wait(0.2)
	await _shot("s11_rain.png")
	_check(w._rain.emitting and not w._snow.emitting, "rain falls in autumn")
	plot.sow("cotton")
	await _wait(1.3)
	_check(plot.wet > 0.5, "rain waters the plants")
	day.set_time(0.85)
	await _wait(1.0)
	await _shot("s12_rain_night.png")
	day.set_time(0.35)
	_game.save_game()
	var kept: Dictionary = SaveGame._read(SaveGame.path)["weather"]
	_check(kept["falling"] == "rain" and kept["days"] == day.days, "the weather and the season are saved")
	w.change("")
	w._left = 0.0
	var before: int = day.days
	day.stopped = false
	day.set_time(0.9999)
	Tuning.values["day_length"] = 60.0
	await _wait(0.5)
	_check(day.days == before + 1, "a new day begins at sunrise")
	Tuning.values["day_length"] = 1200.0
	w.skip_season()
	await _wait(0.2)
	_check(w.season() == "Winter", "the debug menu can skip to the next season")
	# On its own it rains and dries up again.
	day.days = 1
	w.held = false
	var came := []
	w.started.connect(func(kind): came.append(kind))
	for i in 40:
		w._left = 0.0
		await _wait(0.03)
	_check(came.size() > 5 and came.all(func(k): return k == "rain"), "in spring it rains now and then (%d of 40)" % came.size())
	w.held = true
	w.change("")
	w.strength = 0.0
	Tuning.values["cold_drain"] = 0.0
	_game._zoom = 1.0


## No backpack to begin with, a small one, a leather one, and what a tanning rack, a cauldron and a carpet do.
func _packs(inv) -> void:
	inv = _game.inventory
	var player = _game.player
	var hud = _game.hud
	_clear_ground(0.0, 9.0)
	_clear_ground(6.0, 11.0)
	var seen := func() -> Array: return player.body._woman._bones.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.visible).map(func(m): return String(m.name))
	_empty(inv)
	inv.slots[inv.BACK] = {}
	inv.changed.emit()
	_check(inv.room() == 8 and not seen.call().any(func(m): return "straps" in m), "no backpack: eight places, and nothing on her back")
	for i in 8:
		inv.slots[i] = {"id": "axe", "count": 1, "wear": 0}
	_check(not inv.add("fur", 1), "with those full nothing more can be carried")
	_game._say_full()
	_check("backpack" in hud._toast.text, "and she's told to make a backpack")
	await _press(KEY_TAB)
	await _wait(0.5)
	await _shot("p1_no_backpack.png")
	_check(hud._slots.filter(func(s): return s.index >= 8 and s.index < 32 and s.visible).is_empty(), "no backpack places are shown")
	await _press(KEY_TAB)
	_empty(inv)
	inv.add("hide", 2)
	inv.add("stick", 2)
	var once := {}
	for r in Items.CRAFT + Items.TABLE:
		once[r["makes"]] = once.get(r["makes"], 0) + 1
	_check(once.values().max() == 1, "nothing can be made in two places")
	_check(await _build("worktable", _ground(-4.0, 9.0)), "crafting table put down")
	var table = _game.builder.structures[-1]
	var to_table := func() -> void:
		await _go(table.position + table.basis.z * 1.3 + Vector3(0, 0.2, 0))
		player.face(table.position)
		await _wait(0.4)
		await _open_station("worktable")
	hud.select(7)
	await to_table.call()
	await _wait(0.2)
	await _shot("p2_make_backpack.png")
	await _click_recipe("small_backpack")
	await _press(KEY_ESCAPE)
	_check(inv.id_at(inv.BACK) == "small_backpack" and inv.count("hide") == 0 and inv.room() == 20, "a small backpack of hide goes straight on, with 12 more places")
	_check("small_backpack" in seen.call() and "worn_straps" in seen.call(), "and can be seen on her back")
	await _go(_ground(3.0, 6.0))
	player.body.rotation.y = player.camera_yaw + PI - 0.5
	_game._zoom = 0.24
	await _wait(1.0)
	await _shot("p3_small_backpack.png")

	# Taking it off only works when everything fits without it.
	for i in 12:
		inv.slots[i] = {"id": "axe", "count": 1, "wear": 0}
	inv.changed.emit()
	await _press(KEY_TAB)
	await _wait(0.5)
	await _shot("p4_backpack_open.png")
	var back: Control = hud._slots.filter(func(s): return s.part == "back")[0]
	await _click(back)
	_check(inv.id_at(inv.BACK) == "small_backpack" and inv.count("axe") == 12 and "fit" in hud._toast.text, "a full backpack can't be taken off, and nothing is lost")
	for i in range(3, 12):
		inv.slots[i] = {}
	inv.slots[15] = {"id": "stone", "count": 7}
	inv.changed.emit()
	await _click(back)
	_check(inv.id_at(inv.BACK) == "" and inv.count("small_backpack") == 1 and inv.count("stone") == 7 and range(8, 32).all(func(i): return inv.id_at(i) == ""), "an emptier one can, and its things move to the eight places")
	await _right_click_on(hud._slots.filter(func(s): return s.item == "small_backpack")[0])
	_check(inv.id_at(inv.BACK) == "small_backpack", "right-clicking it puts it back on")
	await _press(KEY_TAB)
	_empty(inv)

	# The linen one.
	hud.select(7)
	inv.add("linen", 4)
	await to_table.call()
	await _shot("p4_table.png")
	await _click_recipe("linen_backpack")
	await _press(KEY_ESCAPE)
	_check(inv.count("linen_backpack") == 1 and inv.count("linen") == 0, "a linen backpack is sewn at the crafting table")
	_game.change_clothes(inv.slots.find_custom(func(s): return s.get("id", "") == "linen_backpack"))
	_check(inv.id_at(inv.BACK) == "linen_backpack" and inv.room() == 26 and "linen_backpack" in seen.call() and not "small_backpack" in seen.call(), "it swaps with the small one, and holds 18")
	await _go(_ground(3.0, 6.0))
	player.body.rotation.y = player.camera_yaw + PI - 0.5
	await _wait(1.0)
	await _shot("p4_linen_backpack.png")
	_game.change_clothes(inv.slots.find_custom(func(s): return s.get("id", "") == "small_backpack"))
	_empty(inv)

	# The tanning rack: hides to leather, leather to clothes and a bigger backpack.
	Tuning.values["cook_time"] = 1.5
	_check(await _build("tanning_rack", _ground(3.0, 9.0)), "tanning rack put down")
	var rack = _game.builder.structures[-1]
	hud.select(7)
	await _go(rack.position + rack.basis.z * 1.3 + Vector3(0, 0.2, 0))
	player.face(rack.position)
	inv.add("hide", 2)
	inv.add("wood", 2)
	await _wait(0.4)
	await _open_station("tanning_rack")
	await _click_recipe("leather")
	await _wait(0.4)
	await _shot("p5_tanning.png")
	_check(inv.count("hide") == 1 and inv.count("wood") == 1 and rack._door.visible, "a hide hangs on the rack")
	await _wait(1.8)
	_check(inv.count("leather") == 1 and not rack._door.visible, "and becomes leather")
	inv.add("leather", 11)
	inv.add("linen", 5)
	await _press(KEY_ESCAPE)
	await to_table.call()
	for id in ["leather_jacket", "leather_trousers", "leather_boots"]:
		await _click_recipe(id)
	_check(inv.outfit().size() == 4 and inv.outfit().get("body", "") == "leather_jacket" and inv.count("leather") == 4, "a jacket, trousers and boots are sewn from it")
	_check(is_equal_approx(inv.clothes_give("warm"), Tuning.num("leather_warm")) and Tuning.num("leather_warm") > Tuning.num("linen_warm"), "a full leather outfit is warmer than linen")
	inv.slots[17] = {"id": "stone", "count": 5}
	await _click_recipe("leather_backpack")
	_check(inv.count("leather_backpack") == 1 and inv.id_at(inv.BACK) == "small_backpack", "a leather backpack too")
	await _press(KEY_ESCAPE)
	for i in 32:
		if inv.id_at(i) == "leather_backpack":
			_game.change_clothes(i)
			break
	_check(inv.id_at(inv.BACK) == "leather_backpack" and inv.count("small_backpack") == 1 and inv.room() == 32 and inv.count("stone") == 5, "it swaps with the small one, and holds 24")
	await _go(_ground(3.0, 6.0))
	for each in [["front", 0.4], ["back", PI - 0.5]]:
		player.body.rotation.y = player.camera_yaw + each[1]
		await _wait(0.8)
		await _shot("p6_leather_%s.png" % each[0])
	Tuning.values["leather_uses"] = 2.0
	_game.health = 100.0
	_game._bitten(_game.hunting.packs[0].wolves[0], "wolf_bite", "wolves")
	_check(_game.health > 80.5, "bites hurt less than in linen (%.1f)" % _game.health)
	_check(Items.repair_cost("leather_jacket").has("leather") and inv.id_at(inv.BACK) == "leather_backpack" and not inv.slots[inv.BACK].get("wear", 0), "leather is mended with leather, and backpacks don't wear out")
	Tuning.values["leather_uses"] = 30.0
	_game.health = 100.0
	_game.save_game()
	_check(SaveGame._read(SaveGame.path)["slots"][35]["id"] == "leather_backpack", "the backpack is saved")

	# The cauldron.
	_empty(inv)
	_check(await _build("cauldron", _ground(0.5, 9.0)), "cauldron put down")
	var pot = _game.builder.structures[-1]
	hud.select(7)
	await _go(pot.position + Vector3(0, 0.2, 1.5))
	player.face(pot.position)
	inv.add("herb", 3)
	inv.add("berries", 2)
	await _wait(0.4)
	await _open_station("cauldron")
	_check(not pot.lit() and not pot._puffs[0].emitting, "a new cauldron has no fire under it")
	await _shot("p7_cold.png")
	await _click_recipe("potion")
	_check(pot.pot.is_empty() and inv.count("herb") >= 3, "and can't brew without one (%s, %d herbs)" % [pot.pot.waiting, inv.count("herb")])
	var stored := [{"id": "wood", "count": 2}]
	var nearby: Callable = inv.nearby
	inv.nearby = func() -> Array: return [stored]
	await _wait(0.2)
	await _click(hud.stations["cauldron"].fuel_button())
	_check(pot.lit() and pot.fuel > 20.0 and stored[0]["count"] == 1, "wood from a chest nearby lights it")
	inv.nearby = nearby
	await _click_recipe("potion")
	await _wait(0.9)
	await _shot("p7_brewing.png")
	_check(pot._glow.visible and pot._puffs[1].emitting, "it bubbles over its own fire")
	await _wait(1.2)
	_check(inv.count("potion") == 1 and inv.count("berries") == 0, "and makes a potion")
	_game.save_game()
	_check(SaveGame._read(SaveGame.path)["built"].any(func(s): return s[0] == "cauldron" and s[3]["fuel"] > 10.0), "its fire is saved")
	pot.pot.put("potion")
	pot.fuel = 0.0
	await _wait(1.8)
	_check(pot.pot.waiting.size() == 1 and not pot._puffs[1].emitting, "brewing stops when the fire goes out")
	pot.pot.waiting.clear()
	await _press(KEY_ESCAPE)
	await _wait(0.5)
	Tuning.values["cook_time"] = 6.0

	# The carpet lies flat in a house, with furniture on it.
	_check(not await _build("carpet", _ground(7.0, 7.0)), "a carpet doesn't go on the grass")
	inv.remove("carpet", 1)
	var home := _ground(6.0, 11.0)
	_check(await _build("floor", home), "a floor for it")
	var boards = _game.builder.structures[-1]
	for side in Builder.SIDES:
		_game.builder._add("wall", boards.position + boards.basis * side * Structure.CELL / 2.0, boards.rotation.y + atan2(side.x, side.z))
	_check(await _build("carpet", boards.position + Vector3(0.4, 0, 0.3)), "a carpet fits in a house of one square")
	for i in 5:
		_game.builder.pack_up(_game.builder.structures[-1])
	await _wait(0.1)
	_check(await _build("carpet", boards.position + Vector3(0.9, 0, 0)), "a carpet goes on the boards")
	var rug = _game.builder.structures[-1]
	_check(await _build("worktable", rug.position), "furniture stands on it")
	_check(absf(_game.builder.structures[-1].position.x - rug.position.x) < 0.6, "right where it lies")
	_check(not await _build("carpet", rug.position + Vector3(0.3, 0, 0)), "two carpets don't overlap")
	inv.remove("carpet", 1)
	await _go(rug.position + Vector3(-0.8, 0.3, 1.6))
	_game._zoom = 0.4
	await _wait(1.0)
	await _shot("p8_carpet.png")
	_empty(inv)
	_game._zoom = 1.0


func _open_station(kind: String) -> void:
	for i in 5:
		if _game._action == "pickup":  # loose sticks beside it come first
			await _press(KEY_F)
			await _wait(0.4)
	_check(_game._action == kind, "standing at the %s (%s)" % [kind, _game._action])
	await _press(KEY_F)
	await _wait(0.3)


## Sewing, wearing, wearing out and mending clothes (the backpack counts as one of the four things worn).
func _clothes(inv) -> void:
	inv = _game.inventory
	var player = _game.player
	var hud = _game.hud
	var seen := func() -> Array: return player.body._woman._bones.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.visible).map(func(m): return String(m.name))
	_empty(inv)
	# Exactly these can be seen, besides her head and hands and what's on her back.
	var shows := func(pieces: Array) -> bool:
		var there: Array = seen.call().filter(func(m): return not m.ends_with("_backpack") and not m.ends_with("_straps"))
		there.sort()
		pieces = pieces + ["her"]
		pieces.sort()
		return there == pieces
	_check(inv.outfit().size() == 1 and shows.call(["undershirt", "arms", "shorts", "legs", "feet"]) and "worn_straps" in seen.call(), "she starts with only a backpack to her name")
	_clear_ground(3.0, 8.0)
	await _go(_ground(3.0, 6.0))
	player.body.rotation.y = player.camera_yaw + 0.4
	_game._zoom = 0.24
	await _wait(1.2)
	await _shot("w1_underwear.png")
	inv.add("worktable", 1)
	_check(await _build("worktable", _ground(3.0, 8.0)), "table put down")
	var loom = _game.builder.structures[-1]
	hud.select(7)
	await _go(loom.position + loom.basis.z * 1.1 + Vector3(0, 0.2, 0))
	player.face(loom.position)
	inv.add("linen", 9)
	await _wait(0.5)
	for i in 5:
		if _game._action == "pickup":  # loose sticks beside it come first
			await _press(KEY_F)
			await _wait(0.4)
	await _press(KEY_F)
	await _wait(0.3)
	await _shot("w2_loom.png")
	await _click_recipe("linen_shirt")
	_check(inv.outfit().get("body", "") == "linen_shirt" and inv.count("linen") == 6, "a linen shirt can be sewn, and goes straight on")
	await _click_recipe("linen_trousers")
	await _click_recipe("linen_shoes")
	_check(inv.outfit().size() == 4 and inv.outfit().get("legs", "") == "linen_trousers" and inv.outfit().get("feet", "") == "linen_shoes" and shows.call(["linen_shirt", "arms", "linen_trousers", "linen_shoes", "ankles"]) and "linen_straps" in seen.call(), "trousers and shoes too")
	await _press(KEY_ESCAPE)
	await _go(_ground(3.0, 5.0))
	player.body.rotation.y = player.camera_yaw + 0.4
	await _wait(0.8)
	await _shot("w3_dressed.png")
	await _press(KEY_TAB)
	await _wait(0.6)
	await _shot("w4_backpack.png")
	var worn_slot := func(part: String) -> Control: return hud._slots.filter(func(s): return s.part == part)[0]
	await _click(worn_slot.call("feet"))
	_check(not inv.outfit().has("feet") and inv.count("linen_shoes") == 1 and shows.call(["linen_shirt", "arms", "linen_trousers", "feet"]), "clicking what she's wearing takes it off")
	inv.add("berries", 3)
	var berries: Control = hud._slots.filter(func(s): return s.item == "berries")[0]
	var shoes: Control = hud._slots.filter(func(s): return s.item == "linen_shoes")[0]
	await _drag(berries, worn_slot.call("feet"))
	_check(not inv.outfit().has("feet") and inv.count("berries") == 3, "berries can't be worn as shoes")
	await _drag(shoes, worn_slot.call("feet"))
	_check(inv.outfit().get("feet", "") == "linen_shoes", "dragging shoes onto her feet puts them on")
	await _click(worn_slot.call("legs"))
	await _wait(0.4)
	await _shot("w5_half_dressed.png")
	await _right_click_on(hud._slots.filter(func(s): return s.item == "linen_trousers")[0])
	_check(inv.outfit().size() == 4, "right-clicking clothes puts them on")
	await _press(KEY_TAB)

	# Bites hurt less, and wear the clothes out.
	Tuning.values["linen_uses"] = 3.0
	_game.health = 100.0
	_game._bitten(_game.hunting.packs[0].wolves[0], "wolf_bite", "wolves")
	_check(absf(_game.health - 80.0) < 0.6, "a bite hurts a fifth less in full linen (%.1f)" % _game.health)
	_check(int(inv.slots[inv.WORN["body"]].get("wear", 0)) == 1, "and wears the clothes a little")
	_game.save_game()
	_check(SaveGame._read(SaveGame.path)["slots"][32]["id"] == "linen_shirt", "what she wears is saved")
	inv.add("linen", 1)
	var had: int = inv.count("linen")
	_check(Items.repair_cost("linen_shirt") == {"linen": 1} and inv.repair(inv.WORN["body"]) and inv.count("linen") == had - 1, "clothes can be mended with linen")
	inv.slots[inv.WORN["feet"]]["wear"] = 2
	_game.health = 100.0
	_game._bitten(_game.hunting.packs[0].wolves[0], "wolf_bite", "wolves")
	await _wait(0.3)
	_check(not inv.outfit().has("feet") and "feet" in seen.call() and not "linen_shoes" in seen.call() and "torn" in hud._toast.text, "worn-out shoes fall apart")
	Tuning.values["linen_uses"] = 12.0
	inv.take_loot()
	_check(inv.outfit().size() == 3, "clothes stay on when you're knocked out")
	_game.discard(inv.WORN["body"])
	_game.discard(inv.WORN["legs"])
	inv.add("linen_shoes", 1)
	_game.discard(8 if inv.id_at(8) != "" else 0)
	await _wait(0.5)
	await _shot("w6_on_the_ground.png")
	_game.health = 100.0
	_game._zoom = 1.0


## Healing herbs, potions, bites that bleed, and bandages.
func _healing(inv) -> void:
	inv = _game.inventory
	var player = _game.player
	var hud = _game.hud
	_empty(inv)
	_game.hunting.bear._calm = 900.0
	var herbs: Array = _game.scenery.pickups.filter(func(p): return p.item == "herb")
	var closest := INF
	for h in herbs:
		closest = minf(closest, Vector2(h.position.x, h.position.z).length())
	_check(herbs.size() >= 25 and closest > 8.0 and closest < 22.0, "healing herbs grow wild (%d, nearest %.0f m from camp)" % [herbs.size(), closest])
	herbs.sort_custom(func(a, b): return Vector2(a.position.x, a.position.z).length() < Vector2(b.position.x, b.position.z).length())
	var herb = herbs[0]
	await _go(herb.position + Vector3(0, 0.2, 1.3))
	player.body.rotation.y = PI
	_game._zoom = 0.6
	await _wait(1.0)
	await _shot("h1_herb.png")
	_check(_game._action == "pickup" and hud._prompt_label.text == "Pick up healing herb", "they can be picked (%s)" % hud._prompt_label.text)
	herb = _game._target  # they grow close together
	await _press(KEY_F)
	await _wait(0.6)
	_check(inv.count("herb") >= 1 and not herb.ready_to_take, "picked a herb")
	Tuning.values["herb_regrow"] = 1.0
	await _go(_ground(herb.position.x + 6.0, herb.position.z))
	await _wait(1.0)
	_check(herb.ready_to_take, "herbs grow back")
	Tuning.values["herb_regrow"] = 480.0
	_empty(inv)
	inv.add("herb", 3)
	inv.add("berries", 2)
	await _press(KEY_C)
	await _click(hud._tabs["Medicine"])
	await _wait(0.9)  # until the page has turned
	await _shot("h2_medicine.png")
	await _click_recipe("bandage")
	await _press(KEY_C)
	_check(inv.count("bandage") == 1 and inv.count("herb") == 0, "3 herbs make 1 bandage")
	inv.add("bandage", 1)
	_check(not hud._recipe_buttons.any(func(e): return e["recipe"]["makes"] == "potion" and not e.has("kind") and e["button"].is_visible_in_tree()) and not Items.CRAFT.any(func(r): return r["makes"] == "potion"), "potions aren't made by hand any more")
	inv.add("potion", 1)

	# A bite that bleeds.
	await _go(_ground(3.0, 6.0))
	player.body.rotation.y = player.camera_yaw
	_game.health = 90.0
	_game.hunger = 30.0  # too hungry to heal by itself, so the sums below come out right
	Tuning.values["bleed_chance"] = 100.0
	_game._bitten(_game.hunting.packs[0].wolves[0], "wolf_bite", "wolves")
	await _wait(0.2)
	await _shot("h3_bitten.png")
	_check(_game.bleeding > 28.0, "a bite can start a bleed")
	var had: float = _game.health
	await _wait(3.0)
	_check(_game.health < had - 1.2 and _game.health > had - 3.5, "which drains health slowly (%.1f in 3 s)" % (had - _game.health))
	await _shot("h4_bleeding.png")
	Tuning.values["bleed_chance"] = 0.0
	_game.bleeding = 0.0
	_game._bitten(_game.hunting.packs[0].wolves[0], "wolf_bite", "wolves")
	await _wait(0.7)
	_check(_game.bleeding <= 0.0, "and not every bite does")
	_game.start_bleeding()
	_game._zoom = 0.24
	await _hold("bandage")
	await _wait(0.4)
	player.body.rotation.y = player.camera_yaw + 0.3
	await _shot("h5_bandage_held.png")
	_game.use_held()
	for i in 4:
		await _wait(0.4)
		await _shot("h6_wrapping%d.png" % i)
	await _wait(0.5)
	_check(_game.bleeding <= 0.0 and inv.count("bandage") == 1, "a bandage stops it")
	_check(player._wrap != null and player._roll == null, "and stays on her arm")
	await _shot("h7_wrapped.png")
	_game.use_held()
	await _wait(0.3)
	_check(inv.count("bandage") == 1, "a bandage isn't wasted when there's no bleeding")

	# Very low health, then a potion.
	var beats := [0]
	hud.heart_beat.connect(func(): beats[0] += 1)
	_game.health = 12.0
	await _wait(2.4)
	await _shot("h8_low.png")
	var seen: Image = Image.load_from_file(_folder.path_join("h8_low.png"))
	var edge := seen.get_pixel(20, seen.get_height() / 2)
	_check(hud.vitals._rect.size.x > 1000.0 and edge.r > edge.g * 1.25 and beats[0] >= 2, "the edges go red and the heart beats when health is very low (%d beats)" % beats[0])
	await _press(KEY_TAB)
	await _right_click_on(hud._slots.filter(func(s): return s.item == "potion")[0])
	for i in 4:
		await _wait(0.3)
		await _shot("h9_drinking%d.png" % i)
	await _wait(1.6)
	_check(_game.health > 57.0 and _game.health < 66.0 and inv.count("potion") == 0, "a potion gives back a lot of health (%d)" % _game.health)
	await _wait(0.6)
	_check(hud.vitals.strength < 0.1, "and the red goes away")
	await _shot("h10_better.png")
	_game.start_bleeding()
	_game.health = 3.0
	_game.bleeding = 20.0
	_game.save_game()
	_check(SaveGame._read(SaveGame.path)["bleeding"] > 19.0, "bleeding is saved")
	Tuning.values["bleed_drain"] = 100.0
	await _wait(1.6)
	_check(_game.dead, "bleeding can knock you out")
	Tuning.values["bleed_drain"] = 20.0
	await _wait(5.0)
	_check(not _game.dead and _game.bleeding <= 0.0, "and it's over when you wake up")
	_game._zoom = 1.0
	_game.hunger = 100.0


func _right_click_on(control: Control) -> void:
	await _click(control, MOUSE_BUTTON_RIGHT)


## Growing cotton and weaving it into linen.
func _cotton(inv) -> void:
	inv = _game.inventory
	var player = _game.player
	var farm = _game.farm
	_empty(inv)
	inv.add("hoe", 1)
	inv.add("can", 1)
	inv.add("cotton_seed", 1)
	var cell := _garden(2)
	await _go(_beside(cell))
	player.body.rotation.y = PI
	await _hold("hoe")
	_game._aim_override = farm._middle(cell)
	await _press(KEY_F)
	await _wait(0.8)
	_game._aim_override = Vector3.INF
	_game.hud.select(6)
	await _wait(0.3)
	await _press(KEY_F)
	await _wait(0.7)
	var plot = farm.plots.values()[0]
	_check(plot.plant == "cotton" and inv.count("cotton_seed") == 0, "cotton seeds can be planted")
	_game._zoom = 0.6
	plot.water()
	for stage in [0.35, 0.7, 1.0]:
		plot.growth = stage
		plot._show()
		await _wait(0.5)
		await _shot("c1_growing_%d.png" % int(stage * 100))
	_check(plot._fruit.visible, "ripe cotton bursts open")
	await _press(KEY_F)
	await _wait(0.7)
	_check(inv.count("cotton") == 4 and plot.plant == "", "it gives 4 cotton")
	inv.add("wood", 6)
	inv.add("stick", 6)
	await _press(KEY_C)
	await _click(_game.hud._tabs["Workshop"])
	await _click_recipe("loom")
	await _press(KEY_C)
	_check(inv.count("loom") == 1, "a loom can be made")
	var room := _open_ground(3.0)
	await _go(_ground(room.x, room.z - 2.0))
	_check(await _build("loom", room), "and put down")
	var loom = _game.builder.structures[-1]
	_game.hud.select(7)
	await _go(loom.position + loom.basis.z * 1.1 + Vector3(0, 0.2, 0))
	player.face(loom.position)
	await _wait(0.6)
	_check(_game._action == "loom", "it can be used")
	await _shot("c2_loom.png")
	await _press(KEY_F)
	await _wait(0.3)
	await _shot("c3_loom_menu.png")
	for entry in _game.hud._recipe_buttons:
		if entry["recipe"]["makes"] == "linen":
			await _click(entry["all"])
	await _wait(0.8)
	await _shot("c4_weaving.png")
	_check(inv.count("cotton") == 0 and loom.pot.waiting.size() >= 1 and loom._work > 0.3, "weaving uses the cotton")
	await _wait(3.8)
	_check(inv.count("linen") == 2, "4 cotton makes 2 linen")
	await _press(KEY_F)
	_game._zoom = 1.0


func _iron_touch(inv) -> void:
	_empty(inv)
	await _workshop()
	_empty(inv)
	inv.add("iron_axe", 1, 200)
	inv.add("iron", 5)
	for thing in [["worktable"], ["furnace"], ["bench"]]:
		await _stand_at(thing[0])
		await _wait(0.3)
		await _shot("it_%s_near.png" % thing[0])
		await _tap("action")
		await _wait(0.2)
		_check(_game.hud.station_open() == thing[0], "the big button opens the " + thing[0])
		await _shot("it_%s.png" % thing[0])
		await _tap("close")
		_check(not _game.hud.menu_open(), "Close shuts it")
	# A vein: the right tool comes out by itself.
	for p in _game.hunting.packs:
		p.calm = 900.0
	inv.add("iron_pickaxe", 1)
	var vein = _game.scenery.harvestables.filter(func(h): return h.kind == "iron" and h.position.x < -50.0)[0]
	await _go(vein.position + Vector3(1.3, 0.3, 0.6))
	await _wait(0.3)
	await _shot("it_vein.png")
	_check(_game.touch.buttons()["action"]["text"] == "Mine", "the button says Mine by iron")
	await _finger(0, _game.touch.buttons()["action"]["at"], true)
	await _wait(5.0)
	await _finger(0, _game.touch.buttons()["action"]["at"], false)
	_check(not vein.alive and _game.held_item() == "iron_pickaxe", "holding it mines the vein")


## Animals find their way out of and round trees and boulders.
func _stuck() -> void:
	var hunt: Hunting = _game.hunting
	hunt.truce = true
	_game.hunger = 100.0
	var rocks: Array = _game.scenery.harvestables.filter(func(h: Harvestable) -> bool:
		return h.position.length() > 16.0 and h.position.length() < 45.0 and hunt.clear_spot(h.position, 0.4) != Vector3.INF)
	_game.player.position = rocks[0].position + Vector3(4, 0.3, 4)
	var put: Array[Animal] = [hunt.deer[0], hunt.deer[1], hunt.turkeys[0], hunt.bunnies[0]]
	for i in put.size():
		var h: Harvestable = rocks[i * 3]
		put[i].position = h.position
	var inside: Array = put.map(func(a: Animal) -> bool: return not hunt.can_stand(a.position.x, a.position.z, 0.3))
	_check(inside.all(func(b: bool) -> bool: return b), "four animals start off inside something")
	# Walked by hand, since the far ones stand still.
	for a in put:
		if a is Bunny:
			continue
		a.set_process(false)
		var out := false
		for step in 240:
			a.walk(0.7, 1.4, 1.0 / 60.0, 0.4)
			if hunt.can_stand(a.position.x, a.position.z, 0.4):
				out = true
				break
		_check(out, "%s gets out of what it was in" % (a.get_script() as Script).get_global_name())
	(hunt.bunnies[0] as Bunny).startle()
	hunt.bunnies[0]._next_hop()
	_check(hunt.can_stand(hunt.bunnies[0]._to.x, hunt.bunnies[0]._to.z), "a rabbit jumps clear")
	# Straight at trees and boulders: it has to come out on the other side.
	var past := 0
	var tried := 0
	var deer: Deer = hunt.deer[0]
	for i in mini(rocks.size(), 60):
		var h: Harvestable = rocks[i]
		var way := i * 1.3
		var from := h.position - Vector3(sin(way), 0, cos(way)) * 2.6
		if not hunt.can_stand(from.x, from.z, 0.4):
			continue
		tried += 1
		deer.position = hunt.ground(from.x, from.z)
		for step in 60 * 8:
			deer.walk(way, 1.4, 1.0 / 60.0, 0.4)
			var along := (deer.position - h.position).dot(Vector3(sin(way), 0, cos(way)))
			if along > 1.5:
				past += 1
				break
	_check(tried > 10 and past >= tried * 0.9, "deer walk round trees and boulders (%d of %d)" % [past, tried])
	for a in put:
		a.set_process(true)


## The pond freezes over in winter: no fishing or drinking there, but the river runs. Nothing grows.
func _winter_water(inv, each: float) -> void:
	var w = _game.weather
	var day = _game.day
	var fishing = _game.fishing
	var P := Terrain.POND
	var player = _game.player
	inv.changed.emit()
	day.days = int(2 * each + 1)
	w.ice = 0.0
	w.change("")
	w.strength = 0.0
	day.set_time(0.35)
	Tuning.values["cold_drain"] = 0.0
	_game._zoom = 0.75
	await _go(_ground(P.x + Terrain.POND_RADIUS + 0.6, P.y + 1.0))
	_game.thirst = 40.0
	await _wait(0.6)
	_check(_game._action == "drink", "in autumn the pond is water to drink")
	var splashes := []
	fishing.splashed.connect(func(at: Vector3, _loud: float) -> void: splashes.append(at))
	fishing.leap()
	var highest := 0.0
	for i in 9:
		await _wait(0.1)
		highest = maxf(highest, fishing._leaper.position.y - Terrain.WATER_LEVEL)
		if i == 3 or i == 4:
			await _shot("s13_fish_%d.png" % i)
	for i in 12:  # another one may have jumped meanwhile
		await _wait(0.1)
		if splashes.size() >= 2 and not fishing._leaper.visible:
			break
	_check(highest > 0.4 and splashes.size() >= 2 and not fishing._leaper.visible, "a fish leaps out of the pond and falls back in (%.2f m)" % highest)
	fishing.leap(true)
	await _wait(0.4)
	_check(Vector2(fishing._leaper.position.x, fishing._leaper.position.z).distance_to(Terrain.FALLS) < 3.5, "and one by the waterfall")
	# Winter.
	var bush: BerryBush = _game.bushes[1]
	bush.regrow()
	var plot = _game.farm.add_plot(Vector2i(-6, 10))
	plot.sow("carrot")
	plot.growth = 0.5
	plot.water()
	day.days = int(3 * each + 1)
	w.ice = 1.0
	w.snow = 1.0
	await _wait(0.5)
	var grown: float = plot.growth
	_check(not _game._near_water(_game.player.position) and w.frozen(), "in winter the pond is frozen")
	inv.slots[0] = {"id": "rod", "count": 1}
	inv.changed.emit()
	await _press(KEY_1)
	await _wait(0.4)
	_check(_game._action != "fish", "no fishing through the ice")
	await _shot("s14_frozen_pond.png")
	await _press(KEY_F)
	_check(fishing.state == Fishing.State.IDLE, "and casting does nothing")
	inv.slots[0] = {}
	inv.changed.emit()
	# Walking and running onto the ice from the shore, all the way round, without a jump.
	var under := 0
	var tried := 0
	for i in 12:
		var way := Vector2.from_angle(i * TAU / 12.0)
		var from: Vector2 = P + way * (Terrain.POND_RADIUS + 1.6)
		if _game._terrain.in_river(from.x, from.y, 0.8) or not _game.scenery.near(from.x, from.y).filter(func(h): return h.alive and Vector2(h.position.x, h.position.z).distance_to(from) < 0.9).is_empty():
			continue
		tried += 1
		await _go(_ground(from.x, from.y) + Vector3(0, 0.1, 0))
		await _wait(0.15)
		var turn := Vector3(-way.x, 0, -way.y).rotated(Vector3.UP, -player.camera_yaw)
		for key in [["move_left", -turn.x], ["move_right", turn.x], ["move_up", -turn.z], ["move_down", turn.z]]:
			if key[1] > 0.0:
				Input.action_press(key[0], key[1])
		if i % 2:
			Input.action_press("run")
		await _wait(0.75)
		for key in ["move_left", "move_right", "move_up", "move_down", "run"]:
			Input.action_release(key)
		if Vector2(player.position.x, player.position.z).distance_to(P) > Terrain.POND_RADIUS:
			tried -= 1  # a rock was in the way
		elif player.position.y < Terrain.WATER_LEVEL - 0.06:
			under += 1
			print("      from ", i, " at ", player.position)
	_check(tried >= 6 and under == 0, "walking in from the shore steps up onto the ice (%d of %d)" % [tried - under, tried])
	await _go(Vector3(P.x + 1.0, 0.4, P.y))
	await _wait(0.8)
	_check(_game._terrain.pond_distance(_game.player.position.x, _game.player.position.z) < 2.0 and _game.player.position.y > Terrain.WATER_LEVEL - 0.05, "she can walk on the ice")
	await _shot("s15_on_the_ice.png")
	_check(not bush.can_pick() and bush.harvest() == 0 and not bush._berries.visible, "bushes have no berries")
	_check(absf(plot.growth - grown) < 0.001 and not plot.thirsty(), "plants wait")
	# On the bank a little way downstream.
	var path: PackedVector2Array = _game._terrain.outflow
	for i in range(1, path.size() - 1):
		var side := (path[i + 1] - path[i]).normalized().orthogonal()
		var width: float = _game._terrain.river_at(path[i].x, path[i].y).z
		var q: Vector2 = path[i] + side * (width + 0.35)
		var kinds: Array = _game.scenery.near(q.x, q.y).filter(func(h): return h.alive and Vector2(h.position.x, h.position.z).distance_to(q) < 3.0)
		if _game._terrain.pond_distance(q.x, q.y) > Terrain.POND_RADIUS + 3.0 and q.length() < Player.LIMIT - 2.0 and kinds.is_empty():
			await _go(_ground(q.x, q.y))
			await _wait(0.4)
			if _game._action == "drink":
				break
	_check(_game._action == "drink", "but the river still runs, to drink from")
	await _shot("s16_river_in_winter.png")
	day.days = 1
	w.snow = 0.0
	await _wait(0.4)
	w.ice = 0.0
	await _wait(0.4)
	_check(bush.can_pick() and bush._berries.visible and plot.growth > grown and not w.frozen(), "and in spring it all comes back")
	_game.farm.remove_plot(plot)
	_game.thirst = 100.0
	_game._zoom = 1.0
	Tuning.values["cold_drain"] = 1.0
