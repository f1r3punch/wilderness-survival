"""Cuts the ElevenLabs recordings of the camp journal (opening, turning a page, shutting) and makes a page to pick from.
     blender -b --factory-startup -P tools/sounds/book.py -- samples   (makes samples/book.html; the game is not touched)
     blender -b --factory-startup -P tools/sounds/book.py -- use       (puts the user's PICKED in the game; then import)
Each choice is a recording of its own. It only trims, evens out the loudness and takes the edge off the highs. Nothing is layered.
The page also asks for the wall candle, which gear.py makes."""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import aud
import numpy as np
import more
from hits import GAME, HERE, OUT, RATE, add, as_wav, band
import breaks

PICKED = {"book_open": "B", "page_turn": "A", "book_close": "A"}  # chosen by the user on 2026-12-27
# name: (heading, where it plays, how loud beside a footstep, longest in seconds, when each plays on the page, letter -> (title, words, recordings))
SETS = {
    "book_open": ("Opening the book", "When you open the Make menu or use the crafting table.", 1.0, 1.3, [.1],
                  {"A": ("Old journal", "The cover lands and the pages settle.", ["book_open_1"]), "B": ("In the hands", "Quieter: leather bending and a flutter of paper.", ["book_open_2"])}),
    "page_turn": ("Turning a page", "Each time you press a bookmark or an arrow. Four in a row, so you can hear how they vary.", .8, .85, [.1, 1.2, 2.3, 3.4],
                  {"A": ("Slow, thick page", "A soft swish that lifts and lands.", ["page_a%d" % i for i in (1, 2, 3, 4)]), "B": ("Quick flick", "Lighter and crisper.", ["page_b%d" % i for i in (1, 2, 3, 4)])}),
    "book_close": ("Shutting the book", "When you close it.", 1.0, 1.0, [.1],
                   {"A": ("Soft thump", "Heavy and deep.", ["book_close_1"]), "B": ("Light pat", "Paper, then a small pat of leather.", ["book_close_2"])}),
}


def strength(x):
    y, n = band(x, 100, 9000) ** 2, int(.2 * RATE)
    return np.sqrt(np.convolve(y, np.ones(n) / n, "valid").max()) if len(y) > n else np.sqrt(y.mean())


def trimmed(file, longest):
    """The sound itself, without the silence round it. Starts just before its loudest stretch if it is too long."""
    s = aud.Sound(os.path.join(HERE, "recordings", file + ".mp3"))
    s = s if int(s.specs[0]) == RATE else s.resample(RATE, 2)
    x = band(s.data().astype(float).mean(axis=1), 60, 6500)
    w = int(.01 * RATE)
    e = np.sqrt((x[:len(x) // w * w].reshape(-1, w) ** 2).mean(axis=1))
    e = np.convolve(e, np.ones(5) / 5, "same")
    loud = np.flatnonzero(e > .07 * e.max())
    a, b = max(loud[0] - 1, 0), loud[-1] + 6
    if b - a > longest * 100:  # keep the stretch with the most in it
        n = int(longest * 100)
        sums = np.convolve(np.sqrt(e[a:b]), np.ones(n), "valid")
        a += int(sums.argmax())
        b = a + n
    y = x[a * w:b * w].copy()
    m, n = int(.012 * RATE), int(len(y) * .25)
    y[:m] *= np.linspace(0, 1, m)
    y[-n:] *= np.linspace(1, 0, n) ** 2
    return y


def made(name, letter):
    _, _, loud, longest, _, ways = SETS[name]
    want = np.mean([strength(breaks.in_game("step_dirt_%d" % i)) for i in (1, 2, 3)]) * loud
    return [np.tanh(y * want / strength(y) * 1.05) for y in (trimmed(f, longest) for f in ways[letter][2])]


os.makedirs(OUT, exist_ok=True)
if more.WHAT == "use":
    for name, letter in PICKED.items():
        for i, y in enumerate(made(name, letter)):
            with open(os.path.join(GAME, "%s_%d.wav" % (name, i + 1)), "wb") as f:
                f.write(as_wav(y))
        print("USED", name, letter, i + 1)
elif more.WHAT == "samples":
    for name, (heading, where, _, _, when, ways) in SETS.items():
        rows = []
        for letter, (title, words, _) in ways.items():
            each = made(name, letter)
            out = more.blank(when[-1] + .3 + max(len(y) for y in each) / RATE)
            for i, at in enumerate(when):
                add(out, each[i % len(each)], at)
            out = out * min(1, .8 / abs(out).max())
            rows.append((letter, title, words, more.small(out, name)))
            print("MADE", name, letter, "peak %.2f" % abs(out).max(), "strength %.3f" % strength(out), ["%.2f" % (len(y) / RATE) for y in each])
        with open(os.path.join(OUT, "more_%s.json" % name), "w") as f:
            json.dump(rows, f)
    more.PICKS, more.SETS = {}, {k: (v[0], v[1], None, None) for k, v in SETS.items()}
    if os.path.exists(os.path.join(OUT, "more_candle.json")):
        more.SETS["candle"] = ("Lighting a wall candle", "Once, when you hang one up. Still waiting from last time.", None, None)
    more.page("book.html")
