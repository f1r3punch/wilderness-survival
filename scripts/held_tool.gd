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
		var flesh := Make.mat(Color(0.86, 0.20, 0.20) if id == "steak" else Color(0.48, 0.24, 0.11), 0.5)
		var fat := Make.mat(Color(1.0, 0.90, 0.80) if id == "steak" else Color(0.86, 0.66, 0.38), 0.5)
		var bone := Make.mat(Color(0.99, 0.96, 0.9))
		Make.part(root, Make.cylinder(0.2, 0.2, 0.07, 12), fat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
		Make.part(root, Make.cylinder(0.165, 0.165, 0.085, 12), flesh, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.78))
		Make.part(root, Make.box(Vector3(0.24, 0.1, 0.035)), bone, Vector3(0, 0, -0.04))
		Make.part(root, Make.box(Vector3(0.035, 0.1, 0.14)), bone, Vector3(0, 0, 0.03))
	elif id in ["meat", "cooked_meat"]:
		var flesh := Make.mat(Color(0.86, 0.38, 0.34) if id == "meat" else Color(0.55, 0.29, 0.13), 0.5)
		Make.part(root, Make.sphere(0.12), flesh, Vector3.ZERO, Vector3.ZERO, Vector3(1.2, 0.9, 0.9))
		Make.part(root, Make.cylinder(0.025, 0.025, 0.2, 6), Make.mat(Color(0.97, 0.93, 0.85)), Vector3(0.2, 0, 0), Vector3(0, 0, PI / 2))
	else:
		var berry := Make.mat(Color(0.90, 0.12, 0.22) if id == "berries" else Color(0.72, 0.32, 0.10), 0.35)
		for at: Vector3 in [Vector3(-0.05, 0, 0), Vector3(0.06, 0, 0.02), Vector3(0, 0.07, 0), Vector3(0, 0, 0.08)]:
			Make.part(root, Make.sphere(0.06, 8), berry, at)
	return root


## Where the fishing line starts, relative to the rod.
const ROD_TIP := Vector3(0, 1.29, 0.54)
