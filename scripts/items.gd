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
	"meat": {"name": "Raw rabbit", "food": 8, "water": -3},
	"cooked_meat": {"name": "Roast rabbit", "food": 40, "water": 5},
	"venison": {"name": "Raw venison", "food": 10, "water": -3},
	"cooked_venison": {"name": "Venison", "food": 55, "water": 15},
	"steak": {"name": "Raw bear steak", "food": 12, "water": -8},
	"cooked_steak": {"name": "Bear steak", "food": 85, "water": -10},
	"fur": {"name": "Fur"},
	"hide": {"name": "Hide"},
	"tent": {"name": "Tent", "structure": true},
	"bed": {"name": "Bed", "structure": true},
	"chest": {"name": "Storage chest", "structure": true},
	"floor": {"name": "Wooden floor", "structure": true},
	"wall": {"name": "Log wall", "structure": true},
	"window": {"name": "Log window", "structure": true},
	"door": {"name": "Door", "structure": true},
	"roof_slope": {"name": "Sloped roof", "structure": true},
	"roof_corner": {"name": "Corner roof", "structure": true},
	"roof_peak": {"name": "Peaked roof", "structure": true},
	"roof_point": {"name": "Pointed roof", "structure": true},
	"roof_flat": {"name": "Flat roof", "structure": true},
	"axe": {"name": "Axe", "tool": true},
	"pickaxe": {"name": "Pickaxe", "tool": true},
	"spear": {"name": "Spear", "tool": true},
	"rod": {"name": "Fishing pole", "tool": true},
	"bow": {"name": "Bow", "tool": true},
	"arrow": {"name": "Arrow"},
	"hoe": {"name": "Hoe", "tool": true},
	"can": {"name": "Watering can", "tool": true},
	"scarecrow": {"name": "Scarecrow", "structure": true},
	"carrot_seed": {"name": "Carrot seeds", "keep": true},
	"potato_seed": {"name": "Potato seeds", "keep": true},
	"pumpkin_seed": {"name": "Pumpkin seeds", "keep": true},
	"carrot": {"name": "Carrot", "food": 10, "water": 3},
	"potato": {"name": "Potato", "food": 6},
	"pumpkin": {"name": "Pumpkin", "food": 12, "water": 4},
	"baked_potato": {"name": "Baked potato", "food": 35},
	"roast_pumpkin": {"name": "Roast pumpkin", "food": 50, "water": 5},
	"stew": {"name": "Vegetable stew", "food": 70, "water": 20},
	"turkey": {"name": "Raw turkey", "food": 9, "water": -3},
	"cooked_turkey": {"name": "Roast turkey", "food": 60},
	"feather": {"name": "Feather"},
	"coin": {"name": "Coin", "keep": true},
}

## What the trader pays: this many of something for this many coins.
const SELL: Array[Dictionary] = [
	{"id": "stick", "count": 5, "coins": 1}, {"id": "stone", "count": 5, "coins": 1}, {"id": "wood", "count": 3, "coins": 1},
	{"id": "berries", "count": 5, "coins": 1}, {"id": "feather", "count": 2, "coins": 1}, {"id": "fish", "count": 1, "coins": 2},
	{"id": "meat", "count": 1, "coins": 2}, {"id": "turkey", "count": 1, "coins": 3}, {"id": "venison", "count": 1, "coins": 3},
	{"id": "steak", "count": 1, "coins": 5}, {"id": "fur", "count": 1, "coins": 2}, {"id": "hide", "count": 1, "coins": 4},
	{"id": "carrot", "count": 1, "coins": 1}, {"id": "potato", "count": 1, "coins": 2}, {"id": "pumpkin", "count": 1, "coins": 5},
]

## What the trader sells, and for how many coins.
const BUY: Array[Dictionary] = [
	{"id": "carrot_seed", "count": 1, "coins": 1}, {"id": "potato_seed", "count": 1, "coins": 2}, {"id": "pumpkin_seed", "count": 1, "coins": 4},
]

const CATEGORIES: Array[String] = ["Tools", "Weapons", "Structures", "House", "Food"]

const CRAFT: Array[Dictionary] = [
	{"makes": "axe", "category": "Tools", "needs": {"stick": 3, "stone": 2}},
	{"makes": "pickaxe", "category": "Tools", "needs": {"stick": 3, "stone": 3}},
	{"makes": "spear", "category": "Weapons", "needs": {"stick": 4, "stone": 1}},
	{"makes": "rod", "category": "Tools", "needs": {"stick": 4, "wood": 1}},
	{"makes": "tent", "category": "Structures", "needs": {"stick": 6, "wood": 8}},
	{"makes": "bow", "category": "Weapons", "needs": {"stick": 5, "wood": 1}},
	{"makes": "arrow", "category": "Weapons", "needs": {"stick": 2, "stone": 1}, "count": 4},
	{"makes": "bed", "category": "Structures", "needs": {"wood": 4, "hide": 2, "fur": 2}},
	{"makes": "chest", "category": "Structures", "needs": {"wood": 5, "stone": 1}},
	{"makes": "floor", "category": "House", "needs": {"wood": 2}},
	{"makes": "wall", "category": "House", "needs": {"wood": 3}},
	{"makes": "window", "category": "House", "needs": {"wood": 2, "stick": 2}},
	{"makes": "door", "category": "House", "needs": {"wood": 3, "stick": 1}},
	{"makes": "roof_slope", "category": "House", "needs": {"wood": 2, "stick": 1}},
	{"makes": "roof_corner", "category": "House", "needs": {"wood": 2, "stick": 1}},
	{"makes": "roof_peak", "category": "House", "needs": {"wood": 2, "stick": 1}},
	{"makes": "roof_point", "category": "House", "needs": {"wood": 2, "stick": 1}},
	{"makes": "roof_flat", "category": "House", "needs": {"wood": 2}},
	{"makes": "hoe", "category": "Tools", "needs": {"stick": 4, "stone": 2}},
	{"makes": "can", "category": "Tools", "needs": {"wood": 3, "stone": 1}},
	{"makes": "scarecrow", "category": "Structures", "needs": {"stick": 5, "wood": 2}},
]

const COOK: Array[Dictionary] = [
	{"makes": "cooked_fish", "category": "Food", "needs": {"fish": 1}},
	{"makes": "roast_berries", "category": "Food", "needs": {"berries": 5}},
	{"makes": "cooked_meat", "category": "Food", "needs": {"meat": 1}},
	{"makes": "cooked_venison", "category": "Food", "needs": {"venison": 1}},
	{"makes": "cooked_steak", "category": "Food", "needs": {"steak": 1}},
	{"makes": "cooked_turkey", "category": "Food", "needs": {"turkey": 1}},
	{"makes": "baked_potato", "category": "Food", "needs": {"potato": 1}},
	{"makes": "roast_pumpkin", "category": "Food", "needs": {"pumpkin": 1}},
	{"makes": "stew", "category": "Food", "needs": {"carrot": 2, "potato": 1}},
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


## Kept when you collapse, like tools: coins, and the seeds they paid for.
static func is_kept(id: String) -> bool:
	return is_tool_item(id) or is_structure(id) or (INFO.has(id) and INFO[id].has("keep"))


static func food(id: String) -> int:
	return INFO[id].get("food", 0) if INFO.has(id) else 0


## How much a food quenches thirst; some meats make you thirstier instead.
static func water(id: String) -> int:
	return INFO[id].get("water", 0) if INFO.has(id) else 0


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
		"venison", "cooked_venison":
			# A long haunch with a slim bone.
			var col := Color(0.70, 0.16, 0.24) if id == "venison" else Color(0.45, 0.20, 0.10)
			var bone := Color(0.98, 0.94, 0.86)
			ci.draw_line(p.call(4, 4), p.call(15, 14), bone, 3.6 * u, true)
			ci.draw_circle(p.call(16, 13), 3 * u, bone, true, -1.0, true)
			ci.draw_circle(p.call(13, 16), 3 * u, bone, true, -1.0, true)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-17, -8), p.call(-9, -16), p.call(1, -14), p.call(8, -4),
					p.call(8, 6), p.call(2, 8), p.call(-9, 5), p.call(-16, 0)]), col)
			ci.draw_line(p.call(-11, -7), p.call(0, -3), col.lightened(0.35), 2.4 * u, true)
			ci.draw_line(p.call(-7, -12), p.call(3, -7), col.lightened(0.35), 2.0 * u, true)
		"steak", "cooked_steak":
			# A thick T-bone: fat round the edge, red meat with fine marbling, or browned with grill marks.
			var raw := id == "steak"
			var fat := Color(1.0, 0.89, 0.78) if raw else Color(0.83, 0.58, 0.30)
			var red := Color(0.84, 0.17, 0.19) if raw else Color(0.47, 0.23, 0.11)
			var bone := Color(1.0, 0.97, 0.90) if raw else Color(0.95, 0.87, 0.72)
			var put := func(what: String, down: float) -> PackedVector2Array:
				return Transform2D(-0.16, Vector2.ONE * 19.5 * u, 0.0, p.call(0, down)) * Make.steak_shape(what)
			ci.draw_colored_polygon(put.call("fat", 3.6), red.darkened(0.45))  # its thick side
			ci.draw_colored_polygon(put.call("fat", 2.0), fat.darkened(0.22))
			ci.draw_colored_polygon(put.call("fat", -1.0), fat)
			for piece in ["meat", "loin"]:
				ci.draw_colored_polygon(put.call(piece, -1.0), red)
			var at := Transform2D(-0.16, Vector2.ONE * 19.5 * u, 0.0, p.call(0, -1.0))
			var lines: Array = [[-0.66, -0.20, -0.44, -0.34], [-0.62, 0.10, -0.30, -0.04], [-0.42, 0.26, -0.22, 0.20], [-0.32, -0.36, -0.20, -0.22], [0.32, -0.30, 0.54, -0.28], [0.30, 0.04, 0.52, -0.08]] if raw \
					else [[-0.70, 0.06, -0.42, -0.44], [-0.46, 0.30, -0.14, -0.30], [0.20, 0.24, 0.52, -0.38], [0.52, 0.10, 0.70, -0.24]]
			for l: Array in lines:
				ci.draw_line(at * Vector2(l[0], l[1]), at * Vector2(l[2], l[3]), Color(1.0, 0.72, 0.66) if raw else Color(0.22, 0.09, 0.04), (1.3 if raw else 2.6) * u, true)
			ci.draw_colored_polygon(put.call("bone", -1.0), bone)
		"fur":
			# A soft rabbit skin with its ears and white tail.
			var brown := Color(0.60, 0.46, 0.35)
			var cream := Color(0.86, 0.76, 0.63)
			var skin := Make.pelt(true)
			for side in [-1.0, 1.0]:
				for ear: Array in [[4.0, 8.5, brown], [2.0, 6.0, Color(0.96, 0.72, 0.68)]]:
					var oval := PackedVector2Array()
					for i in 16:
						oval.append(Vector2(cos(i * TAU / 16.0) * ear[0], sin(i * TAU / 16.0) * ear[1]).rotated(side * 0.25))
					ci.draw_colored_polygon(Transform2D(0.0, Vector2.ONE * u, 0.0, p.call(side * 5.0, -12)) * oval, ear[2])
			var big := Transform2D(0.0, Vector2(18.0, 14.5) * u, 0.0, p.call(0, 3)) * skin
			ci.draw_colored_polygon(big, brown)
			for i in range(0, big.size(), 2):
				ci.draw_circle(big[i], 2.7 * u, brown, true, -1.0, true)
			var small := Transform2D(0.0, Vector2(13.2, 10.2) * u, 0.0, p.call(0, 3)) * skin
			ci.draw_colored_polygon(small, cream)
			for i in range(0, small.size(), 3):
				ci.draw_circle(small[i], 2.4 * u, cream, true, -1.0, true)
			for tuft: Array in [[-4, -1], [4, -1], [0, 3], [-7, 5], [7, 5], [-4, 9], [4, 9]]:
				ci.draw_arc(p.call(tuft[0], tuft[1] - 2.2), 2.6 * u, 0.5, PI - 0.5, 8, Color(0.70, 0.56, 0.43), 1.3 * u, true)
			ci.draw_circle(p.call(0, 15.5), 3.9 * u, Color(1.0, 0.98, 0.94), true, -1.0, true)
		"hide":
			# A big smooth leather skin.
			var outer := Color(0.42, 0.24, 0.13)
			var skin := Make.pelt(false)
			ci.draw_colored_polygon(Transform2D(0.0, Vector2(20.0, 19.0) * u, 0.0, c) * skin, outer)
			ci.draw_colored_polygon(Transform2D(0.0, Vector2(16.6, 16.2) * u, 0.0, c) * skin, Color(0.70, 0.45, 0.26))
			ci.draw_colored_polygon(Transform2D(0.0, Vector2(9.5, 10.5) * u, 0.0, c) * skin, Color(0.77, 0.53, 0.33))
		"floor":
			for i in 4:
				ci.draw_colored_polygon(PackedVector2Array([p.call(-17 + i * 6.5, 6), p.call(-6 + i * 6.5, -10), p.call(0 + i * 6.5, -10), p.call(-11 + i * 6.5, 6)]),
						wood.lightened(0.12 if i % 2 == 0 else 0.0))
			ci.draw_line(p.call(-17, 8), p.call(9, 8), dark, 4 * u, true)
		"wall", "window", "door":
			for i in 5:
				var y := -13.0 + i * 6.5
				ci.draw_line(p.call(-15, y), p.call(15, y), wood if i % 2 == 0 else wood.lightened(0.14), 6 * u, true)
				ci.draw_circle(p.call(-15, y), 3 * u, Color(0.87, 0.66, 0.40), true, -1.0, true)
				ci.draw_circle(p.call(15, y), 3 * u, Color(0.87, 0.66, 0.40), true, -1.0, true)
			if id == "window":
				ci.draw_rect(Rect2(p.call(-7, -8), Vector2(14, 14) * u), Color(0.55, 0.80, 0.95))
				ci.draw_rect(Rect2(p.call(-7, -8), Vector2(14, 14) * u), dark, false, 2.4 * u)
				ci.draw_line(p.call(0, -8), p.call(0, 6), dark, 2 * u)
				ci.draw_line(p.call(-7, -1), p.call(7, -1), dark, 2 * u)
			elif id == "door":
				ci.draw_rect(Rect2(p.call(-7, -10), Vector2(14, 26) * u), dark)
				ci.draw_rect(Rect2(p.call(-5, -8), Vector2(10, 24) * u), Color(0.80, 0.55, 0.30))
				ci.draw_circle(p.call(2.5, 5), 1.7 * u, dark, true, -1.0, true)
		"roof_slope", "roof_corner", "roof_peak", "roof_point", "roof_flat":
			var tile := Color(0.66, 0.28, 0.17)
			var shape: Array = {"roof_slope": [Vector2(-17, 10), Vector2(17, -12), Vector2(17, 10)],
					"roof_corner": [Vector2(-17, 10), Vector2(6, -13), Vector2(17, 10)],
					"roof_peak": [Vector2(-17, 10), Vector2(-8, -11), Vector2(17, -11), Vector2(8, 10)],
					"roof_point": [Vector2(-17, 10), Vector2(0, -15), Vector2(17, 10)],
					"roof_flat": [Vector2(-17, 6), Vector2(-9, -4), Vector2(17, -4), Vector2(9, 6)]}[id]
			var points := PackedVector2Array()
			for v: Vector2 in shape:
				points.append(p.call(v.x, v.y))
			ci.draw_colored_polygon(points, tile)
			points.append(points[0])
			ci.draw_polyline(points, tile.darkened(0.45), 2.4 * u, true)
			if id == "roof_corner":
				ci.draw_line(p.call(6, -13), p.call(3, 10), tile.lightened(0.25), 2.2 * u, true)
			elif id == "roof_point":
				ci.draw_line(p.call(0, -15), p.call(5, 10), tile.lightened(0.25), 2.2 * u, true)
			elif id == "roof_peak":
				ci.draw_line(p.call(8, 10), p.call(17, -11), tile.lightened(0.25), 3.0 * u, true)
		"bed":
			ci.draw_line(p.call(-16, -10), p.call(-16, 13), dark, 4 * u, true)
			ci.draw_line(p.call(16, 0), p.call(16, 13), dark, 4 * u, true)
			ci.draw_rect(Rect2(p.call(-16, 1), Vector2(32, 8) * u), Color(0.67, 0.42, 0.24))
			ci.draw_rect(Rect2(p.call(-3, -2), Vector2(18, 7) * u), Color(0.86, 0.76, 0.62))
			ci.draw_rect(Rect2(p.call(-14, -4), Vector2(9, 6) * u), Color(0.98, 0.95, 0.88))
		"chest":
			ci.draw_rect(Rect2(p.call(-16, -3), Vector2(32, 16) * u), wood)
			ci.draw_rect(Rect2(p.call(-16, -12), Vector2(32, 9) * u), wood.lightened(0.15))
			ci.draw_rect(Rect2(p.call(-16, -12), Vector2(32, 25) * u), dark, false, 2.6 * u)
			ci.draw_line(p.call(-16, -3), p.call(16, -3), dark, 2.4 * u)
			ci.draw_rect(Rect2(p.call(-3, -6), Vector2(6, 7) * u), Color(1.0, 0.80, 0.30))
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
		"hoe":
			ci.draw_line(p.call(-13, 16), p.call(8, -13), wood, 4.5 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([p.call(4, -17), p.call(12, -14), p.call(17, 0), p.call(11, 3), p.call(6, -8)]), metal)
		"can":
			var tin := Color(0.36, 0.62, 0.72)
			ci.draw_line(p.call(6, 6), p.call(17, -8), tin.darkened(0.15), 4 * u, true)
			ci.draw_line(p.call(13, -11), p.call(19, -5), tin.darkened(0.3), 4 * u, true)
			ci.draw_arc(p.call(-9, 1), 8.5 * u, PI * 0.5, PI * 1.6, 14, tin.darkened(0.25), 3 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-10, -8), p.call(6, -8), p.call(8, 14), p.call(-12, 14)]), tin)
			ci.draw_line(p.call(-11, 3), p.call(7, 3), tin.lightened(0.35), 2.4 * u, true)
		"scarecrow":
			ci.draw_line(p.call(0, 18), p.call(0, -6), wood, 3.5 * u, true)
			ci.draw_line(p.call(-16, -1), p.call(16, -1), wood, 3.5 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-12, -4), p.call(12, -4), p.call(12, 2), p.call(6, 2), p.call(7, 12), p.call(-7, 12), p.call(-6, 2), p.call(-12, 2)]), Color(0.80, 0.30, 0.22))
			ci.draw_circle(p.call(0, -9), 6 * u, Color(0.93, 0.80, 0.52), true, -1.0, true)
			ci.draw_line(p.call(-9, -12), p.call(9, -12), dark, 3 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-6, -12), p.call(0, -20), p.call(6, -12)]), dark)
		"carrot":
			for v: Vector2 in [Vector2(6, -17), Vector2(12, -15), Vector2(16, -9)]:
				ci.draw_line(p.call(8, -8), p.call(v.x, v.y), Color(0.30, 0.60, 0.22), 3.4 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([p.call(3, -11), p.call(11, -9), p.call(12, -2), p.call(-1, 9), p.call(-15, 16), p.call(-8, 2)]), Color(0.96, 0.52, 0.14))
			for v: Vector2 in [Vector2(0, -3), Vector2(-5, 4)]:
				ci.draw_line(p.call(v.x, v.y), p.call(v.x + 5, v.y + 4), Color(0.78, 0.36, 0.08), 1.8 * u, true)
		"potato", "baked_potato":
			var col := Color(0.80, 0.62, 0.38) if id == "potato" else Color(0.62, 0.38, 0.18)
			ci.draw_colored_polygon(Transform2D(-0.4, Vector2(16, 11.5) * u, 0.0, c) * _ring(), col)
			if id == "potato":
				for v: Vector2 in [Vector2(-7, 1), Vector2(2, -5), Vector2(7, 1), Vector2(0, 6)]:
					ci.draw_circle(p.call(v.x, v.y), 1.6 * u, col.darkened(0.35), true, -1.0, true)
			else:
				ci.draw_line(p.call(-8, 3), p.call(8, -4), Color(1.0, 0.92, 0.62), 6 * u, true)
				ci.draw_circle(p.call(0, -1), 3 * u, Color(1.0, 0.80, 0.25), true, -1.0, true)
		"pumpkin", "roast_pumpkin":
			var col := Color(0.95, 0.50, 0.12) if id == "pumpkin" else Color(0.74, 0.34, 0.10)
			if id == "pumpkin":
				ci.draw_line(p.call(0, -8), p.call(3, -17), Color(0.30, 0.48, 0.18), 4.5 * u, true)
			for lobe: Array in [[-9.5, 7.5, 0.16], [9.5, 7.5, 0.16], [-4.5, 8, 0.06], [4.5, 8, 0.06], [0, 6, 0.0]]:
				ci.draw_colored_polygon(Transform2D(0.0, Vector2(lobe[1], 12.5) * u, 0.0, p.call(lobe[0], 3)) * _ring(), col.darkened(lobe[2]))
			if id == "roast_pumpkin":
				for x in [-8, 0, 8]:
					ci.draw_line(p.call(x - 2, -4), p.call(x + 2, 9), dark, 2.4 * u, true)
		"stew":
			ci.draw_colored_polygon(PackedVector2Array([p.call(-17, -1), p.call(17, -1), p.call(11, 14), p.call(-11, 14)]), wood)
			ci.draw_colored_polygon(Transform2D(0.0, Vector2(17, 6) * u, 0.0, p.call(0, -2)) * _ring(), dark)
			ci.draw_colored_polygon(Transform2D(0.0, Vector2(14.5, 4.6) * u, 0.0, p.call(0, -2)) * _ring(), Color(0.86, 0.50, 0.18))
			for v: Array in [[-7, -3, Color(1.0, 0.62, 0.15)], [1, -1, Color(0.96, 0.86, 0.55)], [7, -3, Color(0.40, 0.66, 0.24)]]:
				ci.draw_circle(p.call(v[0], v[1]), 2.6 * u, v[2], true, -1.0, true)
			for x in [-5, 4]:
				ci.draw_arc(p.call(x, -13), 3.5 * u, -PI / 2, PI / 2, 8, Color(1, 1, 1, 0.7), 2 * u, true)
		"carrot_seed", "potato_seed", "pumpkin_seed":
			# A little sack with a picture of what will grow.
			ci.draw_colored_polygon(PackedVector2Array([p.call(-7, -9), p.call(7, -9), p.call(14, 6), p.call(11, 16), p.call(-11, 16), p.call(-14, 6)]), Color(0.86, 0.72, 0.48))
			ci.draw_colored_polygon(PackedVector2Array([p.call(-9, -17), p.call(9, -17), p.call(6, -9), p.call(-6, -9)]), Color(0.78, 0.63, 0.40))
			ci.draw_line(p.call(-7, -9), p.call(7, -9), Color(0.70, 0.24, 0.18), 3 * u, true)
			draw_icon(ci, id.trim_suffix("_seed"), p.call(0, 4), s * 0.46)
		"turkey", "cooked_turkey":
			var col := Color(0.95, 0.72, 0.62) if id == "turkey" else Color(0.72, 0.40, 0.15)
			var bone := Color(0.98, 0.94, 0.86)
			for side in [-1.0, 1.0]:
				ci.draw_line(p.call(side * 8, 2), p.call(side * 15, -10), col.darkened(0.12), 7 * u, true)
				ci.draw_circle(p.call(side * 16, -13), 3 * u, bone, true, -1.0, true)
			ci.draw_colored_polygon(Transform2D(0.0, Vector2(14.5, 11) * u, 0.0, p.call(0, 5)) * _ring(), col)
			ci.draw_line(p.call(-5, 0), p.call(4, -1), col.lightened(0.4), 3 * u, true)
		"feather":
			ci.draw_colored_polygon(PackedVector2Array([p.call(16, -17), p.call(14, -4), p.call(4, 8), p.call(-8, 11), p.call(-6, -2), p.call(4, -13)]), Color(0.62, 0.42, 0.28))
			ci.draw_colored_polygon(PackedVector2Array([p.call(16, -17), p.call(14, -4), p.call(9, 2), p.call(6, -14)]), Color(0.96, 0.90, 0.78))
			ci.draw_line(p.call(-15, 17), p.call(14, -15), dark, 1.8 * u, true)
		"coin":
			ci.draw_circle(c, 15 * u, Color(0.72, 0.46, 0.10), true, -1.0, true)
			ci.draw_circle(p.call(-1, -1), 13 * u, Color(1.0, 0.80, 0.28), true, -1.0, true)
			ci.draw_circle(p.call(-1, -1), 9 * u, Color(0.86, 0.60, 0.16), false, 2 * u, true)
			ci.draw_line(p.call(-1, -5), p.call(-1, 3), Color(0.86, 0.60, 0.16), 3 * u, true)
		"rod":
			ci.draw_line(p.call(-15, 15), p.call(12, -15), wood, 3.5 * u, true)
			ci.draw_line(p.call(12, -15), p.call(12, 8), Color(0.95, 0.97, 1.0), 1.4 * u, true)
			ci.draw_circle(p.call(12, 10), 3.8 * u, Color(0.95, 0.20, 0.18), true, -1.0, true)


## A circle one unit across from its middle, to stretch into ovals.
static func _ring() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 22:
		out.append(Vector2.from_angle(i * TAU / 22.0))
	return out
