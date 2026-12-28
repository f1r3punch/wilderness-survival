class_name Flue
extends Node3D
## The rest of a stove's chimney when it stands in a house: stones stacked from its mantel up through the roof, whatever
## shape that has, with lead round the hole and a clay pot on top for the smoke. Builder measures the roof and calls
## fit(). What stands above the walls hides and fades together with the roof. Made in tools/blender/make_kitchen.py.

const BASE := Vector3(0.0, 1.955, -0.285)  # on the mantel of the stove
const COURSE := 0.34
const OUT := 0.42  # how far it stands out of the boards
const POT := 0.40  # and how high the clay pot is
const CORNERS: Array[Vector2] = [Vector2(-0.25, -0.17), Vector2(0.25, -0.17), Vector2(-0.25, 0.17), Vector2(0.25, 0.17)]

var stove: Structure
var roof: Structure  # the one it goes through
var paint: Material  # while it's only a ghost
var top := 0.0  # where the smoke comes out, above the stove's foot
var _above: Array[MeshInstance3D] = []
var _made: Array[float] = []
var _faded := false


## `high` is how high the boards are over its middle and its four corners, above the stove's foot. Empty: no roof here.
func fit(over: Structure, high: Array[float]) -> void:
	roof = over
	var key: Array[float] = []
	for h in high:
		key.append(snappedf(h, 0.005))
	if key == _made:
		return
	_made = key
	for each in get_children():
		each.queue_free()
	_above.clear()
	_faded = false
	top = 0.0
	if high.is_empty():
		return
	var most: float = high.max()
	var least: float = high.min()
	var tall := most + OUT - BASE.y
	var rows := maxi(roundi(tall / COURSE), 1)
	var row := tall / rows
	for i in rows:
		var stones := _part("flue_course", BASE + Vector3(0, row * i, 0), row * i + BASE.y > Structure.WALL - 0.12)
		stones.scale.y = row / COURSE
		stones.rotation.y = PI * (i % 2)
	_part("flue_top", BASE + Vector3(0, tall, 0), true)
	top = BASE.y + tall + POT
	# Where the boards are one flat slope the plate lies on them. Over a ridge or a corner the standing sheet does it all.
	var x := (high[2] + high[4] - high[1] - high[3]) / 2.0 / (CORNERS[1].x - CORNERS[0].x)
	var z := (high[3] + high[4] - high[1] - high[2]) / 2.0 / (CORNERS[2].y - CORNERS[0].y)
	var even := absf(high[1] + high[4] - high[2] - high[3]) < 0.03 and absf((high[1] + high[4]) / 2.0 - high[0]) < 0.03
	var foot := least - 0.06
	var collar := _part("flue_collar", Vector3(BASE.x, foot, BASE.z), true)
	collar.scale.y = most + (0.10 if even else 0.15) - foot
	if even:
		var plate := _part("flue_plate", Vector3(BASE.x, high[0] + 0.030, BASE.z), true)
		var up := Vector3(-x, 1.0, -z).normalized()
		var along := Vector3(1.0, x, 0.0)
		var deep := Vector3(0.0, z, 1.0)
		plate.basis = Basis(along, up, deep)  # stretched down the slope, so its hole still fits
	if paint == null:
		create_tween().tween_property(self, "scale:y", 1.0, 0.45).from(0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _part(what: String, at: Vector3, above: bool) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = HeldTool.mesh(what)
	out.position = at
	if paint:
		out.material_override = paint
	else:
		out.material_overlay = Make.frost if above else null
	add_child(out)
	if above:
		_above.append(out)
	return out


## Can the smoke get out where it can be seen? Not while the roof is taken away to look inside.
func smokes() -> bool:
	return top > 0.0 and not away()


func away() -> bool:
	return is_instance_valid(roof) and roof.hidden


func _process(_delta: float) -> void:
	if _above.is_empty() or paint:
		return
	var shown := not away()
	for each in _above:
		each.visible = shown
		if not _faded and each.material_overlay != Make.frost:  # snow lies out there
			each.material_overlay = Make.frost
	var thin := is_instance_valid(roof) and roof.faded
	if thin != _faded:
		_faded = thin
		for each in _above:
			Make.fade(each, thin, 0.2)
			if not thin:
				each.material_overlay = Make.frost
