class_name CompostWorks
extends Node3D
## The inside of a compost bin: a heap that grows as it fills, wavy green smells that rise from it, and flies.

const WISPS := 4
const FLIES := 5

var bin: Structure
var heap := MeshInstance3D.new()
var smell := 0.0  # how strong, 0 to 1
var _full := 0.0
var _time := randf() * 9.0
var _wisps: Array[MeshInstance3D] = []
var _flies := MultiMeshInstance3D.new()
var _faded := false


func _ready() -> void:
	heap.mesh = HeldTool.mesh("compost_heap")
	add_child(heap)
	var ribbon := QuadMesh.new()
	ribbon.size = Vector2(0.30, 1.15)
	ribbon.subdivide_depth = 18
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/smell.gdshader")
	for i in WISPS:
		var wisp := MeshInstance3D.new()
		wisp.mesh = ribbon
		wisp.material_override = paint
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wisp.position = Vector3(-0.30 + i * 0.20, 0, [0.12, -0.18, 0.16, -0.10][i])
		wisp.set_instance_shader_parameter("beat", i * 1.7)
		wisp.scale = Vector3.ONE * [0.85, 1.1, 1.0, 0.8][i]
		add_child(wisp)
		_wisps.append(wisp)
	var body := SphereMesh.new()
	body.radius = 0.021
	body.height = 0.034
	body.radial_segments = 6
	body.rings = 3
	body.material = Make.mat(Color(0.07, 0.07, 0.08), 0.4)
	_flies.multimesh = MultiMesh.new()
	_flies.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_flies.multimesh.mesh = body
	_flies.multimesh.instance_count = FLIES
	_flies.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	add_child(_flies)
	_full = _filled()
	smell = 0.0 if bin.is_empty() else 1.0
	_show()


## How full it is, from 0 to 1. A little already covers the floor of it.
func _filled() -> float:
	var many := 0
	for s in bin.items:
		many += int(s.get("count", 0))
	return 0.0 if many == 0 else clampf(0.25 + many / 30.0, 0.0, 1.0)


func _process(delta: float) -> void:
	_time += delta
	_full = lerpf(_full, _filled(), 1.0 - exp(-3.0 * delta))
	smell = move_toward(smell, 0.0 if bin.is_empty() else 1.0, delta * 0.8)
	_show()
	if bin.faded != _faded:
		_faded = bin.faded
		Make.fade(heap, _faded, 0.2)


func _show() -> void:
	heap.visible = _full > 0.02
	heap.position.y = 0.02 + 0.50 * _full
	for wisp in _wisps:
		wisp.visible = smell > 0.01
		wisp.position.y = heap.position.y + 0.72 * wisp.scale.y
		wisp.set_instance_shader_parameter("strength", smell)
	_flies.visible = smell > 0.5
	if _flies.visible:
		for i in FLIES:
			var t := _time * (1.5 + i * 0.23) + i * 2.1
			var at := Vector3(sin(t) * (0.30 + 0.05 * i) + 0.05 * sin(t * 5.3), heap.position.y + 0.32 + 0.13 * sin(t * 1.7 + i) + 0.03 * sin(t * 9.0), cos(t * 0.83 + i) * 0.30)
			_flies.multimesh.set_instance_transform(i, Transform3D(Basis(), at))
