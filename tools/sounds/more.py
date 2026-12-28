"""Makes samples for the rest of the sounds, and one page to hear and pick them on. Only "use" touches the game's own sounds.
     blender -b --factory-startup -P tools/sounds/more.py -- <one of SETS>     (they can run side by side)
     blender -b --factory-startup -P tools/sounds/more.py -- page              (then this puts them together)
     blender -b --factory-startup -P tools/sounds/more.py -- use               (puts the user's PICKS in the game; then import)
Everything starts from recordings already in the game, with the sharp highs taken out."""
import base64, json, os, shutil, sys, wave, zlib
import aud
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import breaks, hits, sand_steps
from hits import RATE, GAME, OUT, add, as_wav, band, body, load, outdoors, pieces, pitched, power, struck, unit

WHAT = sys.argv[sys.argv.index("--") + 1]
rng = hits.rng = breaks.rng = sand_steps.rng = np.random.default_rng(zlib.crc32(WHAT.encode()))
R = rng.uniform
KEPT = os.path.join(hits.HERE, "originals")  # what the game had before
# What the user picked on 2026-12-26. Reeling in is their own recording, recordings/fishing_pole_reel.mp3.
PICKS = {"falls": "B", "wings": "C", "stone": "C", "water": "A", "eat": "C", "bow": "A", "hits": "C", "whoosh": "B", "splash": "C", "furnace": "C", "land": "C", "berries": "C", "reel": "their own", "gobble": "A"}


def real(name, by, low, top, long=9.0):
    """A recording from the game, re-pitched and kept between two pitches, faded at the end."""
    x = unit(band(pitched(load(name), by * R(.96, 1.04)), low, top))[:int(long * RATE)].copy()
    n = len(x) // 3
    x[-n:] *= np.linspace(1, 0, n) ** 2
    return x


def any_of(name, count):
    return "%s_%d" % (name, rng.integers(1, count + 1))


def swell(x, peak=.4):
    """Rises and falls instead of starting with a knock."""
    t = np.linspace(0, 1, len(x))
    return x * np.where(t < peak, np.sin(t / peak * np.pi / 2), np.cos((t - peak) / (1 - peak) * np.pi / 2)) ** 2


def done(out, low, top, fade=.12, air=.2):
    out = np.tanh(unit(band(outdoors(out, air), low, top)) * 1.3)
    n, m = int(fade * RATE), int(.002 * RATE)
    out[-n:] *= np.linspace(1, 0, n) ** 2
    out[:m] *= np.linspace(0, 1, m)
    return unit(out)


def blank(seconds):
    return np.zeros(int(seconds * RATE))


def loop(name, seconds, by=1.0):
    kept = os.path.join(KEPT, name + ".ogg")
    data = aud.Sound(os.path.abspath(kept if os.path.exists(kept) else os.path.join(GAME, name + ".ogg"))).data().mean(axis=1).astype(float)
    data = np.tile(data, 3) if len(data) < 2 * seconds * RATE else data
    return pitched(data, by)[:int(seconds * RATE)]


# ---- one maker for each kind of sound

def step(kind, by, low, top, sink, push, rise, most, grit=0):
    x = sand_steps.step(int(rng.integers(6)), kind, by, low, top, sink, push, rise, most)
    for i in range(grit):
        add(x, real(any_of("pick_stone", 2), R(.9, 1.4), 400, top, .04), R(.03, .2), R(.05, .16))
    return done(x, 60, top, .15, .1)


def wade(by, top, drops, low_part):
    out = blank(.6)
    add(out, swell(real(any_of("step_water", 5), by, 150, top, .5), .15), 0)
    add(out, real("plop", by * .8, 90, 900, .25), .02, low_part)
    for i in range(drops):
        add(out, real("plop", R(1.4, 2.2), 300, top, .06), R(.12, .42), R(.06, .2))
    return done(out, 80, top)


def bite(by, top, chews, wet):
    out = blank(.42)
    add(out, real("eat_%d" % rng.integers(1, 5), by, 120, top, .3), 0)
    for i in range(chews):
        add(out, real("eat_%d" % rng.integers(1, 5), by * .85, 120, top * .7, .12), .13 + i * .09, .4)
    add(out, real(any_of("step_water", 5), .8, 150, 1200, .15), .04, wet)
    return done(out, 90, top, .1, .05)


def bow(low, hum, fly, knock, top):
    out = blank(.6)
    add(out, real(any_of("pick_wood", 2), .8, 150, top, .1), 0, knock)
    add(out, struck(body(low, low * 6, 6, hum, .03, -14, 3), .004), 0, .7)
    add(out, swell(real(any_of("whoosh", 2), .9, 200, top, .4), .25), .02, fly)
    return done(out, 70, top)


def blow(by, weight, slap, top, pitch=80):
    out = blank(.45)
    add(out, breaks.thump(pitch, 1.4, .16), 0, weight)
    add(out, real(any_of("step_dirt", 6), by, 90, top, .22), 0, .8)
    add(out, real(any_of("step_grass", 6), by * .8, 150, top, .2), .008, slap)
    return done(out, 50, top)


def tumble(by, weight, top):
    out = blank(1.0)
    for at, loud in ((0, .55), (.17, 1.0), (.36, .4)):
        add(out, blow(by, weight, .6, top, 72), at, loud)
    for i in range(4):
        add(out, swell(real(any_of("step_grass", 6), .7, 200, top, .3)), R(.05, .5), .3)
    return done(out, 50, top, .3)


def swish(by, top, brush, long):
    out = blank(long)
    add(out, swell(real(any_of("whoosh", 2), by, 130, top, long)), 0)
    add(out, swell(real(any_of("step_grass", 6), .8, 200, top, long)), .03, brush)
    return done(out, 100, top, .08, .05)


def splash(by, top, weight, drops, long):
    out = blank(long)
    add(out, real("plop", by, 90, top, .3), 0, .8)
    add(out, breaks.thump(95, 1.0, .12), 0, weight)
    add(out, swell(real(any_of("step_water", 5), by * .9, 150, top, .6), .1), .02, .6)
    for i in range(drops):
        add(out, real("plop", R(1.3, 2.3), 300, top, .06), R(.15, long - .15), R(.05, .2))
    return done(out, 70, top)


def reel(clicks, by, water, top):
    out = blank(1.0)
    at = .0
    for i in range(clicks):
        add(out, real(any_of("pick_wood", 2), by * R(.95, 1.05), 250, top, .045), at, R(.5, .8))
        at += .8 / clicks * (1 + .5 * i / clicks)
    add(out, swell(real(any_of("step_water", 5), .8, 150, top, .7), .5), .2, water)
    return done(out, 150, top, .15)


def flaps(count, first, gap, by, top, air):
    """Wing beats: a push of air with a rustle of feathers, quicker and fainter as it gets away."""
    out = blank(.45 + count * gap)
    at = 0.0
    for i in range(count):
        far = 1 - .65 * i / count
        add(out, swell(real(any_of("whoosh", 2), by, 90, top * .7, gap * 1.5), .3), at, air * far)
        add(out, swell(real(any_of("step_grass", 6), by * 1.1, 180, top, gap * 1.2), .25), at, first * far)
        add(out, breaks.thump(85, .6, .07), at + gap * .2, .22 * far)
        at += gap * R(.92, 1.08)
    return done(out, 70, top, .3)


def furnace(low_part, crackle, hiss, top, long=4.5):
    out = unit(band(loop("campfire", long, .8), 170, 650)) * low_part + unit(band(loop("campfire", long, .9), 300, top)) * crackle
    out += unit(band(loop("sizzle", long, .8), 300, top)) * hiss
    return done(out, 130, top, .5, 0) * np.minimum(np.linspace(0, 9, len(out)), 1)


def feet(by, weight, top, brush):
    out = blank(.45)
    for at in (0, .035):
        add(out, real(any_of("step_dirt", 6), by, 80, top, .25), at, .7)
    add(out, breaks.thump(75, 1.2, .15), 0, weight)
    add(out, swell(real(any_of("step_grass", 6), .8, 200, top, .3), .2), .02, brush)
    return done(out, 50, top)


def berries(plucks, leaf, by, top):
    out = blank(.6)
    add(out, swell(real(any_of("step_grass", 6), 1.05, 300, top, .5)), 0, leaf)
    for i in range(plucks):
        add(out, real("pick_berries_%d" % rng.integers(1, 3), by, 200, top, .16), .05 + i * .13, .8)
        add(out, real("plop", 1.7, 250, 1500, .05), .06 + i * .13, .25)
    return done(out, 130, top, .15, .1)


EDGES = [40, 150, 400, 1000, 2500, 6000, 16000]


def tuned(x, target):
    """Turns each range of pitches up or down until the sound has the wanted share (in %) of each."""
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    mids = np.log([np.sqrt(a * b) for a, b in zip(EDGES, EDGES[1:])])
    for _ in range(6):
        X = np.fft.rfft(x)
        p = np.array([(np.abs(X[(f >= a) & (f < b)]) ** 2).sum() for a, b in zip(EDGES, EDGES[1:])])
        turn = np.clip(np.sqrt(np.array(target) / 100 / (p / p.sum() + 1e-9)), .2, 5)
        x = np.fft.irfft(X * np.exp(np.interp(np.log(np.maximum(f, 1)), mids, np.log(turn))), len(x))
    return unit(x)


def grit(target, grains, press, trail, stones, soft):
    """A step on a dirt road, after a video of one the user likes (measured, not copied): the foot presses for
    under a tenth of a second and hundreds of grains crunch, then a thin trail of them as it rolls off.
    Every grain is a snippet of a real step."""
    out = blank(.46)
    kinds = ["step_dirt_%d" % i for i in range(1, 7)] + ["step_grass_%d" % i for i in range(1, 7)] + ["step_stone_%d" % i for i in range(1, 7)] * (2 if stones else 0)
    real_ = [load(k) for k in kinds]
    for i in range(grains):
        x = real_[rng.integers(len(real_))]
        n = int(R(.006, .022 + soft) * RATE)
        at = rng.integers(0, max(len(x) // 2 - n, 1))
        bit = unit(pitched(x[at:at + n], R(.8, 1.35)))
        if rng.random() < trail:
            when, loud_ = R(.10, .36), R(.10, .34)
        else:
            when, loud_ = np.clip(rng.normal(.045, press), 0, .13), rng.lognormal(-1.0, .55)
        add(out, bit * np.hanning(len(bit)), when, loud_)
    for i in range(stones):
        add(out, real(any_of("pick_stone", 2), R(1.0, 1.5), 500, 3000, .03), R(.03, .3), R(.08, .25))
    body_ = real(any_of("step_dirt", 6), .85, 60, 700, .2)
    add(out, body_, .015, .5)
    out = tuned(out, target)
    t = np.arange(len(out)) / RATE
    return unit(out * np.minimum(t / .004, 1) * np.minimum((.46 - t) / .12, 1))


def gobble(by, top, answer=0):
    """The one gobble in recordings/turkey.mp3."""
    data = aud.Sound(os.path.join(hits.HERE, "recordings", "turkey.mp3")).data().mean(axis=1).astype(float)[int(.42 * RATE):int(1.68 * RATE)]
    x = unit(band(pitched(data, by * R(.98, 1.02)), 250, top))
    out = blank(len(x) / RATE + (1.35 if answer else .2))
    add(out, x, 0)
    if answer:
        add(out, band(pitched(data / abs(data).max(), by * 1.09), 250, top * .6), 1.35, answer)
    return done(out, 200, top, .15, .25)


def falls(louder, deep, top):
    """Walking up to the waterfall: from 22 metres away to 3, the way the game fades it, with the forest behind."""
    n = 9.0
    x = loop("waterfall", n)
    y = band(x, 40, top) + band(pitched(loop("waterfall", n * 1.1), .7)[:len(x)] if deep else x * 0, 40, 500) * deep
    y *= np.sqrt((x ** 2).mean() / (band(y, 150, 9000) ** 2).mean()) if deep or top < 9000 else 1
    far = np.interp(np.linspace(0, n, len(x)), [0, 6, n], [22, 3, 3])
    near = np.minimum(4.5 / far, 1.41) * 10 ** ((louder - 3) / 20)
    return y * near + loop("forest", n) * 10 ** (-3 / 20)


F = lambda f, *a, **k: (lambda: f(*a, **k))
walk = [i * .48 for i in range(6)]
# key: heading, where you hear it, [(name, what plays now, how loud the game plays it, versions, when on the page)], then the choices.
# Loudness follows the sound it replaces, or the number given in place of a name.
SETS = {
    "falls": ("Waterfall", "You walk up to it, then stand beside it.", [("waterfall", None, 0, 1, [0])], {
        "A": ("Louder up close", "The same waterfall, clearly stronger when you're beside it.", [F(falls, 5, 0, 20000)]),
        "B": ("Deep rumble", "A lower, heavier roar underneath.", [F(falls, 3, 1.3, 5000)]),
        "C": ("Soft hush", "Stronger, but with the hiss taken off. The softest on the ears.", [F(falls, 4, .4, 2200)])}),
    "wings": ("Wings", "Turkeys taking off, and the crow leaving.", [("wings", ["whoosh_1", "whoosh_2"], -4, 2, [0, 2.4])], {
        "A": ("Big heavy wings", "Strong, slow beats of a turkey getting off the ground.", [F(flaps, 7, .7, .17, .75, 2200, .9)]),
        "B": ("Soft feathers", "Gentle and airy. The softest on the ears.", [F(flaps, 6, .4, .18, .6, 1300, 1.0)]),
        "C": ("Quick flutter", "Fast and rustly, as if startled.", [F(flaps, 11, 1.0, .11, .95, 3000, .6)])}),
    "stone": ("Footsteps on stone", "", [("step_stone", ["step_stone_%d" % i for i in range(1, 7)], -2, 6, walk)], {
        "A": ("Boots on rock", "Firm, without the sharp click.", [F(step, "stone", .85, 130, 2800, .3, .25, .004, .55)]),
        "B": ("Soft soles", "Dull and round. The softest on the ears.", [F(step, "stone", .68, 100, 1500, .45, .2, .012, .45)]),
        "C": ("Loose pebbles", "Small stones shift under each step.", [F(step, "stone", .92, 150, 3300, .25, .4, .005, .5, 7)])}),
    "water": ("Footsteps in water", "Wading in the pond and river.", [("step_water", ["step_water_%d" % i for i in range(1, 6)], -2, 6, walk)], {
        "A": ("Ankle deep", "A soft slosh with a drop or two.", [F(wade, .85, 2800, 3, .4)]),
        "B": ("Slow and deep", "Low and round. The softest on the ears.", [F(wade, .62, 1500, 1, .7)]),
        "C": ("Splashy", "Lighter, with more drops falling back.", [F(wade, 1.0, 3500, 8, .25)])}),
    "eat": ("Eating", "", [("eat", ["eat_%d" % i for i in range(1, 5)], -2, 4, [0, .28, .56, 1.9, 2.18, 2.46])], {
        "A": ("Crunchy bite", "The crunch, without the sharp edge.", [F(bite, .88, 3200, 0, 0)]),
        "B": ("Soft munching", "Low and quiet. The softest on the ears.", [F(bite, .7, 1600, 1, .15)]),
        "C": ("Juicy", "Crunch with a bit of juice.", [F(bite, .95, 2900, 1, .5)])}),
    "bow": ("Shooting the bow", "", [("bow", ["bow_1", "bow_2"], -2, 2, [0, 1.3])], {
        "A": ("String and arrow", "A low twang, then the arrow flies off.", [F(bow, 125, .16, .6, .6, 2600)]),
        "B": ("Soft thump", "A dull string and little air. The softest on the ears.", [F(bow, 95, .12, .35, .4, 1400)]),
        "C": ("Strong bow", "A longer hum and a faster arrow.", [F(bow, 105, .34, .9, .8, 3000)])}),
    "hits": ("Hits", "In order: an animal is hit, a spear lands in the ground, you are bitten, you collapse.", [
        ("hit_animal", ["thud_1", "thud_2"], -1, 2, [0]), ("thud", ["thud_1", "thud_2"], -5, 2, [.9]), ("body_hit", ["thud_1", "thud_2"], -1, 2, [1.8]), ("body_fall", ["thud_1", "thud_2"], -3, 1, [2.7])], {
        "A": ("Solid", "Firm, dull thumps. The balanced one.", [F(blow, .75, .6, .3, 2000), F(blow, .95, .4, .4, 2400, 95), F(blow, .65, .8, .4, 1700, 70), F(tumble, .8, .5, 1900)]),
        "B": ("Muffled", "Low and gentle. The softest on the ears, and the least scary.", [F(blow, .6, .8, .2, 1000), F(blow, .75, .6, .3, 1300, 85), F(blow, .55, .9, .25, 900, 65), F(tumble, .65, .6, 1100)]),
        "C": ("Sharper", "More of a smack, easier to notice.", [F(blow, .95, .5, .7, 3200), F(blow, 1.1, .3, .7, 3300, 105), F(blow, .85, .7, .8, 2900, 80), F(tumble, .95, .4, 2900)])}),
    "whoosh": ("Swinging and jumping", "Tools, throwing, casting, and a quiet one for jumps.", [("whoosh", ["whoosh_1", "whoosh_2"], -3, 2, [0, .8, 1.6])], {
        "A": ("Light swing", "A smooth rush of air.", [F(swish, .8, 2300, .15, .32)]),
        "B": ("Slow and low", "Barely there. The softest on the ears.", [F(swish, .58, 1200, .1, .4)]),
        "C": ("Through the grass", "Air with a leafy brush.", [F(swish, .85, 2900, .6, .36)])}),
    "splash": ("Fishing splashes", "In order: the float lands, a fish bites, the fish comes out.", [("plop", ["plop"], -6, 1, [0]), ("bite", ["bite"], -4, 1, [1.0]), ("catch", ["catch"], -5, 1, [2.0])], {
        "A": ("Pond splash", "Round plops and a proper splash at the end.", [F(splash, .9, 2300, .2, 1, .5), F(splash, .8, 2600, .3, 4, .7), F(splash, .7, 3000, .4, 8, 1.1)]),
        "B": ("Gentle", "Low and small. The softest on the ears.", [F(splash, .75, 1300, .3, 0, .5), F(splash, .65, 1500, .4, 2, .7), F(splash, .55, 1800, .5, 4, 1.1)]),
        "C": ("Lively", "Lots of drops flying.", [F(splash, 1.1, 3200, .1, 4, .6), F(splash, 1.0, 3500, .2, 9, .8), F(splash, .85, 3600, .3, 18, 1.2)])}),
    "reel": ("Reeling in", "New: the game has no sound for this yet.", [("reel", .13, -5, 2, [0, 1.6])], {
        "A": ("Wooden reel", "Soft wooden clicks and the line in the water.", [F(reel, 11, .9, .4, 2600)]),
        "B": ("Quiet reel", "Fewer, duller clicks. The softest on the ears.", [F(reel, 8, .65, .3, 1400)]),
        "C": ("Fast reel", "Quick ticking with more water.", [F(reel, 18, 1.15, .7, 3200)])}),
    "furnace": ("Furnace at work", "It uses the sizzle of food cooking for now. This one keeps going while iron melts.", [("furnace", ["sizzle"], -2, 1, [0])], {
        "A": ("Glowing fire", "A low roar with some crackle.", [F(furnace, .8, .5, 0, 2400)]),
        "B": ("Deep hum", "Almost only the low roar. The softest on the ears.", [F(furnace, 1.0, .15, 0, 900)]),
        "C": ("Hot metal", "Fire with a gentle bubbling hiss.", [F(furnace, .7, .4, .35, 2600)])}),
    "land": ("Landing from a jump", "", [("land", ["step_dirt_%d" % i for i in range(1, 7)], -2, 3, [0, .9, 1.8])], {
        "A": ("Both feet", "A firm double step.", [F(feet, .8, .5, 2000, .2)]),
        "B": ("Soft landing", "Low and cushioned. The softest on the ears.", [F(feet, .62, .7, 1100, .2)]),
        "C": ("Rustly landing", "Grass and leaves scatter.", [F(feet, .9, .35, 2900, .8)])}),
    "berries": ("Picking berries", "", [("pick_berries", ["pick_berries_1", "pick_berries_2"], -3, 3, [0, 1.0, 2.0])], {
        "A": ("Pluck and rustle", "Leaves move and berries pop off.", [F(berries, 2, .5, .9, 2600)]),
        "B": ("Soft picking", "Quiet and low. The softest on the ears.", [F(berries, 1, .35, .7, 1400)]),
        "C": ("A whole handful", "Quick plucks with more leaves.", [F(berries, 4, .7, 1.0, 3000)])}),
    "gobble": ("Turkey gobble", "The big male turkeys, now and then as they wander.", [("gobble", .12, -4, 2, [0, 3.2])], {
        "A": ("Clear gobble", "Just as it was recorded.", [F(gobble, 1.0, 5000)]),
        "B": ("Big old tom", "Deeper and rounder. The softest on the ears.", [F(gobble, .85, 1500)]),
        "C": ("Call and answer", "One gobbles, and another answers from further off.", [F(gobble, 1.0, 3500, .35)])}),
    "dirt2": ("Footsteps on dirt, second try", "The road, and the ground round the campfire. Modelled on the video you sent.", [("step_dirt", .10, -2, 6, [i * .51 for i in range(9)])], {
        "A": ("Packed dirt road", "A crisp, gritty crunch, like the middle of the video.", [F(grit, [5, 11, 42, 35, 5, 1], 170, .020, .34, 3, 0)]),
        "B": ("Sandy road", "Finer and drier, like the sandy stretch later on.", [F(grit, [8, 8, 27, 43, 12, 2], 260, .026, .42, 0, .006)]),
        "C": ("Soft dirt", "Fuller, with less crunch, like the start. The softest on the ears.", [F(grit, [17, 27, 30, 23, 3, 0], 150, .030, .30, 0, .02)])}),
}


def shares(x):
    p, hz = np.abs(np.fft.rfft(x)) ** 2, np.fft.rfftfreq(len(x), 1 / RATE)
    return [int(round(100 * p[(hz >= a) & (hz < b)].sum() / p.sum())) for a, b in [(0, 150), (150, 400), (400, 1000), (1000, 2500), (2500, 6000), (6000, 22050)]]


def loud(x):
    """How loud it seems: the deep part a small speaker can't play counts for little."""
    return power(band(x, 100, 9000))


def old(name):
    if name == "sizzle":
        return loop(name, 4.5)
    kept = os.path.join(KEPT, name + ".wav")
    if not os.path.exists(kept):
        return breaks.in_game(name)
    with wave.open(kept) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).mean(axis=1) / 32768
        return np.interp(np.arange(0, len(x), w.getframerate() / RATE), np.arange(len(x)), x)


def make(key):
    heading, where, sounds, kinds = SETS[key]
    cards = []
    if key == "falls":
        cards.append(("now", "In the game now", "", [[falls(0, 0, 20000)]]))
    elif key == "dirt2":
        cards.append(("now", "In the game now", "The dull one you didn't like.", [[breaks.in_game("step_dirt_%d" % i) for i in range(1, 7)]]))
    elif isinstance(sounds[0][1], list):
        cards.append(("now", "In the game now", "", [[old(n) for n in s[1]] for s in sounds]))
    for letter, (title, words, makers) in kinds.items():
        all_ = []
        for (name, now, _, count, _), maker in zip(sounds, makers):
            made = [maker() for _ in range(count)]
            if key != "falls":
                want = now if isinstance(now, float) else np.mean([loud(old(n)) for n in now])
                made = [x * min(want / loud(x), .9 / abs(x).max()) for x in made]
                for i, x in enumerate(made):
                    with open(os.path.join(OUT, "%s_%s_%d.wav" % (letter, name, i + 1)), "wb") as f:
                        f.write(as_wav(x))
            all_.append(made)
        cards.append((letter, title, words, all_))
    clips = []
    for letter, title, words, all_ in cards:
        out = blank(.3 + max(s[4][-1] + max(len(x) for x in made) / RATE for s, made in zip(sounds, all_)))
        for (_, _, db, _, times), made in zip(sounds, all_):
            for i, at in enumerate(times):
                add(out, made[i % len(made)], .1 + at, 10 ** (db / 20))
        clips.append((letter, title, words, out))
    loudest = max(abs(c[3]).max() for c in clips)
    rows = []
    for letter, title, words, out in clips:
        out = out * min(1, .95 / loudest)  # all turned down alike, so they still compare fairly
        print("MADE", key, letter, title, "%.1fs" % (len(out) / RATE), "peak %.2f loud %.3f" % (abs(out).max(), loud(out)), "bands", shares(out))
        rows.append((letter, title, words, small(out, key)))
    with open(os.path.join(OUT, "more_%s.json" % key), "w") as f:
        json.dump(rows, f)


def small(x, key):
    """The clip as an mp3, to keep the page light."""
    path = os.path.join(OUT, "more_%s.mp3" % key)
    aud.Sound.buffer(np.clip(x, -1, 1).astype(np.float32).reshape(-1, 1), RATE).write(path, RATE, 1, aud.FORMAT_S16, aud.CONTAINER_MP3, aud.CODEC_MP3, 96000)
    with open(path, "rb") as f:
        data = f.read()
    os.remove(path)
    return base64.b64encode(data).decode()


STYLE = """body{background:#2b1b12;color:#fbefd5;font:18px/1.5 system-ui,sans-serif;max-width:640px;margin:0 auto;padding:32px 20px 150px}
h1{font-size:28px;margin:0}h2{font-size:24px;margin:40px 0 0;color:#ffd05a}h2+p{margin-top:2px}
section{display:flex;gap:16px;background:#4a2e20;border:3px solid #a8734a;border-radius:14px;padding:14px 16px;margin:14px 0}
section.on{border-color:#ffd05a;background:#5d3b27}section>div{flex:1;min-width:0}h3{font-size:20px;margin:0}p{margin:2px 0 10px}audio{width:100%}
button{font:700 24px system-ui,sans-serif;min-width:52px;border-radius:10px;border:2px solid #ffd05a;background:none;color:#ffd05a;cursor:pointer}
.on button{background:#ffd05a;color:#2b1b12}button:focus-visible{outline:3px solid #fff}section>i{min-width:52px;text-align:center;font-style:normal;font-size:28px}
footer{position:fixed;left:0;right:0;bottom:0;background:#1d120b;border-top:3px solid #a8734a;padding:12px 20px}
footer>div{max-width:640px;margin:auto;display:flex;gap:12px;align-items:center}#picks{flex:1;min-width:0;font-size:15px;max-height:92px;overflow:auto;user-select:all}footer button{font-size:17px;padding:10px 16px}"""
SCRIPT = """const picks={},total=document.querySelectorAll('h2').length,line=document.getElementById('picks');
function show(){const k=Object.keys(picks);line.textContent=k.length?'My picks ('+k.length+' of '+total+'): '+k.map(n=>n+' '+picks[n]).join(', '):'Press a letter to pick it. Your picks collect here.'}
document.querySelectorAll('section button').forEach(b=>b.onclick=()=>{const n=b.dataset.of,was=picks[n]===b.textContent;
document.querySelectorAll('section button').forEach(o=>{if(o.dataset.of===n){const on=o===b&&!was;o.parentNode.classList.toggle('on',on);o.setAttribute('aria-pressed',on)}});
if(was)delete picks[n];else picks[n]=b.textContent;show()});
document.querySelectorAll('audio').forEach(a=>a.onplay=()=>document.querySelectorAll('audio').forEach(o=>{if(o!==a)o.pause()}));
document.getElementById('copy').onclick=e=>{const r=document.createRange();r.selectNodeContents(line);getSelection().removeAllRanges();getSelection().addRange(r);
e.target.textContent=document.execCommand('copy')?'Copied':'Press Ctrl+C'};show()"""


def page(file="more.html"):
    rows = ""
    waiting = {k: v for k, v in SETS.items() if k not in PICKS}  # only what is still to be picked
    for key, (heading, where, _, _) in waiting.items():
        rows += "<h2>%s</h2><p>%s</p>" % (heading, where)
        with open(os.path.join(OUT, "more_%s.json" % key)) as f:
            for letter, title, words, sound in json.load(f):
                mark = "<i>&ndash;</i>" if letter == "now" else '<button data-of="%s" aria-pressed="false" aria-label="Pick %s, %s">%s</button>' % (heading, letter, title, letter)
                rows += '<section>%s<div><h3>%s</h3><p>%s</p><audio controls preload="none" src="data:audio/mpeg;base64,%s"></audio></div></section>' % (mark, title, words, sound)
    with open(os.path.join(OUT, file), "w", encoding="utf-8", newline="\n") as f:
        f.write('<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Pick the new sounds</title><style>' + STYLE +
                "</style><h1>Pick the new sounds</h1><p>Start with the volume low. Press a letter to pick it, then copy your picks at the bottom and paste them to Claude. Skip any you want to leave as they are.</p>" + rows +
                '<footer><div><div id="picks" aria-live="polite"></div><button id="copy">Copy</button></div></footer><script>' + SCRIPT + "</script></html>")
    print("PAGE", len(waiting), "kinds")


def joined(x, seconds, over=1.5):
    """Makes a sound go round without a seam: its end fades into what came before its beginning."""
    n, m = int(seconds * RATE), int(over * RATE)
    t = np.linspace(0, np.pi / 2, m)
    out = x[m:m + n].copy()
    out[-m:] = out[-m:] * np.cos(t) + x[:m] * np.sin(t)
    return out


def write_loop(name, x):
    x = np.clip(x, -1, 1).astype(np.float32).reshape(-1, 1)
    aud.Sound.buffer(x, RATE).write(os.path.abspath(os.path.join(GAME, name + ".ogg")), RATE, 1, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 128000)
    print("LOOP", name, "%.1fs" % (len(x) / RATE), "peak %.2f" % abs(x).max(), "seam %.4f" % abs(x[0] - x[-1]).max())


def use():
    os.makedirs(KEPT, exist_ok=True)
    files = os.listdir(GAME)
    for key, letter in PICKS.items():
        for name, _, _, count, _ in SETS[key][2]:
            if key in ("falls", "furnace", "reel"):
                continue
            for f in files:  # keep the old ones for the makers, and clear them out of the game
                stem = f[:-4]
                if f.endswith(".wav") and (stem == name or stem.rsplit("_", 1)[0] == name and stem.rsplit("_", 1)[1].isdigit()):
                    if not os.path.exists(os.path.join(KEPT, f)):
                        shutil.copy(os.path.join(GAME, f), KEPT)
                    os.remove(os.path.join(GAME, f))
                    if os.path.exists(os.path.join(GAME, f + ".import")) and (count == 1 or int(stem.rsplit("_", 1)[1]) > count):
                        os.remove(os.path.join(GAME, f + ".import"))
            for i in range(1, count + 1):
                shutil.copy(os.path.join(OUT, "%s_%s_%d.wav" % (letter, name, i)), os.path.join(GAME, "%s_%d.wav" % (name, i)))
            print("USED", name, letter, count)
    if not os.path.exists(os.path.join(KEPT, "waterfall.ogg")):
        shutil.copy(os.path.join(GAME, "waterfall.ogg"), KEPT)
    # The same recipe as falls(3, 1.3, 5000) and furnace(.7, .4, .35, 2600), made long enough to go round.
    x = loop("waterfall", 32)
    y = band(x, 40, 5000) + band(pitched(loop("waterfall", 34), .7)[:len(x)], 40, 500) * 1.3
    y *= np.sqrt((x ** 2).mean() / (band(y, 150, 9000) ** 2).mean())
    write_loop("waterfall", joined(y, 30))
    f = joined(furnace(.7, .4, .35, 2600, 15)[int(.7 * RATE):], 12)
    write_loop("furnace", f * loud(old("sizzle")) / loud(f))
    data = aud.Sound(os.path.join(hits.HERE, "recordings", "fishing_pole_reel.mp3")).data().mean(axis=1).astype(float)
    for i, (start, end) in enumerate([(0, 1.55), (1.55, 2.55)]):  # its two turns of the handle
        x = data[int(start * RATE):int(end * RATE)].copy()
        a, b = int(.01 * RATE), int(.15 * RATE)
        x[:a] *= np.linspace(0, 1, a)
        x[-b:] *= np.linspace(1, 0, b) ** 2
        x *= .13 / power(x)
        with open(os.path.join(GAME, "reel_%d.wav" % (i + 1)), "wb") as out:
            out.write(as_wav(x))
        print("USED reel", i + 1, "peak %.2f" % abs(x).max())


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    {"page": page, "use": use}.get(WHAT, lambda: make(WHAT))()
