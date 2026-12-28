class_name Dryer
extends Cooker
## What hangs on a drying rack. Unlike in a pot, everything dries side by side, over whole days (see main.gd, _grow_old).

var parts: Array[float] = []  # how dry each one in `waiting` is, 0 to 1; `waiting` holds what was hung up, still raw
var wet := false  # it's raining or snowing on it: nothing dries


## What something turns into on the rack.
static func dried(raw: String) -> String:
	return "dried_herb" if raw == "herb" else "dried_meat"


func put_on(recipe: Dictionary) -> void:
	waiting.append(recipe["needs"].keys()[0])
	parts.append(0.0)


func cook(_delta: float) -> String:
	return ""


func part(i: int) -> float:
	return parts[i] if i < parts.size() else 0.0


## Lets everything dry for so many days. Gives what has just become ready.
func dry(days: float) -> Array[String]:
	var done: Array[String] = []
	if wet:
		return done
	for i in range(waiting.size() - 1, -1, -1):
		parts[i] += days / Tuning.num("drying_days")
		if parts[i] >= 1.0:
			var id := dried(waiting[i])
			ready[id] = int(ready.get(id, 0)) + 1
			done.append(id)
			waiting.remove_at(i)
			parts.remove_at(i)
	return done


## A line about how it's going, for the rack's panel.
func say() -> String:
	if waiting.is_empty():
		return "Everything here dries at the same time, in about %s days." % String.num(Tuning.num("drying_days"), 1).trim_suffix(".0")
	if wet:
		return "It's getting wet, so nothing dries now. A roof over the rack keeps it dry."
	var left: float = (1.0 - parts.max()) * Tuning.num("drying_days")
	return "The next is ready in less than half a day." if left < 0.5 else "The next is ready in about %s days." % String.num(left, 1).trim_suffix(".0")


func save() -> Dictionary:
	var data := super()
	data["parts"] = parts.duplicate()
	return data


func restore(data: Dictionary) -> void:
	super(data)
	var was: Array = data.get("parts", [])
	parts.clear()
	for i in waiting.size():
		parts.append(float(was[i]) if i < was.size() else 0.0)
