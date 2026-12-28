class_name Player
extends CharacterBody3D
## Moves the camper around. Camper does the animating.

signal stepped(ground: String, running: bool)
signal trod(ground: String, running: bool, side: String)  # the same, and which foot, for Footsteps
signal jumped
signal landed(ground: String)
signal dove  # into water deep enough to swim in
signal stroked(kind: String)  # swimming: "breast" or "crawl", or "tread" when she stays where she is
signal drew  # her hand closed on a tool she carries, or let go of it in its place

const SPEED := 4.2  # metres a second that count as 1 for Camper; running is this times the run_speed slider
const WALK := 0.55  # and walking this much of it
static var LIMIT := 80.0  # how far from camp she can go; set by Land
const SPRINTS := 1.5  # how much quicker she swims with a front crawl
const JUMP := 4.9  # clears logs, stumps and small rocks (about 80 cm)
const FLOATS := 0.3  # how far below the water her place is while she swims
const DEEP := 0.75  # water she can't wade through any more
const SWINGS := {"axe": "chop", "pickaxe": "mine", "spear": "thrust", "rod": "cast", "bow": "shoot", "hoe": "hoe", "can": "pour", "torch": "chop"}

var camera_yaw := 0.0
var speed_scale := 1.0
var running := false
var tired := false  # worn out: no running
var tangled := 0.0  # how deep in a bush she is, 0 to 1; set by the game
const THICKET := 0.7  # how much of her speed is left in the middle of one
var swimming := false
var sitting := false
const SEAT_FRONT := 0.44  # from the middle of a log to where she stands before it
const SIT_DOWN := 1.05
const GET_UP := 0.85
var _steps := 0.3  # seconds to get to the log
var _foamless := false  # the lake has been told not to foam round her
var _seat := Vector3.ZERO
var _seat_way := 0.0  # which way she faces on it
var _from := Vector3.ZERO  # where she sat down from, or stands up from
var _slid := 0.0
var _off := Vector3.INF  # where she's getting up to
var frozen := false  # passed out
var terrain: Terrain
var floor_height: Callable  # height of a built floor at (x, z), or -INF; set by the game
var may_jump: Callable  # False while a menu is open; set by the game
var body := Camper.new()
var _air := 0.0  # how long since her feet were on something
var _leapt := false  # up there because of a jump, not a bump in the ground
var _wants_jump := 0.0  # pressed a moment too early still counts
var _tool: Node3D
var _fire: Torch.Fire  # on the torch in her hand
var _food: Node3D
var _drops: GPUParticles3D  # when hurt
var _bottle: Node3D  # being drunk from
var _breath: GPUParticles3D  # seen in the cold
var _roll: Node3D  # a bandage being wound on
var _wrap: Node3D  # and the bandage on her arm afterwards
var _wrapped := 0.0  # seconds it stays there
var _held_id := ""
var _showing: Array = []  # tools that belong on her back and hips now
var _in_hand := ""  # the tool she really has in her hand; it lags behind _held_id while she reaches for it
var _swaps: Array[Dictionary] = []  # what she still has to put away and take out: {"id", "spot", "put", "shown", "begun", "done"}
var _here := 0.0  # seconds she's been in the game
var _on_boards := false
var log_height: Callable  # the same for the logs around the fire, which she steps over
var _on_log := false
var _on_ice := false  # out on the frozen pond
var ice := false  # the pond is hard enough to walk on; set by Weather
var _splash: GPUParticles3D
var skater := Skater.new()
const CLUMSY := 0.7  # walking on blades where there is no ice


func _ready() -> void:
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.5
	col.shape = shape
	col.position.y = 0.75
	add_child(col)
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(55.0)
	add_to_group("camper")
	body.skater = skater
	add_child(body)
	body.footstep.connect(_on_footstep)
	body.stroked.connect(stroked.emit)
	_splash = _puff(Color(0.90, 0.97, 1.0), 0.16, Vector3(0, -6.0, 0))
	_drops = _puff(Color(0.75, 0.06, 0.05), 0.075, Vector3(0, -7.0, 0))
	_drops.position.y = 0.95


## A one-shot burst used under the feet.
func _puff(color: Color, size: float, gravity: Vector3) -> GPUParticles3D:
	var p := Make.particles(7, 0.5, size, PackedColorArray([Color(color, 0.0), Color(color, 0.5), Color(color, 0.0)]), false)
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.9
	p.preprocess = 0.0
	p.local_coords = false
	var proc: ParticleProcessMaterial = p.process_material
	proc.direction = Vector3.UP
	proc.spread = 65.0
	proc.initial_velocity_min = 0.4
	proc.initial_velocity_max = 1.0 if gravity.y > 0.0 else 2.2
	proc.gravity = gravity
	p.position.y = 0.08
	add_child(p)
	return p


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if frozen:
		input = Vector2.ZERO
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_yaw)
	if sitting:
		_sit_still(delta, dir)
		return
	running = Input.is_action_pressed("run") and dir.length() > 0.1 and not tired
	var pace := SPEED * speed_scale * (Tuning.num("run_speed") if running else WALK)
	var grip := (22.0 if dir.length() > 0.1 else 27.0) * delta  # a moment to get going and to stop
	var deep := water_deep()
	if deep > (DEEP - 0.15 if swimming else DEEP) and not _on_boards and position.y < Terrain.WATER_LEVEL - 0.05:
		if not swimming:
			swimming = true
			body.swimming = true
			_leapt = false
			_wants_jump = 0.0
			settle_hands()
			dove.emit()
		pace = Tuning.num("swim_speed") * speed_scale * (SPRINTS if running else 1.0)
		grip = 5.0 * delta  # water carries her on, and holds her back
	else:
		swimming = false
		body.swimming = false
		pace *= lerpf(1.0, 0.5, clampf(deep / DEEP, 0.0, 1.0))  # wading
		pace *= lerpf(1.0, THICKET, tangled)
	var grounded := is_on_floor() or _on_boards
	var wears: bool = body.outfit.get("feet", "") == "ice_skates"
	skater.on = wears and _on_ice and not swimming and (position.y < Terrain.WATER_LEVEL + 0.2 or (skater.on and not grounded))
	if skater.on:
		var over := skater.move(Vector2(velocity.x, velocity.z), Vector2(dir.x, dir.z), running, delta, speed_scale, grounded)
		velocity.x = over.x
		velocity.z = over.y
	else:
		if wears:
			pace *= CLUMSY
		velocity.x = move_toward(velocity.x, dir.x * pace, grip)
		velocity.z = move_toward(velocity.z, dir.z * pace, grip)
	if swimming:
		grounded = false
		_air = 0.0
	if grounded and (_leapt or _air > 0.25) and velocity.y <= 0.0:
		if skater.on:
			skater.touch_down()
		else:
			landed.emit(ground_kind())
		body.land(1.0 if _leapt else 0.6)
		_leapt = false
	_air = 0.0 if grounded or swimming else _air + delta
	velocity.y = -1.0 if grounded else velocity.y - (15.0 if velocity.y > 0.0 else 21.0) * delta
	if swimming:
		velocity.y = clampf((Terrain.WATER_LEVEL - FLOATS - position.y) * 5.0, -2.0, 1.6)
	if Input.is_action_just_pressed("jump"):
		jump()
	_wants_jump = maxf(_wants_jump - delta, 0.0)
	if _wants_jump > 0.0 and not swimming and _air < 0.1 and not _leapt and not frozen:
		_wants_jump = 0.0
		_leapt = true
		velocity.y = Skater.LEAP if skater.on else JUMP
		if skater.on:
			skater.leap()
		body.land(0.35)  # a quick dip to push off from
		jumped.emit()
	body.rising = velocity.y
	body.airborne = _leapt or _air > 0.2
	floor_snap_length = 0.0 if _on_boards else 0.1  # or the ground below would hold her down as she steps up
	move_and_slide()

	# Stay inside the forest.
	var flat := Vector2(position.x, position.z).limit_length(LIMIT)
	position.x = flat.x
	position.z = flat.y

	# Built floors: step up onto them instead of bumping into the edge.
	_on_boards = false
	if floor_height.is_valid():
		var boards: float = floor_height.call(position.x, position.z)
		_on_ice = ice and terrain.pond_distance(position.x, position.z) < Terrain.POND_RADIUS + 0.2
		if _on_ice:
			boards = maxf(boards, Terrain.WATER_LEVEL + 0.02)
		var log_: float = log_height.call(position.x, position.z) if log_height.is_valid() else -INF
		_on_log = log_ > boards
		boards = maxf(boards, log_)
		if position.y < boards + 0.03 and boards - position.y < 1.6 and (velocity.y <= 0.0 or swimming):
			_on_boards = true
			position.y = move_toward(position.y, boards, (2.4 if position.y < Terrain.WATER_LEVEL and not _on_ice else 7.0) * delta)  # up out of the water takes a moment
			velocity.y = 0.0

	if skater.on:
		body.rotation.y = skater.face(body.rotation.y, Vector2(velocity.x, velocity.z), Vector2(dir.x, dir.z), delta)
	elif dir.length() > 0.1:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), 12.0 * delta)
	body.animate(delta, Vector2(velocity.x, velocity.z).length() / SPEED, running, body.rotation.y)
	if terrain and (swimming or body._was_wet or _foamless):
		_foamless = body._was_wet
		terrain.swims_at(position, smoothstep(0.0, 0.6, body._wet))
	_carry_props(delta)


func jump() -> void:
	if not frozen and not sitting and (not may_jump.is_valid() or may_jump.call()):
		_wants_jump = 0.12


## How much water there is where she stands, in metres; 0 on dry land and on ice.
func water_deep() -> float:
	if ice or terrain == null or terrain.pond_distance(position.x, position.z) > Terrain.POND_RADIUS + 0.5:
		return 0.0
	return maxf(Terrain.WATER_LEVEL - terrain.height(position.x, position.z), 0.0)


## Sits down on something at `at`, looking `way`: steps round in front of it first, then lets herself down.
func sit(at: Vector3, way: float) -> void:
	settle_hands()
	sitting = true
	body.sitting = false
	body.seated = 0.0
	body.rises = false
	running = false
	velocity = Vector3.ZERO
	_seat = at
	_seat_way = way
	_from = position
	_slid = 0.0
	_off = Vector3.INF
	_steps = clampf(Vector2(position.x - _before_seat().x, position.z - _before_seat().z).length() / 1.9, 0.12, 0.65)


## Just in front of the seat, where her feet are while she sits.
func _before_seat() -> Vector3:
	var at := _seat + Vector3(sin(_seat_way), 0, cos(_seat_way)) * SEAT_FRONT
	if terrain:
		at.y = terrain.height(at.x, at.z) + 0.02
	return at


## Up again, onto her feet in front of the seat.
func stand(_dir := Vector3.ZERO) -> void:
	if not sitting or _off != Vector3.INF:
		return
	_off = _before_seat()
	_from = position
	_slid = (1.0 - body.seated) * GET_UP if body.sitting else GET_UP
	body.rises = true


## At once, wherever she is: she's been hurt, or moved somewhere else.
func off_seat() -> void:
	if sitting:
		if _off == Vector3.INF:
			stand()
		position = _off
	sitting = false
	body.sitting = false
	body.seated = 0.0


func _sit_still(delta: float, dir: Vector3) -> void:
	_slid += delta
	var going := 0.0
	if _off != Vector3.INF:  # getting up
		var t := clampf(1.0 - _slid / GET_UP, 0.0, 1.0)
		body.seated = t
		position = _seat.lerp(_off, 1.0 - smoothstep(0.02, 0.80, t))
		if t <= 0.0:
			position = _off
			sitting = false
			body.sitting = false
			velocity = Vector3.ZERO
	elif _slid < _steps:  # getting to it, over the log if she's behind it
		var t := smoothstep(0.0, 1.0, _slid / _steps)
		var before := position
		position = _from.lerp(_before_seat(), t)
		if log_height.is_valid():
			position.y = maxf(position.y, log_height.call(position.x, position.z))
		going = clampf(Vector2(position.x - before.x, position.z - before.z).length() / maxf(delta, 0.001) / SPEED, 0.0, 0.55)
		body.rotation.y = lerp_angle(body.rotation.y, _seat_way, 1.0 - exp(-11.0 * delta))
	else:
		body.sitting = true
		body.seated = clampf((_slid - _steps) / SIT_DOWN, 0.0, 1.0)
		position = _before_seat().lerp(_seat, smoothstep(0.02, 0.80, body.seated))
		body.rotation.y = lerp_angle(body.rotation.y, _seat_way, 1.0 - exp(-14.0 * delta))
		if body.seated > 0.6 and not frozen and (dir.length() > 0.3 or (Input.is_action_just_pressed("jump") and (not may_jump.is_valid() or may_jump.call()))):
			stand(dir)
	body.airborne = false
	body.animate(delta, going, false, body.rotation.y)
	_carry_props(delta)


func on_ice() -> bool:
	return _on_ice


func indoors() -> bool:
	return _on_boards and not _on_ice and not _on_log and not Pier.on(position.x, position.z, 0.3)


## What's underfoot: "water", "sand", "stone", "wood", "dirt" or "grass".
func ground_kind() -> String:
	if _on_boards:
		return "stone" if _on_ice else "wood"
	return "grass" if terrain == null else terrain.ground_kind(position)


func _on_footstep(is_running: bool) -> void:
	var ground := ground_kind()
	stepped.emit(ground, is_running)
	trod.emit(ground, is_running, body.landed_on)
	if ground == "water":
		_splash.restart()


## Puts this in her hand. True if a tool came out or went away. She reaches for tools: the last one goes back where it
## belongs first, unless it's gone (`kept` false: thrown or broken), and then she takes out the new one.
func hold(id: String, kept := true) -> bool:
	if id == _held_id:
		return false
	settle_hands()
	var before := _held_id
	var stows := Items.kind_of(before) != ""
	var draws := Items.kind_of(id) != ""
	_held_id = id
	if _food:
		_food.queue_free()
		_food = null
	body.holding_food = Items.food(id) > 0 or Items.use_of(id) != ""
	if not draws and body.holding_food:
		_food = HeldTool.build_food(id)
		body.off_hand.add_child(_food)
	if stows:
		if kept:
			_swaps.append({"id": before, "spot": "", "put": true})
		else:
			_empty_hand()
	if draws:
		_swaps.append({"id": id, "spot": _spot_of(id), "put": false})
	if _here < 1.0 or frozen or swimming or body.acting():
		settle_hands()
	return stows or draws


## The tools she has with her that belong on her back and at her hips.
func show_gear(ids: Array) -> void:
	_showing = ids
	_dress()


func _dress() -> void:
	var on := _showing.duplicate()
	var away: Array = [_held_id] if Items.kind_of(_held_id) != "" else []
	for swap in _swaps:
		if not swap.get("done", false):
			if swap["put"]:
				on.erase(swap["id"])
				if not swap["id"] in away:
					away.append(swap["id"])
			elif swap["spot"] != "pack" and not swap["id"] in on:
				on.append(swap["id"])  # still hanging there until she takes it
	body.carry(on, away.filter(func(id: String) -> bool: return not id in on))


func _spot_of(id: String) -> String:
	for spot: String in body.gear.hanging:
		if body.gear.hanging[spot].id == id:
			return spot
	return "pack"


func _empty_hand() -> void:
	_fire = null
	_in_hand = ""
	if _tool:
		_tool.queue_free()
		_tool = null
	body.tool_kind = ""


func _fill_hand(id: String) -> void:
	_empty_hand()
	_in_hand = id
	body.tool_kind = Items.kind_of(id)
	_tool = HeldTool.build(id)
	body.hand.add_child(_tool)
	if body.tool_kind == "torch":
		_fire = Torch.fire()
		_tool.add_child(_fire)


## The moment her hand closes on it or lets go.
func _swap_now(swap: Dictionary) -> void:
	swap["done"] = true
	if swap["put"]:
		_empty_hand()
	else:
		_fill_hand(swap["id"])


## Whatever she was putting away or taking out is done at once, because there's something more urgent.
func settle_hands() -> void:
	if _swaps.is_empty():
		return
	for swap in _swaps:
		if not swap.get("done", false):
			_swap_now(swap)
	_swaps.clear()
	body.stop_handling()
	_dress()


func _change_hands() -> void:
	if _swaps.is_empty():
		return
	var swap := _swaps[0]
	if not swap.get("begun", false):
		swap["begun"] = true
		if swap["put"]:
			swap["spot"] = Gear.place_for(swap["id"], _showing, [_held_id] if Items.kind_of(_held_id) != "" else [])
		body.handle(swap["id"], swap["spot"], swap["put"])
		return
	if body.handled() and not swap.get("done", false):
		_swap_now(swap)
		_dress()
		drew.emit()
	if not body.handling():
		_swaps.pop_front()


## How much of the torch in hand is left, 1 to 0. It burns low at the end.
func burn(left: float) -> void:
	if _fire:
		_fire.left = left


## Uses whatever is in hand.
func swing() -> void:
	settle_hands()
	body.play(SWINGS.get(Items.kind_of(_held_id), "gather"))


func play(action: String) -> void:
	settle_hands()
	body.play(action)


## Shows the food being eaten, even when it came straight out of the backpack.
func eat(id: String) -> void:
	settle_hands()
	body.play("eat")
	var bite := HeldTool.build_food(id)
	body.off_hand.add_child(bite)
	await get_tree().create_timer(0.9).timeout
	bite.queue_free()


## A few drops fall from a wound.
func drip(many := 2) -> void:
	_drops.amount = many
	_drops.restart()


## Uncorks a potion and drinks it down.
func sip(id: String) -> void:
	settle_hands()
	_drop_props()
	body.play("potion")
	_bottle = HeldTool.build(id)
	_bottle.scale = Vector3.ONE * 1.15
	body.hand.get_parent().add_child(_bottle)
	if _food:
		_food.visible = false
	await get_tree().create_timer(1.4).timeout
	_drop_props()


## Winds a bandage round her right arm. It stays on for a while.
func bandage() -> void:
	settle_hands()
	_drop_props()
	unwrap()
	body.play("bandage")
	_roll = HeldTool.build("bandage_roll")
	_roll.scale = Vector3.ONE * 0.9
	body.hand.get_parent().add_child(_roll)
	_wrap = HeldTool.build("wrap")
	_wrap.scale = Vector3(1, 0.02, 1)
	body.forearm.add_child(_wrap)
	_wrapped = 90.0
	var t := _wrap.create_tween()
	t.tween_interval(0.3)
	t.tween_property(_wrap, "scale", Vector3.ONE, 1.1)
	if _tool:
		_tool.visible = false
	if _food:
		_food.visible = false
	await get_tree().create_timer(1.75).timeout
	_drop_props()


func unwrap() -> void:
	if _wrap:
		_wrap.queue_free()
		_wrap = null


func _drop_props() -> void:
	for prop: Node3D in [_bottle, _roll]:
		if prop:
			prop.queue_free()
	_bottle = null
	_roll = null
	if _tool:
		_tool.visible = true
	if _food:
		_food.visible = true


## Keeps a bottle or bandage in her left hand, turned the right way for what she's doing.
func _carry_props(delta: float) -> void:
	_here += delta
	_change_hands()
	if _wrap:
		_wrapped -= delta
		if _wrapped <= 0.0:
			unwrap()
	var at: Vector3 = body.palm
	if _bottle:
		# Upright in the hand, then tipped up so it runs out of the neck.
		var t: float = body.doing()[1] if body.acting() else 1.0
		var tip := smoothstep(0.30, 0.45, t) * (1.0 - smoothstep(0.82, 0.95, t)) * (2.0 + 0.10 * sin(t * 60.0))
		_bottle.transform = Transform3D(Basis(Vector3.RIGHT, -tip).scaled(Vector3.ONE * 1.15), at + Vector3(0, 0.02, 0.03))
	if _roll:
		_roll.transform = Transform3D(Basis.from_euler(Vector3(body.winding, 0.0, 0.4)).scaled(Vector3.ONE * 0.9), at)


## A little cloud of breath in the cold.
func breathe() -> void:
	if _breath == null:
		_breath = Make.particles(9, 1.5, 0.26, PackedColorArray([Color(1, 1, 1, 0.0), Color(0.93, 0.97, 1.0, 0.34), Color(1, 1, 1, 0.0)]), false)
		_breath.one_shot = true
		_breath.explosiveness = 0.75
		_breath.preprocess = 0.0
		_breath.local_coords = false
		var proc: ParticleProcessMaterial = _breath.process_material
		proc.spread = 14.0
		proc.initial_velocity_min = 0.35
		proc.initial_velocity_max = 0.7
		proc.gravity = Vector3(0, 0.12, 0)
		add_child(_breath)
	var ahead := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
	_breath.position = Vector3(0, 1.62, 0) + ahead * 0.2
	(_breath.process_material as ParticleProcessMaterial).direction = ahead + Vector3(0, 0.15, 0)
	_breath.restart()


## A burst of green sparkles: that did you good.
func glow() -> void:
	var p := Make.particles(26, 1.3, 0.13, PackedColorArray([Color(0.55, 1.0, 0.55, 0.0), Color(0.75, 1.0, 0.60, 0.95), Color(0.40, 0.95, 0.60, 0.0)]), true)
	p.one_shot = true
	p.explosiveness = 0.55
	p.preprocess = 0.0
	p.local_coords = true
	var proc: ParticleProcessMaterial = p.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	proc.emission_ring_axis = Vector3.UP
	proc.emission_ring_radius = 0.55
	proc.emission_ring_inner_radius = 0.35
	proc.emission_ring_height = 0.9
	proc.direction = Vector3.UP
	proc.spread = 12.0
	proc.initial_velocity_min = 0.7
	proc.initial_velocity_max = 1.5
	proc.gravity = Vector3.ZERO
	p.position.y = 0.6
	add_child(p)
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)


func face(point: Vector3) -> void:
	body.rotation.y = atan2(point.x - position.x, point.z - position.z)


func rod_tip() -> Vector3:
	return _tool.to_global(HeldTool.ROD_TIP) if _tool else position + Vector3(0, 1.4, 0)
