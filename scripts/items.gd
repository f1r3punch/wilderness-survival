class_name Items
## Every item in the game, the recipes, and the little drawn icons.

const INFO := {
	"stick": {"name": "Stick"},
	"stone": {"name": "Stone"},
	"wood": {"name": "Wood"},
	"berries": {"name": "Berries", "food": 6},
	"fish": {"name": "Raw fish", "food": 8},
	"cooked_fish": {"name": "Cooked fish", "food": 45},
	"roast_berries": {"name": "Roasted berries", "food": 40},
	"meat": {"name": "Raw meat", "food": 8},
	"cooked_meat": {"name": "Cooked meat", "food": 60},
	"tent": {"name": "Tent", "structure": true},
	"axe": {"name": "Axe", "tool": true},
	"pickaxe": {"name": "Pickaxe", "tool": true},
	"spear": {"name": "Spear", "tool": true},
	"rod": {"name": "Fishing pole", "tool": true},
	"bow": {"name": "Bow", "tool": true},
	"arrow": {"name": "Arrow"},
}

const CATEGORIES: Array[String] = ["Tools", "Weapons", "Structures", "Food"]

const CRAFT: Array[Dictionary] = [
	{"makes": "axe", "category": "Tools", "needs": {"stick": 3, "stone": 2}},
	{"makes": "pickaxe", "category": "Tools", "needs": {"stick": 3, "stone": 3}},
	{"makes": "spear", "category": "Weapons", "needs": {"stick": 4, "stone": 1}},
	{"makes": "rod", "category": "Tools", "needs": {"stick": 4, "wood": 1}},
	{"makes": "tent", "category": "Structures", "needs": {"stick": 6, "wood": 8}},
	{"makes": "bow", "category": "Weapons", "needs": {"stick": 5, "wood": 1}},
	{"makes": "arrow", "category": "Weapons", "needs": {"stick": 2, "stone": 1}, "count": 4},
]

const COOK: Array[Dictionary] = [
	{"makes": "cooked_fish", "category": "Food", "needs": {"fish": 1}},
	{"makes": "roast_berries", "category": "Food", "needs": {"berries": 5}},
	{"makes": "cooked_meat", "category": "Food", "needs": {"meat": 1}},
]


static func title(id: String) -> String:
	return INFO[id]["name"]


## "an axe", "a spear"
static func a_title(id: String) -> String:
	var word := title(id).to_lower()
	return ("an " if word[0] in "aeiou" else "a ") + word


## "a bow", "4 arrows"
static func made_title(recipe: Dictionary) -> String:
	var many: int = recipe.get("count", 1)
	return a_title(recipe["makes"]) if many == 1 else "%d %ss" % [many, title(recipe["makes"]).to_lower()]


static func is_tool_item(id: String) -> bool:
	return INFO.has(id) and INFO[id].has("tool")


static func is_structure(id: String) -> bool:
	return INFO.has(id) and INFO[id].has("structure")


static func food(id: String) -> int:
	return INFO[id].get("food", 0) if INFO.has(id) else 0


## Draws an item's icon centred on `c`, fitting a square `s` pixels wide.
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, s: float) -> void:
	var u := s / 40.0
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * u
	var wood := Color(0.66, 0.43, 0.22)
	var dark := Color(0.38, 0.23, 0.12)
	var metal := Color(0.76, 0.80, 0.86)
	match id:
		"stick":
			ci.draw_line(p.call(-14, 13), p.call(13, -13), wood, 5 * u, true)
			ci.draw_line(p.call(-2, 1), p.call(-4, -10), wood, 3.5 * u, true)
			ci.draw_line(p.call(5, -5), p.call(14, -2), wood, 3.5 * u, true)
		"stone":
			ci.draw_colored_polygon(PackedVector2Array([p.call(-15, 6), p.call(-9, -8), p.call(3, -13),
					p.call(14, -4), p.call(14, 9), p.call(-4, 13)]), Color(0.62, 0.62, 0.67))
			ci.draw_colored_polygon(PackedVector2Array([p.call(-9, -8), p.call(3, -13), p.call(6, -3),
					p.call(-4, 0)]), Color(0.80, 0.80, 0.85))
		"wood":
			for row: Vector2 in [Vector2(0, 8), Vector2(-3, -6)]:
				ci.draw_line(p.call(row.x - 11, row.y), p.call(row.x + 11, row.y), dark, 12 * u, true)
				ci.draw_circle(p.call(row.x + 11, row.y), 6 * u, Color(0.87, 0.66, 0.40), true, -1.0, true)
				ci.draw_circle(p.call(row.x + 11, row.y), 3 * u, wood, false, 1.4 * u, true)
		"berries", "roast_berries":
			var col := Color(0.90, 0.12, 0.22) if id == "berries" else Color(0.72, 0.32, 0.10)
			if id == "roast_berries":
				ci.draw_line(p.call(-16, 16), p.call(16, -16), wood, 3 * u, true)
			for v: Vector2 in [Vector2(-7, 4), Vector2(8, 5), Vector2(0, -8)]:
				ci.draw_circle(p.call(v.x, v.y), 8.5 * u, col, true, -1.0, true)
				ci.draw_circle(p.call(v.x - 3, v.y - 3), 2.4 * u, col.lightened(0.6), true, -1.0, true)
		"fish", "cooked_fish":
			var col := Color(0.42, 0.72, 0.86) if id == "fish" else Color(0.86, 0.54, 0.20)
			var body := PackedVector2Array()
			for i in 20:
				var a := i * TAU / 20.0
				body.append(p.call(cos(a) * 13 - 3, sin(a) * 8))
			ci.draw_colored_polygon(body, col)
			ci.draw_colored_polygon(PackedVector2Array([p.call(8, 0), p.call(17, -9), p.call(17, 9)]), col.darkened(0.2))
			ci.draw_circle(p.call(-10, -2), 2.2 * u, Color(0.05, 0.05, 0.1), true, -1.0, true)
			if id == "cooked_fish":
				for x in [-4, 2]:
					ci.draw_line(p.call(x, -6), p.call(x + 3, 6), dark, 2.2 * u, true)
		"meat", "cooked_meat":
			var col := Color(0.86, 0.38, 0.34) if id == "meat" else Color(0.62, 0.33, 0.15)
			var bone := Color(0.98, 0.94, 0.86)
			ci.draw_line(p.call(2, 2), p.call(12, 12), bone, 5 * u, true)
			ci.draw_circle(p.call(14, 10), 3.6 * u, bone, true, -1.0, true)
			ci.draw_circle(p.call(10, 14), 3.6 * u, bone, true, -1.0, true)
			ci.draw_circle(p.call(-4, -4), 12.5 * u, col, true, -1.0, true)
			ci.draw_circle(p.call(3, 3), 7.5 * u, col, true, -1.0, true)
			ci.draw_circle(p.call(-8, -8), 4 * u, col.lightened(0.35), true, -1.0, true)
		"tent":
			var canvas := Color(0.92, 0.80, 0.58)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-17, 13), p.call(0, -13), p.call(17, 13)]), canvas)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-7, 13), p.call(0, -5), p.call(7, 13)]), dark)
			ci.draw_line(p.call(-18, 14), p.call(3, -17), wood, 3 * u, true)
			ci.draw_line(p.call(18, 14), p.call(-3, -17), wood, 3 * u, true)
		"axe":
			ci.draw_line(p.call(-12, 15), p.call(8, -10), wood, 4.5 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([p.call(0, -12), p.call(8, -17), p.call(17, -6),
					p.call(14, 2), p.call(8, -5)]), metal)
		"pickaxe":
			ci.draw_line(p.call(-12, 15), p.call(7, -9), wood, 4.5 * u, true)
			ci.draw_polyline(PackedVector2Array([p.call(-9, -12), p.call(1, -15), p.call(10, -12),
					p.call(14, -4), p.call(15, 6)]), metal, 5 * u, true)
		"spear":
			ci.draw_line(p.call(-15, 15), p.call(8, -8), wood, 3.5 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([p.call(17, -17), p.call(12, -3), p.call(6, -7),
					p.call(3, -12)]), metal)
		"bow":
			var bend := PackedVector2Array()
			for i in 13:
				var a := lerpf(-1.25, 1.25, i / 12.0) - PI / 4
				bend.append(p.call(cos(a) * 19 - 5, sin(a) * 19 + 5))
			ci.draw_line(bend[0], bend[12], Color(0.95, 0.95, 0.9), 1.6 * u, true)
			ci.draw_polyline(bend, wood, 4.5 * u, true)
		"arrow":
			ci.draw_line(p.call(-13, 13), p.call(10, -10), wood, 3 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([p.call(16, -16), p.call(12, -4), p.call(4, -12)]), metal)
			for back: float in [0.0, 5.0]:
				ci.draw_line(p.call(-12 + back, 12 - back), p.call(-17 + back, 11 - back), Color(0.92, 0.30, 0.22), 2.6 * u, true)
				ci.draw_line(p.call(-12 + back, 12 - back), p.call(-11 + back, 17 - back), Color(0.92, 0.30, 0.22), 2.6 * u, true)
		"rod":
			ci.draw_line(p.call(-15, 15), p.call(12, -15), wood, 3.5 * u, true)
			ci.draw_line(p.call(12, -15), p.call(12, 8), Color(0.95, 0.97, 1.0), 1.4 * u, true)
			ci.draw_circle(p.call(12, 10), 3.8 * u, Color(0.95, 0.20, 0.18), true, -1.0, true)
