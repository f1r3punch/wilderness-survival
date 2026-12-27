class_name Candle
extends Node3D
## The flame of a wall candle and the light it gives: small, warm and never quite still.
## It glows a little by day and lights the room after dark.

const HIGH := 1.5  # how far up a wall it hangs
const WICK := Vector3(0, 0.175, 0.125)  # the top of the candle, from the middle of its board

static var dark := 0.0  # how dark it is out, 0 to 1; set by DayNight
static var _paint: StandardMaterial3D
static var _heart: StandardMaterial3D
static var _halo: StandardMaterial3D

var _light := OmniLight3D.new()
var _flame := Node3D.new()
var _glow: MeshInstance3D
var _time := randf() * 20.0
var _lit := 0.0


## The candle on its bracket, seen from the wall it hangs on: z comes out into the room.
static func pieces() -> Array:
	var board := Make.wood(Color(0.56, 0.36, 0.21))
	var edge := Make.wood(Color(0.38, 0.24, 0.14))
	var iron := Make.mat(Color(0.24, 0.23, 0.25), 0.45)
	var wax := Make.mat(Color(0.98, 0.91, 0.74), 0.45)
	wax.emission_enabled = true
	wax.emission = Color(1.0, 0.62, 0.26)
	wax.emission_energy_multiplier = 0.22
	var upright := Vector3(PI / 2.0, 0, 0)
	var out: Array = [
		[Make.box(Vector3(0.17, 0.028, 0.36)), board, Vector3(0, 0.03, 0.014), upright],
		[Make.cylinder(0.085, 0.085, 0.028, 18), board, Vector3(0, 0.21, 0.014), upright],
		[Make.cylinder(0.085, 0.085, 0.028, 18), board, Vector3(0, -0.15, 0.014), upright],
		[Make.cylinder(0.088, 0.066, 0.026, 18), edge, Vector3(0, -0.055, 0.125)],
		[Make.cylinder(0.072, 0.080, 0.018, 18), iron, Vector3(0, -0.034, 0.125)],
		[Make.cylinder(0.009, 0.009, 0.13, 7), iron, Vector3(0, -0.105, 0.075), Vector3(0.85, 0, 0)],
		[Make.cylinder(0.036, 0.040, 0.185, 14), wax, Vector3(0, 0.062, 0.125)],
		[Make.sphere(0.036, 12), wax, Vector3(0, 0.152, 0.125), Vector3.ZERO, Vector3(1, 0.35, 1)],
		[Make.cylinder(0.004, 0.004, 0.03, 5), Make.mat(Color(0.12, 0.08, 0.06)), Vector3(0, 0.172, 0.125)]]
	for y in [0.13, -0.10]:
		out.append([Make.sphere(0.011, 7), iron, Vector3(0, y + 0.055, 0.03)])
	for k in 5:  # wax that ran down
		var a := k * 1.35 + 0.4
		var long := 0.035 + 0.022 * ((k * 3) % 4)
		out.append([Make.capsule(0.009, long + 0.018), wax, Vector3(cos(a) * 0.036, 0.145 - long / 2.0, 0.125 + sin(a) * 0.036)])
	return out


func _ready() -> void:
	position = WICK
	if _paint == null:
		_paint = _bright(Color(1.0, 0.60, 0.16))
		_heart = _bright(Color(1.0, 0.90, 0.58))
		_halo = StandardMaterial3D.new()
		_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_halo.albedo_texture = Make.soft_dot()
		_halo.albedo_color = Color(1.0, 0.55, 0.20, 0.30)
	add_child(_flame)
	for each: Array in [[_paint, 0.017, 0.055, 0.036], [_heart, 0.010, 0.030, 0.024]]:
		for part: Array in [[Make.sphere(each[1], 10), each[1] * 0.9, 1.0], [Make.cylinder(0.0, each[1] * 0.93, each[2], 10), each[1] * 0.9 + each[2] / 2.0 + 0.003, 1.0]]:
			var mi := Make.part(_flame, part[0], each[0], Vector3(0, part[1], 0.001 if each[0] == _heart else 0.0))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	_glow = Make.part(self, quad, _halo, Vector3(0, 0.03, 0))
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.position = Vector3(0, 0.10, 0.12)
	_light.light_color = Color(1.0, 0.62, 0.30)
	_light.omni_range = 5.2
	_light.omni_attenuation = 1.1
	_light.light_energy = 0.0
	_light.distance_fade_enabled = true  # far ones cost nothing
	_light.distance_fade_begin = 38.0
	_light.distance_fade_length = 8.0
	add_child(_light)


func show_flame(on: bool) -> void:
	_flame.visible = on
	_glow.visible = on


func _bright(color: Color) -> StandardMaterial3D:
	var m := Make.mat(color)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _process(delta: float) -> void:
	_time += delta
	_lit = minf(_lit + delta * 1.4, 1.0)
	# Slow breathing, a quick shiver, and now and then a draught.
	var draught := smoothstep(0.86, 1.0, sin(_time * 0.43) * sin(_time * 0.71 + 1.0) + 0.35)
	var shiver := sin(_time * 13.0) * 0.5 + sin(_time * 21.7 + 0.8) * 0.3 + sin(_time * 5.3) * 0.4
	var strong := _lit * (1.0 + shiver * (0.035 + 0.10 * draught))
	_flame.scale = Vector3(1.0 - shiver * 0.05, 1.0 + shiver * (0.08 + 0.12 * draught), 1.0 - shiver * 0.05) * maxf(_lit, 0.01)
	_flame.rotation = Vector3(sin(_time * 3.1) * 0.05, 0, sin(_time * 2.3 + 1.0) * (0.05 + 0.22 * draught))
	_glow.scale = Vector3.ONE * maxf(strong, 0.01) * lerpf(0.55, 1.25, dark)
	_light.light_energy = strong * lerpf(0.35, 2.1, dark)
