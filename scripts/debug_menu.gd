class_name DebugMenu
extends Node
## F1 panel for trying out balance numbers while playing. Nothing here is saved.

var panel: PanelContainer
var sliders := {}  # key -> HSlider
var _game: Node3D
var _hud: Hud
var _levels := {}  # "hunger" / "thirst" -> HSlider


func setup(game: Node3D, hud: Hud) -> void:
	_game = game
	_hud = hud
	panel = hud._bubble(Control.PRESET_TOP_RIGHT, Vector2(-24, 108))
	var column := hud._column(panel, 3)
	hud._label(column, "Debug  (F1 to close)", 22)
	for level: Array in [["hunger", "Food level now"], ["thirst", "Water level now"]]:
		var key: String = level[0]
		var slider := _slider(column, level[1], 0.0, 100.0, 1.0, "")
		slider.value_changed.connect(func(v: float) -> void: _game.set(key, v))
		_levels[key] = slider
	for s in Tuning.SLIDERS:
		var key: String = s[0]
		var slider := _slider(column, s[1], s[2], s[3], s[4], s[5])
		slider.value = Tuning.num(key)
		slider.value_changed.connect(func(v: float) -> void:
			Tuning.values[key] = v
			if key == "game_speed":
				Engine.time_scale = v)
		sliders[key] = slider

	var row := hud._row(column, 8)
	_button(row, "Give materials", func() -> void:
		for id in ["stick", "stone", "wood"]:
			_game.inventory.add(id, 20))
	_button(row, "Regrow all", func() -> void: _game.regrow_everything())
	_button(row, "Reset", reset)
	panel.visible = false


func reset() -> void:
	var normal := Tuning.defaults()
	for key: String in sliders:
		sliders[key].value = normal[key]


func toggle() -> void:
	panel.visible = not panel.visible


func _process(_delta: float) -> void:
	if panel.visible:
		# Follow the real bars as they drain, without counting that as a change.
		for key: String in _levels:
			var slider: HSlider = _levels[key]
			slider.set_value_no_signal(_game.get(key))
			slider.get_meta("show").call(slider.value)


func _slider(parent: Node, text: String, low: float, high: float, step: float, unit: String) -> HSlider:
	var row := _hud._row(parent, 10)
	_hud._label(row, text, 16).custom_minimum_size.x = 188
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(150, 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var number := _hud._label(row, "", 16)
	number.custom_minimum_size.x = 56
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var show_value := func(v: float) -> void:
		number.text = ("%d" % roundi(v) if step >= 1.0 else "%.1f" % v) + unit
	slider.set_meta("show", show_value)
	slider.value_changed.connect(show_value)
	show_value.call(slider.value)
	return slider


func _button(parent: Node, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 36)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.12, 0.42, 0.74) if state == "hover" else Color(0.05, 0.22, 0.46)
		style.border_color = Color(0.42, 0.70, 0.94)
		style.set_border_width_all(2)
		style.set_corner_radius_all(14)
		b.add_theme_stylebox_override(state, style)
	b.pressed.connect(action)
	parent.add_child(b)
