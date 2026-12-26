"""Makes sand footsteps to choose from, and a page to hear them on. Nothing here touches the game's own sounds.
     "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" -b --factory-startup -P tools/sounds/sand_steps.py
Sand is grainy and soft: a hiss of tiny grains under a muffled press, never a hard knock like boards or stone."""
import base64, io, os, wave
import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "samples")
RATE = 44100
rng = np.random.default_rng(11)


def band(x, low, high):
    """Keeps only the pitches between low and high, with soft edges."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / RATE)
    keep = 1 / (1 + (f / high) ** 4) * (1 - 1 / (1 + (f / max(low, 1)) ** 4))
    return np.fft.irfft(np.fft.rfft(x, n) * keep, n)


def unit(x):
    return x / max(abs(x).max(), 1e-6)


def add(into, what, at, loud=1.0):
    i = int(at * RATE)
    m = min(len(what), len(into) - i)
    if m > 0:
        into[i:i + m] += what[:m] * loud


def grains(seconds, low, high, count, size):
    """Many tiny clicks of sand, scattered in time."""
    n = int(seconds * RATE)
    out = np.zeros(n)
    for _ in range(count):
        at = int(rng.uniform(0, n - size * 4))
        t = np.arange(size * 4) / RATE
        out[at:at + size * 4] += rng.uniform(0.3, 1) * rng.standard_normal(size * 4) * np.exp(-t * rng.uniform(400, 900))
    return band(out, low, high)


def press(seconds, pitch, dull):
    """The soft push of a foot sinking into the sand."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    body = np.sin(2 * np.pi * pitch * t) * np.exp(-t * 30)
    hiss = band(rng.standard_normal(n) * np.hanning(n * 2)[n:], 60, dull)
    return body + hiss * 0.8


def step(spec):
    out = np.zeros(int(0.45 * RATE))
    add(out, unit(press(spec["press_len"], spec["pitch"], spec["dull"])), 0.0, 0.8)
    add(out, unit(grains(0.22, spec["low"], spec["high"], spec["count"], spec["size"])), 0.01, spec["grain_loud"])
    if spec["toe"]:
        add(out, unit(grains(0.12, spec["low"], spec["high"], spec["count"] // 3, spec["size"])), 0.14, spec["toe"])
    fade = int(0.10 * RATE)
    out[-fade:] *= np.linspace(1, 0, fade) ** 2
    return unit(out)


# Three ways sand can sound. Each is pitched well above the iPad speakers' floor.
KINDS = {
    "A": ("Soft dry sand", "Fine and quiet, a gentle hush under a soft press. The gentlest one.",
          dict(press_len=0.10, pitch=140, dull=1800, low=900, high=5000, count=70, size=10, grain_loud=0.55, toe=0.25)),
    "B": ("Damp sand by the water", "Heavier and a little wet, the sand packs down under the foot.",
          dict(press_len=0.14, pitch=110, dull=1100, low=500, high=3000, count=45, size=16, grain_loud=0.40, toe=0.18)),
    "C": ("Crunchy sand", "Coarse grains crunching, clearly sand but a little brighter.",
          dict(press_len=0.08, pitch=170, dull=2600, low=1400, high=7500, count=110, size=7, grain_loud=0.70, toe=0.35)),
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
cards = []
for letter, (title, words, spec) in KINDS.items():
    steps = [step(spec) for i in range(6)]
    for i, s in enumerate(steps):
        with open(os.path.join(OUT, "%s_step_sand_%d.wav" % (letter, i + 1)), "wb") as f:
            f.write(as_wav(level(s)))
    cards.append((letter, title, words, walk(steps)))

rows = ""
for letter, title, words, sound in cards:
    f = np.abs(np.fft.rfft(sound)) ** 2
    hz = np.fft.rfftfreq(len(sound), 1 / RATE)
    print("MADE", letter, title, "peak %.2f" % abs(sound).max(), "centre %d Hz" % ((f * hz).sum() / f.sum()))
    rows += '<section><b>%s</b><div><h2>%s</h2><p>%s</p><audio controls preload="auto" src="data:audio/wav;base64,%s"></audio></div></section>' % (
        letter, title, words, base64.b64encode(as_wav(sound)).decode())
page = """<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Sand footsteps</title><style>
body{background:#2b1b12;color:#fbefd5;font:18px/1.5 system-ui,sans-serif;max-width:640px;margin:0 auto;padding:32px 20px}
h1{font-size:28px;margin:0}section{display:flex;gap:18px;background:#4a2e20;border:3px solid #a8734a;border-radius:14px;padding:16px 18px;margin:16px 0}
section>b{font-size:34px;min-width:34px;color:#ffd05a}section>div{flex:1;min-width:0}h2{font-size:20px;margin:0}p{margin:2px 0 10px}audio{width:100%}</style>
<h1>Sand footsteps</h1><p>Each one is eight walking steps, then eight running. All are equally loud. Headphones help.</p>""" + rows + "</html>"
with open(os.path.join(OUT, "sand_steps.html"), "w", encoding="utf-8", newline="\n") as f:
    f.write(page)
