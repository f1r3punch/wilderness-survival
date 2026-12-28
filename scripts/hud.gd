class_name Hud
extends CanvasLayer
## Wooden camp-style panels: health, food and water, hotbar, backpack, crafting, cooking and messages.

signal craft_pressed(recipe: Dictionary)
signal cook_pressed(recipe: Dictionary, all: bool)
signal smelt_pressed(recipe: Dictionary, all: bool)
signal repair_pressed(index: int)
signal eat_pressed(id: String)
signal sell_pressed(offer: Dictionary, all: bool)
signal buy_pressed(offer: Dictionary)

signal page_turned
signal help_pressed
signal menu_pressed
signal fuel_pressed
signal brew_fuel_pressed
signal stove_fuel_pressed
signal discard_pressed(index: int)
signal slot_clicked
signal seed_pressed(id: String)
signal heart_beat  # health is very low
signal wear_pressed(index: int)  # put these clothes on, or take them off
signal dressed  # the same, by dragging

const CONTROLS := [
	["W A S D", "Walk"], ["Shift", "Run"], ["Space", "Jump"], ["F", "Interact, sit, dig, plant, water"], ["1 - 8", "Hold an item"],
	["Left click", "Eat, swing, shoot or place"], ["Right click", "Throw the spear"], ["R", "Turn what you're placing (Shift: a little)"], ["X", "Pack up or remove"], ["Tab", "Backpack"], ["C", "Crafting"],
	["Q E", "Turn the camera"], ["Mouse wheel", "Zoom"], ["M", "Map"], ["Middle drag", "Turn the camera"], ["Esc", "Close, or Menu"], ["F1", "Debug sliders"], ["H", "Show or hide this"]]

var inventory: Inventory
var _drop_zone := Control.new()
var _pointer := Vector2.ZERO  # where the mouse or finger last was
var help_button := Button.new()
var _menu_button := Button.new()
var _hotbar: PanelContainer
var _bag_hint: Label
var _no_pack: Label  # says how to get a backpack
var _cook_hint: Label
var _help: PanelContainer
var _help_keys := {}  # the key shown in the help list -> its cap
var selected := 0
var _root := Control.new()
var _health := Meter.new()
var _hunger := Meter.new()
var _thirst := Meter.new()
var _warmth := Meter.new()
var _energy := Meter.new()
var _season := Control.new()  # the time of year, beside the bars
var _season_words := ["Spring", ""]
var vitals := Vitals.new()
var _ails := Control.new()  # what's wrong with you, under the bars
var _bleeding := 0.0  # seconds of it left
var _prompt: PanelContainer
var _prompt_label: Label
var _prompt_key: Label
var _toast: Label
var _toast_time := 0.0
const NO_ROOM_BACK := "Your things won't fit without it. Put some in a chest first."
const METER_SIZE := 0.8
const CHEST := 100  # slots from this number up belong to the open chest
var _slots: Array[ItemSlot] = []
var _slot_size := Vector2.ZERO
var _bag: PanelContainer
var _bag_title: Label
var _wardrobe: VBoxContainer  # what she's wearing, beside the backpack
var _mirror := Camper.new()  # her, in the wardrobe
var _mirror_view: SubViewportContainer
var _mirror_turn := 0.35
var _clothes_note: Label
var _chest: PanelContainer
var _chest_kind := "chest"  # a "chest", "larder" or "compost_bin"
var _chest_title: Label
var _chest_note: Label
var _chest_items: Array[Dictionary] = []  # what is in the chest that is open
var _chest_hint: Label
var _split := Control.new()  # covers the screen while choosing how much of a stack to take
var _split_box: PanelContainer
var _split_slider: HSlider
var _split_title: Label
var _split_words: Label
var _split_icon: Control
var _split_yes: Button
var _split_from := -1
var _split_id := ""
var _dry_note: Label  # how the drying rack is getting on
var _craft: Book
var _tabs := {}  # category name -> its bookmark in the Make menu
var _cook: PanelContainer
var _pot: Cooker  # what the open campfire or furnace has in it
var _pot_rows: Array[Control] = []
var can_water: Callable  # how much is in the watering can; set by the game
var stations := {}  # "worktable", "furnace" and "bench" -> their panels
var _station_hints: Array[Label] = []
var _repairs: VBoxContainer
var _repairs_shown := ""
var repair_buttons: Array[Button] = []
var _trade: PanelContainer
var _trade_coins: Label
var _trade_hint: Label
var _offers: Array[Dictionary] = []  # {"button", "all" (or null), "offer", "selling"}
var _fire := {}  # the campfire's wood: its "label", "bar" and "button"
var _brew_fire := {}  # and the cauldron's
var _stove_fire := {}  # and the stove's
var _map := Control.new()  # the big map's panel; WorldMap fills it in
var minimap: Control  # set by WorldMap
var _seeds: PanelContainer
var _seed_row: HBoxContainer
var seed_buttons: Array[Button] = []
var _seeds_shown := ""
var _purse: Label  # coins, shown in the backpack
var _night: ColorRect  # covers the screen when you pass out
var _night_label: Label
var _recipe_buttons: Array[Dictionary] = []  # {"button": Button, "recipe": Dictionary}


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.add_child(vitals)
	vitals.beat.connect(func() -> void: heart_beat.emit())
	_build_drop_zone()
	_build_status()
	_build_hotbar()
	_build_bag()
	_build_chest()
	_build_crafting()
	_build_cooking()
	_build_trade()
	_build_stations()
	_build_seeds()
	_build_split()

	_build_help()

	_prompt = _bubble(Control.PRESET_CENTER_BOTTOM, Vector2(0, -130))
	var line := _row(_prompt, 12)
	_prompt_key = _key(line, "F", 24)
	_prompt_label = _label(line, "", 25)
	_prompt.visible = false

	_toast = _label(_root, "", 28)
	# A strip across the whole screen, so the text is always centred.
	_toast.anchor_right = 1.0
	_toast.offset_left = 0
	_toast.offset_right = 0
	_toast.offset_top = 110
	_toast.offset_bottom = 150
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_night = ColorRect.new()
	_night.color = Color(0.05, 0.03, 0.04)
	_night.set_anchors_preset(Control.PRESET_FULL_RECT)
	_night.modulate.a = 0.0
	_night.visible = false
	_root.add_child(_night)
	_night_label = _label(_night, "", 40)
	_night_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_night_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	inventory.changed.connect(refresh)
	apply_controls()


## Fits the screen to iPad controls or to mouse and keyboard.
func apply_controls() -> void:
	var touch := TouchControls.on
	help_button.visible = not touch  # the touch Menu button covers these
	_menu_button.visible = not touch
	show_help(false)
	for i in Inventory.HOTBAR:
		_slots[i].number = 0 if touch else i + 1
		_slots[i].custom_minimum_size = Vector2(88, 88) if touch else _slot_size
		_slots[i].queue_redraw()
	_hotbar.reset_size()
	_hotbar.offset_left = 0
	_hotbar.offset_right = 0
	_hotbar.offset_top = -18
	_hotbar.offset_bottom = -18
	_bag_hint.text = "Drag items to move them, or outside to drop them. %s food, medicine or clothes to use them. %s a stack to split it." % (["Tap", "Hold a finger on"] if touch else ["Right-click", "Shift-click"])
	_chest_hint.text = "%s something to move it across.\n%s a stack to split it." % (["Tap", "Hold a finger on"] if touch else ["Click", "Shift-click"])
	_trade_hint.text = "Tap Close when done" if touch else "F or Esc to close"
	_cook_hint.text = "Tap Close when done" if touch else "F or Esc to close"
	_craft.hint = "Tap Close when done" if touch else "%s or Esc to close" % SettingsMenu.key_name("craft")
	stations["worktable"].hint = "Tap Close when done" if touch else "%s or Esc to close" % SettingsMenu.key_name("interact")
	for hint in _station_hints:
		hint.text = _cook_hint.text
	refresh()


## Fills the screen behind the panels while the backpack is open or something is being dragged:
## letting go of an item here discards it. Close around the hotbar it stays, in case a tap slipped a little.
func _build_drop_zone() -> void:
	_drop_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drop_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	_drop_zone.visible = false
	var away := func() -> bool: return not _hotbar.get_global_rect().grow(36.0).has_point(_pointer)
	_drop_zone.set_drag_forwarding(Callable(),
			func(_at: Vector2, data: Variant) -> bool: return data is Dictionary and data.has("slot") and away.call(),
			func(_at: Vector2, data: Variant) -> void:
				if away.call():
					discard_pressed.emit(int(data["slot"])))
	_root.add_child(_drop_zone)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = event.position


## Health, food and water in the top left corner, with no panel behind them.
func _build_status() -> void:
	_health.kind = "health"
	_hunger.kind = "food"
	_thirst.kind = "water"
	_warmth.kind = "warmth"
	_energy.kind = "energy"
	var top := 16.0
	for meter: Meter in [_health, _hunger, _thirst, _warmth, _energy]:
		_root.add_child(meter)
		meter.set_anchors_preset(Control.PRESET_TOP_LEFT)
		meter.scale = Vector2.ONE * METER_SIZE
		meter.position = Vector2(18, top)
		meter.size = meter.custom_minimum_size
		top += meter.custom_minimum_size.y * METER_SIZE + 4
	_ails.position = Vector2(18, top + 2)
	_ails.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ails.draw.connect(_draw_ails)
	_season.position = Vector2(18 + 262 * METER_SIZE + 14, 21)
	_season.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_season.draw.connect(_draw_season)
	_root.add_child(_season)
	_root.add_child(_ails)


## A red tag with a drop of blood on it and a ring that empties as the bleeding wears off.
func _draw_ails() -> void:
	if _bleeding <= 0.0:
		return
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
	var font := _ails.get_theme_default_font()
	var tag := Look.box(Color(0.52, 0.10, 0.08).lerp(Color(0.72, 0.13, 0.10), beat), Look.FRAME, 3, 16)
	_ails.draw_style_box(tag, Rect2(18, 4, 158, 36))
	var c := Vector2(22, 22)
	_ails.draw_circle(c, 21, Look.FRAME, true, -1.0, true)
	_ails.draw_circle(c, 17, Look.INSET, true, -1.0, true)
	_ails.draw_arc(c, 18.5, -PI / 2, -PI / 2 + TAU * clampf(_bleeding / Tuning.num("bleed_time"), 0.0, 1.0), 32, Color(1.0, 0.35, 0.28), 4.0, true)
	var drop := PackedVector2Array([c + Vector2(0, -12)])
	for i in 13:
		drop.append(c + Vector2(0, 3) + Vector2.from_angle(-0.45 + (PI + 0.9) * i / 12.0) * (7.5 + beat))
	_ails.draw_colored_polygon(drop, Color(0.93, 0.16, 0.14))
	_ails.draw_circle(c + Vector2(-2.5, 3), 1.8, Color(1, 0.8, 0.78), true, -1.0, true)
	_ails.draw_string(font, Vector2(50, 29), "Bleeding  %d" % ceili(_bleeding), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Look.CREAM)


func set_energy(value: float) -> void:
	_energy.value = value
	vitals.energy = value


func set_warmth(value: float) -> void:
	_warmth.value = value
	vitals.warmth = value


## The season, and "rain" or "snow" while it's falling.
func set_season(name_: String, falling: String) -> void:
	if _season_words != [name_, falling]:
		_season_words = [name_, falling]
		_season.queue_redraw()


## A little wooden tag with a blossom, sun, leaf or snowflake on it.
func _draw_season() -> void:
	var font := _season.get_theme_default_font()
	var words: String = _season_words[0] + ("" if _season_words[1] == "" else ", " + _season_words[1])
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	_season.draw_style_box(Look.box(Look.PANEL, Look.FRAME, 3, 16), Rect2(16, 1, wide + 48, 34))
	var c := Vector2(20, 18)
	_season.draw_circle(c, 20, Look.FRAME, true, -1.0, true)
	_season.draw_circle(c, 16, Look.INSET, true, -1.0, true)
	match _season_words[0]:
		"Spring":
			for i in 5:
				_season.draw_circle(c + Vector2.from_angle(-PI / 2 + i * TAU / 5.0) * 6.2, 4.8, Color(1.0, 0.70, 0.80), true, -1.0, true)
			_season.draw_circle(c, 3.4, Look.GOLD, true, -1.0, true)
		"Summer":
			for i in 8:
				var way := Vector2.from_angle(i * TAU / 8.0)
				_season.draw_line(c + way * 8.0, c + way * 12.5, Look.GOLD, 2.6, true)
			_season.draw_circle(c, 6.4, Look.GOLD, true, -1.0, true)
		"Autumn":
			var leaf := PackedVector2Array()
			for i in 24:
				var a := i * TAU / 24.0
				leaf.append(c + Vector2.from_angle(a - 0.8) * Vector2(1, 1) * (6.0 + 5.5 * pow(absf(cos(a / 2.0)), 3.0) + 1.4 * cos(a * 5.0)))
			_season.draw_colored_polygon(leaf, Color(0.95, 0.48, 0.14))
			_season.draw_line(c + Vector2.from_angle(-0.8) * 8.0, c - Vector2.from_angle(-0.8) * 11.0, Color(0.55, 0.22, 0.08), 2.0, true)
		_:
			for i in 6:
				var way := Vector2.from_angle(i * TAU / 6.0 + PI / 6.0)
				_season.draw_line(c, c + way * 12.0, Color(0.85, 0.95, 1.0), 2.2, true)
				for side: float in [-0.7, 0.7]:
					_season.draw_line(c + way * 7.0, c + way * 7.0 + way.rotated(side) * 4.5, Color(0.85, 0.95, 1.0), 1.8, true)
	_season.draw_string(font, Vector2(46, 25), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Look.CREAM)


func set_bleeding(left: float) -> void:
	_bleeding = left
	vitals.bleeding = left > 0.0
	_ails.queue_redraw()


## A small round "?" in the corner; the list of controls opens under it.
func _build_help() -> void:
	help_button.text = "?"
	help_button.focus_mode = Control.FOCUS_NONE
	help_button.add_theme_font_size_override("font_size", 28)
	Look.button(help_button, Look.PANEL, Look.INSET_HOVER, Look.FRAME, 24)
	_root.add_child(help_button)
	help_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	help_button.offset_left = -70
	help_button.offset_right = -22
	help_button.offset_top = 20
	help_button.offset_bottom = 68
	help_button.pressed.connect(func() -> void: help_pressed.emit())

	_help = _bubble(Control.PRESET_TOP_RIGHT, Vector2(-22, 80))
	var column := _column(_help, 10)
	_label(column, "Controls", 24)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 7)
	column.add_child(grid)
	for control: Array in CONTROLS:
		_help_keys[control[0]] = _key(grid, control[0], 16)
		_label(grid, control[1], 18)
	_help.visible = false

	var menu := _menu_button
	menu.text = "Menu"
	menu.focus_mode = Control.FOCUS_NONE
	menu.add_theme_font_size_override("font_size", 22)
	Look.button(menu, Look.PANEL, Look.INSET_HOVER, Look.FRAME, 24)
	_root.add_child(menu)
	menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu.offset_left = -178
	menu.offset_right = -82
	menu.offset_top = 20
	menu.offset_bottom = 68
	menu.pressed.connect(func() -> void: menu_pressed.emit())


## Shows whatever keys are set now in the help list.
func refresh_keys() -> void:
	var walk := ""
	for action: String in ["move_up", "move_left", "move_down", "move_right"]:
		walk += SettingsMenu.key_name(action) + " "
	_help_keys["W A S D"].text = walk.strip_edges()
	_help_keys["Q E"].text = "%s %s" % [SettingsMenu.key_name("camera_left"), SettingsMenu.key_name("camera_right")]
	var actions := {"Shift": "run", "Space": "jump", "F": "interact", "R": "turn", "X": "pack", "Tab": "bag", "C": "craft", "H": "help"}
	for shown: String in actions:
		_help_keys[shown].text = SettingsMenu.key_name(actions[shown])


## A cream key cap, like a key on the keyboard.
func _key(parent: Node, text: String, size: int) -> Label:
	var cap := _label(parent, text, size)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.custom_minimum_size = Vector2(size * 1.6, size * 1.6)
	cap.add_theme_color_override("font_color", Look.INK)
	cap.add_theme_constant_override("outline_size", 0)
	var style := Look.box(Look.CREAM, Look.FRAME, 3, 9)
	style.content_margin_left = 9
	style.content_margin_right = 9
	cap.add_theme_stylebox_override("normal", style)
	return cap


func help_open() -> bool:
	return _help.visible


func show_help(open: bool) -> void:
	_help.visible = open


func _build_hotbar() -> void:
	var panel := _bubble(Control.PRESET_CENTER_BOTTOM, Vector2(0, -18))
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())  # just the slots
	var row := _row(panel, 8)
	for i in Inventory.HOTBAR:
		_slot_size = _slot(row, i).custom_minimum_size
	_hotbar = panel


func _build_bag() -> void:
	_bag = _bubble(Control.PRESET_CENTER, Vector2(0, -60))
	var sides := _row(_bag, 24)
	var left := _column(sides, 10)
	var top := _row(left, 10)
	_bag_title = _label(top, "Backpack", 30)
	_bag_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The coin balance, in the corner.
	var tab := PanelContainer.new()
	var style := Look.box(Look.INSET, Look.FRAME, 3, 16)
	style.content_margin_left = 10
	style.content_margin_right = 14
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	tab.add_theme_stylebox_override("panel", style)
	top.add_child(tab)
	var line := _row(tab, 8)
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(32, 32)
	coin.draw.connect(func() -> void: Items.draw_icon(coin, "coin", Vector2(16, 16), 30))
	line.add_child(coin)
	_purse = _label(line, "0", 24)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	left.add_child(grid)
	for i in range(Inventory.HOTBAR, Inventory.SIZE):
		_slot(grid, i)
	_no_pack = _label(left, "You can only carry what fits in the eight places below.\n\nMake a small backpack at a crafting table, from hide and sticks. A linen one holds more, and a leather one holds the most.", 19)
	_no_pack.custom_minimum_size = Vector2(470, 200)
	_no_pack.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bag_hint = _label(left, "", 17)
	_bag_hint.custom_minimum_size = Vector2(470, 0)
	_bag_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_wardrobe(sides)
	sides.move_child(_wardrobe, 0)
	_bag.visibility_changed.connect(func() -> void: _drop_zone.visible = _bag.visible)
	_bag.visible = false


## Her on a little stage, with a place for each piece of clothing beside her.
func _build_wardrobe(parent: Node) -> void:
	_wardrobe = _column(parent, 10)
	_label(_wardrobe, "Wearing", 30)
	var row := _row(_wardrobe, 12)
	var frame := PanelContainer.new()
	var style := Look.box(Color(0.42, 0.33, 0.20), Look.FRAME, 3, 18)
	style.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", style)
	row.add_child(frame)
	_mirror_view = SubViewportContainer.new()
	_mirror_view.stretch = true
	_mirror_view.custom_minimum_size = Vector2(206, 330)
	_mirror_view.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_mirror_view.gui_input.connect(func(event: InputEvent) -> void:  # drag to turn her round
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_mirror_turn += event.relative.x * 0.012)
	frame.add_child(_mirror_view)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.handle_input_locally = false
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_mirror_view.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.70, 0.80)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.25
	sun.rotation = Vector3(-0.6, 0.6, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	view.add_child(sun)
	var stage := Node3D.new()
	view.add_child(stage)
	Make.part(stage, Make.cylinder(0.52, 0.56, 0.08, 32), Make.mat(Color(0.52, 0.36, 0.20)), Vector3(0, -0.04, 0))
	view.add_child(_mirror)
	var camera := Camera3D.new()
	camera.fov = 21.0
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.45, 5.2), Vector3(0, 0.91, 0))

	var places := _column(row, 12)
	places.alignment = BoxContainer.ALIGNMENT_CENTER
	for part: String in Inventory.WORN:
		var slot := _slot(places, Inventory.WORN[part])
		slot.part = part
		slot.takes = func(from: int) -> bool: return inventory.fits(slot.index, stack(from).get("id", ""))
	_clothes_note = _label(_wardrobe, "", 17)
	_clothes_note.custom_minimum_size = Vector2(290, 0)
	_clothes_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _say_clothes() -> void:
	var on := inventory.outfit()
	_mirror.wear(on)
	on = on.duplicate()
	on.erase("back")
	if on.is_empty():
		_clothes_note.text = "Just your underwear! Weave linen on a loom, then sew clothes at a crafting table."
		return
	_clothes_note.text = "Warmth +%d. Bites hurt %d%% less, with %d%% less bleeding." % [roundi(inventory.clothes_give("warm")), roundi(inventory.clothes_give("guard")), roundi(inventory.clothes_give("bleed"))]


## A storage chest, shown beside the backpack.
func _build_chest() -> void:
	_chest = _bubble(Control.PRESET_CENTER, Vector2(-310, -60))
	var column := _column(_chest, 10)
	_chest_title = _label(column, "Chest", 30)
	_chest_note = _label(column, "", 17)
	_chest_note.custom_minimum_size = Vector2(300, 0)
	_chest_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for i in Structure.CHEST_SLOTS:
		_slot(grid, CHEST + i)
	_chest_hint = _label(column, "", 17)
	_chest.visible = false


func chest_open() -> bool:
	return _chest.visible


## Opens a chest, or a larder or compost bin, which work the same way but only take some things.
func open_chest(items: Array[Dictionary], kind := "chest") -> void:
	close_menus()
	_chest_items = items
	_chest_kind = kind
	_chest_title.text = "Chest" if kind == "chest" else Items.title(kind)
	_chest_note.text = {"larder": "Food stays good %s times as long in here." % String.num(Tuning.num("larder_keeps"), 1).trim_suffix(".0"),
			"compost_bin": "Any food rots down in here, good or spoiled. Two make one compost, for the garden."}.get(kind, "")
	_chest_note.visible = _chest_note.text != ""
	for slot in _slots:
		if slot.index >= CHEST:
			slot.visible = slot.index - CHEST < items.size()
	_chest.reset_size()
	_chest.visible = true
	_bag.visible = true
	_wardrobe.visible = false  # no room beside a chest
	_bag.reset_size()
	_bag.offset_left = 190
	_bag.offset_right = 190
	refresh()


## May this go in what is open?
func _accepts(id: String) -> bool:
	match _chest_kind:
		"larder":
			return Items.food(id) > 0
		"compost_bin":
			return Items.rots(id) or id == "compost"
	return true


## Choosing how much of a stack to split off: a slider, a button at each end of it, and Split.
func _build_split() -> void:
	_split.set_anchors_preset(Control.PRESET_FULL_RECT)
	_split.visible = false
	_split.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close_split())
	_root.add_child(_split)
	_split_box = _bubble(Control.PRESET_CENTER, Vector2(0, -60))
	_split_box.reparent(_split, false)
	var column := _column(_split_box, 14)
	var top := _row(column, 12)
	_split_icon = Control.new()
	_split_icon.custom_minimum_size = Vector2(54, 54)
	_split_icon.draw.connect(func() -> void:
		if _split_id != "":
			Items.draw_icon(_split_icon, _split_id, Vector2(27, 27), 50))
	top.add_child(_split_icon)
	_split_title = _label(top, "", 28)
	_split_words = _label(column, "", 22)
	_split_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := _row(column, 12)
	var knob := func(text: String, by: int) -> void:
		var button := _plain_button(row, text, Vector2(58, 58), Look.INSET, Look.INSET_HOVER)
		button.pressed.connect(func() -> void: _split_slider.value += by)
	knob.call("-", -1)
	_split_slider = HSlider.new()
	_split_slider.focus_mode = Control.FOCUS_NONE
	_split_slider.custom_minimum_size = Vector2(300, 58)
	_split_slider.min_value = 1
	# A thick groove and a knob big enough for a finger.
	var knob_look := GradientTexture2D.new()
	knob_look.width = 38
	knob_look.height = 38
	knob_look.fill = GradientTexture2D.FILL_RADIAL
	knob_look.fill_from = Vector2(0.5, 0.5)
	knob_look.fill_to = Vector2(1.0, 0.5)
	knob_look.gradient = Gradient.new()
	knob_look.gradient.offsets = PackedFloat32Array([0.0, 0.70, 0.76, 0.92, 1.0])
	knob_look.gradient.colors = PackedColorArray([Look.CREAM, Look.CREAM, Look.FRAME, Look.FRAME, Color(Look.FRAME, 0.0)])
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_split_slider.add_theme_icon_override(state, knob_look)
	for each: Array in [["slider", Look.INSET], ["grabber_area", Look.MOSS], ["grabber_area_highlight", Look.MOSS_HOVER]]:
		var groove := Look.box(each[1], Look.FRAME, 2, 8)
		groove.content_margin_top = 8
		groove.content_margin_bottom = 8
		_split_slider.add_theme_stylebox_override(each[0], groove)
	_split_slider.step = 1
	_split_slider.value_changed.connect(func(_v: float) -> void: _say_split())
	row.add_child(_split_slider)
	knob.call("+", 1)
	var last := _row(column, 12)
	last.alignment = BoxContainer.ALIGNMENT_CENTER
	_split_yes = _plain_button(last, "Split", Vector2(200, 58), Look.MOSS, Look.MOSS_HOVER)
	_split_yes.pressed.connect(func() -> void:
		split_off(_split_from, int(_split_slider.value))
		close_split())
	_plain_button(last, "Cancel", Vector2(150, 58), Look.INSET, Look.INSET_HOVER).pressed.connect(close_split)


func _plain_button(parent: Node, text: String, size: Vector2, color: Color, over: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = size
	button.add_theme_font_size_override("font_size", 24)
	Look.button(button, color, over)
	parent.add_child(button)
	return button


func _say_split() -> void:
	var some := int(_split_slider.value)
	_split_words.text = "Take %d, leave %d" % [some, int(_split_slider.max_value) + 1 - some]


func split_open() -> bool:
	return _split.visible


func close_split() -> void:
	_split.visible = false
	_split_from = -1


## An empty place for the new stack, in the same chest or on her, or -1.
func _place_beside(index: int) -> int:
	var places: Array = range(CHEST, CHEST + _chest_items.size()) if index >= CHEST \
			else range(Inventory.HOTBAR, inventory.room()) + range(Inventory.HOTBAR)
	for i: int in places:
		if stack(i).is_empty():
			return i
	return -1


## Asks how much of a stack to split off, beginning with half.
func ask_split(index: int) -> void:
	var many: int = stack(index).get("count", 0)
	if not _bag.visible or many < 2:
		return
	if _place_beside(index) < 0:
		message("There's no empty place for a second stack.")
		return
	_split_from = index
	_split_id = stack(index)["id"]
	_split_title.text = "Split: %s" % Items.title(_split_id)
	_split_icon.queue_redraw()
	_split_slider.max_value = many - 1
	_split_slider.value = many / 2
	_say_split()
	_split.visible = true
	_split_box.reset_size()


## Puts so many of a stack in an empty place. They stay just as fresh.
func split_off(index: int, many: int) -> void:
	var from := stack(index)
	var to := _place_beside(index)
	if to < 0 or many < 1 or int(from.get("count", 0)) <= many:
		return
	var some := from.duplicate()
	some["count"] = many
	from["count"] = int(from["count"]) - many
	_set_stack(to, some)
	slot_clicked.emit()
	inventory.changed.emit()


func _refuse() -> void:
	message("Only food keeps in a larder." if _chest_kind == "larder" else "Only food can go in the compost bin.")


## What is in a backpack, hotbar or chest slot: {} when empty.
func stack(index: int) -> Dictionary:
	if index < CHEST:
		return inventory.slots[index]
	return _chest_items[index - CHEST] if index - CHEST < _chest_items.size() else {}


func _set_stack(index: int, to: Dictionary) -> void:
	if index < CHEST:
		inventory.slots[index] = to
	else:
		_chest_items[index - CHEST] = to


## Empties a slot and returns what was in it.
func take(index: int) -> Dictionary:
	var had := stack(index)
	_set_stack(index, {})
	inventory.changed.emit()
	return had


func _move(from: int, to: int) -> void:
	var a := stack(from)
	var b := stack(to)
	if from == to or a.is_empty():
		return
	if from == Inventory.BACK or to == Inventory.BACK:
		_change_pack(from, to)
		return
	if to >= CHEST and from < CHEST and not _accepts(a["id"]):
		_refuse()
		return
	if from >= CHEST and to < CHEST and not b.is_empty() and not _accepts(b["id"]):
		return
	if (to < CHEST and not inventory.fits(to, a["id"])) or (from < CHEST and not inventory.fits(from, b.get("id", ""))):
		return
	if (from in Inventory.WORN.values()) or (to in Inventory.WORN.values()):
		dressed.emit()
	if a["id"] == b.get("id", "") and not Items.wears(a["id"]):
		var some := mini(Inventory.STACK - int(b["count"]), a["count"])
		Inventory.pile(b, some, float(a.get("age", 0.0)))
		a["count"] -= some
		_set_stack(from, a if a["count"] > 0 else {})
	else:
		_set_stack(from, b)
		_set_stack(to, a)
	inventory.changed.emit()


## Dragging a backpack on or off.
func _change_pack(from: int, to: int) -> void:
	var on := to == Inventory.BACK
	if (on and (from >= CHEST or not Items.is_pack(stack(from).get("id", "")))) or to >= CHEST:
		return
	if inventory.change_pack(from if on else -1):
		dressed.emit()
	else:
		message(NO_ROOM_BACK)


## Moves a whole slot between the backpack and the open chest, onto matching items first.
func send_across(from: int) -> void:
	var id: String = stack(from).get("id", "")
	if id == "":
		return
	if from < CHEST and not _accepts(id):
		_refuse()
		return
	var targets: Array = range(CHEST, CHEST + _chest_items.size()) if from < CHEST \
			else range(Inventory.HOTBAR, inventory.room()) + range(Inventory.HOTBAR)
	if not Items.wears(id):
		for to: int in targets:
			if stack(to).get("id", "") == id and not stack(from).is_empty() and int(stack(to)["count"]) < Inventory.STACK:
				_move(from, to)
	for to: int in targets:
		if stack(to).is_empty() and not stack(from).is_empty():
			_move(from, to)
	if not stack(from).is_empty():
		message("There's no room for that.")


func map_open() -> bool:
	return _map.visible


func toggle_map() -> void:
	var open := not _map.visible
	close_menus()
	_map.visible = open


## The seeds to choose from, just above the prompt.
func _build_seeds() -> void:
	_seeds = _bubble(Control.PRESET_CENTER_BOTTOM, Vector2(0, -192))
	_seed_row = _row(_seeds, 10)
	_seeds.visible = false


## `list` is [seed, how many] pairs; [] hides it.
func show_seeds(list: Array, chosen: String) -> void:
	_seeds.visible = not list.is_empty()
	var now := str(list) + chosen
	if now == _seeds_shown:
		return
	_seeds_shown = now
	for child in _seed_row.get_children():
		_seed_row.remove_child(child)
		child.queue_free()
	seed_buttons.clear()
	for entry: Array in list:
		var id: String = entry[0]
		var many: int = entry[1]
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(92, 80)
		button.tooltip_text = Items.title(id)
		Look.button(button, Look.MOSS if id == chosen else Look.INSET, Look.MOSS_HOVER, Look.GOLD if id == chosen else Look.FRAME)
		button.draw.connect(func() -> void:
			Items.draw_icon(button, id, Vector2(46, 38), 56)
			var font := button.get_theme_default_font()
			button.draw_string_outline(font, Vector2(0, 74), str(many), HORIZONTAL_ALIGNMENT_RIGHT, 84, 20, 7, Look.INK)
			button.draw_string(font, Vector2(0, 74), str(many), HORIZONTAL_ALIGNMENT_RIGHT, 84, 20, Color.WHITE))
		button.pressed.connect(func() -> void: seed_pressed.emit(id))
		_seed_row.add_child(button)
		seed_buttons.append(button)
	_seeds.reset_size()


## The Make menu: a journal with a bookmark for each category.
func _build_crafting() -> void:
	var chapters := {}
	for category in Items.CATEGORIES:
		chapters[category] = (Items.CRAFT + Items.COOK + Items.STOVE).filter(func(r: Dictionary) -> bool: return r["category"] == category)
	_craft = _book("Camp journal", "Everything we know how to make, with what we find in the forest.", "tent", chapters, {"Food": "at the fire", "Stove": "at the stove"})
	_tabs = _craft.tabs


func _book(title: String, words: String, picture: String, chapters: Dictionary, info := {}) -> Book:
	var book := Book.new()
	_root.add_child(book)
	book.set_up(title, words, picture, chapters, inventory, info)
	book.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	book.position += Vector2(12, -26)  # clear of the bars on the left and the hotbar below
	book.visible = false
	book.picked.connect(func(recipe: Dictionary) -> void: craft_pressed.emit(recipe))
	book.turned.connect(func() -> void: page_turned.emit())
	_recipe_buttons.append_array(book.cards)
	return book


## The journal being read, or null.
func open_book() -> Book:
	for book: Book in [_craft, stations["worktable"]]:
		if book.visible:
			return book
	return null


func _build_cooking() -> void:
	_cook = _bubble(Control.PRESET_CENTER, Vector2(0, -60))
	var column := _column(_cook, 12)
	_label(column, "Campfire", 30)
	_fire = _fuel_rows(column, fuel_pressed)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	for recipe in Items.COOK:
		_recipe_with_all(grid, recipe, cook_pressed)
	_pot_row(column, "On the fire")
	_cook_hint = _label(column, "", 17)
	_cook.visible = false


## How much wood is burning under something, and a button to put more on.
func _fuel_rows(column: Node, pressed: Signal) -> Dictionary:
	var label := _label(column, "", 18)
	var bar := _bar(column, 360, Color(0.93, 0.62, 0.22))
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(360, 48)
	button.add_theme_font_size_override("font_size", 20)
	Look.button(button, Look.FRAME.darkened(0.25), Look.FRAME.darkened(0.1))
	button.pressed.connect(func() -> void: pressed.emit())
	column.add_child(button)
	return {"label": label, "bar": bar, "button": button}


## The crafting table, the furnace and the repair bench.
func _build_stations() -> void:
	var chapters := {}
	for category in Items.TABLE_CATEGORIES:
		chapters[category] = Items.TABLE.filter(func(r: Dictionary) -> bool: return r["category"] == category)
	stations["worktable"] = _book("Crafting table", "Iron tools are twice as strong as stone ones. Things in your nearby chests count too.", "worktable", chapters)
	var words := {"furnace": ["Furnace", "Melts iron ore into bars. Look for ore where the wolves and the bear live."],
			"bench": ["Repair bench", "Mend tools and clothes before they fall apart. It costs half of what making them did."],
			"loom": ["Loom", "Weave cotton into linen. Sew it into clothes and a backpack at a crafting table."],
			"tanning_rack": ["Tanning rack", "Turn hides into leather. Sew it into warm clothes and the biggest backpack at a crafting table."],
			"cauldron": ["Cauldron", "Brew healing potions from herbs and berries. It needs a wood fire under it."],
			"drying_rack": ["Drying rack", "Hang up herbs for tea and raw meat for the road. Dried things never spoil."],
			"stove": ["Stove", "Big meals from meat, fruit and vegetables. They fill you up and give you energy."]}
	var uses := {"furnace": Items.SMELT, "loom": Items.WEAVE, "tanning_rack": Items.TAN, "cauldron": Items.BREW, "stove": Items.STOVE, "drying_rack": Items.HANG}
	for kind: String in words:
		var panel := _bubble(Control.PRESET_CENTER, Vector2(0, -10))
		var column := _column(panel, 12)
		_label(column, words[kind][0], 30)
		_label(column, words[kind][1], 18)
		stations[kind] = panel
		match kind:
			"furnace", "loom", "tanning_rack", "cauldron", "stove", "drying_rack":
				if kind == "cauldron":
					_brew_fire = _fuel_rows(column, brew_fuel_pressed)
				if kind == "stove":
					_stove_fire = _fuel_rows(column, stove_fuel_pressed)
				var grid := _card_grid(column, 2 if kind in ["stove", "drying_rack"] else 1)
				for recipe: Dictionary in uses[kind]:
					_recipe_with_all(grid, recipe, smelt_pressed)
				_pot_row(column, {"furnace": "In the furnace", "loom": "On the loom", "tanning_rack": "On the rack", "cauldron": "In the cauldron", "stove": "On the stove", "drying_rack": "On the rack"}[kind])
				if kind == "drying_rack":
					_dry_note = _label(column, "", 18)
			"bench":
				var scroll := ScrollContainer.new()
				scroll.custom_minimum_size = Vector2(620, 310)
				scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
				column.add_child(scroll)
				_repairs = _column(scroll, 10)
		_station_hints.append(_label(column, "", 17))
		panel.visible = false


func _card_grid(parent: Node, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	parent.add_child(grid)
	return grid


## Which of them is open, or "".
func station_open() -> String:
	for kind: String in stations:
		if stations[kind].visible:
			return kind
	return ""


func open_station(kind: String) -> void:
	close_menus()
	stations[kind].visible = true
	refresh()


## One card for every worn tool being carried.
func _list_repairs() -> void:
	var worn: Array[int] = []
	for i in Inventory.ALL:
		if int(inventory.slots[i].get("wear", 0)) > 0 and not Items.repair_cost(inventory.id_at(i)).is_empty():
			worn.append(i)
	var now := str(worn.map(func(i: int) -> Dictionary: return inventory.slots[i]), worn)
	if now != _repairs_shown:
		_repairs_shown = now
		for child in _repairs.get_children():
			_repairs.remove_child(child)
			child.queue_free()
		repair_buttons.clear()
		if worn.is_empty():
			_label(_repairs, "Nothing needs mending. Everything is like new.", 20)
		for i in worn:
			_repair_card(i)
	for button in repair_buttons:
		button.disabled = not inventory.can_make({"needs": Items.repair_cost(inventory.id_at(button.get_meta("slot")))})
		button.queue_redraw()


func _repair_card(index: int) -> void:
	var stack_ := inventory.slots[index]
	var id: String = stack_["id"]
	var left := Inventory.left_in(stack_)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(600, 74)
	button.set_meta("slot", index)
	Look.button(button, Look.MOSS, Look.MOSS_HOVER)
	button.draw.connect(func() -> void:
		var font := button.get_theme_default_font()
		var fade := Color(Look.CREAM, 0.6) if button.disabled else Look.CREAM
		Items.draw_icon(button, id, Vector2(40, 37), 50)
		button.draw_string(font, Vector2(80, 30), Items.title(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, fade)
		ItemSlot.draw_wear(button, Rect2(82, 46, 190, 12), left)
		var x := 300.0
		button.draw_string(font, Vector2(x, 28), "Mend it for:", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, fade)
		var cost := Items.repair_cost(id)
		for what: String in cost:
			var have := inventory.in_reach(what)
			var text := "%s %d/%d" % [Items.title(what), have, cost[what]]
			button.draw_string(font, Vector2(x, 54), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.90, 0.98, 0.74) if have >= cost[what] else Look.SHORT)
			x += font.get_string_size(text + "    ", HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x)
	button.pressed.connect(func() -> void: repair_pressed.emit(index))
	_repairs.add_child(button)
	repair_buttons.append(button)


## The trader's stall: what you can sell on the left, what you can buy on the right.
func _build_trade() -> void:
	_trade = _bubble(Control.PRESET_CENTER, Vector2(0, -50))
	var column := _column(_trade, 10)
	var top := _row(column, 24)
	_label(top, "Trader", 30)
	var purse := Control.new()
	purse.custom_minimum_size = Vector2(34, 34)
	purse.draw.connect(func() -> void: Items.draw_icon(purse, "coin", Vector2(17, 19), 32))
	top.add_child(purse)
	_trade_coins = _label(top, "", 26)
	var row := _row(column, 26)
	var left := _column(row, 8)
	_label(left, "Sell", 21)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 7)
	left.add_child(grid)
	for offer in Items.SELL:
		var pair := _row(grid, 5)
		var card := _offer(pair, offer, true, 278)
		var all := Button.new()
		all.text = "All"
		all.focus_mode = Control.FOCUS_NONE
		all.custom_minimum_size = Vector2(58, 58)
		all.add_theme_font_size_override("font_size", 19)
		Look.button(all, Look.INSET, Look.INSET_HOVER)
		all.pressed.connect(func() -> void: sell_pressed.emit(offer, true))
		pair.add_child(all)
		card["all"] = all
	var right := _column(row, 8)
	_label(right, "Buy", 21)
	for offer in Items.BUY:
		_offer(right, offer, false, 300)
	_trade_hint = _label(right, "", 17)
	_trade.visible = false


func _offer(parent: Node, offer: Dictionary, selling: bool, wide: float) -> Dictionary:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(wide, 58)
	Look.button(button, Look.MOSS, Look.MOSS_HOVER)
	button.draw.connect(func() -> void:
		var font := button.get_theme_default_font()
		var fade := Color(Look.CREAM, 0.6) if button.disabled else Look.CREAM
		var many: int = offer["count"]
		Items.draw_icon(button, offer["id"], Vector2(32, 29), 38)
		button.draw_string(font, Vector2(62, 26), ("%d x " % many if many > 1 else "") + Items.title(offer["id"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, fade)
		button.draw_string(font, Vector2(62, 47), "You have %d" % inventory.count(offer["id"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(fade, 0.8))
		Items.draw_icon(button, "coin", Vector2(wide - 28, 29), 26)
		button.draw_string(font, Vector2(wide - 92, 37), ("+%d" if selling else "%d") % offer["coins"], HORIZONTAL_ALIGNMENT_RIGHT, 46, 22, fade))
	button.pressed.connect(func() -> void:
		if selling:
			sell_pressed.emit(offer, false)
		else:
			buy_pressed.emit(offer))
	parent.add_child(button)
	var entry := {"button": button, "all": null, "offer": offer, "selling": selling}
	_offers.append(entry)
	return entry


func trade_open() -> bool:
	return _trade.visible


func open_trade() -> void:
	close_menus()
	_trade.visible = true
	refresh()


## One recipe card for the campfire, the furnace and the others that work on their own.
func _recipe(parent: Node, recipe: Dictionary, what: Signal) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(360, 66)
	Look.button(button, Look.MOSS, Look.MOSS_HOVER)
	button.draw.connect(func() -> void:
		var font := button.get_theme_default_font()
		var fade := Color(Look.CREAM, 0.6) if button.disabled else Look.CREAM
		Items.draw_icon(button, recipe["makes"], Vector2(36, 33), 42)
		button.draw_string(font, Vector2(72, 29), Items.title(recipe["makes"]) + ("  x%d" % recipe["count"] if recipe.has("count") else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, fade)
		var x := 72.0
		# What you have / what it takes, in orange when you're short. Squeezed up if there's a lot.
		var needs: Array = recipe["needs"].keys()
		var words := func(id: String) -> String:
			var other: String = recipe.get("or", {}).get(id, "")
			return "%s %d/%d" % [Items.title(id) + (" or " + Items.title(other).to_lower() if other != "" else ""), inventory.in_reach_for(recipe, id), recipe["needs"][id]]
		var line := "    ".join(needs.map(words))
		var size_ := 16
		while size_ > 11 and x + font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > 350.0:
			size_ -= 1
		for id: String in recipe["needs"]:
			var need: int = recipe["needs"][id]
			var have := inventory.in_reach_for(recipe, id)
			var text: String = words.call(id)
			button.draw_string(font, Vector2(x, 53), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_,
					Color(0.90, 0.98, 0.74) if have >= need else Look.SHORT)
			x += font.get_string_size(text + "    ", HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x)
	button.pressed.connect(func() -> void: what.emit(recipe, false))
	parent.add_child(button)
	_recipe_buttons.append({"button": button, "recipe": recipe, "info": false, "all": null})


## A recipe card with an "All" button beside it, which puts on as many as will fit.
func _recipe_with_all(parent: Node, recipe: Dictionary, what: Signal) -> void:
	var pair := _row(parent, 5)
	_recipe(pair, recipe, what)
	var all := Button.new()
	all.text = "All"
	all.focus_mode = Control.FOCUS_NONE
	all.custom_minimum_size = Vector2(58, 66)
	all.add_theme_font_size_override("font_size", 19)
	Look.button(all, Look.INSET, Look.INSET_HOVER)
	all.pressed.connect(func() -> void: what.emit(recipe, true))
	pair.add_child(all)
	_recipe_buttons[-1]["all"] = all


## A line of places showing what's cooking and what's ready.
func _pot_row(parent: Node, title: String) -> void:
	_label(parent, title + ":  walk away if you like, it waits for you", 17)
	var row := Control.new()
	var size_ := 34.0 if parent.get_parent() != _cook else 46.0
	row.custom_minimum_size = Vector2(Cooker.MOST * (size_ + 6.0), size_ + 2.0)
	row.draw.connect(func() -> void:
		if _pot == null:
			return
		var all: Array[String] = []
		for id: String in _pot.ready:
			for i in int(_pot.ready[id]):
				all.append(id)
		var done := all.size()
		all.append_array(_pot.waiting)
		for i in Cooker.MOST:
			var box := Rect2(i * (size_ + 6.0), 1, size_, size_)
			row.draw_rect(box, Look.INSET)
			if i < done:
				row.draw_rect(box, Look.MOSS)
			elif i < all.size():
				var high := size_ * _pot.part(i - done)
				row.draw_rect(Rect2(box.position + Vector2(0, size_ - high), Vector2(size_, high)), Color(0.85, 0.38, 0.12))
			row.draw_rect(box, Look.FRAME, false, 2.0)
			if i < all.size():
				Items.draw_icon(row, all[i], box.get_center(), size_ * 0.8))
	parent.add_child(row)
	_pot_rows.append(row)


func _slot(parent: Node, index: int) -> ItemSlot:
	var slot := ItemSlot.new()
	parent.add_child(slot)
	slot.pressed.connect(_slot_pressed.bind(index))
	slot.index = index
	slot.split.connect(func() -> void: ask_split(index))
	slot.dropped.connect(func(from: int) -> void: _move(from, index))
	slot.dragging.connect(func(on: bool) -> void: _drop_zone.visible = on or _bag.visible)
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_use_slot(index))
	_slots.append(slot)
	return slot


## Something to eat, drink or wrap round yourself.
func _usable(id: String) -> bool:
	return Items.food(id) > 0 or Items.use_of(id) != ""


func _slot_pressed(index: int) -> void:
	if _slots.any(func(s: ItemSlot) -> bool: return s.index == index and s.done):
		return  # it was held down, to split it
	if _bag.visible and not TouchControls.on and Input.is_key_pressed(KEY_SHIFT):
		ask_split(index)
	elif chest_open():
		send_across(index)
		slot_clicked.emit()
	elif index < Inventory.HOTBAR:
		select(index)
		slot_clicked.emit()
	elif TouchControls.on or index >= Inventory.SIZE:
		_use_slot(index)  # no right-click on a touch screen


## Eats, drinks, wraps on or changes into whatever is in a slot.
func _use_slot(index: int) -> void:
	if index >= CHEST:
		return
	var id := inventory.id_at(index)
	if Items.clothes_part(id) != "":
		wear_pressed.emit(index)
	elif _usable(id):
		eat_pressed.emit(id)


func refresh() -> void:
	_craft.refresh()
	stations["worktable"].refresh()
	for slot in _slots:
		var index := slot.index
		var data := stack(index)
		slot.selected = index == selected
		var id: String = data.get("id", "")
		# The bow shows how many arrows are left.
		var tool := Items.kind_of(id)
		var many: int = data.get("count", 0)
		if tool == "bow":
			many = inventory.count("arrow") + inventory.count("iron_arrow")
		elif tool == "can" and can_water.is_valid():
			many = can_water.call()
		slot.show_item(id, many, Inventory.left_in(data) if Items.wears(id) and not Items.is_pack(id) else -1.0, freshness(data))
		if index >= Inventory.HOTBAR and index < Inventory.SIZE:
			slot.visible = index < inventory.room()
	_say_clothes()
	var pack := inventory.id_at(Inventory.BACK)
	if _split.visible and (stack(_split_from).get("id", "") != _split_id or int(stack(_split_from)["count"]) != int(_split_slider.max_value) + 1):
		close_split()  # it spoiled, or some of it is gone
	_bag_title.text = "No backpack yet" if pack == "" else Items.title(pack)
	_no_pack.visible = pack == ""
	_bag.reset_size()
	_trade_coins.text = "%d" % inventory.count("coin")
	_purse.text = _trade_coins.text
	for entry in _offers:
		var offer: Dictionary = entry["offer"]
		var have := inventory.count(offer["id"]) if entry["selling"] else inventory.count("coin")
		entry["button"].disabled = have < int(offer["count"] if entry["selling"] else offer["coins"])
		entry["button"].queue_redraw()
		if entry["all"]:
			entry["all"].disabled = entry["button"].disabled
	if station_open() == "bench":
		_list_repairs()
	for entry in _recipe_buttons:
		var button: Button = entry["button"]
		button.disabled = entry["info"] or not inventory.can_make(entry["recipe"])
		if entry["all"]:
			entry["all"].disabled = button.disabled
		button.queue_redraw()


## How fresh a stack of food is, 1 down to 0, or -1 for what never spoils.
static func freshness(of: Dictionary) -> float:
	return clampf(1.0 - float(of.get("age", 0.0)), 0.0, 1.0) if Items.keeps(of.get("id", "")) > 0.0 else -1.0


## Redraws only the little bars under food, which is all that changes as it gets older.
func show_freshness() -> void:
	for slot in _slots:
		if slot.fresh >= 0.0 and slot.is_visible_in_tree():
			slot.show_item(slot.item, slot.amount, slot.left, freshness(stack(slot.index)))


func select(index: int) -> void:
	selected = index
	refresh()


func bag_open() -> bool:
	return _bag.visible


func cooking_open() -> bool:
	return _cook.visible


func craft_open() -> bool:
	return _craft.visible


func menu_open() -> bool:
	return _bag.visible or _chest.visible or _craft.visible or _cook.visible or _trade.visible or _map.visible or station_open() != ""


func close_menus() -> void:
	close_split()
	_bag.visible = false
	_chest.visible = false
	_bag.offset_left = 0
	_bag.offset_right = 0
	_wardrobe.visible = true
	_craft.visible = false
	_cook.visible = false
	_trade.visible = false
	_map.visible = false
	for kind: String in stations:
		stations[kind].visible = false
	refresh()


func toggle_crafting() -> void:
	var open := not _craft.visible
	close_menus()
	_craft.visible = open


func toggle_bag() -> void:
	var open := not _bag.visible
	close_menus()
	_bag.visible = open
	refresh()


func set_cooking(open: bool) -> void:
	if open:
		close_menus()
	_cook.visible = open


## Shows what's in the open campfire or furnace.
func show_pot(pot: Cooker) -> void:
	_pot = pot
	if pot is Dryer:
		_dry_note.text = (pot as Dryer).say()
	for row in _pot_rows:
		if row.is_visible_in_tree():
			row.queue_redraw()


## The campfire's wood, 0 to 100.
func set_fuel(value: float) -> void:
	if _cook.visible:
		_show_fuel(_fire, value)


func set_brew_fuel(value: float) -> void:
	if station_open() in ["cauldron", "stove"]:
		_show_fuel(_brew_fire if station_open() == "cauldron" else _stove_fire, value)


func _show_fuel(rows: Dictionary, value: float) -> void:
	rows["bar"].value = value
	rows["label"].text = "Out! Add wood to light it." if value <= 0.0 else "Burning low" if value < 25.0 else "Burning well"
	var wood := inventory.count("wood")
	var stored := inventory.in_reach("wood") - wood
	rows["button"].text = "Add wood  (you have %d%s)" % [wood, ", %d in chests" % stored if stored > 0 else ""]
	rows["button"].disabled = wood + stored == 0


## Fades the screen to dark with a line of text, or back again.
func fade(dark: bool, text := "") -> void:
	if dark:
		_night_label.text = text
		_night.visible = true
	var t := create_tween()
	t.tween_property(_night, "modulate:a", 1.0 if dark else 0.0, 0.8)
	if not dark:
		t.tween_callback(func() -> void: _night.visible = false)


## A quick red flash when something hurts you.
func flash() -> void:
	var red := ColorRect.new()
	red.color = Color(0.85, 0.10, 0.05, 0.42)
	red.set_anchors_preset(Control.PRESET_FULL_RECT)
	red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(red)
	var t := create_tween()
	t.tween_property(red, "color:a", 0.0, 0.6)
	t.tween_callback(red.queue_free)


func set_health(value: float) -> void:
	_health.value = value
	vitals.health = value


func set_hunger(value: float) -> void:
	_hunger.value = value


func set_thirst(value: float) -> void:
	_thirst.value = value


func show_prompt(text: String) -> void:
	if TouchControls.on:
		# The big button already says what it does, and there are no keys to name.
		text = text.replace("   F  stop", "")
		if text.substr(1, 2) == "  " or ": hold your" in text:
			text = ""
	elif text != "":
		text = text.replace("   F  stop", "   %s  stop" % SettingsMenu.key_name("interact"))
		text = text.replace("(X to ", "(%s to " % SettingsMenu.key_name("pack"))
		text = text.replace("(R to turn it)", "(%s to turn it)" % SettingsMenu.key_name("turn"))
	_prompt.visible = text != "" and not menu_open()
	# "F  Pick berries" shows F as a key cap.
	_prompt_key.visible = text.substr(1, 2) == "  "
	if _prompt_key.visible:
		_prompt_key.text = SettingsMenu.key_name("pack" if text[0] == "X" else "interact")
		text = text.substr(3)
	_prompt_label.text = text
	_prompt.reset_size()


func message(text: String) -> void:
	_toast.text = text
	_toast.offset_top = 14 if open_book() else 110  # above the journal's bookmarks
	_toast.offset_bottom = _toast.offset_top + 40
	_toast_time = 2.5 + maxf(text.length() - 45, 0.0) * 0.05  # longer ones stay up longer


func _process(delta: float) -> void:
	_toast_time -= delta
	_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)
	if _wardrobe.is_visible_in_tree():
		_mirror.rotation.y = lerp_angle(_mirror.rotation.y, _mirror_turn, 1.0 - exp(-14.0 * delta))
		_mirror.animate(delta, 0.0, false, 0.0)


func _bubble(preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.panel())
	_root.add_child(panel)
	panel.set_anchors_preset(preset)
	if preset in [Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER]:
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if preset == Control.PRESET_CENTER_BOTTOM:
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	elif preset == Control.PRESET_CENTER:
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	elif preset == Control.PRESET_TOP_RIGHT:
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = offset.x
	panel.offset_right = offset.x
	panel.offset_top = offset.y
	panel.offset_bottom = offset.y
	return panel


func _row(parent: Node, gap: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _column(parent: Node, gap: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _bar(parent: Node, width: float, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, 22)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	var back := StyleBoxFlat.new()
	back.bg_color = Look.INSET
	back.set_corner_radius_all(11)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(11)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar


func _label(parent: Node, text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Look.CREAM)
	label.add_theme_color_override("font_outline_color", Look.INK)
	label.add_theme_constant_override("outline_size", 6)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label
