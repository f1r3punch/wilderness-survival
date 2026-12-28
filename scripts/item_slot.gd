class_name ItemSlot
extends Button
## One square in the hotbar or backpack. Drag an item onto another square to move it.

signal dropped(from_index: int)
signal split  # held down for a moment, on a touch screen
signal dragging(on: bool)  # its item has been picked up, or let go of

const HOLD := 0.45  # seconds a finger has to stay

var index := 0
var item := ""
var amount := 0
var left := -1.0  # how much is left in a tool, 0 to 1; below 0 for anything else
var fresh := -1.0  # how fresh a food is, 1 down to 0; below 0 for anything else
var number := 0  # hotbar key shown in the corner (0 = none)
var selected := false
var held := false  # being dragged right now
var done := false  # this touch already did something, so lifting the finger does nothing more
var _down := 0.0
var takes: Callable  # says whether a dragged slot's item may go here; anything may if it isn't set
var part := ""  # for clothes: "body", "legs", "feet" or "back", shown faintly while it's empty


func _init() -> void:
	set_process(false)
	button_down.connect(func() -> void:
		done = false
		_down = 0.0
		set_process(TouchControls.on and amount > 1))
	button_up.connect(func() -> void: set_process(false))
	custom_minimum_size = Vector2(72, 72)
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Look.INSET if state != "hover" else Look.INSET_HOVER
		style.border_color = Look.FRAME
		style.set_border_width_all(3)
		style.set_corner_radius_all(18)
		add_theme_stylebox_override(state, style)


func _process(delta: float) -> void:
	_down += delta
	if held:
		set_process(false)
	elif _down >= HOLD:
		set_process(false)
		done = true
		split.emit()


func show_item(id: String, how_many: int, tool_left := -1.0, food_left := -1.0) -> void:
	left = tool_left
	fresh = food_left
	item = id
	amount = how_many
	tooltip_text = "" if id == "" else Items.title(id)
	if left >= 0.0:
		tooltip_text += "\n%d of %d %s left" % [roundi(left * Items.uses(id)), Items.uses(id), "bites" if Items.clothes_part(id) != "" else "uses"]
	if fresh >= 0.0:
		var days := fresh * Items.keeps(id)
		tooltip_text += "\nStays good for %s" % ("less than a day" if days < 1.0 else "about %d day%s" % [roundi(days), "" if roundi(days) == 1 else "s"])
	elif Items.INFO.get(id, {}).has("dry"):
		tooltip_text += "\nNever spoils"
	elif id == "spoiled_food":
		tooltip_text += "\nPut it in a compost bin"
	elif id == "compost":
		tooltip_text += "\nFertilizer: spread it on a garden bed"
	queue_redraw()


func _get_drag_data(_at: Vector2) -> Variant:
	if item == "" or done:
		return null
	var ghost := Control.new()
	var id := item
	ghost.draw.connect(func() -> void: Items.draw_icon(ghost, id, Vector2.ZERO, 56))
	set_drag_preview(ghost)
	held = true
	dragging.emit(true)
	queue_redraw()
	return {"slot": index}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("slot") and (not takes.is_valid() or takes.call(int(data["slot"])))


func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped.emit(int(data["slot"]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and held:
		held = false
		dragging.emit(false)
		queue_redraw()


func _draw() -> void:
	# Glossy highlight across the top.
	draw_style_box(_gloss(), Rect2(7, 5, size.x - 14, size.y * 0.3))
	if selected or held:
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = Look.GOLD if selected else Color(0.55, 1.0, 0.55)
		ring.set_border_width_all(5)
		ring.set_corner_radius_all(18)
		draw_style_box(ring, Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	if item == "" and part != "":
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var ghost: String = {"body": "linen_shirt", "legs": "linen_trousers", "feet": "linen_shoes", "back": "small_backpack"}[part]
		draw_texture_rect(Items.icon(ghost), Rect2(size * 0.18, size * 0.64), false, Color(0.25, 0.16, 0.10, 0.55))
	if item != "":
		Items.draw_icon(self, item, size / 2.0, size.x * 0.62)
		if amount > 1 or Items.kind_of(item) in ["bow", "can"]:
			var at := Vector2(0, size.y - (15 if left >= 0.0 or fresh >= 0.0 else 8))
			draw_string_outline(font, at, str(amount), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 20, 7, Look.INK)
			draw_string(font, at, str(amount), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 20, Color.WHITE)
	if item != "" and left >= 0.0:
		draw_wear(self, Rect2(12, size.y - 14, size.x - 24, 7), left)
	elif item != "" and fresh >= 0.0:
		draw_wear(self, Rect2(12, size.y - 12, size.x - 24, 4), fresh)
	if number > 0:
		draw_string(font, Vector2(9, 20), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Look.CREAM, 0.75))


## The little bar that shows how worn a tool is.
static func draw_wear(on: CanvasItem, where: Rect2, how_much: float) -> void:
	on.draw_rect(where.grow(1.5), Look.INK)
	var color := Color(0.46, 0.80, 0.32) if how_much > 0.5 else Color(0.97, 0.76, 0.25) if how_much > 0.2 else Color(0.93, 0.28, 0.20)
	on.draw_rect(Rect2(where.position, Vector2(maxf(where.size.x * how_much, 2.0), where.size.y)), color)


func _gloss() -> StyleBoxFlat:
	var g := StyleBoxFlat.new()
	g.bg_color = Color(1.0, 0.85, 0.65, 0.07)
	g.set_corner_radius_all(12)
	return g
