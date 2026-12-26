class_name WolfPack
extends RefCounted
## Two or three wolves that keep together. The pack has a home somewhere in the wilderness, and moves to a
## new one now and then while nobody is near, so you never know where you'll run into it.

const NOTICES := 12.0
const LOSES_YOU := 20.0
const FURTHEST := 74.0

var hunting: Hunting
var home := Vector2.INF
var post := Vector2.INF  # an iron mine this pack guards: it lives here and never moves on
var wolves: Array[Wolf] = []
var bite_wait := 0.0  # nobody bites again before this runs out
var calm := 0.0  # for this long the pack ignores people
var hunting_you := false
var _chasing := 0.0
var _check := randf()
var _stay := randf_range(150.0, 300.0)


## Finds the pack a new home, well away from the player, and puts the wolves there.
func move_out(from_player := 32.0) -> void:
	if post != Vector2.INF:
		if hunting.is_wild(post, 4.0):
			settle(post)
		else:
			_leave()
		return
	for i in 12:
		var spot := hunting.random_spot(Hunting.WILD_FROM + 7.0, FURTHEST, from_player)
		if spot == Vector3.INF or not hunting.can_stand(spot.x, spot.z, 0.4) or not hunting.is_wild(Vector2(spot.x, spot.z), 7.0):
			continue
		settle(Vector2(spot.x, spot.z))
		return
	_leave()


## Built over: nowhere wild is left just now, so the pack stays away.
func _leave() -> void:
	home = Vector2.INF
	for w in wolves:
		w.visible = false
		w.position = Vector3(0, -200, 0)


func settle(at: Vector2) -> void:
	home = at
	hunting_you = false
	_stay = randf_range(150.0, 300.0) if post == Vector2.INF else INF
	for i in wolves.size():
		var w := wolves[i]
		var spot := at
		for k in 10:
			var tried := at + Vector2.from_angle(i * 2.1 + k * 0.7) * ((1.6 if post == Vector2.INF else 3.6) + k * 0.2)
			if hunting.can_stand(tried.x, tried.y, 0.4):
				spot = tried
				break
		w.visible = w.alive
		w.settle_at(hunting.ground(spot.x, spot.y))


## Is the player somewhere the pack is willing to go?
func may_follow(who: Vector2) -> bool:
	return not hunting.truce and hunting.is_wild(who) and not hunting.torchlit(who)


func _nearest(who: Vector2) -> float:
	var best := INF
	for w in wolves:
		if w.alive:
			best = minf(best, w.flat().distance_to(who))
	return best


func update(delta: float) -> void:
	bite_wait = maxf(bite_wait - delta, 0.0)
	calm = maxf(calm - delta, 0.0)
	_stay -= delta
	_check -= delta
	if hunting_you:
		_chasing += delta
	if _check > 0.0:
		return
	_check = 0.2
	var who := Vector2(hunting.player.position.x, hunting.player.position.z)
	var d := _nearest(who)
	if (hunting_you or d < Torch.SCARES) and hunting.torchlit(who):
		_shy_away(who)
		return
	if hunting_you:
		if not may_follow(who) or d > LOSES_YOU or _chasing > 25.0:
			give_up()
		return
	# Somebody has built close to the pack's home, or it's simply time to move on.
	if home == Vector2.INF or not hunting.is_wild(home, 4.0) or _stay <= 0.0:
		if home == Vector2.INF or home.distance_to(who) > 45.0:
			move_out()
	for w in wolves:
		if not w.alive and w._gone >= Tuning.num("wolf_return") and home != Vector2.INF and home.distance_to(who) > 45.0:
			w.come_back(hunting.ground(home.x, home.y))
	if calm <= 0.0 and d < NOTICES and may_follow(who):
		anger()


## Growls, then comes after you.
func anger() -> void:
	calm = 0.0
	var who := Vector2(hunting.player.position.x, hunting.player.position.z)
	if hunting_you or not may_follow(who):
		return
	hunting_you = true
	_chasing = 0.0
	bite_wait = 0.0
	var first := true
	for w in wolves:
		if not w.alive:
			continue
		if first:
			hunting.noise.emit("wolf_howl", w.position, 3.0, 14.0)
			first = false
		w.set_state(Wolf.State.WARN)
	hunting.wolves_warned.emit()


func give_up(rest := 20.0) -> void:
	hunting_you = false
	calm = rest
	for w in wolves:
		if w.alive:
			w.set_state(Wolf.State.HOME)


## One of them fell: the others run for it.
func lose_nerve() -> void:
	hunting_you = false
	calm = 45.0
	for w in wolves:
		if w.alive:
			w.set_state(Wolf.State.SCARED)


## Fire! They run from it, and won't come near again while it burns.
func _shy_away(who: Vector2) -> void:
	if hunting_you:
		hunting.wolves_spooked.emit()
	hunting_you = false
	calm = maxf(calm, 4.0)
	for w in wolves:
		if w.alive and (w.state != Wolf.State.SCARED or (w._clock > 2.0 and w.flat().distance_to(who) < Torch.SCARES)):
			w.set_state(Wolf.State.SCARED)
