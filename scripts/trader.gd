class_name Trader
extends Node3D
## The trader's stall, deep in the woods to the north, and the signposts that show the way there.

const SPOT := Vector2(4.0, -47.0)
const FACING := 0.2  # the counter looks toward camp
const ROOM := 6.0  # nothing can be built or dug this close
const REACH := 3.4
const SIGNS: Array[float] = [7.5, 17.0, 27.0, 37.0]  # metres from camp

var terrain: Terrain
var scenery: Scenery
var builder: Builder
var player: Player
var _keeper := Camper.new()
var _signs: Array[Node3D] = []
var _check := 0.0


func _ready() -> void:
	position = Vector3(SPOT.x, terrain.height(SPOT.x, SPOT.y), SPOT.y)
	rotation.y = FACING
	var stall := MeshInstance3D.new()
	stall.mesh = Make.merged(_stall())
	add_child(stall)
	_keeper.colors = {"shirt": Color(0.30, 0.48, 0.42), "pants": Color(0.38, 0.28, 0.20), "hair": Color(0.55, 0.50, 0.46), "pack": Color(0.60, 0.42, 0.24), "hat": Color(0.90, 0.76, 0.46)}
	_keeper.position = Vector3(0, 0, -0.55)
	add_child(_keeper)
	var counter := BoxShape3D.new()
	counter.size = Vector3(3.1, 1.0, 0.7)
	Make.solid(self, counter, Vector3(0, 0.5, 0.35))
	var back := BoxShape3D.new()
	back.size = Vector3(3.1, 2.0, 0.3)
	Make.solid(self, back, Vector3(0, 1.0, -1.35))
	for x in [-1.0, 1.0]:
		var side := BoxShape3D.new()
		side.size = Vector3(0.6, 1.0, 1.4)
		Make.solid(self, side, Vector3(x * 2.05, 0.5, -0.3))
	var words := Label3D.new()
	words.text = "TRADER"
	words.font_size = 96
	words.outline_size = 22
	words.outline_modulate = Look.INK
	words.modulate = Look.CREAM
	words.pixel_size = 0.0045
	words.position = Vector3(0, 0.5, 0.75)
	add_child(words)
	for far in SIGNS:
		_sign(far)


## Is someone standing at the counter?
func at_counter(who: Vector3) -> bool:
	return Vector2(who.x - position.x, who.z - position.z).length() < REACH


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		# A signpost makes way for anything built in its place.
		for s in _signs:
			s.visible = not builder.structures.any(func(b: Structure) -> bool:
				return Vector2(b.position.x - s.position.x, b.position.z - s.position.z).length() < b.footprint + 0.5)
	var gap := player.position - position
	if gap.length() > 40.0:
		return
	var toward := atan2(gap.x, gap.z) - rotation.y if gap.length() < 12.0 else 0.0
	toward = clampf(wrapf(toward, -PI, PI), -0.9, 0.9)
	_keeper.rotation.y = lerp_angle(_keeper.rotation.y, toward, 1.0 - exp(-4.0 * delta))
	_keeper.animate(delta, 0.0, false, _keeper.rotation.y)


## A friendly nod when something is bought or sold.
func thank() -> void:
	_keeper.play("gather")


func _stall() -> Array:
	var tones: Array[Material] = [Make.wood(Color(0.74, 0.50, 0.29)), Make.wood(Color(0.66, 0.43, 0.24))]
	var dark := Make.wood(Color(0.42, 0.27, 0.16))
	var red := Make.mat(Color(0.80, 0.26, 0.20))
	var cream := Make.mat(Color(0.97, 0.91, 0.78))
	var gold := Make.mat(Color(1.0, 0.78, 0.28), 0.35)
	var glow := Make.mat(Color(1.0, 0.82, 0.45))
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.70, 0.30)
	glow.emission_energy_multiplier = 1.6
	var across := Vector3(0, PI / 2.0, 0)
	var out: Array = []
	for i in 6:
		out.append([Make.box(Vector3(0.5, 0.06, 2.9)), tones[i % 2], Vector3((i - 2.5) * 0.54, 0.0, -0.25)])
	# Counter.
	for i in 4:
		out.append([Make.box(Vector3(0.09, 0.2, 3.0)), tones[i % 2], Vector3(0, 0.13 + i * 0.22, 0.6), across])
	out.append([Make.box(Vector3(0.7, 0.08, 3.2)), dark, Vector3(0, 0.95, 0.38), across])
	for x in [-1.5, 1.5]:
		out.append([Make.cylinder(0.07, 0.08, 2.0, 8), dark, Vector3(x, 0.95, 0.72)])
		out.append([Make.cylinder(0.07, 0.08, 2.9, 8), dark, Vector3(x, 1.4, -1.3)])
	# Back wall and a striped awning, high at the back so you can see who's inside.
	for i in 6:
		out.append([Make.box(Vector3(0.06, 0.3, 3.0)), tones[i % 2], Vector3(0, 0.2 + i * 0.32, -1.36), across])
	for i in 8:
		var x := (i - 3.5) * 0.43
		var m := red if i % 2 == 0 else cream
		out.append([Make.box(Vector3(0.43, 0.05, 1.35)), m, Vector3(x, 2.68, -0.85), Vector3(0.18, 0, 0)])
		out.append([Make.sphere(0.21, 8), m, Vector3(x, 2.52, -0.2), Vector3.ZERO, Vector3(1.0, 0.8, 0.25)])
	# The board with the name on it.
	out.append([Make.box(Vector3(0.07, 0.52, 2.1)), dark, Vector3(0, 0.5, 0.69), across])
	for x in [-1.33, 1.33]:
		out.append([Make.cylinder(0.17, 0.17, 0.05, 16), gold, Vector3(x, 0.5, 0.67), Vector3(PI / 2, 0, 0)])
	# Lanterns, crates of vegetables, a barrel and sacks.
	for x in [-1.5, 1.5]:
		out.append([Make.box(Vector3(0.16, 0.22, 0.16)), glow, Vector3(x, 1.6, 0.9)])
		out.append([Make.cylinder(0.03, 0.14, 0.1, 6), dark, Vector3(x, 1.77, 0.9)])
	for side in [-1.0, 1.0]:
		for k in 3:
			out.append([Make.box(Vector3(0.66, 0.16, 0.7)), tones[k % 2], Vector3(side * 2.1, 0.1 + k * 0.18, 0.05)])
	for i in 3:
		out.append_array(HeldTool.pumpkin_pieces(0.2, Color(0.95, 0.48, 0.10), Vector3(-2.1 + (i - 1) * 0.2, 0.75 + (i % 2) * 0.14, 0.05 + (i % 2) * 0.12)))
	for i in 9:
		out.append([Make.cylinder(0.055, 0.015, 0.34, 7), Make.mat(Color(0.97, 0.52, 0.12)), Vector3(1.9 + (i % 3) * 0.17, 0.66, -0.15 + (i / 3) * 0.2), Vector3(PI / 2 + 0.3, i * 0.4, 0)])
	out.append([Make.cylinder(0.3, 0.3, 0.75, 14), tones[1], Vector3(2.1, 0.38, -0.85)])
	for y in [0.18, 0.58]:
		out.append([Make.cylinder(0.312, 0.312, 0.06, 14), Make.mat(Color(0.30, 0.30, 0.34)), Vector3(2.1, y, -0.85)])
	for i in 2:
		out.append([Make.sphere(0.3, 10), Make.mat(Color(0.86, 0.73, 0.50)), Vector3(-2.15, 0.26, -0.65 - i * 0.5), Vector3.ZERO, Vector3(1, 1.05, 0.9)])
	for i in 3:
		out.append([Make.cylinder(0.07, 0.07, 0.03 + i * 0.02, 12), gold, Vector3(-1.1 + i * 0.17, 1.0 + i * 0.01, 0.42)])
	return out


func _sign(far: float) -> void:
	var way := SPOT.normalized()
	var at := way * far
	# The nearest clear spot beside the straight line to the stall.
	for i in 24:
		var tried := way * (far + (i / 8) * 0.8) + way.orthogonal() * ceilf((i % 8) / 2.0) * 0.8 * (1.0 if i % 2 == 0 else -1.0)
		var clear := not scenery.near(tried.x, tried.y).any(func(h: Harvestable) -> bool:
			return Vector2(h.position.x, h.position.z).distance_to(tried) < (1.2 if h.kind == "tree" else h.reach))
		if clear and not terrain.in_river(tried.x, tried.y, 0.5):
			at = tried
			break
	var post := Node3D.new()
	post.position = Vector3(at.x, terrain.height(at.x, at.y), at.y)
	post.rotation.y = FACING
	add_child(post)
	post.top_level = true
	post.global_transform = Transform3D(Basis(Vector3.UP, FACING), Vector3(at.x, terrain.height(at.x, at.y), at.y))
	var wood := Make.wood(Color(0.74, 0.50, 0.29))
	var dark := Make.wood(Color(0.42, 0.27, 0.16))
	var mi := MeshInstance3D.new()
	mi.mesh = Make.merged([[Make.cylinder(0.06, 0.08, 1.5, 8), dark, Vector3(0, 0.72, 0)],
		[Make.box(Vector3(1.1, 0.42, 0.08)), wood, Vector3(0, 1.2, 0.07)],
		# Straight on this way.
		[Make.cylinder(0.0, 0.42, 0.36, 3), wood, Vector3(0, 1.62, 0.07), Vector3.ZERO, Vector3(1.0, 1.0, 0.12)]])
	post.add_child(mi)
	var words := Label3D.new()
	words.text = "Trader"
	words.font_size = 72
	words.outline_size = 0
	words.modulate = Look.INK
	words.pixel_size = 0.0042
	words.position = Vector3(0, 1.2, 0.13)
	post.add_child(words)
	_signs.append(post)
