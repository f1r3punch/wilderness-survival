"""Cuts new recordings into the short sounds the game plays. Run it with Blender's Python, which can read mp3:
     blender -b --factory-startup -P tools/sounds/cut.py -- <folder with the recordings>
Each line of CUTS is: file to write, loudest point (dB), then the pieces to lay end to end: (recording, from, to, gap after)."""
import os, sys, wave
import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "sounds")
RATE = 44100

CUTS = [
    ("drink_1", -3.0, [("drink", 2.46, 3.06, 0.10), ("drink", 3.36, 3.98, 0.0)]),
    ("drink_2", -3.0, [("drink", 3.36, 3.98, 0.06), ("drink", 2.46, 3.06, 0.0)]),
]


def load(path):
    sound = aud.Sound(path)
    data = sound.data().mean(axis=1)
    rate = sound.specs[0]
    if rate != RATE:
        data = np.interp(np.arange(0, len(data), rate / RATE), np.arange(len(data)), data)
    return data


def main():
    folder = sys.argv[sys.argv.index("--") + 1]
    recordings = {}
    for name, loudest, pieces in CUTS:
        if not all(os.path.exists(os.path.join(folder, p[0] + ".mp3")) for p in pieces):
            continue
        out = []
        for source, start, end, gap in pieces:
            if source not in recordings:
                recordings[source] = load(os.path.join(folder, source + ".mp3"))
            bit = recordings[source][int(start * RATE):int(end * RATE)].copy()
            bit /= max(abs(bit).max(), 1e-6)
            fade_in, fade_out = int(0.006 * RATE), min(int(0.06 * RATE), len(bit) // 2)
            bit[:fade_in] *= np.linspace(0, 1, fade_in)
            bit[-fade_out:] *= np.linspace(1, 0, fade_out) ** 2
            out += [bit, np.zeros(int(gap * RATE))]
        sound = np.concatenate(out) * 10 ** (loudest / 20)
        with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((sound * 32767).astype("<i2").tobytes())
        print("WROTE", name, "%.2f s" % (len(sound) / RATE))


main()
