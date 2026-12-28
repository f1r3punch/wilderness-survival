"""Cuts the user's own recordings of moving equipment and a backpack zip into short sounds for the game.
     blender -b --factory-startup -P tools/sounds/foley.py -- [voices | skates] <folder with the recordings>       (then import)
Each cut is one real moment of a recording: the background hiss is taken down, the sharpest highs are softened and the
loudness is evened out. Nothing is layered; the game does the mixing, from how she moves."""
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import aud
import numpy as np
from hits import GAME, RATE, as_wav, band
from breaks import in_game

FROM = sys.argv[-1]


def load(name):
    s = aud.Sound(os.path.join(FROM, name if "." in name else name + ".wav"))
    if int(s.specs[0]) != RATE:
        s = s.resample(RATE, 2)
    return s.data().astype(float).mean(axis=1)


def hush(x, amount=.12):
    """Takes down what is there all the time, pitch by pitch, and leaves what stands out from it."""
    n, hop = 1024, 256
    w = np.hanning(n)
    x = np.concatenate([np.zeros(n), x, np.zeros(n * 2)])
    f = np.array([np.fft.rfft(x[i:i + n] * w) for i in range(0, len(x) - n, hop)])
    loud = abs(f)
    floor = np.percentile(loud[4:-8], 20, axis=0) * 1.6
    keep = np.clip((loud - floor) / np.maximum(loud, 1e-9), amount, 1)
    keep = (keep + np.roll(keep, 1, 0) + np.roll(keep, -1, 0)) / 3
    out, over = np.zeros(len(x)), np.zeros(len(x))
    for k, row in enumerate(f * keep):
        out[k * hop:k * hop + n] += np.fft.irfft(row, n) * w
        over[k * hop:k * hop + n] += w * w
    return (out / np.maximum(over, 1e-3))[n:-2 * n]


def heard(x):
    """How loud the ear finds its loudest twentieth of a second: it is keenest from 2,000 to 5,000."""
    n = len(x) + RATE // 10
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1)
    a = 12194 ** 2 * f ** 4 / ((f ** 2 + 20.6 ** 2) * np.sqrt((f ** 2 + 107.7 ** 2) * (f ** 2 + 737.9 ** 2)) * (f ** 2 + 12194 ** 2)) * 1.26
    y = np.fft.irfft(np.fft.rfft(x, n) * a, n) ** 2
    m = RATE // 20
    return np.sqrt(np.convolve(y, np.ones(m) / m, "valid").max())


def cut(x, a, b, rise=.006, fall=.4):
    y = x[int(a * RATE):int(b * RATE)].copy()
    m, n = int(rise * RATE), int(len(y) * fall)
    y[:m] *= np.linspace(0, 1, m)
    y[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    return y


def bursts(x, least, gap, longest, shortest=.05):
    """Where separate little sounds begin and end: [start, end] in seconds."""
    w = int(.005 * RATE)
    e = np.sqrt((x[:len(x) // w * w].reshape(-1, w) ** 2).mean(axis=1))
    on = e > least * np.percentile(e, 99)
    out, i = [], 0
    while i < len(on):
        if on[i]:
            j = last = i
            while j < len(on) and j - last < gap / .005 and (j - i) * .005 < longest:
                last = j if on[j] else last
                j += 1
            if (last - i) * .005 >= shortest:
                out.append([max(i * .005 - .008, 0), min(last * .005 + .09, len(x) / RATE), e[i:last + 1].max()])
            i = j
        i += 1
    return out


def put(name, cuts, loud, top, low=90):
    step = np.mean([heard(in_game("step_dirt_%d" % i)) for i in (1, 2, 3)])
    for i, y in enumerate(cuts):
        y = band(np.concatenate([y, np.zeros(400)]), low, top)
        y *= step * loud / heard(y)
        y = np.tanh(y) if abs(y).max() > .9 else y
        with open(os.path.join(GAME, "%s_%d.wav" % (name, i + 1)), "wb") as f:
            f.write(as_wav(y))
        print("MADE %s_%d  %.2f s  peak %.2f" % (name, i + 1, len(y) / RATE, abs(y).max()))


def spread(found, count):
    """The clearest ones, evenly taken from the whole recording."""
    found = sorted(found, key=lambda b: -b[2])[:int(count * 1.5)]
    found = sorted(found)
    return [found[int(i)] for i in np.linspace(0, len(found) - 1, min(count, len(found)))]


def voices():
    """The alligators, her empty belly and dry mouth, and swimming. Only the edges are faded: these are kept as recorded."""
    one, two = load("Alligator_1.mp3"), load("Alligator_2.mp3")
    put("gator_hiss", [cut(one, .30, 1.95, .12, .2)], 1.9, 9000, 60)
    put("gator_growl", [cut(two, a, b, .10, .2) for a, b in ((.70, 3.25), (4.25, 6.95), (7.25, 9.78))], 1.9, 9000, 45)
    put("gator_snap", [cut(one, 4.05, 5.0, .05, .15)], 2.6, 9000, 45)
    put("belly", [cut(load("Stomach_growl_1"), 0, .99, .02, .15)], 1.3, 6000, 50)
    put("dry_mouth", [cut(load("Thrist_1"), 0, .56, .01, .15)], 1.3, 9000, 80)
    strokes = load("Swimming_1.mp3")
    water = load("Swimming_1.wav")
    put("swim", [cut(strokes, a, b, .05, .3) for a, b in ((.14, .84), (1.26, 2.02), (2.54, 3.20))]
        + [cut(water, a, b, .06, .4) for a, b in ((3.42, 4.25), (5.38, 6.10), (6.32, 7.15), (10.10, 10.85))], 1.0, 7500, 80)
    put("tread", [cut(water, a, b, .15, .45) for a, b in ((.95, 1.85), (2.35, 3.15), (11.0, 11.9), (12.0, 12.9))], .6, 6000, 80)
    put("swim_in", [cut(water, 8.66, 9.45, .004, .6), cut(water, 14.78, 15.5, .004, .6)], 1.5, 7500, 60)


def skates():
    """Ice skates: single pushes, a hard stop, coming down from a jump, and the hiss of a long glide that goes round."""
    one, two = load("IceSkate_1"), load("IceSkate_2")
    put("ice_push", [cut(one, a, b, .05, .45) for a, b in ((.12, .95), (1.55, 2.12), (3.10, 4.05), (4.68, 5.45))], .8, 11000, 120)
    put("ice_stop", [cut(one, 5.93, 6.64, .02, .35), cut(one, 2.05, 2.85, .03, .45)], 1.7, 12000, 100)
    put("ice_land", [cut(two, 1.86, 2.20, .008, .6), cut(two, 2.38, 2.72, .008, .6)], 1.2, 9000, 80)
    y = band(two[int(2.8 * RATE):int(7.2 * RATE)], 150, 9000)
    m = int(.6 * RATE)
    t = np.linspace(0, np.pi / 2, m)
    y[:m] = y[:m] * np.sin(t) + y[-m:] * np.cos(t)
    y = y[:-m]
    y *= .16 / np.sqrt((y ** 2).mean())
    aud.Sound.buffer(np.clip(y, -.95, .95).astype(np.float32).reshape(-1, 1), RATE).write(os.path.abspath(os.path.join(GAME, "ice_glide.ogg")), RATE, 1, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 128000)
    print("MADE ice_glide  %.2f s" % (len(y) / RATE))


if __name__ == "__main__":
    if "skates" in sys.argv:
        skates()
        sys.exit()
    if "voices" in sys.argv:
        voices()
        sys.exit()
    # Cloth, straps and a soft thump: the pack coming down after each step. The thumps are where these were seen.
    x = hush(load("Equipment_foley_3"))
    put("gear_pack", [cut(x, t - .10, t + .36, .03, .5) for t in (4.95, 5.50, 6.10, 6.72, 7.29, 7.86, 9.61, 10.20, 10.82, 11.54, 12.16)], 1.0, 5500)
    put("gear_draw", [cut(x, a, b, .01) for a, b in ((20.36, 20.84), (19.15, 19.66), (16.12, 16.66))], 1.0, 6000)
    # Single clinks of a buckle or a ring: a tool at her hip knocking against her.
    x = hush(load("Equipment_foley_2"), .05)
    put("gear_hip", [cut(x, a, b) for a, b, _ in spread(bursts(x, .12, .07, .24, .015), 9)], .8, 5200, 200)
    # A short soft jingle: the straps that hold the spear and the bow.
    x = hush(load("Equipment_foley_1"), .05)
    put("gear_back", [cut(x, a, b, .008, .55) for a, b, _ in spread(bursts(x, .30, .06, .38, .12), 10)], .8, 4800, 200)
    x = hush(load("Backpack_zipper_1"), .08)
    put("zip_open", [cut(x, 11.09, 11.82, .01, .12), cut(x, 2.46, 2.84, .01, .15)], 1.5, 7000, 150)
    put("zip_close", [cut(x, 9.44, 9.84, .01, .15), cut(x, 8.84, 9.13, .01, .2)], 1.5, 7000, 150)
