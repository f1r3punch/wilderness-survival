class_name Scenery
extends Node3D
## Scatters trees, boulders, grass, flowers and pond decorations.

var terrain: Terrain
var _rng := RandomNumberGenerator.new()
var _taken: Array[Vector3] = []  # x, z, radius
var harvestables: Array[Harvestable] = []
var pickups: Array[Pickup] = []


func _ready() -> void:
	_rng.seed = 1234
	_boulders()
	_trees()
	_clear_river()
	_pond_details()
	_grass()
	_flowers()
	_loose_things()


## Trees between the camera and the camper drop to bare trunks, so turning the view never hides them.
func clear_view(camper: Vector3, yaw: float) -> void:
	var toward := Vector2(sin(yaw), cos(yaw))
	for h in harvestables:
		if h.kind != "tree":
			continue
		var from := Vector2(h.position.x - camper.x, h.position.z - camper.z)
		var along := from.dot(toward)
		var blocking := along > -0.5 and along < 13.0 and absf(from.cross(toward)) < 2.6
		var parts := h.visual.get_children()
		for i in range(1, parts.size()):  # the first part is the trunk
			parts[i].visible = not blocking


## Marks a spot as used so nothing else is planted on top of it.
func reserve(x: float, z: float, radius: float) -> void:
	_taken.append(Vector3(x, z, radius))


func _free_spot(x: float, z: float, radius: float) -> bool:
	if terrain.pond_distance(x, z) < Terrain.POND_RADIUS + radius + 0.4:
		return false
	for t in _taken:
		if Vector2(x - t.x, z - t.y).length() < radius + t.z:
			return false
	return true


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.height(x, z), z)


func _trees() -> void:
	var trunk_mat := Make.mat(Color(0.40, 0.25, 0.15))
	var pine_mats: Array[Material] = [
		Make.leaves(Color(0.11, 0.31, 0.22), 0.012),
		Make.leaves(Color(0.16, 0.39, 0.22), 0.012),
		Make.leaves(Color(0.22, 0.42, 0.18), 0.012)]
	var round_mats: Array[Material] = [
		Make.leaves(Color(0.34, 0.52, 0.17), 0.016),
		Make.leaves(Color(0.62, 0.48, 0.14), 0.016),
		Make.leaves(Color(0.24, 0.46, 0.20), 0.016)]
	var placed := 0
	var tries := 0
	while placed < 230 and tries < 6000:
		tries += 1
		var angle := _rng.randf() * TAU
		var dist := 8.0 + pow(_rng.randf(), 0.7) * 33.0
		var x := cos(angle) * dist
		var z := sin(angle) * dist
		# Keep the side nearest the camera open so trees don't block the view.
		if dist < 17.0 and Vector2(x, z).normalized().dot(Vector2(0.5, 0.87)) > 0.4:
			continue
		if not _free_spot(x, z, 1.4):
			continue
		reserve(x, z, 1.4)
		placed += 1
		var node := Harvestable.new()
		var trunk := CylinderShape3D.new()
		trunk.radius = 0.35
		trunk.height = 3.0
		node.setup("tree", trunk, 1.5, 1.7)
		node.position = _ground(x, z)
		add_child(node)
		harvestables.append(node)
		var tree := node.visual
		tree.rotation.y = _rng.randf() * TAU
		tree.scale = Vector3.ONE * _rng.randf_range(0.8, 1.35)
		if _rng.randf() < 0.68:
			var m: Material = pine_mats[_rng.randi() % pine_mats.size()]
			Make.part(tree, Make.cylinder(0.14, 0.24, 1.3), trunk_mat, Vector3(0, 0.6, 0))
			for i in 3:
				Make.part(tree, Make.cylinder(0.0, 1.35 - i * 0.3, 1.5 - i * 0.15), m,
						Vector3(0, 1.6 + i * 0.8, 0), Vector3(0, i * 0.6, 0))
		else:
			var m: Material = round_mats[_rng.randi() % round_mats.size()]
			Make.part(tree, Make.cylinder(0.16, 0.28, 2.0), trunk_mat, Vector3(0, 0.95, 0))
			Make.part(tree, Make.sphere(1.15), m, Vector3(0, 2.7, 0))
			Make.part(tree, Make.sphere(0.8), m, Vector3(0.75, 2.3, 0.2))
			Make.part(tree, Make.sphere(0.75), m, Vector3(-0.65, 2.4, -0.35))
			Make.part(tree, Make.sphere(0.65), m, Vector3(0.1, 3.5, 0.15))



## Planted first and cleared after, so the rest of the forest stays exactly where it was.
func _clear_river() -> void:
	for h in harvestables.duplicate():
		var x: float = h.position.x
		var z: float = h.position.z
		if terrain.in_river(x, z, 0.9) or (h.kind == "tree" and terrain.hides_falls(x, z)):
			harvestables.erase(h)
			h.free()


func _boulder(x: float, z: float, size: float, mat: Material) -> void:
	var pos := _ground(x, z) + Vector3(0, size * 0.25, 0)
	var shape := SphereShape3D.new()
	shape.radius = size * 0.95
	var node := Harvestable.new()
	node.setup("rock", shape, size * 0.25, size * 1.1 + 0.9)
	node.position = _ground(x, z)
	add_child(node)
	harvestables.append(node)
	Make.part(node.visual, Make.rock(_rng.randi(), size), mat, pos - node.position,
			Vector3(0, _rng.randf() * TAU, 0), Vector3(1.15, 0.75, 1.0))
	reserve(x, z, size * 1.2)


func _boulders() -> void:
	var grey := Make.mat(Color(0.48, 0.47, 0.50))
	var warm := Make.mat(Color(0.55, 0.49, 0.44))
	# A few near camp and pond where you can see them from the start.
	_boulder(5.5, -5.0, 1.3, grey)
	_boulder(6.8, -4.0, 0.7, warm)
	_boulder(-12.6, -3.6, 1.2, warm)
	_boulder(-12.9, -1.9, 0.6, grey)
	_boulder(-2.0, -9.5, 0.9, warm)
	for i in 30:
		var x := _rng.randf_range(-26.0, 26.0)
		var z := _rng.randf_range(-26.0, 26.0)
		if Vector2(x, z).length() > 10.0 and _free_spot(x, z, 1.2):
			_boulder(x, z, _rng.randf_range(0.4, 1.1), grey if i % 2 == 0 else warm)


func _pond_details() -> void:
	var pad := Make.mat(Color(0.25, 0.55, 0.22), 0.7)
	var petal := Make.mat(Color(1.0, 0.74, 0.82))
	for i in 9:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(1.0, 3.0)
		var p := Vector3(Terrain.POND.x + cos(a) * d, Terrain.WATER_LEVEL + 0.04, Terrain.POND.y + sin(a) * d)
		var r := _rng.randf_range(0.22, 0.42)
		Make.part(self, Make.cylinder(r, r, 0.02, 12), pad, p)
		if i % 3 == 0:
			Make.part(self, Make.sphere(0.13, 8), petal, p + Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1, 0.65, 1))
	var reed := Make.leaves(Color(0.45, 0.55, 0.20), 0.08)
	var cattail := Make.mat(Color(0.38, 0.22, 0.10))
	var stone := Make.mat(Color(0.52, 0.50, 0.47))
	for i in 70:
		var a := _rng.randf() * TAU
		var d := Terrain.POND_RADIUS + _rng.randf_range(-0.35, 0.6)
		var x := Terrain.POND.x + cos(a) * d
		var z := Terrain.POND.y + sin(a) * d
		var wet := terrain.in_river(x, z, 0.2)
		# Reeds grow along the far bank only, leaving the near shore clear.
		if sin(a) < 0.1 or cos(a) < -0.5:
			var h := _rng.randf_range(0.5, 1.1)
			if wet:
				continue
			Make.part(self, Make.cylinder(0.0, 0.045, h, 5), reed, _ground(x, z) + Vector3(0, h * 0.45, 0))
			if i % 4 == 0:
				Make.part(self, Make.capsule(0.06, 0.28), cattail, _ground(x, z) + Vector3(0, h, 0))
		else:
			var size := _rng.randf_range(0.1, 0.26)
			if wet:
				continue
			Make.part(self, Make.rock(i, size), stone, _ground(x, z), Vector3.ZERO, Vector3(1, 0.6, 1))

	var flies := Make.particles(40, 5.0, 0.14, PackedColorArray([
			Color(1.0, 0.9, 0.4, 0.0), Color(1.0, 0.9, 0.4, 1.0), Color(0.8, 1.0, 0.4, 0.0)]))
	var proc: ParticleProcessMaterial = flies.process_material
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(6.0, 0.6, 6.0)
	proc.gravity = Vector3.ZERO
	proc.direction = Vector3(1, 0.3, 0)
	proc.spread = 180.0
	proc.initial_velocity_min = 0.1
	proc.initial_velocity_max = 0.35
	flies.position = Vector3(Terrain.POND.x + 1.0, 1.1, Terrain.POND.y)
	add_child(flies)


func _loose_things() -> void:
	# A starter set close to camp, then more scattered through the clearing.
	var near := {"stick": [Vector2(2.8, 3.6), Vector2(-2.6, 3.0), Vector2(4.6, -0.4), Vector2(0.8, -3.6), Vector2(-3.4, 4.6)],
			"stone": [Vector2(-1.2, 4.2), Vector2(3.4, 3.4), Vector2(2.6, -4.2)]}
	for item: String in near:
		for spot: Vector2 in near[item]:
			_pickup(item, spot.x, spot.y)
	for i in 26:
		var x := _rng.randf_range(-18.0, 18.0)
		var z := _rng.randf_range(-18.0, 18.0)
		if Vector2(x, z).length() > 5.0 and _free_spot(x, z, 0.5) and not terrain.in_river(x, z, 0.5):
			_pickup("stick" if i % 5 < 3 else "stone", x, z)


## Scatters a felled tree's logs and sticks along where it landed.
func drop_from_tree(loot: Dictionary, at: Vector3) -> void:
	var pieces: Array[String] = []
	for i in int(loot.get("wood", 0)):
		pieces.append("wood")
	pieces.append("stick")
	for i in pieces.size():
		# Laid out along the fallen trunk.
		var x := at.x - 0.7 - i * 0.45
		if terrain.pond_distance(x, at.z) < Terrain.POND_RADIUS + 0.3:
			x = at.x + 0.7 + i * 0.45
		_drop(pieces[i], 1 if pieces[i] == "wood" else int(loot["stick"]), x, at.z + randf_range(-0.5, 0.5))


## Leaves a broken boulder's stones in small piles where it stood.
func drop_from_boulder(loot: Dictionary, at: Vector3) -> void:
	var piles := 2
	var turn := randf() * TAU
	for i in piles:
		var a := turn + i * TAU / piles
		_drop("stone", int(loot["stone"]) / piles, at.x + cos(a) * 0.45, at.z + sin(a) * 0.45)


func _drop(item: String, amount: int, x: float, z: float) -> void:
	var p := Pickup.new()
	p.item = item
	p.amount = amount
	p.once = true
	var ground := _ground(x, z)
	p.position = ground + Vector3(0, 0.7, 0)
	p.rotation.y = randf() * TAU
	add_child(p)
	pickups.append(p)
	p.create_tween().tween_property(p, "position", ground, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Puts something on the ground without the bounce: meat, or a spear that has landed.
func leave(item: String, amount: int, x: float, z: float) -> void:
	var p := Pickup.new()
	p.item = item
	p.amount = amount
	p.once = true
	p.position = _ground(x, z)
	p.rotation.y = randf() * TAU
	add_child(p)
	pickups.append(p)


## Something thrown out of the backpack. It vanishes if nobody picks it up again.
func discard(item: String, amount: int, x: float, z: float) -> void:
	var p := Pickup.new()
	p.item = item
	p.amount = amount
	p.once = true
	p.discarded = true
	p.position = _ground(x, z)
	p.rotation.y = randf() * TAU
	p.expired.connect(func() -> void: pickups.erase(p))
	add_child(p)
	pickups.append(p)


func _pickup(item: String, x: float, z: float) -> void:
	var p := Pickup.new()
	p.item = item
	p.position = _ground(x, z)
	p.rotation.y = _rng.randf() * TAU
	reserve(x, z, 0.5)
	add_child(p)
	pickups.append(p)


func _grass() -> void:
	var blade := Make.cylinder(0.0, 0.05, 0.34, 4)
	var tuft := SurfaceTool.new()
	tuft.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := i * TAU / 5.0
		var lean := Basis(Vector3(cos(a), 0, sin(a)), 0.4)
		tuft.append_from(blade, 0, Transform3D(lean, lean * Vector3(0, 0.15, 0)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tuft.commit()
	var spots: Array[Transform3D] = []
	while spots.size() < 2600:
		var x := _rng.randf_range(-28.0, 28.0)
		var z := _rng.randf_range(-28.0, 28.0)
		if Vector2(x, z).length() < 3.8 or terrain.pond_distance(x, z) < Terrain.POND_RADIUS + 0.9:
			continue
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.4))
		spots.append(Transform3D(b, _ground(x, z)))
	mm.instance_count = spots.size()
	for i in spots.size():
		var at := spots[i].origin
		if terrain.in_river(at.x, at.z, 0.35):
			spots[i] = spots[i].scaled_local(Vector3.ONE * 0.001)  # no grass in the water
		mm.set_instance_transform(i, spots[i])
		var shade := _rng.randf_range(0.8, 1.2)
		mm.set_instance_color(i, Color(shade, shade, shade * 0.9))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = Make.leaves(Color(0.42, 0.60, 0.20), 0.25)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


func _flowers() -> void:
	var colors: Array[Material] = [
		Make.mat(Color(1.0, 0.88, 0.35)), Make.mat(Color(0.95, 0.95, 0.92)), Make.mat(Color(0.75, 0.55, 0.95))]
	var head := Make.sphere(0.07, 7)
	for c in 26:
		var cx := _rng.randf_range(-18.0, 18.0)
		var cz := _rng.randf_range(-18.0, 18.0)
		var mat: Material = colors[c % colors.size()]
		for i in 7:
			var x := cx + _rng.randf_range(-1.0, 1.0)
			var z := cz + _rng.randf_range(-1.0, 1.0)
			if not terrain.in_river(x, z, 0.4) and Vector2(x, z).length() > 4.0 and terrain.pond_distance(x, z) > Terrain.POND_RADIUS + 0.8:
				Make.part(self, head, mat, _ground(x, z) + Vector3(0, 0.22, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
