class_name StoveWorks
extends Node3D
## Everything on a stove that moves: the fire, the glow, the oven door that swings open, the lid that rattles, steam and
## chimney smoke. The stone, the iron top, the door and the lid are from Blender: tools/blender/make_kitchen.py.

const FIRE := Vector3(-0.31, 0.12, 0.20)
const OVEN := Vector3(0.28, 0.33, 0.20)
const HINGE := Vector3(0.28, 0.287, 0.452)
const POT := Vector3(-0.33, 1.082, 0.12)
const PAN := Vector3(0.27, 0.93, 0.12)
const SERVED := Vector3(-0.02, 0.96, 0.27)  # on the iron top, for what isn't baked
const FLUE := Vector3(0.0, 1.98, -0.285)
const ON_TOP: Array[String] = ["herb_tea", "stew"]

var stove: Structure
var door := MeshInstance3D.new()
var lid := MeshInstance3D.new()
var _hinge := Node3D.new()
var _dish: Node3D
var _shown := ""
var _heat := 0.0  # how well the fire burns, 0 to 1
var _busy := 0.0  # 1 while something cooks
var _time := randf() * 5.0
var _peek := 0.0  # seconds the door still stays open after something was put in
var _swing := 0.0
var _swing_speed := 0.0
var _waiting := 0
var _faded := false
var _embers: StandardMaterial3D
var _inside: StandardMaterial3D
var _glow := OmniLight3D.new()
var _flame: GPUParticles3D
var _sparks: GPUParticles3D
var _steam: GPUParticles3D
var _fry: GPUParticles3D
var _smoke: GPUParticles3D


func _ready() -> void:
	_waiting = stove.pot.waiting.size()
	_hinge.position = HINGE
	add_child(_hinge)
	door.mesh = HeldTool.mesh("stove_door")
	_hinge.add_child(door)
	lid.mesh = HeldTool.mesh("stove_lid")
	add_child(lid)
	_embers = _hot(Color(0.10, 0.06, 0.05), Color(1.0, 0.34, 0.06))
	for i in 6:
		Make.part(self, Make.rock(i + 2, 0.055), _embers, FIRE + Vector3(-0.11 + i * 0.045, -0.035, 0.02 + 0.04 * (i % 2)))
	_inside = _hot(Color(0.09, 0.06, 0.05), Color(1.0, 0.42, 0.10))
	Make.part(self, Make.box(Vector3(0.012, 0.28, 0.44)), _inside, Vector3(0.28, 0.45, -0.135), Vector3(0, PI / 2.0, 0))
	_flame = Make.particles(18, 0.5, 0.26, PackedColorArray([Color(1.0, 0.70, 0.22, 0.0), Color(1.0, 0.56, 0.12, 0.75), Color(1.0, 0.28, 0.04, 0.5), Color(0.6, 0.05, 0.0, 0.0)]))
	stove._rise(_flame, 0.10, 0.36, Vector3.ZERO)
	_sparks = Make.particles(5, 0.8, 0.028, PackedColorArray([Color(1.0, 0.8, 0.4, 0.0), Color(1.0, 0.66, 0.24, 1.0), Color(1.0, 0.3, 0.05, 0.0)]))
	stove._rise(_sparks, 0.10, 0.42, Vector3.ZERO)
	_steam = Make.particles(14, 1.7, 0.26, PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0)]), false)
	stove._rise(_steam, 0.09, 0.42, Vector3.ZERO)
	_fry = Make.particles(9, 0.9, 0.15, PackedColorArray([Color(1, 0.97, 0.9, 0.0), Color(1, 0.97, 0.9, 0.30), Color(1, 1, 1, 0.0)]), false)
	stove._rise(_fry, 0.07, 0.34, Vector3.ZERO)
	_smoke = Make.particles(16, 2.6, 0.55, PackedColorArray([Color(0.62, 0.60, 0.60, 0.0), Color(0.66, 0.64, 0.64, 0.34), Color(0.78, 0.77, 0.78, 0.16), Color(0.85, 0.85, 0.86, 0.0)]), false)
	stove._rise(_smoke, 0.05, 0.50, Vector3.ZERO)
	var places := {_flame: FIRE, _sparks: FIRE + Vector3(0, 0.08, 0), _steam: POT + Vector3(0, 0.05, 0), _fry: PAN, _smoke: FLUE}
	for p: GPUParticles3D in places:
		p.reparent(self, false)
		p.position = places[p]
	_glow.light_color = Color(1.0, 0.56, 0.24)
	_glow.omni_range = 4.6
	_glow.position = Vector3(-0.20, 0.42, 0.72)
	add_child(_glow)
	_rest(0.0)


func _hot(cold: Color, bright: Color) -> StandardMaterial3D:
	var m := Make.mat(cold)
	m.emission_enabled = true
	m.emission = bright
	m.emission_energy_multiplier = 0.0
	return m


func _process(delta: float) -> void:
	_time += delta
	stove.fuel = maxf(stove.fuel - Campfire.BURN_PER_SECOND * Tuning.num("fire_burn") * delta, 0.0)
	var lit := stove.lit()
	var pot := stove.pot
	var cooking := lit and not pot.waiting.is_empty()
	_heat = lerpf(_heat, minf(0.45 + stove.fuel / 60.0, 1.0) if lit else 0.0, 1.0 - exp(-3.0 * delta))
	_busy = move_toward(_busy, 1.0 if cooking else 0.0, delta * 2.5)
	for each: Array in [[_flame, lit], [_sparks, lit], [_smoke, lit], [_steam, cooking], [_fry, cooking]]:
		if each[0].emitting != each[1]:
			each[0].emitting = each[1]
	_flame.amount_ratio = 1.0 if stove.fuel > 25.0 else 0.5
	_smoke.amount_ratio = 1.0 if cooking else 0.45
	var tall := stove.flue != null and stove.flue.top > 0.0
	_smoke.position = Vector3(FLUE.x, stove.flue.top, FLUE.z) if tall else FLUE
	_smoke.visible = not tall or stove.flue.smokes()
	var flicker := 1.0 + 0.16 * sin(_time * 11.0) + 0.11 * sin(_time * 17.3)
	_glow.visible = _heat > 0.02
	_glow.light_energy = _heat * (1.5 + 0.7 * clampf(_swing, 0.0, 1.0)) * flicker
	_embers.emission_energy_multiplier = _heat * 2.6 * flicker
	_inside.emission_energy_multiplier = _heat * 1.5 * flicker

	# Something new goes in: the door opens for it and shuts again. When it's done the door stays open, so you can see it.
	if pot.waiting.size() > _waiting:
		_peek = 0.9
	_waiting = pot.waiting.size()
	_peek = maxf(_peek - delta, 0.0)
	_show_dish()
	var open := _peek > 0.0 or (not pot.ready.is_empty() and pot.ready.keys().any(func(id: String) -> bool: return not id in ON_TOP))
	_swing_speed += ((1.0 if open else 0.0) - _swing) * 90.0 * delta
	_swing_speed *= exp(-9.0 * delta)
	_swing += _swing_speed * delta
	if _swing < 0.0:  # it claps against the frame
		_swing = 0.0
		_swing_speed *= -0.25
	_hinge.rotation.x = _swing * 1.32
	_rest(_busy)
	if stove.faded != _faded:
		_faded = stove.faded
		Make.fade(door, _faded, 0.2)
		Make.fade(lid, _faded, 0.2)


## The lid leans on the pot while nothing cooks. Over the heat it lies on it, hopping as the steam pushes it up.
func _rest(work: float) -> void:
	var hop := pow(maxf(sin(_time * 9.0) * sin(_time * 2.3 + 1.0), 0.0), 2.0) * work
	lid.position = POT + Vector3(-0.075, 0.035, 0).lerp(Vector3(0, 0.006, 0), work) + Vector3(0, hop * 0.022, 0)
	lid.rotation = Vector3(sin(_time * 31.0) * 0.05 * hop, 0, lerpf(0.42, 0.0, work) + hop * 0.10 * sin(_time * 23.0))


## What is cooking or done, in the oven or up on the iron.
func _show_dish() -> void:
	var id: String = "" if stove.pot.is_empty() else stove.pot.ready.keys()[0] if not stove.pot.ready.is_empty() else stove.pot.waiting[0]
	if id in ON_TOP and stove.pot.ready.is_empty():
		id = ""  # still in the pot
	if id == _shown:
		return
	_shown = id
	if _dish:
		_dish.queue_free()
		_dish = null
	if id == "":
		return
	_dish = HeldTool.build(id) if Items.is_modelled(id) else HeldTool.build_food(id)
	_dish.position = SERVED if id in ON_TOP else OVEN
	_dish.scale = Vector3.ONE * 1.35
	add_child(_dish)
	if not Items.is_modelled(id):
		_dish.position = (SERVED if id in ON_TOP else OVEN) + Vector3(0, 0.05, 0)
