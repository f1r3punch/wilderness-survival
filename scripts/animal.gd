class_name Animal
extends Node3D
## What every wild animal has in common, so spears and arrows treat them all alike.

var hunting: Hunting
var alive := true
var girth := 0.0  # how much further out than a rabbit it can be hit
var tall := 1.0
var loot := {}  # left behind when it's caught: item -> how many


## Something loud or sudden happened close by.
func startle() -> void:
	pass


## A spear or an arrow landed on it.
func struck() -> void:
	pass


## Too far away to be seen, so it doesn't need to move.
func out_of_sight() -> bool:
	return position.distance_squared_to(hunting.player.position) > 70.0 * 70.0


static func pivot(parent: Node3D, at: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = at
	parent.add_child(p)
	return p


## Walks toward `heading`, bending around whatever is in the way. False if it's boxed in.
func walk(heading: float, pace: float, delta: float, room: float) -> bool:
	for i in 12:
		var turn := ceilf(i / 2.0) * 0.45 * (1.0 if i % 2 == 0 else -1.0)
		var dir := Vector3(sin(heading + turn), 0, cos(heading + turn))
		var ahead := position + dir * maxf(pace * delta, 0.35)
		if not hunting.can_stand(ahead.x, ahead.z, room):
			continue
		var to := position + dir * pace * delta
		position = hunting.ground(to.x, to.z)
		rotation.y = lerp_angle(rotation.y, heading + turn, 1.0 - exp(-7.0 * delta))
		return true
	return false
