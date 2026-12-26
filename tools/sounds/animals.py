"""Cuts the ElevenLabs animal recordings into sounds to choose from, and a page to hear them on. Nothing here touches the game's own sounds.
     blender -b --factory-startup -P tools/sounds/animals.py
The recordings are in tools/sounds/recordings."""
import base64, os, sys
import aud
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import breaks
from hits import HERE, RATE, GAME, OUT, add, as_wav, band, pitched, power, unit


def cut(name, start, end, fade_in, fade_out, low=60, top=9000, by=1.0):
    data = aud.Sound(os.path.join(HERE, "recordings", name + ".mp3")).data().mean(axis=1).astype(float)
    x = band(data, low, top)[int(start * RATE):int(end * RATE)]
    a, b = int(fade_in * RATE), int(fade_out * RATE)
    x[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return unit(pitched(x, by))


def caws(first, last, **how):
    return cut("crow", [.10, 1.0, 1.88, 2.70][first], [.98, 1.86, 2.68, 3.60][last], .02, .25, **how)


# (sound, what it borrows, how loud the game plays it, loudness to aim for or None to match the old one)
SETS = [
    ("Wolf howl, when a pack spots you", ("wolf_howl", ["growl_1", "growl_2"], 3, None), {
        "A": ("The whole howl", "Long and lonely, about five seconds.", lambda: [cut("wolf_howl", .95, 6.2, .06, 1.0)]),
        "B": ("Short, far-off howl", "About three seconds and softer, as if further away. The less scary one.", lambda: [cut("wolf_howl", .95, 4.0, .10, 1.3, top=1100)])}),
    ("Wolf growl, when you hit one", ("wolf_growl", ["growl_1", "growl_2"], 1, None), {
        "A": ("Full growl", "Swells up, then settles.", lambda: [cut("wolf_growl", .22, 2.3, .04, .6, low=110), cut("wolf_growl", .22, 2.3, .04, .6, low=110, by=1.08)]),
        "B": ("Short grumble", "Quick and lower. The less scary one.", lambda: [cut("wolf_growl", .22, 1.35, .05, .4, low=100, top=900, by=.93), cut("wolf_growl", .95, 2.1, .08, .5, low=100, top=900)])}),
    ("Crow, when it comes for your vegetables", ("crow", ["bird_1", "bird_2", "bird_3"], -2, .13), {
        "A": ("Two caws", "Clear, so you notice it in time.", lambda: [caws(0, 1, low=300, top=6000), caws(2, 3, low=300, top=6000)]),
        "B": ("Three softer caws", "The sharp edge taken off.", lambda: [caws(0, 2, low=300, top=2200), caws(1, 3, low=300, top=2200)])}),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    rows = ""
    for heading, (name, now, db, aim), kinds in SETS:
        rows += "<h2 class=part>%s</h2>" % heading
        old = [breaks.in_game(n) for n in now]
        want = aim or np.mean([power(band(x, 150, 9000)) for x in old])
        cards = [("&ndash;", "In the game now", "Borrowed from the bear." if "wolf" in name else "Borrowed from the songbirds.", old[:2])]
        for letter, (title, words, make) in kinds.items():
            made = [x * min(want / power(band(x, 150, 9000)), .9) for x in make()]
            for i, x in enumerate(made):
                with open(os.path.join(OUT, "%s_%s_%d.wav" % (letter, name, i + 1)), "wb") as f:
                    f.write(as_wav(x))
            cards.append((letter, title, words, made))
        for letter, title, words, made in cards:
            out = np.zeros(int((.3 + sum(len(x) / RATE + .8 for x in made)) * RATE))
            at = .1
            for x in made:
                add(out, x, at, 10 ** (db / 20))
                at += len(x) / RATE + .8
            print("MADE", name, title, "want %.2f" % want, ["%.2fs loud %.2f peak %.2f" % (len(x) / RATE, power(x), abs(x).max()) for x in made], "page peak %.2f" % abs(out).max())
            rows += '<section><b>%s</b><div><h3>%s</h3><p>%s</p><audio controls src="data:audio/wav;base64,%s"></audio></div></section>' % (
                letter, title, words, base64.b64encode(as_wav(out)).decode())
    page = """<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Wolves and crows</title><style>
body{background:#2b1b12;color:#fbefd5;font:18px/1.5 system-ui,sans-serif;max-width:640px;margin:0 auto;padding:32px 20px}
h1{font-size:28px;margin:0}.part{font-size:24px;margin:36px 0 0;color:#ffd05a}section{display:flex;gap:18px;background:#4a2e20;border:3px solid #a8734a;border-radius:14px;padding:16px 18px;margin:16px 0}
section>b{font-size:34px;min-width:34px;color:#ffd05a}section>div{flex:1;min-width:0}h3{font-size:20px;margin:0}p{margin:2px 0 10px}audio{width:100%}</style>
<h1>Wolves and crows</h1><p>As loud as they would be right beside you, so start with the volume low. In the game they are usually further off and quieter.</p>""" + rows + "</html>"
    with open(os.path.join(OUT, "animals.html"), "w", encoding="utf-8", newline="\n") as f:
        f.write(page)


if __name__ == "__main__":
    main()
