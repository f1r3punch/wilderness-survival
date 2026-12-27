class_name Harvestable
extends Node3D
## A tree, boulder or iron vein that gives materials after a few hits, then grows back.

var kind := "tree"  # "tree", "rock" or "iron"
var reach := 1.6
var alive := true
var see_through := false  # its leaves are hidden so the camper can be seen
var visual := Node3D.new()
var tree: MeshInstance3D  # nothing for a boulder
var _tilt := Node3D.new()
var _stump: MeshInstance3D
var _collision := CollisionShape3D.new()
var _hits := 0
var _waited := 0.0


func _ready() -> void:
	set_process(false)  # only counts while waiting to grow back


func _process(delta: float) -> void:
	_waited += delta
	if _waited >= Tuning.num("node_regrow"):
		regrow()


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


## How many ordinary swings it takes. Iron tools count double.
func hits_needed() -> int:
	return int(Tuning.num("hits")) * (2 if kind == "iron" else 1)


## How much of the work is done, 0 to 1.
func done() -> float:
	return 1.0 if not alive else minf(float(_hits) / hits_needed(), 1.0)


## One swing. Returns the materials gained once it breaks, otherwise an empty Dictionary.
func hit(power := 1) -> Dictionary:
	if not alive:
		return {}
	_hits += power
	var t := create_tween()
	if _hits < hits_needed():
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
	_waited = 0.0
	set_process(true)
	match kind:
		"tree":
			return {"wood": 4, "stick": 2}
		"iron":
			return {"iron_ore": 4, "stone": 2}
	return {"stone": 4}


## Already felled or broken, `waited` seconds ago (from a saved game).
func restore_gone(waited: float) -> void:
	alive = false
	_collision.disabled = true
	_tilt.visible = false
	if _stump:
		_stump.visible = true
	_waited = waited
	set_process(true)


func regrow() -> void:
	if alive:
		return
	# Don't grow back on top of the camper.
	var camper: Node3D = get_tree().get_first_node_in_group("camper")
	if camper and camper.position.distance_to(position) < reach:
		return  # tries again next moment
	# Nor up through something that's been built here.
	for s: Structure in get_tree().get_nodes_in_group("structures"):
		if s.position.distance_to(position) < s.footprint + reach - 0.6:
			return
	for plot: Node3D in get_tree().get_nodes_in_group("soil"):
		if plot.position.distance_to(position) < 1.1 + reach - 0.9:
			return
	set_process(false)
	alive = true
	_hits = 0
	_collision.disabled = false
	if _stump:
		_stump.visible = false
	_tilt.rotation = Vector3.ZERO
	_tilt.scale = Vector3.ONE * 0.05
	_tilt.visible = true
	create_tween().tween_property(_tilt, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
