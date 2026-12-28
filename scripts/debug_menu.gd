class_name DebugMenu
extends Node
## F1 panel for trying out balance numbers while playing. Nothing here is saved.
## The sliders are in categories; clicking one opens it and closes the one before.

var panel: PanelContainer
var sliders := {}  # key -> HSlider
var _game: Node3D
var _hud: Hud
var _title: Label
var _levels := {}  # "health" / "hunger" / "thirst" -> HSlider
var _scroll := ScrollContainer.new()
var _list: VBoxContainer  # the sliders, inside the scrolling part
var _groups := {}  # category -> [its button, its sliders]


func setup(game: Node3D, hud: Hud) -> void:
	_game = game
	_hud = hud
	panel = hud._bubble(Control.PRESET_TOP_RIGHT, Vector2(-22, 80))
	var column := hud._column(panel, 6)
	_title = hud._label(column, "", 22)
	apply_controls()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.get_v_scroll_bar().custom_minimum_size.x = 16
	column.add_child(_scroll)
	_list = hud._column(_scroll, 6)
	var now := _group("Right now")
	for level: Array in [["health", "Health now"], ["hunger", "Food level now"], ["thirst", "Water level now"], ["warmth", "Warmth now"], ["energy", "Energy now"]]:
		var key: String = level[0]
		var slider := _slider(now, level[1], 0.0, 100.0, 1.0, "")
		slider.value_changed.connect(func(v: float) -> void: _game.set(key, v))
		_levels[key] = slider
	var inside: VBoxContainer
	for s in Tuning.SLIDERS:
		var key: String = s[0]
		if Tuning.GROUPS.find_key(key):
			inside = _group(Tuning.GROUPS.find_key(key))
		var slider := _slider(inside, s[1], s[2], s[3], s[4], s[5])
		slider.value = Tuning.num(key)
		slider.value_changed.connect(func(v: float) -> void:
			Tuning.values[key] = v
			if key == "game_speed":
				Engine.time_scale = v)
		sliders[key] = slider

	var row := hud._row(column, 8)
	_button(row, "Give materials", func() -> void:
		if _game.inventory.room() < Inventory.SIZE:  # a big backpack first, or it wouldn't fit
			var old: Dictionary = _game.inventory.slots[Inventory.BACK]
			_game.inventory.slots[Inventory.BACK] = {"id": "leather_backpack", "count": 1}
			if not old.is_empty():
				_game.inventory.add(old["id"], 1)
		for id in ["stick", "stone", "wood", "coin", "fur", "feather", "hide", "pelt", "iron_ore", "iron", "herb", "dried_herb", "cotton_seed", "cotton", "linen", "leather"]:
			_game.inventory.add(id, 20)
		for id in ["potion", "bandage", "linen_shirt", "linen_trousers", "linen_shoes", "leather_jacket", "leather_trousers", "leather_boots", "ice_skates"]:
			_game.inventory.add(id, 1))
	var sky := hud._row(column, 8)
	_button(sky, "Next season", func() -> void: _game.weather.skip_season())
	_button(sky, "Rain or snow", func() -> void:
		var w: Weather = _game.weather
		w.change("" if w.falling != "" else "snow" if w.cold_enough() else "rain"))
	_button(row, "Regrow all", func() -> void: _game.regrow_everything())
	_button(row, "Reset", reset)
	open_group("Right now")
	panel.visible = false


## Adds a category: a button with room for sliders under it.
func _group(name_: String) -> VBoxContainer:
	var head := _button(_list, "", func() -> void: open_group("" if _groups[name_][1].visible else name_))
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var inside := _hud._column(_list, 0)
	_groups[name_] = [head, inside]
	return inside


## Shows one category's sliders and folds the rest away; "" folds them all.
func open_group(name_: String) -> void:
	for each: String in _groups:
		_groups[each][1].visible = each == name_
		_groups[each][0].text = ("  -  " if each == name_ else "  +  ") + each
	_scroll.scroll_vertical = 0


func apply_controls() -> void:
	_title.text = "Grown-up settings  (Menu to close)" if TouchControls.on else "Debug  (F1 to close)"


func reset() -> void:
	var normal := Tuning.defaults()
	for key: String in sliders:
		sliders[key].value = normal[key]


func toggle() -> void:
	panel.visible = not panel.visible
	if panel.visible:
		_hud.show_help(false)  # they share the same corner
		_fit()


## Only as tall as the screen allows; the rest scrolls.
func _fit() -> void:
	var content := _list.get_combined_minimum_size()
	var room := panel.get_viewport_rect().size.y - 240.0
	_scroll.custom_minimum_size = Vector2(content.x + 20.0, minf(content.y, room))
	panel.reset_size()


func _process(_delta: float) -> void:
	if panel.visible:
		_fit()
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
	slider.custom_minimum_size = Vector2(150, 20)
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


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 36)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.button(b, Look.INSET, Look.INSET_HOVER)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
