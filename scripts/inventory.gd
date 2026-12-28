class_name Inventory
extends RefCounted
## What the camper is carrying: slots 0-7 are the hotbar, up to 31 the backpack, and the last four what she's wearing.
## How much of the backpack part can be used depends on which backpack is on her back: none, no room.

signal changed

const HOTBAR := 8
const SIZE := 32
const WORN := {"body": 32, "legs": 33, "feet": 34, "back": 35}  # part of the body -> its slot
const ALL := 36
const BACK := 35
const STACK := 99
const MATERIALS: Array[String] = ["stick", "stone", "wood", "arrow", "iron_arrow", "iron_ore", "iron", "fur", "hide", "pelt", "feather", "coin", "carrot_seed", "potato_seed", "pumpkin_seed", "cotton_seed", "cotton", "linen", "herb", "dried_herb", "leather", "compost", "spoiled_food"]

var nearby: Callable  # gives the contents of chests close enough to craft from; set by the game
var slots: Array[Dictionary] = []  # {} when empty, else {"id", "count"}, and for a used tool "wear", and for food "age": 0 is fresh, 1 is spoiled


func _init() -> void:
	for i in ALL:
		slots.append({})


## How many slots there are to carry things in: the hotbar, and more with a backpack on.
func room() -> int:
	return HOTBAR + int(Items.INFO.get(id_at(BACK), {}).get("space", 0))


## Puts on the backpack from a slot, swapping it with the one being worn, or with -1 takes that one off.
## What no longer has a place is moved to one. Changes nothing and gives false if there isn't enough room.
func change_pack(from: int) -> bool:
	var before := slots.duplicate(true)
	var old := slots[BACK]
	slots[BACK] = {}
	if from >= 0:
		slots[BACK] = slots[from]
		slots[from] = {}
	var homeless: Array[Dictionary] = []
	for i in range(room(), SIZE):
		if not slots[i].is_empty():
			homeless.append(slots[i])
			slots[i] = {}
	if not old.is_empty():
		homeless.append(old)
	for thing in homeless:
		if not add(thing["id"], int(thing["count"]), int(thing.get("wear", 0)), float(thing.get("age", 0.0))):
			slots = before
			changed.emit()
			return false
	changed.emit()
	return true


## Whether something may go in a slot: only the right sort of clothes can be worn.
func fits(index: int, id: String) -> bool:
	return index < room() or index >= ALL or id == "" or WORN.get(Items.clothes_part(id), -1) == index


## What's being worn: part of the body -> item.
func outfit() -> Dictionary:
	var on := {}
	for part: String in WORN:
		if id_at(WORN[part]) != "":
			on[part] = id_at(WORN[part])
	return on


func in_hotbar(id: String) -> bool:
	return range(HOTBAR).any(func(i: int) -> bool: return id_at(i) == id)


## The tools in the hotbar that aren't in hand, one of each kind and the iron one if there are two: these show on her.
func on_show(held: int) -> Array[String]:
	var best := {}
	for i in HOTBAR:
		var kind := Items.kind_of(id_at(i))
		if kind != "" and i != held and kind != Items.kind_of(id_at(held)) and (not best.has(kind) or Items.is_iron(id_at(i))):
			best[kind] = id_at(i)
	var out: Array[String] = []
	out.assign(best.values())
	return out


## How much of a whole outfit is being worn, 0 to 1.
func covered() -> float:
	var much := 0.0
	for part: String in outfit():
		much += Items.SHARE[part]
	return much


## What her clothes do for her: "warm", "guard" (bites hurt less) or "bleed" (they bleed less).
func clothes_give(what: String) -> float:
	var much := 0.0
	var on := outfit()
	for part: String in on:
		if part != "back":
			much += Items.SHARE[part] * Tuning.num("%s_%s" % [Items.made_of(on[part]), what])
	return much


func count(id: String) -> int:
	var total := 0
	for s in slots:
		if s.get("id", "") == id:
			total += int(s["count"])
	return total


## How many tools of a sort there are, stone and iron together.
func count_kind(kind: String) -> int:
	return slots.filter(func(s: Dictionary) -> bool: return Items.kind_of(s.get("id", "")) == kind).size()


## The slot holding the best tool of a sort, or -1. The hotbar wins between equals.
func best_of(kind: String) -> int:
	var best := -1
	for i in SIZE:
		if Items.kind_of(id_at(i)) == kind and (best < 0 or Items.power(id_at(i)) > Items.power(id_at(best))):
			best = i
	return best


## Uses a tool once. True if that was the last of it: it's gone.
func wear_out(index: int) -> bool:
	var s := slots[index]
	s["wear"] = int(s.get("wear", 0)) + 1
	var broke: bool = s["wear"] >= Items.uses(s["id"])
	if broke:
		slots[index] = {}
	changed.emit()
	return broke


## Puts `amount` more on a stack: food of different ages ends up somewhere between.
static func pile(onto: Dictionary, amount: int, age: float) -> void:
	var before := int(onto["count"])
	onto["count"] = before + amount
	if Items.keeps(onto["id"]) > 0.0:
		onto["age"] = (float(onto.get("age", 0.0)) * before + age * amount) / maxi(before + amount, 1)


## Lets the food in some slots grow older by so many days. What is too old spoils; gives what that was.
static func ripen(stacks: Array, days: float) -> Array[String]:
	var gone: Array[String] = []
	for i in stacks.size():
		var keeps := Items.keeps(stacks[i].get("id", ""))
		if keeps <= 0.0:
			continue
		stacks[i]["age"] = float(stacks[i].get("age", 0.0)) + days / keeps
		if stacks[i]["age"] >= 1.0:
			gone.append(stacks[i]["id"])
			stacks[i] = {"id": "spoiled_food", "count": stacks[i]["count"]}
	return gone


## How much is left in a tool, from 1 (new) down to 0.
static func left_in(s: Dictionary) -> float:
	return clampf(1.0 - float(s.get("wear", 0)) / Items.uses(s["id"]), 0.0, 1.0)


## Uses up materials and makes a worn tool as good as new.
func repair(index: int) -> bool:
	var cost := {"needs": Items.repair_cost(id_at(index))}
	if int(slots[index].get("wear", 0)) == 0 or cost["needs"].is_empty() or not can_make(cost):
		return false
	for id: String in cost["needs"]:
		_use(id, int(cost["needs"][id]))
	slots[index].erase("wear")
	changed.emit()
	return true


func id_at(index: int) -> String:
	return slots[index].get("id", "")


func _room_for(id: String) -> int:
	var limit := 1 if Items.wears(id) else STACK
	var space := 0
	for s in slots.slice(0, room()):
		if s.is_empty():
			space += limit
		elif s["id"] == id:
			space += limit - int(s["count"])
	return space


## Adds items; returns false (and adds nothing) if there isn't room for all of them.
func add(id: String, amount: int, wear := 0, age := 0.0) -> bool:
	if _room_for(id) < amount:
		return false
	var limit := 1 if Items.wears(id) else STACK
	for s in slots.slice(0, SIZE):
		if amount > 0 and s.get("id", "") == id:
			var take := mini(limit - int(s["count"]), amount)
			pile(s, take, age)
			amount -= take
	# Raw materials go to the backpack first, leaving the hotbar for tools and food.
	var order: Array = range(room())
	if id in MATERIALS:
		order = range(HOTBAR, room()) + range(HOTBAR)
	for i: int in order:
		if amount > 0 and slots[i].is_empty():
			var take := mini(limit, amount)
			slots[i] = {"id": id, "count": take}
			if wear > 0:
				slots[i]["wear"] = wear
			if age > 0.0:
				slots[i]["age"] = age
			amount -= take
	changed.emit()
	return true


func remove(id: String, amount: int) -> bool:
	if count(id) < amount:
		return false
	for i in range(SIZE - 1, -1, -1):
		if amount > 0 and slots[i].get("id", "") == id:
			var take := mini(int(slots[i]["count"]), amount)
			slots[i]["count"] -= take
			amount -= take
			if slots[i]["count"] <= 0:
				slots[i] = {}
	changed.emit()
	return true


## Takes out everything except tools, packed-up structures, coins and seeds, and returns it.
func take_loot() -> Array:
	var taken: Array = []
	for i in SIZE:
		var id := id_at(i)
		if id != "" and not Items.is_kept(id):
			taken.append(slots[i])
			slots[i] = {}
	changed.emit()
	return taken


## Empties one slot and returns what was in it.
func take_slot(index: int) -> Dictionary:
	var stack := slots[index]
	slots[index] = {}
	changed.emit()
	return stack


func swap(a: int, b: int) -> void:
	var held := slots[a]
	slots[a] = slots[b]
	slots[b] = held
	changed.emit()


func _chests() -> Array:
	return nearby.call() if nearby.is_valid() else []


## How many there are to craft with: carried, and in chests nearby.
func in_reach(id: String) -> int:
	var total := count(id)
	for chest: Array in _chests():
		for s: Dictionary in chest:
			if s.get("id", "") == id:
				total += int(s["count"])
	return total


## Uses up what's carried first, then what's in the chests.
func _use(id: String, amount: int) -> void:
	var carried := mini(count(id), amount)
	if carried > 0:
		remove(id, carried)
	amount -= carried
	for chest: Array in _chests():
		for i in chest.size():
			if amount > 0 and chest[i].get("id", "") == id:
				var some := mini(int(chest[i]["count"]), amount)
				chest[i]["count"] -= some
				amount -= some
				if chest[i]["count"] <= 0:
					chest[i] = {}


func can_make(recipe: Dictionary) -> bool:
	for id: String in recipe["needs"]:
		if in_reach_for(recipe, id) < int(recipe["needs"][id]):
			return false
	return true


## How much there is of an ingredient, counting what may be used instead of it (a recipe's "or").
func in_reach_for(recipe: Dictionary, id: String) -> int:
	var other: String = recipe.get("or", {}).get(id, "")
	return in_reach(id) + (in_reach(other) if other != "" else 0)


func _use_all(recipe: Dictionary) -> void:
	for id: String in recipe["needs"]:
		var amount := int(recipe["needs"][id])
		var some := mini(in_reach(id), amount)
		_use(id, some)
		if amount > some:
			_use(recipe["or"][id], amount - some)


## Uses up the ingredients for something that will be ready later. Returns false if it can't.
func spend(recipe: Dictionary) -> bool:
	if not can_make(recipe):
		return false
	_use_all(recipe)
	changed.emit()
	return true


## Adds as many as there's room for and returns how many that was.
func add_some(id: String, amount: int) -> int:
	var some := mini(_room_for(id), amount)
	if some > 0:
		add(id, some)
	return some


## Uses up the ingredients and adds the result. Returns false if it can't.
func make(recipe: Dictionary) -> bool:
	if not can_make(recipe):
		return false
	var before := slots.duplicate(true)
	var chests := _chests()
	var stored := chests.duplicate(true)
	_use_all(recipe)
	if not add(recipe["makes"], recipe.get("count", 1)):
		slots = before
		for i in chests.size():
			chests[i].assign(stored[i])
		changed.emit()
		return false
	changed.emit()
	return true
