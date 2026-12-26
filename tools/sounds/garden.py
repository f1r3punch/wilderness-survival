"""Makes digging, watering and door sounds to choose from, and a page to hear them on. Nothing here touches the game's own sounds.
     blender -b --factory-startup -P tools/sounds/garden.py
Built from recordings already in the game: dirt and grass steps, the river, splashes, wood."""
import base64, os, sys
import aud
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import breaks, hits
from hits import RATE, GAME, OUT, add, as_wav, band, body, load, noise, outdoors, pitched, power, struck, unit

rng = hits.rng = breaks.rng = np.random.default_rng(61)
PLANK = body(130, 1500, 14, .13, .025, -10, 12)


def ending(x, low, top, fade, press=1.4):
    out = np.tanh(unit(band(x, low, top)) * press)
    n = int(fade * RATE)
    out[-n:] *= np.linspace(1, 0, n) ** 2
    return unit(out)


def soft(x, seconds):
    n = int(seconds * RATE)
    x = x.copy()
    x[:n] *= np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    return x


def dig(bite, scoop, clods, by, top):
    """The blade goes in, drags the earth, and lumps of it drop."""
    out = np.zeros(int(0.75 * RATE))
    add(out, breaks.thump(78, 1.2, 0.16), 0, 0.5)
    add(out, struck(body(110, 700, 9, .06, .02, -8, 21), .006), 0, 0.5)
    add(out, unit(band(pitched(load("step_dirt_%d" % rng.integers(1, 7)), by), 120, top)), 0, bite)
    for i in range(3):
        x = unit(band(pitched(load("step_grass_%d" % rng.integers(1, 7)), by * rng.uniform(.7, .85)), 180, min(top, 2400)))[:int(.24 * RATE)]
        add(out, x * np.hanning(len(x)), 0.06 + i * 0.07, scoop * rng.uniform(.7, 1))
    for i in range(clods):
        x = pitched(load("step_dirt_%d" % rng.integers(1, 7)), by * rng.uniform(1.1, 1.7))[:int(.07 * RATE)]
        add(out, unit(band(soft(x, .003) * np.linspace(1, 0, len(x)), 160, top)), rng.uniform(0.28, 0.55), rng.uniform(.1, .3))
    return ending(outdoors(out, .2), 60, top, .2)


def pour(stream, drops, patter, by, top):
    """Water from the can onto soil: a steady stream, with drops in it."""
    long = 1.1
    river = aud.Sound(os.path.abspath(os.path.join(GAME, "river.ogg")))
    data = river.data().mean(axis=1).astype(float)
    n = int(long * RATE)
    at = rng.integers(0, len(data) - 2 * n)
    out = unit(band(pitched(data[at:at + 2 * n], 1.25)[:n], 350, top)) * stream
    for i in range(drops):
        x = unit(band(pitched(load(str(rng.choice(["step_water_1", "step_water_2", "plop"]))), by * rng.uniform(.8, 1.4)), 250, top))[:int(.09 * RATE)]
        add(out, x * np.linspace(1, 0, len(x)) ** 2, rng.uniform(.02, long - .2), rng.uniform(.12, .4))
    for i in range(patter):
        x = unit(band(pitched(load("step_grass_%d" % rng.integers(1, 7)), .9), 250, min(top, 2200)))[:int(.05 * RATE)]
        add(out, x * np.hanning(len(x)), rng.uniform(.05, long - .15), rng.uniform(.1, .3))
    t = np.linspace(0, 1, len(out))
    return ending(out * np.minimum(t / .12, 1) * np.minimum((1 - t) / .3, 1), 200, top, .15, 1.2)


def door(shuts, squeak, slow, knock, latch, top):
    out = np.zeros(int(0.8 * RATE))
    lands = 0.30 if shuts else 0.05
    long = .24 if shuts else .5
    line = unit(band(breaks.creak(long, *((slow * 1.5, slow) if shuts else (slow, slow * 1.7))), 180, 2200))
    add(out, line * np.hanning(len(line)), 0.02 if shuts else 0.10, squeak)
    brush = unit(band(noise(long, 150, 900), 150, 900)) * np.hanning(int(long * RATE))
    add(out, brush, 0.02 if shuts else 0.08, .12)
    if shuts:
        add(out, struck(PLANK, .004), lands, knock)
        add(out, breaks.thump(88, 1.0, .16), lands, knock * .45)
        add(out, unit(band(load("chop_4"), 150, 1500)), lands, knock * .25)
    tick = unit(band(pitched(load("pick_wood_1"), .75), 350, top))[:int(.08 * RATE)]
    add(out, tick * np.linspace(1, 0, len(tick)), lands + (.07 if shuts else 0), latch)
    add(out, tick * np.linspace(1, 0, len(tick)), lands + (.11 if shuts else .045), latch * .6)
    return ending(outdoors(out, .3), 60, top, .2)


# What each borrows now, how loud the game plays it, how many versions, and when each is heard on the page.
SETS = [
    ("Digging with the hoe", [("dig", ["step_dirt_%d" % i for i in range(1, 7)], 1, 4, [0, .9, 1.8])], {
        "A": ("Garden soil", "The blade bites in, drags the earth, and crumbs fall. The balanced one.", [lambda: dig(.7, .55, 5, .85, 3000)]),
        "B": ("Soft deep earth", "Dull and heavy. The softest on the ears.", [lambda: dig(.6, .4, 3, .68, 1600)]),
        "C": ("Dry crumbly ground", "More scrape, with lots of lumps dropping.", [lambda: dig(.75, .8, 13, 1.0, 3800)])}),
    ("Watering", [("pour", ["step_water_%d" % i for i in range(1, 6)], -4, 3, [0, 1.6])], {
        "A": ("Steady pour", "A stream with drops in it. The balanced one.", [lambda: pour(.45, 26, 14, 1.5, 3200)]),
        "B": ("Gentle trickle", "Fewer, rounder drops. The softest on the ears.", [lambda: pour(.18, 17, 8, 1.15, 1900)]),
        "C": ("Sprinkle", "A light shower of many small drops on leaves.", [lambda: pour(.3, 55, 34, 2.1, 4000)])}),
    ("A door opening, then closing", [("door_open", ["open"], -4, 2, [0]), ("door_close", ["close"], -4, 2, [1.3])], {
        "A": ("Cabin door", "A latch, a small creak, and a woody knock shut. The balanced one.", [lambda: door(False, .4, 38, 0, .45, 3000), lambda: door(True, .15, 38, .9, .35, 3000)]),
        "B": ("Quiet door", "Almost no creak, closes with a soft thud. The softest on the ears.", [lambda: door(False, .13, 34, 0, .4, 1900), lambda: door(True, .04, 34, .9, .2, 1700)]),
        "C": ("Old creaky door", "A long, slow creak, then a firm shut.", [lambda: door(False, .95, 24, 0, .35, 3200), lambda: door(True, .45, 26, .95, .4, 3200)])}),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    rows = ""
    for heading, sounds, kinds in SETS:
        rows += "<h2 class=part>%s</h2>" % heading
        cards = [("&ndash;", "In the game now", "Borrowed from another sound.", [[breaks.in_game(n) for n in now] for _, now, _, _, _ in sounds])]
        for letter, (title, words, makers) in kinds.items():
            all_ = []
            for (name, now, _, count, _), make in zip(sounds, makers):
                want = np.mean([power(band(breaks.in_game(n), 150, 9000)) for n in now])
                made = []
                for i in range(count):
                    x = make()
                    x *= min(want / power(band(x, 150, 9000)), .9)
                    made.append(x)
                    with open(os.path.join(OUT, "%s_%s_%d.wav" % (letter, name, i + 1)), "wb") as f:
                        f.write(as_wav(x))
                all_.append(made)
            cards.append((letter, title, words, all_))
        for letter, title, words, all_ in cards:
            out = np.zeros(int(3.0 * RATE))
            for (name, _, db, _, times), made in zip(sounds, all_):
                for i, at in enumerate(times):
                    add(out, made[i % len(made)], .1 + at, 10 ** (db / 20))
                p, hz = np.abs(np.fft.rfft(made[0])) ** 2, np.fft.rfftfreq(len(made[0]), 1 / RATE)
                w = int(.05 * RATE)
                print("MADE", name, title, "loud %.2f" % power(made[0]), "bands", [int(round(100 * p[(hz >= a) & (hz < b)].sum() / p.sum())) for a, b in [(0, 150), (150, 400), (400, 1000), (1000, 2500), (2500, 6000), (6000, 22050)]], [round(float(np.sqrt((made[0][i:i + w] ** 2).mean())), 2) for i in range(0, len(made[0]) - w, w)])
            print("PAGE peak %.2f" % abs(out).max())
            rows += '<section><b>%s</b><div><h3>%s</h3><p>%s</p><audio controls src="data:audio/wav;base64,%s"></audio></div></section>' % (
                letter, title, words, base64.b64encode(as_wav(out)).decode())
    page = """<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Digging, watering and doors</title><style>
body{background:#2b1b12;color:#fbefd5;font:18px/1.5 system-ui,sans-serif;max-width:640px;margin:0 auto;padding:32px 20px}
h1{font-size:28px;margin:0}.part{font-size:24px;margin:36px 0 0;color:#ffd05a}section{display:flex;gap:18px;background:#4a2e20;border:3px solid #a8734a;border-radius:14px;padding:16px 18px;margin:16px 0}
section>b{font-size:34px;min-width:34px;color:#ffd05a}section>div{flex:1;min-width:0}h3{font-size:20px;margin:0}p{margin:2px 0 10px}audio{width:100%}</style>
<h1>Digging, watering and doors</h1><p>All are about as loud as they would be in the game.</p>""" + rows + "</html>"
    with open(os.path.join(OUT, "garden.html"), "w", encoding="utf-8", newline="\n") as f:
        f.write(page)


if __name__ == "__main__":
    main()
