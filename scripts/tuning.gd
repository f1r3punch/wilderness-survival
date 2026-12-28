class_name Tuning
## Every number the debug menu can change. The defaults here are the real game balance.

## key, label, lowest, highest, step, unit, default
const SLIDERS: Array[Array] = [
	["food_drain", "Food drain", 0.0, 1.0, 0.1, "x", 0.3],
	["water_drain", "Water drain", 0.0, 1.0, 0.1, "x", 0.3],
	["run_drain", "Extra drain, running", 1.0, 5.0, 0.1, "x", 1.0],
	["food_gain", "Food from eating", 0.1, 5.0, 0.1, "x", 1.0],
	["water_gain", "Water per drink", 5.0, 100.0, 5.0, "", 50.0],
	["cook_time", "Cooking time", 0.5, 20.0, 0.5, "s", 3.0],
	["bite_time", "Longest wait for a fish", 0.5, 30.0, 0.5, "s", 7.0],
	["energy_drain", "Energy drain", 0.0, 10.0, 0.1, "x", 1.0],
	["energy_rest", "Energy from sitting, each second", 0.5, 30.0, 0.5, "", 3.0],
	["raw_keeps", "Days raw meat and fish keep", 0.1, 20.0, 0.1, "", 2.0],
	["plant_keeps", "Days fruit and vegetables keep", 0.1, 20.0, 0.1, "", 4.0],
	["cooked_keeps", "Days cooked food keeps", 0.1, 20.0, 0.1, "", 5.0],
	["larder_keeps", "Food keeps longer in a larder", 1.0, 10.0, 0.5, "x", 3.0],
	["compost_time", "Composting one thing takes", 1.0, 120.0, 1.0, "s", 15.0],
	["drying_days", "Days herbs and meat take to dry", 0.1, 10.0, 0.1, "", 2.0],
	["compost_boost", "Crops grow faster with compost", 1.0, 5.0, 0.1, "x", 2.0],
	["health_drain", "Health lost, starving", 0.0, 10.0, 0.1, "x", 1.0],
	["health_heal", "Healing speed", 0.0, 10.0, 0.1, "x", 1.0],
	["bleed_chance", "Bites that cause bleeding", 0.0, 100.0, 5.0, "%", 35.0],
	["bleed_time", "Bleeding lasts", 5.0, 120.0, 5.0, "s", 30.0],
	["bleed_drain", "Health bleeding takes", 0.0, 100.0, 1.0, "", 33.0],
	["potion_heal", "Health a potion gives", 5.0, 100.0, 5.0, "", 50.0],
	["linen_uses", "Bites linen clothes last", 1.0, 100.0, 1.0, "", 12.0],
	["linen_guard", "Full linen: bites hurt less", 0.0, 100.0, 5.0, "%", 20.0],
	["linen_bleed", "Full linen: less bleeding", 0.0, 100.0, 5.0, "%", 40.0],
	["linen_warm", "Full linen: warmth", 0.0, 100.0, 5.0, "", 45.0],
	["leather_uses", "Bites leather clothes last", 1.0, 100.0, 1.0, "", 30.0],
	["leather_guard", "Full leather: bites hurt less", 0.0, 100.0, 5.0, "%", 40.0],
	["leather_bleed", "Full leather: less bleeding", 0.0, 100.0, 5.0, "%", 65.0],
	["leather_warm", "Full leather: warmth", 0.0, 100.0, 5.0, "", 65.0],
	["dry_time", "Time between rain or snow", 20.0, 3000.0, 20.0, "s", 1300.0],
	["season_days", "Days in a season", 1.0, 20.0, 1.0, "", 10.0],
	["day_length", "One whole day lasts", 60.0, 3600.0, 60.0, "s", 600.0],
	["cold_drain", "Getting cold", 0.0, 5.0, 0.1, "x", 2.0],
	["fire_burn", "Campfire burns wood", 0.0, 1.0, 0.1, "x", 0.2],
	["torch_life", "A torch burns for", 10.0, 1200.0, 10.0, "s", 240.0],
	["walk_speed", "Walking speed", 0.3, 4.0, 0.1, "x", 1.0],
	["skate_speed", "Ice skating speed", 0.3, 3.0, 0.1, "x", 1.0],
	["run_speed", "Running speed", 1.0, 4.0, 0.1, "x", 1.7],
	["swim_speed", "Swimming speed", 0.5, 8.0, 0.1, "", 2.0],
	["game_speed", "Whole game speed", 0.2, 5.0, 0.1, "x", 1.0],
	["loot", "Items gathered", 1.0, 10.0, 1.0, "x", 1.0],
	["hits", "Hits to chop or mine", 1.0, 10.0, 1.0, "", 4.0],
	["stone_uses", "Uses of a stone tool", 5.0, 500.0, 5.0, "", 30.0],
	["iron_uses", "Uses of an iron tool", 5.0, 1000.0, 5.0, "", 100.0],
	["drop_life", "Dropped items vanish", 5.0, 900.0, 5.0, "s", 60.0],
	["bag_life", "Lost bag stays", 5.0, 900.0, 5.0, "s", 120.0],
	["loose_regrow", "Sticks & stones return", 5.0, 900.0, 5.0, "s", 900.0],
	["node_regrow", "Trees & boulders return", 5.0, 900.0, 5.0, "s", 900.0],
	["berry_regrow", "Berries return", 5.0, 900.0, 5.0, "s", 900.0],
	["herb_regrow", "Healing herbs return", 5.0, 900.0, 5.0, "s", 900.0],
	["crop_grow", "Crops take to grow", 5.0, 900.0, 5.0, "s", 600.0],
	["bunny_return", "Bunnies return", 5.0, 900.0, 5.0, "s", 900.0],
	["deer_return", "Deer return", 5.0, 900.0, 5.0, "s", 900.0],
	["bear_return", "Bear returns", 5.0, 900.0, 5.0, "s", 900.0],
	["gator_return", "Alligators return", 5.0, 900.0, 5.0, "s", 900.0],
	["turkey_return", "Turkeys return", 5.0, 900.0, 5.0, "s", 900.0],
	["wolf_return", "Wolves return", 5.0, 900.0, 5.0, "s", 900.0],
	["crow_visit", "Time between crows", 5.0, 600.0, 5.0, "s", 100.0],
	["bear_bite", "Health a bear bite takes", 0.0, 100.0, 1.0, "", 50.0],
	["gator_bite", "Health an alligator bite takes", 0.0, 100.0, 1.0, "", 30.0],
	["bear_speed", "Angry bear's speed", 1.0, 10.0, 0.1, "", 8.0],
	["wolf_bite", "Health a wolf bite takes", 0.0, 100.0, 1.0, "", 25.0],
	["music_volume", "Music volume", 0.0, 200.0, 5.0, "%", 50.0],
	["weather_volume", "Rain and wind volume", 0.0, 200.0, 5.0, "%", 40.0],
	["nature_volume", "Nature volume", 0.0, 200.0, 5.0, "%", 30.0],
	["cricket_volume", "Crickets volume", 0.0, 200.0, 5.0, "%", 25.0],
	["effects_volume", "Action volume", 0.0, 200.0, 5.0, "%", 60.0],
	["gear_volume", "Swinging gear volume", 0.0, 200.0, 5.0, "%", 100.0],
]

## The debug menu's categories: name -> the first slider in it. They follow the order of SLIDERS.
const GROUPS := {
	"Food and water": "food_drain",
	"Energy": "energy_drain",
	"Spoiling and compost": "raw_keeps",
	"Health and healing": "health_drain",
	"Clothes": "linen_uses",
	"Weather, cold and fire": "dry_time",
	"Moving and game speed": "walk_speed",
	"Gathering and tools": "loot",
	"Growing back": "loose_regrow",
	"Animals": "bunny_return",
	"Sound": "music_volume",
}

static var values := defaults()

## What each difficulty does: how hard bites hurt, how fast food and water run down, and how fast she gets cold.
const LEVELS := {
	"easy": {"bites": 0.6, "needs": 0.7, "cold": 0.6},
	"normal": {"bites": 1.0, "needs": 1.0, "cold": 1.0},
	"hard": {"bites": 1.4, "needs": 1.5, "cold": 1.5},
}
static var level := "normal"  # chosen for each saved game


## How much harder or easier something is at this difficulty: "bites", "needs" or "cold".
static func times(what: String) -> float:
	return LEVELS[level][what]


static func defaults() -> Dictionary:
	var d := {}
	for s in SLIDERS:
		d[s[0]] = s[6]
	return d


static func num(key: String) -> float:
	return values[key]
