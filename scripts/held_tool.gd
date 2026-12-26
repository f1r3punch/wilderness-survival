class_name HeldTool
## The 3D shape of whatever the camper is holding.

static func build(id: String) -> Node3D:
	var root := Node3D.new()
	var wood := Make.mat(Color(0.66, 0.43, 0.22))
	var metal := Make.mat(Color(0.78, 0.82, 0.88), 0.35)
	match id:
		"axe":
			Make.part(root, Make.cylinder(0.035, 0.035, 0.8, 7), wood, Vector3(0, 0.2, 0))
			Make.part(root, Make.box(Vector3(0.07, 0.24, 0.3)), metal, Vector3(0, 0.52, 0.12))
		"pickaxe":
			Make.part(root, Make.cylinder(0.035, 0.035, 0.8, 7), wood, Vector3(0, 0.2, 0))
			for side in [-1.0, 1.0]:
				Make.part(root, Make.cylinder(0.0, 0.055, 0.34, 6), metal, Vector3(0, 0.56, side * 0.16),
						Vector3(side * (PI / 2 + 0.25), 0, 0))
		"spear":
			Make.part(root, Make.cylinder(0.028, 0.028, 1.6, 7), wood, Vector3(0, 0.35, 0))
			Make.part(root, Make.cylinder(0.0, 0.08, 0.3, 6), metal, Vector3(0, 1.28, 0))
		"bow":
			var points: Array[Vector3] = []
			for i in 9:
				var a := lerpf(-1.1, 1.1, i / 8.0)
				points.append(Vector3(0, sin(a) * 0.72, cos(a) * 0.6 - 0.55))
			for i in 8:
				var along := points[i + 1] - points[i]
				var piece := Make.part(root, Make.cylinder(0.024, 0.024, along.length() + 0.02, 6), wood, (points[i] + points[i + 1]) / 2.0)
				piece.rotation.x = atan2(along.z, along.y)
			var cord := Make.mat(Color(0.95, 0.93, 0.85))
			Make.part(root, Make.cylinder(0.008, 0.008, points[8].y * 2.0, 4), cord, Vector3(0, 0, points[0].z))
		"arrow":
			Make.part(root, Make.cylinder(0.018, 0.018, 0.85, 6), wood, Vector3(0, -0.1, 0))
			Make.part(root, Make.cylinder(0.0, 0.05, 0.16, 5), metal, Vector3(0, 0.4, 0))
			var feather := Make.mat(Color(0.92, 0.30, 0.22))
			for turn in [0.0, PI / 2]:
				Make.part(root, Make.box(Vector3(0.14, 0.2, 0.012)), feather, Vector3(0, -0.42, 0), Vector3(0, turn, 0))
		"hoe":
			Make.part(root, Make.cylinder(0.032, 0.032, 1.15, 7), wood, Vector3(0, 0.25, 0))
			Make.part(root, Make.box(Vector3(0.24, 0.05, 0.26)), metal, Vector3(0, 0.8, 0.13), Vector3(0.35, 0, 0))
		"can":
			var tin := Make.mat(Color(0.36, 0.62, 0.72), 0.45)
			var rim := Make.mat(Color(0.26, 0.46, 0.56), 0.45)
			Make.part(root, Make.cylinder(0.13, 0.16, 0.28, 14), tin, Vector3(0, -0.16, 0.05))
			Make.part(root, Make.cylinder(0.025, 0.04, 0.36, 8), tin, Vector3(0, -0.08, 0.3), Vector3(0.8, 0, 0))
			Make.part(root, Make.cylinder(0.075, 0.03, 0.07, 10), rim, Vector3(0, 0.05, 0.44), Vector3(0.8, 0, 0))
			for z in [-0.06, 0.16]:
				Make.part(root, Make.cylinder(0.016, 0.016, 0.13, 6), rim, Vector3(0, 0.02, z))
			Make.part(root, Make.cylinder(0.02, 0.02, 0.26, 6), rim, Vector3(0, 0.08, 0.05), Vector3(PI / 2, 0, 0))
		"rod":
			Make.part(root, Make.cylinder(0.012, 0.035, 1.5, 6), wood, Vector3(0, 0.6, 0.25), Vector3(0.4, 0, 0))
	return root


## Food as it looks in the palm of the hand.
static func build_food(id: String) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0, -0.1, 0.04)
	if id in ["fish", "cooked_fish"]:
		var skin := Make.mat(Color(0.42, 0.72, 0.86) if id == "fish" else Color(0.86, 0.54, 0.20), 0.5)
		Make.part(root, Make.sphere(0.11), skin, Vector3.ZERO, Vector3.ZERO, Vector3(1.7, 0.85, 0.5))
		Make.part(root, Make.cylinder(0.0, 0.09, 0.12, 4), skin, Vector3(0.2, 0, 0), Vector3(0, 0, PI / 2), Vector3(1, 1, 0.35))
	elif id in ["venison", "cooked_venison"]:
		var flesh := Make.mat(Color(0.66, 0.15, 0.22) if id == "venison" else Color(0.40, 0.18, 0.09), 0.5)
		Make.part(root, Make.sphere(0.11), flesh, Vector3(-0.05, 0, 0), Vector3.ZERO, Vector3(1.5, 0.85, 0.9))
		Make.part(root, Make.cylinder(0.07, 0.03, 0.2, 8), flesh, Vector3(0.13, 0, 0), Vector3(0, 0, PI / 2))
		Make.part(root, Make.cylinder(0.018, 0.018, 0.24, 6), Make.mat(Color(0.97, 0.93, 0.85)), Vector3(0.27, 0, 0), Vector3(0, 0, PI / 2))
		Make.part(root, Make.sphere(0.035, 7), Make.mat(Color(0.97, 0.93, 0.85)), Vector3(0.39, 0, 0))
	elif id in ["steak", "cooked_steak"]:
		var raw := id == "steak"
		var flesh := Make.mat(Color(0.80, 0.13, 0.15) if raw else Color(0.42, 0.20, 0.09), 0.45)
		var fat := Make.mat(Color(1.0, 0.86, 0.74) if raw else Color(0.80, 0.55, 0.28), 0.5)
		var streak := Make.mat(Color(1.0, 0.66, 0.60) if raw else Color(0.19, 0.08, 0.04), 0.6)
		var steak := Node3D.new()
		steak.position.y = -0.04
		root.add_child(steak)
		Make.part(steak, Make.slab(Make.scaled(Make.steak_shape("fat"), 0.27), 0.085, 0.022), fat)
		for piece in ["meat", "loin"]:
			Make.part(steak, Make.slab(Make.scaled(Make.steak_shape(piece), 0.27), 0.1, 0.012), flesh)
		Make.part(steak, Make.slab(Make.scaled(Make.steak_shape("bone"), 0.27), 0.106, 0.008), Make.mat(Color(1.0, 0.97, 0.90) if raw else Color(0.93, 0.84, 0.68)))
		# Marbling, or marks from the grill.
		var lines: Array = [[-0.55, -0.27, 0.6], [-0.46, 0.04, 0.4], [-0.32, 0.24, 0.2], [0.44, -0.28, 0.0], [0.42, -0.02, 0.5]] if raw \
				else [[-0.58, -0.16, 1.05], [-0.30, 0.02, 1.05], [0.36, -0.06, 1.05], [0.62, -0.10, 1.05]]
		for l: Array in lines:
			Make.part(steak, Make.box(Vector3(0.07 if raw else 0.13, 0.006, 0.008 if raw else 0.02)), streak, Vector3(l[0] * 0.27, 0.101, l[1] * 0.27), Vector3(0, l[2], 0))
	elif id in ["meat", "cooked_meat"]:
		var flesh := Make.mat(Color(0.86, 0.38, 0.34) if id == "meat" else Color(0.55, 0.29, 0.13), 0.5)
		Make.part(root, Make.sphere(0.12), flesh, Vector3.ZERO, Vector3.ZERO, Vector3(1.2, 0.9, 0.9))
		Make.part(root, Make.cylinder(0.025, 0.025, 0.2, 6), Make.mat(Color(0.97, 0.93, 0.85)), Vector3(0.2, 0, 0), Vector3(0, 0, PI / 2))
	elif id == "carrot":
		Make.part(root, Make.cylinder(0.07, 0.012, 0.36, 9), Make.mat(Color(0.96, 0.50, 0.12)), Vector3(0, 0, 0), Vector3(0, 0, -PI / 2))
		for k in 3:
			Make.part(root, Make.sphere(0.035, 7), Make.mat(Color(0.30, 0.60, 0.22)), Vector3(-0.24, (k - 1) * 0.04, 0), Vector3(0, 0, (k - 1) * -0.4), Vector3(2.4, 0.7, 0.7))
	elif id in ["potato", "baked_potato"]:
		Make.part(root, Make.sphere(0.1), Make.mat(Color(0.80, 0.62, 0.38) if id == "potato" else Color(0.60, 0.37, 0.18)), Vector3.ZERO, Vector3.ZERO, Vector3(1.4, 0.9, 1.0))
		if id == "baked_potato":
			Make.part(root, Make.sphere(0.07), Make.mat(Color(1.0, 0.90, 0.55)), Vector3(0, 0.055, 0), Vector3.ZERO, Vector3(1.4, 0.6, 0.6))
	elif id in ["pumpkin", "roast_pumpkin"]:
		var mi := MeshInstance3D.new()
		mi.mesh = pumpkin(0.15, Color(0.95, 0.48, 0.10) if id == "pumpkin" else Color(0.70, 0.32, 0.10))
		root.add_child(mi)
	elif id == "stew":
		Make.part(root, Make.cylinder(0.17, 0.11, 0.12, 14), Make.mat(Color(0.62, 0.40, 0.22)))
		Make.part(root, Make.cylinder(0.15, 0.15, 0.02, 14), Make.mat(Color(0.86, 0.48, 0.16), 0.4), Vector3(0, 0.06, 0))
		for k in 5:
			Make.part(root, Make.sphere(0.03, 7), Make.mat([Color(1.0, 0.60, 0.12), Color(0.96, 0.86, 0.55)][k % 2]), Vector3(cos(k * 1.26) * 0.08, 0.07, sin(k * 1.26) * 0.08))
	elif id in ["turkey", "cooked_turkey"]:
		var skin := Make.mat(Color(0.94, 0.70, 0.60) if id == "turkey" else Color(0.68, 0.37, 0.14), 0.5)
		Make.part(root, Make.sphere(0.14), skin, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.85, 1.25))
		for side in [-1.0, 1.0]:
			Make.part(root, Make.sphere(0.06, 8), skin, Vector3(side * 0.11, 0.02, 0.1), Vector3.ZERO, Vector3(0.9, 0.9, 1.4))
			Make.part(root, Make.cylinder(0.015, 0.015, 0.12, 6), Make.mat(Color(0.97, 0.93, 0.85)), Vector3(side * 0.12, 0.04, 0.22), Vector3(PI / 2, 0, 0))
	else:
		var berry := Make.mat(Color(0.90, 0.12, 0.22) if id == "berries" else Color(0.72, 0.32, 0.10), 0.35)
		for at: Vector3 in [Vector3(-0.05, 0, 0), Vector3(0.06, 0, 0.02), Vector3(0, 0.07, 0), Vector3(0, 0, 0.08)]:
			Make.part(root, Make.sphere(0.06, 8), berry, at)
	return root


## A ribbed pumpkin sitting on the ground, `size` metres from its middle to its side.
static func pumpkin(size: float, color: Color) -> ArrayMesh:
	return Make.merged(pumpkin_pieces(size, color, Vector3.ZERO))


static func pumpkin_pieces(size: float, color: Color, at: Vector3) -> Array:
	var skin := Make.mat(color, 0.6)
	var stem := Make.mat(Color(0.32, 0.46, 0.18))
	var out: Array = []
	for i in 7:
		var a := i * TAU / 7.0
		out.append([Make.sphere(size * 0.58, 10), skin, at + Vector3(cos(a) * size * 0.45, 0, sin(a) * size * 0.45), Vector3.ZERO, Vector3(1.0, 1.3, 1.0)])
	out.append([Make.cylinder(size * 0.1, size * 0.17, size * 0.5, 6), stem, at + Vector3(0, size * 0.85, 0), Vector3(0.2, 0, 0.15)])
	return out


## Where the fishing line starts, relative to the rod.
const ROD_TIP := Vector3(0, 1.29, 0.54)
