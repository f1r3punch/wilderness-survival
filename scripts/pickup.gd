class_name Pickup
extends Node3D
## Something lying on the ground: loose sticks and stones, or what a felled tree or broken boulder leaves.

signal expired

const BLINK_TIME := 10.0  # seconds of flickering before a discarded item vanishes

var item := "stick"
var amount := 2
var once := false  # dropped by a tree or boulder: gone for good once taken
var discarded := false  # thrown out of the backpack: vanishes after a while
var ready_to_take := true
var _waited := 0.0


func _ready() -> void:
	set_process(discarded)
	if item == "stick":
		var bark := Make.mat(Color(0.62, 0.42, 0.22))
		Make.part(self, Make.cylinder(0.035, 0.05, 0.75, 6), bark, Vector3(0, 0.07, 0), Vector3(0, 0, PI / 2))
		Make.part(self, Make.cylinder(0.02, 0.03, 0.3, 5), bark, Vector3(0.12, 0.08, 0.1), Vector3(PI / 2, 0.6, 0))
		Make.part(self, Make.cylinder(0.03, 0.04, 0.55, 6), bark, Vector3(-0.05, 0.1, -0.12), Vector3(0, 0.5, PI / 2))
	elif item == "wood":
		Make.part(self, Make.cylinder(0.15, 0.15, 0.8, 10), Make.mat(Color(0.42, 0.26, 0.15)), Vector3(0, 0.15, 0), Vector3(0, 0, PI / 2))
		for side in [-0.405, 0.405]:
			Make.part(self, Make.cylinder(0.12, 0.12, 0.02, 10), Make.mat(Color(0.87, 0.66, 0.40)), Vector3(side, 0.15, 0), Vector3(0, 0, PI / 2))
	elif item == "spear":
		# Stuck in the ground at a slant.
		var spear := HeldTool.build("spear")
		spear.position = Vector3(0, 0.95, 0)
		spear.rotation = Vector3(PI - 0.45, 0, 0)
		add_child(spear)
	elif item == "arrow":
		for i in 3:
			var arrow := HeldTool.build("arrow")
			arrow.position = Vector3(0, 0.07, (i - 1) * 0.13)
			arrow.rotation = Vector3(0, (i - 1) * 0.2, PI / 2)
			add_child(arrow)
	elif item == "meat":
		Make.part(self, Make.sphere(0.16), Make.mat(Color(0.80, 0.33, 0.28), 0.5), Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1.4, 0.8, 1.0))
		Make.part(self, Make.cylinder(0.035, 0.035, 0.3, 7), Make.mat(Color(0.97, 0.93, 0.85)), Vector3(0.26, 0.15, 0), Vector3(0, 0, PI / 2))
		Make.part(self, Make.sphere(0.055, 8), Make.mat(Color(0.97, 0.93, 0.85)), Vector3(0.41, 0.15, 0))
	elif Items.is_tool_item(item):
		var tool := HeldTool.build(item)
		tool.position = Vector3(0, 0.08, 0)
		tool.rotation = Vector3(0, 0, PI / 2)
		add_child(tool)
	elif Items.food(item) > 0:
		var food := HeldTool.build_food(item)
		food.position = Vector3(0, 0.14, 0)
		food.scale = Vector3.ONE * 1.4
		add_child(food)
	elif item == "fur":
		var fluff := Make.mat(Color(0.84, 0.75, 0.63))
		for i in 6:
			Make.part(self, Make.sphere(0.12, 8), fluff, Vector3(cos(i * TAU / 6.0) * 0.16, 0.06, sin(i * TAU / 6.0) * 0.13), Vector3.ZERO, Vector3(1, 0.5, 1))
		Make.part(self, Make.sphere(0.15, 8), Make.mat(Color(0.93, 0.87, 0.77)), Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(1.1, 0.5, 1))
	elif item == "hide":
		var skin := Make.mat(Color(0.62, 0.38, 0.21))
		Make.part(self, Make.sphere(0.34, 9), skin, Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1.2, 0.12, 0.9))
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			Make.part(self, Make.sphere(0.12, 8), skin, Vector3(corner.x * 0.34, 0.03, corner.y * 0.26), Vector3.ZERO, Vector3(1.3, 0.3, 1.0))
	elif Items.is_structure(item) and item != "tent":
		# A tied bundle of boards.
		for i in 3:
			Make.part(self, Make.box(Vector3(0.9, 0.07, 0.34)), Make.mat(Color(0.70, 0.48, 0.27).lightened(i * 0.06)), Vector3(0, 0.05 + i * 0.08, 0), Vector3(0, i * 0.05, 0))
		for side in [-0.25, 0.25]:
			Make.part(self, Make.box(Vector3(0.05, 0.27, 0.38)), Make.mat(Color(0.38, 0.23, 0.12)), Vector3(side, 0.13, 0))
	elif Items.is_structure(item):
		# Rolled up and tied.
		Make.part(self, Make.cylinder(0.2, 0.2, 0.9, 12), Make.mat(Color(0.80, 0.62, 0.38)), Vector3(0, 0.2, 0), Vector3(0, 0, PI / 2))
		for side in [-0.25, 0.25]:
			Make.part(self, Make.cylinder(0.215, 0.215, 0.05, 12), Make.mat(Color(0.38, 0.23, 0.12)), Vector3(side, 0.2, 0), Vector3(0, 0, PI / 2))
	else:
		var grey := Make.mat(Color(0.72, 0.72, 0.78), 0.6)
		Make.part(self, Make.rock(3, 0.17), grey, Vector3(0, 0.08, 0))
		Make.part(self, Make.rock(8, 0.12), grey, Vector3(0.24, 0.06, 0.1))
		Make.part(self, Make.rock(11, 0.09), grey, Vector3(-0.1, 0.05, 0.22))


func take() -> void:
	ready_to_take = false
	visible = false
	if once:
		queue_free()
		return
	_waited = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_waited += delta
	if discarded:
		var left := Tuning.num("drop_life") - _waited
		visible = left > BLINK_TIME or fmod(left, 0.5) > 0.2
		if left <= 0.0:
			ready_to_take = false
			expired.emit()
			queue_free()
		return
	if _waited >= Tuning.num("loose_regrow"):
		regrow()


## Already taken, `waited` seconds ago (from a saved game).
func restore_taken(waited: float) -> void:
	take()
	_waited = waited


func regrow() -> void:
	for s: Structure in get_tree().get_nodes_in_group("structures"):
		if s.over(position):
			return  # something is built here; tries again next moment
	set_process(false)
	ready_to_take = true
	visible = true
