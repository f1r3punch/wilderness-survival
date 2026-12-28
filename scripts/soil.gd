class_name Soil
extends Node3D
## One square of plowed ground, and whatever is growing in it. Squares click together into a field
## on ground that has been levelled, the way floors do.
## A plant only grows while its soil is wet. One watering lasts for half of its growing time, and a dry
## plant simply waits: it never dies.

const SIZE := 1.25  # squares touch, so a field has no gaps
const FURROWS := 4
const WATERINGS := 2.0  # how many times a plant needs watering before it's ripe
const PLANTS := {
	"carrot": {"gives": 3, "seed": "carrot_seed"},
	"potato": {"gives": 3, "seed": "potato_seed"},
	"pumpkin": {"gives": 2, "seed": "pumpkin_seed"},
	"cotton": {"gives": 4, "seed": "cotton_seed"},
}

static var _shapes := {}
static var _dry: Material
static var _wet: Material
static var winter := false  # nothing grows then; set by Weather

var plant := ""  # "" when nothing is planted
var growth := 0.0  # 1 = ripe
var fed := false  # compost has been spread on it, for what grows there now
var wet := 0.0  # 1 = just watered, 0 = dry
var mask := -1  # which sides have more soil next to them: +x, -x, +z, -z
var _ground := MeshInstance3D.new()
var _leaves := MeshInstance3D.new()
var _fruit := MeshInstance3D.new()
var _drop := MeshInstance3D.new()  # a water drop above a thirsty plant
var _food := MeshInstance3D.new()  # the compost lying on it
var _motes: GPUParticles3D  # and the little green sparkles while it helps
var _time := randf() * 5.0


func _ready() -> void:
	add_to_group("soil")
	if _dry == null:
		_dry = _earth(Color.WHITE, 1.0)
		_wet = _earth(Color(0.62, 0.58, 0.56), 0.75)
		_shapes["drop"] = _drop_shape()
		for kind: String in PLANTS:
			if kind == "cotton":  # from Blender
				_shapes[kind] = HeldTool.mesh("cotton_plant")
				_shapes[kind + "_fruit"] = HeldTool.mesh("cotton_bolls")
				continue
			_shapes[kind] = Make.merged(_leaf_pieces(kind))
			_shapes[kind + "_fruit"] = Make.merged(_fruit_pieces(kind))
	join(maxi(mask, 0))
	_drop.mesh = _shapes["drop"]
	_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: MeshInstance3D in [_ground, _leaves, _fruit, _drop, _food]:
		add_child(part)
	_food.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_show()


func ripe() -> bool:
	return plant != "" and growth >= 1.0


func thirsty() -> bool:
	return plant != "" and growth < 1.0 and wet <= 0.0 and not winter


func sow(kind: String) -> void:
	plant = kind
	growth = 0.0
	_show()


## Spreads compost on it: what grows here now grows faster, until it's picked.
func feed() -> void:
	fed = true
	_show()


func hungry() -> bool:
	return plant != "" and growth < 1.0 and not fed


func water() -> void:
	wet = 1.0
	_show()


## Takes the plant away, whether it was picked, dug up or eaten.
func clear() -> void:
	plant = ""
	growth = 0.0
	fed = false
	_show()


func grow(delta: float) -> void:
	_time += delta
	if _drop.visible != thirsty():
		_drop.visible = thirsty()
	if wet > 0.0 and not winter:
		var all := Tuning.num("crop_grow")
		if plant != "" and growth < 1.0:
			growth = minf(growth + delta / all * (Tuning.num("compost_boost") if fed else 1.0), 1.0)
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
	_food.visible = fed
	if fed and _food.mesh == null:
		_food.mesh = HeldTool.mesh("compost_spread")
	var helping := fed and wet > 0.0 and growth < 1.0 and not winter
	if helping and _motes == null:
		_motes = Make.particles(7, 1.8, 0.055, PackedColorArray([Color(0.7, 1.0, 0.4, 0.0), Color(0.72, 1.0, 0.42, 0.85), Color(0.9, 1.0, 0.6, 0.0)]))
		var rise: ParticleProcessMaterial = _motes.process_material
		rise.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		rise.emission_box_extents = Vector3(0.5, 0.03, 0.5)
		rise.direction = Vector3.UP
		rise.spread = 14.0
		rise.gravity = Vector3.ZERO
		rise.initial_velocity_min = 0.20
		rise.initial_velocity_max = 0.42
		_motes.position.y = 0.15
		add_child(_motes)
	if _motes and _motes.emitting != helping:
		_motes.emitting = helping
	_leaves.visible = plant != ""
	_fruit.visible = plant != "" and growth > 0.6
	if plant == "":
		return
	_leaves.mesh = _shapes[plant]
	_fruit.mesh = _shapes[plant + "_fruit"]
	_leaves.scale = Vector3.ONE * lerpf(0.25, 1.0, growth)
	# Cotton bursts open where it hangs; the others swell up from the ground.
	var ripeness := clampf((growth - 0.6) / 0.4, 0.0, 1.0)
	_fruit.scale = _leaves.scale if plant == "cotton" else Vector3.ONE * lerpf(0.35, 1.0, ripeness)
	if plant == "cotton":
		_fruit.visible = growth > 0.8


static func _earth(tint: Color, roughness: float) -> StandardMaterial3D:
	var m := Make.mat(tint, roughness)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


## Where this spot is, seen from the square: x across the furrows, y along them.
func inside(p: Vector3) -> Vector2:
	var d := (p - position).rotated(Vector3.UP, -rotation.y)
	return Vector2(d.x, d.z)


## Picks the ground for the neighbours it has: open edges crumble into the grass, joined ones don't.
func join(sides: int) -> void:
	mask = sides
	if not _shapes.has(sides):
		_shapes[sides] = _plowed(sides)
	_ground.mesh = _shapes[sides]


## Plowed earth: ridges and furrows with lumps in them.
static func _plowed(sides: int) -> ArrayMesh:
	const ACROSS := 32
	const ALONG := 16
	var half := SIZE / 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var points: Array[Vector3] = []
	var colors: PackedColorArray = []
	for j in ALONG + 1:
		for i in ACROSS + 1:
			var x := -half + SIZE * i / ACROSS
			var z := -half + SIZE * j / ALONG
			var ridge := pow(0.5 - 0.5 * cos(TAU * FURROWS * i / float(ACROSS)), 0.75)
			var y := 0.015 + 0.085 * ridge
			var shade := rng.randf_range(-0.04, 0.04)
			# Lumps, but never on the edges, which have to meet the square next door.
			var rim := i == 0 or i == ACROSS or j == 0 or j == ALONG
			if not rim:
				y += rng.randf_range(-0.012, 0.016)
			# How near to an edge with grass beyond it (1 = not at all).
			var fade := 1.0
			for side: Array in [[1, half - x], [2, x + half], [4, half - z], [8, z + half]]:
				if sides & int(side[0]) == 0:
					fade = minf(fade, smoothstep(0.0, 0.17, side[1]))
			y = lerpf(-0.03, y, fade)
			if fade < 0.5:
				x += rng.randf_range(-0.05, 0.05)
				z += rng.randf_range(-0.05, 0.05)
			var c := Color(0.27, 0.16, 0.09).lerp(Color(0.52, 0.35, 0.21), ridge)
			c = c.lerp(Color(0.45, 0.36, 0.18), 1.0 - fade)
			points.append(Vector3(x, y, z))
			colors.append(Color(c.r + shade, c.g + shade * 0.8, c.b + shade * 0.6))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # faceted, like clods
	var row := ACROSS + 1
	for j in ALONG:
		for i in ACROSS:
			var a := j * row + i
			for k: int in [a, a + 1, a + row, a + 1, a + row + 1, a + row]:
				st.set_color(colors[k])
				st.add_vertex(points[k])
	# A scatter of clods turned up by the hoe.
	var clod := Make.rock(5, 0.3).surface_get_arrays(0)
	var corners: PackedVector3Array = clod[Mesh.ARRAY_VERTEX]
	var shape: Array[Vector3] = []  # corner by corner, three to a face
	for i: int in clod[Mesh.ARRAY_INDEX]:
		shape.append(corners[i] / 0.3)
	for n in 16:
		var at := Vector3(rng.randf_range(-half + 0.14, half - 0.14), 0.05, rng.randf_range(-half + 0.14, half - 0.14))
		var size := rng.randf_range(0.022, 0.048)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		var tone := Color(0.46, 0.30, 0.17).darkened(rng.randf_range(0.0, 0.35))
		for v in shape:
			st.set_color(tone)
			st.add_vertex(at + turn * (v * size))
	st.generate_normals()
	return st.commit()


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
