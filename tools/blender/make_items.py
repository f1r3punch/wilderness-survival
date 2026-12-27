"""Plants, medicine, cotton, linen, leather, the loom and other workshop things, as models/<name>.glb.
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
    """A dressing: linen folded into a flat pad, tied round with a strip, and a red patch with a pale cross.
    Flat and tied up on purpose: a roll of white cloth looks like something else entirely."""
    layers = [box((0.0015 * (-1) ** i, -0.024 + i * 0.016, 0.001 * (i % 2)), (0.082 - 0.0018 * i, 0.0076, 0.058 - 0.001 * i), 0.007) for i in range(4)]
    pad = blend(0.003, *layers)
    f = lambda P: pad(P) + noise(P, 0.05, 12) * 0.0016
    skin = lambda P: f(P) - 0.0024
    c, s = np.cos(0.42), np.sin(0.42)
    along = lambda P, k: np.abs(P[:, 0] * c + k * P[:, 2] * s + 0.004) - 0.0155
    strap = lambda P: np.maximum(np.abs(skin(P)) - 0.0022, along(P, 1.0)) * 0.85
    # The loose end of the strip, with its threads coming undone.
    def tail(P):
        t = np.clip((P[:, 0] - 0.060) / 0.075, 0, 1)
        y = np.interp(P[:, 0], [0.060, 0.085, 0.110, 0.135], [-0.020, -0.030, -0.036, -0.033]); z = 0.028 + t * 0.022
        gap = np.where(P[:, 0] > 0.118, 0.0020 - np.abs(np.mod((P[:, 2] - z) / 0.0065, 1.0) - 0.5) * 0.0065, -1.0)
        return np.maximum(np.maximum(np.maximum(np.abs(P[:, 1] - y) - 0.0024, np.abs(P[:, 2] - z) - 0.0155), np.maximum(0.058 - P[:, 0], P[:, 0] - 0.135)), gap) * 0.75
    patch = lambda P: np.maximum(np.maximum(np.abs(skin(P) - 0.0032) - 0.0022, box((-0.004, 0.034, 0.002), (0.034, 0.03, 0.034), 0.006, ry(0.12))(P)), 0.012 - P[:, 1])
    def red(P, N):
        p = (P - V(-0.004, 0, 0.002)) @ ry(0.12)
        x, z = np.abs(p[:, 0]), np.abs(p[:, 2])
        c = mix((0.68, 0.12, 0.10), (0.84, 0.20, 0.16), 0.5 + 0.5 * noise(P, 0.012, 4))
        return mix(c, (0.50, 0.07, 0.07), step(0.027, 0.033, np.maximum(x, z)))
    def plus(P):
        p = (P - V(-0.004, 0, 0.002)) @ ry(0.12)
        x, z = np.abs(p[:, 0]), np.abs(p[:, 2])
        shape = np.minimum(np.maximum(x - 0.0068, z - 0.0205), np.maximum(z - 0.0068, x - 0.0205))
        return np.maximum(np.maximum(np.abs(skin(P) - 0.0060) - 0.0018, shape), 0.012 - P[:, 1]) * 0.8
    lo, hi = (-0.092, -0.045, -0.068), (0.092, 0.045, 0.068)
    return [piece(f, lo, hi, 900, weave((0.95, 0.90, 0.78), 2), 0.95, voxel=0.0032, sharp=0.8, shade=0.014),
            piece(blend(0.003, strap, tail), (-0.092, -0.045, -0.068), (0.145, 0.045, 0.068), 900, weave((0.80, 0.68, 0.48), 5), 0.95, voxel=0.0027, sharp=0.8, shade=0.012),
            piece(patch, (-0.05, 0.010, -0.044), (0.042, 0.046, 0.048), 420, red, 0.9, voxel=0.0022, sharp=0.8, shade=0.008),
            piece(plus, (-0.034, 0.012, -0.028), (0.026, 0.048, 0.032), 420, flat((0.99, 0.96, 0.88), 3, 0.03), 0.9, voxel=0.0014, sharp=0.8, shade=0.004)]


def bandage_roll():
    """What's left of the strip in her hand while she winds it on."""
    def roll(P):
        r = np.sqrt(P[:, 1] ** 2 + P[:, 2] ** 2); a = np.arctan2(P[:, 1], P[:, 2])
        return np.maximum(r - 0.026, np.abs(P[:, 0]) - 0.030 - 0.0018 * np.cos((r / 0.0085 - a / 6.2832) * 6.2832)) * 0.8
    tail = box((0, -0.036, 0.024), (0.0295, 0.036, 0.003), 0.0025, rx(0.12))
    return [piece(blend(0.003, roll, tail), (-0.04, -0.085, -0.035), (0.04, 0.035, 0.045), 600, weave((0.88, 0.80, 0.64), 2), 0.95, voxel=0.0027, sharp=0.8, shade=0.012)]


def facing(lean, spin, turn=0.0):
    """Axes for a boll that points up, then leans `lean` toward `spin`."""
    return ry(spin) @ rx(lean) @ ry(turn - spin)


def boll(at, size, m, seed=0):
    """Ripe cotton: five plump locks with deep creases between them, bulging out of an open husk."""
    at = V(*at); m = np.asarray(m, np.float32)
    def f(P):
        p = (P - at) @ m / size
        a = np.arctan2(p[:, 0], p[:, 2]); k = 6.2832 / 5
        b = (np.mod(a / k + 0.5, 1.0) - 0.5) * k  # every lock is the same one, five times round
        r = np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2)
        x, z, y = r * np.sin(b), r * np.cos(b), p[:, 1]
        q = np.stack([x / 0.44, (y - 0.10 + 0.10 * (z - 0.5)) / 0.66, (z - 0.50) / 0.50], axis=1)
        d = (np.linalg.norm(q, axis=1) - 1.0) * 0.44
        return (d + noise(p, 0.26, seed) * 0.028) * size * 0.8
    return f


def crease(spots):
    """Whiter where a lock bulges, greyer down in the creases."""
    def paint(P, N):
        best = np.full(len(P), 1e9, np.float32); deep = np.zeros(len(P), np.float32)
        for at, size, m in spots:
            p = (P - V(*at)) @ np.asarray(m, np.float32) / size
            d = np.linalg.norm(p, axis=1); a = np.arctan2(p[:, 0], p[:, 2]) / (6.2832 / 5)
            edge = np.abs(np.mod(a + 0.5, 1.0) - 0.5) * 2 * np.clip(np.hypot(p[:, 0], p[:, 2]) * 1.6, 0.0, 1)
            edge = np.maximum(edge, 1 - np.clip(np.hypot(p[:, 0], p[:, 2]) / 0.22, 0, 1))
            deep = np.where(d < best, edge, deep); best = np.minimum(best, d)
        return mix((1.0, 0.995, 0.965), (0.70, 0.65, 0.60), step(0.55, 1.0, deep) * 0.75)
    return paint


def husk(at, size, m, seed=0):
    """The dried case it burst out of: five stiff brown points, one up each crease and curling out at the tip."""
    at = V(*at); m = np.asarray(m, np.float32)
    def f(P):
        p = (P - at) @ m / size
        k = 6.2832 / 5
        b = (np.mod(np.arctan2(p[:, 0], p[:, 2]) / k, 1.0) - 0.5) * k
        r = np.hypot(p[:, 0], p[:, 2]); q = np.sqrt(r * r + (p[:, 1] - 0.02) ** 2)
        th = np.arctan2(r, -(p[:, 1] - 0.02))  # 0 underneath, half a turn on top
        out = 0.86 + 0.42 * np.clip(th - 1.0, 0, 1) ** 1.6
        wide = np.interp(th, [0.0, 0.5, 1.0, 1.95], [0.60, 0.40, 0.30, 0.0])
        return np.maximum(np.maximum(np.abs(q - out) - 0.052, np.abs(b) * r * 0.95 - wide), th - 1.95) * size * 0.6
    return f


def lobed(at, yaw, pitch, size):
    """A cotton leaf: three pointed lobes, like a maple's."""
    return blend(0.004, leaf(at, yaw, pitch, size, size * 0.30, 0.0045, 0.35), leaf(at, yaw + 0.80, pitch * 0.8, size * 0.74, size * 0.24, 0.0045, 0.35),
                 leaf(at, yaw - 0.80, pitch * 0.8, size * 0.74, size * 0.24, 0.0045, 0.35))


HUSK = (0.45, 0.27, 0.14)


def cotton():
    """A cut sprig: three open bolls on a woody twig with its leaves still on."""
    spots = [((-0.062, 0.030, 0.045), 0.082, facing(0.75, -0.35, 0.2)), ((0.078, 0.052, 0.010), 0.070, facing(0.85, 0.75, 0.9)), ((-0.004, 0.142, -0.020), 0.072, facing(0.55, 0.1, 0.5))]
    base = [np.array(at) - np.array(m)[:, 1] * s * 0.80 for at, s, m in spots]
    twig = [path(curve([b, (b[0] * 0.55, b[1] - 0.045, b[2] * 0.5 - 0.02), (0.004, -0.100 + 0.02 * i, -0.02), (0.0, -0.175, -0.01)], 5), [0.0062] * 5 + [0.0070] * 5 + [0.0085] * 6) for i, b in enumerate(base)]
    leaves = union(lobed((0.004, -0.085, -0.01), 1.45, 0.25, 0.135), lobed((0.0, -0.110, -0.01), -1.35, 0.10, 0.125))
    lo, hi = (-0.17, -0.20, -0.13), (0.18, 0.24, 0.15)
    return [piece(union(*[boll(at, s, m, i) for i, (at, s, m) in enumerate(spots)]), (-0.16, -0.07, -0.11), (0.17, 0.23, 0.14), 2000, crease(spots), 1.0, voxel=0.0040, sharp=None, shade=0.022),
            piece(union(*twig, *[husk(at, s, m) for at, s, m in spots]), lo, hi, 1500, flat(HUSK, 5, 0.28), 0.9, voxel=0.0036, sharp=0.9),
            piece(leaves, lo, hi, 420, greens((0.36, 0.55, 0.23), 7), 0.85, voxel=0.0042, sharp=0.9)]


COTTON_SPOTS = [(-0.33, -0.30, 0.0), (0.31, -0.33, 1.1), (-0.30, 0.32, 2.2), (0.34, 0.29, 3.4)]


def _bolls():
    """Four to a bush, each as (where, how big, which way it faces, the bush it's on)."""
    out = []
    for x, z, a in COTTON_SPOTS:
        for k in range(4):
            b = a + k * 1.571; r = 0.155 if k else 0.03
            out.append(((x + np.sin(b) * r, 0.70 if k == 0 else 0.60 - 0.075 * k, z + np.cos(b) * r), 0.074 - 0.003 * k, facing(0.15 if k == 0 else 0.55, b, k), (x, z)))
    return out


def cotton_plant():
    """The bushes, one square of soil's worth: woody stems, side branches and pointed three-lobed leaves."""
    stems, leaves = [], []
    for x, z, a in COTTON_SPOTS:
        stems.append(path([(x, 0, z), (x + 0.012, 0.3, z), (x, 0.62, z)], [0.015, 0.012, 0.007]))
        for k in range(8):
            b = a + 0.8 + k * 2.4; y = 0.13 + k * 0.055
            leaves.append(lobed((x + np.sin(b) * 0.03, y, z + np.cos(b) * 0.03), b, 0.40, 0.215 - 0.010 * k))
    for at, s, m, (x, z) in _bolls():
        under = np.array(at) - m[:, 1] * s * 0.8
        stems.append(path(curve([(x, at[1] - 0.20, z), ((x + under[0]) / 2, under[1] - 0.05, (z + under[2]) / 2), under], 4), 0.0075))
    lo, hi = (-0.62, 0.0, -0.62), (0.62, 0.72, 0.62)
    return [piece(union(*leaves), lo, hi, 3200, greens((0.33, 0.52, 0.22), 7), 0.85, voxel=0.0080, sharp=0.9, shade=0.05),
            piece(union(*stems), lo, hi, 900, flat((0.44, 0.30, 0.17), 5, 0.25), 0.9, voxel=0.0072, sharp=0.9)]


def cotton_bolls():
    b = _bolls()
    lo, hi = (-0.64, 0.24, -0.64), (0.64, 0.84, 0.64)
    return [piece(union(*[boll(at, s, m, i) for i, (at, s, m, _) in enumerate(b)]), lo, hi, 4200, crease([q[:3] for q in b]), 1.0, voxel=0.0078, sharp=None, shade=0.022),
            piece(union(*[husk(at, s, m) for at, s, m, _ in b]), lo, hi, 2000, flat(HUSK, 5, 0.28), 0.9, voxel=0.0068, sharp=0.9)]


def leaping_fish():
    """A trout, nose along +z, bent as if it's thrashing."""
    bend = lambda P: np.column_stack([P[:, 0] - 0.05 * np.clip(-P[:, 2] / 0.17, 0, 1.4) ** 2, P[:, 1], P[:, 2]])
    def body(P):
        q = bend(P); t = np.clip((q[:, 2] + 0.15) / 0.33, 0, 1)
        r = 0.056 * np.sin(np.pi * np.clip(t, 0.001, 0.999) ** 0.62) ** 0.72 + 0.010
        return np.maximum(np.hypot(q[:, 0] / 0.60, q[:, 1]) - r, np.maximum(-0.155 - q[:, 2], q[:, 2] - 0.182)) * 0.6
    def fins(P):
        q = bend(P); y, z = q[:, 1], q[:, 2]
        tail = poly2([(-0.135, 0.012), (-0.225, 0.070), (-0.195, 0.0), (-0.225, -0.066), (-0.135, -0.012)], z, y)
        back = poly2([(0.050, 0.045), (0.010, 0.092), (-0.035, 0.078), (-0.030, 0.040)], z, y)
        under = poly2([(-0.030, -0.035), (-0.075, -0.075), (-0.080, -0.030)], z, y)
        side = np.maximum(poly2([(0.075, -0.018), (0.015, -0.062), (0.020, -0.022)], z, y), 0.022 - np.abs(P[:, 0]))
        return np.minimum(np.maximum(np.minimum(np.minimum(tail, back), under), np.abs(q[:, 0]) - 0.0042), np.maximum(side, np.abs(np.abs(P[:, 0]) - 0.034) - 0.0042)) * 0.8
    eyes = union(ball((0.0235, 0.012, 0.112), 0.0085), ball((-0.0235, 0.012, 0.112), 0.0085))
    body = blend(0.012, body, ball((0, -0.002, 0.172), (0.012, 0.016, 0.022)))
    def paint(P, N):
        c = mix((0.93, 0.93, 0.88), (0.29, 0.45, 0.42), step(-0.004, 0.030, P[:, 1]))
        c = mix(c, (0.93, 0.50, 0.47), np.exp(-((P[:, 1] - 0.004) / 0.011) ** 2) * 0.75 * step(0.15, 0.08, P[:, 2]))
        return mix(c, (0.13, 0.20, 0.20), step(0.45, 0.8, noise(P, 0.013, 8)) * step(0.0, 0.02, P[:, 1]) * 0.8)
    return [piece(body, (-0.06, -0.075, -0.17), (0.12, 0.075, 0.205), 900, paint, 0.25, voxel=0.0036, sharp=None, shade=0.004),
            piece(fins, (-0.06, -0.085, -0.24), (0.16, 0.10, 0.13), 480, flat((0.55, 0.52, 0.40), 3), 0.4, voxel=0.0036, sharp=0.7, shade=0.008),
            piece(eyes, (-0.036, 0.000, 0.100), (0.036, 0.024, 0.124), 120, flat((0.04, 0.04, 0.05), 1), 0.15, voxel=0.0024, sharp=None, shade=0.004)]


TAN = (0.66, 0.38, 0.18)


def grain(base=TAN, seed=0):
    def paint(P, N):
        c = mix(np.array(base) * 0.76, np.array(base) * 1.16, 0.5 + 0.35 * noise(P, 0.07, seed) + 0.15 * noise(P, 0.012, seed + 1))
        return mix(c, np.array(base) * V(1.35, 1.35, 1.35), step(0.5, 1.0, N[:, 1]) * 0.2)
    return paint


def leather():
    """A tanned hide folded over on itself, with a coil of lace lying on top."""
    def fold(P):
        w = noise(P * V(1, 0.3, 1), 0.10, 4) * 0.006
        a = box((0, -0.036, 0), (0.150, 0.0085, 0.108), 0.008)(P + np.column_stack([0 * w, w, 0 * w]))
        b = box((0.004, -0.010, 0.002), (0.146, 0.0085, 0.104), 0.008)(P + np.column_stack([0 * w, w, 0 * w]))
        c = box((-0.004, 0.016, -0.004), (0.140, 0.0085, 0.100), 0.008)(P + np.column_stack([0 * w, w, 0 * w]))
        turn = lambda y: np.maximum(np.abs(np.hypot(P[:, 0] + 0.142 * np.sign(y + 0.02) * 1.0, P[:, 1] + w - y) - 0.013) - 0.0085, np.abs(P[:, 2]) - 0.102)
        left = np.maximum(np.abs(np.hypot(P[:, 0] + 0.146, P[:, 1] + w + 0.023) - 0.013) - 0.0082, np.maximum(np.abs(P[:, 2]) - 0.104, P[:, 0] + 0.146))
        right = np.maximum(np.abs(np.hypot(P[:, 0] - 0.140, P[:, 1] + w - 0.003) - 0.013) - 0.0082, np.maximum(np.abs(P[:, 2]) - 0.102, 0.140 - P[:, 0]))
        return np.minimum(smin(np.minimum(a, b), c, 0.002), np.minimum(left, right)) * 0.8
    coil = path([(np.cos(t) * (0.030 + 0.0016 * t) - 0.055, 0.030 + 0.0008 * t + 0.003 * np.sin(t * 1.7), np.sin(t) * (0.026 + 0.0014 * t) - 0.022) for t in np.linspace(0, 19.2, 70)] + [(0.035, 0.033, 0.030), (0.065, 0.031, 0.048), (0.090, 0.030, 0.040)], 0.0046)
    lo, hi = (-0.19, -0.065, -0.13), (0.19, 0.07, 0.13)
    return [piece(fold, lo, hi, 1500, grain(TAN, 3), 0.55, voxel=0.0042, sharp=0.8, shade=0.018),
            piece(coil, (-0.14, 0.012, -0.10), (0.11, 0.062, 0.10), 1000, flat((0.36, 0.20, 0.10), 2), 0.7, voxel=0.0030, sharp=None, shade=0.008)]


LEAN = 0.20  # how far the frame leans back


def _leaned(f):
    return turned(f, rx(-LEAN), (0, 0.12, 0.10))


def tanning_rack():
    """A frame of lashed poles for stretching a hide, leaning back on two props, with a tub of bark water and
    a scraper. Its front, where you stand, faces z."""
    out = []; n = 0
    bark = (0.55, 0.37, 0.22)
    def pole(a, b, r, seed, base=bark, tris=300):
        rod = limb(a, b, r, r * 0.86); a_, b_ = V(*a), V(*b)
        f = lambda P: rod(P) + noise(P, 0.10, seed) * 0.004
        pad = r + 0.03
        return Part(_leaned(f) if base is bark else f, np.minimum(a_, b_) - V(pad, pad, 0.42), np.maximum(a_, b_) + V(pad, pad, 0.42), 0.0105, tris, wood(base, seed, True), 0.85, name="pole", shade=0.04)
    out += [pole((-0.66, 0.0, 0.10), (-0.60, 1.72, 0.10), 0.047, 1), pole((0.66, 0.0, 0.10), (0.60, 1.76, 0.10), 0.047, 2),
            pole((-0.80, 1.55, 0.135), (0.80, 1.52, 0.135), 0.042, 3), pole((-0.78, 0.30, 0.135), (0.78, 0.27, 0.135), 0.040, 4)]
    for x in (-0.60, 0.60):  # the props behind
        rod = limb((x * 1.04, 1.36, -0.16), (x * 1.12, 0.0, -0.58), 0.036, 0.040); lo = V(min(x * 1.04, x * 1.12) - 0.07, -0.05, -0.66); hi = V(max(x * 1.04, x * 1.12) + 0.07, 1.46, -0.08)
        out.append(Part(rod, lo, hi, 0.0105, 220, wood(DARK, 7 + int(x > 0), True), 0.85, name="prop", shade=0.04))
    knots = []
    for x, y in ((-0.606, 1.545), (0.606, 1.525), (-0.65, 0.297), (0.65, 0.272)):
        for s in (1, -1):
            knots.append(_leaned(turned(ring((x, y, 0.118), 0, 0.066, 0.0085, 1.0), rz(0.78 * s), (x, y, 0.118))))
            knots.append(_leaned(turned(ring((x, y, 0.118), 0, 0.066, 0.0085, 1.0), rz(0.78 * s) @ np.eye(3, dtype=np.float32), (x + 0.012, y, 0.118))))
    out.append(piece(union(*knots), (-0.80, 0.18, -0.32), (0.80, 1.68, 0.30), 1500, flat(ROPE, 3), 0.95, voxel=0.0066, sharp=None))
    # The tub: staves and two bands, half full of brown bark water.
    tub = lambda P: np.maximum(np.abs(np.hypot(P[:, 0] - 0.50, P[:, 2] - 0.34) - np.interp(P[:, 1], [0, 0.26], [0.150, 0.180])) - 0.014, np.maximum(-P[:, 1], P[:, 1] - 0.26)) * 0.85
    def staves(P, N):
        a = np.arctan2(P[:, 0] - 0.50, P[:, 2] - 0.34) / 6.2832 * 12
        c = mix(np.array(PALE) * 0.85, np.array(PALE) * 1.1, 0.5 + 0.5 * np.sin(np.floor(a) * 5.0))
        c = mix(c, (0.26, 0.15, 0.08), (np.abs(np.mod(a, 1.0) - 0.5) > 0.43) * 0.8)
        band = (np.abs(P[:, 1] - 0.065) < 0.016) | (np.abs(P[:, 1] - 0.195) < 0.016)
        return mix(c, (0.40, 0.26, 0.14), band * 0.9)
    out.append(piece(tub, (0.28, -0.01, 0.12), (0.72, 0.28, 0.56), 1100, staves, 0.85, voxel=0.0072, sharp=0.7))
    out.append(piece(lambda P: np.maximum(np.hypot(P[:, 0] - 0.50, P[:, 2] - 0.34) - 0.166, np.abs(P[:, 1] - 0.185) - 0.012), (0.30, 0.16, 0.14), (0.70, 0.21, 0.54), 120, flat((0.34, 0.17, 0.07), 3, 0.2), 0.15, voxel=0.0085))
    # A scraper with two handles, left leaning on the tub, and strips of bark.
    out.append(shaft([(0.20, 0.022, 0.42), (0.27, 0.10, 0.46), (0.345, 0.205, 0.44)], 0.014, PALE, 180, 5))
    out.append(piece(turned(blade([(0.225, 0.045), (0.265, 0.030), (0.335, 0.130), (0.300, 0.150)], 0.005, 0.25, 2, 0.455), np.eye(3, dtype=np.float32)), (0.20, 0.01, 0.43), (0.36, 0.17, 0.48), 90, flat((0.60, 0.62, 0.66), 2), 0.35, 0.6, voxel=0.0042))
    return out


def _hide_outline():
    """Half of a stretched hide, and its mirror image: neck at the top, four legs, tail end at the bottom."""
    half = [(0.00, 0.565), (0.085, 0.555), (0.120, 0.470), (0.235, 0.455), (0.375, 0.545), (0.455, 0.470), (0.360, 0.330), (0.300, 0.140), (0.300, -0.090),
            (0.345, -0.290), (0.470, -0.430), (0.400, -0.520), (0.260, -0.455), (0.120, -0.470), (0.050, -0.560), (0.00, -0.570)]
    return half + [(-x, y) for x, y in half[-2:0:-1]]


def tanning_hide():
    """The hide itself, laced into the frame. Only there while something is being tanned."""
    out = _hide_outline(); mid = 0.905
    lace = [(0.0, 0.555), (0.365, 0.530), (0.445, 0.465), (0.300, 0.05), (0.330, -0.26), (0.455, -0.435), (0.390, -0.505), (0.0, -0.560), (0.165, -0.455)]
    ends = [(0.0, 0.640), (0.42, 0.635), (0.605, 0.56), (0.615, 0.05), (0.625, -0.28), (0.635, -0.50), (0.42, -0.625), (0.0, -0.625), (0.19, -0.625)]
    def skin(P):
        x, y = P[:, 0], P[:, 1] - mid
        d = poly2(out, x, y)
        sag = 0.030 * np.clip(-d / 0.22, 0, 1) ** 1.5
        return np.maximum(np.abs(P[:, 2] - 0.135 + sag + noise(P, 0.16, 3) * 0.006) - 0.0085, d) * 0.8
    def paint(P, N):
        d = poly2(out, P[:, 0], P[:, 1] - mid)
        c = mix((0.80, 0.55, 0.33), (0.62, 0.36, 0.18), 0.5 + 0.5 * noise(P, 0.16, 6))
        c = mix(c, (0.92, 0.74, 0.52), np.exp(-(P[:, 0] / 0.07) ** 2) * 0.5)
        return mix(c, (0.44, 0.24, 0.12), step(-0.035, 0.0, d) * 0.75)
    cords = [limb((s * a[0], mid + a[1], 0.140), (s * b[0], mid + b[1], 0.135), 0.0062, 0.0062) for a, b in zip(lace, ends) for s in ((1, -1) if a[0] else (1,))]
    m = 0.55
    back = lambda f: _leaned(f)
    # Painted in its own flat space, then leaned back with the frame.
    un = lambda P: (P - V(0, 0.12, 0.10)) @ rx(-LEAN) + V(0, 0.12, 0.10)
    lo, hi = (-0.70, 0.22, -0.32), (0.70, 1.60, 0.24)
    return [piece(back(skin), lo, hi, 1500, lambda P, N: paint(un(P), N), 0.75, voxel=0.0090, sharp=0.9, shade=0.03),
            piece(back(union(*cords)), lo, hi, 700, flat(ROPE, 4), 0.95, voxel=0.0072, sharp=None, shade=0.01)]


def cauldron():
    """A big iron pot hanging from a bar between two pairs of crossed poles, well clear of it, over a ring of stones. The brew and the flames are the game's."""
    out = []
    def pole(a, b, thick, thin, seed):
        a, b = V(*a), V(*b); rod = limb(a, b, thick, thin); lo, hi = np.minimum(a, b) - 0.07, np.maximum(a, b) + 0.07
        out.append(Part(lambda P, rod=rod, seed=seed: rod(P) + noise(P, 0.10, seed) * 0.004, lo, hi, 0.0105, 260, wood((0.55, 0.37, 0.22), seed, True), 0.85, name="pole", shade=0.04))
    for s in (-1, 1):  # they cross just under the bar, side by side
        pole((s * 0.640, 0, 0.40), (s * 0.632, 1.62, -0.085), 0.040, 0.031, 1 + s)
        pole((s * 0.572, 0, -0.40), (s * 0.564, 1.62, 0.085), 0.040, 0.031, 2 + s)
        out.append(piece(union(*[turned(ring((s * 0.602, 1.33 + 0.017 * k, 0), 1, 0.078, 0.0100), rx(0.22 * (1 if k % 2 else -1)), (s * 0.602, 1.36, 0)) for k in range(4)]),
                         (s * 0.602 - 0.12, 1.26, -0.13), (s * 0.602 + 0.12, 1.47, 0.13), 500, flat(ROPE, 3), 0.95, voxel=0.0066, sharp=None))
    pole((-0.76, 1.485, 0), (0.76, 1.475, 0), 0.036, 0.032, 7)
    out.append(piece(union(*[ring((0.030 * k - 0.045, 1.48, 0), 0, 0.040, 0.0095) for k in range(4)]), (-0.09, 1.41, -0.07), (0.09, 1.55, 0.07), 400, flat(ROPE, 5), 0.95, voxel=0.0062, sharp=None))
    iron = (0.25, 0.26, 0.29); c = V(0, 0.62, 0)
    links = [ring((0, 1.42 - k * 0.062, 0), 0 if k % 2 else 2, 0.026, 0.0075, 1.0) for k in range(5)]
    out.append(piece(union(*links), (-0.05, 1.10, -0.05), (0.05, 1.47, 0.05), 700, flat((0.40, 0.41, 0.45), 2), 0.45, 0.6, voxel=0.0050, sharp=None))
    def pot(P):
        p = P - c; r = np.hypot(p[:, 0], p[:, 2]); y = p[:, 1]
        belly = np.sqrt((r / 0.355) ** 2 + (y / 0.300) ** 2); d = (belly - 1) * 0.30
        wall = np.maximum(np.abs(d + 0.016) - 0.016, y - 0.195)
        neck = np.maximum(np.abs(r - np.interp(y, [0.17, 0.25], [0.285, 0.315])) - 0.016, np.abs(y - 0.205) - 0.045)
        lip = np.hypot(r - 0.318, y - 0.250) - 0.022
        band = np.hypot(r - np.sqrt(np.clip(1 - (y / 0.30) ** 2, 0, 1)) * 0.355, y - 0.02) - 0.014
        return smin(smin(smin(wall, neck, 0.02), lip, 0.012), band, 0.010) * 0.8 + noise(P, 0.05, 3) * 0.0014
    legs = [limb((np.sin(a) * 0.20, 0.40, np.cos(a) * 0.20), (np.sin(a) * 0.27, 0.27, np.cos(a) * 0.27), 0.032, 0.022) for a in (0.0, 2.0944, 4.1888)]
    def rust(P, N):
        k = mix(iron, np.array(iron) * 1.5, step(0.0, 0.9, noise(P, 0.05, 4)) * 0.6)
        k = mix(k, (0.42, 0.24, 0.14), step(0.35, 0.9, noise(P, 0.09, 9)) * 0.45)
        return mix(k, (0.09, 0.08, 0.08), step(0.62, 0.36, P[:, 1]) * 0.7)
    out.append(piece(blend(0.02, pot, *legs), (-0.40, 0.23, -0.40), (0.40, 0.92, 0.40), 3000, rust, 0.55, 0.45, voxel=0.0088, sharp=0.7, shade=0.03))
    ears = union(ring((0.345, 0.835, 0), 2, 0.034, 0.011), ring((-0.345, 0.835, 0), 2, 0.034, 0.011))
    bail = path([(np.cos(t) * 0.345, 0.85 + np.sin(t) * 0.300, 0) for t in np.linspace(0, np.pi, 17)], 0.0115)
    out.append(piece(union(ears, bail), (-0.41, 0.77, -0.05), (0.41, 1.18, 0.05), 700, flat((0.36, 0.37, 0.41), 2), 0.45, 0.6, voxel=0.0070, sharp=None))
    # Round the fire.
    for i in range(9):
        a = i * 0.698 + 0.1; R = 0.43 + 0.02 * (i % 2); s = 0.082 + 0.014 * ((i * 7) % 3)
        at = (np.sin(a) * R, 0.045, np.cos(a) * R)
        f = ball(at, (s * 1.15, s * 0.85, s)); at = V(*at)
        out.append(Part(lambda P, f=f, i=i: f(P) + noise(P, 0.08, i) * 0.012, at - 0.14, at + 0.14, 0.0125, 90, stone(STONE if i % 3 else (0.48, 0.45, 0.43), i), 0.9, name="stone", sharp=0.6, shade=0.04))
    for i in range(4):
        a = i * 0.785 + 0.3; v = V(np.sin(a), 0, np.cos(a)) * 0.27
        rod = limb(-v + V(0, 0.055 + 0.025 * (i % 2), 0), v + V(0, 0.075 + 0.025 * (i % 2), 0), 0.038, 0.034)
        out.append(Part(rod, (-0.33, 0.0, -0.33), (0.33, 0.16, 0.33), 0.0095, 150, lambda P, N: mix((0.36, 0.22, 0.13), (0.10, 0.08, 0.07), step(0.26, 0.10, np.hypot(P[:, 0], P[:, 2]))), 0.9, name="log", shade=0.03))
    return out


class Rug:
    """The carpet is woven as a grid of little coloured squares, so its pattern stays crisp."""
    rough, metal = 1.0, 0.0
    W, D = 1.05, 0.70  # half its size

    def paint(self, x, z):
        """Colour at a spot: x across, z along, both -1 to 1. Bands, zigzags and diamonds, as in old folk rugs."""
        cream, red, blue, gold, brown = (0.93, 0.87, 0.74), (0.66, 0.23, 0.17), (0.20, 0.34, 0.46), (0.86, 0.62, 0.26), (0.36, 0.22, 0.15)
        X, Z = abs(x) * self.W, abs(z) * self.D
        rim = min(self.W - X, self.D - Z)
        if rim < 0.045: return brown
        if rim < 0.075: return gold
        if rim < 0.165:
            t = (X if self.D - Z < self.W - X else Z) / 0.12
            return cream if abs((t % 1.0) - 0.5) * 0.09 * 2 < rim - 0.075 else blue
        if rim < 0.19: return gold
        for cx in (0.0, 0.58):
            d = abs(X - cx) / 0.29 + Z / 0.44
            if d < 1.0:
                return red if d < 0.18 else cream if d < 0.36 else blue if d < 0.60 else gold if d < 0.74 else cream if d < 0.86 else brown
        return (0.72, 0.29, 0.21)

    def build(self, mat):
        import random
        rnd = random.Random(4); nx, nz = 70, 46
        verts, faces, cols = [], [], []
        def bump(x, z):
            e = max(abs(x) - 0.93, 0) / 0.07 + max(abs(z) - 0.90, 0) / 0.10
            return 0.021 + 0.0035 * np.sin(x * 5.0 + z * 3.0) - 0.005 * min(e, 1)
        for j in range(nz + 1):
            for i in range(nx + 1):
                x, z = i / nx * 2 - 1, j / nz * 2 - 1
                verts.append((x * self.W, bump(x, z), z * self.D + 0.006 * np.sin(x * 7)))
        for j in range(nz):
            for i in range(nx):
                a = j * (nx + 1) + i
                faces.append((a, a + nx + 1, a + nx + 2, a + 1))
                c = np.array(self.paint((i + 0.5) / nx * 2 - 1, (j + 0.5) / nz * 2 - 1))
                cols.append(c * (0.93 + 0.10 * rnd.random()) * (1.04 if (i + j) % 2 else 0.96))
        # Its edge, down to the ground, and tassels at both ends.
        rim = [j * (nx + 1) for j in range(nz + 1)] + [nz * (nx + 1) + i for i in range(1, nx + 1)] + [j * (nx + 1) + nx for j in range(nz - 1, -1, -1)] + [i for i in range(nx - 1, 0, -1)]
        low = []
        for k in rim:
            v = verts[k]; low.append(len(verts)); verts.append((v[0] * 1.004, 0.0, v[2] * 1.004))
        for k in range(len(rim)):
            n = (k + 1) % len(rim)
            faces.append((rim[k], low[k], low[n], rim[n])); cols.append(np.array((0.30, 0.18, 0.12)))
        for side in (-1, 1):
            for t in range(24):
                z = (t + 0.5) / 24 * 2 - 1; z *= self.D * 0.97
                x = side * self.W; w = 0.011; l = 0.085 + rnd.random() * 0.02; b = rnd.uniform(-0.016, 0.016); k = len(verts)
                verts += [(x, 0.012, z - w), (x, 0.012, z + w), (x + side * l * 0.45, 0.022, z - w * 0.8 + b * 0.4), (x + side * l * 0.45, 0.022, z + w * 0.8 + b * 0.4), (x + side * l, 0.005, z - w * 1.5 + b), (x + side * l, 0.005, z + w * 1.5 + b)]
                for q in ((k, k + 1, k + 3, k + 2), (k + 2, k + 3, k + 5, k + 4)):
                    faces.append(q if side > 0 else q[::-1]); cols.append(np.array((0.94, 0.88, 0.75)) * rnd.uniform(0.88, 1.0))
        me = bpy.data.meshes.new("carpet")
        me.from_pydata([(float(x), float(-z), float(y)) for x, y, z in verts], [], faces)
        att = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        n = 0
        for f, c in zip(faces, cols):
            for _ in f:
                att.data[n].color = (*[float(q) for q in lin(np.clip(c, 0, 1))], 1.0); n += 1
        for p in me.polygons:
            p.use_smooth = False
        me.color_attributes.render_color_index = 0; me.color_attributes.active_color_index = 0
        me.materials.append(mat)
        ob = bpy.data.objects.new("carpet", me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def carpet():
    """A woven rug with a pattern of diamonds, 2.1 by 1.4 metres."""
    return [Rug()]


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


def fluff(P, N):
    return mix((0.90, 0.88, 0.86), (1.0, 0.995, 0.97), 0.5 + 0.5 * noise(P, 0.03, 4) + N[:, 1] * 0.3)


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
    out.append(piece(union(*[boll((-0.42 + 0.09 * np.cos(i * 1.3), 0.21 + 0.03 * (i % 2), -0.02 + 0.09 * np.sin(i * 1.3)), 0.072, facing(0.5, i * 1.3 + 1.57), i) for i in range(5)]), (-0.62, 0.10, -0.22), (-0.22, 0.34, 0.18), 700, fluff, 1.0, voxel=0.008, sharp=None))
    return out


def loom_beater():
    """The comb that swings to and fro and packs the threads tight. It hangs from (0, 0, 0)."""
    oak = (0.72, 0.52, 0.32)
    teeth = lambda P: np.maximum(np.maximum(np.abs(np.mod(P[:, 0] / 0.030, 1.0) - 0.5) * 0.030 - 0.0045, np.abs(P[:, 2]) - 0.006), np.maximum(np.abs(P[:, 0]) - 0.58, np.abs(P[:, 1] + 0.42) - 0.07)) * 0.8
    return [plank((-0.63, -0.25, 0), (0.026, 0.27, 0.022), 71, oak), plank((0.63, -0.25, 0), (0.026, 0.27, 0.022), 72, oak),
            plank((0, -0.345, 0), (0.66, 0.026, 0.024), 73, oak), plank((0, -0.50, 0), (0.66, 0.030, 0.026), 74, oak),
            piece(teeth, (-0.62, -0.50, -0.02), (0.62, -0.34, 0.02), 900, flat((0.86, 0.72, 0.48), 2), 0.7, voxel=0.0055, sharp=0.8)]


ALL = [herb_plant, herb, potion, bandage, bandage_roll, wrap, leaping_fish, leather, tanning_rack, tanning_hide, cauldron, carpet, cotton, cotton_plant, cotton_bolls, linen, loom, loom_beater]

if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for make in ALL:
        if want and make.__name__ not in want:
            continue
        clear()
        ob = join([p.build(material(p.rough, p.metal)) for p in make()], make.__name__)
        export(os.path.join(OUT, make.__name__ + ".glb"))
        print("MADE", make.__name__, len(ob.data.polygons), "triangles")
