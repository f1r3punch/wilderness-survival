"""The painted surfaces of the world, as tiling pictures: textures/world/<name>_paint.png (colour, with how high each
spot stands in the alpha) and <name>_bump.png (which way it leans). Colours are around the middle of the range, as the
game multiplies its own colours by twice what is here, so seasons and snow still work on top.
Run:  blender -b --factory-startup -P tools/blender/make_textures.py [-- grass dirt rock bark wood]
then: godot --path . --headless --import"""
import bpy, os, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "textures", "world")
N = 1024
Y, X = np.mgrid[0:N, 0:N].astype(np.float32) / N


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def fog(seed, low, high, fall=1.6, sx=1.0, sy=1.0):
    """Cloudy noise that tiles, with detail from `low` to `high` waves across. sx, sy stretch it. About -1 to 1."""
    r = np.random.default_rng(seed)
    fx = np.fft.fftfreq(N, 1 / N)[None, :] / sx
    fy = np.fft.fftfreq(N, 1 / N)[:, None] / sy
    f = np.hypot(fx, fy)
    amp = np.where((f >= low) & (f <= high), np.maximum(f, 1e-6) ** -fall, 0)
    out = np.fft.ifft2(np.fft.fft2(r.normal(size=(N, N))) * amp).real
    return (out / (out.std() * 2.2)).astype(np.float32)


def bent(x, y, seed, much, low=2, high=8):
    return (x + fog(seed, low, high) * much) % 1.0, (y + fog(seed + 1, low, high) * much) % 1.0


def cells(seed, many, x=X, y=Y, jitter=0.9):
    """Pebbly cells on a jittered grid. Gives the distance to the nearest middle, the gap to the next, and a number for each."""
    r = np.random.default_rng(seed)
    at = r.uniform(0.5 - jitter / 2, 0.5 + jitter / 2, (many, many, 2)).astype(np.float32)
    luck = r.random((many, many)).astype(np.float32)
    gx, gy = x * many, y * many
    ix, iy = np.floor(gx).astype(int), np.floor(gy).astype(int)
    d1 = np.full(x.shape, 9., np.float32); d2 = d1.copy(); who = np.zeros(x.shape, np.float32)
    for j in (-1, 0, 1):
        for i in (-1, 0, 1):
            cx, cy = (ix + i) % many, (iy + j) % many
            p = at[cy, cx]
            d = np.hypot(ix + i + p[..., 0] - gx, iy + j + p[..., 1] - gy)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d)); who = np.where(near, luck[cy, cx], who); d1 = np.minimum(d, d1)
    return d1, d2 - d1, who


def bump(h, strong):
    """`strong` is how steep: heights 0..1 over a tile this many times as wide as it is deep."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * N * 0.5 * strong
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * N * 0.5 * strong
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def blur(a, r):
    fx = np.fft.fftfreq(N)[None, :]; fy = np.fft.fftfreq(N)[:, None]
    g = np.exp(-2 * (np.pi * r) ** 2 * (fx ** 2 + fy ** 2))
    if a.ndim == 3:
        return np.stack([np.fft.ifft2(np.fft.fft2(a[..., k]) * g).real for k in range(a.shape[-1])], -1)
    return np.fft.ifft2(np.fft.fft2(a) * g).real


def save(name, rgb, high, strong, mean=0.5):
    h = np.clip((high - high.min()) / (high.max() - high.min()), 0, 1).astype(np.float32)
    if mean:
        rgb = rgb * (mean / rgb.mean())
    for what, pixels in (("paint", np.dstack([np.clip(rgb, 0, 1), h])), ("bump", np.dstack([bump(h, strong), np.ones_like(h)]))):
        im = bpy.data.images.new(name + what, N, N, alpha=True, float_buffer=False)
        im.colorspace_settings.name = "Non-Color"
        im.alpha_mode = "CHANNEL_PACKED"
        im.pixels.foreach_set(pixels[::-1].astype(np.float32).ravel())
        im.filepath_raw = os.path.join(OUT, "%s_%s.png" % (name, what)); im.file_format = "PNG"; im.save()
    print("SAVED", name, rgb.mean(axis=(0, 1)).round(3))


def tint(base, *steps):
    """Paints steps of (colour, how much) one over the other."""
    out = np.broadcast_to(np.array(base, np.float32), (N, N, 3)).copy()
    for color, much in steps:
        out += (np.array(color, np.float32) - out) * np.clip(much, 0, 1)[..., None]
    return out


def grass():
    """A lawn seen from above: thousands of blades and clover leaves lying over each other."""
    r = np.random.default_rng(3)
    high = np.zeros((N, N), np.float32); rgb = np.tile(np.array([.30, .33, .26], np.float32), (N, N, 1))
    rgb *= (1 + 0.16 * fog(1, 3, 40))[..., None]
    clump = fog(5, 3, 14)
    for layer in range(9):
        many = 3600
        x0, y0 = r.random(many) * N, r.random(many) * N
        a = r.random(many) * np.pi * 2; bend = r.normal(0, .5, many)
        long = r.uniform(28, 74, many); wide = r.uniform(1.6, 3.4, many)
        base = .16 + layer * .075
        tone = np.clip(r.normal(.50 + layer * .012, .065, many), .3, .75)
        warm = r.normal(0, .018, many)
        t = np.linspace(0, 1, 60)[None, :]
        for off in np.linspace(-1, 1, 7):
            ang = a[:, None] + bend[:, None] * t
            px = x0[:, None] + np.cos(ang) * long[:, None] * t; py = y0[:, None] + np.sin(ang) * long[:, None] * t
            w = wide[:, None] * (1 - t ** 2.2) * off
            ix = np.round(px - np.sin(ang) * w).astype(int) % N; iy = np.round(py + np.cos(ang) * w).astype(int) % N
            top = base + .30 * np.sin(np.pi * np.minimum(t * .8 + .1, 1)) - .05 * abs(off) + 0.10 * clump[iy, ix]
            shade = tone[:, None] * (.72 + .42 * t) * (1 - .10 * abs(off) + .05 * off)
            order = np.argsort(top, axis=None)  # the highest is written last
            fy, fx, ft, fs = iy.ravel()[order], ix.ravel()[order], top.ravel()[order], shade.ravel()[order]
            fw = np.repeat(warm, t.size)[order]
            keep = ft > high[fy, fx]
            fy, fx, ft, fs, fw = fy[keep], fx[keep], ft[keep], fs[keep], fw[keep]
            high[fy, fx] = ft
            rgb[fy, fx] = np.stack([fs * (1 + fw * 2), fs, fs * (.92 - fw * 2)], -1)
    rgb *= (.74 + .42 * smooth(.2, .95, high))[..., None]
    save("grass", rgb, blur(high, .8), .05)


def dirt():
    """Trodden earth with small stones pressed into it, cracks and crumbs."""
    lumps = fog(11, 2, 22, 1.5); fine = fog(12, 20, 260, .9)
    high = .38 + .10 * lumps + .035 * fine
    rgb = tint((.52, .49, .46), ((.60, .56, .50), smooth(-.1, .9, lumps)), ((.40, .375, .36), smooth(.1, 1., fog(13, 3, 30, 1.2)) * .8))
    rgb *= (1 + .10 * fine)[..., None]
    x, y = bent(X, Y, 14, .012, 3, 20)
    d, gap, who = cells(15, 9, x, y)
    crack = (1 - smooth(.0, .045, gap)) * smooth(.1, .7, fog(17, 2, 6))
    high -= crack * .12; rgb *= (1 - .38 * crack)[..., None]
    x, y = bent(X, Y, 18, .011, 8, 60)
    for seed, many, big, some in ((20, 9, .30, .22), (21, 19, .34, .34), (22, 40, .36, .42)):
        d, gap, who = cells(seed, many, x, y, .75)
        size = big * (.55 + .45 * ((who * 7.31) % 1))
        here = (who < some)
        dome = np.sqrt(np.clip(1 - (d / size) ** 2, 0, 1)) * here
        rise = dome * (.95 / many ** .55)
        shadow = here * smooth(size * 1.5, size * .9, d) * (dome <= 0)
        rgb *= (1 - .30 * shadow)[..., None]
        kind = (who * 23.7) % 1
        stone = np.stack([.50 + .16 * kind, .49 + .15 * kind, .50 + .10 * kind + .05 * (1 - kind)], -1) * (.74 + .34 * dome + .05 * fine)[..., None]
        m = smooth(0, .25, dome)[..., None]
        rgb = rgb * (1 - m) + stone * m
        high = np.where(dome > 0, np.maximum(high, .34 + rise + .04 * lumps), high)
    save("dirt", rgb, blur(high, .8), .055)


def rock():
    """Storybook stone: big soft chips, a few long cracks, pits and pale lichen."""
    x, y = bent(X, Y, 31, .035, 2, 9)
    d, gap, who = cells(33, 4, x, y)
    chip = fog(34, 2, 9, 1.4); fine = fog(35, 24, 300, .8); grain = fog(36, 8, 60, 1.1)
    high = .5 + .16 * chip + .07 * grain + .02 * fine + .10 * (who - .5)
    crack = (1 - smooth(.004, .055, gap)) * smooth(.10, .75, fog(37, 2, 5))
    x2, y2 = bent(X, Y, 41, .02, 3, 16)
    _, gap2, _ = cells(42, 9, x2, y2)
    hair = (1 - smooth(.0, .035, gap2)) * smooth(.15, .7, fog(43, 2, 7))
    high -= .30 * crack + .11 * hair
    rgb = tint((.50, .50, .515), ((.60, .59, .58), smooth(-.2, 1, chip)), ((.41, .41, .44), smooth(.0, 1, -grain)), ((.56, .52, .47), smooth(.35, 1., fog(38, 2, 8)) * .55))
    rgb *= (1 + .07 * fine + .16 * (who - .5))[..., None]
    rgb *= (1 - .48 * crack - .20 * hair)[..., None]
    edge = smooth(.05, .075, gap) * (1 - smooth(.075, .16, gap)) * smooth(.10, .75, fog(37, 2, 5))
    rgb *= (1 + .16 * edge)[..., None]
    x3, y3 = bent(X, Y, 45, .012, 5, 40)
    d3, _, w3 = cells(46, 12, x3, y3)
    lichen = smooth(.42, .30, d3 + .10 * grain) * (w3 < .16)
    rgb = rgb * (1 - .6 * lichen[..., None]) + np.array([.66, .67, .56]) * .6 * lichen[..., None]
    d4, _, w4 = cells(47, 34)
    pit = smooth(.30, .12, d4) * (w4 < .20); high -= .05 * pit; rgb *= (1 - .22 * pit)[..., None]
    save("rock", rgb, blur(high, 1.), .11)


def bark():
    """Bark, with its ridges running up the picture."""
    wob = .035 * fog(51, 2, 7, 1.4, 1, .5)
    x = (X + wob) % 1.0
    strands = fog(55, 5, 60, 1.0, 1.0, .10); x = np.clip(np.round((X + wob) * N).astype(int) % N, 0, N - 1)
    strands = strands[np.arange(N)[:, None], x]
    ridge = smooth(-.55, .35, strands)
    fine = fog(56, 20, 300, .8, 1.0, .25)
    cross = smooth(.55, .85, fog(57, 6, 40, 1.0, .35, 1.0)) * ridge
    high = .25 + .55 * ridge + .10 * strands * ridge + .035 * fine - .30 * cross
    rgb = tint((.27, .255, .25), ((.55, .53, .505), ridge), ((.66, .635, .60), smooth(.15, .9, strands) * .7))
    rgb *= (1 + .10 * fine)[..., None]; rgb *= (1 - .45 * cross)[..., None]
    save("bark", rgb, blur(high, 1.), .10)


def wood():
    """Weathered boards: grain up the picture, with knots and splits."""
    grain = X * 26 + .55 * fog(61, 2, 6, 1.6, 1, .35)
    knots = np.zeros((N, N), np.float32); r = np.random.default_rng(62)
    for _ in range(7):
        kx, ky = r.random(2); dx = (X - kx + .5) % 1 - .5; dy = ((Y - ky + .5) % 1 - .5) * .42
        q = np.hypot(dx, dy); knots = np.maximum(knots, np.exp(-(q / .020) ** 2)); grain += 2.6 * np.exp(-(q / .05) ** 2)
    rings = .5 + .5 * np.sin(grain * np.pi * 2 + 1.2 * fog(63, 3, 40, 1.2, 1, .08))
    fine = fog(64, 20, 380, .7, 1, .045)
    split = smooth(.75, .95, fog(65, 10, 80, .8, 1, .05))
    high = .55 + .12 * rings + .10 * fine - .5 * split - .10 * knots
    rgb = tint((.53, .51, .485), ((.42, .39, .36), (1 - rings) * .75), ((.60, .585, .56), smooth(0, 1, fog(66, 2, 10, 1.4, 1, .3)) * .6))
    rgb *= (1 + .11 * fine)[..., None]; rgb *= (1 - .55 * split - .45 * knots)[..., None]
    save("wood", rgb, blur(high, .8), .045)


def rings():
    """The cut end of a log: rings round a middle that is a little off, with cracks running out of it. One picture is one log end."""
    x, y = X - .5 + .02 * fog(71, 2, 6), Y - .5 + .02 * fog(72, 2, 6)
    q = np.hypot(x - .03, y + .02) * 2; a = np.arctan2(y + .02, x - .03)
    wave = q * 11 + .5 * fog(73, 2, 9)
    ring = .5 + .5 * np.sin(wave * np.pi * 2)
    fine = fog(74, 20, 300, .8)
    r = np.random.default_rng(75); crack = np.zeros((N, N), np.float32)
    for _ in range(9):
        c = r.uniform(-np.pi, np.pi); far = r.uniform(.35, .95); start = r.uniform(0, .25)
        gap = np.abs((a - c + .05 * fog(76, 3, 12) + np.pi) % (2 * np.pi) - np.pi) * q
        crack = np.maximum(crack, (1 - smooth(.002, .014, gap)) * smooth(start, start + .08, q) * (1 - smooth(far - .2, far, q)))
    heart = 1 - smooth(.25, .6, q)
    rgb = tint((.60, .53, .43), ((.47, .37, .27), (1 - ring) * .65), ((.50, .37, .26), heart * .5))
    rgb *= (1 + .07 * fine)[..., None]; rgb *= (1 - .6 * crack)[..., None]
    save("rings", rgb, blur(.5 + .10 * ring + .06 * fine - .4 * crack, 1.), .05)


os.makedirs(OUT, exist_ok=True)
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["grass", "dirt", "rock", "bark", "wood", "rings"]
for w in want:
    globals()[w]()
