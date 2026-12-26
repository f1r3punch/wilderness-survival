"""Makes wood floor footsteps to choose from, and a page to hear them on. Nothing here touches the game's own sounds.
     blender -b --factory-startup -P tools/sounds/wood_steps.py
A boot recording already in the game gives each step its touch; wooden boards are then made to ring under it."""
import base64, io, os, wave
import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..", "sounds")
OUT = os.path.join(HERE, "samples")
RATE = 44100
rng = np.random.default_rng(7)


def load(name):
    kept = os.path.join(HERE, "originals", name + ".wav")  # steps since replaced in the game
    sound = aud.Sound(os.path.abspath(kept if os.path.exists(kept) else os.path.join(GAME, name + ".wav")))
    data = sound.data().mean(axis=1).astype(float)
    rate = sound.specs[0]
    if rate != RATE:
        data = np.interp(np.arange(0, len(data), rate / RATE), np.arange(len(data)), data)
    return data / max(abs(data).max(), 1e-6)


def band(x, low, high):
    """Keeps only the pitches between low and high, with soft edges."""
    n = len(x) + 4096
    f = np.fft.rfftfreq(n, 1 / RATE)
    keep = 1 / (1 + (f / high) ** 6) * (1 - 1 / (1 + (f / max(low, 1)) ** 4))
    return np.fft.irfft(np.fft.rfft(x, n) * keep, n)[: len(x)]


def boards(modes, spread):
    """How a floor rings when struck: (pitch, loudness, seconds to die away)."""
    t = np.arange(int(0.35 * RATE)) / RATE
    out = np.zeros(len(t))
    for pitch, loud, fades in modes:
        p = pitch * rng.uniform(1 - spread, 1 + spread)
        out += loud * rng.uniform(0.8, 1.2) * np.sin(2 * np.pi * p * t + rng.uniform(0, 0.6)) * np.exp(-t * 6.9 / fades)
    return out


def tap(seconds, dull):
    """The push of a sole on the boards."""
    n = int(seconds * RATE)
    return band(rng.standard_normal(n) * np.hanning(n * 2)[n:], 40, dull)


def add(into, what, at, loud=1.0):
    i = int(at * RATE)
    m = min(len(what), len(into) - i)
    into[i:i + m] += what[:m] * loud


def unit(x):
    return x / max(abs(x).max(), 1e-6)


def step(modes, spread, heel, toe_after, toe_loud, dull, scuff, scuff_band, creak=False):
    out = np.zeros(int(0.42 * RATE))
    ring = boards(modes, spread)
    add(out, unit(np.convolve(tap(heel, dull), ring)), 0.004, 1.0)
    add(out, unit(np.convolve(tap(heel * 1.4, dull * 0.7), boards(modes, spread))), toe_after * rng.uniform(0.85, 1.15), toe_loud)
    sole = load("step_dirt_%d" % rng.integers(1, 7))
    add(out, unit(band(sole, *scuff_band)), 0.0, scuff)
    if creak:
        n = int(rng.uniform(0.16, 0.24) * RATE)
        t = np.arange(n) / RATE
        pitch = np.cumsum(np.linspace(rng.uniform(75, 95), rng.uniform(110, 140), n)) / RATE
        clicks = np.diff(np.floor(pitch), prepend=0) * rng.uniform(0.6, 1.0, n)
        squeak = np.convolve(clicks, boards([(430, 1, 0.03), (870, 0.7, 0.02), (1350, 0.35, 0.015)], 0.05))[:n]
        add(out, unit(squeak) * np.hanning(n), 0.07, 0.22)
    fade = int(0.08 * RATE)
    out[-fade:] *= np.linspace(1, 0, fade) ** 2
    return unit(out)


# The iPad's small speakers play little below 300 Hz, so every kind needs some knock above that.
KINDS = {
    "A": ("Soft boots on boards", "Quiet, rounded and warm. The gentlest one.",
          dict(modes=[(110, .5, .10), (205, .8, .08), (340, 1.0, .06), (520, .7, .045), (810, .35, .03)], spread=.05, heel=.006, toe_after=.085, toe_loud=.45, dull=1500, scuff=.16, scuff_band=(300, 2200))),
    "B": ("Hollow cabin floor", "Deeper, with an empty space under the boards.",
          dict(modes=[(88, .35, .17), (156, .45, .15), (262, .8, .12), (430, 1.0, .09), (690, .8, .055), (1080, .5, .035)], spread=.04, heel=.004, toe_after=.095, toe_loud=.5, dull=2400, scuff=.13, scuff_band=(300, 2600))),
    "C": ("Firm heel and toe", "A clearer knock on solid planks, heel then toe.",
          dict(modes=[(150, .4, .09), (310, .8, .07), (560, 1.0, .05), (930, .8, .035), (1540, .55, .022), (2350, .3, .014)], spread=.05, heel=.0022, toe_after=.075, toe_loud=.55, dull=5000, scuff=.14, scuff_band=(400, 4000))),
    "D": ("Old creaky boards", "Like B, with a small creak on every third step.",
          dict(modes=[(95, .35, .16), (170, .45, .14), (285, .8, .10), (465, 1.0, .075), (740, .8, .05), (1150, .5, .03)], spread=.05, heel=.004, toe_after=.09, toe_loud=.5, dull=2600, scuff=.14, scuff_band=(300, 2800), )),
}


def as_wav(x):
    f = io.BytesIO()
    with wave.open(f, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    return f.getvalue()


def level(x):
    """The same loudness for all, so that louder doesn't seem better."""
    loud = np.sqrt((x[abs(x) > 0.02] ** 2).mean())
    return x * min(0.16 / loud, 0.95 / abs(x).max())


def walk(steps):
    """Eight steps walking and eight running, as fast as the camper's feet."""
    out = np.zeros(int(5.6 * RATE))
    for i in range(8):
        add(out, steps[i % len(steps)] * rng.uniform(.85, 1), 0.05 + i * 0.302)
        add(out, steps[(i * 5 + 2) % len(steps)] * rng.uniform(.9, 1), 3.0 + i * 0.231, 1.25)
    return level(out)


os.makedirs(OUT, exist_ok=True)
cards = [("now", "What the game plays now", "The stone footsteps, for comparison.", walk([load("step_stone_%d" % i) for i in range(1, 7)]))]
for letter, (title, words, how) in KINDS.items():
    steps = [step(creak=(letter == "D" and i % 3 == 0), **how) for i in range(6)]
    for i, s in enumerate(steps):
        with open(os.path.join(OUT, "%s_step_wood_%d.wav" % (letter, i + 1)), "wb") as f:
            f.write(as_wav(level(s)))
    cards.append((letter, title, words, walk(steps)))

rows = ""
for letter, title, words, sound in cards:
    f = np.abs(np.fft.rfft(sound)) ** 2
    hz = np.fft.rfftfreq(len(sound), 1 / RATE)
    print("MADE", letter, title, "peak %.2f" % abs(sound).max(), "centre %d Hz" % ((f * hz).sum() / f.sum()), "above 300 Hz %.0f%%" % (100 * f[hz > 300].sum() / f.sum()), "above 2 kHz %.1f%%" % (100 * f[hz > 2000].sum() / f.sum()))
    rows += '<section><b>%s</b><div><h2>%s</h2><p>%s</p><audio controls preload="auto" src="data:audio/wav;base64,%s"></audio></div></section>' % (
        letter if letter != "now" else "&ndash;", title, words, base64.b64encode(as_wav(sound)).decode())
page = """<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Wood floor footsteps</title><style>
body{background:#2b1b12;color:#fbefd5;font:18px/1.5 system-ui,sans-serif;max-width:640px;margin:0 auto;padding:32px 20px}
h1{font-size:28px;margin:0}section{display:flex;gap:18px;background:#4a2e20;border:3px solid #a8734a;border-radius:14px;padding:16px 18px;margin:16px 0}
section>b{font-size:34px;min-width:34px;color:#ffd05a}section>div{flex:1;min-width:0}h2{font-size:20px;margin:0}p{margin:2px 0 10px}audio{width:100%}</style>
<h1>Wood floor footsteps</h1><p>Each one is eight walking steps, then eight running. All are equally loud. Headphones help: some are deep.</p>""" + rows + "</html>"
with open(os.path.join(OUT, "wood_steps.html"), "w", encoding="utf-8", newline="\n") as f:
    f.write(page)
