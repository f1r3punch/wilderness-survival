class_name ItemSlot
extends Button
## One square in the hotbar or backpack. Drag an item onto another square to move it.

signal dropped(from_index: int)

var index := 0
var item := ""
var amount := 0
var number := 0  # hotbar key shown in the corner (0 = none)
var selected := false
var held := false  # being dragged right now


func _init() -> void:
	custom_minimum_size = Vector2(72, 72)
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.05, 0.22, 0.46) if state != "hover" else Color(0.12, 0.42, 0.74)
		style.border_color = Color(0.42, 0.70, 0.94)
		style.set_border_width_all(3)
		style.set_corner_radius_all(18)
		add_theme_stylebox_override(state, style)


func show_item(id: String, how_many: int) -> void:
	item = id
	amount = how_many
	tooltip_text = "" if id == "" else Items.title(id)
	queue_redraw()


func _get_drag_data(_at: Vector2) -> Variant:
	if item == "":
		return null
	var ghost := Control.new()
	var id := item
	ghost.draw.connect(func() -> void: Items.draw_icon(ghost, id, Vector2.ZERO, 56))
	set_drag_preview(ghost)
	held = true
	queue_redraw()
	return {"slot": index}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("slot")


func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped.emit(int(data["slot"]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and held:
		held = false
		queue_redraw()


func _draw() -> void:
	# Glossy highlight across the top.
	draw_style_box(_gloss(), Rect2(7, 5, size.x - 14, size.y * 0.3))
	if selected or held:
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = Color(1.0, 0.82, 0.25) if selected else Color(0.55, 1.0, 0.55)
		ring.set_border_width_all(5)
		ring.set_corner_radius_all(18)
		draw_style_box(ring, Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	if item != "":
		Items.draw_icon(self, item, size / 2.0, size.x * 0.62)
		if amount > 1:
			var at := Vector2(0, size.y - 8)
			draw_string_outline(font, at, str(amount), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 20, 7, Color(0.02, 0.08, 0.2))
			draw_string(font, at, str(amount), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 20, Color.WHITE)
	if number > 0:
		draw_string(font, Vector2(9, 20), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.75, 0.90, 1.0))


func _gloss() -> StyleBoxFlat:
	var g := StyleBoxFlat.new()
	g.bg_color = Color(1, 1, 1, 0.09)
	g.set_corner_radius_all(12)
	return g
