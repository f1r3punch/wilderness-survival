class_name Hud
extends CanvasLayer
## Glossy blue bubble panels: berry counter, pick-up prompt and controls.

var _count: Label
var _prompt: PanelContainer


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var berries := _bubble(root, Control.PRESET_TOP_LEFT, Vector2(24, 24))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	berries.add_child(row)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(46, 46)
	icon.draw.connect(func() -> void:
		for p in [Vector2(15, 28), Vector2(31, 29), Vector2(23, 15)]:
			icon.draw_circle(p, 10.0, Color(0.90, 0.12, 0.22), true, -1.0, true)
			icon.draw_circle(p + Vector2(-3, -3), 2.8, Color(1, 0.75, 0.78), true, -1.0, true))
	row.add_child(icon)
	_count = _label(row, "Berries: 0", 34)

	_prompt = _bubble(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -130))
	_label(_prompt, "Press  E  to pick berries", 28)
	_prompt.visible = false

	var help := _bubble(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -24))
	_label(help, "W A S D  walk      E  pick      Mouse wheel  zoom", 20)


func _bubble(root: Control, preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.36, 0.68, 0.93)
	style.border_color = Color(0.62, 0.88, 1.0)
	style.set_border_width_all(4)
	style.set_corner_radius_all(30)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	panel.set_anchors_preset(preset)
	if preset == Control.PRESET_CENTER_BOTTOM:
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = offset.x
	panel.offset_right = offset.x
	panel.offset_top = offset.y
	panel.offset_bottom = offset.y
	return panel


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


func set_berries(amount: int) -> void:
	_count.text = "Berries: %d" % amount


func show_prompt(on: bool) -> void:
	_prompt.visible = on
