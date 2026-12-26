"""Cuts the ElevenLabs recordings (in recordings/) into single sounds and makes a page to pick from.
     blender -b --factory-startup -P tools/sounds/eleven.py -- <one of STEPS>   (they can run side by side)
     blender -b --factory-startup -P tools/sounds/eleven.py -- page            (then this puts them together)
It only cuts, evens out the loudness and, in B, takes the edge off the highs. Nothing is layered, and the game is not touched.
The cut sounds land in samples/ as el_<letter>_<name>_<n>.wav."""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import aud
import numpy as np
import more
from hits import GAME, HERE, OUT, RATE, add, as_wav, band
import breaks

PICKED = {"dirt": "B", "stone": "B", "water": "B", "sand": "B", "wood": "B", "chop": "A", "mine": "A", "tree_fall": "A", "rock_break": "A",
          "dig": "B", "door_open": "A", "door_close": "A", "eat": "A", "pick_berries": "B",
          "thud": "B", "bow": "A", "body_fall": "A", "plop": "A", "catch": "A", "wings": "A", "waterfall": "A", "furnace": "A", "hit_animal": "A", "body_hit": "A",
          "craft": "B", "hammer": "A", "owl": "B", "crickets": "A", "bunny": "B", "deer": "B", "turkey": "B", "wolf": "B", "bear": "A"}  # in the game already, so not on the page
KEPT = ("whoosh", "bite", "land", "pour")  # the user liked the ones already in the game better: leave them
# key: (heading, where it plays, the game's name for it, longest cut in seconds, seconds between them on the page)
STEPS = {
    "dirt": ("Footsteps on dirt", "The road, and the ground round the campfire.", "step_dirt", .50, .51),
    "stone": ("Footsteps on stone", "Rocky ground.", "step_stone", .45, .51),
    "water": ("Footsteps in water", "Wading in the shallows.", "step_water", .80, .60),
    "sand": ("Footsteps on sand", "The beach by the water.", "step_sand", .55, .51),
    "wood": ("Footsteps on wood", "The floor of your house.", "step_wood", .50, .55),
    "chop": ("Chopping a tree", "Each blow of the axe.", "chop", .80, 1.0),
    "mine": ("Mining rock", "Each blow of the pickaxe.", "mine", .80, .95),
    "tree_fall": ("Falling tree", "After the last chop. The crash is timed to when the tree lands.", "tree_fall", 0, 0),
    "rock_break": ("Breaking rock", "After the last blow of the pickaxe.", "rock_break", 0, 0),
    "dig": ("Digging", "Making and planting a garden plot.", "dig", .75, 1.0),
    "door_open": ("Opening a door", "The door of your house.", "door_open", 0, 0),
    "door_close": ("Closing a door", "The door of your house.", "door_close", 0, 0),
    "eat": ("Eating", "Each bite.", "eat", .42, .5),
    "pick_berries": ("Picking berries", "Berry bushes, and gathering your crops.", "pick_berries", .60, .9),
    "bow": ("Shooting the bow", "Each arrow you let go.", "bow", 0, 1.3),
    "hit_animal": ("Arrow hitting an animal", "An arrow or a spear that hits.", "hit_animal", 0, 1.2),
    "thud": ("Spear landing", "A spear or an arrow that misses and sticks in the ground.", "thud", 0, 1.1),
    "body_hit": ("Being bitten", "When a wolf or the bear gets you.", "body_hit", 0, 1.1),
    "body_fall": ("Collapsing", "When your health runs out.", "body_fall", 0, 1.8),
    "whoosh": ("Swinging a tool", "Axe, pickaxe, spear and rod, and jumping.", "whoosh", 0, .9),
    "plop": ("Float landing", "Your fishing float hitting the water.", "plop", 0, 1.2),
    "bite": ("Fish biting", "The moment to pull.", "bite", 0, 1.4),
    "catch": ("Fish pulled out", "Landing a fish.", "catch", 0, 2.2),
    "land": ("Landing from a jump", "Your feet hitting the ground.", "land", 0, 1.0),
    "wings": ("Wings", "Crows and turkeys taking off.", "wings", 0, 2.0),
    "pour": ("Watering", "Watering your crops.", "pour", 0, 1.8),
    "waterfall": ("Waterfall", "By the falls. It plays round and round.", "waterfall", 0, 0),
    "furnace": ("Furnace fire", "While iron is melting. It plays round and round.", "furnace", 0, 0),
    "craft": ("Crafting", "Making or repairing something.", "craft", 0, 0),
    "hammer": ("Placing a structure", "Putting up a tent, a wall, a chest and so on.", "hammer", 0, 0),
    "owl": ("Owl", "Now and then at night, from a tree some way off.", "owl", 0, 0),
    "crickets": ("Crickets at night", "All night long. It plays round and round.", "crickets", 0, 0),
    "bunny": ("Bunny hopping", "Each hop, when a bunny is near you. Much quieter in the game than here, like all the animals below.", "step_bunny", .5, .7),
    "deer": ("Deer walking", "Each step, when a deer is near you.", "step_deer", .5, .6),
    "turkey": ("Turkey walking", "Each step, when a turkey is near you.", "step_turkey", .42, .5),
    "wolf": ("Wolf trotting", "Each step, when a wolf is near you.", "step_wolf", .36, .4),
    "bear": ("Bear walking", "Each step, when the bear is near you.", "step_bear", .75, .85),
}
# Sounds picked out by eye: roughly where each one is in the recording. It starts right where the sound does.
PARTS = {"bow": [(.6, 1.5)], "thud": [(.1, .8), (1.4, 2.1), (2.8, 3.4)],
         "body_fall": [(1.0, 2.1)],
         "whoosh": [(1.7, 2.25), (2.6, 3.2)], "plop": [(.5, 1.0), (1.8, 2.3), (3.55, 4.1)], "bite": [(1.1, 2.0)],
         "bunny": [(.45, 1.0), (1.55, 2.1), (2.5, 3.1), (3.5, 4.1), (4.65, 5.2)], "catch": [(.4, 2.6)], "land": [(.2, .9), (3.7, 4.3), (6.8, 7.4)], "wings": [(.95, 2.5)], "pour": [(.8, 2.0), (2.05, 3.2), (4.1, 5.2)]}
LOOPS = ("waterfall", "furnace", "crickets")
RECORDED = {"bunny": "bunny_b", "deer": "deer_a", "turkey": "turkey_a", "wolf": "wolf_a", "bear": "bear_a"}  # these have a recording of another name
# New sounds: what the game plays there today, or, where it plays nothing yet, a sound to match the loudness of.
TODAY = {"hammer": "logs_drop", "deer": "step_dirt", "bear": "step_dirt"}
SILENT = {"owl": "gobble", "bunny": "step_dirt", "turkey": "step_dirt", "wolf": "step_dirt"}
# Two different recordings to choose between: (title, words, recording, where each sound is in it).
TAKES = {"hit_animal": {"A": ("Deep and juicy", "A low thud with a wet squelch after it.", "hit_animal_a", [(.15, .75), (2.35, 3.0), (3.75, 4.3)]),
                        "B": ("Wet smack", "Quicker and lighter, like slapping raw meat.", "hit_animal_b", [(.4, .9), (1.6, 2.1), (2.75, 3.2), (3.5, 4.0), (4.35, 4.85), (5.05, 5.5)])},
         "body_hit": {"A": ("Heavy bite", "Jaws closing, then a tear. About half a second.", "body_hit_a", [(.4, 1.3)]),
                      "B": ("Crunchy bite", "Teeth crunching in, drier and sharper.", "body_hit_b", [(.4, 1.15)])},
         "craft": {"A": ("Slow wrench", "A dull, woody cranking that ends with a tap.", "craft_b", [(1.1, 3.7)]),
                   "B": ("Light ratchet", "Three small, soft clicks of a hand wrench.", "craft_a", [(.05, .55), (1.6, 2.05), (2.98, 3.4)])},
         "hammer": {"A": ("Steady hammering", "Four slow, solid blows on a nail.", "hammer_a", [(2.72, 4.8)]),
                    "B": ("Quick hammering", "Five quick knocks, driving the nail in.", "hammer_b", [(.6, 2.4)])},
         "owl": {"A": ("Tawny owl", "One hoot, a pause, then a long wavering one.", "owl_a", [(2.3, 8.0)]),
                 "B": ("Great horned owl", "A deep, soft phrase.", "owl_b", [(0, 5)])}}
# Sounds used whole, once: the stretches of the recording to keep, in seconds. The tree must land .7 s in.
WHOLE = {"tree_fall": [(3.30, 3.82), (4.02, 6.2)], "rock_break": [(.86, 3.5)],
         "door_open": [(.15, .60), (1.92, 2.6)], "door_close": [(.72, 1.75)]}
WAYS = {"A": ("As recorded", "Crisp and full.", 11000), "B": ("Softer", "The same sound with the sharp highs turned down.", 3200)}


def recording(key):
    key = RECORDED.get(key, key)
    s = aud.Sound(os.path.join(HERE, "recordings", "%s.mp3" % (("steps_" if key in STEPS and STEPS[key][2].startswith("step_") else "") + key)))
    if int(s.specs[0]) != RATE:
        s = s.resample(RATE, 2)
    return s.data().astype(float).mean(axis=1)


def strength(x):
    """Loudness of the loudest fifth of a second, so a long tail doesn't count against a step."""
    y, n = more.band(x, 100, 9000) ** 2, int(.2 * RATE)
    return np.sqrt(np.convolve(y, np.ones(n) / n, "valid").max()) if len(y) > n else np.sqrt(y.mean())


def tamed(x, most=.85):
    """Turns down just the instant of a knock that would be too loud, so the rest can stay at full loudness."""
    n = int(.004 * RATE)
    near = np.lib.stride_tricks.sliding_window_view(np.pad(abs(x), n), 2 * n + 1).max(axis=1)
    turn = np.minimum(1, most / np.maximum(near, 1e-9))
    soft = np.hanning(2 * n + 1)
    return x * np.convolve(np.pad(turn, n, "edge"), soft / soft.sum(), "valid")


def cut(x, longest, count=6):
    """The clearest single steps: the ones nearest the usual loudness with the most room before the next."""
    w = int(.005 * RATE)
    e = np.sqrt((x[:len(x) // w * w].reshape(-1, w) ** 2).mean(axis=1))
    e = np.convolve(e, np.ones(7) / 7, "same")
    floor, top = np.percentile(e, 10), np.percentile(e, 98)
    peaks = [i for i in range(len(e)) if e[i] > floor + .3 * (top - floor) and e[i] == e[max(0, i - 50):i + 51].max()]
    starts = []
    for p in peaks:
        i = p
        while i > max(0, p - 40) and e[i] > floor + .12 * (e[p] - floor):
            i -= 1
        starts.append(i)
    usual, found = np.median([e[p] for p in peaks]), []
    for k, (s, p) in enumerate(zip(starts, peaks)):
        end = min(s + int(longest / .005), starts[k + 1] if k + 1 < len(starts) else len(e))
        room = (end - s) * .005
        if room >= min(.32, longest * .7) and s > 0:
            found.append((abs(np.log(e[p] / usual)) + 2 * (longest - room), s * w, end * w))
    out = []
    for _, a, b in sorted(sorted(found)[:count], key=lambda f: f[1]):
        y = x[a:b].copy()
        n, m = int(.12 * RATE), int(.003 * RATE)
        y[-n:] *= np.linspace(1, 0, n) ** 2
        y[:m] *= np.linspace(0, 1, m)
        out.append(y)
    return out


def whole(x, parts):
    """The wanted stretches joined with a short blend, fading out at the end."""
    n, out = int(.02 * RATE), None
    for a, b in parts:
        y = x[int(a * RATE):int(b * RATE)].copy()
        y[:n] *= np.linspace(0, 1, n)
        if out is None:
            out = y
        else:
            out[-n:] *= np.linspace(1, 0, n)
            out[-n:] += y[:n]
            out = np.concatenate([out, y[n:]])
    m = min(int(.6 * RATE), len(out) // 5)
    out[-m:] *= np.linspace(1, 0, m) ** 2
    return out


def part(x, a, b):
    y = x[int(a * RATE):int(b * RATE)].copy()
    n = int(.01 * RATE)
    e = np.sqrt(np.convolve(y ** 2, np.ones(n) / n, "same"))
    y = y[max(0, int(np.argmax(e > .1 * e.max())) - n):]
    m, n = min(int(.35 * RATE), len(y) // 3), int(.004 * RATE)
    y[:n] *= np.linspace(0, 1, n)
    y[-m:] *= np.linspace(1, 0, m) ** 2
    return y


def make_loop(key):
    """A sound that goes round and round: the end is blended into the start, and the page plays across the join."""
    x, n, name = recording(key), int(.4 * RATE), STEPS[key][2]
    t = np.linspace(0, np.pi / 2, n)
    x[:n] = x[:n] * np.sin(t) + x[-n:] * np.cos(t)
    x = x[:-n]
    before = more.loop(name, 9)
    want, rows, made = more.loud(before), [], []
    for letter, (title, words, top) in WAYS.items():
        top = 4200 if key == "crickets" and letter == "B" else top  # their song is higher than that of anything else here
        y = band(np.tile(x, 3), 300 if key == "crickets" else 50, top)[len(x):2 * len(x)]
        y = y * (want / more.loud(y))
        with open(os.path.join(OUT, "el_%s_%s.wav" % (letter, name)), "wb") as f:
            f.write(as_wav(y))
        made.append((letter, title, words, np.tile(y, 2)[len(y) - 4 * RATE:len(y) + 5 * RATE]))
    clips = [("now", "In the game now", "Made from old recordings.", before)] + made
    turn = min(1, .8 / max(abs(c[3]).max() for c in clips))
    for letter, title, words, out in clips:
        rows.append((letter, title, words, more.small(out * turn, "el_" + key)))
        print("MADE", key, letter, "peak %.2f" % abs(out * turn).max(), "loud", more.loud(out), "bands", more.shares(out))
    with open(os.path.join(OUT, "more_el_%s.json" % key), "w") as f:
        json.dump(rows, f)


def make(key):
    _, _, name, longest, gap = STEPS[key]
    today = TODAY.get(key, SILENT.get(key, name))
    old = [breaks.in_game(f[:-4]) for f in sorted(os.listdir(GAME)) if f.endswith(".wav") and f[:-4].rstrip("0123456789").rstrip("_") == today]
    want = np.mean([strength(x) for x in old])
    cards = [] if key in SILENT else [("now", "In the game now", "Made from old recordings." if key != "bear" and key != "deer" else "Your own steps on dirt, borrowed.", old)]
    raw = [] if key in TAKES else [whole(recording(key), WHOLE[key])] if key in WHOLE else [part(recording(key), *p) for p in PARTS[key]] if key in PARTS else cut(recording(key), longest)
    times = 1 if key in WHOLE or gap == 0 else 10 if name.startswith("step_") else 5 if key in TAKES else 3 if key in PARTS and len(raw) < 4 else 5
    ways = {a: (t[0], t[1], 4000 if t[2] == "craft_a" else 5000) for a, t in TAKES[key].items()} if key in TAKES else WAYS
    for letter, (title, words, top) in ways.items():
        if key in TAKES:
            raw = [part(recording(TAKES[key][letter][2]), *p) for p in TAKES[key][letter][3]]
            if gap == 0:  # one sound, so its pieces are played one after the other
                raw = [np.concatenate(raw)]
        made = [band(x, 50, top) for x in raw]
        made = [x * (want / strength(x)) for x in made]
        made = [tamed(x) for x in made]
        for i, x in enumerate(made):
            with open(os.path.join(OUT, "el_%s_%s%s.wav" % (letter, name, "" if key in WHOLE else "_%d" % (i + 1))), "wb") as f:
                f.write(as_wav(x))
        cards.append((letter, title, words, made))
    clips = []
    for letter, title, words, made in cards:
        out = more.blank(.3 + (times - 1) * gap + max(len(x) for x in made) / RATE)
        for i in range(times):
            add(out, made[i % len(made)], .1 + i * gap)
        clips.append((letter, title, words, out))
    loudest, rows = max(abs(c[3]).max() for c in clips), []
    for letter, title, words, out in clips:
        out = out * min(1, .8 / loudest)
        rows.append((letter, title, words, more.small(out, "el_" + key)))
        print("MADE", key, letter, "peak %.2f strength %.3f" % (abs(out).max(), strength(out)), "bands", more.shares(out))
    print("CUTS", key, len(raw), ["%.2f" % (len(x) / RATE) for x in raw], "peaks", ["%.2f" % abs(x).max() for x in made])
    with open(os.path.join(OUT, "more_el_%s.json" % key), "w") as f:
        json.dump(rows, f)


os.makedirs(OUT, exist_ok=True)
if more.WHAT == "page":
    more.PICKS, more.SETS = {}, {"el_" + k: (v[0], v[1], None, None) for k, v in STEPS.items() if k not in PICKED and k not in KEPT}
    more.page()
elif more.WHAT in LOOPS:
    make_loop(more.WHAT)
else:
    make(more.WHAT)
