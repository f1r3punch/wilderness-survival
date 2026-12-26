class_name Torch
extends Node3D
## A burning torch standing in the ground. It burns down and is gone. The one in the camper's hand is an
## ordinary held item with a fire() on it, and its wear is the seconds it has burned.
## Wolves are afraid of both: see WolfPack.

const FLAME := Vector3(0, 0.45, 0)  # the top of the torch, from where it's held
const HOLE := 0.24  # how deep it's stuck in
const SCARES := 8.0  # metres; wolves won't come this close to one

var wear := 0.0  # seconds burned
var _fire: Node3D


func _ready() -> void:
	var stick := HeldTool.build("torch")
	stick.position.y = 0.3 + 0.55 - HOLE
	stick.rotation = Vector3(0.07, 0, 0.05)
	stick.scale = Vector3(1.25, 1.55, 1.25)
	add_child(stick)
	_fire = fire()
	stick.add_child(_fire)
	_fire.scale = Vector3(1 / 1.25, 1 / 1.55, 1 / 1.25) * 1.25


func _process(delta: float) -> void:
	wear += delta
	(_fire as Fire).left = 1.0 - wear / Items.uses("torch")


func burnt_out() -> bool:
	return wear >= Items.uses("torch")


static func fire() -> Fire:
	return Fire.new()


## The flame, its sparks and smoke, and the light it throws.
class Fire extends Node3D:
	const BRIGHT := 4.6
	var left := 1.0  # how much torch there is, 1 to 0: it burns low at the end
	var _light := OmniLight3D.new()
	var _tongues: Array[GPUParticles3D] = []
	var _time := randf() * 9.0
	var _lit := 0.0
	var _was := Vector3.INF
	var _lean := Vector3.ZERO  # blown back when it's carried along

	func _ready() -> void:
		position = Torch.FLAME
		_flame(20, 0.55, 0.30, [Color(1.0, 0.62, 0.16, 0.0), Color(1.0, 0.52, 0.10, 0.65), Color(1.0, 0.26, 0.03, 0.45), Color(0.6, 0.05, 0.0, 0.0)], 0.045, 0.75, 6.0)
		_flame(12, 0.38, 0.18, [Color(1.0, 0.95, 0.6, 0.0), Color(1.0, 0.88, 0.45, 0.9), Color(1.0, 0.55, 0.12, 0.0)], 0.025, 0.65, 4.0)
		for p in _tongues:
			p.local_coords = true  # the flame goes where the torch goes; sparks and smoke stay behind
		_flame(7, 1.3, 0.035, [Color(1.0, 0.85, 0.4, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(1.0, 0.2, 0.0, 0.0)], 0.05, 1.1, 24.0)
		var smoke := Make.particles(8, 1.8, 0.30, PackedColorArray([Color(0.3, 0.27, 0.27, 0.0), Color(0.36, 0.33, 0.33, 0.13), Color(0.5, 0.5, 0.52, 0.0)]), false)
		_drift(smoke, 0.03, 0.8, 10.0)
		smoke.position.y = 0.35
		add_child(smoke)
		_light.position.y = 0.25
		_light.light_color = Color(1.0, 0.55, 0.24)
		_light.omni_range = 12.5
		_light.omni_attenuation = 1.15
		_light.light_energy = 0.0
		add_child(_light)

	func _flame(amount: int, life: float, size: float, colors: Array, wide: float, speed: float, spread: float) -> void:
		var p := Make.particles(amount, life, size, PackedColorArray(colors))
		_drift(p, wide, speed, spread)
		add_child(p)
		_tongues.append(p)

	func _drift(p: GPUParticles3D, wide: float, speed: float, spread: float) -> void:
		p.local_coords = false
		p.preprocess = 0.0
		var proc: ParticleProcessMaterial = p.process_material
		proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		proc.emission_sphere_radius = wide
		proc.direction = Vector3.UP
		proc.spread = spread
		proc.initial_velocity_min = speed * 0.6
		proc.initial_velocity_max = speed
		proc.gravity = Vector3(0, 0.8, 0)
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.7))
		grow.add_point(Vector2(0.25, 1.0))
		grow.add_point(Vector2(1, 0.25))
		var shape := CurveTexture.new()
		shape.curve = grow
		proc.scale_curve = shape

	func _process(delta: float) -> void:
		_time += delta
		_lit = minf(_lit + delta * 3.0, 1.0)
		# Fire always burns upward, however the torch is held.
		if _was != Vector3.INF and delta > 0.0:
			_lean = _lean.lerp(((_was - global_position) / delta * 0.16).limit_length(0.9), 1.0 - exp(-8.0 * delta))
		_was = global_position
		global_basis = Basis(Quaternion(Vector3.UP, (Vector3.UP + _lean * Vector3(1, 0, 1)).normalized())) * Basis.from_scale(global_basis.get_scale())
		var low := smoothstep(0.0, 0.12, left)  # the last bit burns low and stutters
		var stutter := 1.0 if low > 0.98 else 0.75 + 0.25 * sin(_time * 19.0) * sin(_time * 7.3)
		for p in _tongues:
			p.amount_ratio = lerpf(0.25, 1.0, low)
		_light.light_energy = BRIGHT * _lit * lerpf(0.3, 1.0, low) * stutter * (1.0 + sin(_time * 12.0) * 0.06 + sin(_time * 27.0 + 1.0) * 0.045 + sin(_time * 5.1) * 0.04)
