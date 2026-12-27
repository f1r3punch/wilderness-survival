"""Cuts the ElevenLabs recordings of what she carries, and of lighting a candle, and makes a page to pick from.
     blender -b --factory-startup -P tools/sounds/gear.py -- samples   (makes samples/more.html; the game is not touched)
     blender -b --factory-startup -P tools/sounds/gear.py -- use       (puts the user's PICKED in the game; then import)
Each choice is a recording of its own. It only cuts, evens out the loudness and takes the edge off the highs. Nothing is layered."""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import aud
import numpy as np
import more
from hits import GAME, HERE, OUT, RATE, add, as_wav, band
import breaks

PICKED = {}  # name -> letter, once the user has chosen. Only the candle is still open: the gear uses the user's own recordings (foley.py)
# name: (heading, where it plays, longest cut in seconds, how loud beside a footstep, highest pitch, when each plays on the page,
#        letter -> (title, words, recording))
SETS = {
    "gear_hip": ("Axe and pickaxe at your hips", "Each time one swings against you as you walk or run. Much quieter in the game than here.", .45, 1.0, 5000, [.1 + .52 * i for i in range(8)],
                 {"A": ("Soft knock", "Deeper and duller.", "gear_hip_1"), "B": ("Woody knock", "Drier, with more of the handle in it.", "gear_hip_2")}),
    "gear_back": ("Spear and bow on your back", "Now and then as you walk, and with every step when you run.", .45, 1.0, 5000, [.1, 1.2, 2.3, 2.9, 3.4],
                  {"A": ("Low knock", "Muffled wood, very deep.", "gear_back_1"), "B": ("Hollow knock", "A little brighter, with a second tap in it.", "gear_back_2")}),
    "gear_pack": ("Backpack", "Its cloth and straps moving on your back.", .55, .8, 5000, [.1 + .8 * i for i in range(6)],
                  {"A": ("Rustling cloth", "Loose and continuous.", "gear_pack_1"), "B": ("Bounce and rustle", "A soft thump, then the cloth settling.", "gear_pack_2")}),
    "gear_draw": ("Taking a tool in hand", "When you change to a tool, or put one away.", .7, 1.0, 5000, [.1, 1.3, 2.5],
                  {"A": ("Quick tap", "Short and quiet.", "gear_draw_1"), "B": ("Leather and wood", "Out of the loop and into the hand.", "gear_draw_3"), "C": ("Leather and wood, second take", "The same thing done again.", "gear_draw_4")}),
    "candle": ("Lighting a wall candle", "Once, when you hang one up.", 1.6, 1.0, 4500, [.1, 2.2],
               {"A": ("Match and flame", "The match catches and flares for a moment.", "candle_1"), "B": ("One quick strike", "Short.", "candle_2")}),
}


def strength(x):
    y, n = band(x, 100, 9000) ** 2, int(.2 * RATE)
    return np.sqrt(np.convolve(y, np.ones(n) / n, "valid").max()) if len(y) > n else np.sqrt(y.mean())


def cuts(file, longest, top, most=5):
    """The single sounds in a recording, clearest first and then in the order they come."""
    s = aud.Sound(os.path.join(HERE, "recordings", file + ".mp3"))
    s = s if int(s.specs[0]) == RATE else s.resample(RATE, 2)
    x = band(s.data().astype(float).mean(axis=1), 50, top)
    w = int(.01 * RATE)
    e = np.sqrt((x[:len(x) // w * w].reshape(-1, w) ** 2).mean(axis=1))
    e = np.convolve(e, np.ones(3) / 3, "same")
    found, i = [], 0
    while i < len(e):
        if e[i] > .16 * e.max():
            end = min(i + int(longest * 100), len(e))
            found.append((e[i:end].max(), max(i - 1, 0) * w, end * w))
            i = max(end, i + 30)
        else:
            i += 1
    out = []
    for _, a, b in sorted(sorted(found, reverse=True)[:most], key=lambda f: f[1]):
        y = x[a:b].copy()
        n, m = int(len(y) * .4), int(.004 * RATE)
        y[:m] *= np.linspace(0, 1, m)
        y[-n:] *= np.linspace(1, 0, n) ** 2
        out.append(y)
    return out


def made(name, letter):
    _, _, longest, loud, top, _, ways = SETS[name]
    want = np.mean([strength(breaks.in_game("step_dirt_%d" % i)) for i in (1, 2, 3)]) * loud
    return [np.tanh(y * want / strength(y) * 1.05) for y in cuts(ways[letter][2], longest, top)]


os.makedirs(OUT, exist_ok=True)
if more.WHAT == "use":
    for name, letter in PICKED.items():
        for i, y in enumerate(made(name, letter)):
            with open(os.path.join(GAME, "%s_%d.wav" % (name, i + 1)), "wb") as f:
                f.write(as_wav(y))
        print("USED", name, letter, i + 1)
elif more.WHAT == "samples":
    for name, (heading, where, _, _, _, when, ways) in SETS.items():
        rows = []
        for letter, (title, words, _) in ways.items():
            each = made(name, letter)
            out = more.blank(when[-1] + .3 + max(len(y) for y in each) / RATE)
            for i, at in enumerate(when):
                add(out, each[i % len(each)], at)
            out = out * min(1, .8 / abs(out).max())
            rows.append((letter, title, words, more.small(out, name)))
            print("MADE", name, letter, "cuts", len(each), "peak %.2f" % abs(out).max(), "strength %.3f" % strength(out), ["%.2f" % (len(y) / RATE) for y in each])
        with open(os.path.join(OUT, "more_%s.json" % name), "w") as f:
            json.dump(rows, f)
    more.PICKS, more.SETS = {}, {k: (v[0], v[1], None, None) for k, v in SETS.items()}
    more.page()
