class_name Campfire
extends Node3D
## The starting camp: stone ring, logs, flames, smoke, flickering light and two log seats.
## It burns wood, and goes out when the wood runs out.

const BURN_PER_SECOND := 100.0 / 480.0  # a full fire lasts eight minutes
const PER_LOG := 25.0
const SEATS := [[Vector3(2.1, 0.22, 0.3), 1.45], [Vector3(-0.3, 0.22, -2.1), 0.12]]  # the logs to sit on: where, and which way they lie

var fuel := 60.0  # 0 to 100
var pot := Cooker.new()  # the food on it
var _food := Node3D.new()
var _food_shown := ""
var _flames: Array[GPUParticles3D] = []
var _smoke: GPUParticles3D
var _glow := 1.0

var _light := OmniLight3D.new()
var _time := 0.0


func _ready() -> void:
	var stone := Make.stone(Color(0.47, 0.45, 0.44))
	for i in 11:
		var a := i * TAU / 11.0
		var wide := 0.19 + 0.022 * sin(i * 2.3)
		Make.part(self, Make.rock(i + 40, wide), stone, Vector3(cos(a) * 0.78, 0.07, sin(a) * 0.78), Vector3(0, i * 1.9, 0), Vector3(1.05, 0.82, 1.0))
	for i in 7:  # and small ones pushed in between
		var a := i * TAU / 7.0 + 0.4
		Make.part(self, Make.rock(i + 3, 0.075), stone, Vector3(cos(a) * 0.95, 0.03, sin(a) * 0.95), Vector3(0, i, 0))
	Make.part(self, Make.sphere(0.62, 16), Make.mat(Color(0.12, 0.10, 0.10), 1.0), Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.0, 0.10, 1.0))  # ash
	_add_model("fire", Transform3D.IDENTITY)
	for i in SEATS.size():
		_add_model("seat%d" % i, Transform3D(Basis(Vector3.UP, SEATS[i][1]), SEATS[i][0]))

	Make.bundle(self, "camp", true)

	var fire_shape := CylinderShape3D.new()
	fire_shape.radius = 0.8
	fire_shape.height = 1.5
	Make.solid(self, fire_shape, Vector3(0, 0.7, 0))

	_fire(30, 0.8, 0.5, PackedColorArray([
			Color(1.0, 0.55, 0.1, 0.55), Color(1.0, 0.28, 0.03, 0.5), Color(0.6, 0.06, 0.0, 0.0)]),
			0.22, 0.9, 1.5, 0.25)
	_fire(24, 1.8, 0.09, PackedColorArray([
			Color(1.0, 0.85, 0.35, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(1.0, 0.2, 0.0, 0.0)]),
			0.2, 0.8, 1.9, 0.6)
	var smoke := Make.particles(22, 4.5, 0.9, PackedColorArray([
			Color(0.5, 0.45, 0.45, 0.0), Color(0.5, 0.47, 0.47, 0.20), Color(0.6, 0.6, 0.65, 0.0)]), false)
	var proc: ParticleProcessMaterial = smoke.process_material
	proc.direction = Vector3(0.15, 1, 0)
	proc.spread = 10.0
	proc.initial_velocity_min = 0.6
	proc.initial_velocity_max = 0.9
	proc.gravity = Vector3(0.05, 0.02, 0)
	smoke.position.y = 1.3
	add_child(smoke)
	_smoke = smoke

	add_child(_food)

	_light.position = Vector3(0, 1.1, 0)
	_light.light_color = Color(1.0, 0.58, 0.22)
	_light.omni_range = 11.0
	_light.shadow_enabled = true
	add_child(_light)


func _add_model(name_: String, where: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Make.dressed("logs", name_, Campfire.wood_look())
	mi.transform = where
	add_child(mi)


## What bark, a sawn end and painted things such as mushrooms are made of.
static func wood_look() -> Dictionary:
	return {"bark": Make.surface("bark", Color(0.44, 0.30, 0.20)), "rings": Make.surface("rings", Color(0.70, 0.56, 0.40)), "paint": Make.painted()}


func _fire(amount: int, life: float, size: float, colors: PackedColorArray, radius: float,
		speed_min: float, speed_max: float, wobble: float) -> void:
	var p := Make.particles(amount, life, size, colors)
	var proc: ParticleProcessMaterial = p.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = radius
	proc.direction = Vector3.UP
	proc.spread = 8.0 + wobble * 30.0
	proc.initial_velocity_min = speed_min * 0.6
	proc.initial_velocity_max = speed_max * 0.8
	proc.gravity = Vector3(0, 0.5, 0)
	p.position.y = 0.3
	add_child(p)
	_flames.append(p)


func _process(delta: float) -> void:
	_time += delta
	_show_food()
	fuel = maxf(fuel - BURN_PER_SECOND * Tuning.num("fire_burn") * delta, 0.0)
	_glow = lerpf(_glow, strength(), 1.0 - exp(-3.0 * delta))
	for p in _flames:
		p.emitting = lit()
		p.amount_ratio = clampf(strength(), 0.05, 1.0)
	_smoke.amount_ratio = 1.0 if lit() else 0.3
	_light.light_energy = (2.6 + sin(_time * 11.0) * 0.25 + sin(_time * 23.0 + 1.0) * 0.15) * _glow


## Everything cooking or ready sits on the ring of stones, raw until it's done.
func _show_food() -> void:
	var now := str(pot.ready, pot.waiting)
	if now == _food_shown:
		return
	_food_shown = now
	for old in _food.get_children():
		old.queue_free()
	var all: Array[String] = []
	for id: String in pot.ready:
		for i in int(pot.ready[id]):
			all.append(id)
	all.append_array(pot.waiting.map(Items.raw_of))
	for i in mini(all.size(), Cooker.MOST):
		var a := i * TAU / 11.0 + 1.2
		var bite := HeldTool.build_food(all[i])
		bite.position = Vector3(cos(a) * 0.78, 0.31, sin(a) * 0.78)
		bite.rotation.y = -a
		bite.scale = Vector3.ONE * 1.15
		_food.add_child(bite)


## How high she stands here when she steps over one of the logs, or -INF beside them.
func log_top(x: float, z: float) -> float:
	for seat: Array in SEATS:
		var from := Vector3(x - position.x - seat[0].x, 0, z - position.z - seat[0].z).rotated(Vector3.UP, -seat[1])
		if absf(from.x) < 1.0 and absf(from.z) < 0.5:
			return position.y + (seat[0].y + 0.25) * smoothstep(0.5, 0.15, absf(from.z)) * smoothstep(1.0, 0.8, absf(from.x))
	return -INF


## The place on a log beside someone standing here, with which way to look (into the fire), or nothing.
func seat_near(here: Vector3) -> Array:
	for seat: Array in SEATS:
		var middle: Vector3 = position + seat[0] * Vector3(1, 0, 1)
		var along := Vector3.RIGHT.rotated(Vector3.UP, seat[1])
		var from := (here - middle) * Vector3(1, 0, 1)
		var spot := middle + along * clampf(from.dot(along), -0.5, 0.5)
		if (here - spot).slide(Vector3.UP).length() < 1.2:
			return [spot, atan2(position.x - spot.x, position.z - spot.z)]
	return []


func lit() -> bool:
	return fuel > 0.0


## How big the fire is: full size above half fuel, low flames near the end, 0 when out.
func strength() -> float:
	return lerpf(0.35, 1.0, clampf(fuel / 50.0, 0.0, 1.0)) if lit() else 0.0


## False if there's no room for another log.
func add_log() -> bool:
	if fuel > 100.0 - PER_LOG * 0.5:
		return false
	fuel = minf(fuel + PER_LOG, 100.0)
	return true
