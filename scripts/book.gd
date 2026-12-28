class_name Book
extends Control
## The camp journal: a leather book with a bookmark for each chapter, used by the Make menu, the crafting table and every
## other workshop station. A station's left page shows the station itself, its fire and what is on it; the right one has cards.
## Its pictures come from tools/blender/make_book.py.

signal turned  # a page went over
signal picked(recipe: Dictionary)
signal wanted(recipe: Dictionary, all: bool)  # stations: put one on, or as many as fit
signal fuel_pressed

const COVER := Vector2(1172, 651)  # the open book
const PAGE := Vector2(535, 586)
const PAGES_AT := Vector2(51, 32)  # the left page's corner on the cover
const TAB := Vector2(122, 97)
const TAB_UP := 68.0  # how much of a bookmark sticks out
const RAISED := 9.0  # and how much more the open one does
const CARD := Vector2(472, 148)
const ON_PAGE := 3  # cards on one page
const TURN := 0.42  # seconds

const INK := Color(0.23, 0.13, 0.07)
const FAINT := Color(0.23, 0.13, 0.07, 0.62)
const ENOUGH := Color(0.20, 0.36, 0.08)
const MISSING := Color(0.68, 0.14, 0.06)

## Each chapter: its colour, the picture on its bookmark, a line under its name, a tip and the plant pressed beside it.
const CHAPTERS := {
	"Contents": {"color": Color(0.56, 0.40, 0.24), "icon": "", "line": ""},
	"Tools": {"color": Color(0.72, 0.36, 0.16), "icon": "axe", "line": "Stone, sticks and patience", "plant": "leaf",
		"tip": "Stone tools last for about 30 jobs. A repair bench makes them like new, for half of what they cost."},
	"Weapons": {"color": Color(0.64, 0.17, 0.14), "icon": "bow", "line": "For hunting, and for being brave", "plant": "fern",
		"tip": "Wolves growl before they bite. Run toward home: they never come close to anything you've built."},
	"Workshop": {"color": Color(0.74, 0.54, 0.16), "icon": "worktable", "line": "Stand beside one to use it", "plant": "fern",
		"tip": "Put the crafting table down first. Most other things are made there."},
	"Structures": {"color": Color(0.38, 0.52, 0.20), "icon": "chest", "line": "To make the camp a home", "plant": "daisy",
		"tip": "Stand a scarecrow by the garden and the crows stay away. What's in a chest nearby can be used for making things."},
	"House": {"color": Color(0.22, 0.47, 0.50), "icon": "wall", "line": "Floors first, then walls, then a roof", "plant": "leaf",
		"tip": "Everything clicks together. Changed your mind? Any piece can be packed up again."},
	"Food": {"color": Color(0.80, 0.45, 0.12), "icon": "cooked_meat", "line": "Simple food, cooked at the campfire", "plant": "daisy",
		"tip": "Raw meat and fish go bad in two days, fruit and vegetables in four. A larder keeps them good three times as long, and dried meat never spoils."},
	"Stove": {"color": Color(0.46, 0.34, 0.30), "icon": "pot_pie", "line": "Big meals, cooked on a stove", "plant": "leaf",
		"tip": "Meals from the stove fill you up and give you energy too. Herb tea, from dried herbs, warms you on cold days."},
	"Medicine": {"color": Color(0.70, 0.30, 0.42), "icon": "bandage", "line": "For scrapes and bites", "plant": "daisy",
		"tip": "The pink flowers in the woods are healing herbs. A cauldron turns them into potions."},
	"Camp and garden": {"color": Color(0.38, 0.52, 0.20), "icon": "tent", "line": "A place to sleep, fish and grow things", "plant": "daisy",
		"tip": "If you faint, you wake up at your newest tent or bed."},
	"Backpacks": {"color": Color(0.72, 0.36, 0.16), "icon": "leather_backpack", "line": "Room for everything you find", "plant": "leaf",
		"tip": "Backpacks never wear out. Hides come from deer, and linen is woven on a loom."},
	"Linen clothes": {"color": Color(0.25, 0.42, 0.62), "icon": "linen_shirt", "line": "Light, soft and good for summer", "plant": "fern",
		"tip": "Grow cotton in the garden, then weave it into linen on a loom."},
	"Leather clothes": {"color": Color(0.52, 0.30, 0.16), "icon": "leather_jacket", "line": "Warm enough for the snow", "plant": "leaf",
		"tip": "A tanning rack turns a hide and some wood into leather. When the lake freezes, put your skates on and off you go!"},
	"Iron": {"color": Color(0.40, 0.44, 0.50), "icon": "iron", "line": "From rock to shining metal", "plant": "fern",
		"tip": "Iron ore lies far out in the wild, where wolves keep watch. The trader sells it too."},
	"Linen": {"color": Color(0.25, 0.42, 0.62), "icon": "linen", "line": "Thread by thread", "plant": "daisy",
		"tip": "Sew linen into clothes and a backpack at a crafting table."},
	"Leather": {"color": Color(0.52, 0.30, 0.16), "icon": "leather", "line": "Tough, warm and made to last", "plant": "leaf",
		"tip": "Hides come from deer. Leather makes the warmest clothes and the biggest backpack."},
	"Potions": {"color": Color(0.70, 0.30, 0.42), "icon": "potion", "line": "For when a bite was a bad one", "plant": "daisy",
		"tip": "The pink flowers in the woods are healing herbs. Pick them fresh for potions."},
	"Tea and soup": {"color": Color(0.38, 0.52, 0.20), "icon": "herb_tea", "line": "Something warm in a bowl", "plant": "leaf",
		"tip": "Tea needs dried herbs. Hang fresh ones on a drying rack for two days."},
	"Oven": {"color": Color(0.80, 0.45, 0.12), "icon": "pot_pie", "line": "Golden and crusty", "plant": "daisy",
		"tip": "Meals from the stove fill you up and give you energy too."},
	"Feasts": {"color": Color(0.64, 0.17, 0.14), "icon": "turkey_roast", "line": "Worth a long day's hunt", "plant": "fern",
		"tip": "A larder keeps cooked meals good for much longer."},
	"Herbs": {"color": Color(0.38, 0.52, 0.20), "icon": "dried_herb", "line": "Hung up by their stems", "plant": "daisy",
		"tip": "Three bunches of dried herbs make a cup of tea on the stove."},
	"Meat": {"color": Color(0.64, 0.17, 0.14), "icon": "dried_meat", "line": "For long walks", "plant": "fern",
		"tip": "Dried meat never spoils. Take some water along: it makes you thirsty."},
	"Mending": {"color": Color(0.74, 0.54, 0.16), "icon": "bench", "line": "As good as new", "plant": "fern",
		"tip": "Mending costs half of what making it did. Do it before the bar runs out!"},
	"Iron tools": {"color": Color(0.40, 0.44, 0.50), "icon": "iron_pickaxe", "line": "Twice as strong as stone", "plant": "fern",
		"tip": "Iron ore hides far out in the wild, where wolves keep watch. Melt it in a furnace."},
}

var tabs := {}  # chapter -> its bookmark
var cards: Array[Dictionary] = []  # {"button", "recipe", "info", "all", "book", "spread"}
var chapter := ""  # the open one
var spread := 0  # the open pair of pages
var hint := "":  # how to close it
	set(text):
		hint = text
		_foot.queue_redraw()
var chests_near := false:
	set(on):
		if on != chests_near:
			chests_near = on
			_foot.queue_redraw()

var _inventory: Inventory
var _spreads: Array[Dictionary] = []  # {"chapter", "left", "right"}, the pages being CanvasGroups
var _first := {}  # chapter -> its first spread
var _under := Control.new()  # the pages
var _foot := Control.new()  # page numbers and the hint
var _back: Button
var _next: Button
var _going: Tween
var _bold := FontVariation.new()
var _about := {}  # stations: "title", "words", "picture", "verb", "pot" (a line over what's on it, or ""), "fire", "none"
var _status: Array[Control] = []  # stations: what changes on their left pages
var _pot: Cooker
var _note := ""
var _fuel := 0.0
var _fuel_words := ""
var _fuel_buttons: Array[Button] = []
var _paper: Texture2D = load("res://icons/book/book.png")


## `chapters` is chapter name -> its recipes; `info` has the chapters that are only for reading, and where those things are made.
func set_up(title: String, words: String, picture: String, chapters: Dictionary, inventory: Inventory, info := {}, about := {}) -> void:
	_about = about
	_inventory = inventory
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.55
	custom_minimum_size = COVER + Vector2(0, TAB_UP + RAISED)
	size = custom_minimum_size
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var names: Array = chapters.keys() if not about.is_empty() else ["Contents"] + chapters.keys()
	var gap := minf((COVER.x - 150.0 - TAB.x) / maxi(names.size() - 1, 1), TAB.x + 14.0)
	for i in names.size():
		_tab(names[i], 75.0 + i * gap)

	var cover := TextureRect.new()
	cover.texture = _paper
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.size = COVER
	cover.position.y = TAB_UP + RAISED
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.gui_input.connect(_wheel)
	add_child(cover)
	_under.position = cover.position + PAGES_AT
	_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_under)

	if not about.is_empty():
		_station_pages(chapters)
	else:
		_contents(title, words, picture, chapters.keys(), info)
		for name_: String in chapters:
			_first[name_] = _spreads.size()
			var list: Array = chapters[name_]
			for from in range(0, list.size(), ON_PAGE * 2):
				_chapter(name_, list.slice(from, from + ON_PAGE * 2), from == 0, info.has(name_))

	_foot.position = _under.position
	_foot.size = Vector2(PAGE.x * 2.0, PAGE.y)
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.draw.connect(_draw_foot)
	add_child(_foot)
	_back = _arrow(-1)
	_next = _arrow(1)
	for each in _spreads:
		each["left"].visible = false
		each["right"].visible = false
	_show(0)
	visibility_changed.connect(_opened)


## Writes the pages again, for the repair bench: what needs mending changes.
func rewrite(chapters: Dictionary) -> void:
	if _going:
		_going.kill()
		_going = null
	for each in _spreads:
		for page: Node in [each["left"], each["right"]]:
			_under.remove_child(page)
			page.queue_free()
	_spreads.clear()
	_status.clear()
	_fuel_buttons.clear()
	cards.clear()
	_station_pages(chapters)
	_show(mini(spread, _spreads.size() - 1))


func _station_pages(chapters: Dictionary) -> void:
	for name_: String in chapters:
		_first[name_] = _spreads.size()
		var list: Array = chapters[name_]
		for from in range(0, maxi(list.size(), 1), ON_PAGE):
			_station_spread(name_, list.slice(from, from + ON_PAGE), from == 0)


## The station on the left, and up to three cards on the right.
func _station_spread(name_: String, list: Array, first: bool) -> void:
	var here := _spreads.size()
	var both := _spread(name_)
	var about: Dictionary = CHAPTERS[name_]
	var left := both[0]
	var x := _margin(left)
	var busy: bool = _about["pot"] != ""
	var drawing: Texture2D = load("res://icons/book/ink_%s.png" % _about["picture"])
	var big := 196.0 if _about["fire"] else 250.0 if busy else 330.0
	_drawing(left, Rect2(Vector2.ZERO, PAGE), func(on: Control) -> void:
		_fit(on, _about["title"], Vector2(x, 54), CARD.x, 38, INK)
		_scribble(on, Vector2(x + 80, 70), Vector2(x + CARD.x - 80, 70), Color(INK, 0.7), 2.0)
		on.draw_texture_rect(drawing, Rect2(x + (CARD.x - big) / 2.0, 76, big, big), false))
	_write(left, _about["words"], Rect2(x + 26, 78 + big, CARD.x - 52, 62))
	if _about["fire"]:
		_fire_strip(left, Vector2(x, 342))
	if busy:
		_pot_strip(left, Vector2(x, 436))

	var right := both[1]
	_drawing(right, Rect2(_margin(right), 16, CARD.x, 48), func(on: Control) -> void:
		_brush(on, Rect2(Vector2.ZERO, on.size), about["color"])
		var name_width := _bold.get_string_size(name_ + ("" if first else ", continued"), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		_fit(on, name_ if first else name_ + ", continued", Vector2(20, 34), 420, 28, Look.CREAM, true, HORIZONTAL_ALIGNMENT_LEFT)
		_fit(on, about["line"], Vector2(name_width + 40, 32), CARD.x - name_width - 60, 17, Color(Look.CREAM, 0.9), true, HORIZONTAL_ALIGNMENT_RIGHT))
	for i in list.size():
		_card(right, _place(right, i), list[i], false, here)
	if list.size() < ON_PAGE:
		_tip(right, _about["none"] if list.is_empty() else about["tip"], about["plant"], list.size())


## How the fire under it is doing, and a button for more wood.
func _fire_strip(sheet: Control, at: Vector2) -> void:
	_status.append(_drawing(sheet, Rect2(at, Vector2(CARD.x, 88)), func(on: Control) -> void:
		_fit(on, "The fire:  " + _fuel_words, Vector2(4, 22), 300, 18, MISSING if _fuel <= 0.0 else INK, false, HORIZONTAL_ALIGNMENT_LEFT)
		var bar := Rect2(4, 34, 214, 24)
		on.draw_rect(bar, Color(0.99, 0.96, 0.86, 0.95))
		on.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(_fuel / 100.0, 0.0, 1.0), bar.size.y)), Color(0.88, 0.48, 0.14))
		_frame(on, bar, Color(INK, 0.8))))
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.position = at + Vector2(236, 22)
	button.size = Vector2(CARD.x - 236, 48)
	button.add_theme_font_size_override("font_size", 18)
	button.clip_text = true
	_stamp(button)
	button.pressed.connect(func() -> void: fuel_pressed.emit())
	button.gui_input.connect(_wheel)
	sheet.add_child(button)
	_fuel_buttons.append(button)


## Ten places for what is being made and what is ready, and a line under them.
func _pot_strip(sheet: Control, at: Vector2) -> void:
	_status.append(_drawing(sheet, Rect2(at, Vector2(CARD.x, 104)), func(on: Control) -> void:
		var all: Array[String] = []
		if _pot:
			for id: String in _pot.ready:
				for i in int(_pot.ready[id]):
					all.append(id)
		var done := all.size()
		if _pot:
			all.append_array(_pot.waiting)
		_fit(on, _about["pot"] + ":  walk away if you like, it waits for you", Vector2(0, 14), CARD.x, 16, FAINT)
		for i in Cooker.MOST:
			var box := Rect2(i * 47.3 + 1.0, 22, 44, 44)
			on.draw_rect(box, Color(0.99, 0.96, 0.86, 0.95))
			if i < done:
				on.draw_rect(box, Color(0.58, 0.74, 0.36, 0.85))
			elif i < all.size():
				var high := box.size.y * _pot.part(i - done)
				on.draw_rect(Rect2(box.position + Vector2(0, box.size.y - high), Vector2(box.size.x, high)), Color(0.93, 0.62, 0.26, 0.85))
			on.draw_rect(box, Color(INK, 0.55), false, 1.6)
			if i < all.size():
				Items.draw_icon(on, all[i], box.get_center(), 36)
		_fit(on, _note, Vector2(0, 88), CARD.x, 17, INK)))


## Looks like the green Make stamp.
func _stamp(button: Button) -> void:
	for state: Array in [["normal", Look.MOSS], ["hover", Look.MOSS_HOVER], ["pressed", Look.MOSS.darkened(0.2)], ["hover_pressed", Look.MOSS.darkened(0.2)]]:
		button.add_theme_stylebox_override(state[0], Look.box(state[1], Color(0.20, 0.30, 0.10), 2, 9))
	button.add_theme_stylebox_override("disabled", Look.box(Color(0.80, 0.72, 0.56, 0.6), Color(INK, 0.3), 2, 9))
	button.add_theme_font_override("font", _bold)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Look.CREAM)
	button.add_theme_color_override("font_disabled_color", FAINT)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func show_pot(pot: Cooker, note := "") -> void:
	_pot = pot
	_note = note
	_redraw_status()


func show_fuel(value: float, words: String, more: String, none: bool) -> void:
	_fuel = value
	_fuel_words = words
	for button in _fuel_buttons:
		button.text = more
		button.disabled = none
	_redraw_status()


## The button for more wood on the open page.
func fuel_button() -> Button:
	return _fuel_buttons[spread]


func _redraw_status() -> void:
	for each in _status:
		if each.is_visible_in_tree():
			each.queue_redraw()


## Opens at a chapter, turning the pages if the book is being read.
func turn_to(name_: String) -> void:
	go(_first[name_])


func go(to: int) -> void:
	to = clampi(to, 0, _spreads.size() - 1)
	if to == spread:
		return
	if not is_visible_in_tree():
		_show(to)
		return
	_settle()
	var forward := to > spread
	var from: Dictionary = _spreads[spread]
	var into: Dictionary = _spreads[to]
	# The page that lifts, the one that comes down on the other side, and the ones lying still.
	var lifts: CanvasGroup = from["right" if forward else "left"]
	var lands: CanvasGroup = into["left" if forward else "right"]
	for page: CanvasGroup in [from["left"], from["right"]]:
		page.get_child(0).mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED  # the new pages can be used at once
	for page: CanvasGroup in [into["left"], into["right"]]:
		page.visible = true
		page.get_child(0).mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_under.move_child(lands, -1)
	_under.move_child(lifts, -1)
	_bend(lands, 1.0)
	_bend(lifts, 0.0)
	_mark(to)
	turned.emit()
	_going = create_tween()
	_going.tween_method(func(t: float) -> void:
		_bend(lifts, t * 2.0)
		lifts.visible = t < 0.5
		_bend(lands, 2.0 - t * 2.0)
		, 0.0, 1.0, TURN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_going.tween_callback(_settle)


## Bends a page: 0 lies flat, 1 stands up.
func _bend(page: CanvasGroup, lift: float) -> void:
	if page.material == null:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/page_turn.gdshader")
		m.set_shader_parameter("page", PAGE)
		m.set_shader_parameter("side", 1.0 if page.position.x > 0.0 else -1.0)
		m.set_shader_parameter("fold", 0.0 if page.position.x > 0.0 else PAGE.x)
		page.material = m
	page.material.set_shader_parameter("lift", clampf(lift, 0.0, 1.0))


## Lays every page flat where it belongs.
func _settle() -> void:
	if _going:
		_going.kill()
		_going = null
	_show(spread)


func _show(to: int) -> void:
	for i in _spreads.size():
		for page: CanvasGroup in [_spreads[i]["left"], _spreads[i]["right"]]:
			page.visible = i == to
			page.material = null
			page.get_child(0).mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_mark(to)


func _mark(to: int) -> void:
	spread = to
	chapter = _spreads[to]["chapter"]
	_back.visible = to > 0
	_next.visible = to < _spreads.size() - 1
	_foot.queue_redraw()
	for name_: String in tabs:
		var tab: Button = tabs[name_]
		tab.position.y = 0.0 if name_ == chapter else RAISED
		tab.queue_redraw()


func _opened() -> void:
	if not is_visible_in_tree():
		_settle()
		return
	scale = Vector2.ONE * 0.94
	modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate:a", 1.0, 0.10)


func _wheel(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _going == null:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			go(spread + 1)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			go(spread - 1)
			accept_event()


## Redraws what can be made now.
func refresh() -> void:
	chests_near = not _inventory._chests().is_empty()
	for each in _spreads:
		if each["chapter"] == "Contents":
			for row in each["right"].get_child(0).get_children():
				row.queue_redraw()


# ---- the parts

func _bare(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.mouse_entered.connect(button.queue_redraw)
	button.mouse_exited.connect(button.queue_redraw)
	button.gui_input.connect(_wheel)


func _tab(name_: String, x: float) -> void:
	var button := Button.new()
	_bare(button)
	button.position = Vector2(x, RAISED)
	button.size = Vector2(TAB.x, TAB_UP)
	var cloth: Texture2D = load("res://icons/book/tab.png")
	var dye: Color = CHAPTERS[name_]["color"]
	button.draw.connect(func() -> void:
		var on := name_ == chapter
		var shade := dye.lightened(0.16) if on or button.is_hovered() else dye.darkened(0.10)
		button.draw_texture_rect(cloth, Rect2(Vector2.ZERO, TAB), false, Color(shade * 1.25, 1.0))
		var icon: String = CHAPTERS[name_]["icon"]
		if icon != "":
			Items.draw_icon(button, icon, Vector2(TAB.x / 2.0, 27), 34)
		else:
			for i in 3:  # the lines of a list
				var y := 17.0 + i * 9.0
				button.draw_circle(Vector2(TAB.x / 2.0 - 15, y), 2.6, Look.CREAM, true, -1.0, true)
				button.draw_line(Vector2(TAB.x / 2.0 - 8, y), Vector2(TAB.x / 2.0 + 16, y), Look.CREAM, 3.0, true)
		_fit(button, name_, Vector2(8, 61), TAB.x - 16.0, 16, Look.CREAM, true))
	button.pressed.connect(turn_to.bind(name_))
	add_child(button)
	tabs[name_] = button


## Writes a line in the middle of `wide`, smaller if it has to be. `edge` gives it a dark outline.
func _fit(on: CanvasItem, text: String, at: Vector2, wide: float, size_: int, color: Color, edge := false, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	while size_ > 9 and _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > wide:
		size_ -= 1
	if edge:
		on.draw_string_outline(_bold, at, text, align, wide, size_, 5, Color(Look.INK, 0.8))
	on.draw_string(_bold, at, text, align, wide, size_, color)


## An empty page with its own piece of the paper, so that it can turn.
func _page(right: bool) -> Control:
	var group := CanvasGroup.new()
	group.position.x = PAGE.x if right else 0.0
	group.fit_margin = 40.0
	group.clear_margin = 40.0
	_under.add_child(group)
	var sheet := TextureRect.new()
	var part := AtlasTexture.new()
	var zoom := _paper.get_size().x / COVER.x
	part.atlas = _paper
	part.region = Rect2((PAGES_AT + group.position) * zoom, PAGE * zoom)
	sheet.texture = part
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.size = PAGE
	sheet.mouse_filter = Control.MOUSE_FILTER_PASS
	sheet.gui_input.connect(_wheel)
	group.add_child(sheet)
	return sheet


func _spread(name_: String) -> Array[Control]:
	var left := _page(false)
	var right := _page(true)
	_spreads.append({"chapter": name_, "left": left.get_parent(), "right": right.get_parent()})
	return [left, right]


## Left edge of what is written on a page: further from the fold than from the outside.
func _margin(sheet: Control) -> float:
	return 24.0 if sheet.get_parent().position.x == 0.0 else PAGE.x - CARD.x - 24.0


func _chapter(name_: String, list: Array, first: bool, info: bool) -> void:
	var here := _spreads.size()
	var both := _spread(name_)
	var about: Dictionary = CHAPTERS[name_]
	_drawing(both[0], Rect2(_margin(both[0]), 16, CARD.x, 48), func(on: Control) -> void:
		_brush(on, Rect2(Vector2.ZERO, on.size), about["color"])
		_fit(on, name_ if first else name_ + ", continued", Vector2(20, 34), 420, 28, Look.CREAM, true, HORIZONTAL_ALIGNMENT_LEFT))
	_drawing(both[1], Rect2(_margin(both[1]), 16, CARD.x, 48), func(on: Control) -> void:
		_fit(on, about["line"], Vector2(0, 32), CARD.x, 20, FAINT)
		_scribble(on, Vector2(60, 45), Vector2(CARD.x - 60, 45), Color(INK, 0.35)))
	for i in list.size():
		var sheet := both[i / ON_PAGE]
		_card(sheet, _place(sheet, i % ON_PAGE), list[i], info, here)
	# What's left of the pages gets a pressed plant and a tip.
	var on_left := mini(list.size(), ON_PAGE)
	var on_right := maxi(list.size() - ON_PAGE, 0)
	if on_left < ON_PAGE:
		_plant(both[0], {"leaf": "fern", "fern": "leaf", "daisy": "fern"}[about["plant"]], on_left)
	if on_right < ON_PAGE:
		_tip(both[1], about["tip"], about["plant"], on_right)


func _place(sheet: Control, i: int) -> Vector2:
	return Vector2(_margin(sheet), 70.0 + i * (CARD.y + 7.0))


func _drawing(parent: Node, where: Rect2, paint: Callable) -> Control:
	var c := Control.new()
	c.position = where.position
	c.size = where.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.draw.connect(paint.bind(c))
	parent.add_child(c)
	return c


## Fills the page from card place `from` down with a pressed plant held by two strips of paper.
func _plant(sheet: Control, plant: String, from: int) -> void:
	var top := _place(sheet, from)
	var room := Vector2(CARD.x, _place(sheet, ON_PAGE).y - top.y - 7.0)
	var picture: Texture2D = load("res://icons/book/%s.png" % plant)
	_drawing(sheet, Rect2(top, room), func(on: Control) -> void:
		var tall := minf(room.y - 6.0, 330.0)
		var s := Vector2(tall * picture.get_width() / picture.get_height(), tall)
		if room.y < 200.0:  # lying on its side
			tall = 250.0
			s = Vector2(tall * picture.get_width() / picture.get_height(), tall)
			on.draw_set_transform(room / 2.0, 1.45, Vector2.ONE * 0.62)
		else:
			on.draw_set_transform(room / 2.0, 0.12)
		on.draw_texture_rect(picture, Rect2(-s / 2.0 + Vector2(3, 4), s), false, Color(0.16, 0.08, 0.02, 0.30))
		on.draw_texture_rect(picture, Rect2(-s / 2.0, s), false, Color(1, 0.96, 0.88, 0.94))
		on.draw_set_transform(room / 2.0 + Vector2(0, s.y * 0.30 if room.y >= 200.0 else 0.0), -0.16)
		var tape := Rect2(-36, -9, 72, 18)
		on.draw_rect(tape, Color(0.97, 0.91, 0.74, 0.86))
		on.draw_rect(tape, Color(INK, 0.18), false, 1.0)
		on.draw_set_transform(Vector2.ZERO))


func _tip(sheet: Control, words: String, plant: String, from: int) -> void:
	var free := ON_PAGE - from
	var top := _place(sheet, from)
	if free > 1:
		_plant(sheet, plant, from + 1)
	var note := _drawing(sheet, Rect2(top + Vector2(18, 10), CARD - Vector2(36, 20)), func(on: Control) -> void:
		on.draw_set_transform(Vector2.ZERO, -0.008)
		on.draw_rect(Rect2(Vector2(3, 4), on.size), Color(0.16, 0.08, 0.02, 0.22))
		on.draw_rect(Rect2(Vector2.ZERO, on.size), Color(0.99, 0.95, 0.82))
		for i in 4:
			on.draw_line(Vector2(14, 32 + i * 27), Vector2(on.size.x - 14, 32 + i * 27), Color(0.35, 0.50, 0.62, 0.22), 1.0)
		on.draw_set_transform(Vector2(on.size.x / 2.0, 0), 0.03)
		on.draw_rect(Rect2(-40, -10, 80, 20), Color(0.86, 0.76, 0.52, 0.85))
		on.draw_set_transform(Vector2.ZERO))
	_write(note, words, Rect2(Vector2(20, 12), note.size - Vector2(40, 16)))


## A few lines of writing, wrapped to fit.
func _write(parent: Node, words: String, where: Rect2) -> void:
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 20)
	text.add_theme_color_override("font_color", INK)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.custom_minimum_size.x = where.size.x
	text.position = where.position
	text.size = where.size
	text.text = words
	parent.add_child(text)


## A brush stroke of colour, a little ragged at its ends.
func _brush(on: CanvasItem, box: Rect2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 25:
		points.append(box.position + Vector2(box.size.x * i / 24.0, 3.0 + sin(i * 1.9) * 1.3))
	for i in range(1, 6):
		points.append(box.position + Vector2(box.size.x - (9.0 if i % 2 else 0.0) - i, box.size.y * i / 6.0))
	for i in 25:
		points.append(box.position + Vector2(box.size.x * (24 - i) / 24.0, box.size.y - 3.0 + sin(i * 2.3) * 1.5))
	for i in range(1, 6):
		points.append(box.position + Vector2(8.0 if i % 2 else 0.0, box.size.y * (6 - i) / 6.0))
	on.draw_colored_polygon(points, Color(color, 0.90))
	for i in 4:
		var y := box.position.y + box.size.y * (0.22 + 0.19 * i)
		on.draw_line(Vector2(box.position.x + 14 + i * 9, y), Vector2(box.end.x - 20 - (i * 37) % 60, y + 1), Color(1, 1, 1, 0.07), 3.0, true)


## A line drawn by hand, twice over.
func _scribble(on: CanvasItem, a: Vector2, b: Vector2, color: Color, width := 1.6) -> void:
	var across := (b - a).orthogonal().normalized()
	for k in 2:
		var points := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			points.append(a.lerp(b, t) + across * (sin(t * 9.0 + k * 2.4 + a.x * 0.13 + a.y * 0.07) * 1.1 + (k - 0.5) * 1.2))
		on.draw_polyline(points, color, width, true)


func _frame(on: CanvasItem, box: Rect2, color: Color, width := 1.6) -> void:
	var c: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		var way := (c[(i + 1) % 4] - c[i]).normalized() * 3.0
		_scribble(on, c[i] - way, c[(i + 1) % 4] + way, color, width)


## One recipe: what it takes on slips of paper, and an ink drawing of what it makes.
func _card(sheet: Control, at: Vector2, recipe: Dictionary, info: bool, here: int) -> void:
	var button := Button.new()
	_bare(button)
	button.position = at
	button.size = CARD
	var id: String = recipe["makes"]
	var drawing: Texture2D = load("res://icons/book/ink_%s.png" % id)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if info:
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	button.draw.connect(func() -> void:
		var ready_ := _inventory.can_make(recipe)
		var can := ready_ and not info
		var box := Rect2(Vector2(3, 3), CARD - Vector2(6, 6))
		var held := can and button.is_pressed()
		if can:
			button.draw_rect(box, Color(1.0, 0.86, 0.45, 0.42) if button.is_hovered() else Color(1.0, 0.97, 0.86, 0.50))
		_frame(button, box, Color(INK, 0.85 if can else 0.30), 2.0 if can else 1.4)
		var station := not _about.is_empty()
		var title := Items.title(id) + ("  x%d" % recipe["count"] if recipe.has("count") else "")
		_fit(button, title, Vector2(16, 31), 188 if recipe.has("left") else 300, 23, INK if ready_ else FAINT, false, HORIZONTAL_ALIGNMENT_LEFT)
		var middle := Vector2(CARD.x - 76, 74) if not station else Vector2(CARD.x - 72, 54)
		var big := (134.0 if not station else 100.0) * (0.95 if held else 1.0)
		button.draw_texture_rect(drawing, Rect2(middle - Vector2.ONE * big / 2.0, Vector2.ONE * big), false, Color(1, 1, 1, 1.0 if ready_ else 0.50))
		var x := 14.0
		for need: String in recipe["needs"]:
			_slip(button, Rect2(x, 42, 98, 94), recipe, need)
			x += 105.0
		if recipe.has("left"):  # how worn it is
			ItemSlot.draw_wear(button, Rect2(212, 18, 108, 11), recipe["left"])
		if can or station:
			var stamp := Rect2(CARD.x - 82, CARD.y - 37, 70, 27)
			if station:
				stamp = Rect2(CARD.x - 74, CARD.y - 48, 64, 38) if not recipe.has("slot") else Rect2(CARD.x - 138, CARD.y - 48, 128, 38)
			if not can:
				button.draw_style_box(Look.box(Color(0.80, 0.72, 0.56, 0.6), Color(INK, 0.3), 2, 9), stamp)
				_fit(button, _about["verb"], stamp.position + Vector2(0, 26), stamp.size.x, 17, FAINT)
				return
			button.draw_style_box(Look.box(Look.MOSS_HOVER if button.is_hovered() else Look.MOSS, Color(0.20, 0.30, 0.10), 2, 9), stamp)
			_fit(button, _about.get("verb", "Make"), stamp.position + Vector2(0, 26 if station else 20), stamp.size.x, 17, Look.CREAM, true))
	button.pressed.connect(func() -> void:
		picked.emit(recipe)
		wanted.emit(recipe, false))
	sheet.add_child(button)
	var all: Button = null
	if not _about.is_empty() and not recipe.has("slot"):  # as many as there's room for
		all = Button.new()
		all.text = "All"
		all.focus_mode = Control.FOCUS_NONE
		all.position = Vector2(CARD.x - 144, CARD.y - 48)
		all.size = Vector2(64, 38)
		all.add_theme_font_size_override("font_size", 17)
		_stamp(all)
		all.pressed.connect(func() -> void: wanted.emit(recipe, true))
		all.gui_input.connect(_wheel)
		button.add_child(all)
	cards.append({"button": button, "recipe": recipe, "info": info, "all": all, "book": self, "spread": here})


## A slip of paper with one thing a recipe takes: its picture, its name, and how many you have of how many.
func _slip(on: CanvasItem, box: Rect2, recipe: Dictionary, id: String) -> void:
	var need: int = recipe["needs"][id]
	var have := _inventory.in_reach_for(recipe, id)
	var other: String = recipe.get("or", {}).get(id, "")
	on.draw_rect(Rect2(box.position + Vector2(2, 3), box.size), Color(0.16, 0.08, 0.02, 0.20))
	on.draw_rect(box, Color(0.99, 0.96, 0.86, 0.95))
	on.draw_rect(box, Color(INK, 0.28), false, 1.0)
	var c := box.position + Vector2(box.size.x / 2.0, 27)
	if other == "":
		Items.draw_icon(on, id, c, 42)
	else:
		Items.draw_icon(on, id, c - Vector2(20, 0), 34)
		Items.draw_icon(on, other, c + Vector2(20, 0), 34)
	var words := Items.title(id) + (" or " + Items.title(other).to_lower() if other != "" else "")
	_fit(on, words, box.position + Vector2(3, 64), box.size.x - 6.0, 14, INK)
	_fit(on, "%d / %d" % [have, need], box.position + Vector2(3, 86), box.size.x - 6.0, 19, ENOUGH if have >= need else MISSING)


## The first pages: a title, and every chapter with how much of it can be made now.
func _contents(title: String, words: String, picture: String, names: Array, info: Dictionary) -> void:
	_first["Contents"] = 0
	var both := _spread("Contents")
	var drawing: Texture2D = load("res://icons/book/ink_%s.png" % picture)
	var fern: Texture2D = load("res://icons/book/fern.png")
	_drawing(both[0], Rect2(Vector2.ZERO, PAGE), func(on: Control) -> void:
		_fit(on, title, Vector2(30, 92), PAGE.x - 60.0, 46, INK)
		_scribble(on, Vector2(120, 112), Vector2(PAGE.x - 120, 112), Color(INK, 0.7), 2.0)
		on.draw_set_transform(Vector2(98, 352), -0.42)
		on.draw_texture_rect(fern, Rect2(-98, -124, 200, 262), false, Color(0.16, 0.08, 0.02, 0.28))
		on.draw_texture_rect(fern, Rect2(-101, -128, 200, 262), false, Color(1, 0.96, 0.88))
		on.draw_set_transform(Vector2.ZERO)
		on.draw_texture_rect(drawing, Rect2(PAGE.x / 2.0 - 135, 140, 290, 290), false))
	_write(both[0], words, Rect2(100, 446, PAGE.x - 200.0, 84))

	var x := _margin(both[1])
	var high := minf(66.0, 460.0 / names.size())
	_drawing(both[1], Rect2(x, 16, CARD.x, 48), func(on: Control) -> void:
		_fit(on, "What would you like to make?", Vector2(0, 34), CARD.x, 25, INK))
	for i in names.size():
		var name_: String = names[i]
		var row := Button.new()
		_bare(row)
		row.position = Vector2(x, 72.0 + i * high)
		row.size = Vector2(CARD.x, high - 6.0)
		row.pressed.connect(turn_to.bind(name_))
		row.draw.connect(func() -> void:
			var mid := row.size.y / 2.0
			if row.is_hovered():
				row.draw_rect(Rect2(Vector2.ZERO, row.size), Color(1.0, 0.86, 0.45, 0.40))
			row.draw_circle(Vector2(31, mid), 26, Color(CHAPTERS[name_]["color"], 0.88), true, -1.0, true)
			row.draw_arc(Vector2(31.5, mid + 0.5), 27, 0.4, TAU + 0.1, 40, Color(INK, 0.7), 1.6, true)
			Items.draw_icon(row, CHAPTERS[name_]["icon"], Vector2(31, mid), 36)
			_fit(row, name_, Vector2(72, mid + 9), 220, 25, INK, false, HORIZONTAL_ALIGNMENT_LEFT)
			var many := 0
			for card in cards:
				if _spreads[card["spread"]]["chapter"] == name_ and not card["info"] and _inventory.can_make(card["recipe"]):
					many += 1
			var from := 80.0 + _bold.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
			var to := CARD.x - 122.0
			while from < to:
				row.draw_circle(Vector2(from, mid + 7), 1.5, Color(INK, 0.45), true, -1.0, true)
				from += 9.0
			var say: String = info[name_] if info.has(name_) else "%d ready" % many if many > 0 else "nothing yet"
			_fit(row, say, Vector2(CARD.x - 116, mid + 8), 108, 19, ENOUGH if many > 0 else FAINT, false, HORIZONTAL_ALIGNMENT_RIGHT))
		both[1].add_child(row)


func _arrow(way: int) -> Button:
	var button := Button.new()
	_bare(button)
	button.size = Vector2(96, 48)
	button.position = _under.position + Vector2(20.0 if way < 0 else PAGE.x * 2.0 - 116.0, PAGE.y - 51.0)
	button.draw.connect(func() -> void:
		var c := button.size / 2.0
		var color := MISSING if button.is_hovered() else INK
		_scribble(button, c - Vector2(30, 0), c + Vector2(30, 0), color, 2.6)
		for side: float in [-1.0, 1.0]:
			_scribble(button, c + Vector2(way * 31, 0), c + Vector2(way * 15, side * 12), color, 2.6))
	button.pressed.connect(func() -> void: go(spread + way))
	add_child(button)
	return button


func _draw_foot() -> void:
	var y := PAGE.y - 20.0
	_fit(_foot, str(spread * 2 + 1), Vector2(PAGE.x - 74, y), 40, 17, FAINT)
	_fit(_foot, str(spread * 2 + 2), Vector2(PAGE.x + 34, y), 40, 17, FAINT)
	if chests_near:
		_fit(_foot, "Things in nearby chests count too.", Vector2(124, y), PAGE.x - 204, 16, FAINT)
	_fit(_foot, hint, Vector2(PAGE.x + 84, y), PAGE.x - 204, 16, FAINT)
