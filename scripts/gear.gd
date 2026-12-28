class_name Gear
extends Node3D
## What she carries on the outside: two big things crossed on her back, two smaller ones at her hips, and the
## sway of her backpack. Each hangs from a point on her body as a weight that is really swung about: setting off,
## stopping, turning, jumping and every step move it, and it can't swing into her.
## Something new to wear, like a charm: hang() it with a spot from SPOTS or one of its own.

signal rattled(what: String, hard: float)  # "hip", "back" or "pack" knocked against her, 0 to 1

const BACK: Array[String] = ["spear", "bow", "rod", "hoe"]  # which kinds go where; the first two carried get the places
const HIPS: Array[String] = ["axe", "pickaxe", "torch", "can"]

## bone = what it's fastened to, at = where (on her standing straight), down = which way it hangs, long = to the weight,
## pull = how firmly it's drawn back to hanging straight, calm = how fast the swinging dies down, loose = it hangs by its
## own weight instead of being strapped on, far = how far it can swing, in radians.
const SPOTS := {
	"back_a": {"bone": "chest", "at": Vector3(0.0, 1.17, -0.145), "down": Vector3(-0.60, -0.80, 0.0), "long": 0.40, "pull": 260.0, "calm": 6.0, "loose": false, "far": 0.16},
	"back_b": {"bone": "chest", "at": Vector3(0.0, 1.17, -0.180), "down": Vector3(0.64, -0.77, 0.0), "long": 0.40, "pull": 210.0, "calm": 5.0, "loose": false, "far": 0.18},
	"hip_l": {"bone": "hips", "at": Vector3(0.190, 0.955, -0.085), "down": Vector3(0.10, -0.98, -0.17), "long": 0.36, "pull": 46.0, "calm": 2.6, "loose": true, "far": 0.75},
	"hip_r": {"bone": "hips", "at": Vector3(-0.190, 0.955, -0.085), "down": Vector3(-0.10, -0.98, -0.17), "long": 0.36, "pull": 40.0, "calm": 2.4, "loose": true, "far": 0.75},
	"pack": {"bone": "chest", "at": Woman.PACK_TOP, "down": Vector3(0, -1, 0), "long": 0.26, "pull": 170.0, "calm": 5.5, "loose": false, "far": 0.24},
}
## Where along each tool it's hung, how much smaller it's worn, and its turn about its own length.
const HUNG := {"axe": [0.52, 0.80, PI], "pickaxe": [0.55, 0.78, 0.0], "torch": [0.30, 0.80, 0.0], "can": [0.0, 0.80, PI],
		"spear": [0.50, 0.85, 0.0], "bow": [0.0, 0.88, PI / 2], "rod": [0.42, 0.85, PI / 2], "hoe": [0.42, 0.85, PI / 2]}
## How she takes a thing from each place and puts it back: which hand, how far above where it hangs she takes hold
## of it, which way her elbow goes, the movement (see Camper.TAKES), and how far
## the tool is tipped outward on its way past her.
const TAKEN := {
	"back_a": {"hand": "r", "grab": -0.33, "elbow": Vector3(-0.75, -0.15, -0.9), "move": "low", "tip": 1.0},
	"back_b": {"hand": "r", "grab": 0.40, "elbow": Vector3(-0.8, 0.75, 0.25), "move": "over"},
	"hip_l": {"hand": "l", "grab": -0.13, "elbow": Vector3(0.75, -0.1, -0.9), "move": "left"},
	"hip_r": {"hand": "r", "grab": -0.09, "elbow": Vector3(-0.75, -0.1, -0.9), "move": "right", "tip": 0.35},
	"pack": {"hand": "r", "grab": 0.0, "elbow": Vector3(-0.8, 0.75, 0.25), "move": "over"},  # out of the backpack, or nowhere special
}
const THICK := {"leather_jacket": 0.030, "linen_shirt": 0.008}  # clothes push things out
const DEEP := {"small_backpack": 0.138, "linen_backpack": 0.134, "leather_backpack": 0.118}  # and so does a pack
## How the things on a backpack hang, on top of what `at` says: the bedroll under it, and the trinkets.
const ROLL := {"bone": "pack", "down": Vector3.DOWN, "long": 0.079, "pull": 95.0, "calm": 3.0, "loose": true, "far": 0.95, "thick": 0.046}
const CHARM := {"bone": "pack", "down": Vector3.DOWN, "long": 0.045, "pull": 120.0, "calm": 2.0, "loose": true, "far": 1.1}
const WIDE := {"linen_backpack": 0.024, "leather_backpack": 0.024}  # tools at her hips hang clear of the bedroll's ends
const BEHIND := {"leather_jacket": 0.137, "undershirt": 0.121}  # how far back her clothes reach where the bedroll hangs

var woman: Woman
var hanging := {}  # spot -> Swing
var _worn := []
var _bob := 0.0  # the backpack riding up and down
var _bob_speed := 0.0
var _last_y := 0.0
var _last_rise := 0.0
var _steps := 0
var _still := 9.0  # seconds since her last step
static var _leather: StandardMaterial3D


class Swing:
	var id := ""
	var node: Node3D  # null for the backpack, which Woman bends herself
	var spot := {}
	var side := 0.0
	var at := Vector3.INF  # where the weight is, in the world
	var speed := Vector3.ZERO
	var hook := Vector3.INF
	var way := Vector3.DOWN  # which way it hangs now, on her own directions
	var quiet := 0.0


## Which tools show where when these are carried: spot -> item. The places of `away`, the ones in her hand, stay
## empty until they're back.
static func places(carried: Array, away: Array = []) -> Dictionary:
	var out := {}
	carried = carried + away.filter(func(id: String) -> bool: return not id in carried)
	for group: Array in [[BACK, ["back_a", "back_b"]], [HIPS, ["hip_l", "hip_r"]]]:
		var free: Array = group[1].duplicate()
		var rest: Array = []
		# A bow is always slung the same way, and so on, so things don't change places when one is taken out.
		for kind: String in group[0]:
			for id: String in carried:
				if Items.kind_of(id) != kind:
					continue
				var own: String = group[1][group[0].find(kind) % 2]
				if group[0].find(kind) < 2:
					out[own] = id
					free.erase(own)
				else:
					rest.append(id)
		for id: String in rest:
			if not free.is_empty():
				out[free.pop_front()] = id
	for spot: String in out.keys():
		if out[spot] in away:
			out.erase(spot)
	return out


func carry(carried: Array, away: Array = []) -> void:
	if [carried, away] == _worn:
		return
	_worn = [carried.duplicate(), away.duplicate()]
	var want := places(carried, away)
	for spot: String in ["back_a", "back_b", "hip_l", "hip_r"]:
		var id: String = want.get(spot, "")
		if hanging.has(spot) and hanging[spot].id != id:
			drop(spot)
		if id != "" and not hanging.has(spot):
			hang(spot, id, _tool(id, spot))


## Fastens something to a spot on her.
func hang(spot: String, id: String, thing: Node3D, how := {}) -> void:
	drop(spot)
	var s := Swing.new()
	s.id = id
	s.node = thing
	s.spot = how if not how.is_empty() else SPOTS[spot]
	s.side = signf(s.spot["at"].x)
	hanging[spot] = s
	if thing:
		add_child(thing)


func drop(spot: String) -> void:
	if hanging.has(spot):
		if hanging[spot].node:
			hanging[spot].node.queue_free()
		hanging.erase(spot)


func on_hips() -> bool:
	return hanging.has("hip_l") or hanging.has("hip_r")


func _tool(id: String, spot: String) -> Node3D:
	var root := Node3D.new()
	var tool := HeldTool.build(id)
	var how: Array = HUNG[Items.kind_of(id)]
	var turned := Basis(Vector3.UP, how[2]).scaled(Vector3.ONE * float(how[1]))
	tool.transform = Transform3D(turned, Vector3(0, -float(how[0]) * float(how[1]), 0))
	root.add_child(tool)
	if _leather == null:
		_leather = Make.mat(Color(0.30, 0.17, 0.09), 0.7)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.022 if spot.begins_with("hip") else 0.013
	ring.outer_radius = 0.036 if spot.begins_with("hip") else 0.027
	ring.rings = 14
	ring.ring_segments = 6
	if spot.begins_with("hip"):  # a loop on her belt
		Make.part(root, ring, _leather, Vector3(0, -0.055, 0))
		Make.part(root, Make.box(Vector3(0.014, 0.085, 0.034)), _leather, Vector3(-0.028 if spot == "hip_l" else 0.028, -0.02, 0))
	else:  # tied on in two places
		for y in [0.13, -0.15]:
			Make.part(root, ring, _leather, Vector3(0, y, 0))
	return root


## Where a tool goes when nothing else is in the way.
static func place_for(id: String, carried: Array, away: Array = []) -> String:
	var all := places(carried, away)
	for spot: String in all:
		if all[spot] == id:
			return spot
	return "pack"


## The tool itself as it hangs still at a spot, whether it's there now or not: where it is, which way it points, how
## big it's worn and how far along it she takes hold.
func hung(id: String, spot: String) -> Dictionary:
	if spot == "pack":
		return {"place": Transform3D(woman.turned("chest"), woman.spot("chest", Vector3(-0.17, 1.40, -0.16))), "size": 1.0, "along": 0.0, "real": false}
	var how: Dictionary = SPOTS[spot]
	var out: float = THICK.get(woman.outfit.get("body", ""), 0.0)
	var place: Vector3 = how["at"]
	if spot.begins_with("hip"):
		place.x += signf(place.x) * maxf(out, WIDE.get(woman.outfit.get("back", ""), 0.0))
	else:
		place.z -= maxf(out, DEEP.get(woman.outfit.get("back", ""), 0.0))
	var bone: String = how["bone"]
	var on := woman.turned(bone) if not how["loose"] else Basis.IDENTITY
	var rest := _upright(on, (how["down"] as Vector3).normalized())
	var tool: Array = HUNG[Items.kind_of(id)]
	var size: float = tool[1]
	var low := float(tool[0]) * size  # how far under the hook the tool's own middle is
	return {"place": Transform3D(rest * Basis(Vector3.UP, tool[2]), woman.spot(bone, place) - rest.y * low), "size": size, "along": float(TAKEN[spot]["grab"]) + low, "real": true}


## Each step shakes everything a little.
func step(running: bool) -> void:
	_steps += 1
	for spot: String in hanging:
		var s: Swing = hanging[spot]
		s.speed += woman.global_basis.orthonormalized() * Vector3(randf_range(-0.10, 0.10), 0, randf_range(-0.12, 0.04)) * (2.2 if running else 1.0)
	_still = 0.0
	# No two steps sound quite the same, and the lighter ones leave some things quiet.
	var hard := randf_range(0.6, 0.85) if running else randf_range(0.2, 0.45)
	if hanging.has("pack"):
		rattled.emit("pack", hard)
	if _on_back() and randf() < (0.8 if running else 0.4):
		rattled.emit("back", hard)
	if on_hips() and running and randf() < 0.5:
		rattled.emit("hip", hard * 0.8)


func _on_back() -> bool:
	return hanging.has("back_a") or hanging.has("back_b")


## Coming down from a jump shakes all of it at once.
func jolt(hard: float) -> void:
	for what: Array in [["pack", hanging.has("pack")], ["back", _on_back()], ["hip", on_hips()]]:
		if what[1]:
			rattled.emit(what[0], hard)


## Moves everything on by a moment, once her bones are in place.
func swing(delta: float) -> void:
	if not is_inside_tree() or delta <= 0.0:
		return
	delta = minf(delta, 0.05)
	if _still < 0.6 and _still + delta >= 0.6 and _steps > 2:  # she has stopped, and it all settles
		_steps = 0
		if _on_back() or on_hips():
			rattled.emit("back" if _on_back() else "hip", 0.1)
	_still += delta
	var pack: String = woman.outfit.get("back", "")
	if pack != (hanging["pack"].id if hanging.has("pack") else ""):
		for spot: String in hanging.keys():
			if spot == "pack" or spot.begins_with("on_pack"):
				drop(spot)
		if pack != "":
			hang("pack", pack, null)
			for each: Dictionary in Woman.dangling(pack):
				var thing := MeshInstance3D.new()
				thing.mesh = each["mesh"]
				var how: Dictionary = (ROLL if each["id"].ends_with("_roll") else CHARM).duplicate()
				how["at"] = each["at"]
				how["pull"] *= randf_range(0.8, 1.25)  # so that they don't all swing together
				hang("on_pack_" + each["id"], each["id"], thing, how)
	var out: float = THICK.get(woman.outfit.get("body", ""), 0.0)
	var frame := woman.global_transform
	var turned := frame.basis.orthonormalized()
	_ride(delta, frame)
	for spot: String in hanging:
		var s: Swing = hanging[spot]
		var bone: String = s.spot["bone"]
		if bone == "pack":  # after the pack itself
			continue
		var place: Vector3 = s.spot["at"]
		var down: Vector3 = (s.spot["down"] as Vector3).normalized()
		if s.side != 0.0:
			place.x += s.side * maxf(out, WIDE.get(pack, 0.0))
		elif spot != "pack":
			place.z -= maxf(out, DEEP.get(pack, 0.0))
			place.y += _bob if pack != "" else _bob * 0.6
		var on: Basis = woman.turned(bone)
		var hook := woman.spot(bone, place)
		var straight := on * down
		if s.spot["loose"]:
			# Its own weight pulls it straight down, and the thigh beside it pushes it along.
			straight = (turned.inverse() * Vector3.DOWN + Vector3(down.x, 0, down.z)).normalized()
			var thigh := woman.thigh("l" if s.side > 0.0 else "r")
			straight = straight.rotated(Vector3.RIGHT, thigh * 0.38)
		_move(s, spot, frame * hook, turned * straight, turned, delta, straight)
		if s.node:
			# Turned from hanging straight to how it hangs now, by the shortest way.
			var rest := _upright(on if not s.spot["loose"] else Basis.IDENTITY, down)
			var from := -rest.y
			s.node.transform = Transform3D(Basis(Quaternion(from, s.way)) * rest, hook)
	if hanging.has("pack"):
		var s: Swing = hanging["pack"]
		woman.sway_pack(Basis(Quaternion((woman.turned("chest") * Vector3.DOWN).normalized(), s.way)) * woman.turned("chest"), _bob)
		var on := woman.turned("pack")
		var lift := on * Vector3(0, _bob, 0)
		for spot: String in hanging:
			s = hanging[spot]
			if s.spot["bone"] == "pack":  # straight down by their own weight, wherever the pack leans
				var hook := woman.spot("pack", s.spot["at"]) + lift
				var straight := _clear(s, hook, turned.inverse() * Vector3.DOWN, on)
				_move(s, spot, frame * hook, turned * straight, turned, delta, straight)
				s.node.transform = Transform3D(Basis(Quaternion(on * Vector3.DOWN, s.way)) * on, hook)


## The nearest way something on the backpack can hang without going into the pack or into her.
func _clear(s: Swing, hook: Vector3, way: Vector3, on: Basis) -> Vector3:
	var mine := on.inverse() * way
	mine.y = minf(mine.y, -0.15)
	if s.spot.has("thick"):  # on two straps, so it hardly goes sideways
		mine.x = clampf(mine.x, -0.06, 0.06)
		mine = mine.normalized()
		var hips := woman.turned("hips").inverse()
		var middle := hips * (hook + on * mine * float(s.spot["long"]) - woman.spot("hips", woman.rest("hips")))
		var back := -float(BEHIND.get(woman.outfit.get("body", "undershirt"), 0.112)) - float(s.spot["thick"]) - woman.rest("hips").z
		var into := middle.z - back
		if into > 0.0:  # her bottom is in the way
			mine = (mine + on.inverse() * (hips.inverse() * Vector3(0, 0, -into)) / float(s.spot["long"])).normalized()
	elif absf(s.spot["at"].x) > 0.125:  # on the side of the pack
		mine.x = s.side * maxf(mine.x * s.side, 0.0)
	else:
		mine.z = minf(mine.z, 0.0)
	return on * mine.normalized()


## Directions for something hanging along `down`: its own length is y, and its front stays to her front.
func _upright(on: Basis, down: Vector3) -> Basis:
	var y := -(on * down).normalized()
	var z := on.z
	z = (z - y * z.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func _move(s: Swing, spot: String, hook: Vector3, straight: Vector3, turned: Basis, delta: float, mine: Vector3) -> void:
	var long: float = s.spot["long"]
	if s.hook == Vector3.INF or s.hook.distance_to(hook) > 1.2:  # just put on, or she was moved somewhere else
		s.hook = hook
		s.at = hook + straight * long
		s.speed = Vector3.ZERO
	var going := (hook - s.hook) / delta
	var steps := maxi(ceili(delta / 0.008), 1)
	var t := delta / steps
	for i in steps:
		var here := s.hook.lerp(hook, float(i + 1) / steps)
		s.speed += ((here + straight * long - s.at) * float(s.spot["pull"]) - (s.speed - going) * float(s.spot["calm"]) - s.speed * 0.22) * t
		s.at += s.speed * t
		# It stays on its strap.
		var way := (s.at - here).normalized()
		s.at = here + way * long
		var along := (s.speed - going).dot(way)
		s.speed -= way * along
	s.hook = hook
	s.quiet = maxf(s.quiet - delta, 0.0)
	var way := (turned.inverse() * (s.at - hook)).normalized()
	# Not into her, and not further than it could go.
	var stopped := false
	if s.spot["bone"] == "pack":
		way = _clear(s, woman.global_transform.affine_inverse() * hook, way, woman.turned("pack"))
	elif s.spot["loose"]:
		var least := absf(mine.x) * 0.35
		if way.x * s.side < least:
			way.x = least * s.side
			stopped = true
	elif way.z > mine.z:
		way.z = mine.z
	way = way.normalized()
	var angle := mine.angle_to(way)
	if angle > float(s.spot["far"]):
		way = mine.slerp(way, float(s.spot["far"]) / angle)
	var kept := hook + turned * way * long
	if kept.distance_to(s.at) > 0.0005:
		var push := (kept - s.at).normalized()
		var into := -(s.speed - going).dot(push)
		if into > 0.0:
			s.speed += push * into * 1.3
			if stopped and into > 0.16 and s.quiet <= 0.0:
				s.quiet = 0.28
				rattled.emit("hip", clampf(into * 0.9, 0.2, 1.0))
		s.at = kept
	s.way = way


## The pack rides up as she comes down, and drops as she rises.
func _ride(delta: float, frame: Transform3D) -> void:
	var y := (frame * woman.spot("chest", Woman.PACK_TOP)).y
	var rise := clampf((y - _last_y) / delta, -4.0, 4.0)
	var push := clampf((rise - _last_rise) / delta, -40.0, 40.0)
	_last_y = y
	_last_rise = rise
	for i in 3:
		var t := delta / 3.0
		_bob_speed += (-push * 0.35 - _bob * 420.0 - _bob_speed * 14.0) * t
		_bob += _bob_speed * t
	_bob = clampf(_bob, -0.022, 0.022)
