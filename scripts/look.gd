class_name Look
## The game's menu style in one place: carved wood and warm cream, to match the camp.

const PANEL := Color(0.30, 0.19, 0.12, 0.96)
const INSET := Color(0.17, 0.105, 0.07, 0.92)
const INSET_HOVER := Color(0.27, 0.17, 0.11, 0.96)
const FRAME := Color(0.66, 0.45, 0.26)
const CREAM := Color(1.0, 0.95, 0.83)
const INK := Color(0.12, 0.06, 0.03)
const GOLD := Color(1.0, 0.80, 0.30)
const MOSS := Color(0.37, 0.52, 0.22)
const MOSS_HOVER := Color(0.47, 0.64, 0.28)
const SHORT := Color(1.0, 0.62, 0.40)  # "you don't have enough"


static func box(fill: Color, edge: Color, width: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	return s


static func panel() -> StyleBoxFlat:
	var s := box(PANEL, FRAME, 5, 20)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 12
	s.content_margin_bottom = 14
	s.shadow_color = Color(0, 0, 0, 0.4)
	s.shadow_size = 10
	return s


static func button(b: Button, normal: Color, hover: Color, edge := FRAME, radius := 14) -> void:
	b.add_theme_stylebox_override("normal", box(normal, edge, 3, radius))
	b.add_theme_stylebox_override("hover", box(hover, edge, 3, radius))
	b.add_theme_stylebox_override("pressed", box(normal.darkened(0.2), edge, 3, radius))
	b.add_theme_stylebox_override("disabled", box(INSET, edge.darkened(0.35), 3, radius))
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", CREAM)
	b.add_theme_color_override("font_pressed_color", CREAM)
