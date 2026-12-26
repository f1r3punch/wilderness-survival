"""Makes chopping and mining sounds to choose from, and a page to hear them on. Nothing here touches the game's own sounds.
     blender -b --factory-startup -P tools/sounds/hits.py
Each hit is layered: the strike, the ring of the trunk or rock, real cracks and grit cut from recordings already in
the game, then chips falling. The user picked chop A and mine C, now in the game. Every hit in a set shares one trunk or rock, so they sound like the same thing hit again."""
import base64, io, os, wave
import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..", "sounds")
OUT = os.path.join(HERE, "samples")
RATE = 44100
HITS = 5
rng = np.random.default_rng(23)


def unit(x):
    return x / max(abs(x).max(), 1e-6)


def load(name):
    kept = os.path.join(HERE, "originals", name + ".wav")  # the first chops and blows, since replaced in the game
    sound = aud.Sound(os.path.abspath(kept if os.path.exists(kept) else os.path.join(GAME, name + ".wav")))
    data, rate = sound.data().mean(axis=1).astype(float), sound.specs[0]
    if rate != RATE:
        data = np.interp(np.arange(0, len(data), rate / RATE), np.arange(len(data)), data)
    return unit(data)


def band(x, low, high):
    """Keeps only the pitches between low and high, with soft edges."""
    n = len(x) + 4096
    f = np.fft.rfftfreq(n, 1 / RATE)
    keep = 1 / (1 + (f / high) ** 4) * (1 - 1 / (1 + (f / max(low, 1)) ** 4))
    return np.fft.irfft(np.fft.rfft(x, n) * keep, n)[:len(x)]


def add(into, what, at, loud=1.0):
    i = int(at * RATE)
    m = min(len(what), len(into) - i)
    if m > 0:
        into[i:i + m] += what[:m] * loud


def pitched(x, by):
    """Higher and shorter above 1, lower and longer below."""
    return np.interp(np.arange(0, len(x) - 1, by), np.arange(len(x)), x)


def pieces(name, length, least=0.25):
    """Cuts a recording into its separate knocks, each starting right on the knock."""
    x = load(name)
    w = int(0.004 * RATE)
    e = np.array([abs(x[i:i + w]).max() for i in range(0, len(x) - w, w)])
    found, last = [], -99
    for i in range(1, len(e)):
        if e[i] > least and e[i] > 1.8 * e[i - 1] and i - last > 8:
            bit = x[max(i * w - 40, 0):i * w + int(length * RATE)].copy()
            fade = len(bit) // 2
            bit[-fade:] *= np.linspace(1, 0, fade) ** 2
            bit[:30] *= np.linspace(0, 1, 30)
            found.append(unit(bit))
            last = i
    return found or [unit(x[:int(length * RATE)])]


def body(low, high, count, fade_low, fade_high, tilt, seed):
    """The pitches a lump of wood or rock rings at: (pitch, loudness, seconds to die away)."""
    own = np.random.default_rng(seed)
    at = np.linspace(0, 1, count)
    pitch = low * (high / low) ** at * own.uniform(0.93, 1.07, count)
    return pitch, 10 ** (tilt * at / 20) * own.uniform(0.6, 1.0, count), fade_low * (fade_high / fade_low) ** at


def struck(modes, hardness):
    """Strikes a body. A hard edge (small number, in seconds) wakes the high pitches, a blunt one only the low."""
    pitch, loud, fades = modes
    t = np.arange(int(0.45 * RATE)) / RATE
    ring = np.zeros(len(t))
    bend = rng.uniform(0.975, 1.025)
    for p, l, f in zip(pitch, loud, fades):
        ring += l * rng.uniform(0.7, 1.25) * np.sin(2 * np.pi * p * bend * t + rng.uniform(0, 6.28)) * np.exp(-t * 6.9 / f)
    n = max(int(hardness * RATE), 8)
    blow = np.hanning(n) * (1 + 0.7 * rng.standard_normal(n))
    return unit(np.convolve(ring, blow)[:len(t)])


def noise(seconds, low, high):
    n = int(seconds * RATE)
    return unit(band(rng.standard_normal(n) * np.exp(-np.arange(n) / n * 6), low, high))


def outdoors(x, much):
    """Faint, dull reflections off the trees around."""
    out = x.copy()
    for wait, loud in [(0.019, 0.5), (0.034, 0.4), (0.057, 0.3), (0.083, 0.2)]:
        add(out, band(x, 150, 1800), wait * rng.uniform(0.95, 1.05), loud * much)
    return out


def finish(x, top):
    out = np.tanh(unit(band(outdoors(x, 0.35), 55, top)) * 1.4)
    fade = int(0.15 * RATE)
    out[-fade:] *= np.linspace(1, 0, fade) ** 2
    return unit(out)


def chop(modes, hard, thump, bite, crack, chips, top):
    out = np.zeros(int(0.55 * RATE))
    add(out, struck(modes, hard), 0, 1.0)
    t = np.arange(int(0.12 * RATE)) / RATE
    add(out, np.sin(2 * np.pi * (75 * t + 1.6 * (1 - np.exp(-t * 45)))) * np.exp(-t * 38), 0, thump)
    add(out, noise(0.018, 500, 4200), 0, bite)
    add(out, unit(band(pitched(load("chop_%d" % rng.choice([1, 4])), rng.uniform(0.8, 0.95)), 250, 3800)), 0.001, 0.45)
    cracks = pieces("tree_fall", 0.07)
    for i in range(2):
        add(out, unit(band(pitched(cracks[rng.integers(len(cracks))], rng.uniform(0.95, 1.3)), 500, 4500)), rng.uniform(0.006, 0.035), crack * rng.uniform(0.5, 1))
    bits = pieces("logs_drop", 0.05)
    for i in range(int(chips * 8)):
        add(out, unit(band(pitched(bits[rng.integers(len(bits))], rng.uniform(1.2, 1.9)), 600, 5000)), rng.uniform(0.13, 0.36), 0.11 * rng.uniform(0.3, 1))
    return finish(out, top)


def mine(modes, hard, steel, steel_loud, thump, crunch, grit, top):
    out = np.zeros(int(0.6 * RATE))
    add(out, struck(modes, hard), 0, 0.9)
    add(out, struck(steel, 0.0006), 0, steel_loud)
    t = np.arange(int(0.10 * RATE)) / RATE
    add(out, np.sin(2 * np.pi * (85 * t + 1.2 * (1 - np.exp(-t * 60)))) * np.exp(-t * 45), 0, thump)
    add(out, noise(0.012, 900, 5500), 0, 0.5)
    breaks = pieces("rock_break", 0.11)
    add(out, unit(band(pitched(breaks[rng.integers(len(breaks))], rng.uniform(1.0, 1.35)), 250, 4500)), 0.003, crunch)
    bits = pieces("stones_drop", 0.05) + pieces("pick_stone_1", 0.05)
    for i in range(int(grit * 10)):
        add(out, unit(band(pitched(bits[rng.integers(len(bits))], rng.uniform(0.8, 1.5)), 500, 4500)), 0.07 + 0.38 * rng.beta(1.2, 2.5), 0.17 * rng.uniform(0.25, 1))
    return finish(out, top)


STEEL = body(1500, 4300, 6, .07, .03, -8, 5)
SETS = [
    ("chop", "Chopping a tree", ["chop_1", "chop_2", "chop_3", "chop_4"], chop, {
        "A": ("Solid trunk", "A firm, woody thunk. The balanced one.",
              dict(modes=body(140, 1700, 16, .12, .025, -9, 1), hard=.0022, thump=.55, bite=.35, crack=.35, chips=.4, top=5500)),
        "B": ("Big old tree", "Deeper and rounder. The softest on the ears.",
              dict(modes=body(95, 1000, 14, .16, .035, -10, 2), hard=.0040, thump=.85, bite=.18, crack=.22, chips=.25, top=3600)),
        "C": ("Splintering wood", "Sharper bite, with cracks and chips flying off.",
              dict(modes=body(170, 2100, 18, .09, .02, -7, 3), hard=.0016, thump=.45, bite=.5, crack=.75, chips=1.0, top=6500))}),
    ("mine", "Mining rock", ["mine_1", "mine_2", "mine_3"], mine, {
        "A": ("Pick on stone", "A clear strike with a short touch of steel, then a little grit.",
              dict(modes=body(260, 2600, 18, .07, .018, -6, 6), hard=.0011, steel=STEEL, steel_loud=.28, thump=.5, crunch=.5, grit=.6, top=6000)),
        "B": ("Heavy boulder", "Deep and dull, hardly any steel. The softest on the ears.",
              dict(modes=body(150, 1500, 16, .10, .025, -8, 7), hard=.0024, steel=STEEL, steel_loud=.08, thump=.9, crunch=.55, grit=.45, top=3800)),
        "C": ("Crumbling rock", "The rock cracks and small stones tumble down after each hit.",
              dict(modes=body(230, 2200, 18, .06, .018, -7, 8), hard=.0014, steel=STEEL, steel_loud=.16, thump=.6, crunch=.95, grit=1.6, top=5500))}),
]


def as_wav(x):
    f = io.BytesIO()
    with wave.open(f, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    return f.getvalue()


def power(x):
    """How loud the loudest 50 thousandths of a second are."""
    w = int(0.05 * RATE)
    return np.sqrt(np.convolve(x ** 2, np.ones(w) / w, "valid").max())


def swings(hits):
    """Eight blows at about the speed the camper works, all sets equally loud."""
    out = np.zeros(int(6.4 * RATE))
    for i in range(8):
        add(out, hits[i % len(hits)] * 0.15 / power(hits[i % len(hits)]), 0.1 + i * 0.75)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    rows = ""
    for name, heading, now, make, kinds in SETS:
        rows += "<h2 class=part>%s</h2>" % heading
        cards = [("now", "The old sounds", "For comparison.", [load(n) for n in now])]
        for letter, (title, words, how) in kinds.items():
            hits = [make(**how) for _ in range(HITS)]
            for i, h in enumerate(hits):
                with open(os.path.join(OUT, "%s_%s_%d.wav" % (letter, name, i + 1)), "wb") as f:
                    f.write(as_wav(h * 0.8))
            cards.append((letter, title, words, hits))
        for letter, title, words, hits in cards:
            sound = swings(hits)
            shares = []
            for h in hits:
                p, hz = np.abs(np.fft.rfft(h)) ** 2, np.fft.rfftfreq(len(h), 1 / RATE)
                shares.append([100 * p[(hz >= a) & (hz < b)].sum() / p.sum() for a, b in [(0, 150), (150, 400), (400, 1000), (1000, 2500), (2500, 6000), (6000, 22050)]])
            print("MADE", name, letter, "peak %.2f" % abs(sound).max(), "bands", np.mean(shares, 0).round().astype(int).tolist(), "differ by", np.std(shares, 0).round().astype(int).tolist())
            rows += '<section><b>%s</b><div><h3>%s</h3><p>%s</p><audio controls src="data:audio/wav;base64,%s"></audio></div></section>' % (
                letter if letter != "now" else "&ndash;", title, words, base64.b64encode(as_wav(sound)).decode())
    page = """<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Chopping and mining</title><style>
body{background:#2b1b12;color:#fbefd5;font:18px/1.5 system-ui,sans-serif;max-width:640px;margin:0 auto;padding:32px 20px}
h1{font-size:28px;margin:0}.part{font-size:24px;margin:36px 0 0;color:#ffd05a}section{display:flex;gap:18px;background:#4a2e20;border:3px solid #a8734a;border-radius:14px;padding:16px 18px;margin:16px 0}
section>b{font-size:34px;min-width:34px;color:#ffd05a}section>div{flex:1;min-width:0}h3{font-size:20px;margin:0}p{margin:2px 0 10px}audio{width:100%}</style>
<h1>Chopping and mining</h1><p>Each one is eight blows, all about equally loud. Start with the volume low.</p>""" + rows + "</html>"
    with open(os.path.join(OUT, "hits.html"), "w", encoding="utf-8", newline="\n") as f:
        f.write(page)


if __name__ == "__main__":
    main()
