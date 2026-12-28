extends Node
## Swaps the game's grass for one of the samples and back, without changing scripts/grass.gd.
## Keys 1 to 3 are the samples, 4 is the grass the game has now, 5 is no grass at all.

const NAMES := ["Grass now", "A: Storybook leaves", "B: Fine meadow", "C: Scattered tufts", "No grass"]
const KEYS := {KEY_1: 1, KEY_2: 2, KEY_3: 3, KEY_4: 0, KEY_5: 4}

# blades in a clump near and far, half the width of a blade, how far they spread from the middle, how far they
# bow out, clumps in a 6 metre square, height, how far off it is drawn, shade at the foot and at the tip
const STYLES := {
	1: {"near": 5, "far": 3, "wide": 0.085, "spread": 0.10, "bow": 0.30, "many": 420, "tall": 0.34, "reach": 31.0, "root": 0.50, "tip": 1.42, "leaf": true},
	2: {"near": 8, "far": 4, "wide": 0.028, "spread": 0.13, "bow": 0.14, "many": 950, "tall": 0.36, "reach": 31.0, "root": 0.48, "tip": 1.36, "leaf": false},
	3: {"near": 14, "far": 7, "wide": 0.034, "spread": 0.16, "bow": 0.30, "many": 150, "tall": 0.46, "reach": 31.0, "root": 0.46, "tip": 1.45, "leaf": false},
}

var grass: Grass
var style := 0

var _own_shader: Shader
var _own_near: Mesh
var _own_far: Mesh
var _shader: Shader = preload("res://tools/grass_samples/sample.gdshader")
var _label: Label
var _cost := 0.0


func _init() -> void:
	name = "GrassSamples"


func _ready() -> void:
	_own_shader = grass._material.shader
	_own_near = grass._clumps.mesh
	_own_far = grass._far_clumps.mesh
	process_priority = 10  # after the grass has moved its squares


func show_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(20, 300)
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(_label)
	# The screen's own speed would hide the difference, so let the computer draw as fast as it can.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func pick(to: int) -> void:
	style = to
	grass.visible = to != 4
	if to == 4:
		return
	var sample: Dictionary = STYLES.get(to, {})
	var many: int = sample.get("many", Grass.MANY)
	var lots := [[grass._clumps, _own_near if sample.is_empty() else _clump(sample, false), many],
			[grass._far_clumps, _own_far if sample.is_empty() else _clump(sample, true), many if not sample.is_empty() else int(many * 0.85)]]
	for lot: Array in lots:
		var clumps: MultiMesh = lot[0]
		var room := many * 2 if sample.is_empty() else many
		clumps.visible_instance_count = -1
		clumps.instance_count = 0
		clumps.mesh = lot[1]
		clumps.instance_count = room
		for i in room:
			clumps.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(fposmod(i * 0.7548776662, 1.0) * Grass.PATCH, 0, fposmod(i * 0.5698402910, 1.0) * Grass.PATCH)))
		clumps.visible_instance_count = lot[2]
	grass._material.shader = _own_shader if sample.is_empty() else _shader
	if not sample.is_empty():
		for key: Array in [["tall", "tall"], ["reach", "reach"], ["root_shade", "root"], ["tip_light", "tip"]]:
			grass._material.set_shader_parameter(key[0], sample[key[1]])
	else:
		grass._material.set_shader_parameter("tall", 0.33)


## A few low-poly blades from one root, one unit tall. A blade is one triangle, or two for a leaf.
func _clump(sample: Dictionary, simple: bool) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 12
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var blades: int = sample["far"] if simple else sample["near"]
	var leaf: bool = sample["leaf"] and not simple
	for i in blades:
		var a := i * TAU / blades + dice.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)).rotated(Vector3.UP, dice.randf_range(-0.7, 0.7)) * float(sample["wide"]) * dice.randf_range(0.8, 1.15) * (1.35 if simple else 1.0)
		var root := out * dice.randf_range(0.2, 1.0) * float(sample["spread"])
		var long := dice.randf_range(0.62, 1.0)
		var tip: Vector3 = root + out * float(sample["bow"]) * dice.randf_range(0.6, 1.2) + Vector3.UP * long * 0.9
		var first := verts.size()
		if leaf:
			var belly := root.lerp(tip, 0.45) + Vector3.UP * long * 0.08
			for corner: Vector3 in [root, belly - side, belly + side, tip]:
				verts.append(corner)
				uvs.append(Vector2(0.5, corner.y))
			indices.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
		else:
			for corner: Vector3 in [root - side, root + side, tip]:
				verts.append(corner)
				uvs.append(Vector2(0.5, corner.y))
			indices.append_array([first, first + 1, first + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The samples also leave out the squares of the carpet that are too far off to show.
func _process(_delta: float) -> void:
	var middle: Variant = grass._material.get_shader_parameter("middle")
	for patch in grass._patches:
		var shown := true
		if STYLES.has(style) and middle != null:
			var at := Vector2(patch.position.x, patch.position.z) + Vector2.ONE * Grass.PATCH / 2.0
			shown = at.distance_to(Vector2(middle.x, middle.y)) < float(STYLES[style]["reach"]) + Grass.PATCH * 0.71
		patch.visible = shown
	if _label:
		var now := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		_cost = lerpf(_cost, now, 0.03) if _cost > 0.0 else now
		_label.text = "Showing: %s\nGraphics work for each: %.1f ms (lower is better)\n\n1  %s\n2  %s\n3  %s\n4  %s\n5  %s" % [NAMES[style], _cost, NAMES[1], NAMES[2], NAMES[3], NAMES[0], NAMES[4]]


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and KEYS.has(event.physical_keycode):
		pick(KEYS[event.physical_keycode])
		get_viewport().set_input_as_handled()
