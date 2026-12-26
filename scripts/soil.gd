class_name Soil
extends Node3D
## One square of dug ground, and whatever is growing in it.
## A plant only grows while its soil is wet. One watering lasts for half of its growing time, and a dry
## plant simply waits: it never dies.

const SIZE := 1.2
const WATERINGS := 2.0  # how many times a plant needs watering before it's ripe
const PLANTS := {
	"carrot": {"gives": 3, "seed": "carrot_seed"},
	"potato": {"gives": 3, "seed": "potato_seed"},
	"pumpkin": {"gives": 2, "seed": "pumpkin_seed"},
}

static var _shapes := {}
static var _dry: Material
static var _wet: Material

var plant := ""  # "" when nothing is planted
var growth := 0.0  # 1 = ripe
var wet := 0.0  # 1 = just watered, 0 = dry
var _ground := MeshInstance3D.new()
var _leaves := MeshInstance3D.new()
var _fruit := MeshInstance3D.new()
var _drop := MeshInstance3D.new()  # a water drop above a thirsty plant
var _time := randf() * 5.0


func _ready() -> void:
	add_to_group("soil")
	if _dry == null:
		_dry = Make.mat(Color(0.55, 0.38, 0.24), 1.0)
		_wet = Make.mat(Color(0.30, 0.19, 0.12), 0.85)
		_shapes["ground"] = _ground_shape()
		_shapes["drop"] = _drop_shape()
		for kind: String in PLANTS:
			_shapes[kind] = Make.merged(_leaf_pieces(kind))
			_shapes[kind + "_fruit"] = Make.merged(_fruit_pieces(kind))
	_ground.mesh = _shapes["ground"]
	_drop.mesh = _shapes["drop"]
	_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: MeshInstance3D in [_ground, _leaves, _fruit, _drop]:
		add_child(part)
	_show()


func ripe() -> bool:
	return plant != "" and growth >= 1.0


func thirsty() -> bool:
	return plant != "" and growth < 1.0 and wet <= 0.0


func sow(kind: String) -> void:
	plant = kind
	growth = 0.0
	_show()


func water() -> void:
	wet = 1.0
	_show()


## Takes the plant away, whether it was picked, dug up or eaten.
func clear() -> void:
	plant = ""
	growth = 0.0
	_show()


func grow(delta: float) -> void:
	_time += delta
	if wet > 0.0:
		var all := Tuning.num("crop_grow")
		if plant != "" and growth < 1.0:
			growth = minf(growth + delta / all, 1.0)
		wet = maxf(wet - delta * WATERINGS / all, 0.0)
		# So the last drop of the last watering is always enough.
		if wet <= 0.0 and growth > 0.985:
			growth = 1.0
		_show()
	if _drop.visible:
		_drop.position.y = 0.95 + sin(_time * 2.5) * 0.07
		_drop.rotation.y = _time


func _show() -> void:
	_ground.material_override = _wet if wet > 0.0 else _dry
	_drop.visible = thirsty()
	_leaves.visible = plant != ""
	_fruit.visible = plant != "" and growth > 0.6
	if plant == "":
		return
	_leaves.mesh = _shapes[plant]
	_fruit.mesh = _shapes[plant + "_fruit"]
	_leaves.scale = Vector3.ONE * lerpf(0.25, 1.0, growth)
	_fruit.scale = Vector3.ONE * lerpf(0.35, 1.0, clampf((growth - 0.6) / 0.4, 0.0, 1.0))


## Three rounded ridges with a skirt below, so no gap shows on a slope.
func _ground_shape() -> ArrayMesh:
	var earth := Make.mat(Color.WHITE)
	var out: Array = [[Make.box(Vector3(SIZE, 0.36, SIZE)), earth, Vector3(0, -0.14, 0)]]
	for i in 3:
		out.append([Make.capsule(0.17, SIZE - 0.04), earth, Vector3((i - 1) * 0.39, 0.03, 0), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.6)])
	return Make.merged(out)


func _drop_shape() -> ArrayMesh:
	var blue := Make.mat(Color(0.35, 0.72, 1.0))
	blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return Make.merged([[Make.sphere(0.11, 12), blue, Vector3.ZERO], [Make.cylinder(0.0, 0.1, 0.2, 12), blue, Vector3(0, 0.13, 0)]])


func _leaf_pieces(kind: String) -> Array:
	var out: Array = []
	match kind:
		"carrot":
			var green := Make.mat(Color(0.36, 0.66, 0.24))
			for spot: Vector2 in _carrots():
				for k in 5:
					var a := k * TAU / 5.0 + spot.x
					var lean := Basis(Vector3(cos(a), 0, sin(a)), 0.45)
					out.append([Make.cylinder(0.05, 0.018, 0.42, 5), green, Vector3(spot.x, 0.14, spot.y) + lean * Vector3(0, 0.2, 0), lean])
		"potato":
			var green := Make.mat(Color(0.22, 0.48, 0.20))
			var white := Make.mat(Color(0.96, 0.94, 0.98))
			for i in 9:
				var a := i * 2.4
				var d := 0.08 + i * 0.038
				out.append([Make.sphere(0.17, 8), green, Vector3(cos(a) * d, 0.22 + (i % 3) * 0.09, sin(a) * d), Vector3(0.3, a, 0), Vector3(1.0, 0.7, 1.2)])
			for i in 4:
				var a := i * 1.7 + 0.5
				out.append([Make.sphere(0.05, 7), white, Vector3(cos(a) * 0.2, 0.52, sin(a) * 0.2)])
		"pumpkin":
			var green := Make.mat(Color(0.28, 0.54, 0.20))
			for i in 7:
				var a := i * TAU / 7.0 + 0.3
				var d := 0.42 if i % 2 == 0 else 0.26
				out.append([Make.sphere(0.2, 8), green, Vector3(cos(a) * d, 0.24, sin(a) * d), Vector3(0.25 * sin(a), 0, -0.25 * cos(a)), Vector3(1.0, 0.18, 1.0)])
				out.append([Make.cylinder(0.018, 0.025, 0.22, 5), green, Vector3(cos(a) * d, 0.13, sin(a) * d)])
	return out


func _carrots() -> Array[Vector2]:
	return [Vector2(-0.38, -0.28), Vector2(0.0, 0.05), Vector2(0.38, -0.2), Vector2(-0.36, 0.34), Vector2(0.36, 0.36)]


func _fruit_pieces(kind: String) -> Array:
	var out: Array = []
	match kind:
		"carrot":
			for spot in _carrots():
				out.append([Make.cylinder(0.085, 0.05, 0.16, 9), Make.mat(Color(0.98, 0.50, 0.10)), Vector3(spot.x, 0.15, spot.y)])
		"potato":
			for i in 5:
				var a := i * TAU / 5.0 + 0.4
				out.append([Make.sphere(0.11, 9), Make.mat(Color(0.82, 0.64, 0.38)), Vector3(cos(a) * 0.44, 0.15, sin(a) * 0.44), Vector3(0, a, 0), Vector3(1.4, 0.85, 1.0)])
		"pumpkin":
			out.append_array(HeldTool.pumpkin_pieces(0.27, Color(0.96, 0.47, 0.10), Vector3(-0.2, 0.32, 0.18)))
			out.append_array(HeldTool.pumpkin_pieces(0.21, Color(0.92, 0.52, 0.14), Vector3(0.28, 0.27, -0.2)))
	return out
