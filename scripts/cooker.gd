class_name Cooker
extends RefCounted
## What's on the campfire, or in a furnace: several things at once, done one after another. Whatever is
## ready waits there, and never burns, until the camper takes it.

const MOST := 10

var waiting: Array[String] = []  # what each one will be, the first of them being done now
var ready := {}  # what's finished -> how many
var progress := 0.0  # of the first one, 0 to 1


func room() -> int:
	return MOST - waiting.size() - count_ready()


func count_ready() -> int:
	var total := 0
	for id: String in ready:
		total += int(ready[id])
	return total


func is_empty() -> bool:
	return waiting.is_empty() and ready.is_empty()


func put(id: String) -> void:
	waiting.append(id)


## The same, from its recipe.
func put_on(recipe: Dictionary) -> void:
	put(recipe["makes"])


## How far the one in this place of `waiting` is, 0 to 1.
func part(i: int) -> float:
	return progress if i == 0 else 0.0


## Cooks for a moment. Gives what has just been finished, or "".
func cook(delta: float) -> String:
	if waiting.is_empty():
		return ""
	progress += delta / Tuning.num("cook_time")
	if progress < 1.0:
		return ""
	progress = 0.0
	var id: String = waiting.pop_front()
	ready[id] = int(ready.get(id, 0)) + 1
	return id


func save() -> Dictionary:
	return {"waiting": waiting.duplicate(), "ready": ready.duplicate(), "progress": progress}


func restore(data: Dictionary) -> void:
	for id: String in data.get("waiting", []):
		if Items.INFO.has(id):
			waiting.append(id)
	for id: String in data.get("ready", {}):
		if Items.INFO.has(id):
			ready[id] = int(data["ready"][id])
	progress = data.get("progress", 0.0)
