class_name Land
## Where everything in the world is. Every new game gets a land of its own, worked out from one number that is
## saved with it, so the same number always makes the same land. Number 0 is the first land, laid out by hand:
## the worlds from before this and the camp behind the main menu have that one.
## The places are kept in Terrain, Scenery, Trader, Player, WorldMap and Main. lay() sets them, and has to come
## before a Terrain is made.

const LIMIT := 113.0  # how far from camp a new land goes: twice the ground of the first, which went 80
const FIRST_LAKE := 9.2  # and its lake, with four times the water of the pond
const BIG_LAKE := 13.0  # twice that again, with a pier: every land with a number over MIDDLE. The others keep theirs.
const MIDDLE := 2000000000
const BY_CAMP: Array[Vector2] = [Vector2(2.8, 3.6), Vector2(-2.6, 3.0), Vector2(4.6, -0.4), Vector2(0.8, -3.6), Vector2(-3.4, 4.6),
		Vector2(-1.2, 4.2), Vector2(3.4, 3.4), Vector2(2.6, -4.2)]  # the sticks and stones to start with

static var number := 0
static var LAKE := FIRST_LAKE  # of the land being laid out
static var _first := {}


static func fresh_number() -> int:
	return MIDDLE + randi_range(1, 2000000000)


static func lay(which: int) -> void:
	if _first.is_empty():
		_first = _now()
	number = which
	if which == 0:
		_put(_first)
		return
	LAKE = BIG_LAKE if which > MIDDLE else FIRST_LAKE
	var dice := RandomNumberGenerator.new()
	dice.seed = which
	for tries in 400:
		var plan := _plan(dice)
		if not plan.is_empty():
			_put(plan)
			return
	push_warning("No land came out of number %d" % which)
	number = 0
	_put(_first)


## Seeds for the dice and the hills: the first land keeps the ones it always had.
static func seed_for(first: int) -> int:
	return first if number == 0 else hash([number, first])


## How much more there is of everything far out, now that there is more ground.
static func more(first: int) -> int:
	return first if number == 0 else first * 2


## A distance from camp in the first land, stretched to go with this one.
static func far(first: float) -> float:
	return first if number == 0 else first + LIMIT - 80.0


static func _now() -> Dictionary:
	return {"half": Terrain.HALF, "limit": Player.LIMIT, "span": WorldMap.SPAN, "pond": Terrain.POND, "radius": Terrain.POND_RADIUS, "falls": Terrain.FALLS,
			"inflow": Terrain.INFLOW, "outflow": Terrain.OUTFLOW, "road": Terrain.ROAD, "trader": Trader.SPOT, "trader_way": Trader.FACING,
			"den": Scenery.DEN, "den_way": Scenery.DEN_WAY, "den_iron": Scenery.DEN_IRON, "meadow": Scenery.MEADOW, "meadows": Scenery.FAR_MEADOWS,
			"mines": Scenery.MINES, "circle": Scenery.STONE_CIRCLE, "bushes": Scenery.OUTER_BUSHES, "near_bushes": Scenery.BUSHES,
			"pier": Pier.SPOT, "pier_way": Pier.WAY}


static func _put(p: Dictionary) -> void:
	Terrain.HALF = p["half"]
	Player.LIMIT = p["limit"]
	WorldMap.SPAN = p["span"]
	Terrain.POND = p["pond"]
	Terrain.POND_RADIUS = p["radius"]
	Terrain.FALLS = p["falls"]
	Terrain.INFLOW = p["inflow"]
	Terrain.OUTFLOW = p["outflow"]
	Terrain.ROAD = p["road"]
	Trader.SPOT = p["trader"]
	Trader.FACING = p["trader_way"]
	Scenery.DEN = p["den"]
	Scenery.DEN_WAY = p["den_way"]
	Scenery.DEN_IRON = p["den_iron"]
	Scenery.MEADOW = p["meadow"]
	Scenery.FAR_MEADOWS = p["meadows"]
	Scenery.MINES = p["mines"]
	Scenery.STONE_CIRCLE = p["circle"]
	Scenery.OUTER_BUSHES = p["bushes"]
	Scenery.BUSHES = p["near_bushes"]
	Pier.SPOT = p["pier"]
	Pier.WAY = p["pier_way"]


## One try at a land, or nothing if something wouldn't fit.
static func _plan(dice: RandomNumberGenerator) -> Dictionary:
	# The lake is a few steps from camp, with the waterfall on its far side.
	var way := dice.randf() * TAU
	var lake := Vector2.from_angle(way) * (dice.randf_range(17.0, 20.5) + (LAKE - FIRST_LAKE) * 1.05)
	var back := Vector2.from_angle(way + dice.randf_range(-0.9, 0.9))
	var falls := lake + back * (LAKE + 5.7)
	var across := back.orthogonal()
	var bow := dice.randf_range(-1.3, 1.3)
	var inflow: Array[Vector2] = [falls - back * 0.05]
	for t: float in [0.32, 0.65, 1.0]:
		inflow.append(falls.lerp(lake + back * (LAKE - 1.7), t) + across * bow * sin(t * PI))

	# The river leaves by another side and winds its way out of the forest.
	var turned := way + dice.randf_range(1.1, 2.0) * (1.0 if dice.randf() < 0.5 else -1.0)
	if absf(angle_difference(turned, back.angle())) < 1.1:
		return {}
	var outflow: Array[Vector2] = []
	for out: float in [LAKE - 1.65, LAKE + 1.4, LAKE + 5.0]:
		outflow.append(lake + Vector2.from_angle(turned) * out)
	var wind := dice.randf() * TAU
	while outflow[-1].length() < 212.0:
		var outward := outflow[-1].angle()
		wind += dice.randf_range(0.7, 1.3)
		turned = lerp_angle(turned, outward + sin(wind) * 0.75, 0.6)
		outflow.append(outflow[-1] + Vector2.from_angle(turned) * minf(6.0 + outflow.size() * 0.8, 14.0))
	var river := Terrain._smooth(outflow)
	for p in river:
		var from := p - falls
		if p.length() < 14.0 or (from.dot(back) > -4.0 and absf(from.dot(across)) < 15.0):
			return {}

	var where := {"lake": lake, "falls": falls, "back": back, "river": river, "road": PackedVector2Array(), "taken": []}

	# The pier starts on camp's side.
	var pier := Vector2.INF
	var pier_way := Vector2.RIGHT
	if LAKE == BIG_LAKE:
		pier_way = Vector2.from_angle(way + dice.randf_range(-0.45, 0.45))
		pier = lake - pier_way * (LAKE + 1.5)
		where["taken"].append(Vector3(pier.x, pier.y, 1.6))

	# The trader, and a road that wanders there without crossing water.
	var road: Array[Vector2] = []
	var trader := Vector2.INF
	for tries in 12:
		var ahead := Vector2.from_angle(dice.randf() * TAU)
		trader = ahead * dice.randf_range(47.0, 60.0)
		var sway := dice.randf_range(1.5, 3.2) * (1.0 if dice.randf() < 0.5 else -1.0)
		var twice := dice.randf_range(-1.4, 1.4)
		road = []
		for i in 9:
			var t := i / 8.0
			road.append((ahead * 2.0).lerp(trader - ahead * 2.6, t) + ahead.orthogonal() * (sin(t * TAU) * sway + sin(t * PI * 3.0) * twice))
		var fine := _dry(where, trader, 9.0)
		for p in Terrain._smooth(road):
			fine = fine and _dry(where, p, 3.0)
		if fine:
			break
		trader = Vector2.INF
	if trader == Vector2.INF:
		return {}
	where["road"] = Terrain._smooth(road)
	where["taken"].append(Vector3(trader.x, trader.y, 11.0))

	# The bear's cave looks toward camp, close enough to be stumbled upon and far enough to sleep well.
	var den := _spot(dice, where, 33.0, 46.0, 17.0)
	var meadow := _spot(dice, where, 27.0, 42.0, 7.5)
	if den == Vector2.INF or meadow == Vector2.INF:
		return {}
	var den_way := atan2(-den.x, -den.y)
	var den_iron: Array[Vector2] = []
	for off: Vector2 in [Vector2(3.0, 4.0), Vector2(-4.2, -2.6)]:
		den_iron.append(den + off.rotated(-(den_way + 0.15)))
	var mines: Array[Vector2] = []
	for i in 4:
		mines.append(_spot(dice, where, 58.0, LIMIT - 12.0, 9.0, mines, 42.0))
	var meadows: Array[Vector2] = []
	for i in 5:
		meadows.append(_spot(dice, where, 48.0, LIMIT - 12.0, 8.0, meadows, 34.0))
	var circle := _spot(dice, where, 52.0, LIMIT - 14.0, 8.0)
	if Vector2.INF in mines or Vector2.INF in meadows or circle == Vector2.INF:
		return {}

	var near_bushes: Array[Vector2] = []
	for spot in BY_CAMP:
		where["taken"].append(Vector3(spot.x, spot.y, 0.4))
	where["taken"].append(Vector3(1.0, 2.0, 1.0))  # where she wakes up
	for i in 8:
		near_bushes.append(_spot(dice, where, 4.9 if i < 4 else 9.0, 7.6 if i < 4 else 17.0, 1.3))
	var bushes: Array[Vector2] = []
	for i in 5:
		bushes.append(_spot(dice, where, 24.0, 36.0, 1.6))
	for spot in meadows:  # some beside the meadows, where the deer are
		bushes.append(_spot(dice, where, 5.0, 8.0, -4.0, [] as Array[Vector2], 0.0, spot))
	for i in 12:
		bushes.append(_spot(dice, where, 42.0, LIMIT - 10.0, 1.6))
	if Vector2.INF in near_bushes or Vector2.INF in bushes:
		return {}
	return {"half": 144.5, "limit": LIMIT, "span": 123.0, "pond": lake, "radius": LAKE, "falls": falls, "inflow": inflow, "outflow": outflow, "road": road,
			"trader": trader, "trader_way": atan2(-trader.x, -trader.y) + 0.1, "den": den, "den_way": den_way, "den_iron": den_iron, "meadow": meadow,
			"meadows": meadows, "mines": mines, "circle": circle, "bushes": bushes, "near_bushes": near_bushes, "pier": pier, "pier_way": pier_way}


## Clear of the lake, the river and the cliff by this much?
static func _dry(where: Dictionary, p: Vector2, room: float) -> bool:
	if p.distance_to(where["lake"]) < LAKE + 1.5 + room:
		return false
	var from: Vector2 = p - where["falls"]
	var back: Vector2 = where["back"]
	if from.dot(back) > -3.0 - room and absf(from.dot(back.orthogonal())) < 10.0 + room:
		return false
	for q: Vector2 in where["river"]:
		if p.distance_squared_to(q) < (3.0 + room) * (3.0 + room):
			return false
	return true


## Somewhere free in the ring between two distances from `round_`, or INF. `room` is how much space it needs, and
## it is at least `apart` from all of `others`. With `room` under 0 it only stays off the water and the road.
static func _spot(dice: RandomNumberGenerator, where: Dictionary, near: float, far_: float, room: float, others: Array[Vector2] = [], apart := 0.0, round_ := Vector2.ZERO) -> Vector2:
	for tries in 60:
		var p := round_ + Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf_range(near * near, far_ * far_))
		if p.length() > LIMIT - 6.0 or others.any(func(o: Vector2) -> bool: return o.distance_to(p) < apart):
			continue
		if not _dry(where, p, maxf(room * 0.7, 1.0)):
			continue
		var road_room := maxf(room * 0.8, 1.6)
		var fine := true
		for q: Vector2 in where["road"]:
			fine = fine and p.distance_squared_to(q) > road_room * road_room
		for t: Vector3 in where["taken"]:
			fine = fine and p.distance_to(Vector2(t.x, t.y)) > maxf(t.z + room, 1.6)
		if fine:
			where["taken"].append(Vector3(p.x, p.y, absf(room) if room > 0.0 else 1.6))
			return p
	return Vector2.INF
