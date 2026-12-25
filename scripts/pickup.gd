class_name Pickup
extends Node3D
## Loose sticks and stones lying on the ground.

const REGROW_SECONDS := 45.0
const AMOUNT := 2

var item := "stick"
var ready_to_take := true


func _ready() -> void:
	if item == "stick":
		var bark := Make.mat(Color(0.62, 0.42, 0.22))
		Make.part(self, Make.cylinder(0.035, 0.05, 0.75, 6), bark, Vector3(0, 0.07, 0), Vector3(0, 0, PI / 2))
		Make.part(self, Make.cylinder(0.02, 0.03, 0.3, 5), bark, Vector3(0.12, 0.08, 0.1), Vector3(PI / 2, 0.6, 0))
		Make.part(self, Make.cylinder(0.03, 0.04, 0.55, 6), bark, Vector3(-0.05, 0.1, -0.12), Vector3(0, 0.5, PI / 2))
	else:
		var grey := Make.mat(Color(0.72, 0.72, 0.78), 0.6)
		Make.part(self, Make.rock(3, 0.17), grey, Vector3(0, 0.08, 0))
		Make.part(self, Make.rock(8, 0.12), grey, Vector3(0.24, 0.06, 0.1))
		Make.part(self, Make.rock(11, 0.09), grey, Vector3(-0.1, 0.05, 0.22))


func take() -> void:
	ready_to_take = false
	visible = false
	get_tree().create_timer(REGROW_SECONDS).timeout.connect(func() -> void:
		ready_to_take = true
		visible = true)
