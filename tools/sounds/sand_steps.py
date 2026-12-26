"""Makes sand footsteps to choose from, and a page to hear them on. Nothing here touches the game's own sounds.
     blender -b --factory-startup -P tools/sounds/sand_steps.py
The first try, hiss made from scratch, hurt the user's ears. These are real footsteps already in the game, made softer:
the foot sinks in instead of knocking, and the sharp high pitches are gone."""
import base64, io, os, wave
import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..", "sounds")
OUT = os.path.join(HERE, "samples")
RATE = 44100
rng = np.random.default_rng(31)


def unit(x):
    return x / max(abs(x).max(), 1e-6)


def load(name):
    kept = os.path.join(HERE, "originals", name + ".wav")  # steps since replaced in the game
    sound = aud.Sound(os.path.abspath(kept if os.path.exists(kept) else os.path.join(GAME, name + ".wav")))
    data, rate = sound.data().mean(axis=1).astype(float), sound.specs[0]
    if rate != RATE:
        data = np.interp(np.arange(0, len(data), rate / RATE), np.arange(len(data)), data)
    return unit(data)


def band(x, low, high):
    n = len(x) + 4096
    f = np.fft.rfftfreq(n, 1 / RATE)
    keep = 1 / (1 + (f / high) ** 4) * (1 - 1 / (1 + (f / max(low, 1)) ** 4))
    return np.fft.irfft(np.fft.rfft(x, n) * keep, n)[:len(x)]


def pitched(x, by):
    return np.interp(np.arange(0, len(x) - 1, by), np.arange(len(x)), x)


def add(into, what, at, loud=1.0):
    i = int(at * RATE)
    m = min(len(what), len(into) - i)
    if m > 0:
        into[i:i + m] += what[:m] * loud


def soften(x, most):
    """Presses down sudden clicks, so what is left is an even, soft crush."""
    w = int(0.006 * RATE)
    loud = np.sqrt(np.convolve(x ** 2, np.hanning(w) / np.hanning(w).sum(), "same")) + 1e-5
    return unit(x * np.minimum(1, most * loud.max() / loud))


def step(i, kind, by, low, top, sink, push, rise, most):
    """`push` is how loud the toes are as they leave; `rise` is how gently the foot lands, in seconds."""
    out = np.zeros(int(0.45 * RATE))
    real = soften(band(pitched(load("step_%s_%d" % (kind, i % 6 + 1)), by * rng.uniform(0.96, 1.04)), low, top), most)
    n = int(rise * RATE)
    real[:n] *= np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    add(out, real, 0)
    other = soften(band(pitched(load("step_%s_%d" % (kind, (i + 3) % 6 + 1)), by * 1.1), low * 1.3, top), most)
    other = other[:int(0.16 * RATE)] * np.hanning(int(0.16 * RATE))[:len(other[:int(0.16 * RATE)])]
    add(out, unit(other), 0.10, push)
    t = np.arange(int(0.12 * RATE)) / RATE
    add(out, np.sin(2 * np.pi * 95 * t) * np.sin(np.pi * t / 0.12) ** 2, 0, sink)
    out = band(out, 60, top)
    fade = int(0.15 * RATE)
    out[-fade:] *= np.linspace(1, 0, fade) ** 2
    return unit(out)


KINDS = {
    "A": ("Soft beach sand", "A gentle crush as the foot sinks in. The balanced one.",
          dict(kind="grass", by=.85, low=150, top=2200, sink=.30, push=.40, rise=.020, most=.5)),
    "B": ("Wet sand", "Dull, heavy and very quiet up high. The softest on the ears.",
          dict(kind="grass", by=.68, low=110, top=1200, sink=.55, push=.28, rise=.028, most=.45)),
    "C": ("Packed sand", "A bit firmer, with a light grain to it.",
          dict(kind="dirt", by=.80, low=170, top=2600, sink=.35, push=.45, rise=.012, most=.45)),
}


def as_wav(x):
    f = io.BytesIO()
    with wave.open(f, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    return f.getvalue()


def power(x):
    w = int(0.05 * RATE)
    return np.sqrt(np.convolve(x ** 2, np.ones(w) / w, "valid").max())


def walk(steps):
    """Eight steps walking and eight running, all kinds equally loud, and quieter than the last page."""
    out = np.zeros(int(5.6 * RATE))
    for i in range(8):
        for s, at, loud in [(steps[i % len(steps)], 0.05 + i * 0.302, 0.07), (steps[(i * 5 + 2) % len(steps)], 3.0 + i * 0.231, 0.09)]:
            add(out, s * loud / power(s), at)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    cards = [("&ndash;", "On the shore now", "The grass footsteps, standing in for sand.", [load("step_grass_%d" % i) for i in range(1, 7)]),
             ("&ndash;", "What the shore used to play", "The dirt footsteps you said sounded hard.", [load("step_dirt_%d" % i) for i in range(1, 7)])]
    for letter, (title, words, how) in KINDS.items():
        steps = [step(i, **how) for i in range(6)]
        for i, s in enumerate(steps):
            with open(os.path.join(OUT, "%s_step_sand_%d.wav" % (letter, i + 1)), "wb") as f:
                f.write(as_wav(s * 0.7))
        cards.append((letter, title, words, steps))
    rows = ""
    for letter, title, words, steps in cards:
        sound = walk(steps)
        p, hz = np.abs(np.fft.rfft(sound)) ** 2, np.fft.rfftfreq(len(sound), 1 / RATE)
        bands = [round(100 * p[(hz >= a) & (hz < b)].sum() / p.sum(), 1) for a, b in [(0, 150), (150, 400), (400, 1000), (1000, 2500), (2500, 6000), (6000, 22050)]]
        peaky = np.mean([1 / power(unit(s)) for s in steps])
        print("MADE", title, "peak %.2f" % abs(sound).max(), "bands", [float(b) for b in bands], "clickiness %.1f" % peaky)
        rows += '<section><b>%s</b><div><h2>%s</h2><p>%s</p><audio controls src="data:audio/wav;base64,%s"></audio></div></section>' % (
            letter, title, words, base64.b64encode(as_wav(sound)).decode())
    page = """<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Sand footsteps</title><style>
body{background:#2b1b12;color:#fbefd5;font:18px/1.5 system-ui,sans-serif;max-width:640px;margin:0 auto;padding:32px 20px}
h1{font-size:28px;margin:0}section{display:flex;gap:18px;background:#4a2e20;border:3px solid #a8734a;border-radius:14px;padding:16px 18px;margin:16px 0}
section>b{font-size:34px;min-width:34px;color:#ffd05a}section>div{flex:1;min-width:0}h2{font-size:20px;margin:0}p{margin:2px 0 10px}audio{width:100%}</style>
<h1>Sand footsteps, second try</h1><p>Each one is eight walking steps, then eight running. All are about equally loud, and quieter than last time.</p>""" + rows + "</html>"
    with open(os.path.join(OUT, "sand_steps.html"), "w", encoding="utf-8", newline="\n") as f:
        f.write(page)


if __name__ == "__main__":
    main()
