# Wilderness Survival: project notes

A cosy forest survival game made in Godot 4.8.

**To play:** double-click `Play Wilderness Survival.bat`.

## Controls

| Key | What it does |
| --- | --- |
| W A S D / arrows | Walk |
| Shift | Run (uses food and water 1.5x as fast) |
| F | Pick up (hold to keep gathering), harvest, chop, mine, fish, cook, drink |
| 1 to 8 | Hold a hotbar item |
| Left click | Eat the food in your hand, or swing your tool |
| Tab (or I) | Open the backpack; drag items to move them |
| C | Open the crafting menu |
| Right click in backpack | Eat food |
| Esc | Close a menu |
| Mouse wheel | Zoom |
| F1 | Debug menu: sliders for drain rates, regrow times, speeds and more |

## How to play

1. Pick up loose sticks and stones near camp.
2. Press C and make an axe (3 sticks, 2 stones) and a pickaxe (3 sticks, 3 stones).
3. Chop trees, then pick the logs and sticks up off the ground. Mine boulders and pick up their stones the same way. Everything (trees, boulders, loose sticks and stones) comes back after 5 minutes.
4. Make a fishing pole (4 sticks, 1 wood), stand by the pond, press F to cast, and press F again when the "!" appears.
5. Cook at the campfire: 1 raw fish, or 5 berries.
6. Eat to keep your food bar up, and drink at the pond's edge with F to keep your water bar up. If either empties you walk slowly (you can't die).

A spear (4 sticks, 1 stone) can be made and swung; there is nothing to fight yet.

## Direction

Core mechanics first, polish later.

Look to aim for: the "Split-Level Lives" concept set, https://opengame.io/gui?set=split-level-lives

## Agreed next

1. Sound: birds, wind, waterfall, river, campfire, crickets, then footsteps and tool sounds. No music for now. Free recordings, each approved by the user before downloading.

## Other ideas (not built yet)

- Using wood to keep the campfire burning
- Day and night (the user has put this on hold for later)
- Animals to hunt or avoid (gives the spear a purpose)
- Building a shelter
- Saving your game (nothing is saved yet)
- Later polish: nicer models, possibly made in Blender

## Look of the menus

Carved wood and cream, set in `scripts/look.gd`. Food and water sit bottom left with no panel behind them. There is no berry counter, and no panel behind the hotbar.

## For Claude

- `scripts/camper.gd` is the character: body, walking, running, idling and every action, as poses with timings. `player.gd` moves it and sends a `stepped` signal with the ground type (grass, dirt, stone, water), ready for footstep sounds.

- The debug menu's defaults in `scripts/tuning.gd` are the real game balance. Debug changes are not saved, so ask the user for numbers they like and put them there.
- `terrain.gd` decides where the river runs; `river.gd` draws it.
- All shapes and icons are built by the scripts in `scripts/`; there are no imported art files.
- Automatic play test (saves screenshots):
  `godot --path . -s res://tests/smoke_test.gd -- <screenshot folder> [gather|camp|world|moves]`  (run the four parts side by side to save time)
