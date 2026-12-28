class_name SettingsMenu
extends Node
## The game menu: sound volumes, key controls and the debug sliders. On the iPad, the parts that
## change how the game plays open only after a long press, so little fingers stay out.
## The game stands still while it is up. Volumes, keys, look speed, grass and the choice of iPad or mouse controls are remembered between games.

const HOLD := 1.5
const VOLUMES := ["music_volume", "nature_volume", "effects_volume", "cricket_volume", "weather_volume"]
## action -> what the player calls it
const KEYS := {"move_up": "Walk up", "move_down": "Walk down", "move_left": "Walk left", "move_right": "Walk right",
		"run": "Run", "jump": "Jump", "interact": "Interact", "bag": "Backpack", "craft": "Crafting", "map": "Map",
		"turn": "Turn placing", "pack": "Pack up / remove", "camera_left": "Turn camera left", "camera_right": "Turn camera right", "help": "Controls list"}

static var path := "user://settings.cfg"  # the automatic test points this somewhere else

var panel: PanelContainer
var look_speed := 1.0
var _game: Node3D
var _hud: Hud
var _pages := {}  # "main", "sound", "keys", "over" -> its column
var _locked: Array[Control] = []  # hidden until a grown-up holds the button
var _grown: Button
var _switch: Button  # iPad controls <-> mouse and keyboard
var _holding := -1.0
var _volume_sliders := {}
var _key_buttons := {}  # action -> Button
var _waiting := ""  # the action waiting for a new key
static var _defaults := {}  # action -> its original key events
var _saved := ConfigFile.new()
var _after := Callable()  # where Back goes when the main menu opened a page


static func key_name(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return OS.get_keycode_string(e.physical_keycode)
	return "?"


func setup(game: Node3D, hud: Hud) -> void:
	_game = game
	_hud = hud
	# What still works while the game is paused: this menu, its button, and the sounds.
	for node: Node in [self, hud._menu_button, game.sounds, game.music]:
		node.process_mode = Node.PROCESS_MODE_ALWAYS
	for action: String in KEYS:
		if not _defaults.has(action):  # already known after starting over
			_defaults[action] = InputMap.action_get_events(action)
	_build()
	_load()


func _build() -> void:
	panel = _hud._bubble(Control.PRESET_CENTER, Vector2.ZERO)
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	var holder := _hud._column(panel, 0)
	_build_main(holder)
	_build_sound(holder)
	_build_keys(holder)
	_build_over(holder)
	panel.visible = false


## Makes the menu again after the controls change, keeping it open if it was.
func rebuild() -> void:
	var was_open := panel.visible
	_holding = -1.0
	_waiting = ""
	panel.queue_free()
	_grown = null
	_pages.clear()
	_locked.clear()
	_volume_sliders.clear()
	_key_buttons.clear()
	_build()
	if was_open:
		open()


## Whether to start with iPad controls: what was picked last time, else what the device suggests.
func wants_touch() -> bool:
	if "--touch" in OS.get_cmdline_user_args():
		return true
	return _saved.get_value("touch", "on", OS.has_feature("mobile"))


func _switch_controls() -> void:
	_save("touch", "on", not TouchControls.on)
	_game.set_touch.call_deferred(not TouchControls.on)


func _page(parent: Node, name_: String, title: String) -> VBoxContainer:
	var column := _hud._column(parent, 12)
	_hud._label(column, title, 32)
	_pages[name_] = column
	return column


func _build_main(parent: Node) -> void:
	var column := _page(parent, "main", "Menu")
	if TouchControls.on:
		for line: String in ["Left thumb: walk. Push far to run.", "Right side: drag to look, pinch to zoom.",
				"Big button: do it!"]:
			_hud._label(column, line, 24)
	_button(column, "Keep playing", close, Look.MOSS, Look.MOSS_HOVER)
	_button(column, "Sound", show_page.bind("sound"))
	var thick := _slider(column, "Grass", 0.0, 150.0, 10.0)
	thick.tooltip_text = "How thick the grass is. Less is easier on the iPad."
	thick.value = Grass.thickness()
	thick.value_changed.connect(func(v: float) -> void:
		Grass.density = v
		_game.grass.thicken()
		_save("looks", "grass", v))
	_volume_sliders["grass"] = thick
	_button(column, "Main menu", func() -> void: _game.to_menu())
	_button(column, "Start over", show_page.bind("over"))
	_locked = [_button(column, "Controls", show_page.bind("keys")),
			_button(column, "Debug sliders", open_debug)]
	_hud._label(column, "The game is paused. It saves by itself.", 18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_switch = _button(column, "Switch to mouse and keyboard" if TouchControls.on else "Switch to iPad controls",
			_switch_controls)
	_locked.append(_switch)
	if not TouchControls.on:
		return
	_grown = _button(column, "Grown-ups: hold for settings", Callable())
	_grown.button_down.connect(func() -> void: _holding = 0.0)
	_grown.button_up.connect(_stop_holding)


func _build_sound(parent: Node) -> void:
	var column := _page(parent, "sound", "Sound")
	for s in Tuning.SLIDERS:
		var key: String = s[0]
		if key not in VOLUMES or (key == "music_volume" and not Music.has_any()):
			continue
		var slider := _slider(column, s[1], s[2], s[3], s[4])
		slider.value = Tuning.num(key)
		slider.value_changed.connect(func(v: float) -> void:
			_game.debug.sliders[key].value = v  # the same setting as in the debug sliders
			_save("sound", key, v))
		_volume_sliders[key] = slider
	_button(column, "Back", leave_page)


func _build_over(parent: Node) -> void:
	var column := _page(parent, "over", "Start over?")
	_hud._label(column, "Your camp and everything in your backpack will be gone.", 22)
	_button(column, "No, keep my game", show_page.bind("main"), Look.MOSS, Look.MOSS_HOVER)
	_button(column, "Yes, start a new game", func() -> void: _game.start_over(), Color(0.55, 0.20, 0.13), Color(0.68, 0.27, 0.17))


func _build_keys(parent: Node) -> void:
	var column := _page(parent, "keys", "Controls")
	if TouchControls.on:
		var slider := _slider(column, "Look speed", 0.4, 2.5, 0.1)
		slider.value = look_speed
		slider.value_changed.connect(func(v: float) -> void:
			look_speed = v
			_save("touch", "look_speed", v))
		slider.set_meta("look", true)
		_volume_sliders["look_speed"] = slider
		_hud._label(column, "Keys, for a keyboard plugged into the iPad:", 20)
	else:
		_hud._label(column, "Click a key, then press the new one.", 20)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for action: String in KEYS:
		_hud._label(grid, KEYS[action], 20)
		var b := _button(grid, "", func() -> void:
			_waiting = action
			_show_keys())
		b.custom_minimum_size = Vector2(150, 46)
		b.add_theme_font_size_override("font_size", 20)
		_key_buttons[action] = b
	_button(column, "Reset keys", reset_keys)
	_button(column, "Back", leave_page)


func _button(parent: Node, text: String, action: Callable, normal := Look.INSET, hover := Look.INSET_HOVER) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(360, 56 if TouchControls.on else 44)
	b.add_theme_font_size_override("font_size", 21)
	Look.button(b, normal, hover)
	if action.is_valid():
		b.pressed.connect(action)
	parent.add_child(b)
	return b


func _slider(parent: Node, text: String, low: float, high: float, step: float) -> HSlider:
	var row := _hud._row(parent, 14)
	_hud._label(row, text, 22).custom_minimum_size.x = 235
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(300, 44)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	return slider


func is_open() -> bool:
	return panel.visible


func open() -> void:
	_hud.close_menus()
	_hud.show_help(false)
	_game.debug.panel.visible = false
	for c in _locked:
		c.visible = not TouchControls.on
	if _grown:
		_grown.visible = true
	show_page("main")
	panel.visible = true
	get_tree().paused = true


func close() -> void:
	panel.visible = false
	get_tree().paused = false
	_waiting = ""
	_stop_holding()


## One page by itself, for the main menu. `after` is called when it's closed.
func open_page(name_: String, after: Callable) -> void:
	_after = after
	show_page(name_)
	panel.visible = true


## The Back button: to this menu's first page, or to the main menu.
func leave_page() -> void:
	if _after.is_valid():
		var after := _after
		_after = Callable()
		close()
		after.call()
	else:
		show_page("main")


func show_page(name_: String) -> void:
	_waiting = ""
	for key: String in _pages:
		_pages[key].visible = key == name_
	# Match anything changed in the debug sliders meanwhile.
	for key: String in _volume_sliders:
		_volume_sliders[key].set_value_no_signal(look_speed if key == "look_speed" else Grass.thickness() if key == "grass" else Tuning.num(key))
	_show_keys()
	# Shrink to the page and stay centred.
	panel.offset_left = 0
	panel.offset_right = 0
	panel.offset_top = 0
	panel.offset_bottom = 0


func open_debug() -> void:
	close()
	_game.debug.toggle()


func _show_keys() -> void:
	for action: String in _key_buttons:
		_key_buttons[action].text = "Press a key..." if action == _waiting else key_name(action)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


## Gives `action` a new key. Whoever had that key gets the old one, so nothing is left without.
func bind(action: String, code: Key) -> void:
	var old := InputMap.action_get_events(action)
	for other: String in KEYS:
		if other != action and InputMap.action_has_event(other, _key(code)):
			InputMap.action_erase_event(other, _key(code))
			if InputMap.action_get_events(other).is_empty() and not old.is_empty():
				InputMap.action_add_event(other, old[0])
			_save("keys", other, _codes(other))
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, _key(code))
	_save("keys", action, _codes(action))
	_hud.refresh_keys()


func _codes(action: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for e in InputMap.action_get_events(action):
		out.append(e.physical_keycode)
	return out


func reset_keys() -> void:
	_waiting = ""
	for action: String in KEYS:
		InputMap.action_erase_events(action)
		for e: InputEvent in _defaults[action]:
			InputMap.action_add_event(action, e)
		if _saved.has_section_key("keys", action):
			_saved.erase_section_key("keys", action)
	_saved.save(path)
	_show_keys()
	_hud.refresh_keys()


func _input(event: InputEvent) -> void:
	if _waiting == "" or not (event is InputEventKey and event.pressed and not event.echo):
		return
	get_viewport().set_input_as_handled()
	var code: Key = event.physical_keycode
	# Esc cancels; the number keys and F1 keep their jobs.
	if code != KEY_ESCAPE and code != KEY_F1 and not (code >= KEY_1 and code <= KEY_8):
		bind(_waiting, code)
	_waiting = ""
	_show_keys()


## The paused game can't hear the key that closes the menu, so this does.
func _unhandled_input(event: InputEvent) -> void:
	if is_open() and not _game.stage and event.is_action_pressed("close"):
		get_viewport().set_input_as_handled()
		_game._toggle_settings()


func _stop_holding() -> void:
	_holding = -1.0
	if _grown:
		_grown.text = "Grown-ups: hold for settings"


func _process(delta: float) -> void:
	if _holding < 0.0:
		return
	_holding += delta / maxf(Engine.time_scale, 0.01)
	_grown.text = "Keep holding..."
	if _holding >= HOLD:
		_stop_holding()
		_grown.visible = false
		for c in _locked:
			c.visible = true


func _save(section: String, key: String, value: Variant) -> void:
	_saved.set_value(section, key, value)
	_saved.save(path)


func _load() -> void:
	if _saved.load(path) != OK:
		return
	for key: String in VOLUMES:
		if _saved.has_section_key("sound", key):
			_game.debug.sliders[key].value = _saved.get_value("sound", key)
	if _saved.has_section_key("looks", "grass"):
		Grass.density = _saved.get_value("looks", "grass")
		_game.grass.thicken()
	look_speed = _saved.get_value("touch", "look_speed", 1.0)
	for action: String in KEYS:
		if _saved.has_section_key("keys", action):
			InputMap.action_erase_events(action)
			for code: int in _saved.get_value("keys", action):
				InputMap.action_add_event(action, _key(code))
	_hud.refresh_keys()
