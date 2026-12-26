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
          "dig": "B", "door_open": "A", "door_close": "A", "eat": "A", "pick_berries": "B"}  # in the game already, so not on the page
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
}
# Sounds used whole, once: the stretches of the recording to keep, in seconds. The tree must land .7 s in.
WHOLE = {"tree_fall": [(3.30, 3.82), (4.02, 6.2)], "rock_break": [(.86, 3.5)],
         "door_open": [(.15, .60), (1.92, 2.6)], "door_close": [(.72, 1.75)]}
WAYS = {"A": ("As recorded", "Crisp and full.", 11000), "B": ("Softer", "The same sound with the sharp highs turned down.", 3200)}


def recording(key):
    s = aud.Sound(os.path.join(HERE, "recordings", "%s.mp3" % (("steps_" if STEPS[key][2].startswith("step_") else "") + key)))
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


def make(key):
    _, _, name, longest, gap = STEPS[key]
    old = [breaks.in_game(f[:-4]) for f in sorted(os.listdir(GAME)) if f.endswith(".wav") and f[:-4].rstrip("0123456789").rstrip("_") == name]
    want = np.mean([strength(x) for x in old])
    cards = [("now", "In the game now", "Made from old recordings.", old)]
    raw = [whole(recording(key), WHOLE[key])] if key in WHOLE else cut(recording(key), longest)
    times = 1 if key in WHOLE else 10 if name.startswith("step_") else 5
    for letter, (title, words, top) in WAYS.items():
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
    more.PICKS, more.SETS = {}, {"el_" + k: (v[0], v[1], None, None) for k, v in STEPS.items() if k not in PICKED}
    more.page()
else:
    make(more.WHAT)
