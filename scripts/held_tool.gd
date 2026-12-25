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


## Where the fishing line starts, relative to the rod.
const ROD_TIP := Vector3(0, 1.29, 0.54)
