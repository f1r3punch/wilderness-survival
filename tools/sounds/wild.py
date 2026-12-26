"""Torch, loom, healing, clothes and weather: cuts the ElevenLabs recordings (recordings/el_*.mp3) and makes a page to pick from.
     blender -b --factory-startup -P tools/sounds/wild.py -- wild_page    (cuts them all and writes samples/more.html)
     blender -b --factory-startup -P tools/sounds/wild.py -- wild_use     (puts the user's PICKED in the game; then import)
     blender -b --factory-startup -P tools/sounds/wild.py -- wild_music   (puts recordings/el_music_full.mp3 in the game as music_1)
It only cuts, evens out the loudness and takes the edge off the highs. Nothing is layered."""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import aud
import numpy as np
import breaks, more
from hits import GAME, HERE, OUT, RATE, add, as_wav, band

PICKED = {"cauldron": "A", "tanning_rack": "A", "fish_splash": "B", "backpack": "A", "rain": "A", "wind": "A", "music": "C", "torch": "B", "loom": "A", "step_snow": "A", "bandage": "A",
          "potion": "A", "pick_herb": "A", "torch_out": "A", "clothes": "B", "cloth_tear": "A", "heartbeat": "A", "bleed": "B"}  # what the user chose, such as {"rain": "A"}; nothing is in the game until it's here
CRISP, SOFT = 9000, 3000
RAW = ("As recorded", "Crisp and full.", CRISP)
SOFTER = ("Softer", "The same sound with the sharp highs turned down.", SOFT)
# key: heading, where it plays, a game sound to match the loudness of, how many times that loudness, then for each letter:
# (title, words, highest pitch kept), recording, where it is in the recording (None = it plays round and round; [] = find the steps)
KINDS = {
    "music": ("Music", "Now and then while you play, with long quiet gaps between, and on the main menu. These are 14 second tastes of a style. The one you pick is made into full pieces.", "", 1.0, {
        "A": (("Campfire guitar", "Slow fingerpicked guitar with a low cello behind.", 9000), "el_music_guitar", [(0, 13.2)]),
        "B": (("Quiet piano", "A few soft piano notes with a lot of space.", 9000), "el_music_piano", [(0, 13.2)]),
        "C": (("Homely clarinet", "A friendly low tune over ukulele and double bass.", 9000), "el_music_clarinet", [(0, 13.4)])}),
    "cauldron": ("Cauldron bubbling", "While a potion brews. It plays round and round.", "furnace", 1.1, {
        "A": (("Lazy bubbles", "Slow, round and thick.", 5000), "el_cauldron", None),
        "B": (("Pot over a fire", "Softer bubbles with a warm crackle.", 4000), "el_cauldron2", None)}),
    "tanning_rack": ("Tanning a hide", "While a hide turns to leather. It plays round and round.", "furnace", 1.1, {
        "A": (("Scraping the hide", "Slow scrapes and leather creaks.", 5000), "el_tanning", None),
        "B": (("Softer scraping", "The same with the highs turned down.", 2200), "el_tanning", None)}),
    "fish_splash": ("Jumping fish", "When a fish jumps in the pond or by the waterfall.", "plop", 1.0, {
        "A": (RAW, "el_fish_splash", [(.8, 2.2)]), "B": (SOFTER, "el_fish_splash", [(.8, 2.2)])}),
    "backpack": ("Putting on a backpack", "When you put a backpack on or take it off.", "pick_berries", 1.1, {
        "A": (RAW, "el_backpack", [(.6, 1.3), (2.3, 2.95)]), "B": (SOFTER, "el_backpack", [(.6, 1.3), (2.3, 2.95)])}),
    "rain": ("Rain", "While it rains. It plays round and round.", "forest", 1.6, {
        "A": (("Steady rain", "Soft and even, on leaves and grass.", 6000), "el_rain", None),
        "B": (("Pattering rain", "Closer, with drips on big leaves.", 4500), "el_rain2", None)}),
    "wind": ("Winter wind", "While it snows, and very faintly all winter. It plays round and round.", "forest", 1.3, {
        "A": (("Gusts in the pines", "Slow gusts that rise and fall.", 5000), "el_wind", None),
        "B": (("Hushed snowfall", "A steady, quiet breath of cold air.", 5000), "el_wind2", None)}),
    "torch": ("Torch burning", "Near a lit torch. It plays round and round.", "campfire", 1.0, {
        "A": (("Steady flame", "An even, warm burn.", 5000), "el_torch", None),
        "B": (("Fluttering flame", "Quieter, with bigger flutters now and then.", 5000), "el_torch2", None)}),
    "loom": ("Loom weaving", "While a loom is making linen. It plays round and round.", "furnace", 1.2, {
        "A": (("Busy loom", "Sliding threads and soft thumps.", 5000), "el_loom", None),
        "B": (("Slow clacks", "One wooden clack every two seconds.", 3200), "el_loom2", None)}),
    "step_snow": ("Footsteps in snow", "Walking when snow lies on the ground.", "step_dirt", 1.0, {
        "A": (RAW, "el_step_snow", []), "B": (SOFTER, "el_step_snow", [])}),
    "bandage": ("Putting on a bandage", "While it's wound round the arm.", "pick_berries", 1.2, {
        "A": (RAW, "el_bandage", [(2.95, 4.85)]), "B": (SOFTER, "el_bandage", [(2.95, 4.85)])}),
    "potion": ("Drinking a potion", "The cork, then three gulps.", "drink", 1.0, {
        "A": (RAW, "el_potion", [(.1, .55), (3.02, 3.36), (3.98, 4.28), (4.66, 5.0)]), "B": (("Softer", "The cork pops less.", 900), "el_potion", [(.1, .55), (3.02, 3.36), (3.98, 4.28), (4.66, 5.0)])}),
    "pick_herb": ("Picking a herb", "Each healing herb you gather.", "pick_berries", 1.0, {
        "A": (RAW, "el_pick_herb", [(.1, 1.5)]), "B": (SOFTER, "el_pick_herb", [(.1, 1.5)])}),
    "torch_out": ("Torch going out", "When a torch has burnt down.", "pick_berries", 1.0, {
        "A": (RAW, "el_torch_out", [(.35, 2.2)]), "B": (("Softer", "Lower and rounder.", 700), "el_torch_out", [(.35, 2.2)])}),
    "clothes": ("Putting on clothes", "Each piece you put on or take off.", "pick_berries", 1.0, {
        "A": (("Full rustle", "Thick cloth, close by.", 5000), "el_clothes2", [(0, 1.6)]), "B": (("Light rustle", "Thinner and quicker.", 4000), "el_clothes", [(.6, 1.9)])}),
    "cloth_tear": ("Clothes wearing out", "When a piece is torn to rags.", "pick_berries", 1.1, {
        "A": (("Quick rip", "One short tear.", 5000), "el_cloth_tear", [(.95, 1.7)]), "B": (("Softer rip", "The same with the sharpness taken off.", 2200), "el_cloth_tear", [(.95, 1.7)])}),
    "bleed": ("Starting to bleed", "When a bite makes you bleed.", "body_hit", 1.0, {
        "B": (("Hurt", "Hurt_woman_3 from the user's own sound pack.", 6000), "hurt_woman_3", [(0, .46)]),
        "A": (("Dull drop", "One low, soft drop.", 3000), "el_bleed", [(.75, 1.4)])}),
    "heartbeat": ("Heartbeat", "Beats while your health is very low.", "", 1.0, {
        "A": (("Deep heartbeat", "Lub-dub, low and muffled. A phone or tablet speaker may hardly play it.", 3000), "el_heartbeat", [(.25, 1.0)])}),
}
DIPS = {"el_cauldron2": (8.42, 8.68)}  # one pop much louder than the rest
TIMES = {"music": (1, 14), "step_snow": (10, .51), "heartbeat": (5, 1.0), "bleed": (3, 1.2), "pick_herb": (2, 1.7)}


def recording(name):
    path = os.path.join(HERE, "recordings", name)
    s = aud.Sound(path + (".mp3" if os.path.exists(path + ".mp3") else ".wav"))
    if int(s.specs[0]) != RATE:
        s = s.resample(RATE, 2)
    x = s.data().astype(float).mean(axis=1)
    if name in DIPS:
        a, b = (int(t * RATE) for t in DIPS[name])
        x[a:b] *= 1 - .88 * np.sin(np.linspace(0, np.pi, b - a)) ** .3
    return x


def strength(x):
    y, n = band(x, 100, 9000) ** 2, int(.2 * RATE)
    return np.sqrt(np.convolve(y, np.ones(n) / n, "valid").max()) if len(y) > n else np.sqrt(y.mean())


def tamed(x, most=.85):
    n = int(.004 * RATE)
    near = np.lib.stride_tricks.sliding_window_view(np.pad(abs(x), n), 2 * n + 1).max(axis=1)
    soft = np.hanning(2 * n + 1)
    return x * np.convolve(np.pad(np.minimum(1, most / np.maximum(near, 1e-9)), n, "edge"), soft / soft.sum(), "valid")


def joined(x, parts):
    n, out = int(.03 * RATE), None
    for a, b in parts:
        y = x[int(a * RATE):int(b * RATE)].copy()
        y[:n // 4] *= np.linspace(0, 1, n // 4)
        if out is not None:
            y[:n] *= np.linspace(0, 1, n)
            out[-n:] = out[-n:] * np.linspace(1, 0, n) + y[:n]
            y = y[n:]
        out = y if out is None else np.concatenate([out, y])
    m = min(int(.4 * RATE), len(out) // 3)
    out[-m:] *= np.linspace(1, 0, m) ** 2
    return out


def steps(x, count=6, longest=.55):
    """Each footstep: from where it begins to rise to where the next one does."""
    w = int(.01 * RATE)
    e = np.convolve(np.sqrt((x[:len(x) // w * w].reshape(-1, w) ** 2).mean(axis=1)), np.ones(9) / 9, "same")
    quiet = e < .22 * np.percentile(e, 97)
    edges = [i for i in range(1, len(e)) if quiet[i - 1] and not quiet[i]]
    edges = [i for k, i in enumerate(edges) if k == 0 or i - edges[k - 1] > 30]
    out = []
    for i in edges[:count + 1]:
        a = max(0, i - 2) * w
        y = x[a:a + int(longest * RATE)].copy()
        if len(y) == int(longest * RATE):
            out.append(joined(y, [(0, longest)]))
    return out[:count]


def cuts(key, letter):
    _, _, like, times, ways = KINDS[key]
    (_, _, top), name, where = ways[letter]
    x = recording(name)
    if where is None:
        n = int(.4 * RATE)
        t = np.linspace(0, np.pi / 2, n)
        x[:n] = x[:n] * np.sin(t) + x[-n:] * np.cos(t)
        x = x[:-n]
        y = band(np.tile(x, 3), 50, top)[len(x):2 * len(x)]
        return [tamed(y * more.loud(more.loop(like, 9)) * times / more.loud(y), .7)]
    made = [band(y, 35, top) for y in (steps(x) if where == [] else [joined(x, where)])]
    if like == "":
        return [y * .5 / abs(y).max() for y in made]
    want = times * np.mean([strength(breaks.in_game(f[:-4])) for f in sorted(os.listdir(GAME)) if f.endswith(".wav") and f[:-4].rstrip("0123456789").rstrip("_") == like])
    return [tamed(y * want / strength(y)) for y in made]


def page():
    more.PICKS, more.SETS = {}, {}
    for key, (heading, where, _, _, ways) in KINDS.items():
        if key in PICKED:
            continue
        more.SETS[key] = (heading, where, None, None)
        clips = []
        for letter in ways:
            made = cuts(key, letter)
            if ways[letter][2] is None:
                y = made[0]
                out = np.tile(y, 2)[len(y) - 4 * RATE:len(y) + 6 * RATE]  # across the join
            else:
                times, gap = TIMES.get(key, (2, max(len(x) for x in made) / RATE + .5))
                out = more.blank(.3 + (times - 1) * gap + max(len(x) for x in made) / RATE)
                for i in range(times):
                    add(out, made[i % len(made)], .1 + i * gap)
            clips.append((letter, ways[letter][0][0], ways[letter][0][1], out))
            print("MADE", key, letter, len(made), "%.2fs" % (len(made[0]) / RATE), "peak %.2f loud %.4f" % (abs(out).max(), more.loud(out)), "bands", more.shares(out))
        turn = min(1, .8 / max(abs(c[3]).max() for c in clips))
        with open(os.path.join(OUT, "more_%s.json" % key), "w") as f:
            json.dump([(a, b, c, more.small(out * turn, "wild_" + key)) for a, b, c, out in clips], f)
    more.page()


def use():
    only = sys.argv[sys.argv.index("--") + 2:]  # names after "wild_use" do just those
    for key, letter in PICKED.items():
        if only and key not in only:
            continue
        if key == "music":  # the full piece is made by "wild_music"
            continue
        made = cuts(key, letter)
        if KINDS[key][4][letter][2] is None:
            more.write_loop(key, made[0])
            continue
        for i, x in enumerate(made):
            with open(os.path.join(GAME, "%s_%d.wav" % (key, i + 1)), "wb") as f:
                f.write(as_wav(x))
        print("USED", key, letter, len(made))


def music():
    """The full piece, whole and in stereo: quiet ends cut off, gentle highs, an even background loudness."""
    s = aud.Sound(os.path.join(HERE, "recordings", "el_music_full.mp3")).resample(RATE, 1)
    x = s.data().astype(float)
    x = np.stack([band(c, 40, 7000) for c in x.T], axis=1)
    on = np.flatnonzero(abs(x).max(axis=1) > .004 * abs(x).max())
    x = x[max(0, on[0] - RATE // 20):on[-1] + RATE // 10]
    x[:RATE // 50] *= np.linspace(0, 1, RATE // 50)[:, None]
    x[-2 * RATE:] *= np.linspace(1, 0, 2 * RATE)[:, None]
    x *= min(.062 / np.sqrt((x ** 2).mean()), .85 / abs(x).max())
    aud.Sound.buffer(x.astype(np.float32).copy(order="C"), RATE).write(os.path.abspath(os.path.join(GAME, "music_1.ogg")), RATE, 2, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 160000)
    w = 5 * RATE
    print("MUSIC %.1fs peak %.2f" % (len(x) / RATE, abs(x).max()), "every 5s:", " ".join("%.3f" % np.sqrt((x[i:i + w] ** 2).mean()) for i in range(0, len(x), w)))


os.makedirs(OUT, exist_ok=True)
{"wild_page": page, "wild_use": use, "wild_music": music}[more.WHAT]()
