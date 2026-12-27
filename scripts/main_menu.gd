class_name MainMenu
extends Node3D
## What you see first: the game's name over the real camp at dusk, with a fire, a tent and a pot on the
## boil. Picks one of three worlds, and the season and difficulty of a new one. The camp behind is the
## game itself with nobody playing, so choosing a season shows it.

const SEASON_WORDS := {
	"Spring": "Mild days and gentle rain. The best start for new campers.",
	"Summer": "Warm and mostly dry. Berries everywhere, and little to worry about.",
	"Autumn": "Rainy and getting cold. Hurry, winter is coming!",
	"Winter": "Deep snow, a frozen pond and no berries. For brave campers."}
const LEVEL_WORDS := {
	"easy": ["Easy", "Bites hurt less, and you get hungry, thirsty and cold slowly."],
	"normal": ["Normal", "The game as it's meant to be."],
	"hard": ["Hard", "Bites hurt more, and you get hungry, thirsty and cold fast."]}

var stage: Node3D  # the camp behind
var _layer := CanvasLayer.new()
var _root := Control.new()
var _pages := {}  # name -> its column
var _page := ""
var _slot := 1  # the world a new game goes in
var _season := "Spring"
var _level := "normal"
var _season_buttons := {}
var _level_buttons := {}
var _season_note: Label
var _level_note: Label
var _cover := ColorRect.new()
var _camera := Camera3D.new()
var _time := 0.0
var _starting := false
var _eye := 0.0  # how far the camera has swung in from the first moment
var _title := Control.new()


func _ready() -> void:
	stage = load("res://main.tscn").instantiate()
	stage.stage = true
	add_child(stage)
	_set_the_scene()
	add_child(_camera)
	_camera.fov = 34.0
	_camera.make_current()
	_move_camera()
	add_child(_layer)
	stage.hud.layer = 6  # the sound and controls pages belong to it
	stage.map.set_process(false)
	stage.hud.minimap.visible = false
	_layer.layer = 5
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_root)
	_shade()
	_build_title()
	_build_first()
	_build_worlds()
	_build_new()
	_build_sure()
	_cover.color = Color(0.05, 0.03, 0.04)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_cover)
	var word := _label(_cover, "", 40)
	word.name = "Word"
	word.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	create_tween().tween_property(_cover, "modulate:a", 0.0, 1.2)
	show_page("first")


## Dresses the camp: evening, somebody at the fire, and a few cosy things around it.
func _set_the_scene() -> void:
	stage.weather.held = true
	stage.weather.begin("Summer")
	stage.day.stopped = true
	stage.day.set_time(0.733)
	stage.campfire.fuel = 100.0
	var build: Builder = stage.builder
	build.restore("tent", Vector3(3.1, 0, -3.3), -0.35, {})
	build.restore("cauldron", Vector3(-2.7, stage._terrain.height(-2.7, -1.5), -1.5), 0.3, {"pot": {"waiting": ["potion"]}, "fuel": 100.0})
	build.restore("chest", Vector3(4.3, stage._terrain.height(4.3, -1.0), -1.0), -0.6, {})
	build.structures[1].pot.progress = -100000.0  # it never boils dry
	stage.add_torch(Vector3(-0.9, 0, -3.5), 0.0)
	var on: Array[Dictionary] = stage.inventory.slots
	for id: String in ["leather_jacket", "leather_trousers", "leather_boots", "leather_backpack"]:
		on[Inventory.WORN[Items.clothes_part(id)]] = {"id": id, "count": 1}
	stage.inventory.changed.emit()
	stage.player.position = Vector3(1.75, stage._terrain.height(1.75, -0.9) + 0.05, -0.9)
	stage.player.face(Vector3.ZERO)
	stage.player.body.rotation.y = atan2(-1.75, 0.9)


func _process(delta: float) -> void:
	_time += delta
	_eye = move_toward(_eye, 1.0, delta / 5.0)
	_move_camera()
	_title.position.y = sin(_time * 0.9) * 4.0


## Drifts a little from side to side, low by the fire.
func _move_camera() -> void:
	var swing := 0.42 + sin(_time * 0.09) * 0.10
	var back := 13.6 - 1.1 * smoothstep(0.0, 1.0, _eye)
	var at := Vector3(0.6, 0.9, -0.8)
	var from := at + Vector3(sin(swing) * back, 4.3 + sin(_time * 0.13) * 0.25, cos(swing) * back)
	var aside := Vector3(cos(swing), 0, -sin(swing)) * -2.3  # the camp sits right of the buttons
	_camera.position = from + aside
	_camera.look_at(at + aside + Vector3(0, 0.75, 0))
	stage.scenery.clear_view(stage.player.position, swing)


# --- what's on the screen ---

## Darkens the left side, so words can be read against anything.
func _shade() -> void:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.06, 0.035, 0.05, 0.82), Color(0.06, 0.035, 0.05, 0.45), Color(0.06, 0.035, 0.05, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var paint := GradientTexture2D.new()
	paint.gradient = fade
	var side := TextureRect.new()
	side.texture = paint
	side.anchor_right = 0.62
	side.anchor_bottom = 1.0
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(side)


func _build_title() -> void:
	var name_: Texture2D = load("res://icons/title.png")
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title)
	for shadow: bool in [true, false]:
		var pic := TextureRect.new()
		pic.texture = name_
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.size = Vector2(720, 720 * name_.get_height() / float(name_.get_width()))
		pic.position = Vector2(64, 30) + (Vector2(5, 7) if shadow else Vector2.ZERO)
		pic.modulate = Color(0.04, 0.02, 0.02, 0.75) if shadow else Color(1.12, 1.08, 1.02)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_title.add_child(pic)


func _column(name_: String, heading: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 13)
	column.position = Vector2(92, 320)
	_root.add_child(column)
	_pages[name_] = column
	if heading != "":
		_label(column, heading, 34)
	return column


func _label(parent: Node, text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Look.CREAM)
	label.add_theme_color_override("font_outline_color", Look.INK)
	label.add_theme_constant_override("outline_size", 7)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable, size := Vector2(380, 62), normal := Look.INSET, hover := Look.INSET_HOVER) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", 25)
	Look.button(b, normal, hover)
	b.pressed.connect(func() -> void:
		stage.sounds.play("click", Vector3.INF, -12.0)
		action.call())
	parent.add_child(b)
	return b


func _build_first() -> void:
	var column := _column("first", "")
	column.add_theme_constant_override("separation", 16)
	var last := SaveGame.latest()
	if last > 0:
		_button(column, "Continue", play.bind(last), Vector2(380, 72), Look.MOSS, Look.MOSS_HOVER).add_theme_font_size_override("font_size", 29)
		_label(column, "World %d:  %s" % [last, SaveGame.tell(last)], 19)
	_button(column, "Worlds" if last > 0 else "Play", show_page.bind("worlds"), Vector2(380, 62), Look.INSET if last > 0 else Look.MOSS, Look.INSET_HOVER if last > 0 else Look.MOSS_HOVER)
	_button(column, "Sound", _settings.bind("sound"))
	_button(column, "Controls", _settings.bind("keys"))
	if not OS.has_feature("mobile"):
		_button(column, "Quit", func() -> void: get_tree().quit())


func _build_worlds() -> void:
	var column := _column("worlds", "Pick a world")
	for n in range(1, SaveGame.SLOTS + 1):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		column.add_child(row)
		var there := SaveGame.used(n)
		var b := _button(row, "", play.bind(n) if there else _new_world.bind(n), Vector2(520, 88), Look.MOSS if there else Look.INSET, Look.MOSS_HOVER if there else Look.INSET_HOVER)
		b.name = "World%d" % n
		b.text = "World %d\n%s" % [n, SaveGame.tell(n) if there else "Empty. Start a new game here"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for state: String in ["normal", "hover", "pressed"]:
			b.get_theme_stylebox(state).content_margin_left = 24
		b.add_theme_font_size_override("font_size", 23)
		if there:
			_button(row, "Start over", func() -> void:
				_slot = n
				show_page("sure"), Vector2(150, 88)).add_theme_font_size_override("font_size", 20)
	_button(column, "Back", show_page.bind("first"), Vector2(200, 56))


func _build_new() -> void:
	var column := _column("new", "New game")
	_label(column, "Which season does it start in?", 24)
	_season_buttons = _choices(column, SEASON_WORDS.keys(), SEASON_WORDS.keys(), func(which: String) -> void:
		_season = which
		_show_season()
		_show_choices())
	_season_note = _note(column)
	_label(column, "How hard should it be?", 24)
	_level_buttons = _choices(column, LEVEL_WORDS.keys(), LEVEL_WORDS.values().map(func(w: Array) -> String: return w[0]), func(which: String) -> void:
		_level = which
		_show_choices())
	_level_note = _note(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	_button(row, "Start", func() -> void: _begin(), Vector2(300, 68), Look.MOSS, Look.MOSS_HOVER).add_theme_font_size_override("font_size", 28)
	_button(row, "Back", func() -> void:
		stage.weather.begin("Summer")
		_dry()
		show_page("worlds"), Vector2(170, 68))


func _build_sure() -> void:
	var column := _column("sure", "Start over?")
	_note(column).text = "Everything in this world will be gone: the camp, the farm and the backpack."
	_button(column, "No, keep it", show_page.bind("worlds"), Vector2(380, 62), Look.MOSS, Look.MOSS_HOVER)
	_button(column, "Yes, start a new game", func() -> void: _new_world(_slot), Vector2(380, 62), Color(0.55, 0.20, 0.13), Color(0.68, 0.27, 0.17))


func _note(parent: Node) -> Label:
	var note := _label(parent, "", 20)
	note.custom_minimum_size = Vector2(620, 0)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return note


func _choices(parent: Node, keys: Array, words: Array, chosen: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var out := {}
	for i in keys.size():
		out[keys[i]] = _button(row, words[i], chosen.bind(keys[i]), Vector2(148, 60))
	return out


func _show_choices() -> void:
	for pair: Array in [[_season_buttons, _season], [_level_buttons, _level]]:
		for key: String in pair[0]:
			var on: bool = key == pair[1]
			Look.button(pair[0][key], Look.MOSS if on else Look.INSET, Look.MOSS_HOVER if on else Look.INSET_HOVER, Look.GOLD if on else Look.FRAME)
	_season_note.text = SEASON_WORDS[_season]
	_level_note.text = LEVEL_WORDS[_level][1]


func show_page(name_: String) -> void:
	_page = name_
	for key: String in _pages:
		_pages[key].visible = key == name_


func _dry() -> void:
	stage.weather.change("")
	stage.weather.strength = 0.0


## Turns the camp behind to the season that's picked.
func _show_season() -> void:
	_dry()
	stage.weather.begin(_season)
	if _season == "Winter":
		stage.weather.snow = 1.0
		stage.weather.change("snow")
		stage.weather.strength = 0.8
	stage.day.set_time(stage.day.time)


func _new_world(n: int) -> void:
	_slot = n
	_season = "Spring"
	_level = "normal"
	_show_season()
	_show_choices()
	show_page("new")


## Sound and controls are the same pages as in the game's own menu.
func _settings(which: String) -> void:
	_pages[_page].visible = false
	_title.visible = false
	stage.settings.open_page(which, func() -> void:
		_title.visible = true
		show_page("first"))


# --- off to play ---

## The chosen season and difficulty, in a fresh forest. Only now is what was in that place thrown away.
func _begin() -> void:
	if _starting:
		return
	SaveGame.pick(_slot)
	SaveGame.erase()
	Tuning.level = _level
	_go("Making a new land...", _season)


func play(n: int) -> void:
	if _starting:
		return
	SaveGame.pick(n)
	_go("Back to your camp...", "")


func _go(words: String, season: String) -> void:
	_starting = true
	_cover.get_node("Word").text = words
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_cover, "modulate:a", 1.0, 0.5)
	await tween.finished
	await get_tree().process_frame
	var tree := get_tree()
	var game: Node = load("res://main.tscn").instantiate()
	game.start_season = season
	game.land = Land.fresh_number()
	tree.root.remove_child(self)
	tree.root.add_child(game)
	tree.current_scene = game
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE and not _starting:
		if stage.settings.is_open():
			stage.settings.leave_page()
		elif _page != "first":
			show_page({"new": "worlds", "sure": "worlds"}.get(_page, "first"))
