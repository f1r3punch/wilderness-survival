class_name Items
## Every item in the game, the recipes, and their little pictures.

const INFO := {
	"stick": {"name": "Stick"},
	"stone": {"name": "Stone"},
	"wood": {"name": "Wood"},
	"berries": {"name": "Berries", "food": 6, "water": 4},
	"fish": {"name": "Raw fish", "food": 8},
	"cooked_fish": {"name": "Cooked fish", "food": 25, "energy": 4},
	"roast_berries": {"name": "Roasted berries", "food": 32, "water": 4, "energy": 3},
	"meat": {"name": "Raw rabbit", "food": 8, "water": -3},
	"cooked_meat": {"name": "Roast rabbit", "food": 28, "water": 3, "energy": 4},
	"venison": {"name": "Raw venison", "food": 10, "water": -3},
	"cooked_venison": {"name": "Venison", "food": 34, "water": 5, "energy": 6},
	"steak": {"name": "Raw steak", "food": 12, "water": -8},
	"cooked_steak": {"name": "Steak", "food": 42, "water": -5, "energy": 8},
	"fur": {"name": "Fur"},
	"hide": {"name": "Hide"},
	"pelt": {"name": "Wolf pelt"},
	"tent": {"name": "Tent", "structure": true},
	"bed": {"name": "Bed", "structure": true},
	"chest": {"name": "Storage chest", "structure": true},
	"floor": {"name": "Wooden floor", "structure": true},
	"wall": {"name": "Log wall", "structure": true},
	"window": {"name": "Log window", "structure": true},
	"door": {"name": "Door", "structure": true},
	"roof_slope": {"name": "Roof", "structure": true},
	"roof_flat": {"name": "Flat roof", "structure": true},
	"axe": {"name": "Stone axe", "tool": "axe"},
	"pickaxe": {"name": "Stone pickaxe", "tool": "pickaxe"},
	"spear": {"name": "Stone spear", "tool": "spear"},
	"rod": {"name": "Fishing pole", "tool": "rod"},
	"bow": {"name": "Simple bow", "tool": "bow"},
	"arrow": {"name": "Stone arrow"},
	"hoe": {"name": "Stone hoe", "tool": "hoe"},
	"can": {"name": "Watering can", "tool": "can"},
	"torch": {"name": "Torch", "tool": "torch"},
	"iron_axe": {"name": "Iron axe", "tool": "axe", "iron": true},
	"iron_pickaxe": {"name": "Iron pickaxe", "tool": "pickaxe", "iron": true},
	"iron_spear": {"name": "Iron spear", "tool": "spear", "iron": true},
	"iron_bow": {"name": "Iron bow", "tool": "bow", "iron": true},
	"iron_arrow": {"name": "Iron arrow"},
	"iron_hoe": {"name": "Iron hoe", "tool": "hoe", "iron": true},
	"iron_rod": {"name": "Iron fishing pole", "tool": "rod", "iron": true},
	"iron_can": {"name": "Iron watering can", "tool": "can", "iron": true},
	"iron_ore": {"name": "Iron ore"},
	"iron": {"name": "Iron bar"},
	"worktable": {"name": "Crafting table", "structure": true},
	"furnace": {"name": "Furnace", "structure": true},
	"bench": {"name": "Repair bench", "structure": true},
	"scarecrow": {"name": "Scarecrow", "structure": true},
	"carrot_seed": {"name": "Carrot seeds", "keep": true},
	"potato_seed": {"name": "Potato seeds", "keep": true},
	"pumpkin_seed": {"name": "Pumpkin seeds", "keep": true},
	"carrot": {"name": "Carrot", "food": 10, "water": 3},
	"potato": {"name": "Potato", "food": 6},
	"pumpkin": {"name": "Pumpkin", "food": 12, "water": 4},
	"baked_potato": {"name": "Baked potato", "food": 24, "energy": 4},
	"roast_pumpkin": {"name": "Roast pumpkin", "food": 50, "water": 5, "energy": 10},
	"stew": {"name": "Vegetable stew", "food": 70, "water": 20, "energy": 14},
	"turkey": {"name": "Raw turkey", "food": 9, "water": -3},
	"cooked_turkey": {"name": "Roast turkey", "food": 36, "energy": 6},
	"feather": {"name": "Feather"},
	"herb": {"name": "Healing herb"},
	"dried_herb": {"name": "Dried herbs", "dry": true},
	"dried_meat": {"name": "Dried meat", "food": 22, "water": -4, "energy": 3, "dry": true},
	"drying_rack": {"name": "Drying rack", "structure": true},
	"potion": {"name": "Health potion", "use": "potion"},
	"bandage": {"name": "Bandage", "use": "bandage"},
	"cotton_seed": {"name": "Cotton seeds", "keep": true},
	"cotton": {"name": "Cotton"},
	"linen": {"name": "Linen"},
	"loom": {"name": "Loom", "structure": true},
	"linen_shirt": {"name": "Linen shirt", "clothes": "body"},
	"linen_trousers": {"name": "Linen trousers", "clothes": "legs", "pair": true},
	"linen_shoes": {"name": "Linen shoes", "clothes": "feet", "pair": true},
	"small_backpack": {"name": "Small backpack", "clothes": "back", "space": 12},
	"linen_backpack": {"name": "Linen backpack", "clothes": "back", "space": 18},
	"leather_backpack": {"name": "Leather backpack", "clothes": "back", "space": 24},
	"leather": {"name": "Leather"},
	"leather_jacket": {"name": "Leather jacket", "clothes": "body", "leather": true},
	"leather_trousers": {"name": "Leather trousers", "clothes": "legs", "leather": true, "pair": true},
	"leather_boots": {"name": "Leather boots", "clothes": "feet", "leather": true, "pair": true},
	"ice_skates": {"name": "Ice skates", "clothes": "feet", "leather": true, "pair": true},
	"tanning_rack": {"name": "Tanning rack", "structure": true},
	"cauldron": {"name": "Cauldron", "structure": true},
	"carpet": {"name": "Cozy carpet", "structure": true},
	"candle": {"name": "Wall candle", "structure": true},
	"coin": {"name": "Coin", "keep": true},
	"stove": {"name": "Stove", "structure": true},
	"larder": {"name": "Larder", "structure": true},
	"compost_bin": {"name": "Compost bin", "structure": true},
	"pot_pie": {"name": "Rabbit pie", "food": 75, "water": 5, "energy": 18, "dish": true},
	"fish_bake": {"name": "Baked fish supper", "food": 78, "water": 10, "energy": 20, "dish": true},
	"berry_venison": {"name": "Berry venison", "food": 82, "water": 12, "energy": 22, "dish": true},
	"turkey_roast": {"name": "Turkey dinner", "food": 88, "water": 8, "energy": 24, "dish": true},
	"stuffed_pumpkin": {"name": "Stuffed pumpkin", "food": 95, "water": 12, "energy": 28, "dish": true},
	"herb_tea": {"name": "Herb tea", "food": 2, "water": 30, "energy": 15, "warmth": 25, "dish": true, "drink": true},
	"spoiled_food": {"name": "Spoiled food"},
	"compost": {"name": "Compost"},
	"bag": {"name": "Your things"},
}

## What the trader pays: this many of something for this many coins.
const SELL: Array[Dictionary] = [
	{"id": "meat", "count": 1, "coins": 1}, {"id": "turkey", "count": 1, "coins": 1}, {"id": "steak", "count": 1, "coins": 2},
	{"id": "venison", "count": 1, "coins": 3}, {"id": "fur", "count": 1, "coins": 1}, {"id": "pelt", "count": 1, "coins": 3},
	{"id": "hide", "count": 1, "coins": 4}, {"id": "fish", "count": 1, "coins": 1}, {"id": "carrot", "count": 1, "coins": 2},
	{"id": "potato", "count": 1, "coins": 2}, {"id": "pumpkin", "count": 1, "coins": 3},
	{"id": "cotton", "count": 1, "coins": 2},
]

## What the trader sells, and for how many coins.
const BUY: Array[Dictionary] = [
	{"id": "carrot_seed", "count": 1, "coins": 5}, {"id": "potato_seed", "count": 1, "coins": 5}, {"id": "pumpkin_seed", "count": 1, "coins": 5},
	{"id": "cotton_seed", "count": 1, "coins": 5},
	{"id": "iron_ore", "count": 1, "coins": 15},
	{"id": "bandage", "count": 1, "coins": 15}, {"id": "potion", "count": 1, "coins": 20},
]

const CATEGORIES: Array[String] = ["Tools", "Weapons", "Workshop", "Structures", "House", "Food", "Stove", "Medicine"]

## Made anywhere, from the Make menu: stone and wood, quick to make and quick to wear out.
const CRAFT: Array[Dictionary] = [
	{"makes": "worktable", "category": "Workshop", "needs": {"wood": 6, "stone": 4}},
	{"makes": "furnace", "category": "Workshop", "needs": {"stone": 14, "wood": 2}},
	{"makes": "bench", "category": "Workshop", "needs": {"wood": 5, "stone": 3}},
	{"makes": "loom", "category": "Workshop", "needs": {"wood": 6, "stick": 6}},
	{"makes": "tanning_rack", "category": "Workshop", "needs": {"stick": 6, "wood": 4}},
	{"makes": "drying_rack", "category": "Workshop", "needs": {"stick": 8, "wood": 2, "fur": 1}, "or": {"fur": "cotton"}},
	{"makes": "cauldron", "category": "Workshop", "needs": {"iron": 2, "stone": 6, "stick": 3}},
	{"makes": "stove", "category": "Workshop", "needs": {"stone": 16, "iron": 3, "wood": 4}},
	{"makes": "axe", "category": "Tools", "needs": {"stick": 3, "stone": 2}},
	{"makes": "pickaxe", "category": "Tools", "needs": {"stick": 3, "stone": 3}},
	{"makes": "spear", "category": "Weapons", "needs": {"stick": 4, "stone": 1}},
	{"makes": "torch", "category": "Tools", "needs": {"stick": 2, "fur": 1}, "or": {"fur": "cotton"}},  # either will do
	{"makes": "bow", "category": "Weapons", "needs": {"stick": 5, "wood": 1}},
	{"makes": "arrow", "category": "Weapons", "needs": {"stick": 2, "stone": 1, "feather": 1}, "count": 4},
	{"makes": "chest", "category": "Structures", "needs": {"wood": 5, "stone": 1}},
	{"makes": "larder", "category": "Structures", "needs": {"wood": 8, "stone": 6, "stick": 4}},
	{"makes": "compost_bin", "category": "Structures", "needs": {"wood": 5, "stick": 4}},
	{"makes": "floor", "category": "House", "needs": {"wood": 2}},
	{"makes": "wall", "category": "House", "needs": {"wood": 3}},
	{"makes": "window", "category": "House", "needs": {"wood": 2, "stick": 2}},
	{"makes": "door", "category": "House", "needs": {"wood": 3, "stick": 1}},
	{"makes": "roof_slope", "category": "House", "needs": {"wood": 2, "stick": 1}},
	{"makes": "roof_flat", "category": "House", "needs": {"wood": 2}},
	{"makes": "candle", "category": "House", "needs": {"wood": 1, "stick": 1, "fur": 1}, "or": {"fur": "cotton"}, "count": 2},
	{"makes": "hoe", "category": "Tools", "needs": {"stick": 4, "stone": 2}},
	{"makes": "scarecrow", "category": "Structures", "needs": {"stick": 5, "wood": 2, "fur": 2}},
	{"makes": "bandage", "category": "Medicine", "needs": {"herb": 3}},
]

const TABLE_CATEGORIES: Array[String] = ["Camp and garden", "Backpacks", "Linen clothes", "Leather clothes", "Iron tools"]

## Made at a crafting table. Iron is twice as strong as stone, and lasts about three times as long; leather is warmer and
## tougher than linen.
const TABLE: Array[Dictionary] = [
	{"makes": "rod", "category": "Camp and garden", "needs": {"stick": 4, "wood": 1}},
	{"makes": "can", "category": "Camp and garden", "needs": {"wood": 3, "stone": 1}},
	{"makes": "tent", "category": "Camp and garden", "needs": {"stick": 6, "wood": 8}},
	{"makes": "bed", "category": "Camp and garden", "needs": {"wood": 4, "hide": 2, "fur": 2}},
	{"makes": "carpet", "category": "Camp and garden", "needs": {"linen": 4}},
	{"makes": "small_backpack", "category": "Backpacks", "needs": {"hide": 2, "stick": 2}},
	{"makes": "linen_backpack", "category": "Backpacks", "needs": {"linen": 4}},
	{"makes": "leather_backpack", "category": "Backpacks", "needs": {"leather": 4, "linen": 2}},
	{"makes": "linen_shirt", "category": "Linen clothes", "needs": {"linen": 3}},
	{"makes": "linen_trousers", "category": "Linen clothes", "needs": {"linen": 3}},
	{"makes": "linen_shoes", "category": "Linen clothes", "needs": {"linen": 2}},
	{"makes": "leather_jacket", "category": "Leather clothes", "needs": {"leather": 3, "linen": 1}},
	{"makes": "leather_trousers", "category": "Leather clothes", "needs": {"leather": 3, "linen": 1}},
	{"makes": "leather_boots", "category": "Leather clothes", "needs": {"leather": 2, "linen": 1}},
	{"makes": "ice_skates", "category": "Leather clothes", "needs": {"iron": 2, "leather": 3, "linen": 2}},
	{"makes": "iron_axe", "category": "Iron tools", "needs": {"iron": 2, "wood": 1, "hide": 1}},
	{"makes": "iron_pickaxe", "category": "Iron tools", "needs": {"iron": 3, "wood": 1, "hide": 1}},
	{"makes": "iron_spear", "category": "Iron tools", "needs": {"iron": 2, "wood": 1, "hide": 1}},
	{"makes": "iron_bow", "category": "Iron tools", "needs": {"iron": 2, "wood": 2, "pelt": 1}},
	{"makes": "iron_arrow", "category": "Iron tools", "needs": {"iron": 1, "stick": 3, "feather": 2}, "count": 8},
	{"makes": "iron_hoe", "category": "Iron tools", "needs": {"iron": 2, "wood": 2}},
	{"makes": "iron_rod", "category": "Iron tools", "needs": {"iron": 2, "wood": 2}},
	{"makes": "iron_can", "category": "Iron tools", "needs": {"iron": 3}},
]

## Melted in a furnace.
const SMELT: Array[Dictionary] = [
	{"makes": "iron", "needs": {"iron_ore": 2, "wood": 1}},
]

## Woven on a loom, a piece at a time.
const WEAVE: Array[Dictionary] = [
	{"makes": "linen", "needs": {"cotton": 2}},
]

## Tanned on a rack: bark from the wood is what turns a hide into leather.
const TAN: Array[Dictionary] = [
	{"makes": "leather", "needs": {"hide": 1, "wood": 1}},
]

## Hung on a drying rack for days, all side by side. Dried things never spoil.
const HANG: Array[Dictionary] = [
	{"makes": "dried_herb", "needs": {"herb": 1}},
	{"makes": "dried_meat", "needs": {"meat": 1}},
	{"makes": "dried_meat", "needs": {"turkey": 1}},
	{"makes": "dried_meat", "needs": {"venison": 1}},
	{"makes": "dried_meat", "needs": {"steak": 1}},
]

## Brewed in a cauldron, a bottle at a time.
const BREW: Array[Dictionary] = [
	{"makes": "potion", "needs": {"herb": 3, "berries": 2}},
]

## How much of an outfit's good each piece does.
const SHARE := {"body": 0.5, "legs": 0.35, "feet": 0.15, "back": 0.0}

## Simple things, cooked at the campfire. They fill you up a little.
const COOK: Array[Dictionary] = [
	{"makes": "cooked_fish", "category": "Food", "needs": {"fish": 1}},
	{"makes": "roast_berries", "category": "Food", "needs": {"berries": 5}},
	{"makes": "cooked_meat", "category": "Food", "needs": {"meat": 1}},
	{"makes": "cooked_venison", "category": "Food", "needs": {"venison": 1}},
	{"makes": "cooked_steak", "category": "Food", "needs": {"steak": 1}},
	{"makes": "cooked_turkey", "category": "Food", "needs": {"turkey": 1}},
	{"makes": "baked_potato", "category": "Food", "needs": {"potato": 1}},
]

## Proper dishes, cooked on a stove: they fill you up far more, and give you energy.
const STOVE: Array[Dictionary] = [
	{"makes": "herb_tea", "category": "Stove", "needs": {"dried_herb": 3}},
	{"makes": "roast_pumpkin", "category": "Stove", "needs": {"pumpkin": 1}},
	{"makes": "stew", "category": "Stove", "needs": {"carrot": 2, "potato": 1}},
	{"makes": "pot_pie", "category": "Stove", "needs": {"meat": 1, "carrot": 1, "potato": 1}},
	{"makes": "fish_bake", "category": "Stove", "needs": {"fish": 2, "potato": 1, "carrot": 1}},
	{"makes": "berry_venison", "category": "Stove", "needs": {"venison": 1, "berries": 3, "carrot": 1}},
	{"makes": "turkey_roast", "category": "Stove", "needs": {"turkey": 1, "pumpkin": 1, "berries": 3}},
	{"makes": "stuffed_pumpkin", "category": "Stove", "needs": {"pumpkin": 1, "steak": 1, "berries": 3}},
]


static func title(id: String) -> String:
	return INFO[id]["name"]


## "an axe", "a spear"
static func a_title(id: String) -> String:
	var word := title(id).to_lower()
	if INFO[id].has("pair"):
		return word
	return ("an " if word[0] in "aeiou" else "a ") + word


## "a bow", "4 arrows"
static func made_title(recipe: Dictionary) -> String:
	var many: int = recipe.get("count", 1)
	return a_title(recipe["makes"]) if many == 1 else "%d %ss" % [many, title(recipe["makes"]).to_lower()]


static func is_tool_item(id: String) -> bool:
	return INFO.has(id) and INFO[id].has("tool")


## Where it's worn: "body", "legs", "feet" or "back", or "" for anything that isn't clothes.
static func clothes_part(id: String) -> String:
	return INFO[id].get("clothes", "") if INFO.has(id) else ""


## A backpack: worn like clothes, but it never wears out.
static func is_pack(id: String) -> bool:
	return clothes_part(id) == "back"


## "linen" or "leather", for clothes.
static func made_of(id: String) -> String:
	return "leather" if INFO[id].has("leather") else "linen"


## Things that take a slot each: tools and clothes, which wear out, and backpacks.
static func wears(id: String) -> bool:
	return is_tool_item(id) or clothes_part(id) != ""


## What sort of tool it is, whatever it's made of: an iron axe is an "axe".
static func kind_of(id: String) -> String:
	return INFO[id].get("tool", "") if INFO.has(id) else ""


static func is_iron(id: String) -> bool:
	return INFO.has(id) and INFO[id].has("iron")


## How much work one swing does: iron counts double.
static func power(id: String) -> int:
	return 2 if is_iron(id) else 1


## How many times a new one can be used before it breaks. A torch counts the seconds it has burned.
static func uses(id: String) -> int:
	if kind_of(id) == "torch":
		return int(Tuning.num("torch_life"))
	if clothes_part(id) != "":
		return int(Tuning.num(made_of(id) + "_uses"))
	return int(Tuning.num("iron_uses" if is_iron(id) else "stone_uses"))


## What it costs to make a worn tool as good as new: half of what it took to make it, rounded down.
## Nothing for a torch: once burned, it's burned.
static func repair_cost(id: String) -> Dictionary:
	var cost := {}
	if kind_of(id) == "torch":
		return cost
	for recipe: Dictionary in CRAFT + TABLE:
		if recipe["makes"] == id:
			for what: String in recipe["needs"]:
				if int(recipe["needs"][what]) >= 2:
					cost[what] = int(recipe["needs"][what]) / 2
	return cost


static func is_structure(id: String) -> bool:
	return INFO.has(id) and INFO[id].has("structure")


## Kept when you collapse, like tools: coins, and the seeds they paid for.
static func is_kept(id: String) -> bool:
	return wears(id) or is_structure(id) or (INFO.has(id) and INFO[id].has("keep"))


## How something is used on yourself: "potion" is drunk, "bandage" is wrapped round, "" is neither.
static func use_of(id: String) -> String:
	return INFO[id].get("use", "") if INFO.has(id) else ""


static func food(id: String) -> int:
	return INFO[id].get("food", 0) if INFO.has(id) else 0


## How much a food quenches thirst; some meats make you thirstier instead.
static func water(id: String) -> int:
	return INFO[id].get("water", 0) if INFO.has(id) else 0


## How much a food peps you up.
static func energy(id: String) -> int:
	return INFO[id].get("energy", 0) if INFO.has(id) else 0


## How much a hot drink warms you.
static func warmth(id: String) -> int:
	return INFO[id].get("warmth", 0) if INFO.has(id) else 0


## Something that is drunk rather than eaten.
static func is_drink(id: String) -> bool:
	return INFO.has(id) and INFO[id].has("drink")


## Held, shown and dropped as a model of its own from Blender.
static func is_modelled(id: String) -> bool:
	return INFO.has(id) and (INFO[id].has("dish") or id in ["herb", "dried_herb", "dried_meat", "potion", "bandage", "cotton", "linen", "leather", "spoiled_food", "compost"])


## How many days a food stays good, or 0 for anything that never spoils.
static func keeps(id: String) -> float:
	if food(id) <= 0 or INFO[id].has("dry"):
		return 0.0
	if id in ["fish", "meat", "venison", "steak", "turkey"]:
		return Tuning.num("raw_keeps")
	return Tuning.num("plant_keeps" if id in ["berries", "carrot", "potato", "pumpkin"] else "cooked_keeps")


## Can it go in a compost bin?
static func rots(id: String) -> bool:
	return food(id) > 0 or id == "spoiled_food"


static var _icons := {}


## An item's picture: a small 3D model, photographed ahead of time by tools/make_icons.gd.
static func icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var image: Image = (load("res://icons/%s.png" % id) as Texture2D).get_image()
		image.generate_mipmaps()  # so it stays smooth when drawn small
		_icons[id] = ImageTexture.create_from_image(image)
	return _icons[id]


## Draws an item's icon centred on `c`, fitting a square `s` pixels wide.
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, s: float) -> void:
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var side := s * 1.12
	ci.draw_texture_rect(icon(id), Rect2(c - Vector2.ONE * side / 2.0, Vector2.ONE * side), false)


## What a cooked dish looks like before it's cooked.
static func raw_of(id: String) -> String:
	for recipe in COOK + STOVE:  # old games may still have stew on the campfire
		if recipe["makes"] == id and recipe["needs"].size() == 1:
			return recipe["needs"].keys()[0]
	return id
