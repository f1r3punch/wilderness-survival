class_name Pier
extends Node3D
## A little wooden pier from the shore on camp's side of the lake out over deep water, for fishing. Alligators can't
## reach anyone on it. Lands from before it was thought of have none (SPOT is INF). Land says where it goes.

static var SPOT := Vector2.INF  # the middle of its shore end
static var WAY := Vector2.RIGHT  # from there out over the lake
const LONG := 7.2
const HALF := 0.85  # half its width
const TOP := 0.24  # how high the boards are; the water is at -0.22


static func built() -> bool:
	return SPOT != Vector2.INF


## Is this spot on it, give or take `extra`?
static func on(x: float, z: float, extra := 0.0) -> bool:
	if SPOT == Vector2.INF:
		return false
	var from := Vector2(x, z) - SPOT
	var out := from.dot(WAY)
	return out > -extra and out < LONG + extra and absf(from.dot(WAY.orthogonal())) < HALF + extra


func _ready() -> void:
	position = Vector3(SPOT.x, 0, SPOT.y)
	rotation.y = atan2(WAY.x, WAY.y)  # its own z runs out over the lake
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	var tones: Array[Material] = []
	for tone: Color in [Color(0.62, 0.45, 0.28), Color(0.56, 0.40, 0.25), Color(0.67, 0.50, 0.33)]:
		tones.append(Make.wood(tone))
	var post := Make.wood(Color(0.42, 0.28, 0.17))
	var rope := Make.mat(Color(0.80, 0.70, 0.48))
	Make.part(self, Make.box(Vector3(1.45, 0.08, 0.34)), tones[1], Vector3(0.03, 0.10, -0.22), Vector3(0, 0.02, 0))  # a step up
	for side: float in [-1.0, 1.0]:
		Make.part(self, Make.box(Vector3(0.12, 0.14, LONG - 0.1)), post, Vector3(side * 0.62, TOP - 0.14, LONG / 2.0))
	var many := int(LONG / 0.3)
	for i in many:
		var wide := 1.70 + dice.randf_range(-0.09, 0.07)
		Make.part(self, Make.box(Vector3(wide, 0.07, 0.272)), tones[dice.randi() % 3], Vector3(dice.randf_range(-0.03, 0.03), TOP - 0.035 + dice.randf_range(-0.008, 0.004), (i + 0.5) * LONG / many),
				Vector3(0, dice.randf_range(-0.02, 0.02), dice.randf_range(-0.008, 0.008)))
	for i in 5:
		var z := 0.35 + i * (LONG - 0.5) / 4.0
		var tall := 0.62 if i == 4 else 0.30 if i % 2 == 0 else 0.12  # the last two stand up, to tie a boat to
		for side: float in [-1.0, 1.0]:
			var long := TOP + tall + 1.9
			Make.part(self, Make.cylinder(0.085, 0.10, long, 9), post, Vector3(side * 0.86, TOP + tall - long / 2.0, z), Vector3(dice.randf_range(-0.03, 0.03), 0, dice.randf_range(-0.03, 0.03)))
			if tall > 0.2:
				for k in 3:
					Make.part(self, Make.cylinder(0.105, 0.105, 0.032, 10), rope, Vector3(side * 0.86, TOP + tall * 0.55 + k * 0.036, z))
	Make.bundle(self, "pier", true)
