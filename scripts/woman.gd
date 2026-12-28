class_name Woman
extends Node3D
## The camper herself: models/camper.glb, whose bones are bent to match Camper's poses.
## The trader has the same bones, so this moves him too, with another `model`.
## All directions here are hers: x to her left, y up, z forward.

const MODEL := preload("res://models/camper.glb")
const TRADER := preload("res://models/trader.glb")
const GRIP := Vector3(0.024, -0.070, 0.0)  # middle of the closed fist from the wrist, toward the palm
const UPPER := 0.26  # shoulder to elbow
const LOWER := 0.297  # elbow to the middle of the fist
const EYES_SHUT := 0.95
const PACK_TOP := Vector3(0, 1.31, -0.10)  # where a backpack hangs from
const STRAPS := {"undershirt": "worn_straps", "linen_shirt": "linen_straps", "leather_jacket": "leather_straps"}

## Things done with both hands on the tool. The poses say where along it the left one holds.
const BOTH_HANDS: Array[String] = ["chop", "mine", "hoe", "thrust", "reel", "cast"]

var model: PackedScene = MODEL
var _bones: Skeleton3D
var _index := {}
var _rest := {}  # bone -> where it is when she stands straight
var _turned := {}  # bone -> which way its axes point then
var _parent := {}
var _now := {}  # bone -> how it's turned this frame
var _at := {}  # bone -> where it is this frame
var _both := 0.0  # how much the left hand is holding the tool too
var _fist := {"r": 0.2, "l": 0.2}
var _palm_up := 0.0
var _tail := Vector2.ZERO
var _tail_speed := Vector2.ZERO
var _hips_y := 0.93
var _thighs := {"r": 0.0, "l": 0.0}
var outfit := {}
var _blades: Array[MeshInstance3D] = []  # of her ice skates


func _ready() -> void:
	scale = Vector3.ONE * 1.06
	var shape := model.instantiate()
	add_child(shape)
	_bones = shape.find_children("*", "Skeleton3D", true, false)[0]
	for loose: Node3D in shape.find_children("*", "MeshInstance3D", true, false).filter(_hangs):
		loose.free()  # Gear hangs these
	_free_packs()
	for i in _bones.get_bone_count():
		var id := _bones.get_bone_name(i)
		var rest := _bones.get_bone_global_rest(i)
		_index[id] = i
		_rest[id] = rest.origin
		_turned[id] = rest.basis.orthonormalized()
		var p := _bones.get_bone_parent(i)
		_parent[id] = "" if p < 0 else String(_bones.get_bone_name(p))
	wear({})


## Gives the backpacks a bone of their own, so they can sway on her back while the straps stay put.
func _free_packs() -> void:
	var chest := _bones.get_bone_global_rest(_bones.find_bone("chest"))
	_bones.add_bone("pack")
	var bone := _bones.find_bone("pack")
	var here := Transform3D(chest.basis, PACK_TOP)
	_bones.set_bone_parent(bone, _bones.find_bone("chest"))
	_bones.set_bone_rest(bone, chest.affine_inverse() * here)
	_bones.reset_bone_pose(bone)
	for mesh: MeshInstance3D in _bones.find_children("*backpack", "MeshInstance3D", true, false):
		var skin: Skin = mesh.skin.duplicate()
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) == &"chest":
				skin.set_bind_pose(i, here.affine_inverse() * chest * skin.get_bind_pose(i))
				skin.set_bind_name(i, &"pack")
		mesh.skin = skin


## The backpack turned a little on her back, and riding `up` or down.
func sway_pack(way: Basis, up: float) -> void:
	_face("pack", way)
	_bones.set_bone_pose_position(_index["pack"], _bones.get_bone_rest(_index["pack"]).origin + (_turned["chest"] as Basis).inverse() * Vector3(0, up, 0))


## Where a spot on her body is now. It's given as it is when she stands straight.
func spot(bone: String, at: Vector3) -> Vector3:
	return (_at[bone] as Vector3) + (_now[bone] as Basis) * (at - (_rest[bone] as Vector3))


func rest(bone: String) -> Vector3:
	return _rest[bone]


func turned(bone: String) -> Basis:
	return _now[bone]


## How far a thigh is swung: forward is negative.
func thigh(side: String) -> float:
	return _thighs[side]


## Shows her in these clothes: part of the body -> item. Where she wears nothing she has her old T-shirt and
## shorts, and bare feet. Skin that would be under something thick isn't drawn at all.
func wear(clothes: Dictionary) -> void:
	outfit = clothes
	if model != MODEL:
		return
	var body: String = outfit.get("body", "undershirt")
	var legs: String = outfit.get("legs", "shorts")
	var feet: String = outfit.get("feet", "feet")
	var shown := ["her", body, legs, feet]
	if body != "leather_jacket":  # short sleeves
		shown.append("arms")
	if legs == "shorts":
		shown.append("legs")
	if feet == "ice_skates":  # her boots, with blades under them
		shown.append("leather_boots")
		_fix_blades()
	if feet == "linen_shoes":  # they're low
		shown.append("ankles")
	if outfit.has("back"):  # the straps lie closely over whatever is under them
		shown.append_array([outfit["back"], STRAPS[body]])
	for mesh: Node3D in _bones.find_children("*", "MeshInstance3D", true, false):
		mesh.visible = String(mesh.name) in shown
	for each in _blades:
		each.visible = feet == "ice_skates"


func _fix_blades() -> void:
	if not _blades.is_empty():
		return
	for k: String in ["r", "l"]:
		var under := BoneAttachment3D.new()
		_bones.add_child(under)
		under.bone_name = "foot_" + k
		var blade := MeshInstance3D.new()
		blade.mesh = HeldTool.mesh("skate_blade")
		var bone := _bones.get_bone_global_rest(_index["foot_" + k])
		blade.transform = bone.affine_inverse() * Transform3D(Basis(Vector3.UP, 0.10 * (1.0 if k == "l" else -1.0)), Vector3(bone.origin.x, 0.004, bone.origin.z + 0.035))
		under.add_child(blade)
		_blades.append(blade)


static var _garments := {}
static var _dangling := {}  # backpack -> what hangs from it


static func _hangs(mesh: Node) -> bool:
	return String(mesh.name).begins_with("charm_") or String(mesh.name).ends_with("_roll")


## The bedroll and trinkets of a backpack: {id, mesh, at}, where `at` is the point each hangs from.
static func dangling(pack: String) -> Array:
	if _dangling.is_empty():
		var her := MODEL.instantiate()
		for each: MeshInstance3D in her.find_children("*", "MeshInstance3D", true, false).filter(_hangs):
			var of: String = each.get_meta("extras")["pack"]
			_dangling.get_or_add(of, []).append({"id": String(each.name), "mesh": each.mesh, "at": each.position})
		her.free()
	return _dangling.get(pack, [])


## One piece of clothing on its own, as it lies there: for pictures and for the ground.
static func garment(id: String) -> MeshInstance3D:
	if not _garments.has(id):
		var her := MODEL.instantiate()
		for each: MeshInstance3D in her.find_children("*", "MeshInstance3D", true, false):
			if String(each.name) == id:
				_garments[id] = each.mesh
		her.free()
	var out := MeshInstance3D.new()
	out.mesh = _garments[id]
	for each: Dictionary in dangling(id):
		var bit := MeshInstance3D.new()
		bit.mesh = each["mesh"]
		bit.position = each["at"]
		out.add_child(bit)
	return out


## Turns a bone to face `way`, and works out where that puts it.
func _face(id: String, way: Basis) -> void:
	_now[id] = way
	var up: String = _parent[id]
	if up != "":
		_at[id] = _at[up] + (_now[up] as Basis) * (_rest[id] - _rest[up])
		way = ((_now[up] as Basis) * (_turned[up] as Basis)).inverse() * way
	_bones.set_bone_pose_rotation(_index[id], (way * (_turned[id] as Basis)).get_rotation_quaternion())


func _turn(x: float, y := 0.0, z := 0.0) -> Basis:
	return Basis.from_euler(Vector3(x, y, z))


func bend(who: Camper, pose: Dictionary, delta: float, speed: float, blink: bool) -> void:
	var doing := who.doing()
	var action: String = doing[0]
	var ease_ := 1.0 - exp(-18.0 * delta)
	var lean: float = pose["lean"]
	var twist: float = pose["twist"]
	var roll: float = pose["roll"]

	# Legs first: her hips are as high as the straighter leg lets them be, so a foot is always down.
	var legs := {}
	var tall := {}
	for k: String in ["r", "l"]:
		var side := -1.0 if k == "r" else 1.0
		var open := _turn(0, side * (0.10 + float(pose["t" + k])), side * (0.025 - float(pose["in"]) + float(pose["w" + k])) - float(pose["x"]) / 0.845)
		var thigh := open * _turn(pose["h" + k])
		var shin := open * _turn(pose["h" + k] + pose["k" + k])
		legs[k] = [thigh, shin, open]
		tall[k] = -(thigh * (_rest["knee_r"] - _rest["leg_r"]) + shin * (_rest["foot_r"] - _rest["knee_r"])).y
	var toes: float = pose["toes"]
	var most := maxf(tall["r"], tall["l"])
	var under := 0.0
	for k: String in ["r", "l"]:
		var slope: float = pose["h" + k] + pose["k" + k]
		var lifted := smoothstep(0.02, 0.16, most - tall[k])
		var pitch := maxf(slope - 0.5, 0.0) + minf(slope + 0.35, 0.0) * 0.6
		pitch = lerpf(pitch, clampf(slope * 0.75, -0.25, 1.0), lifted)
		pitch -= toes * 0.55 * smoothstep(0.24, 0.50, -slope)  # toes up as the heel comes down
		_thighs[k] = pose["h" + k]
		var foot: Basis = (legs[k][2] as Basis) * _turn(pitch)
		legs[k].append(foot)
		for sole: Vector3 in [Vector3(0, -0.085, -0.06), Vector3(0, -0.085, 0.115)]:
			under = maxf(under, tall[k] - (foot * sole).y)
	if who.airborne:  # nothing to stand on: the legs tuck up under her instead
		under = 0.92
	elif who.swimming:
		under = 0.86
	elif who.sitting:  # on a log
		under = who.seat_high
	elif speed > 0.0:  # in the middle of a stride both feet can be off the ground
		under = maxf(under, who.hips)
	_hips_y = lerpf(_hips_y, under, 1.0 - exp(-70.0 * delta))

	var hips := Vector3(roll * 0.25 * (1.0 - speed) + float(pose["x"]), _hips_y, float(pose["z"]) - sin(maxf(lean, 0.0)) * 0.10 * (1.0 - speed))
	_at["hips"] = hips
	_bones.set_bone_pose_position(_index["hips"], hips)
	_face("hips", _turn(lean * 0.35, twist * (0.35 if action != "" else -0.4), roll * 0.4))
	_face("spine", _turn(lean * 0.65, twist * 0.45, roll * 0.7))
	_face("chest", _turn(lean, twist, roll))
	_face("head", (_now["chest"] as Basis) * _turn(pose["nod"], pose["look"] - twist * 0.7))
	_face("lids", (_now["head"] as Basis) * _turn(EYES_SHUT if blink else 0.0))
	for k: String in ["r", "l"]:
		_face("leg_" + k, legs[k][0])
		_face("knee_" + k, legs[k][1])
		_face("foot_" + k, legs[k][3])

	# The right arm, and the tool: the fist turns with it as far as a wrist can.
	var tool_ := who.tool_kind != ""
	var chest: Basis = _now["chest"]
	var arm := chest * _turn(pose["ar"], pose["yr"] * 0.6, -pose["or"])
	var fore := arm * _turn(pose["er"])
	var angle: float = pose["tool"] - pose["ar"] - pose["er"] - lean
	var wrist := fore * _turn(clampf(wrapf(angle - PI / 2, -PI, PI), -0.7, 0.7) if tool_ else 0.0)
	var held := fore * _turn(angle)
	var takes := who.reaching()  # a tool on its way from her back or hip to her hand, or back there
	var drawn: float = takes.get("drawn", 0.0)
	var there: float = takes.get("there", 0.0)
	if drawn > 0.0 and takes["hand"] == "r":
		var place: Transform3D = takes["place"]
		var reach := _reach(place * Vector3(0, takes["along"], 0), place.basis.y, "r", takes["elbow"])
		arm = Basis(Quaternion(arm).slerp(Quaternion(reach[0]), drawn))
		fore = Basis(Quaternion(fore).slerp(Quaternion(reach[1]), drawn))
		wrist = Basis(Quaternion(wrist).slerp(Quaternion(reach[2]), drawn))
	var lent := _lend("r", who, arm, fore, wrist)
	arm = lent[0]
	fore = lent[1]
	wrist = lent[2]
	_face("arm_r", arm)
	_face("elbow_r", fore)
	_face("hand_r", wrist)
	var fist: Vector3 = _at["hand_r"] + (_now["hand_r"] as Basis) * GRIP
	var in_hand := Transform3D(held * Basis(Vector3.UP, pose["edge"]), fist - held.y * float(pose["slide"]))
	if there > 0.0:
		var place: Transform3D = takes["place"]
		var size := lerpf(1.0, takes["size"], there)
		var way := Basis(Quaternion(in_hand.basis.orthonormalized()).slerp(Quaternion(place.basis.orthonormalized()), pow(there, 3.0) if takes["hand"] == "r" else there))  # upright while it's still behind her, so it never goes through her
		way = Basis(Vector3.BACK, float(takes["tip"]) * pow(sin(PI * there), 0.6)) * way
		var at := in_hand.origin.lerp(place.origin, there) + Vector3(0.02, 0.0, 0.13) * sin(PI * there)  # out in front of her on the way over
		if takes["hand"] == "r":  # it slides through her fist until she has it where she wants it
			at = (fist - way.y * float(takes["along"]) * there).lerp(place.origin, smoothstep(0.8, 1.0, there))
		in_hand = Transform3D(way.scaled_local(Vector3.ONE * size), at)
	who.hand.transform = in_hand
	who.forearm.transform = Transform3D(fore, _at["elbow_r"] + fore * Vector3(0, -0.145, 0))

	# The left arm, which joins in when a tool takes two hands.
	var pull: bool = who.tool_kind == "bow" and action == "shoot" and doing[1] < 0.325
	var winds := action == "bandage"  # the left hand goes round and round the right arm
	var sips: bool = action == "potion" and doing[1] > 0.14 and doing[1] < 0.86  # and lifts a bottle to her mouth
	var wants: bool = winds or sips or (tool_ and (action in BOTH_HANDS or who.fishing or pull)) or (drawn > 0.3 and takes["hand"] == "l")
	_both = lerpf(_both, 1.0 if wants else 0.0, ease_)
	arm = chest * _turn(pose["al"], pose["yl"] * 0.6, pose["ol"])
	fore = arm * _turn(pose["el"])
	_palm_up = lerpf(_palm_up, 1.0 if who.holding_food or action == "eat" else 0.0, ease_)
	var palm := fore * Basis(Vector3.UP, _palm_up * PI / 2)
	if _both > 0.01:
		var tool_at: Transform3D = who.hand.transform
		var along: float = pose["along"]
		var hold: Vector3 = tool_at * Vector3(0, along, 0)
		if who.tool_kind == "bow":
			hold = tool_at * Vector3(0, 0, -lerpf(0.24, 0.50, smoothstep(0.12, 0.28, doing[1])))
		elif who.tool_kind == "rod":
			hold = tool_at * Vector3(0, along, along * 0.27)
		if winds:
			var round_: Transform3D = who.forearm.transform
			who.winding = smoothstep(0.10, 0.92, doing[1]) * TAU * 3.0
			hold = round_ * Vector3(0.105 * cos(who.winding), lerpf(-0.05, 0.05, doing[1]), 0.105 * sin(who.winding))
			tool_at.basis = round_.basis
		elif action == "potion":
			var head: Basis = _now["head"]
			hold = (_at["head"] as Vector3) + head * Vector3(0.015, 0.075, 0.255)
			tool_at.basis = chest * _turn(-0.5)
		var reach := _reach(hold, tool_at.basis.y)
		arm = Basis(Quaternion(arm).slerp(Quaternion(reach[0]), _both))
		fore = Basis(Quaternion(fore).slerp(Quaternion(reach[1]), _both))
		palm = Basis(Quaternion(palm).slerp(Quaternion(reach[2]), _both))
	if drawn > 0.0 and takes["hand"] == "l":  # takes it off her hip and brings it over to the right hand
		var tool_at: Transform3D = takes["place"]
		if tool_ and there < 1.0:
			tool_at = Transform3D(who.hand.transform.basis.orthonormalized(), who.hand.transform.origin)
		var reach := _reach(tool_at * Vector3(0, lerpf(0.17, takes["along"], there), 0), tool_at.basis.y, "l", takes["elbow"] if there > 0.5 else Vector3(0.55, -1.0, -0.25))
		arm = Basis(Quaternion(arm).slerp(Quaternion(reach[0]), drawn))
		fore = Basis(Quaternion(fore).slerp(Quaternion(reach[1]), drawn))
		palm = Basis(Quaternion(palm).slerp(Quaternion(reach[2]), drawn))
	lent = _lend("l", who, arm, fore, palm)
	arm = lent[0]
	fore = lent[1]
	palm = lent[2]
	_face("arm_l", arm)
	_face("elbow_l", fore)
	_face("hand_l", palm)
	var at := Vector3(-GRIP.x, GRIP.y, 0)
	who.palm = _at["hand_l"] + palm * at
	if _palm_up > 0.5:  # food sits on the open palm
		at += Vector3(-0.045, 0, 0)
	who.off_hand.transform = Transform3D(fore.scaled_local(Vector3.ONE * 0.75), _at["hand_l"] + palm * at - fore * Vector3(0, -0.1, 0.04) * 0.75)

	_fist["r"] = lerpf(_fist["r"], 1.0 if tool_ else 0.12 if drawn > 0.3 and takes["hand"] == "r" else 0.40 + 0.35 * speed, ease_)
	_fist["l"] = lerpf(_fist["l"], 1.0 if wants else 0.32 if _palm_up > 0.5 else 0.40 + 0.35 * speed, ease_)
	for k: String in ["r", "l"]:
		var idle: Dictionary = who.pastimes.hand(k)
		if not idle.is_empty():
			_fist[k] = lerpf(_fist[k], idle["fist"], idle["much"])
		var way := 1.0 if k == "r" else -1.0
		var base: Basis = _now["hand_" + k]
		_face("knuckle_" + k, base * _turn(0, 0, way * _fist[k] * 1.25))
		_face("finger_" + k, base * _turn(0, 0, way * _fist[k] * 2.85))

	_swing_tail(delta, speed, lean)
	who.pastimes.props(self)


## The middle of a fist, as she is now.
func fist(side: String) -> Vector3:
	return (_at["hand_" + side] as Vector3) + (_now["hand_" + side] as Basis) * Vector3(GRIP.x if side == "r" else -GRIP.x, GRIP.y, 0)


## Lends an arm to whatever she's fiddling with (see Pastimes). Gives the upper arm, forearm and hand.
func _lend(side: String, who: Camper, arm: Basis, fore: Basis, hand: Basis) -> Array:
	var goes: Dictionary = who.pastimes.hand(side)
	if goes.is_empty() or float(goes["much"]) <= 0.0:
		return [arm, fore, hand]
	var where: Vector3 = goes["at"]
	if goes["bone"] != "":
		where = spot(goes["bone"], where)
	var out := -1.0 if side == "r" else 1.0
	var elbow: Vector3 = goes.get("elbow", Vector3(out * 0.7, -1.0, -0.15))
	var chest: Basis = _now["chest"]
	var reach: Array
	if goes.has("fingers"):  # a flat hand, turned at the wrist
		var on: Basis = Basis.IDENTITY if goes["bone"] == "" else _now[goes["bone"]]
		var y: Vector3 = -(on * (goes["fingers"] as Vector3))
		var x: Vector3 = on * (goes["palm"] as Vector3) * -out
		x = (x - y * x.dot(y)).normalized()
		var palm := Basis(x, y, x.cross(y))
		var shoulder: Vector3 = _at["chest"] + chest * (_rest["arm_" + side] - _rest["chest"])
		var to := where - palm * Vector3(-out * GRIP.x, GRIP.y, 0) - shoulder
		var lower := LOWER + GRIP.y
		var far := clampf(to.length(), 0.10, UPPER + lower - 0.004)
		to = to.normalized()
		var bend_ := acos(clampf((UPPER * UPPER + far * far - lower * lower) / (2.0 * UPPER * far), -1.0, 1.0))
		var down := chest * elbow
		down = (down - to * down.dot(to)).normalized()
		var a := to * cos(bend_) + down * sin(bend_)
		var f := (to * far - a * UPPER).normalized()
		var z := (f - a * f.dot(a)).normalized()
		var across := (-a).cross(z)
		reach = [Basis(across, -a, z), Basis(across, -f, across.cross(-f)), palm]
	else:
		reach = _reach(where, (goes.get("shaft", Vector3(0, 0.3, 1.0)) as Vector3).normalized(), side, elbow)
	var much := smoothstep(0.0, 1.0, goes["much"])
	return [Basis(Quaternion(arm.orthonormalized()).slerp(Quaternion((reach[0] as Basis).orthonormalized()), much)),
			Basis(Quaternion(fore.orthonormalized()).slerp(Quaternion((reach[1] as Basis).orthonormalized()), much)),
			Basis(Quaternion(hand.orthonormalized()).slerp(Quaternion((reach[2] as Basis).orthonormalized()), much))]


## Points an arm so its fist closes round `hold`, on something running along `shaft`.
## Gives the upper arm, forearm and hand.
func _reach(hold: Vector3, shaft: Vector3, side := "l", elbow := Vector3(0.55, -1.0, -0.25)) -> Array:
	var chest: Basis = _now["chest"]
	var shoulder: Vector3 = _at["chest"] + chest * (_rest["arm_" + side] - _rest["chest"])
	var out: Array = []
	var target := hold
	for tries in 2:
		var to := target - shoulder
		var far := clampf(to.length(), 0.12, UPPER + LOWER - 0.004)
		to = to.normalized()
		var bend_ := acos(clampf((UPPER * UPPER + far * far - LOWER * LOWER) / (2.0 * UPPER * far), -1.0, 1.0))
		var down := chest * elbow  # where the elbow would rather be
		down = (down - to * down.dot(to)).normalized()
		var a := to * cos(bend_) + down * sin(bend_)
		var f := (to * far - a * UPPER).normalized()
		var z := (f - a * f.dot(a)).normalized()
		var x := (-a).cross(z)
		var grip_z := (shaft - f * shaft.dot(f)).normalized()
		out = [Basis(x, -a, z), Basis(x, -f, x.cross(-f)), Basis((-f).cross(grip_z), -f, grip_z)]
		target = hold + (out[2] as Basis) * Vector3(GRIP.x if side == "l" else -GRIP.x, 0, 0)
	return out


## Her ponytail lags behind: a weight on a spring.
func _swing_tail(delta: float, speed: float, lean: float) -> void:
	var step := minf(delta, 0.033)
	var bounce := sin(_hips_y * 60.0) * 0.10 * speed
	var want := Vector2(0.28 * speed + bounce - lean * 0.5, -(_now["chest"] as Basis).get_euler().y * 0.35)
	_tail_speed += ((want - _tail) * 90.0 - _tail_speed * 9.0) * step
	_tail = (_tail + _tail_speed * step).clampf(-0.7, 0.7)
	var head: Basis = _now["head"]
	_face("tail1", head * _turn(_tail.x * 0.6, 0, _tail.y * 0.6))
	_face("tail2", head * _turn(_tail.x * 1.3, 0, _tail.y * 1.3))
