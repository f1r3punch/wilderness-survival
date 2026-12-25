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
