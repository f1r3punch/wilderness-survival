class_name TouchControls
extends CanvasLayer
## iPad controls: an unseen thumb stick on the left, one finger on the right to look around, two fingers
## anywhere to turn and zoom like a map, one big
## button that does whatever makes sense, and a Menu button.
## Fingers are read directly, so walking and pressing a button at the same time both work.

const STICK := 95.0  # ring radius
const RUN_PUSH := 1.25  # push this far past the ring to run

## True on an iPad or phone, or when the game is started with "-- --touch" to try it on a PC.
## The Menu can switch it while playing.
static var on: bool = OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()

var _game: Node3D
var _hud: Hud
var _canvas := Control.new()
var _stick_finger := -1
var _stick_from := Vector2.ZERO
var _stick_at := Vector2.ZERO
const PAIR_TIME := 0.18  # two fingers landing this close together are a map gesture, not the thumb stick
const PAIR_GAP := 620.0
var _stick_since := 0
var _look_since := 0
var _looking := {}  # finger -> where it is
var _action_finger := -1


func setup(game: Node3D, hud: Hud) -> void:
	_game = game
	_hud = hud
	layer = 2
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)


func _size() -> Vector2:
	return _canvas.get_viewport_rect().size


## Where each round button sits right now: name -> {"at", "r", "text", "icon"}.
func buttons() -> Dictionary:
	var out := {}
	if _game.dead:
		return out
	var s := _size()
	var settings: PanelContainer = _game.debug.panel
	out["menu"] = {"at": Vector2(s.x - 66, 62), "r": 44.0, "text": "Menu", "icon": ""}
	if _game.settings.is_open() or settings.visible:
		return out
	out["bag"] = {"at": Vector2(s.x - 66, 164), "r": 44.0, "text": "Bag", "icon": ""}
	out["make"] = {"at": Vector2(s.x - 66, 266), "r": 44.0, "text": "Make", "icon": ""}
	var big := Vector2(s.x - 250, s.y - 330)  # where a thumb rests while looking around
	if _hud.menu_open():
		if _hud.open_book():  # the journal is wide: stay beside it
			out["close"] = {"at": Vector2(s.x - 84, 392), "r": 68.0, "text": "Close", "icon": ""}
		else:
			out["close"] = {"at": big, "r": 84.0, "text": "Close", "icon": ""}
		return out
	var plan := _plan()
	out["action"] = {"at": big, "r": 84.0, "text": plan[0], "icon": plan[1]}
	var side := big + Vector2(-175, -75)
	var item: String = _game.held_item()
	var held: String = _game.held_kind()
	if Items.is_structure(item) or (held == "hoe" and _game._action == "till"):
		out["turn"] = {"at": side, "r": 54.0, "text": "Turn", "icon": ""}
	elif held == "spear":
		out["throw"] = {"at": side, "r": 54.0, "text": "Throw", "icon": item}
	elif held == "bow":
		out["shoot"] = {"at": side, "r": 54.0, "text": "Shoot", "icon": _game.next_arrow()}
	elif held == "torch":
		out["stand"] = {"at": side, "r": 54.0, "text": "Stand", "icon": item}
	elif _game._soil_to_remove():
		out["pack"] = {"at": side, "r": 54.0, "text": "Remove", "icon": ""}
	elif _game._action in ["remove", "bush"] and _game._removable():
		out["pack"] = {"at": side, "r": 54.0, "text": "Remove", "icon": ""}
	elif _game._action in ["structure", "door"] + Structure.STORES.keys() + Structure.STATIONS:
		out["pack"] = {"at": side, "r": 54.0, "text": "Pack up", "icon": ""}
	out["jump"] = {"at": big + Vector2(-150, 105), "r": 54.0, "text": "Jump", "icon": ""}
	return out


## Puts the best tool of a sort into the camper's hands.
func _take_out(kind: String) -> void:
	var i: int = _game.inventory.best_of(kind)
	if i < 0:
		return
	if i >= Inventory.HOTBAR:
		var to := _hud.selected
		for j in Inventory.HOTBAR:
			if _game.inventory.id_at(j) == "":
				to = j
				break
		_game.inventory.swap(i, to)
		i = to
	_hud.select(i)
	_game.player.hold(_game.held_item())


## What the big button would do: [word, icon, the tool to take out first, "interact" / "use" / ""].
func _plan() -> Array:
	var item: String = _game.held_item()
	var held: String = _game.held_kind()
	var action: String = _game._action
	if action == "stand":
		return ["Get up", "wood", "", "interact"]
	# A rabbit in reach, or a thirst already quenched by the pond: get the right thing out unasked.
	if action in ["", "harvest", "drink"] and not _game.hands_full() and held != "spear" and _game.inventory.best_of("spear") >= 0 \
			and _game.hunting.nearest(_game.player.position, Hunting.STAB_REACH):
		return ["Stab", "spear", "spear", "interact"]
	var here: Vector3 = _game.player.position
	if action == "drink" and _game.thirst > 85.0 and not _game.weather.frozen() and _game.inventory.best_of("rod") >= 0 \
			and Vector2(here.x, here.z).distance_to(Terrain.POND) < Terrain.POND_RADIUS + 1.4:
		return ["Fish", "rod", "rod", "interact"]
	# Thirsty plants somewhere, an empty can and water right here.
	if action == "drink" and _game.farm.water < 3 and not _game.farm.plots.is_empty() and _game.thirst > 40.0 and _game.inventory.best_of("can") >= 0:
		return ["Fill", "can", "can", "fill"]
	match action:
		"sit":
			return ["Sit", "wood", "", "interact"]
		"trade":
			return ["Trade", "coin", "", "interact"]
		"take_torch":
			return ["Take", "torch", "", "interact"]
		"torch":
			return ["Swing", "torch", "", "use"]
		"till":
			return ["Dig", "hoe", "", "interact"]
		"fill":
			return ["Fill", "can", "", "interact"]
		"plot":
			var plot := _game._target as Soil
			match _game._job(plot):
				"pick":
					return ["Pick", plot.plant, "", "interact"]
				"plant":
					return ["Plant", _game.seed_to_plant(), "", "interact"]
				"feed":
					return ["Feed", "compost", "", "interact"]
				"water":
					return ["Water", "can", "can", "interact"]
		"pickup":
			return ["Pick up", (_game._target as Pickup).item, "", "interact"]
		"sleep":
			return ["Sleep", (_game._target as Structure).kind, "", "interact"]
		"door":
			return ["Close" if (_game._target as Structure).open else "Open", "door", "", "interact"]
		"chest", "larder", "compost_bin":
			return ["Open", action, "", "interact"]
		"stove":
			if not (_game._target as Structure).pot.ready.is_empty():
				return ["Take", (_game._target as Structure).pot.ready.keys()[0], "", "interact"]
			return ["Add wood", "wood", "", "interact"] if item == "wood" else ["Cook", "stove", "", "interact"]
		"worktable":
			return ["Craft", "worktable", "", "interact"]
		"furnace":
			return ["Melt" if (_game._target as Structure).pot.ready.is_empty() else "Take", "furnace", "", "interact"]
		"bench":
			return ["Repair", "bench", "", "interact"]
		"loom":
			return ["Weave" if (_game._target as Structure).pot.ready.is_empty() else "Take", "loom", "", "interact"]
		"tanning_rack":
			return ["Tan" if (_game._target as Structure).pot.ready.is_empty() else "Take", "tanning_rack", "", "interact"]
		"drying_rack":
			var hung := (_game._target as Structure).pot
			return ["Dry", "drying_rack", "", "interact"] if hung.ready.is_empty() else ["Take", hung.ready.keys()[0], "", "interact"]
		"cauldron":
			if item == "wood" and (_game._target as Structure).pot.ready.is_empty():
				return ["Add wood", "wood", "", "interact"]
			return ["Brew" if (_game._target as Structure).pot.ready.is_empty() else "Take", "cauldron", "", "interact"]
		"bush":
			return ["Pick", "berries", "", "interact"]
		"fire":
			if not _game.campfire.pot.ready.is_empty():
				return ["Take", _game.campfire.pot.ready.keys()[0], "", "interact"]
			if item == "wood":
				return ["Add wood", "wood", "", "interact"]
			return ["Cook", "cooked_fish", "", "interact"]
		"fish":
			var state: int = _game.fishing.state
			var word := "Fish" if state == Fishing.State.IDLE else "Pull!" if state == Fishing.State.BITE else "Stop"
			return [word, "rod", "", "interact"]
		"drink":
			return ["Drink", "water", "", "interact"]
		"build":
			return ["Place", item, "", "interact"]
		"hunt":
			return ["Stab", item, "", "interact"]
		"harvest":
			var h := _game._target as Harvestable
			var best: int = _game.inventory.best_of(h.tool_needed())
			var shown: String = item if held == h.tool_needed() else h.tool_needed() if best < 0 else _game.inventory.id_at(best)
			return ["Chop" if h.kind == "tree" else "Mine", shown, h.tool_needed(), "interact"]
	if Items.food(item) > 0:
		return ["Drink" if Items.is_drink(item) else "Eat", item, "", "use"]
	if Items.use_of(item) != "":
		return ["Drink" if Items.use_of(item) == "potion" else "Wrap", item, "", "use"]
	if Items.clothes_part(item) != "":
		return ["Wear", item, "", "use"]
	if held == "bow":
		return ["Shoot", _game.next_arrow(), "", "use"]
	if held != "" and held != "rod":
		return ["Swing", item, "", "use"]
	return ["", "", "", ""]


func _do_action() -> void:
	var plan := _plan()
	if plan[2] != "" and _game.held_kind() != plan[2]:
		_take_out(plan[2])
	if plan[3] == "interact":
		_game.interact()
	elif plan[3] == "fill":
		_game._fill_can()
	elif plan[3] == "use":
		_game.use_held()


func _press(name_: String) -> void:
	match name_:
		"menu":
			if _game.debug.panel.visible:
				_game.debug.toggle()
			elif _game.settings.is_open():
				_game.settings.close()
			else:
				_release_all()
				_game.settings.open()
			_game._menu_sound()
		"bag":
			_release_all()
			_hud.toggle_bag()
			_game._menu_sound()
		"make":
			_release_all()
			_hud.toggle_crafting()
			_game._menu_sound()
		"close":
			_hud.close_menus()
			_game._menu_sound()
		"turn":
			if _game.held_kind() == "hoe":
				_game.farm.turn()
			else:
				_game.builder.turn()
		"throw":
			_game._throw_spear()
		"shoot":
			_game._shoot()
		"stand":
			_game._stand_torch()
		"pack":
			_game._pack_up()
		"jump":
			_game.player.jump()


## True when the finger is on a panel or the hotbar, which look after themselves.
func _on_panel(at: Vector2) -> bool:
	for panel: Control in [_game.settings.panel, _game.debug.panel, _hud._bag, _hud._chest, _hud._craft, _hud._cook, _hud._trade, _hud._map, _hud._seeds] + _hud.stations.values():
		if panel.visible and panel.get_global_rect().has_point(at):
			return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event.index, event.position)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag:
		_touch_move(event.index, event.position)


func _touch_down(finger: int, at: Vector2) -> void:
	if _game.dead or _on_panel(at):
		return
	var all := buttons()
	for name_: String in all:
		if at.distance_to(all[name_]["at"]) <= all[name_]["r"] * 1.1:
			if name_ == "action":
				_action_finger = finger
				Input.action_press("interact")  # holding keeps gathering
				_do_action()
			else:
				_press(name_)
			return
	if _game.settings.is_open() or _game.debug.panel.visible or _hud.menu_open():
		return
	# The mini map and the seed selector click themselves for the first finger only.
	if _hud.minimap and _hud.minimap.get_global_rect().has_point(at):
		if finger != 0:
			_hud.toggle_map()
		return
	if finger != 0:
		for button: Button in _hud.seed_buttons:
			if button.is_visible_in_tree() and button.get_global_rect().has_point(at):
				button.pressed.emit()
				return
	for i in Inventory.HOTBAR:
		if _hud._slots[i].get_global_rect().has_point(at):
			# The first finger clicks the slot by itself; a second finger needs help.
			if finger != 0:
				_hud.select(i)
			return
	var s := _size()
	var now := Time.get_ticks_msec()
	# Two fingers put down together turn and zoom the view, wherever they land.
	if _stick_finger >= 0 and _looking.is_empty() and now - _stick_since < PAIR_TIME * 1000.0 and at.distance_to(_stick_from) < PAIR_GAP:
		_looking[_stick_finger] = _stick_at
		_looking[finger] = at
		_stick_finger = -1
		_steer()
		return
	if _looking.size() == 1 and now - _look_since < PAIR_TIME * 1000.0 and at.distance_to(_looking.values()[0]) < PAIR_GAP:
		_looking[finger] = at
		return
	if at.x < s.x * 0.45 and at.y > s.y * 0.25:
		if _stick_finger < 0:
			_stick_since = now
			_stick_finger = finger
			_stick_from = at
			_stick_at = at
	elif at.x >= s.x * 0.45:
		if _looking.is_empty():
			_look_since = now
		_looking[finger] = at


func _touch_move(finger: int, at: Vector2) -> void:
	if finger == _stick_finger:
		_stick_at = at
		_steer()
	elif _looking.has(finger):
		var before: Vector2 = _looking[finger]
		_looking[finger] = at
		if _looking.size() == 1:
			_game.look((at - before) * _game.settings.look_speed)
		elif _looking.size() == 2:
			for other: int in _looking:
				if other != finger:
					var was := before.distance_to(_looking[other])
					var now := at.distance_to(_looking[other])
					if now > 20.0 and was > 20.0:
						_game.zoom_by(was / now)
						# Twisting turns the ground with your fingers, like a paper map.
						var twist := angle_difference((before - _looking[other]).angle(), (at - _looking[other]).angle())
						_game.turn_view(twist)


func _touch_up(finger: int) -> void:
	_looking.erase(finger)
	if finger == _stick_finger:
		_stick_finger = -1
		_steer()
	if finger == _action_finger:
		_action_finger = -1
		Input.action_release("interact")


func _release_all() -> void:
	_looking.clear()
	_stick_finger = -1
	_action_finger = -1
	Input.action_release("interact")
	_steer()


## Turns the stick into the same walk and run controls the keyboard uses.
func _steer() -> void:
	var push := Vector2.ZERO if _stick_finger < 0 else (_stick_at - _stick_from) / STICK
	var v := push.limit_length(1.0)
	for pair: Array in [["move_left", -v.x], ["move_right", v.x], ["move_up", -v.y], ["move_down", v.y]]:
		if pair[1] > 0.0:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
	if push.length() > RUN_PUSH:
		Input.action_press("run")
	else:
		Input.action_release("run")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _game:
		_release_all()


func _process(delta: float) -> void:
	if _game.dead and (_stick_finger >= 0 or _action_finger >= 0):
		_release_all()
	# Holding the big button keeps chopping and mining.
	if _action_finger >= 0 and _game._busy <= 0.0 and _game._action == "harvest" and not _hud.menu_open():
		var h := _game._target as Harvestable
		if _game.held_kind() == h.tool_needed():
			_game.interact()
	_canvas.queue_redraw()


func _draw_controls() -> void:
	if _game.dead:
		return
	var font := _canvas.get_theme_default_font()
	var all := buttons()
	for name_: String in all:
		var b: Dictionary = all[name_]
		var at: Vector2 = b["at"]
		var r: float = b["r"]
		var idle: bool = b["text"] == ""
		var down := name_ == "action" and _action_finger >= 0
		_canvas.draw_circle(at, r, Color(Look.MOSS if down else Look.PANEL, 0.35 if idle else 0.92), true, -1.0, true)
		_canvas.draw_circle(at, r, Color(Look.FRAME, 0.45 if idle else 1.0), false, 6.0, true)
		var icon: String = b["icon"]
		if icon != "":
			Items.draw_icon(_canvas, icon, at - Vector2(0, r * 0.16), r * 0.95)
		var size := 27 if r > 70.0 else 20
		var y := r * 0.64 if icon != "" else size * 0.35
		var pos := at + Vector2(-r, y)
		_canvas.draw_string_outline(font, pos, b["text"], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, size, 7, Look.INK)
		_canvas.draw_string(font, pos, b["text"], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, size, Look.CREAM)
