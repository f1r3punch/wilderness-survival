class_name Inventory
extends RefCounted
## What the camper is carrying: slots 0-7 are the hotbar, up to 31 the backpack, and the last three what she's wearing.

signal changed

const HOTBAR := 8
const SIZE := 32
const WORN := {"body": 32, "legs": 33, "feet": 34}  # part of the body -> its slot
const ALL := 35
const STACK := 99
const MATERIALS: Array[String] = ["stick", "stone", "wood", "arrow", "iron_arrow", "iron_ore", "iron", "fur", "hide", "pelt", "feather", "coin", "carrot_seed", "potato_seed", "pumpkin_seed", "cotton_seed", "cotton", "linen", "herb"]

var nearby: Callable  # gives the contents of chests close enough to craft from; set by the game
var slots: Array[Dictionary] = []  # {} when empty, else {"id", "count"}, and for a used tool "wear"


func _init() -> void:
	for i in ALL:
		slots.append({})


## Whether something may go in a slot: only the right sort of clothes can be worn.
static func fits(index: int, id: String) -> bool:
	return index < SIZE or index >= ALL or id == "" or WORN.get(Items.clothes_part(id), -1) == index


## What's being worn: part of the body -> item.
func outfit() -> Dictionary:
	var on := {}
	for part: String in WORN:
		if id_at(WORN[part]) != "":
			on[part] = id_at(WORN[part])
	return on


## How much of a whole outfit is being worn, 0 to 1.
func covered() -> float:
	var much := 0.0
	for part: String in outfit():
		much += Items.SHARE[part]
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
	var room := 0
	for s in slots.slice(0, SIZE):
		if s.is_empty():
			room += limit
		elif s["id"] == id:
			room += limit - int(s["count"])
	return room


## Adds items; returns false (and adds nothing) if there isn't room for all of them.
func add(id: String, amount: int, wear := 0) -> bool:
	if _room_for(id) < amount:
		return false
	var limit := 1 if Items.wears(id) else STACK
	for s in slots:
		if amount > 0 and s.get("id", "") == id:
			var take := mini(limit - int(s["count"]), amount)
			s["count"] += take
			amount -= take
	# Raw materials go to the backpack first, leaving the hotbar for tools and food.
	var order: Array = range(SIZE)
	if id in MATERIALS:
		order = range(HOTBAR, SIZE) + range(HOTBAR)
	for i: int in order:
		if amount > 0 and slots[i].is_empty():
			var take := mini(limit, amount)
			slots[i] = {"id": id, "count": take}
			if wear > 0:
				slots[i]["wear"] = wear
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
		if in_reach(id) < int(recipe["needs"][id]):
			return false
	return true


## Uses up the ingredients for something that will be ready later. Returns false if it can't.
func spend(recipe: Dictionary) -> bool:
	if not can_make(recipe):
		return false
	for id: String in recipe["needs"]:
		_use(id, int(recipe["needs"][id]))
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
	for id: String in recipe["needs"]:
		_use(id, int(recipe["needs"][id]))
	if not add(recipe["makes"], recipe.get("count", 1)):
		slots = before
		for i in chests.size():
			chests[i].assign(stored[i])
		changed.emit()
		return false
	changed.emit()
	return true
