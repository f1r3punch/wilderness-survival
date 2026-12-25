class_name Campfire
extends Node3D
## The starting camp: stone ring, logs, flames, smoke, flickering light and two log seats.

var _light := OmniLight3D.new()
var _time := 0.0


func _ready() -> void:
	var stone := Make.mat(Color(0.45, 0.43, 0.42))
	var bark := Make.mat(Color(0.36, 0.21, 0.11))
	var cut := Make.mat(Color(0.72, 0.52, 0.30))
	for i in 11:
		var a := i * TAU / 11.0
		Make.part(self, Make.rock(i + 40, 0.19), stone, Vector3(cos(a) * 0.78, 0.08, sin(a) * 0.78))
	for i in 5:
		var pivot := Node3D.new()
		pivot.rotation.y = i * TAU / 5.0
		add_child(pivot)
		Make.part(pivot, Make.cylinder(0.08, 0.1, 0.85), bark, Vector3(0, 0.3, 0.2), Vector3(-0.85, 0, 0))

	for seat in [[Vector3(2.1, 0.22, 0.3), 1.45], [Vector3(-0.3, 0.22, -2.1), 0.12]]:
		var log_node := Node3D.new()
		log_node.position = seat[0]
		log_node.rotation.y = seat[1]
		add_child(log_node)
		Make.part(log_node, Make.cylinder(0.25, 0.25, 1.7, 12), bark, Vector3.ZERO, Vector3(0, 0, PI / 2))
		for side in [-0.86, 0.86]:
			Make.part(log_node, Make.cylinder(0.2, 0.2, 0.03, 12), cut, Vector3(side, 0, 0), Vector3(0, 0, PI / 2))
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.7, 0.6, 0.5)
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		log_node.add_child(body)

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

	_light.position = Vector3(0, 1.1, 0)
	_light.light_color = Color(1.0, 0.58, 0.22)
	_light.omni_range = 11.0
	_light.shadow_enabled = true
	add_child(_light)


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


func _process(delta: float) -> void:
	_time += delta
	_light.light_energy = 2.6 + sin(_time * 11.0) * 0.25 + sin(_time * 23.0 + 1.0) * 0.15
