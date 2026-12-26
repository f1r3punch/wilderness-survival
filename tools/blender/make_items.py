"""Plants, medicine, cotton, linen and the loom, as models/<name>.glb.
Run:  blender -b --factory-startup -P tools/blender/make_items.py [-- potion loom]
then: godot --path . --headless --import"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_tools import *

LINEN = (0.93, 0.88, 0.76); GREEN = (0.30, 0.52, 0.20); STEM = (0.36, 0.56, 0.24)


def way(yaw, pitch):
    """Turns something lying along +z so it points `yaw` round and `pitch` up."""
    return rx(pitch) @ ry(-yaw)


def leaf(at, yaw, pitch, long, wide, thick=0.006, droop=0.0):
    """A pointed leaf growing out from `at`."""
    c, s = np.cos(yaw), np.sin(yaw); at = V(*at)
    def f(P):
        p = P - at
        out = p[:, 0] * s + p[:, 2] * c; across = p[:, 0] * c - p[:, 2] * s
        t = np.clip(out / (long * np.cos(pitch)), 0, 1)
        y = p[:, 1] - out * np.tan(pitch) + droop * t * t * long
        w = wide * np.sqrt(np.maximum(np.sin(np.pi * t ** 0.75), 0))
        ribs = np.abs(across) * 0.18
        return np.maximum(np.maximum(np.abs(across) - w, np.abs(y - ribs) - thick), np.maximum(-out, out - long * np.cos(pitch))) * 0.7
    return f


def greens(base, seed=0):
    def paint(P, N):
        c = mix(np.array(base) * 0.72, np.array(base) * 1.22, 0.5 + 0.5 * noise(P, 0.05, seed))
        return mix(c, np.array(base) * V(1.35, 1.25, 1.0), step(0.3, 1.0, N[:, 1]) * 0.45)
    return paint


HERB_FLOWERS = [((0.02, 0.56, 0.0), 0.3), ((-0.15, 0.44, 0.07), 2.4), ((0.16, 0.47, 0.09), 1.1), ((0.09, 0.40, -0.15), 4.0), ((-0.09, 0.50, -0.12), 5.2)]


def flower(at, size=1.0, n=11):
    """A purple coneflower: a prickly orange middle and drooping petals. Real healers use it."""
    petals = []
    for i in range(n):
        a = i * 2 * np.pi / n
        petals.append(leaf((at[0] + np.sin(a) * 0.018 * size, at[1] + 0.004, at[2] + np.cos(a) * 0.018 * size), a, -0.30, 0.088 * size, 0.0185 * size, 0.0045, 0.35))
    cone = ball((at[0], at[1] + 0.012 * size, at[2]), (0.030 * size, 0.028 * size, 0.030 * size))
    return union(*petals), lambda P: cone(P) + noise(P, 0.009, 3) * 0.0025


def petal_paint(P, N):
    c = mix((0.80, 0.26, 0.58), (0.97, 0.55, 0.80), 0.5 + 0.5 * noise(P, 0.03, 5))
    return mix(c, (1.0, 0.74, 0.90), step(0.4, 1.0, N[:, 1]) * 0.35)


def cone_paint(P, N):
    return mix((0.70, 0.27, 0.07), (1.0, 0.62, 0.16), 0.5 + 0.5 * noise(P, 0.008, 6))


def herb_plant():
    stems, petals, cones, leaves = [], [], [], []
    for at, yaw in HERB_FLOWERS:
        stems.append(path(curve([(at[0] * 0.25, 0.0, at[2] * 0.25), (at[0] * 0.6, at[1] * 0.5, at[2] * 0.6), at], 5), 0.0085))
        p, c = flower(at, 1.15); petals.append(p); cones.append(c)
        for k in range(2):
            y = at[1] * (0.34 + 0.25 * k)
            leaves.append(leaf((at[0] * (0.35 + 0.2 * k), y, at[2] * (0.35 + 0.2 * k)), yaw + k * 2.6, 0.5, 0.15, 0.030, 0.006, 0.5))
    for i in range(9):
        a = i * 0.698
        leaves.append(leaf((0, 0.015, 0), a, 0.55 + 0.25 * (i % 2), 0.27 - 0.05 * (i % 2), 0.048, 0.0065, 0.55))
    lo, hi = (-0.32, -0.01, -0.32), (0.32, 0.64, 0.32)
    return [piece(union(*stems, *leaves), lo, hi, 1700, greens(GREEN, 3), 0.85, voxel=0.0058, sharp=0.9, shade=0.04),
            piece(union(*petals), (-0.30, 0.28, -0.30), hi, 1500, petal_paint, 0.75, voxel=0.0052, sharp=0.9, shade=0.02),
            piece(union(*cones), (-0.25, 0.36, -0.25), hi, 420, cone_paint, 0.8, voxel=0.005, sharp=None, shade=0.015)]


def herb():
    """A picked bunch, tied with string. Stems at the bottom."""
    heads = [(-0.055, 0.20, 0.02), (0.05, 0.225, 0.0), (0.0, 0.17, 0.06)]
    stems = [path(curve([(-h[0] * 0.6, -0.17, -h[2] * 0.4), (0, -0.02, 0), h], 5), 0.0062) for h in heads]
    leaves = [leaf((0, -0.01 + 0.03 * (i % 3), 0), i * 1.05, 0.75, 0.17, 0.033, 0.0055, 0.45) for i in range(6)]
    made = [flower(h, 0.98, 10) for h in heads]
    return [piece(union(*stems, *leaves), (-0.19, -0.20, -0.19), (0.19, 0.24, 0.19), 1100, greens(GREEN, 4), 0.85, voxel=0.0045, sharp=0.9),
            piece(union(*[m[0] for m in made]), (-0.17, 0.08, -0.12), (0.17, 0.26, 0.18), 1000, petal_paint, 0.75, voxel=0.0042, sharp=0.9),
            piece(union(*[m[1] for m in made]), (-0.12, 0.12, -0.05), (0.12, 0.28, 0.11), 260, cone_paint, 0.8, voxel=0.004, sharp=None),
            lashing(-0.045, -0.018, 0.017, 0.005, tris=450)]


def potion():
    """A round flask of something red and shiny, held at its belly with the neck up."""
    belly = ball((0, -0.012, 0), (0.066, 0.064, 0.066))
    glass = blend(0.022, belly, limb((0, 0.03, 0), (0, 0.092, 0), 0.026, 0.0205))
    lip = ring((0, 0.094, 0), 1, 0.021, 0.0065)
    def red(P, N):
        c = mix((0.62, 0.02, 0.07), (0.98, 0.16, 0.16), step(-0.07, 0.035, P[:, 1]))
        c = mix(c, (1.0, 0.45, 0.35), step(0.35, 0.9, noise(P, 0.02, 8)) * 0.35)
        c = mix(c, (0.80, 0.93, 0.90), step(0.030, 0.036, P[:, 1]))  # clear glass above the drink
        shine = np.exp(-(((P[:, 0] + 0.030) / 0.012) ** 2 + ((P[:, 1] - 0.014) / 0.020) ** 2)) * (P[:, 2] > 0) + np.exp(-(((P[:, 0] - 0.030) / 0.012) ** 2 + ((P[:, 1] - 0.014) / 0.020) ** 2)) * (P[:, 2] < 0)
        return mix(c, (1.0, 0.95, 0.92), shine * 0.95)
    cork = limb((0, 0.095, 0), (0, 0.122, 0), 0.017, 0.0195)
    return [piece(blend(0.004, glass, lip), (-0.08, -0.09, -0.08), (0.08, 0.11, 0.08), 1300, red, 0.10, 0.0, voxel=0.0034, sharp=None, shade=0.012),
            piece(cork, (-0.03, 0.09, -0.03), (0.03, 0.15, 0.03), 160, flat((0.72, 0.52, 0.32), 9, 0.25), 0.95, voxel=0.0035),
            lashing(0.050, 0.066, 0.026, 0.0042, tris=420),
            piece(leaf((0.0, 0.055, 0.027), 0.15, -1.0, 0.075, 0.017, 0.004), (-0.04, -0.03, 0.0), (0.04, 0.08, 0.09), 120, greens(GREEN, 5), 0.8, voxel=0.0035, sharp=0.9)]


def weave(base=LINEN, seed=0, stripes=None):
    """Cloth: fine threads crossing, a little uneven."""
    def paint(P, N):
        t = np.sin(P[:, 0] * 420) * np.sin(P[:, 1] * 420 + P[:, 2] * 420)
        c = mix(np.array(base) * 0.93, np.array(base) * 1.05, 0.5 + 0.5 * t)
        c = mix(c, np.array(base) * V(0.90, 0.86, 0.80), step(0.0, 1.0, noise(P, 0.04, seed)) * 0.5)
        return c if stripes is None else stripes(P, N, c)
    return paint


def bandage():
    """A roll of linen lying on its side, with the loose end hanging."""
    def roll(P):
        r = np.sqrt(P[:, 1] ** 2 + P[:, 2] ** 2); a = np.arctan2(P[:, 1], P[:, 2])
        lines = 0.0022 * np.cos((r / 0.0105 - a / 6.2832) * 6.2832)
        return np.maximum(r - 0.054, np.abs(P[:, 0]) - 0.045 - lines) * 0.8
    tail = box((0, -0.060, 0.049), (0.0445, 0.052, 0.0045), 0.004, rx(0.10))
    def paint(P, N):
        r = np.sqrt(P[:, 1] ** 2 + P[:, 2] ** 2); a = np.arctan2(P[:, 1], P[:, 2])
        c = weave((0.97, 0.94, 0.86), 2)(P, N)
        spiral = (np.abs(P[:, 0]) > 0.040) * (np.cos((r / 0.0105 - a / 6.2832) * 6.2832) < -0.1) * (r < 0.055)
        return mix(c, (0.66, 0.58, 0.46), spiral * 0.8)
    return [piece(blend(0.004, roll, tail), (-0.06, -0.125, -0.065), (0.06, 0.065, 0.075), 1100, paint, 0.95, voxel=0.0032, sharp=0.8, shade=0.015)]


def wrap():
    """The bandage wound round a forearm, which runs along y."""
    def f(P):
        q = np.sqrt((P[:, 0] / 1.0) ** 2 + (P[:, 2] / 1.0) ** 2)
        r = np.interp(P[:, 1], [-0.075, 0.075], [0.046, 0.056])
        wind = np.mod(P[:, 1] / 0.030 + np.arctan2(P[:, 0], P[:, 2]) / 6.2832, 1.0)
        return np.maximum(np.abs(q - r - wind * 0.005) - 0.0055, np.abs(P[:, 1]) - 0.072) * 0.8
    def paint(P, N):
        wind = np.mod(P[:, 1] / 0.030 + np.arctan2(P[:, 0], P[:, 2]) / 6.2832, 1.0)
        c = mix(weave((0.97, 0.94, 0.86), 3)(P, N), (0.70, 0.62, 0.50), step(0.14, 0.0, wind) * 0.8)
        spot = np.exp(-(((P[:, 0] - 0.02) / 0.018) ** 2 + ((P[:, 1] - 0.005) / 0.016) ** 2)) * (P[:, 2] > 0)
        return mix(c, (0.80, 0.22, 0.20), spot * 0.55)
    return [piece(f, (-0.075, -0.08, -0.075), (0.075, 0.08, 0.075), 700, paint, 0.95, voxel=0.0033, sharp=0.8, shade=0.012)]


def boll(at, size, seed=0):
    """Ripe cotton bursting out: four soft lumps."""
    at = V(*at); lumps = []
    for i in range(4):
        a = i * np.pi / 2 + seed
        lumps.append(ball(at + V(np.cos(a) * 0.45, 0.05, np.sin(a) * 0.45) * size, V(0.62, 0.70, 0.62) * size))
    lumps.append(ball(at + V(0, 0.38, 0) * size, V(0.55, 0.5, 0.55) * size))
    f = blend(size * 0.16, *lumps)
    return lambda P: f(P) + noise(P, size * 0.35, int(seed * 10)) * size * 0.06


def husk(at, size, seed=0):
    at = V(*at)
    return union(*[leaf(at + V(0, -0.75, 0) * size, seed + 0.785 + i * np.pi / 2, 0.75, size * 1.35, size * 0.34, size * 0.07, -0.5) for i in range(4)])


def fluff(P, N):
    return mix((0.90, 0.88, 0.86), (1.0, 0.995, 0.97), 0.5 + 0.5 * noise(P, 0.03, 4) + N[:, 1] * 0.3)


def cotton():
    spots = [((-0.055, 0.0, 0.03), 0.060, 0.3), ((0.065, 0.005, 0.0), 0.056, 0.9), ((0.0, 0.075, -0.03), 0.058, 1.4)]
    twig = [path(curve([(a[0], a[1] - 0.045, a[2]), (a[0] * 0.5, -0.07, 0), (0, -0.13, 0.0)], 5), 0.0065) for a, _, _ in spots]
    return [piece(union(*[boll(*s) for s in spots]), (-0.14, -0.06, -0.12), (0.15, 0.15, 0.12), 1300, fluff, 1.0, voxel=0.0046, sharp=None, shade=0.03),
            piece(union(*twig, *[husk(*s) for s in spots]), (-0.17, -0.15, -0.15), (0.17, 0.10, 0.15), 800, flat((0.47, 0.30, 0.17), 5, 0.25), 0.9, voxel=0.0042, sharp=0.9)]


COTTON_SPOTS = [(-0.33, -0.30, 0.0), (0.31, -0.33, 1.1), (-0.30, 0.32, 2.2), (0.34, 0.29, 3.4)]


def _bolls():
    out = []
    for x, z, a in COTTON_SPOTS:
        for k in range(5):
            b = a + k * 1.26; r = 0.15 if k else 0.02
            out.append(((x + np.sin(b) * r, 0.62 - 0.085 * (k % 3) - (0.0 if k == 0 else 0.05), z + np.cos(b) * r), 0.052 + 0.004 * (k % 2), b))
    return out


def cotton_plant():
    """The bushes, one square of soil's worth."""
    parts = []
    for x, z, a in COTTON_SPOTS:
        parts.append(limb((x, 0, z), (x, 0.52, z), 0.014, 0.009))
        for k in range(10):
            b = a + k * 2.4; y = 0.10 + k * 0.042
            parts.append(leaf((x, y, z), b, 0.35 + 0.03 * k, 0.225 - 0.008 * k, 0.062 - 0.002 * k, 0.0075, 0.55))
    for (at, s, b) in _bolls():
        x, z, _ = min(COTTON_SPOTS, key=lambda c: (c[0] - at[0]) ** 2 + (c[1] - at[2]) ** 2)
        parts.append(limb((x, at[1] - 0.16, z), (at[0], at[1] - 0.045, at[2]), 0.0075, 0.0065))
    return [piece(union(*parts), (-0.62, 0.0, -0.62), (0.62, 0.66, 0.62), 4200, greens((0.33, 0.50, 0.22), 7), 0.85, voxel=0.0085, sharp=0.9, shade=0.05)]


def cotton_bolls():
    b = _bolls()
    return [piece(union(*[boll(*s) for s in b]), (-0.62, 0.34, -0.62), (0.62, 0.74, 0.62), 3000, fluff, 1.0, voxel=0.0085, sharp=None, shade=0.03),
            piece(union(*[husk(*s) for s in b]), (-0.62, 0.32, -0.62), (0.62, 0.74, 0.62), 1500, flat((0.50, 0.33, 0.18), 5, 0.25), 0.9, voxel=0.0075, sharp=0.9)]


def linen():
    """Cloth folded in a neat pile, with a blue stripe near the edge."""
    layers = []
    for i in range(4):
        y = -0.054 + i * 0.036
        layers.append(box((0.004 * (-1) ** i, y, 0.0), (0.148 - 0.003 * i, 0.0175, 0.105), 0.016))
    fold = blend(0.004, *layers)
    f = lambda P: fold(P) + noise(P, 0.09, 12) * 0.0022
    def stripes(P, N, c):
        s = ((np.abs(P[:, 0]) > 0.100) * (np.abs(P[:, 0]) < 0.112) + (np.abs(P[:, 0]) > 0.119) * (np.abs(P[:, 0]) < 0.124))
        return mix(c, (0.35, 0.50, 0.62), (s > 0) * 0.85)
    tie = lambda P: np.maximum(np.abs(fold(P) - 0.002) - 0.004, np.abs(P[:, 0]) - 0.0065)
    return [piece(f, (-0.17, -0.09, -0.125), (0.17, 0.09, 0.125), 1200, weave(LINEN, 6, stripes), 0.95, voxel=0.0042, sharp=0.8, shade=0.02),
            piece(tie, (-0.012, -0.09, -0.125), (0.012, 0.09, 0.125), 300, flat((0.62, 0.42, 0.24), 3), 0.9, voxel=0.0036, sharp=None)]


def plank(c, half, seed, base=WOOD, turn=None, tris=130):
    """Sawn wood with its grain along the longest side."""
    f = box(c, half, min(half) * 0.25, turn); k = int(np.argmax(half)); c = V(*c)
    s = V(*[0.10 if i == k else 1.0 for i in range(3)])
    def paint(P, N):
        g = noise((P - c) * s, 0.045, seed) * 0.6 + noise((P - c) * s, 0.018, seed + 1) * 0.4
        return mix(mix(base, np.array(base) * 0.68, step(0.0, 0.9, g)), np.array(base) * 1.2, step(0.2, 1.0, -g) * 0.7)
    m = max(half) if turn is not None else 0
    pad = V(*half) + 0.02 if turn is None else V(m, m, m) + 0.02
    return Part(lambda P: f(P) + noise(P * s, 0.12, seed) * 0.0025, c - pad, c + pad, 0.009, tris, paint, 0.85, name="plank", sharp=0.6, shade=0.05)


def loom():
    """A weaving loom with a half-finished cloth on it. Its front, where you stand, faces z."""
    oak = (0.62, 0.42, 0.25); dark = (0.42, 0.27, 0.16)
    out = []
    n = 0
    for x in (-0.72, 0.72):
        for z, tall in ((0.32, 0.86), (-0.34, 1.46)):
            out.append(plank((x, tall / 2, z), (0.052, tall / 2, 0.052), 80 + n, dark)); n += 1
        out.append(plank((x, 0.20, 0.0), (0.036, 0.045, 0.36), 80 + n, oak)); n += 1
        out.append(plank((x, 0.80, 0.0), (0.040, 0.045, 0.38), 80 + n, oak)); n += 1
        out.append(plank((x, 1.40, -0.14), (0.034, 0.040, 0.25), 80 + n, oak)); n += 1
    out.append(plank((0, 1.42, -0.34), (0.76, 0.050, 0.045), 95, oak))
    out.append(plank((0, 1.40, 0.10), (0.76, 0.034, 0.034), 96, oak))
    out.append(plank((0, 0.20, -0.34), (0.70, 0.045, 0.035), 97, oak))
    def beam(y, z, r, seed): return Part(limb((-0.70, y, z), (0.70, y, z), r, r), (-0.80, y - r - 0.02, z - r - 0.02), (0.80, y + r + 0.02, z + r + 0.02), 0.009, 260,
                                         lambda P, N: mix((0.70, 0.50, 0.31), (0.52, 0.34, 0.20), 0.5 + 0.5 * noise(P * V(0.1, 1, 1), 0.03, seed)), 0.8, name="beam")
    out += [beam(0.86, 0.33, 0.055, 1), beam(1.10, -0.34, 0.060, 2)]
    # Threads from the back beam to the front, woven already where they reach it.
    def sheet(P):
        y = np.interp(P[:, 2], [-0.34, 0.33], [1.165, 0.918])
        gaps = np.where(P[:, 2] < 0.06, np.abs(np.mod(P[:, 0] / 0.030, 1.0) - 0.5) * 0.030 - 0.0075, -1.0)
        return np.maximum(np.maximum(np.abs(P[:, 1] - y) - 0.006, np.abs(P[:, 0]) - 0.56), np.maximum(gaps, np.maximum(-0.34 - P[:, 2], P[:, 2] - 0.33))) * 0.8
    def stripes(P, N, c):
        band = np.mod(P[:, 2] / 0.11, 1.0)
        c = mix(c, (0.35, 0.50, 0.62), ((band > 0.30) & (band < 0.45) & (P[:, 2] > 0.06)) * 0.85)
        return mix(c, (0.80, 0.36, 0.26), ((band > 0.62) & (band < 0.70) & (P[:, 2] > 0.06)) * 0.85)
    out.append(piece(sheet, (-0.60, 0.86, -0.36), (0.60, 1.20, 0.36), 2400, weave(LINEN, 9, stripes), 0.95, voxel=0.0062, sharp=0.8, shade=0.02))
    out.append(Part(limb((-0.55, 0.86, 0.33), (0.55, 0.86, 0.33), 0.076, 0.076, (1, 1, 1)), (-0.66, 0.76, 0.23), (0.66, 0.96, 0.43), 0.009, 380, weave(LINEN, 10), 0.95, name="roll"))
    # A shuttle, a ball of thread and a basket of cotton by its foot.
    out.append(piece(ball((0.30, 0.955, 0.18), (0.085, 0.020, 0.024)), (0.2, 0.92, 0.14), (0.40, 0.99, 0.22), 130, flat((0.50, 0.30, 0.16), 2), 0.6, voxel=0.005))
    basket = lambda P: np.maximum(np.abs(np.sqrt((P[:, 0] + 0.42) ** 2 + (P[:, 2] + 0.02) ** 2) - np.interp(P[:, 1], [0, 0.24], [0.15, 0.19])) - 0.013 - 0.004 * np.sin(P[:, 1] * 160) * np.sin(np.arctan2(P[:, 0] + 0.42, P[:, 2] + 0.02) * 14), np.maximum(-P[:, 1], P[:, 1] - 0.24)) * 0.8
    out.append(piece(basket, (-0.64, -0.01, -0.24), (-0.20, 0.26, 0.20), 800, flat((0.74, 0.54, 0.31), 3, 0.25), 0.9, voxel=0.007, sharp=0.8))
    out.append(piece(union(*[boll((-0.42 + 0.09 * np.cos(i * 1.3), 0.21 + 0.03 * (i % 2), -0.02 + 0.09 * np.sin(i * 1.3)), 0.062, i) for i in range(5)]), (-0.62, 0.10, -0.22), (-0.22, 0.34, 0.18), 700, fluff, 1.0, voxel=0.008, sharp=None))
    return out


def loom_beater():
    """The comb that swings to and fro and packs the threads tight. It hangs from (0, 0, 0)."""
    oak = (0.72, 0.52, 0.32)
    teeth = lambda P: np.maximum(np.maximum(np.abs(np.mod(P[:, 0] / 0.030, 1.0) - 0.5) * 0.030 - 0.0045, np.abs(P[:, 2]) - 0.006), np.maximum(np.abs(P[:, 0]) - 0.58, np.abs(P[:, 1] + 0.42) - 0.07)) * 0.8
    return [plank((-0.63, -0.25, 0), (0.026, 0.27, 0.022), 71, oak), plank((0.63, -0.25, 0), (0.026, 0.27, 0.022), 72, oak),
            plank((0, -0.345, 0), (0.66, 0.026, 0.024), 73, oak), plank((0, -0.50, 0), (0.66, 0.030, 0.026), 74, oak),
            piece(teeth, (-0.62, -0.50, -0.02), (0.62, -0.34, 0.02), 900, flat((0.86, 0.72, 0.48), 2), 0.7, voxel=0.0055, sharp=0.8)]


ALL = [herb_plant, herb, potion, bandage, wrap, cotton, cotton_plant, cotton_bolls, linen, loom, loom_beater]

if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for make in ALL:
        if want and make.__name__ not in want:
            continue
        clear()
        ob = join([p.build(material(p.rough, p.metal)) for p in make()], make.__name__)
        export(os.path.join(OUT, make.__name__ + ".glb"))
        print("MADE", make.__name__, len(ob.data.polygons), "triangles")
