class_name SaveGame
## Remembers the whole game in one file: the camper, the backpack, what's been built and dropped, the
## fire, and what still has to grow back. Trees and so on are remembered by where they stand, so a
## saved game keeps working when an update adds more things to the forest.

const VERSION := 1

const SLOTS := 3  # worlds to keep, one for each child

static var folder := "user://"  # the automatic test points these somewhere else
static var path := "user://saved_game.dat"


## Where world 1, 2 or 3 is kept. The first is where the only one used to be.
static func file_of(slot: int) -> String:
	return folder.path_join("saved_game.dat" if slot == 1 else "saved_game_%d.dat" % slot)


static func pick(slot: int) -> void:
	path = file_of(slot)


static func used(slot: int) -> bool:
	return FileAccess.file_exists(file_of(slot)) or FileAccess.file_exists(file_of(slot) + ".old")


## The world that was played last, or 0 if there are none.
static func latest() -> int:
	var best := 0
	var when := -1
	for slot in range(1, SLOTS + 1):
		var at := FileAccess.get_modified_time(file_of(slot)) if FileAccess.file_exists(file_of(slot)) else 0
		if used(slot) and at > when:
			best = slot
			when = at
	return best


## A world in a few words: "Autumn, day 12, Normal".
static func tell(slot: int) -> String:
	var data := _read(file_of(slot))
	if data.is_empty():
		data = _read(file_of(slot) + ".old")
	if data.is_empty():
		return "Can't be read"
	var days: int = data.get("weather", {}).get("days", 0)
	var season := Weather.SEASONS[int(fposmod((days + float(data.get("time", 0.0))) / Tuning.num("season_days"), 4.0))]
	return "%s, day %d, %s" % [season, days - int(data.get("began", 0)) + 1, String(data.get("level", "normal")).capitalize()]


static func _spot(n: Node3D) -> String:
	return "%.1f,%.1f" % [n.position.x, n.position.z]


static func exists() -> bool:
	return FileAccess.file_exists(path)


static func erase() -> void:
	for file: String in [path, path + ".new", path + ".old"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


static func write(game: Node3D) -> void:
	var data := {"version": VERSION, "land": Land.number, "at": game.player.position, "facing": game.player.body.rotation.y,
			"health": game.health, "hunger": game.hunger, "thirst": game.thirst, "fuel": game.campfire.fuel, "bleeding": game.bleeding, "warmth": game.warmth, "energy": game.energy, "tired": game.tired, "weather": game.weather.save(),
			"slots": game.inventory.slots.duplicate(true), "selected": game.hud.selected, "spear_slot": game._spear_slot}
	var built: Array = []
	for s: Structure in game.builder.structures:
		built.append([s.kind, s.position, s.rotation.y, {"ends": s.ends, "open": s.open, "items": s.items.duplicate(true),
				"pot": s.pot.save() if s.pot else {}, "fuel": s.fuel, "turning": s.turning, "crumbs": s.crumbs}])
	data["built"] = built
	var gone := {}
	for h: Harvestable in game.scenery.harvestables:
		if not h.alive:
			gone[_spot(h)] = h._waited
	data["gone"] = gone
	var picked := {}
	for b: BerryBush in game.bushes:
		if not b.ripe:
			picked[_spot(b)] = b._waited
	data["picked"] = picked
	var taken := {}
	var dropped: Array = []
	var bags: Array = []
	for p: Pickup in game.scenery.pickups:
		if p.item == "bag":
			bags.append([p.contents.duplicate(true), p.position, p._waited])
		elif p.once:
			dropped.append([p.item, p.amount, p.position, p.discarded, p._waited, p.wear, p.age])
		elif not p.ready_to_take:
			taken[_spot(p)] = p._waited
	# A spear still in the air counts as already landed.
	for shot: Dictionary in game.hunting._shots:
		if shot["kind"] == "spear":
			dropped.append([shot["item"], 1, shot["to"], false, 0.0, shot["wear"]])
	data["taken"] = taken
	data["cleared"] = game.scenery.cleared.duplicate()
	data["pot"] = game.campfire.pot.save()
	data["farm"] = game.farm.save()
	data["can_water"] = game.farm.water
	data["torches"] = game.torches.map(func(t: Torch) -> Array: return [t.position, t.wear])
	if not game.hunting.bear.alive:
		data["bear_gone"] = game.hunting.bear._gone
	data["gators_gone"] = game.hunting.gators.map(func(g: Gator) -> float: return -1.0 if g.alive else g._gone)
	data["dropped"] = dropped
	data["bags"] = bags
	data["time"] = game.day.time
	data["level"] = Tuning.level
	data["began"] = game.weather.began
	data["explored"] = game.map.explored

	# Written beside the old one first, so a crash half-way never ruins a good save.
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		push_warning("Could not save the game")
		return
	file.store_var(data)
	var fine := file.get_error() == OK
	file.close()
	if not fine:
		return
	if exists():
		DirAccess.rename_absolute(path, path + ".old")
	DirAccess.rename_absolute(path + ".new", path)


static func _read(from: String) -> Dictionary:
	if not FileAccess.file_exists(from):
		return {}
	var file := FileAccess.open(from, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return {}
	var data: Variant = file.get_var()
	if not data is Dictionary or data.get("version", 0) != VERSION:
		return {}
	_keep_season(data)
	_new_roofs(data)
	return data


## Seasons may have become longer or shorter since the game was saved: moves the calendar so the world is just as far
## through the same season, and still on the same day of its own. Seasons were 5 days before saves said how long.
static func _keep_season(data: Dictionary) -> void:
	var weather: Dictionary = data.get("weather", {})
	var each: float = weather.get("each", 5.0)
	var now := Tuning.num("season_days")
	if weather.is_empty() or each == now:
		return
	var days: int = weather.get("days", 0)
	var time := float(data.get("time", 0.0))
	var to := roundi((days + time) / each * now - time)
	weather["days"] = to
	weather["each"] = now
	data["began"] = int(data.get("began", 0)) + to - days


## The five kinds of sloped roof became one that shapes itself: whatever is left of the others, built, carried
## or put away, is that one now.
static func _new_roofs(data: Variant) -> void:
	if data is Dictionary:
		if data.get("id") in Structure.OLD_ROOFS:
			data["id"] = "roof_slope"
		for value: Variant in data.values():
			_new_roofs(value)
	elif data is Array:
		if not data.is_empty() and data[0] is String and data[0] in Structure.OLD_ROOFS:
			data[0] = "roof_slope"
		for value: Variant in data:
			_new_roofs(value)


## Tools may have become less hardy since the game was saved: leaves a few uses rather than none.
static func _spare(stack: Dictionary) -> Dictionary:
	if stack.has("wear"):
		stack["wear"] = mini(stack["wear"], maxi(Items.uses(stack["id"]) - 5, 0))
	return stack


## Which land the saved game is in, or `otherwise` if nothing is saved. Worlds from before there was more than one are in the first.
static func land_of(otherwise: int) -> int:
	var data := _read(path)
	if data.is_empty():
		data = _read(path + ".old")
	return otherwise if data.is_empty() else data.get("land", 0)


## Puts a freshly started game back to how it was saved. False if there is nothing saved.
static func restore(game: Node3D) -> bool:
	var data := _read(path)
	if data.is_empty():
		data = _read(path + ".old")
	if data.is_empty():
		return false
	Tuning.level = data.get("level", "normal")
	game.weather.began = data.get("began", 0)
	var at: Vector3 = data["at"]
	game.player.position = Vector3(at.x, maxf(at.y, game._terrain.height(at.x, at.z)) + 0.1, at.z)
	game.player.body.rotation.y = data["facing"]
	game.health = data["health"]
	game.hunger = data["hunger"]
	game.thirst = data["thirst"]
	game.bleeding = data.get("bleeding", 0.0)
	game.campfire.fuel = data["fuel"]
	game.campfire.pot.restore(data.get("pot", {}))
	game._spear_slot = data["spear_slot"]
	game.day.set_time(data.get("time", DayNight.START))
	game.warmth = data.get("warmth", 100.0)
	game.energy = data.get("energy", 100.0)
	game.tired = data.get("tired", false)
	game.weather.restore(data.get("weather", {}))
	var slots: Array = data["slots"]
	for i in mini(slots.size(), Inventory.ALL):
		if Items.INFO.has(slots[i].get("id", "")):
			game.inventory.slots[i] = _spare(slots[i])
	if slots.size() < Inventory.ALL:  # from when everyone had a big backpack
		game.inventory.slots[Inventory.BACK] = {"id": "leather_backpack", "count": 1}
	game.hud.select(data["selected"])
	for s: Array in data["built"]:
		if Structure.KINDS.has(s[0]):
			game.builder.restore(s[0], s[1], s[2], s[3] if s.size() > 3 else {})
	game.farm.water = data.get("can_water", 0)
	# Things removed for good, before anything looks at what is left.
	var cleared: Dictionary = data.get("cleared", {})
	for h: Harvestable in game.scenery.harvestables.duplicate():
		if cleared.has(_spot(h)):
			game.scenery.remove(h)
	for b: BerryBush in game.bushes.duplicate():
		if cleared.has(_spot(b)):
			game.clear_bush(b)
	for h: Harvestable in game.scenery.harvestables:
		if data["gone"].has(_spot(h)):
			h.restore_gone(data["gone"][_spot(h)])
	for b: BerryBush in game.bushes:
		if data["picked"].has(_spot(b)):
			b.restore_picked(data["picked"][_spot(b)])
	for p: Pickup in game.scenery.pickups:
		if data["taken"].has(_spot(p)):
			p.restore_taken(data["taken"][_spot(p)])
	for d: Array in data["dropped"]:
		if not Items.INFO.has(d[0]):
			continue
		var p: Pickup = game.scenery.discard(d[0], d[1], d[2].x, d[2].z) if d[3] else game.scenery.leave(d[0], d[1], d[2].x, d[2].z)
		p._waited = d[4]
		p.wear = d[5] if d.size() > 5 else 0
		p.age = d[6] if d.size() > 6 else 0.0
	for b: Array in data.get("bags", []):
		var bag: Pickup = game.scenery.drop_bag(b[0], b[1].x, b[1].z)
		bag._waited = b[2]
	game.farm.restore(data.get("farm", []))
	for t: Array in data.get("torches", []):
		game.add_torch(t[0], t[1])
	# Herbs may have been added to the forest since: none come up through a floor or a vegetable patch.
	for p: Pickup in game.scenery.pickups:
		if p.item == "herb" and p.ready_to_take and not p.once and (game.builder.structures.any(func(s: Structure) -> bool: return s.over(p.position))
				or game.farm.plots.values().any(func(s: Soil) -> bool: return s.position.distance_to(p.position) < 0.9)):
			p.take()
	game.map.remember(data.get("explored", PackedByteArray()))
	if data.has("bear_gone"):
		game.hunting.bear.restore_gone(data["bear_gone"])
	var beaten: Array = data.get("gators_gone", [])
	for i in mini(beaten.size(), game.hunting.gators.size()):
		if beaten[i] >= 0.0:
			game.hunting.gators[i].restore_gone(beaten[i])
	game.inventory.changed.emit()
	return true
