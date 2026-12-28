class_name BerryBush
extends Node3D
## A bush you can pick, and push through. The berries grow back after a while.

const BERRIES_PER_PICK := 3
const WIDE := 0.85  # how close to its middle she is in among the leaves

static var winter := false  # bushes are bare all winter, and nothing grows on them; set by Weather

var berry_color := Color(0.90, 0.10, 0.18)
var ripe := true  # has berries, or will again as soon as winter is over
var _waited := 0.0
static var _leaf: ShaderMaterial
static var _skins := {}  # one for each colour of berry
var _berries := Node3D.new()
var _leaves := Node3D.new()
var _lean := Vector2.ZERO  # how far it is pushed over, and which way
var _sway := Vector2.ZERO  # and how fast that is changing
var _push := Vector2.ZERO


func _ready() -> void:
	if _leaf == null:
		_leaf = Make.leaves(Color(1.15, 1.15, 1.10), 0.05)
	if not _skins.has(berry_color):
		var skin := Make.mat(berry_color, 0.18)
		skin.vertex_color_use_as_albedo = true
		skin.emission_enabled = true
		skin.emission = berry_color
		skin.emission_energy_multiplier = 0.22
		skin.rim_enabled = true
		skin.rim = 0.4
		_skins[berry_color] = skin
	add_child(_leaves)
	add_child(_berries)
	var luck := absi(int(position.x * 100.0 + position.z * 7.0))
	var turn := Vector3(0, luck * 0.37, 0)
	Make.part(_leaves, Make.model("bush", "leaves%d" % (luck % 3)), _leaf, Vector3.ZERO, turn)
	Make.part(_berries, Make.model("bush", "berries%d" % (luck % 3)), _skins[berry_color], Vector3.ZERO, turn)


## How deep in the bush someone standing here is, 0 to 1.
func around(at: Vector3) -> float:
	return clampf((WIDE - Vector2(at.x - position.x, at.z - position.z).length()) / 0.35, 0.0, 1.0) if absf(at.y - position.y) < 0.8 else 0.0


## Someone is pushing through it this way: the branches go with them, then spring back.
func brush(way: Vector2) -> void:
	_push = way.limit_length(1.0) * 0.38


## Only worked out while it's moving.
func _bend(delta: float) -> void:
	if _push == Vector2.ZERO and _lean == Vector2.ZERO:
		return
	delta = minf(delta, 0.04)
	_sway += ((_push - _lean) * 130.0 - _sway * 9.0) * delta
	_lean += _sway * delta
	if _push == Vector2.ZERO and _lean.length() < 0.004 and _sway.length() < 0.03:
		_lean = Vector2.ZERO
		_sway = Vector2.ZERO
	_push = Vector2.ZERO  # she has to keep pushing
	for part: Node3D in [_leaves, _berries]:
		part.rotation = Vector3(_lean.y, 0, -_lean.x)


func can_pick() -> bool:
	return ripe and not winter


## Returns how many berries were picked (0 if the bush is bare).
func harvest() -> int:
	if not can_pick():
		return 0
	ripe = false
	_berries.visible = false
	var shake := create_tween()
	shake.tween_property(_leaves, "scale", Vector3(1.18, 0.82, 1.18), 0.08)
	shake.tween_property(_leaves, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_waited = 0.0
	return BERRIES_PER_PICK


## Already picked, `waited` seconds ago (from a saved game).
func restore_picked(waited: float) -> void:
	ripe = false
	_berries.visible = false
	_waited = waited


func _process(delta: float) -> void:
	_bend(delta)
	_berries.visible = can_pick()
	if ripe or winter:
		return
	_waited += delta
	if _waited >= Tuning.num("berry_regrow"):
		regrow()


func regrow() -> void:
	ripe = true
	_berries.visible = can_pick()
