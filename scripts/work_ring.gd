class_name WorkRing
extends Control
## The small ring beside a tree or rock being worked on: it fills with every blow, and fades away
## a moment after the last one. Inside is the tool doing the work.

const SIZE := 19.0  # to the middle of the ring
const STAYS := 2.6  # seconds after the last blow

var share := 0.0  # how much is done, 0 to 1
var _shown := 0.0  # what the ring shows, catching up with `share`
var _target: Harvestable
var _tool := ""
var _left := 0.0
var _pop := 0.0  # a little jump on every blow


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false


## A blow has landed on `h`, with `tool`.
func struck(h: Harvestable, tool: String) -> void:
	if h != _target or _left <= 0.0:
		_shown = 0.0
	_target = h
	_tool = tool
	share = h.done()
	_left = STAYS if share < 1.0 else 0.75
	_pop = 1.0
	visible = true


func update(delta: float, camera: Camera3D, player: Vector3) -> void:
	if not visible:
		return
	_left -= delta
	if _left <= 0.0 or not is_instance_valid(_target):
		visible = false
		return
	_shown = lerpf(_shown, share, 1.0 - exp(-14.0 * delta))
	_pop = maxf(_pop - delta * 5.0, 0.0)
	# Beside the trunk or rock, on the side she isn't.
	var spot := _target.global_position + Vector3(0, 1.25 if _target.kind == "tree" else 1.0, 0)
	var middle := camera.unproject_position(spot)
	var side := 1.0 if middle.x >= camera.unproject_position(player + Vector3(0, 1.0, 0)).x else -1.0
	var wide := absf(camera.unproject_position(spot + camera.global_basis.x * (_target.reach * 0.45)).x - middle.x)
	position = middle + Vector2(side * (wide + SIZE + 10.0), -8.0)
	modulate.a = clampf(_left * 4.0, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * (1.0 + _pop * _pop * 0.16))
	draw_circle(Vector2.ZERO, SIZE + 5.0, Color(Look.INK, 0.55), true, -1.0, true)
	draw_circle(Vector2.ZERO, SIZE, Color(Look.PANEL, 0.92), true, -1.0, true)
	draw_arc(Vector2.ZERO, SIZE, 0.0, TAU, 40, Look.INSET, 5.0, true)
	if _shown > 0.01:
		draw_arc(Vector2.ZERO, SIZE, -PI / 2, -PI / 2 + TAU * minf(_shown, 1.0), 40,
				Look.GOLD if share < 1.0 else Look.MOSS_HOVER.lightened(0.2), 5.0, true)
	if _tool != "":
		Items.draw_icon(self, _tool, Vector2.ZERO, 22.0)
