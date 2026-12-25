class_name Harvestable
extends Node3D
## A tree or boulder that gives materials after a few hits, then grows back.

const REGROW_SECONDS := 300.0  # 5 minutes, same as loose sticks and stones
const HITS := 3

var kind := "tree"  # "tree" or "rock"
var reach := 1.6
var alive := true
var visual := Node3D.new()
var _tilt := Node3D.new()
var _stump: MeshInstance3D
var _collision := CollisionShape3D.new()
var _hits_left := HITS


func setup(new_kind: String, shape: Shape3D, shape_y: float, new_reach: float) -> void:
	kind = new_kind
	reach = new_reach
	add_child(_tilt)
	_tilt.add_child(visual)
	var body := StaticBody3D.new()
	_collision.shape = shape
	_collision.position.y = shape_y
	body.add_child(_collision)
	add_child(body)
	if kind == "tree":
		_stump = Make.part(self, Make.cylinder(0.24, 0.3, 0.35), Make.mat(Color(0.62, 0.43, 0.24)), Vector3(0, 0.15, 0))
		_stump.visible = false


func tool_needed() -> String:
	return "axe" if kind == "tree" else "pickaxe"


## One swing. Returns the materials gained once it breaks, otherwise an empty Dictionary.
func hit() -> Dictionary:
	if not alive:
		return {}
	_hits_left -= 1
	var t := create_tween()
	if _hits_left > 0:
		t.tween_property(_tilt, "rotation:z", 0.08, 0.06)
		t.tween_property(_tilt, "rotation:z", -0.05, 0.08)
		t.tween_property(_tilt, "rotation:z", 0.0, 0.1)
		return {}
	alive = false
	_collision.disabled = true
	if kind == "tree":
		_stump.visible = true
		t.tween_property(_tilt, "rotation:z", 1.5, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		t.tween_property(_tilt, "scale", Vector3(1.2, 0.1, 1.2), 0.25)
	t.tween_callback(func() -> void: _tilt.visible = false)
	get_tree().create_timer(REGROW_SECONDS).timeout.connect(_regrow)
	return {"wood": 4, "stick": 2} if kind == "tree" else {"stone": 4}


func _regrow() -> void:
	# Don't grow back on top of the camper.
	var camper: Node3D = get_tree().get_first_node_in_group("camper")
	if camper and camper.position.distance_to(position) < reach:
		get_tree().create_timer(5.0).timeout.connect(_regrow)
		return
	alive = true
	_hits_left = HITS
	_collision.disabled = false
	if _stump:
		_stump.visible = false
	_tilt.rotation = Vector3.ZERO
	_tilt.scale = Vector3.ONE * 0.05
	_tilt.visible = true
	create_tween().tween_property(_tilt, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
