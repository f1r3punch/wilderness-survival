class_name Structure
extends Node3D
## Anything the player can build, put down and pack up again. Add new kinds to KINDS and _build().

## footprint = how much room it needs (metres from its middle).
const KINDS := {
	"tent": {"footprint": 1.45, "spawn": true},
}

var kind := "tent"
var footprint := 1.45
var ghost := false  # see-through preview while choosing a spot
var _tints: Array[StandardMaterial3D] = []


static func create(new_kind: String, as_ghost := false) -> Structure:
	var s := Structure.new()
	s.kind = new_kind
	s.ghost = as_ghost
	s.footprint = KINDS[new_kind]["footprint"]
	return s


func is_spawn() -> bool:
	return KINDS[kind].get("spawn", false)


## Where someone stands when they step out of it.
func front() -> Vector3:
	return position + basis.z * (footprint + 0.6)


func _ready() -> void:
	match kind:
		"tent":
			_tent()
	if not ghost:
		add_to_group("structures")


func _mat(color: Color) -> StandardMaterial3D:
	var m := Make.mat(color)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ghost:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tints.append(m)
	return m


## Green when it can go here, red when it can't.
func tint(ok: bool) -> void:
	for m in _tints:
		m.albedo_color = Color(0.55, 1.0, 0.45, 0.45) if ok else Color(1.0, 0.3, 0.2, 0.45)


## A canvas ridge tent with its opening toward +Z.
func _tent() -> void:
	var canvas := _mat(Color(0.90, 0.78, 0.56))
	var shade := _mat(Color(0.74, 0.58, 0.38))
	var pole := _mat(Color(0.50, 0.32, 0.18))
	var half := 1.0  # half the width
	var tall := 1.55
	var deep := 1.15  # half the length
	var slope := atan2(half, tall)
	var side_length := Vector2(half, tall).length() + 0.12
	for side in [-1.0, 1.0]:
		Make.part(self, Make.box(Vector3(0.05, side_length, deep * 2.0)), canvas,
				Vector3(side * half * 0.5, tall * 0.5, 0), Vector3(0, 0, side * slope))
		# Darker hem along the ground.
		Make.part(self, Make.box(Vector3(0.07, 0.16, deep * 2.0 + 0.02)), shade,
				Vector3(side * (half - 0.04), 0.1, 0), Vector3(0, 0, side * slope))
		# Crossed poles poking out at both ends.
		for z in [-deep - 0.03, deep + 0.03]:
			Make.part(self, Make.cylinder(0.035, 0.045, side_length + 0.3, 7), pole,
					Vector3(side * half * 0.46, tall * 0.54, z), Vector3(0, 0, side * slope))
		# Door flaps, folded back.
		Make.part(self, _triangle(Vector3(side * half, 0, 0), Vector3(0, tall, 0), Vector3(side * half * 0.5, 0, 0.22)), shade,
				Vector3(0, 0, deep))
		for z in [-0.8, 0.8]:
			Make.part(self, Make.cylinder(0.025, 0.02, 0.24, 5), pole, Vector3(side * (half + 0.24), 0.08, z), Vector3(0, 0, side * -0.4))
	Make.part(self, Make.cylinder(0.04, 0.04, deep * 2.0 + 0.4, 7), pole, Vector3(0, tall + 0.03, 0), Vector3(PI / 2, 0, 0))
	Make.part(self, _triangle(Vector3(-half, 0, 0), Vector3(0, tall, 0), Vector3(half, 0, 0)), shade, Vector3(0, 0, -deep + 0.02))
	# Bedroll and pillow.
	Make.part(self, Make.box(Vector3(0.75, 0.1, 1.9)), _mat(Color(0.66, 0.27, 0.20)), Vector3(0, 0.07, 0.05))
	Make.part(self, Make.capsule(0.13, 0.6), _mat(Color(0.95, 0.90, 0.78)), Vector3(0, 0.17, -0.72), Vector3(0, 0, PI / 2))
	if not ghost:
		var shape := BoxShape3D.new()
		shape.size = Vector3(half * 1.8, 1.5, deep * 2.0)
		Make.solid(self, shape, Vector3(0, 0.75, 0))


func _triangle(a: Vector3, b: Vector3, c: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [a, b, c]:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()
