class_name Pier
extends Node3D
## A little wooden pier from the shore on camp's side of the lake out over deep water, for fishing. Alligators can't
## reach anyone on it. Lands from before it was thought of have none (SPOT is INF). Land says where it goes.

static var SPOT := Vector2.INF  # the middle of its shore end
static var WAY := Vector2.RIGHT  # from there out over the lake
const LONG := 7.2
const HALF := 0.85  # half its width
const TOP := 0.24  # how high the boards are; the water is at -0.22


static func built() -> bool:
	return SPOT != Vector2.INF


## Is this spot on it, give or take `extra`?
static func on(x: float, z: float, extra := 0.0) -> bool:
	if SPOT == Vector2.INF:
		return false
	var from := Vector2(x, z) - SPOT
	var out := from.dot(WAY)
	return out > -extra and out < LONG + extra and absf(from.dot(WAY.orthogonal())) < HALF + extra


func _ready() -> void:
	position = Vector3(SPOT.x, 0, SPOT.y)
	rotation.y = atan2(WAY.x, WAY.y)  # its own z runs out over the lake
	var boards := MeshInstance3D.new()  # made to these sizes by tools/blender/make_world.py
	boards.mesh = Make.dressed("pier", "pier", {"wood": Make.surface("wood", Color(0.62, 0.55, 0.47)), "rings": Make.surface("rings", Color(0.55, 0.42, 0.30)), "paint": Make.painted()})
	add_child(boards)
