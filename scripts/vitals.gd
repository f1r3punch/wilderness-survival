class_name Vitals
extends Control
## What the screen shows when you're badly hurt or bleeding: red closes in from the edges and beats like
## a heart, faster the worse it gets. Drawn under all the panels.

signal beat  # one thump of the heart, while health is very low

const SLEEPY := 12.0  # energy below which her eyes start to fall shut

const LOW := 25.0  # the same as when the health bar starts to wobble

var health := 100.0
var bleeding := false
var warmth := 100.0  # below LOW, frost creeps in from the edges
var energy := 100.0  # near 0 the screen goes dark now and then, like heavy eyelids
var shut := 0.0  # how far they're closed now
var _nod := 4.0  # seconds until the next time
var _lids := ColorRect.new()
var _lid_paint := ShaderMaterial.new()
var _ice := 0.0
var strength := 0.0  # how red the edges are now, 0 to 1
var _time := 0.0
var _rect := ColorRect.new()
var _paint := ShaderMaterial.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.shader = preload("res://shaders/vitals.gdshader")
	_rect.material = _paint
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)
	_lid_paint.shader = preload("res://shaders/eyelids.gdshader")
	_lids.material = _lid_paint
	_lids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lids.visible = false
	add_child(_lids)


## Slowly down, a moment dark, and open again; the more tired, the oftener and the longer.
func _blink(delta: float) -> void:
	var tired := clampf(1.0 - energy / SLEEPY, 0.0, 1.0)
	if tired <= 0.0 and _nod > 0.0:
		_nod = 1.5
		shut = move_toward(shut, 0.0, delta * 2.0)
	else:
		_nod -= delta
		var dark := lerpf(0.08, 0.28, tired)
		var t := -_nod
		shut = smoothstep(0.0, 0.55, t) * (1.0 - smoothstep(0.55 + dark, 1.25 + dark, t))
		if t > 1.3 + dark:
			_nod = lerpf(12.0, 5.5, tired) * randf_range(0.8, 1.2)
	_lids.visible = shut > 0.005 or tired > 0.6
	if _lids.visible:
		_lid_paint.set_shader_parameter("shut", shut * lerpf(0.75, 1.0, tired))
		_lid_paint.set_shader_parameter("dim", 0.30 * smoothstep(0.6, 1.0, tired))


func _process(delta: float) -> void:
	_blink(delta)
	var danger := clampf(1.0 - health / LOW, 0.0, 1.0) if health < LOW else 0.0
	var want := 0.55 + 0.45 * danger if health < LOW else 0.28 if bleeding else 0.0
	strength = move_toward(strength, want, delta * 1.5)
	_ice = move_toward(_ice, 0.45 + 0.55 * (1.0 - warmth / LOW) if warmth < LOW else 0.0, delta * 0.5)
	_rect.visible = strength > 0.01 or _ice > 0.01
	if not _rect.visible:
		return
	var before := _time
	_time += delta * lerpf(1.0, 1.7, danger)
	if health < LOW and floorf(before) != floorf(_time):
		beat.emit()
	# Two quick thumps and a rest, like a real heart.
	var t := fposmod(_time, 1.0)
	var thump := exp(-pow((t - 0.06) / 0.07, 2.0)) + 0.6 * exp(-pow((t - 0.30) / 0.08, 2.0))
	_paint.set_shader_parameter("strength", strength * (0.72 + 0.28 * thump))
	_paint.set_shader_parameter("ice", _ice)
	_paint.set_shader_parameter("pale", clampf((strength - 0.5) * 1.2, 0.0, 0.55))
