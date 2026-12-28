# Wilderness Survival: project notes

A cosy forest survival game made in Godot 4.8.

**To play:** double-click `Play Wilderness Survival.bat`.

**To try the iPad controls on the PC:** double-click `Try iPad controls.bat` (the mouse stands in for one finger, so two-finger moves only work on a real iPad).

## Controls

| Key | What it does |
| --- | --- |
| W A S D / arrows | Walk |
| Shift | Run (uses food and water 1.5x as fast) |
| (walk into deep water) | Swim; hold Shift for a front crawl, let go of the keys to stay afloat |
| F at a log by the campfire | Sit down and rest; F, or walking off, gets her up |
| Space, or the Jump button on the iPad | Jump over logs, stumps and small rocks, or up onto low things |
| F | Pick up (hold to keep gathering), harvest, chop, mine, fish, cook, drink, dig, plant, water, trade, use the crafting table, furnace and repair bench |
| 1 to 8 | Hold a hotbar item |
| Left click | Eat the food in your hand, swing your tool, stab with the spear, shoot the bow, or place a tent |
| Right click (spear in hand) | Throw the spear where the mouse points; pick it up again with F |
| R | Turn what you're placing (Shift and R turns furniture and tents a little at a time), or a new patch of soil; at empty soil, pick the next kind of seed |
| M, or click the small map | Open or close the big map |
| X | Pack up what you built, or remove a stump, bush or square of soil |
| Tab (or I) | Open the backpack; drag items to move them |
| C | Open the camp journal to make things |
| Right click in backpack | Eat food |
| H, or the ? button | Show or hide the list of controls |
| Esc, or the Menu button | Close a menu, or open the game menu (sound, keys, debug sliders) |
| Q and E, or drag with the middle mouse button | Turn the camera left and right |
| Mouse wheel | Zoom |
| F1 | Debug menu: sliders for drain rates, regrow times, speeds and more |

## Main menu

The game opens on the main menu: Continue, Worlds, Sound, Controls and Quit, over a camp at dusk. There are three worlds, one for each child. A new game asks for the season it starts in and how hard it is. Easy: bites hurt 40% less, and hunger, thirst and cold come slower. Hard: bites hurt 40% more, and all three come about half as fast again. Menu, then Main menu, saves and goes back.

## How to play

1. Pick up loose sticks and stones near camp.
2. Press C and make a stone axe (3 sticks, 2 stones) and a pickaxe (3 sticks, 3 stones).
3. Chop trees, then pick the logs and sticks up off the ground. Mine boulders and pick up their stones the same way. Everything (trees, boulders, loose sticks and stones) comes back after 15 minutes.
4. Make a fishing pole (4 sticks, 1 wood) at a crafting table, stand by the pond, press F to cast, and press F again when the "!" appears.
5. Cook at the campfire: 1 raw fish, or 5 berries. Put on up to 10 things at once (the All button fills it). You can walk away: finished food waits by the fire, never burns, and F picks it all up. Stay by the open panel and it goes straight into your backpack. If the fire goes out, cooking pauses.
6. Eat to keep your food bar up, and drink with F to keep your water bar up. If either is empty you walk slowly and lose health. With both over 40% you slowly heal.
7. At zero health you collapse and wake at your newest tent (or the campfire). You keep tools and packed tents, but your food and materials stay in a sack where you fell. It's marked on the map for 2 minutes, then it's gone.
8. Make a tent (6 sticks, 8 wood) at a crafting table, hold it, point with the mouse and press F. Green means it fits.
9. Hunt bunnies with the spear (2 hits; every animal shows a health bar once struck). Running scares them; walking straight up leaves just enough time to stab, or throw from further away. Cook the meat.
10. The campfire burns wood: a full fire lasts 8 minutes and each log adds 2. If it goes out you can't cook until you add wood (F at the fire, or F with wood in hand). Wood in a chest within 15 metres counts too.
11. Make a bow (5 sticks, 1 wood) and arrows (2 sticks, 1 stone and 1 feather make 4). Each arrow works once. The number on the bow is how many are left.
12. Deer live in the outer woods, most of them in a flower meadow (south-east of camp in the first land). They hear you from far away. It takes 4 hits to get a deer, which leaves 3 venison and a hide.
13. A bear lives in a rock cave (north-east of camp in the first land). Come close and it stands up and roars: run! A bite takes 50 health. If you shoot it, it gets angry and chases you anywhere until you're far away, at camp or under your own roof; shoot again and it comes back. Eight hits kill it (a bar shows how it's doing) and it leaves 4 steaks and 2 hides. Another moves in after 15 minutes. If it knocks you out, your things wait in a sack where you fell.
14. Meats differ: rabbit is a small meal, venison is juicy and helps thirst, steak fills you up most but makes you thirsty. Rabbits also leave fur.
15. Build a house (Make, then House): floors first, then walls, windows and doors on the sides of a floor, then roofs. There is one "Roof" piece that shapes itself: put one on each square and they join to fit the house, with sealed edges and nothing hanging indoors. Narrow wings get a ridge; wide houses are flat on top. To make the end of a wing a pointed log front, hold a roof, point at that end and press R (again to slope it). The flat roof is still there for when you want one. Roofs built before this take the new shape when the world is opened. Furniture goes exactly where you point, across the joins between floors too, and slides up against walls and other furniture instead of overlapping. Pieces snap together and the ground levels itself under a floor. F opens doors and chests. A bed (needs hide and fur) is where you wake up. A chest holds 16 stacks. While you are inside, the roof and the walls nearest the camera disappear (their bottom log stays) so you can see the room; turning the camera swaps which walls are hidden.
16. X packs up anything you built, digs out a stump, or removes a berry bush for good. Nothing grows back through a building.
17. Crafting and cooking also use what is in any chest within 15 metres (about six floor pieces). Your backpack is used first, then the nearest chest.

18. The trader's stall is out in the woods; a faint dirt road leads there from camp. The trader buys only: rabbit and turkey meat 1 coin, steak 2, venison 3, fur 1, wolf pelt 3, hide 4, fish 1, carrots and potatoes 2, pumpkins 3. He sells any seeds for 5 and iron ore for 15. He no longer sells logs, sticks or stone. "All" sells every full lot at once.
19. Farming: make a hoe (4 sticks, 2 stones) and, at a crafting table, a watering can (3 wood, 1 stone). Hold the hoe and press F to plow soil nearly anywhere; the ground levels itself. New squares click onto the sides of a field with no gaps. The first square lines up with a nearby house, and R turns it. At empty soil, a row of seed packets lets you choose what to plant; then press F. Fill the can at the pond or river (10 waterings), hold it and press F to water. A plant takes 10 minutes to grow and needs water twice; a blue drop above it means it's thirsty. Dry plants wait, they never die. Picking a plant also gives 1 to 3 of its seeds back, by chance. X removes empty soil; with the hoe in hand it digs up a plant too and gives the seeds back.
20. Vegetables can be eaten raw, sold, or cooked: a potato bakes at the campfire, and the stove makes the rest (see 58).
21. Crows come for vegetables that are well grown. You have about 12 seconds to run at one before it eats the plant. A scarecrow (5 sticks, 2 wood, 2 fur, under Structures) keeps them 9 metres away.
22. Wild turkeys live in small flocks. They take 2 hits, leave meat and feathers, and fly off when frightened.
23. Three packs of 2 or 3 wolves roam far out in the wilderness and move around, so you meet them by chance. Three more pairs guard the iron and stay beside it. They never come within 40 metres of the campfire or 26 metres of anything you've built. They growl first: run toward home. They wade through rivers after you, a bit slower than on land, but go round the lake. A bite takes 25 health. Eight hits bring a wolf down (2 steaks, a wolf pelt and a hide) and the others run away. If they knock you out, your things wait in a sack where you fell.

Coins and seeds are kept when you collapse, like tools. Your coins show in the top corner of the backpack.

24. The map starts hidden and fills in as you walk. The small map (bottom right) turns with the camera; the big one has north at the top. The trader, the bear's cave and the iron appear once you've found them.

25. Tools and weapons wear out, one use at a time (a blow, a shot, a cast, a square dug or watered). Stone ones last 30 uses, iron ones 100. The little bar on each tool shows how much is left, and a message warns you when it's nearly gone. A tool that breaks is gone for good.
26. The Make menu has the stone tools. Under Workshop it also has the crafting table (6 wood, 4 stone), the furnace (14 stone, 2 wood) and the repair bench (5 wood, 3 stone). Put them down anywhere, stand beside one and press F.
27. Iron ore is in rust-orange rocks: three spots far out in the wild, to the west, east and south, each guarded by two wolves, and two rocks beside the bear's cave. Any pickaxe works. Each rock leaves 4 ore and 2 stones.
28. The furnace melts 2 ore and 1 wood into an iron bar, up to 10 at once, and like the campfire it works on while you are away. The crafting table turns bars into iron tools, which also need wood, hide or a wolf pelt. Iron does twice the work of stone: half the blows for a tree, rock or animal. The iron fishing pole gets a bite twice as fast, and the iron watering can holds twice as much. Iron arrows hit harder still, and the bow uses them first.
29. The repair bench lists every worn tool and makes it like new for half of what it cost to make.

The game saves by itself every 10 seconds and when it is closed. Menu, then Start over, begins a new game in the same world (it asks first).

30. A whole day lasts 10 minutes: about 7 of daylight and 3 of night (the "One whole day lasts" slider under F1 changes it). Nights are really dark away from the campfire, with faint blue moonlight, and the animals act just the same. Fireflies come out only once it is night, the birds go quiet and the crickets take over. Stand by a tent or a bed at night and press F to sleep until morning; you wake a bit hungrier and thirstier. Sleeping does not hurry crops, regrowing or melting.

31. The forest has eleven kinds of tree: firs, pines, oaks, a maple, birches, willows by the water and a few dead ones. All give the same wood.

32. Torch: 2 sticks and 1 fur or cotton. It lights the dark for 4 minutes, in your hand or stood in the ground, and wolves are afraid of it (the bear isn't).
33. A bite sometimes makes you bleed (35 in 100): health drains for about 30 seconds and then it stops by itself. A bandage (3 herbs make 1) stops it at once. Under a quarter of your health the screen goes red at the edges and beats like a heart.
34. Healing herbs are the pink flowers in the woods. 3 herbs and 2 berries make a potion in a cauldron, which gives back 50 health. A bandage only stops bleeding. The trader sells bandages for 15 and potions for 20.
35. Cotton grows from seeds like the vegetables. The loom (6 wood, 6 sticks, under Workshop) turns 2 cotton into 1 linen. The crafting table makes linen into a shirt (3), trousers (3) and shoes (2).
36. Everyone starts in an old T-shirt and shorts, barefoot. The backpack shows you and what you wear. Full linen makes bites hurt 20% less, bleeding 40% less likely, and keeps you much warmer. Clothes wear out after about 12 bites; the repair bench mends them.
37. Seasons: spring, summer, autumn, winter, 10 days each, shown beside the bars. It rains in the first three (rain waters your crops) and snows in winter. The fourth bar is warmth. Cold nights, rain, snow and winter drain it; the campfire, linen clothes, a roof and a torch help. At zero you slow down and lose health.
38. In winter the pond freezes: you can walk on it, but not fish or drink there. The river still runs. Berries and vegetables don't grow until spring.
39. You start without a backpack, with only the eight places at the bottom. A small backpack (2 hide and 2 sticks) adds 12, a linen one (4 linen) adds 18, and a leather one (4 leather, 2 linen) adds 24. All three are made at the crafting table. Backpacks never wear out, and only come off when everything fits without them.
40. The tanning rack (6 sticks, 4 wood) turns a hide and a wood into leather. The crafting table makes it into a jacket (3 leather, 1 linen), trousers (3 and 1) and boots (2 and 1). Leather is warmer and tougher than linen.
41. The cauldron (2 iron, 6 stone, 3 sticks) brews potions. It has its own fire that burns wood, like the campfire, and takes it from chests too. More recipes can go there later.
42. The cozy carpet (4 linen, at the crafting table) lies on a wooden floor, and furniture can stand on it.
43. Wall candles (1 log, 1 stick and 1 fur or cotton make two; under House) hang on any wall of a house, on the side you're standing. They light the room at night.
44. The tools in your hotbar show on you: spear and bow crossed on your back, axe and pickaxe at your hips. The one in your hand leaves its place.
45. Fish jump in the pond and under the waterfall now and then.
46. Every new game makes a new land: the lake, river, waterfall, trader, bear's cave, iron and meadows are somewhere else each time. It has twice the ground of the first one, and a big lake with a pier. Lands from before 2026-12-27 keep their smaller lake without one. Games saved before this keep the first land and its pond.
47. Three alligators live in the lake of every new land. They float with their eyes and back showing, and sometimes lie in the sun on the bank. Come close and one opens its jaws and hisses: step back a few steps and it lets you be. Stay, and it lunges for 30 health. Six hits with a spear or arrows beat it, for 2 steaks and 2 hides, which wash up at the water's edge. Another moves in after 15 minutes. In winter they sleep under the ice.
48. When you change tools, she puts the old one back on her back or belt and reaches for the new one. Swinging, throwing or eating right away doesn't wait for it.
49. The lake of a new game holds twice the water it used to, and a small pier runs out from camp's side. Fish bite sooner there, and alligators can't reach you on it.
50. You can swim. Tools are put away while you do, and the water chills you. An alligator that spots a swimmer hisses first, then comes after them: head for the shore or the pier right away and you nearly always get out. Dawdling far out gets you bitten.
51. The fifth bar is energy. It runs down very slowly (about three days from full; running and swimming use more). When it's empty she yawns, walks slower, can't run, and the screen goes dark now and then like heavy eyelids. It never hurts her. Sitting on a log by the campfire fills it in about half a minute, and a night's sleep fills it completely.
52. Below 35% food her stomach growls, and below 35% water her mouth sounds dry, now and then until she eats or drinks.
53. The Make menu and the crafting table are a leather camp journal. Bookmarks along the top open each chapter, and so do the names on its contents page, which also say how many things in each you can make right now. The arrows at the bottom, or the mouse wheel over the book, turn a page. Every recipe has an ink drawing and slips of paper showing what it takes: green when you have enough, red when you don't. Press a card marked Make to make it. The book opens where you left it.
54. You can push through berry bushes. They bend, slow you down a little while you're among the leaves, rustle, and spring back up.
55. You step up and over the logs around the campfire. F beside one still sits you down. Bears wade through rivers too, like the wolves.
56. Left standing, she looks about, scratches, stretches, plays with her ponytail or hitches up her pack. Sitting by a lit fire she toasts a marshmallow and makes a s'more; in winter she holds her hands to the flames, rubs them and blows on them. It's only for show and stops as soon as you do something.
57. The "Grass" slider in the main menu's settings makes the grass thinner or thicker (0 to 150%). It starts at 100%, or 40% with the iPad controls.
58. The stove (16 stone, 3 iron bars, 4 wood, under Workshop) burns wood like the campfire and cooks the big meals: rabbit pie (rabbit, carrot, potato), baked fish supper (2 fish, potato, carrot), berry venison (venison, 3 berries, carrot), turkey dinner (turkey, pumpkin, 3 berries), stuffed pumpkin (pumpkin, bear steak, 3 berries), vegetable stew and roast pumpkin. They fill 50 to 95 of the food bar and give 10 to 28 energy. The campfire only cooks single things (fish, meats, potato, berries), which fill less and give little energy.
59. Put the stove in a house and its chimney grows up through the roof, whatever shape the roof has, and the smoke comes out on top. You already see it while you choose the spot.
60. Herb tea (3 dried herbs, on the stove) gives water, energy and warmth. Eating berries quenches a little thirst.
61. Food spoils: raw meat and fish after about 2 days, fruit and vegetables after 4, cooked meals after 5. A bar on the food shows how fresh it is. The larder (8 wood, 6 stone, 4 sticks, under Structures) keeps food three times as long.
62. The compost bin (5 wood, 4 sticks, under Structures) turns any food, spoiled or not, into compost: two foods make one. It smells while something is inside. Hold compost at plowed soil and press F: plants there grow twice as fast.
63. Ice skates (2 iron bars, 3 leather, 2 linen, at the crafting table) go on her feet. When the lake is frozen she skates: Shift goes fast, letting go keeps gliding, and pushing the other way brakes her to a full stop before she sets off again. Space (or Jump on the iPad) is a jump with a half turn: she lands skating backwards, and another jump turns her forwards. On land skates are slow to walk in.
64. Outdoors, anything can stand right up against a house or something else you built. It lines up with the wall and slides snug against it, never through it, and R still turns it. Only the place where a door swings stays free, and tents and beds need a step of room to get out.
65. Split a stack in the hotbar, backpack, chest, larder or compost bin: Shift-click it (on the iPad, hold a finger on it), pick how many with the slider, and press Split. Dragging one stack onto the other joins them again.
66. The drying rack (8 sticks, 2 wood, 1 fur or cotton, under Workshop) holds 10 herbs or pieces of raw rabbit, turkey, venison or steak. They all dry side by side in 2 days, also while she sleeps. Rain and snow stop the drying, unless there is a roof over the rack. Dried herbs are for tea; dried meat is a snack that makes her a little thirsty. Neither ever spoils. By day, in dry weather, a robin comes to sit on a rack that stands outdoors.
67. Every workshop station is a book now, in the same style as the crafting table: the furnace, loom, tanning rack, cauldron, stove, drying rack and repair bench. The left page shows the station, its fire with the button for more wood (cauldron and stove), and what is on it or ready. The right page has the recipe cards, each with a button for one and an All button. The stove and drying rack have bookmarks. The repair bench has a card for each worn thing and what mending it costs.

## Direction

Core mechanics first, polish later.

Single player only: two-iPad co-op was considered on 2026-12-25 and dropped because of complexity. This is the user's first project; keep adding content, making it more fun and polishing.

Look to aim for: the "Split-Level Lives" concept set, https://opengame.io/gui?set=split-level-lives

## Sound

Birds, wind, waterfall, river, pond, campfire, faint crickets, footsteps for each kind of ground, and every action. One quiet clarinet piece plays now and then, with long gaps, and fades away in danger. Volumes are in the F1 menu. The recordings are free ones from OpenGameArt; `sounds/CREDITS.md` lists them. The waterfall one legally needs its credit if the game is ever shared.

## Next

**Stove, spoiling food, compost, ice skates (2026-12-28).** A list from the user, all built and tested in a new big land with the PC and the iPad controls, not yet played by the user and not tried on a real iPad. Saved on this PC only, not on GitHub (nor are the lake water fix and the self-shaping roofs before it). The user chose: potato and berries stay on the campfire, a jump turns her round on skates, food spoils gently. Also done: the map no longer stops uncovering far out, and the wheel over an open menu no longer zooms the game.
- Ask the user: is skating fast enough ("Ice skating speed" under F1)? Does food spoil at the right pace? Do the skating sounds fit? They are cut from the user's own `IceSkate_1.wav` and `IceSkate_2.wav`.
- How it works: `skater.gd` (how she moves and her poses on the ice), `ice_marks.gd` (lines, spray, sounds), `stove_works.gd`, `flue.gd` (the chimney through the roof; `Builder._reach_roof` measures the roof), `compost_works.gd`. All the models come from `tools/blender/make_kitchen.py`. Test parts: `kitchen`, `skate`, `chimney`.
- Known: opening a saved world can write a harmless error about `_new_roofs` in `save_game.gd` to the log. Not fixed yet.

**Water on dry land, fixed (2026-12-28).** Most new maps had patches of water with straight edges near the lake: the lake's water is one flat square, and it showed in hollows in the ground. `natural_height()` in `terrain.gd` now keeps the ground under the square above the water. 235 of 242 maps checked had the fault, none after. Saved worlds are fixed too when opened (except under anything already built in such a hollow). Not on GitHub yet.

**Lighter grass (2026-12-28, picked by the user).** The dense grass was too heavy, so the user chose sample A, "storybook leaves", from three. It is in the game: 420 clumps of five broad leaves in each 6 metre square instead of 1250 clumps of six blades, drawn to 31 metres instead of 37, with colour worked out at the leaf corners. In snow the leaves shrink so the ground stays clean. A whole picture on the PC at full HD now takes about 7.5 to 9 ms of graphics work, down from about 10.5. Not tried on an iPad, where the "Grass" slider still starts at 40%. The other two samples are in commit history if wanted.

**Prettier world, idle habits and s'mores (2026-12-27).** The user asked for a richer storybook look: dense ankle-to-shin grass that bends in the wind and round her feet; painted grass, earth, rock, bark and wood surfaces; new Blender models for boulders, stones, iron veins, berry bushes, pier, campfire and logs; a trader's road with wheel ruts, puddles, pebbles, fences, a signpost and lamps lit at night. She also has idle habits, a real sit-down and get-up, and s'mores or hand warming by season. Not tried on a real iPad.

**New backpacks, dangling bedrolls, trinkets and straight legs (2026-12-27, approved by the user and in the game).** All three packs are the same size: Level 1 is old white hide with patches, Level 2 is blue and cream linen, Level 3 is leather. Every bedroll hangs under the pack and swings, and so do three little trinkets on each pack. The Level 2 shoes are a matching pair and the legs are straight. How it works: `tools/blender/make_packs.py -- packs.blend` makes the packs, and `clothes.py` (see the README in `tools/blender/blonde/`) takes that file as its last argument and writes `models/camper.glb`. Bedrolls and trinkets are loose objects there (`*_roll`, `charm_*`), each hung from its origin, with the pack's name in `pack`. `woman.gd` `dangling()` finds them and `gear.gd` swings them (`ROLL`, `CHARM`); `_clear()` there keeps them out of the pack and out of her. Tools at her hips hang a little further out with the two wider bedrolls (`WIDE`). The new packs add about 0.6 thousandths of a second to each picture on the user's PC, which is nothing to worry about. The menu pictures and the drawings in the journal were made again. No new sounds: ask the user whether the bell should tinkle (samples first).

**The camp journal (2026-12-27).** The user asked for the crafting menu to look like the book in The Forest and chose: a big book on the screen, a handmade camp journal, for the Make menu and the crafting table only, with the game still running. It replaced the old list with its All button. Its sounds are ElevenLabs recordings the user picked from samples (`tools/sounds/book.py`), and so is lighting a wall candle (`gear.py`). Built and tested, not yet played by the user and not tried on an iPad. Ask the user: do the pages turn at the right speed, and would they like a handwritten font (a free one would have to be downloaded)?

**New balance (2026-12-27).** The user picked new numbers from the F1 menu: longer days (10 minutes) and seasons (10 days), slower hunger and thirst, more water per drink, and everything grows or comes back more slowly. Energy runs down half as fast as before, so a full bar still lasts three of the longer days, as the user chose.

**Lake, pier, swimming, energy (2026-12-27).** Built and tested, on GitHub since 2026-12-27, not yet played by the user and not tried on an iPad. Ask the user:
- Does energy run down at the right speed? "Energy drain" and "Energy from sitting" are under F1, in the Energy group; "Energy now" sets the bar. "Swimming speed" is there too.
- Are the alligators, belly, dry mouth and swimming sounds too loud, too quiet or too often?
- Is it fair how alligators chase swimmers?

**Gear and zip sounds (2026-12-27).** Cut from four recordings the user gave (`MyCustomSoundPack` in their Downloads) by `tools/sounds/foley.py`: the backpack rustles with each step, belt tools clink when they really knock against her, the spear and bow straps jingle, everything rattles on landing and settles when she stops, and the backpack zips open and shut. All quieter when walking than running. Volume: `gear_volume` under F1. `Sounds.rattle()` plays them. Ask the user: too loud, too quiet or too busy?

**New lands, alligators and drawing tools (2026-12-27).** Built and tested, on GitHub since 2026-12-27, not yet played by the user and not tried on an iPad:
- Ask the user: is the bigger land too far to walk? Are three alligators, and their bite, about right? (Both sliders are under F1: `gator_bite`, `gator_return`.) Is changing tools quick enough?

**A livelier forest (2026-12-27).** Built and tested, on GitHub since 2026-12-27, not yet played by the user and not tried on an iPad:
- Walking is a real stroll at about half the old speed (`WALK` in `player.gd`), copied from a video the user chose: straight front leg, heel first, arms low and loose. Running is as fast as before.
- Tools and backpacks swing on her with real weight (`scripts/gear.gd`).
- Footprints in snow, sand and mud that fade, with puffs of snow, sand, dust, grass and water (`scripts/footsteps.gd`).
- Sunbeams morning and evening, mist at dawn, petals in spring, pollen in summer, leaves in autumn, butterflies, dragonflies over the pond, splashing rain, glittering snow and blowing powder (`scripts/ambience.gd`).
- Ask the user: is the walk too slow for long trips? Is there too much or too little of any effect?

**A brand new woman (2026-12-26, approved by the user).** She is sculpted from scratch in Blender to match the user's sample picture: straight dark brown hair tucked behind one ear, big grey-green eyes and full brows. She starts in a worn-out shirt and shorts, barefoot. The linen set is the picture's outfit: blue shirt, jeans, belt and reddish-brown shoes. The leather set is a furry winter outfit. The user rejected a version based on a downloaded model: **never use a model pack for characters.** Always show pictures and get a yes before replacing a character. **Next: the trader gets the same treatment**, starting with a picture from the user or a few simple questions. She has not been tried on an iPad yet: her model is heavier than the old one (about 60,000 triangles in linen and 77,000 in winter clothes, instead of 50,000).

**Her movement (2026-12-26).** She blends between walking, jogging and sprinting by speed, leans into turns, and swings tools with her whole body, both hands on the handle. No crouching (the user's choice).

**Pausing (2026-12-26).** The Escape menu pauses the whole game. The bag, the Make menu and the map don't (the user's choice).

**The chopping and mining ring:** a small ring beside a tree or rock fills with every hit and turns green when it's done (`scripts/work_ring.gd`).

**Speed and clean-up (2026-12-26).** Killing a rabbit froze the game for almost 2 seconds, and other animals and rocks hitched a little, because the things they leave were put together on the spot. They are now made once while the game loads. Animals, berry bushes, the camp, the cliff and the shore are drawn in far fewer pieces, and look the same. The rules for this are under "Keeping it quick" at the end of "For Claude".

**Last GitHub upload:** 2026-12-28, everything, with the lighter leaf grass. It includes the camp journal, the new balance, the new character with her clothes and backpacks, berry bushes and wading, and the prettier world with idle habits and s'mores. Nothing since the upload of 2026-12-26 has been tried on an iPad yet: check that it still runs smoothly there.

**Rain and snow** now come 1,300 seconds (a little over two game days) after the last ones stop: `dry_time` in `tuning.gd`. **The F1 menu** is in fold-out categories: a new slider goes in `SLIDERS` in `tuning.gd` next to others of its kind, and `GROUPS` names the first slider of each category.

**Sounds are finished.** Every sound on the list is picked and in the game, and every new one has an ElevenLabs take. The picks live in `tools/sounds/` (`PICKED` in `wild.py`, plus `more.py`, `garden.py`, `breaks.py`, `animals.py`, `hits.py` and the step scripts). A pick can be put back in the game with its `-- use` or `wild_use <name>` command. Old recordings are in `tools/sounds/originals`; copy a sound there before replacing it.
- Leave alone: grass footsteps, the user's own reel, the older sounds the user prefers for tool swings, fish biting, landing from a jump and watering, and the ElevenLabs drinking, wolf howl and growl, crow and gobble.
- The bleeding sound is Hurt_woman_3 from the user's own pack (MyCustomSoundPack in their Downloads), which has more sounds for later.
- Music: one 90 second clarinet piece, `sounds/music_1.ogg`. A second would be saved as `music_2.ogg`.
- ElevenLabs: about 4,060 credits used (of 10,000 on the free plan). Ask before spending more. Take one at a time; if it is busy, try again automatically. Never layer old recordings instead. Model `eleven_text_to_sound_v3`, node type `sfx`, flow `K10HkYEv9hlF7vSBlWZT`.
- The birds test failed once in five runs (its arrow missed the turkey). If it happens again, look at how that test aims.

**Waiting for the user** (from the 2026-12-26 playtest):

1. On the iPads: is the menu easy to tap, does snow run smoothly, is the volume comfortable?
2. Is 2 hide (two deer) too much for the first backpack?
3. How do the 10-minute day, 10-day seasons, cold and bleeding feel? They are sliders under F1, and F1 can also skip to the next season or start rain and snow.
4. Do the music and the hurt sound fit?
5. Does the hotbar click feel right? (Claude can't hear it.)
6. How do the numbers feel: bunny speed, fire burn time, health loss? Do the bear's roar and the bow sound right, and is the angry bear too scary or too easy for the kids? Night darkness is the two rows for 0.78 and 0.93 in `LOOKS` in `day_night.gd`.
7. How do farming, the trader's prices, the crows, turkeys and wolves feel? Are the wolves too scary for the kids? Are wolves at 8 hits and deer at 4 too hard?
8. Does the new blonde woman look right while playing, from every side and with each backpack?
9. Does the trader look right? Should there be a man or children to choose from as the player?

Settled on 2026-12-26: 30 uses for stone and 100 for iron tools feel good, and iron is not too hard to reach.

Sound notes: keep sharp highs out; sounds made from scratch "hurt my ears". `tools/sounds/eleven.py`, `wild.py` and `more.py` make the pages of samples to pick from, in `tools/sounds/samples` (not kept in Git; the old ones were deleted on 2026-12-26 and can be made again). Keep `tools/sounds/recordings`: those cost credits. Names in `BORROWED` in `sounds.gd` use an old sound until a file with their own name exists. Animal step loudness is set where each animal calls `hunting.step()`.

**New character (2026-12-27).** The player is now a blonde woman with a side ponytail, blue eyes, a blue and white T-shirt, ripped jeans and white sneakers. Tripo made her shape from the user's picture; her colours, hair strands, arms, blinking and bones were done in Blender. The user saw her and approved her before she went in. All three backpacks fit her.

**Her clothes (2026-12-27).** What she wears shows on her again, piece by piece, in any mix, with every backpack. The user approved pictures of the two new outfits first:
- Level 1 (nothing put on): a patched old T-shirt, ragged shorts and bare feet.
- Level 2, linen: the blue and white T-shirt, ripped jeans and white sneakers she came with.
- Level 3, leather: a caramel jacket with a fluffy cream collar and cuffs, leather trousers with knee patches, and boots with fur tops.
- The pictures of clothes and backpacks in the menus match. No logos or writing on clothes.
- Not tried on an iPad yet with these clothes (about 70,000 to 85,000 triangles, depending on what she wears).
- Tripo: use model H2.5, which allows 15 free downloads a month (one used in December 2026).

Tool wear, iron, the workshop, the Blender tools and the new camper were built on 2026-12-26, saved on this PC only.

Saving, bow, deer, bear, bigger map, houses, camera turning and crafting from chests were built on 2026-12-25 and uploaded to GitHub the same day.

Farming, the trader, turkeys, crows, scarecrows and wolves were built on 2026-12-25 too. They were uploaded to GitHub on 2026-12-26, together with the map, tool wear, iron gear, the workshop, the new camper, cooking several things at once, jumping and the wood footsteps. The iPads need that new build installed.

A second upload on 2026-12-26 added the ElevenLabs sounds, the new trader prices, harder bites, bending knees, day and night with fireflies and sleeping, the new trees and very dark nights. The iPads need this newer build.

The first playtest feedback round (map, little 3D icons, plowed soil, seed picker, dirt road instead of signposts, tougher animals, sack of dropped things, smaller bars at the top left, iPad button moved up) was also done on 2026-12-25, saved on this PC only.

## iPad version (started 2026-12-25)

- Every upload to GitHub makes GitHub's Mac build an iPad file (`.github/workflows/build-ios.yml`). When it succeeds, open Actions, then the newest run, then Artifacts: `WildernessSurvival-iOS-Unsigned`. Unzip it and give the `.ipa` inside to Sideloadly, which signs it with an Apple ID.
- With a free Apple ID the app stops opening after 7 days and must be installed again.
- The user chose to keep the GitHub repository public, which also keeps the builds free.
- Godot only prepares the Xcode project (`export_project_only`), because signing needs a developer account. The app icon is `icon.svg`; Godot refuses to export for iPad without one.
- Touch controls (added 2026-12-25, for kids of 5 and 8): invisible thumb stick on the lower left (push far to run), drag the right side to look, put two fingers down anywhere to turn and zoom like a map (twist and pinch), one big button that does whatever fits and takes out the right tool itself. Extra buttons: Menu, Bag, Make, Throw, Turn, Pack up.
- On the iPad, Controls and Debug sliders in the Menu open only after holding the Grown-ups button. Sound is open to everyone.
- The Menu has a button to switch between iPad controls and mouse and keyboard, any time. The game remembers the choice. On iPad controls it sits behind the Grown-ups button. (`set_touch` in `main.gd`; starting with `-- --touch` always begins on iPad controls.)
- Volumes, keys and look speed are remembered. Keys can be changed in Menu, then Controls.
- First successful iPad build and install: 2026-12-25. It runs on two iPads. Next: hear how the controls feel for the kids.
- To install again: download the newest build from GitHub Actions, unzip, open Sideloadly, plug in the iPad, pick the `.ipa`, press Start. Then trust the Apple ID on the iPad (Settings, General, VPN & Device Management) and turn on Developer Mode if asked.
- If Sideloadly says Apple error 1102, that Apple ID cannot be used; try another adult, personal one.
- If the PC does not see the iPad, try another cable. iTunes from apple.com must be installed.

## Agreed for later

- Everything built can be taken apart, including the starting campfire and its log seats, with many more structures to build, so the whole place is customizable (houses, bed and chest are done; the campfire can't be moved yet)

## Other ideas

- Later polish: nicer models for the animals, made in Blender like the camper and the tools

## Look of the menus

Carved wood and cream, set in `scripts/look.gd`. Health, food and water sit top left with no panel behind them. There is no berry counter, and no panel behind the hotbar.

## For Claude

- `scripts/land.gd` lays out the world from one number, saved with the game: the same number must always give the same land. Number 0 is the first, hand-made land, used by old saves and behind the main menu, and must never change. `Land.lay()` sets the places in `Terrain`, `Scenery`, `Trader`, `Player` and `WorldMap` before the ground is made. Changing how `_plan()` rolls its dice moves things in games people have already saved, so add new places at the end. The `land` part of the test checks this and the alligators.
- Lands with a number over `Land.MIDDLE` get the big lake and the pier (`scripts/pier.gd`: `SPOT`, `WAY`, `Pier.on()`); every other number must stay as it was.
- Swimming is in `player.gd` (`swimming`, `water_deep()`) and `camper.gd` (`_afloat()` lays her on the water, `_swim_pose()` has the breaststroke, front crawl and treading water). `Terrain.swims_at()` tells the lake where she is, or foam would cover her. Sitting is `sit()`/`stand()` in `player.gd` and `Campfire.SEATS`. Energy is `_tire()` in `main.gd`, the eyelids are `_blink()` in `vitals.gd`. The `lake` part of the test checks all of it.
- `scripts/gator.gd` is the alligator, built in code. Its skin in the water is drawn just before the water, or foam covers it; on land it wears a solid one, or it has no shadow.
- Taking tools out and putting them away: `TAKEN` in `gear.gd` (which hand, where it grabs), `TAKES` in `camper.gd` (her movement), `reaching()` and `_reach()` bring the hand to the tool, and `player.gd` (`hold`, `_swaps`) keeps the order. See it with `preview.gd`: `25 take spear bow iron_axe iron_pickaxe`, or `put`.
- `scripts/gear.gd`: something new to wear, like a charm, is one call to `hang()` with a spot in `SPOTS`. Each thing is a weight on a short string, and the backpack has its own bone (`pack`, added by `woman.gd` as the game loads). `scripts/ambience.gd` switches each effect off when its season, hour or weather isn't on. The house slot `wall` in `structure.gd` is for things that hang on walls. The `effects` part of the test checks all this. When running test parts side by side, give each its own folder, or their saved games clash.
- `scripts/camper.gd` holds the character's movement: `GAITS` is how she walks, jogs and sprints (blended by speed), each row also says how much she rises, how far the leg swings ahead, how bent the elbows are, how narrow the feet land and how far the toes lift; `ACTIONS` every action as poses with timings, and `blow()` says when a swing lands. `scripts/woman.gd` bends the bones of the player's model to those poses (feet stay on the ground, left hand joins the tool). The trader has his own model with the same bones (`model` in `camper.gd`).
- `player.gd` moves it and sends a `stepped` signal with the ground type (grass, dirt, stone, water) for footstep sounds.
- `scripts/touch.gd` is the iPad controls, `scripts/settings.gd` the game menu. `-- --touch` turns touch mode on; the `touch` test part needs it.
- `scripts/sounds.gd` plays everything. Files named `chop_1`, `chop_2` and so on in `sounds/` are picked at random by `play("chop")`.

- `scripts/structure.gd` holds every kind of building (add to KINDS and give it a shape); `builder.gd` previews, places and packs them up. The campfire is not a Structure yet. `Terrain.add_pad()` levels the ground under each floor, and `Scenery.settle()` moves grass and flowers to match.
- `scripts/hunting.gd` runs the animals (`bunny.gd`, `deer.gd`, `bear.gd`, `turkey.gd`, `wolf.gd`, `crow.gd`, all built on `animal.gd`) and everything thrown or shot.
- `scripts/farm.gd` owns the garden (`soil.gd` is one square) and sends the crow. `wolf_pack.gd` decides where a pack lives and when it chases; `Hunting.is_wild()` is the rule that keeps wolves away from home (the user insists on it). `trader.gd` is the stall (the road is `Terrain.ROAD`); prices are `SELL` and `BUY` in `items.gd`.
- `scripts/day_night.gd` is the clock, the sky and the one light that is both sun and moon (`LOOKS` is its colours through the day). `scripts/fireflies.gd` has the bugs. Animal steps go through `Hunting.step()`, which leaves out far ones.
- Trees are made by `tools/blender/make_trees.py` into `models/trees`; `scenery.gd` decides which kind stands where. See them all with `preview.gd` and the word `trees`. Where trees stand must not change, or saves stop fitting.
- `scripts/weather.gd` decides the season, the weather and how cold it is (`LOOKS` has a row for each season), and tells the shaders through `shaders/seasons.gdshaderinc`. `main.gd` (`chill`, `_keep_warm`) works out the warmth bar. Snow on stones and roofs is `shaders/frost.gdshader`, laid over them only while there is snow.
- **The camper is the blonde woman in `tools/blender/blonde/`** (read its README; `her.blend` is the finished model). Do not run `make_woman.py`: it would put the old dark-haired woman back over `models/camper.glb`. `clothes.py` there cuts her outfit into linen pieces, makes the worn-out and leather clothes and writes `models/camper.glb`. `woman.gd` `wear()` picks which pieces show: skin under thick clothes isn't drawn, and there are three sets of straps, one for each top. Check them with `preview.gd`: `25 outfits` for ten mixes from both sides, or add clothes after `poses 0` or `stride 0`. Worn things live in `inventory.slots[32]` to `[35]`; the last is the backpack, and `inventory.room()` is how many places can be used. `change_pack()` puts one on or off. `scripts/vitals.gd` draws the red and frosty screen edges.
- The drying rack: `scripts/dryer.gd` is what hangs on it and how dry it is (`_dry()` in `main.gd` moves it on, by the day), `scripts/drying_works.gd` shows it and has the robin, `tools/blender/make_drying.py` makes the models. How long it takes is "Days herbs and meat take to dry" in the debug menu. Splitting stacks is `ask_split()` and `split_off()` in `hud.gd`. Test parts: `dry` and `split`.
- Herbs, bottles, bandages, cotton, linen and the loom are made by `tools/blender/make_items.py`.
- `scripts/book.gd` is the camp journal: `CHAPTERS` has each chapter's colour, bookmark picture and tip, and `hud.gd` (`_book()`) fills it from the recipes in `items.gd`. A new recipe turns up by itself but needs an ink drawing: `tools/make_icons.gd -- big <folder> <id>`, then `make_book.py -- ink <folder>`, then import with mipmaps on, as the others in `icons/book` have. A turning page is a `CanvasGroup` bent by `shaders/page_turn.gdshader`; the new pages can be pressed before it lands. The `book` part of the test checks it, also with `--touch`.
- The stations' books are the same `Book`, given an `about` (see `_build_stations()` in `hud.gd`): `_station_spread()` draws their pages, `show_pot()` and `show_fuel()` keep the left page up to date, and `rewrite()` makes the repair bench's pages again when what is worn changes. Test: `stations`. The FPS line at the end of a test is an average over 3 quiet seconds; run a test alone before trusting it.
- `scripts/main_menu.gd` (`menu.tscn`, where the game starts) shows `main.tscn` with `stage` on as its background. The title picture is made by `tools/blender/make_title.py`. Test it with `godot --path . -s res://tests/menu_test.gd -- <folder>`.
- `scripts/save_game.gd` saves to `user://saved_game.dat` (world 1), `saved_game_2.dat` and `saved_game_3.dat`. Trees, bushes and loose things are remembered by position, so don't move existing ones in an update; add new ones instead. Anything new that should be remembered has to be added there.
- The outer woods, meadow and cave are made by `_outer_woods()` in `scenery.gd`, after the first forest, so the first forest stays put. The far woods, three more meadows and the stone circle are made last by `_far_woods()`. The player can walk 80 metres from camp (`Player.LIMIT`) in the first land, 113 in new ones.
- The debug menu's defaults in `scripts/tuning.gd` are the real game balance (the user last set them on 2026-12-27, from pictures of the F1 menu). A saved world remembers how long a season was, so changing `season_days` keeps it in its season (`_keep_season` in `save_game.gd`). Debug changes are not saved, so ask the user for numbers they like and put them there.
- `terrain.gd` decides where the river runs; `river.gd` draws it.
- The trader is `tools/blender/make_trader.py`, which borrows the hands, boots and bones from `make_camper.py`; check him with `preview.gd` and the word `trader`.
- The camper, tools, weapons and arrows are sculpted by Python scripts run in Blender (5.3): `tools/blender/make_woman.py` (with `woman_head.py` for face and hair, `woman_body.py` for body, hands and feet, and `fabric.py` for the painted pictures), `make_tools.py` and their shared kit `sculpt.py`, which write `models/*.glb`. How to run them is at the top of each file; then import with Godot. Never edit the `.glb` files by hand. While working on her, `-- <file.glb> her undershirt` after the Blender command makes only those meshes, somewhere else. Godot takes the painted pictures out of the model as `models/camper_*.jpg` when it imports it. Her three backpacks come from `tools/blender/base/packs.blend`. `make_camper.py` is the first camper, kept only because the trader borrows from it; it can no longer overwrite her. To check them: `godot --path . -s res://tools/preview.gd -- <picture.png> 0 camper` (all her clothes show at once there; use `0.6 swing chop axe` for a whole swing in eight moments and `0.6 stride` for walking, jogging and sprinting; also `50 poses 0`, `6` or `12` for every action, or `65 axe iron_axe` for tools).
- A recipe can take one thing instead of another with `"or"`, as the torch does with fur or cotton. Never list the same thing twice in the Make menu (the user asked).
- Tools: `Items.kind_of()` is the sort ("axe"), the id says stone or iron ("axe", "iron_axe"). Wear is `"wear"` in the inventory slot. Crafting table recipes are `Items.TABLE`, the furnace's `Items.SMELT`.
- Iron veins are at `Scenery.MINES` and `DEN_IRON`; a pack with a `post` guards each mine.
- All other shapes are built by the scripts in `scripts/`. Apart from the models, the only imported files are sounds and the item icons in `icons/`, which are photos of little 3D models: change a model in `tools/make_icons.gd`, run `godot --path . -s res://tools/make_icons.gd` (needs a window), then `godot --path . --headless --import`, and commit the PNGs. A new item needs a model there. Tool icons are photos of the same models the camper holds, so redo them after changing a tool.
- **Keeping it quick:** the slow part is drawing, not the scripts. Every separate piece is drawn again for each shadow, so after building something with `Make.part()`, call `Make.bundle()` on it: it joins the pieces under each joint. Join shapes with `Make.merged()`, never `SurfaceTool.append_from()` or `get_mesh_arrays()` during play: those wait for the graphics card, a whole frame for each shape. Anything new that animals or rocks leave goes in `Pickup.prepare()` if it uses `_heap()`. Two shadow bands instead of four was tried and only made shadows blurry.
- `scripts/world_map.gd` is both maps and the fog; the uncovered area is saved.
- `wades` in `animal.gd` lets an animal cross rivers; wolves and the bear have it. Deer and turkeys still stop at the bank.
- The ground, rock, bark and wood surfaces come from `tools/blender/make_textures.py` (into `textures/world`), and the stones, iron, logs, bushes, pier and roadside things from `make_world.py` (into `models/world`). `Make.model()`, `Make.surface()` and `Make.stone()` use them.
- Grass is `scripts/grass.gd` with `shaders/grass.gdshader`. It is drawn in great numbers, so keep its leaves few and its per-dot shader work near nothing. `bare_spots`, floors, soil and the road keep it away; `_short_grass()` in `scenery.gd` trims it round dropped things so they stay easy to spot.
- What she does when idle or resting is `scripts/pastimes.gd`: poses plus places for her hands, which `Woman._lend()` reaches for. Sitting down and getting up are in `player.gd` (`_sit_still`) and `camper.gd` (`_sit_pose`).
- The logs around the fire have no solid body: `log_top()` in `campfire.gd` lifts her over them.
- Bushes have no solid body: `_rustle()` in `main.gd` tells each bush when she pushes through it (`brush()` in `berry_bush.gd`) and slows her by `tangled` in `player.gd` (`THICKET` is the speed that's left).
- Roofs: `builder.gd` `roof_shape()` works out each square from the eight around it (heights at nine points, pointed ends in `Structure.ends`, saved with the piece); `roofs.gd` draws it and keeps one mesh per shape. The old kinds (`Structure.OLD_ROOFS`) are turned into `roof_slope` on loading.
- **Always test in a big new land, never the small first one** (the user's rule, 2026-12-27: the new map is far bigger, so tests in the old one can mislead). `smoke_test.gd` starts in `NEW_LAND`; put another number in `TEST_LAND` to try a different one. The checks of the old land were taken out at the user's request. The `house`, `roof`, `touch`, `bush`, `gather`, `wade`, `wolves`, `stuck` and `wild` parts have been moved over and pass there (`roof` checks the shapes roofs take). The rest have not been run since the switch: many still go to fixed spots that were right in the first land (`Vector2(17.5, -14.0)` was its bear den), so expect some to fail until they use the land's own places (`Scenery.DEN`, `Terrain.POND`, `Trader.SPOT`) or look for clear ground with `_open_ground()`.
- Automatic play test (saves screenshots):
  `godot --path . -s res://tests/smoke_test.gd -- <screenshot folder> [book|stations|split|dry|gather|camp|world|moves|sound|survive|discard|wild|bear|house|roof|bush|logs|wade|bearwade|save|farm|trader|birds|wolves|iron|touch --touch|farmtouch --touch|irontouch --touch|night|torch|heal|cotton|clothes|weather|winter|packs|stuck|effects|land|lake]`  (add `--audio-driver Dummy` before `-s`, not after the `--`, so tests stay silent; run the parts side by side, about four at a time, to save time)

## Discarding items (added 2026-12-25)
- Drag an item out of the hotbar (any time) or the open backpack to drop the whole stack in front of you. F picks it up again.
- Dropped items flicker for the last 10 seconds, then vanish after 10 minutes ("Dropped items vanish" in the F1 debug menu).
