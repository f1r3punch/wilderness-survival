"""Cuts the ElevenLabs recordings of pushing through a bush into short rustles, and makes a page to pick from.
     blender -b --factory-startup -P tools/sounds/bush.py -- samples   (makes samples/bush.html; the game is not touched)
     blender -b --factory-startup -P tools/sounds/bush.py -- use       (puts the user's PICKED in the game; then import)
Each choice is one recording. It only cuts, evens out the loudness and takes the edge off the highs. Nothing is layered."""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import aud
import numpy as np
import more
from hits import GAME, HERE, OUT, RATE, add, as_wav, band
import breaks

PICKED = ""  # "A" or "B", once the user has chosen
WAYS = {"A": ("Soft leaves", "Leaves brushing past, gentle.", "bush_1"), "B": ("Leaves and twigs", "Crisper, with little twigs snapping.", "bush_2")}
LONG, MANY, LOUD = .75, 5, .85  # seconds each, how many, how loud beside a footstep


def strength(x):
    y, n = band(x, 100, 9000) ** 2, int(.2 * RATE)
    return np.sqrt(np.convolve(y, np.ones(n) / n, "valid").max())


def made(letter):
    """The MANY fullest stretches of the recording that don't overlap, each swelling up and dying away."""
    s = aud.Sound(os.path.join(HERE, "recordings", WAYS[letter][2] + ".mp3"))
    s = s if int(s.specs[0]) == RATE else s.resample(RATE, 2)
    x = band(s.data().astype(float).mean(axis=1), 120, 7500)
    n = int(LONG * RATE)
    full = np.convolve(np.minimum(np.abs(x), np.abs(x).mean() * 4), np.ones(n), "valid")[::200]  # one loud snap doesn't make it full
    want = np.mean([strength(breaks.in_game("step_dirt_%d" % i)) for i in (1, 2, 3)]) * LOUD
    shape = np.minimum(np.linspace(0, 1, n) / .15, 1) * np.minimum(np.linspace(1, 0, n) / .55, 1) ** 1.5
    out = []
    while len(out) < MANY and full.max() > 0:
        i = int(full.argmax())
        y = x[i * 200:i * 200 + n] * shape
        full[max(i - n // 200, 0):i + n // 200] = 0
        out.append(np.tanh(y * want / strength(y) * 1.05))
    return out


os.makedirs(OUT, exist_ok=True)
if more.WHAT == "use" and PICKED:
    for i, y in enumerate(made(PICKED)):
        with open(os.path.join(GAME, "bush_%d.wav" % (i + 1)), "wb") as f:
            f.write(as_wav(y))
    print("USED", PICKED, i + 1)
elif more.WHAT == "samples":
    rows = []
    for letter, (title, words, _) in WAYS.items():
        each = made(letter)
        out = more.blank(4.6)
        for i, at in enumerate([.1, .65, 1.2, 2.6, 2.98, 3.36]):
            add(out, each[i % len(each)], at)
        out = out * min(1, .8 / abs(out).max())
        rows.append((letter, title, words, more.small(out, "bush")))
        print("MADE", letter, len(each), "peak %.2f" % abs(out).max(), "strengths", ["%.3f" % strength(y) for y in each])
    with open(os.path.join(OUT, "more_bush.json"), "w") as f:
        json.dump(rows, f)
    more.PICKS, more.SETS = {}, {"bush": ("Walking through a bush", "First walking through one, then running.", None, None)}
    more.page("bush.html")
