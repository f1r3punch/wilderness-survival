class_name Meter
extends Control
## A chunky health, food, water, warmth or energy gauge: round wooden badge, then a bar that drains.
## Wobbles and glows red when it runs low.

const LOW := 25.0

var kind := "food"  # "health", "food" or "water"
var value := 100.0
var _shown := 100.0
var _time := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(262, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	_shown = lerpf(_shown, value, 1.0 - exp(-7.0 * delta))
	queue_redraw()


func _draw() -> void:
	var low := value < LOW
	var pulse := (sin(_time * 6.0) * 0.5 + 0.5) if low else 0.0
	var color := Color(0.96, 0.60, 0.20) if kind == "food" else Color(0.33, 0.72, 0.88)
	if kind == "health":
		color = Color(0.86, 0.27, 0.27)
	if kind == "energy":
		color = Color(0.62, 0.80, 0.30)
	if kind == "warmth":  # goes blue as it drains
		color = Color(0.45, 0.70, 0.95).lerp(Color(0.98, 0.78, 0.30), smoothstep(20.0, 65.0, _shown))
		color = color.lerp(Color(0.75, 0.90, 1.0), pulse * 0.75)
	else:
		color = color.lerp(Color(0.92, 0.22, 0.14), pulse * 0.75)

	# Bar: wooden trough with a rounded fill and a soft highlight.
	var trough := Rect2(34, 14, size.x - 38, 28)
	var back := Look.box(Look.INSET, Look.FRAME, 4, 14)
	back.shadow_color = Color(0, 0, 0, 0.35)
	back.shadow_size = 5
	draw_style_box(back, trough)
	var room := trough.size.x - 34.0
	var width := room * clampf(_shown / 100.0, 0.0, 1.0)
	if width > 1.0:
		var fill := Rect2(trough.position.x + 6, trough.position.y + 6, 22.0 + width, 16)
		draw_style_box(Look.box(color, color, 0, 8), fill)
		draw_style_box(Look.box(Color(1, 1, 1, 0.28), Color.WHITE, 0, 3), Rect2(fill.position + Vector2(24, 3), Vector2(maxf(fill.size.x - 32, 0), 4)))
	# Quarter marks, like notches cut in the wood.
	for i in [1, 2, 3]:
		var x: float = trough.position.x + 28.0 + room * i / 4.0
		draw_line(Vector2(x, trough.position.y + 6), Vector2(x, trough.position.y + 11), Color(0.12, 0.06, 0.03, 0.55), 2.0)

	# Badge.
	var c := Vector2(28, 28)
	if low:
		c.x += sin(_time * 24.0) * 1.5 * pulse
	draw_circle(c + Vector2(0, 3), 27, Color(0, 0, 0, 0.3), true, -1.0, true)
	draw_circle(c, 27, Look.FRAME, true, -1.0, true)
	draw_circle(c, 22, Look.INSET.lerp(Color(0.6, 0.12, 0.08), pulse * 0.6), true, -1.0, true)
	if kind == "warmth":
		_thermometer(c, color)
		return
	if kind == "energy":
		var bolt := PackedVector2Array([Vector2(3, -15), Vector2(-9, 2), Vector2(-1.5, 2), Vector2(-4, 15), Vector2(9, -4), Vector2(1.5, -4), Vector2(6, -15)])
		draw_polyline(Transform2D(0.0, c) * (bolt + PackedVector2Array([bolt[0]])), Look.INK, 6.0, true)
		draw_colored_polygon(Transform2D(0.0, c) * bolt, Color(1.0, 0.86, 0.30))
		return
	Items.draw_icon(self, {"health": "heart", "food": "cooked_meat", "water": "water"}[kind], c, 34.0)


func _thermometer(c: Vector2, color: Color) -> void:
	var top := c + Vector2(0, -11)
	var bulb := c + Vector2(0, 9)
	for layer: Array in [[Look.INK, 8.0, 9.5], [Look.CREAM, 5.6, 7.4], [Color(0.33, 0.24, 0.18), 3.4, 5.4]]:
		draw_line(top, bulb, layer[0], layer[1] * 1.6, true)
		draw_circle(top, layer[1] * 0.8, layer[0], true, -1.0, true)
		draw_circle(bulb, layer[2], layer[0], true, -1.0, true)
	draw_line(bulb, bulb.lerp(top, clampf(_shown / 100.0, 0.08, 1.0)), color, 4.4, true)
	draw_circle(bulb, 5.2, color, true, -1.0, true)
