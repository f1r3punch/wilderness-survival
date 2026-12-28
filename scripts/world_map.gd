class_name WorldMap
extends Node
## The map and the little map in the corner. The woods start out hidden and fill in as the camper
## walks them, so the trader and the bear's cave are things to find.

static var SPAN := 90.0  # the map reaches this far from camp each way; set by Land
const FOG := 3.0  # metres to a square of the fog
const SEE := 15.0  # how far round the camper gets uncovered
const NEAR := 28.0  # how far the little map reaches
const MINI := 190.0
const BIG := 620.0
const UNKNOWN := Color(0.36, 0.27, 0.17)

var game: Node3D  # main.gd
var explored := PackedByteArray()  # one byte for each square of fog
var _wide := 0  # squares of fog each way: worked out once the land is laid, which decides SPAN
var _land: ImageTexture
var _fog_image: Image
var _fog: ImageTexture
var _mini := Control.new()
var _big := Control.new()
var _check := 0.0


func _ready() -> void:
	_wide = int(SPAN * 2.0 / FOG)
	explored.resize(_wide * _wide)
	_land = ImageTexture.create_from_image(_paint_land())
	_fog_image = Image.create_empty(_wide, _wide, false, Image.FORMAT_RGBA8)
	_fog_image.fill(UNKNOWN)
	_fog = ImageTexture.create_from_image(_fog_image)
	var hud: Hud = game.hud

	_mini.custom_minimum_size = Vector2.ONE * MINI
	hud._root.add_child(_mini)
	_mini.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_mini.offset_left = -MINI - 22
	_mini.offset_top = -MINI - 22
	_mini.offset_right = -22
	_mini.offset_bottom = -22
	_mini.draw.connect(_draw_mini)
	_mini.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			hud.toggle_map())
	hud.minimap = _mini
	hud._root.move_child(_mini, 0)  # menus and messages go over it

	var panel := hud._bubble(Control.PRESET_CENTER, Vector2.ZERO)
	var column := hud._column(panel, 10)
	var top := hud._row(column, 20)
	hud._label(top, "Map", 30).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(120, 44)
	close.add_theme_font_size_override("font_size", 20)
	Look.button(close, Look.INSET, Look.INSET_HOVER)
	close.pressed.connect(hud.close_menus)
	top.add_child(close)
	_big.custom_minimum_size = Vector2.ONE * BIG
	_big.draw.connect(_draw_big)
	column.add_child(_big)
	panel.visible = false
	hud._map = panel
	_look_around()


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		_look_around()
	_mini.visible = not game.hud.menu_open()
	if _mini.visible:
		_mini.queue_redraw()
	if game.hud.map_open():
		_big.queue_redraw()


## The whole land as a picture, one dot to a metre.
func _paint_land() -> Image:
	var size := int(SPAN * 2.0)
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var terrain: Terrain = game._terrain
	for j in size:
		for i in size:
			var x := i - SPAN + 0.5
			var z := j - SPAN + 0.5
			var c := terrain._color(x, z)
			if terrain.pond_distance(x, z) < Terrain.POND_RADIUS or terrain.in_river(x, z, 0.0):
				c = Color(0.27, 0.55, 0.76)
				if Pier.on(x, z, 0.4):
					c = Color(0.56, 0.38, 0.22)
			elif terrain.road_distance(x, z) < 0.9:
				c = Color(0.73, 0.57, 0.34)  # a little clearer than on the ground
			image.set_pixel(i, j, c)
	for h: Harvestable in game.scenery.harvestables:
		var dot := Color(0.13, 0.27, 0.13) if h.kind == "tree" else Color(0.55, 0.54, 0.56)
		var at := Vector2i(int(h.position.x + SPAN), int(h.position.z + SPAN))
		for off: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var p := at + off
			if p.x >= 0 and p.y >= 0 and p.x < size and p.y < size:
				image.set_pixelv(p, dot)
	return image


## Uncovers the fog around the camper.
func _look_around() -> void:
	if game.dead:
		return
	var at := Vector2(game.player.position.x, game.player.position.z)
	var changed := false
	for j in range(_square(at.y - SEE), _square(at.y + SEE) + 1):
		for i in range(_square(at.x - SEE), _square(at.x + SEE) + 1):
			if explored[j * _wide + i] == 0 and at.distance_to(Vector2(i + 0.5, j + 0.5) * FOG - Vector2.ONE * SPAN) < SEE:
				explored[j * _wide + i] = 1
				_fog_image.set_pixel(i, j, Color(UNKNOWN, 0.0))
				changed = true
	if changed:
		_fog.update(_fog_image)


func _square(v: float) -> int:
	return clampi(floori((v + SPAN) / FOG), 0, _wide - 1)


func seen(x: float, z: float) -> bool:
	return explored[_square(z) * _wide + _square(x)] == 1


## Puts back what had been uncovered in a saved game.
func remember(saved: PackedByteArray) -> void:
	# Big lands were once kept on a smaller sheet of fog that stopped short of the far side: its squares are the first ones of this.
	var was := roundi(sqrt(saved.size()))
	if was > 0 and was <= _wide and was * was == saved.size():
		for i in saved.size():
			explored[(i / was) * _wide + i % was] = saved[i]
		for i in explored.size():
			_fog_image.set_pixel(i % _wide, i / _wide, Color(UNKNOWN, 0.0) if explored[i] else UNKNOWN)
		_fog.update(_fog_image)
	_look_around()


## The things marked on the maps: [where, what, always shown even from far off].
func markers() -> Array:
	var out: Array = [[Vector2.ZERO, "camp", true]]
	for s: Structure in game.builder.structures:
		if s.kind in ["tent", "floor"]:
			out.append([Vector2(s.position.x, s.position.z), s.kind, false])
	if seen(Trader.SPOT.x, Trader.SPOT.y):
		out.append([Trader.SPOT, "trader", false])
	if seen(Scenery.DEN.x, Scenery.DEN.y):
		out.append([Scenery.DEN, "cave", false])
	for mine: Vector2 in Scenery.MINES + Scenery.DEN_IRON.slice(0, 1):
		if seen(mine.x, mine.y):
			out.append([mine, "iron", false])
	for p: Pickup in game.scenery.pickups:
		if p.item == "bag":
			out.append([Vector2(p.position.x, p.position.z), "bag", true])
	return out


func _mark(on: Control, at: Vector2, what: String, size: float) -> void:
	match what:
		"camp":
			on.draw_circle(at, size * 0.55, Look.INK, true, -1.0, true)
			on.draw_circle(at, size * 0.42, Color(1.0, 0.55, 0.18), true, -1.0, true)
			on.draw_circle(at, size * 0.2, Look.GOLD, true, -1.0, true)
		"floor":
			on.draw_rect(Rect2(at - Vector2.ONE * size * 0.3, Vector2.ONE * size * 0.6), Color(0.62, 0.40, 0.22))
			on.draw_rect(Rect2(at - Vector2.ONE * size * 0.3, Vector2.ONE * size * 0.6), Look.INK, false, 1.5)
		"tent":
			Items.draw_icon(on, "tent", at, size * 1.5)
		"trader":
			on.draw_circle(at, size * 0.75, Look.INK, true, -1.0, true)
			Items.draw_icon(on, "coin", at, size * 1.25)
		"cave":
			on.draw_circle(at, size * 0.6, Look.INK, true, -1.0, true)
			on.draw_circle(at + Vector2(0, size * 0.12), size * 0.34, Color(0.45, 0.40, 0.38), true, -1.0, true)
		"iron":
			Items.draw_icon(on, "iron_ore", at, size * 1.35)
		"bag":
			var pulse := 1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.008)
			on.draw_circle(at, size * 0.85 * pulse, Color(0.95, 0.20, 0.14), true, -1.0, true)
			Items.draw_icon(on, "bag", at, size * 1.3)


## The arrow that shows the camper, pointing the way they face.
func _arrow(on: Control, at: Vector2, heading: Vector2, size: float) -> void:
	var side := heading.orthogonal()
	var points := PackedVector2Array([at + heading * size, at - heading * size * 0.7 + side * size * 0.7,
			at - heading * size * 0.3, at - heading * size * 0.7 - side * size * 0.7])
	on.draw_colored_polygon(points, Color.WHITE)
	points.append(points[0])
	on.draw_polyline(points, Look.INK, 2.0, true)


func _heading() -> Vector2:
	var r: float = game.player.body.rotation.y
	return Vector2(sin(r), cos(r))


## Round, and turned so that the top is the way the camera looks.
func _draw_mini() -> void:
	var c := Vector2.ONE * MINI / 2.0
	var radius := MINI / 2.0 - 4.0
	var turned: float = game.player.camera_yaw
	var scale := radius / NEAR
	var me := Vector2(game.player.position.x, game.player.position.z)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var v := Vector2.from_angle(TAU * i / 48.0) * radius
		points.append(c + v)
		uvs.append((me + v.rotated(-turned) / scale + Vector2.ONE * SPAN) / (SPAN * 2.0))
	_mini.draw_circle(c, radius + 4.0, Look.INK, true, -1.0, true)
	_mini.draw_colored_polygon(points, Color.WHITE, uvs, _land)
	_mini.draw_colored_polygon(points, Color.WHITE, uvs, _fog)
	_mini.draw_arc(c, radius + 1.0, 0.0, TAU, 64, Look.FRAME, 5.0, true)
	for m: Array in markers():
		var v: Vector2 = ((m[0] as Vector2) - me).rotated(turned) * scale
		if v.length() > radius - 10.0:
			if not m[2]:
				continue
			v = v.limit_length(radius - 6.0)  # off the edge: show which way it is
		_mark(_mini, c + v, m[1], 14.0)
	_arrow(_mini, c, _heading().rotated(turned), 11.0)


## North up, with everything uncovered so far.
func _draw_big() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2.ONE * BIG)
	_big.draw_texture_rect(_land, rect, false)
	_big.draw_texture_rect(_fog, rect, false)
	_big.draw_rect(rect, Look.FRAME, false, 4.0)
	var scale := BIG / (SPAN * 2.0)
	var font := _big.get_theme_default_font()
	for m: Array in markers():
		_mark(_big, ((m[0] as Vector2) + Vector2.ONE * SPAN) * scale, m[1], 16.0)
	for p: Pickup in game.scenery.pickups:
		if p.item == "bag":
			var at := (Vector2(p.position.x, p.position.z) + Vector2.ONE * SPAN) * scale + Vector2(-100, 34)
			var left := maxi(ceili(p.time_left()), 0)
			var words := "Your things %d:%02d" % [left / 60, left % 60]
			_big.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, 200, 17, 6, Look.INK)
			_big.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, 200, 17, Look.GOLD)
	var me := Vector2(game.player.position.x, game.player.position.z)
	_arrow(_big, (me + Vector2.ONE * SPAN) * scale, _heading(), 12.0)
