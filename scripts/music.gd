class_name Music
extends AudioStreamPlayer
## Quiet music that comes and goes: one piece, then a long stretch of just the forest, so it never
## wears you out. Plays sounds/music_*.ogg, never the same one twice running.

const FADE := 4.0

var gap := Vector2(70.0, 150.0)  # seconds of quiet between two pieces
var first := 25.0  # and before the first one
var hush := false  # fades away while something dangerous is going on
var _pieces: Array[AudioStream] = []
var _last := -1
var _wait := 0.0
var _loud := 0.0


static func has_any() -> bool:
	return ResourceLoader.exists("res://sounds/music_1.ogg")


func _ready() -> void:
	bus = "Music"
	var i := 1
	while ResourceLoader.exists("res://sounds/music_%d.ogg" % i):
		_pieces.append(load("res://sounds/music_%d.ogg" % i))
		i += 1
	_wait = first
	set_process(not _pieces.is_empty())


func _process(delta: float) -> void:
	_loud = move_toward(_loud, 0.0 if hush else 1.0, delta / FADE)
	volume_db = linear_to_db(maxf(_loud, 0.0001))
	if playing:
		return
	_wait -= delta
	if _wait > 0.0 or hush:
		return
	var i := randi() % _pieces.size()
	if i == _last:
		i = (i + 1) % _pieces.size()
	_last = i
	stream = _pieces[i]
	play()
	_wait = randf_range(gap.x, gap.y)
