class_name Hud
extends CanvasLayer
## Glossy blue bubble panels: berries, hunger, hotbar, backpack, cooking and messages.

signal craft_pressed(recipe: Dictionary)
signal cook_pressed(recipe: Dictionary)
signal eat_pressed(id: String)

var inventory: Inventory
var selected := 0
var _root := Control.new()
var _count: Label
var _hunger_bar: ProgressBar
var _thirst_bar: ProgressBar
var _prompt: PanelContainer
var _prompt_label: Label
var _toast: Label
var _toast_time := 0.0
var _slots: Array[ItemSlot] = []
var _bag: PanelContainer
var _craft: PanelContainer
var _sections := {}  # category name -> its block in the crafting menu
var _tabs := {}  # category name -> its button
var _cook: PanelContainer
var _cook_bar: ProgressBar
var _recipe_buttons: Array[Dictionary] = []  # {"button": Button, "recipe": Dictionary}


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_status()
	_build_hotbar()
	_build_bag()
	_build_crafting()
	_build_cooking()

	var help := _bubble(Control.PRESET_TOP_RIGHT, Vector2(-24, 24))
	_label(help, "WASD walk    F interact    1-8 hold item\nLeft click eat or swing    Tab backpack    C crafting    F1 debug", 17)

	_prompt = _bubble(Control.PRESET_CENTER_BOTTOM, Vector2(0, -130))
	_prompt_label = _label(_prompt, "", 26)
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

	inventory.changed.connect(refresh)
	refresh()


func _build_status() -> void:
	var berries := _bubble(Control.PRESET_TOP_LEFT, Vector2(24, 24))
	var row := _row(berries, 14)
	_icon(row, "berries", 46)
	_count = _label(row, "Berries: 0", 34)

	var hunger := _bubble(Control.PRESET_TOP_LEFT, Vector2(24, 112))
	var bars := _column(hunger, 2)
	_hunger_bar = _need_row(bars, "Food", Color(1.0, 0.66, 0.18))
	_thirst_bar = _need_row(bars, "Water", Color(0.36, 0.84, 1.0))


func _need_row(parent: Node, text: String, color: Color) -> ProgressBar:
	var row := _row(parent, 12)
	_label(row, text, 24).custom_minimum_size.x = 74
	return _bar(row, 180, color)


func _build_hotbar() -> void:
	var panel := _bubble(Control.PRESET_CENTER_BOTTOM, Vector2(0, -18))
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())  # just the slots
	var row := _row(panel, 8)
	for i in Inventory.HOTBAR:
		var slot := _slot(row, i)
		slot.number = i + 1


func _build_bag() -> void:
	_bag = _bubble(Control.PRESET_CENTER, Vector2(0, -60))
	var left := _column(_bag, 10)
	_label(left, "Backpack", 30)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	left.add_child(grid)
	for i in range(Inventory.HOTBAR, Inventory.SIZE):
		_slot(grid, i)
	_label(left, "Drag items to move them. Right-click food to eat it.", 17)
	_bag.visible = false


## Crafting menu: category buttons on the left, everything you can make on the right.
func _build_crafting() -> void:
	_craft = _bubble(Control.PRESET_CENTER, Vector2(24, -60))  # clear of the food and water bars
	var column := _column(_craft, 12)
	_label(column, "Crafting", 30)
	var row := _row(column, 22)
	var side := _column(row, 10)
	for tab: String in ["All"] + Items.CATEGORIES:
		var button := Button.new()
		button.text = tab
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(150, 54)
		button.add_theme_font_size_override("font_size", 22)
		button.pressed.connect(_show_category.bind(tab))
		side.add_child(button)
		_tabs[tab] = button

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(750, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	var list := _column(scroll, 14)
	for category in Items.CATEGORIES:
		var section := _column(list, 8)
		_label(section, category, 22)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 10)
		section.add_child(grid)
		for recipe in Items.CRAFT:
			if recipe["category"] == category:
				_recipe(grid, recipe, craft_pressed)
		for recipe in Items.COOK:
			if recipe["category"] == category:
				_recipe(grid, recipe, cook_pressed, true)
		_sections[category] = section
	_show_category("All")
	_craft.visible = false


func _show_category(tab: String) -> void:
	for category: String in _sections:
		_sections[category].visible = tab == "All" or tab == category
	for name_: String in _tabs:
		var on := name_ == tab
		for state in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.25, 0.68, 0.92) if on else Color(0.05, 0.22, 0.46)
			if state == "hover" and not on:
				style.bg_color = Color(0.12, 0.42, 0.74)
			style.border_color = Color(1.0, 0.82, 0.25) if on else Color(0.42, 0.70, 0.94)
			style.set_border_width_all(3)
			style.set_corner_radius_all(20)
			_tabs[name_].add_theme_stylebox_override(state, style)


func _build_cooking() -> void:
	_cook = _bubble(Control.PRESET_CENTER, Vector2(0, -60))
	var column := _column(_cook, 12)
	_label(column, "Campfire cooking", 30)
	for recipe in Items.COOK:
		_recipe(column, recipe, cook_pressed)
	_cook_bar = _bar(column, 340, Color(1.0, 0.45, 0.12))
	_cook_bar.visible = false
	_label(column, "F or Esc to close", 17)
	_cook.visible = false


## One recipe card. campfire_only cards are for information: cooking happens at the fire.
func _recipe(parent: Node, recipe: Dictionary, what: Signal, campfire_only := false) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(360, 66)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal": Color(0.14, 0.55, 0.30), "hover": Color(0.20, 0.70, 0.38),
				"pressed": Color(0.10, 0.40, 0.22), "disabled": Color(0.07, 0.20, 0.40)}[state]
		style.border_color = Color(0.62, 0.88, 1.0, 0.8)
		style.set_border_width_all(3)
		style.set_corner_radius_all(20)
		button.add_theme_stylebox_override(state, style)
	button.draw.connect(func() -> void:
		var font := button.get_theme_default_font()
		var fade := Color(1, 1, 1, 0.55) if button.disabled else Color.WHITE
		Items.draw_icon(button, recipe["makes"], Vector2(36, 33), 42)
		button.draw_string(font, Vector2(72, 29), Items.title(recipe["makes"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, fade)
		var x := 72.0
		if campfire_only:
			button.draw_string(font, Vector2(x, 53), "At the campfire:", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.75, 0.45))
			x += font.get_string_size("At the campfire:  ", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		# What you have / what it takes, in orange when you're short.
		for id: String in recipe["needs"]:
			var need: int = recipe["needs"][id]
			var have := inventory.count(id)
			var text := "%s %d/%d" % [Items.title(id), have, need]
			button.draw_string(font, Vector2(x, 53), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
					Color(0.85, 1.0, 0.88) if have >= need else Color(1.0, 0.68, 0.45))
			x += font.get_string_size(text + "    ", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	button.pressed.connect(func() -> void: what.emit(recipe))
	parent.add_child(button)
	_recipe_buttons.append({"button": button, "recipe": recipe, "info": campfire_only})


func _slot(parent: Node, index: int) -> ItemSlot:
	var slot := ItemSlot.new()
	parent.add_child(slot)
	slot.pressed.connect(_slot_pressed.bind(index))
	slot.index = index
	slot.dropped.connect(func(from: int) -> void: inventory.swap(from, index))
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			if Items.food(inventory.id_at(index)) > 0:
				eat_pressed.emit(inventory.id_at(index)))
	_slots.append(slot)
	return slot


func _slot_pressed(index: int) -> void:
	if index < Inventory.HOTBAR:
		select(index)


func refresh() -> void:
	for slot in _slots:
		var index := slot.index
		var data := inventory.slots[index]
		slot.selected = index == selected
		slot.show_item(data.get("id", ""), data.get("count", 0))
	for entry in _recipe_buttons:
		var button: Button = entry["button"]
		button.disabled = entry["info"] or not inventory.can_make(entry["recipe"])
		button.queue_redraw()
	_count.text = "Berries: %d" % inventory.count("berries")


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
	return _bag.visible or _craft.visible or _cook.visible


func close_menus() -> void:
	_bag.visible = false
	_craft.visible = false
	_cook.visible = false
	refresh()


func toggle_crafting() -> void:
	var open := not _craft.visible
	close_menus()
	_craft.visible = open


func toggle_bag() -> void:
	_bag.visible = not _bag.visible
	_craft.visible = false
	_cook.visible = false
	refresh()


func set_cooking(open: bool) -> void:
	_cook.visible = open
	if open:
		_bag.visible = false
		_craft.visible = false
		refresh()


func set_cook_progress(fraction: float) -> void:
	_cook_bar.visible = fraction > 0.0
	_cook_bar.value = fraction * 100.0


func set_hunger(value: float) -> void:
	_hunger_bar.value = value


func set_thirst(value: float) -> void:
	_thirst_bar.value = value


func show_prompt(text: String) -> void:
	_prompt.visible = text != "" and not menu_open()
	_prompt_label.text = text
	_prompt.reset_size()


func message(text: String) -> void:
	_toast.text = text
	_toast_time = 2.5


func _process(delta: float) -> void:
	_toast_time -= delta
	_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)


func _bubble(preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.36, 0.68, 0.94)
	style.border_color = Color(0.62, 0.88, 1.0)
	style.set_border_width_all(4)
	style.set_corner_radius_all(28)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", style)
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


func _icon(parent: Node, id: String, size: float) -> void:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(size, size)
	icon.draw.connect(func() -> void: Items.draw_icon(icon, id, icon.size / 2.0, size))
	parent.add_child(icon)


func _bar(parent: Node, width: float, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, 22)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.03, 0.12, 0.28)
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
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.14, 0.32))
	label.add_theme_constant_override("outline_size", 6)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label
