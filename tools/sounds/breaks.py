"""Makes falling tree and breaking rock sounds to choose from, and a page to hear them on. Nothing here touches the game's own sounds.
     blender -b --factory-startup -P tools/sounds/breaks.py
They are built to follow the chopping and mining made by hits.py: same trunk, same rock."""
import base64, os, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import hits
from hits import RATE, GAME, OUT, add, as_wav, band, body, load, noise, outdoors, pieces, pitched, power, struck, unit

LANDS = 0.70  # when the game drops the logs, so when the trunk has to hit the ground
rng = hits.rng = np.random.default_rng(47)
TRUNK, ROCK = body(140, 1700, 16, .12, .025, -9, 1), body(230, 2200, 18, .06, .018, -7, 8)


def thump(pitch, drop, seconds):
    t = np.arange(int(seconds * RATE)) / RATE
    return np.sin(2 * np.pi * (pitch * t + drop * (1 - np.exp(-t * 30)))) * np.exp(-t * 5 / seconds)


def creak(seconds, start, end):
    """Wood fibres slipping and catching, faster and faster."""
    n = int(seconds * RATE)
    turns = np.cumsum(np.linspace(start, end, n) * (1 + 0.25 * np.interp(np.arange(n), np.linspace(0, n, 14), rng.standard_normal(14)))) / RATE
    ticks = np.diff(np.floor(turns), prepend=0) * rng.uniform(0.3, 1.0, n)
    pitch, loud, fades = TRUNK
    t = np.arange(int(0.05 * RATE)) / RATE
    ring = sum(l * np.sin(2 * np.pi * p * t) * np.exp(-t * 6.9 / min(f, .03)) for p, l, f in zip(pitch[4:], loud[4:], fades[4:]))
    return unit(np.convolve(ticks, ring)[:n]) * np.linspace(0.3, 1, n)


def leaves(out, begin, end, count, loud, top):
    """Branches brushing past, from real steps through grass."""
    for _ in range(count):
        x = load("step_grass_%d" % rng.integers(1, 7))
        x = unit(band(pitched(x, rng.uniform(0.6, 0.95)), 350, top))[:int(0.25 * RATE)]
        add(out, x * np.hanning(len(x)), rng.uniform(begin, end), loud * rng.uniform(0.4, 1))


def ending(x, top, fade):
    out = np.tanh(unit(band(outdoors(x, 0.4), 45, top)) * 2.2)
    n = int(fade * RATE)
    out[-n:] *= np.linspace(1, 0, n) ** 2
    return unit(out)


def fall(creaks, cracks, rustle, weight, snaps, length, top):
    out = np.zeros(int(length * RATE))
    add(out, band(creak(0.5, 28, 85), 200, 2600), 0.04, creaks)
    real = pieces("tree_fall", 0.09)
    for i in range(cracks):
        at = 0.02 + 0.55 * (i + rng.uniform(0, 0.6)) / cracks
        add(out, unit(band(pitched(real[rng.integers(len(real))], rng.uniform(0.75, 1.15)), 180, 4000)), at, rng.uniform(0.35, 0.7))
    leaves(out, 0.15, LANDS, int(rustle * 14), 0.3, 3500)
    add(out, thump(72, 1.6, 0.34), LANDS, weight)
    add(out, struck(body(120, 1100, 16, .20, .04, -7, 1), .004), LANDS, 0.8)
    add(out, struck(TRUNK, .003), LANDS + 0.03, 0.35)
    add(out, noise(0.09, 80, 1600), LANDS, 0.45)
    for i in range(snaps):
        add(out, unit(band(pitched(real[rng.integers(len(real))], rng.uniform(1.0, 1.5)), 350, 4500)), LANDS + 0.02 + (length - LANDS - 0.4) * rng.beta(1, 2.5), rng.uniform(0.18, 0.5))
    leaves(out, LANDS - 0.03, length - 0.45, int(rustle * 18), 0.32, 3500)
    return ending(out, top, 0.4)


def shatter(crack, weight, lumps, pebbles, length, top):
    out = np.zeros(int(length * RATE))
    add(out, struck(ROCK, .0012), 0, crack)
    add(out, noise(0.02, 400, 4500), 0, crack * 0.6)
    add(out, thump(82, 1.3, 0.24), 0, weight)
    real = pieces("rock_break", 0.16)
    for wait in (0.0, 0.035, 0.08):
        add(out, unit(band(pitched(real[rng.integers(len(real))], rng.uniform(0.75, 1.05)), 120, 4000)), wait, 0.6)
    for i in range(lumps):  # big pieces rolling apart
        far = rng.beta(1.1, 2)
        lump = struck(body(180 * rng.uniform(.8, 1.5), 2000, 12, .05, .015, -9, int(rng.integers(99))), .0025)
        add(out, lump, 0.09 + (length - 0.45) * far, 0.8 * (1 - 0.8 * far) * rng.uniform(0.5, 1))
    bits = pieces("stones_drop", 0.06) + pieces("pick_stone_1", 0.05)
    for i in range(pebbles):
        far = rng.beta(1.1, 2)
        add(out, unit(band(pitched(bits[rng.integers(len(bits))], rng.uniform(0.65, 1.4)), 350, 4200)), 0.06 + (length - 0.4) * far, 0.45 * (1 - 0.6 * far) * rng.uniform(0.25, 1))
    return ending(out, top, 0.3)


# Loudness in the game: the blow, the big sound, what drops, and when it drops.
SETS = [
    ("tree_fall", "A falling tree", "chop", ("logs_drop", LANDS), (-5, -1, -7), fall, {
        "A": ("Creak and crash", "It creaks, cracks, then lands with a thump. The balanced one.",
              dict(creaks=.6, cracks=7, rustle=1.0, weight=.4, snaps=6, length=1.9, top=4500)),
        "B": ("Heavy giant", "Slower and deeper, a big soft boom. The softest on the ears.",
              dict(creaks=.55, cracks=4, rustle=.8, weight=.8, snaps=3, length=2.2, top=2600)),
        "C": ("Through the branches", "Lots of leaves and snapping branches as it comes down.",
              dict(creaks=.4, cracks=9, rustle=2.0, weight=.4, snaps=14, length=2.2, top=5000))}),
    ("rock_break", "A breaking rock", "mine", ("stones_drop", 0.25), (-5, -2, -7), shatter, {
        "A": ("Split and tumble", "A solid crack, then pieces roll apart. The balanced one.",
              dict(crack=.9, weight=.4, lumps=7, pebbles=16, length=1.2, top=4800)),
        "B": ("Heavy slab", "Deep and dull, a big stone giving way. The softest on the ears.",
              dict(crack=.75, weight=.75, lumps=9, pebbles=7, length=1.3, top=2600)),
        "C": ("Rubble slide", "It falls to pieces, with a longer trickle of small stones.",
              dict(crack=.75, weight=.35, lumps=8, pebbles=38, length=1.7, top=4800))}),
]


def in_game(name):
    """The sound as the game has it, at its own loudness."""
    path = os.path.join(GAME, name + ".wav")
    with wave.open(path if os.path.exists(path) else os.path.join(hits.HERE, "originals", name + ".wav")) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).mean(axis=1) / 32768
        return np.interp(np.arange(0, len(x), w.getframerate() / RATE), np.arange(len(x)), x)


def main():
    os.makedirs(OUT, exist_ok=True)
    rows = ""
    for name, heading, blow, (drops, wait), (blow_db, big_db, drop_db), make, kinds in SETS:
        rows += "<h2 class=part>%s</h2>" % heading
        old = load(name) * 0.8
        cards = [("&ndash;", "The old sound", "For comparison.", old)]
        for letter, (title, words, how) in kinds.items():
            x = make(**how)
            x *= min(power(band(old, 150, 9000)) / power(band(x, 150, 9000)), 0.95)  # as loud as the old one on small speakers
            with open(os.path.join(OUT, "%s_%s.wav" % (letter, name)), "wb") as f:
                f.write(as_wav(x))
            cards.append((letter, title, words, x))
        for letter, title, words, x in cards:
            out = np.zeros(int(4.4 * RATE))
            for i in range(3):
                add(out, in_game("%s_%d" % (blow, i + 1)), 0.1 + i * 0.6, 10 ** (blow_db / 20))
            add(out, x, 1.3, 10 ** (big_db / 20))
            add(out, in_game(drops), 1.3 + wait, 10 ** (drop_db / 20))
            p, hz = np.abs(np.fft.rfft(x)) ** 2, np.fft.rfftfreq(len(x), 1 / RATE)
            w = int(0.05 * RATE)
            shape = [round(float(np.sqrt((x[i:i + w] ** 2).mean())), 2) for i in range(0, len(x) - w, w)]
            print("MADE", name, title, "loud %.2f" % power(x), "page peak %.2f" % abs(out).max(), "bands", [int(round(100 * p[(hz >= a) & (hz < b)].sum() / p.sum())) for a, b in [(0, 150), (150, 400), (400, 1000), (1000, 2500), (2500, 6000), (6000, 22050)]], "loudest at %.2f s" % (shape.index(max(shape)) * .05), shape)
            rows += '<section><b>%s</b><div><h3>%s</h3><p>%s</p><audio controls src="data:audio/wav;base64,%s"></audio></div></section>' % (
                letter, title, words, base64.b64encode(as_wav(out)).decode())
    page = """<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Falling tree and breaking rock</title><style>
body{background:#2b1b12;color:#fbefd5;font:18px/1.5 system-ui,sans-serif;max-width:640px;margin:0 auto;padding:32px 20px}
h1{font-size:28px;margin:0}.part{font-size:24px;margin:36px 0 0;color:#ffd05a}section{display:flex;gap:18px;background:#4a2e20;border:3px solid #a8734a;border-radius:14px;padding:16px 18px;margin:16px 0}
section>b{font-size:34px;min-width:34px;color:#ffd05a}section>div{flex:1;min-width:0}h3{font-size:20px;margin:0}p{margin:2px 0 10px}audio{width:100%}</style>
<h1>Falling tree and breaking rock</h1><p>Each one plays as it would in the game: three blows, then the fall or the break, then the logs or stones dropping.</p>""" + rows + "</html>"
    with open(os.path.join(OUT, "breaks.html"), "w", encoding="utf-8", newline="\n") as f:
        f.write(page)


if __name__ == "__main__":
    main()
