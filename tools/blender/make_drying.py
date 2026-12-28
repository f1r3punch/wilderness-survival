"""The drying rack, what hangs on it, dried herbs and meat, and the robin that likes to sit on it, as models/<name>.glb.
Run:  blender -b --factory-startup -P tools/blender/make_drying.py [-- drying_rack robin_body]
then: godot --path . --headless --import"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_kitchen import *

BARK = (0.55, 0.37, 0.22)
TOP = 1.56      # how high the upper pole is; what hangs from it is the game's (scripts/drying_works.gd)
LOW = (0.94, 0.235)  # height of the lower pole, and how far it is to the front


def drying_rack():
    """Two pairs of crossed poles with a long one on top and a lower one in front, tied with rope. It faces z."""
    out = []; knots = []
    def pole(a, b, r, seed, base=BARK, tris=260):
        rod = limb(a, b, r, r * 0.86); a_, b_ = V(*a), V(*b); pad = r + 0.03
        return Part(lambda P: rod(P) + noise(P, 0.10, seed) * 0.005, np.minimum(a_, b_) - pad, np.maximum(a_, b_) + pad, 0.0105, tris, wood(base, seed, True), 0.85, name="pole", shade=0.04)
    for i, x in enumerate((-0.74, 0.74)):
        s = np.sign(x)
        out.append(pole((x + 0.05 * s, 0.0, 0.43), (x - 0.02 * s, TOP + 0.17, -0.055), 0.038, 3 + i))
        out.append(pole((x + 0.03 * s, 0.0, -0.43), (x + 0.03 * s, TOP + 0.15, 0.055), 0.036, 5 + i, DARK))
        out.append(pole((x, 0.30, 0.40), (x, 0.30, -0.40), 0.024, 9 + i, BARK, 150))
        for t in (0.75, -0.75):
            knots.append(turned(ring((x, TOP - 0.022, 0), 0, 0.062, 0.0085), rz(t), (x, TOP - 0.022, 0)))
            knots.append(turned(ring((x + 0.013, TOP - 0.022, 0), 0, 0.062, 0.0085), rz(t), (x, TOP - 0.022, 0)))
            knots.append(turned(ring((x, LOW[0], LOW[1] - 0.03), 0, 0.058, 0.0080), rz(t), (x, LOW[0], LOW[1] - 0.03)))
    out.append(pole((-0.90, TOP + 0.005, 0.0), (0.90, TOP - 0.005, 0.0), 0.032, 1, (0.62, 0.43, 0.26), 320))
    out.append(pole((-0.86, LOW[0], LOW[1]), (0.86, LOW[0] - 0.008, LOW[1]), 0.027, 2, (0.62, 0.43, 0.26), 300))
    out.append(piece(union(*knots), (-0.84, LOW[0] - 0.12, -0.12), (0.84, TOP + 0.12, 0.34), 1500, flat(ROPE, 3), 0.95, voxel=0.0068, sharp=None))
    # A twig left on, with two leaves; a flat stone against a foot, and grass.
    out.append(piece(union(leaf((0.90, TOP, 0.0), 1.4, 0.7, 0.13, 0.030, 0.006, 0.3), leaf((0.89, TOP, 0.01), 0.4, 0.4, 0.11, 0.026, 0.006, 0.4)), (0.84, TOP - 0.06, -0.06), (1.05, TOP + 0.14, 0.16), 160, greens(GREEN, 4), 0.9, voxel=0.006, sharp=0.9))
    rock = ball((-0.80, 0.03, 0.40), (0.11, 0.060, 0.085))
    out.append(Part(lambda P: rock(P) + noise(P, 0.09, 6) * 0.012, (-0.94, -0.02, 0.28), (-0.66, 0.12, 0.52), 0.0115, 90, stone((0.58, 0.55, 0.52), 6), 0.92, name="stone", sharp=0.7))
    tufts = [leaf((0.80 + 0.018 * (i % 3), 0.0, -0.40 + 0.012 * (i % 4)), 0.8 * i, 1.05 + 0.1 * (i % 2), 0.16 - 0.012 * (i % 4), 0.013, 0.005, 0.25) for i in range(8)]
    out.append(piece(union(*tufts), (0.66, -0.01, -0.54), (0.98, 0.19, -0.24), 420, greens((0.42, 0.60, 0.22), 8), 0.9, voxel=0.0075, sharp=0.9))
    return out


def _strip(P, long, wide, seed):
    """A long slice of meat with a wavy edge, hanging from y 0, a little curled."""
    t = np.clip(-P[:, 1] / long, 0, 1)
    x = P[:, 0] - 0.010 * np.sin(t * 5.0 + seed); z = P[:, 2] - 0.014 * np.sin(t * 4.0 + seed * 2.0)
    w = wide * (0.78 + 0.34 * np.sin(np.pi * np.clip(t * 0.85 + 0.12, 0, 1))) + 0.006 * np.sin(P[:, 1] * 70 + seed)
    return np.maximum(np.maximum(np.abs(x) - w, np.abs(z) - 0.013 + 0.004 * np.sin(P[:, 0] * 90 + P[:, 1] * 40)), np.maximum(-P[:, 1] - long, P[:, 1] - 0.0)) * 0.75


def _flesh(low, high, fat, seed):
    def paint(P, N):
        c = mix(low, high, 0.5 + 0.5 * noise(P, 0.035, seed))
        line = np.abs(np.sin(P[:, 0] * 62 + noise(P, 0.07, seed + 3) * 2.6 + P[:, 1] * 9))
        return mix(c, fat, step(0.20, 0.05, line) * 0.75)
    return paint


def rack_meat():
    """A slice of raw meat folded over the pole: the pole goes through (0, 0, 0). The game turns it brown as it dries."""
    front = lambda P: _strip(P - V(0, 0, 0.036), 0.34, 0.060, 1)
    back = lambda P: _strip(P - V(0, 0, -0.036), 0.23, 0.056, 2)
    over = lambda P: np.maximum(np.maximum(np.abs(np.hypot(P[:, 1], P[:, 2]) - 0.037) - 0.011, np.abs(P[:, 0]) - 0.050), -0.012 - P[:, 1])
    return [piece(blend(0.010, front, back, over), (-0.09, -0.37, -0.08), (0.09, 0.06, 0.08), 760, _flesh((0.66, 0.12, 0.13), (0.86, 0.27, 0.24), (1.0, 0.76, 0.66), 2), 0.5, voxel=0.0052, sharp=0.8, shade=0.02)]


def dried_meat():
    """Three strips of jerky, tied in the middle."""
    out = []
    for i, (x, z, a) in enumerate(((-0.040, 0.0, 0.16), (0.004, 0.026, -0.05), (0.045, -0.002, -0.20))):
        f = turned(lambda P, i=i: _strip(P - V(0, 0.155 - 0.02 * i, 0), 0.31 - 0.03 * i, 0.034, i * 2 + 1), rz(a))
        out.append(piece(moved(f, (x, 0, z)), (x - 0.13, -0.20, z - 0.05), (x + 0.13, 0.20, z + 0.05), 420, _flesh((0.27, 0.095, 0.055), (0.48, 0.19, 0.10), (0.68, 0.40, 0.24), 4 + i), 0.55, voxel=0.0045, sharp=0.8, shade=0.02))
    band = lambda P: np.maximum(np.abs(np.hypot(P[:, 0] / 0.090, (P[:, 2] - 0.010) / 0.046) - 1.0) * 0.046 - 0.0055, np.abs(P[:, 1] + 0.005) - 0.013 - 0.002 * np.sin(P[:, 0] * 160))
    out.append(piece(band, (-0.11, -0.04, -0.06), (0.11, 0.03, 0.08), 360, flat(ROPE, 3), 0.95, voxel=0.0045, sharp=None))
    out.append(piece(union(path(curve([(0.01, -0.005, 0.058), (0.05, -0.05, 0.075), (0.045, -0.09, 0.066)], 5), 0.0050), path(curve([(0.0, -0.005, 0.058), (-0.03, -0.045, 0.076), (-0.022, -0.08, 0.068)], 5), 0.0050)), (-0.05, -0.11, 0.04), (0.07, 0.01, 0.09), 160, flat(ROPE, 3), 0.95, voxel=0.0045, sharp=None))
    return out


def dried_herb():
    """The same bunch as a fresh herb, but dry: straw coloured stems, curled leaves and dusky flowers."""
    heads = [(-0.055, 0.19, 0.02), (0.05, 0.215, 0.0), (0.0, 0.16, 0.06)]
    stems = [path(curve([(-h[0] * 0.6, -0.17, -h[2] * 0.4), (0, -0.02, 0), h], 5), 0.0062) for h in heads]
    leaves = [leaf((0, -0.01 + 0.03 * (i % 3), 0), i * 1.05, 0.95, 0.15, 0.024, 0.0055, 0.85) for i in range(6)]
    made = [flower(h, 0.86, 9) for h in heads]
    def faded(P, N):
        return mix((0.50, 0.24, 0.36), (0.74, 0.46, 0.55), 0.5 + 0.5 * noise(P, 0.03, 5))
    def seedy(P, N):
        return mix((0.36, 0.20, 0.09), (0.62, 0.38, 0.16), 0.5 + 0.5 * noise(P, 0.008, 6))
    return [piece(union(*stems, *leaves), (-0.19, -0.20, -0.19), (0.19, 0.24, 0.19), 1100, greens((0.58, 0.55, 0.27), 4), 0.95, voxel=0.0045, sharp=0.9),
            piece(union(*[m[0] for m in made]), (-0.17, 0.06, -0.12), (0.17, 0.26, 0.18), 1000, faded, 0.9, voxel=0.0042, sharp=0.9),
            piece(union(*[m[1] for m in made]), (-0.12, 0.10, -0.05), (0.12, 0.28, 0.11), 260, seedy, 0.9, voxel=0.004, sharp=None),
            lashing(-0.045, -0.012, 0.018, 0.0055, tris=450)]


BROWN = (0.50, 0.37, 0.24); BREAST = (0.93, 0.37, 0.12); WHITE = (0.96, 0.93, 0.86)


def robin_body():
    """Round and proud, looking along z, feet at y 0. The head, wings and legs are models of their own."""
    trunk = blend(0.035, ball((0, 0.112, 0.004), (0.070, 0.070, 0.086)), ball((0, 0.150, 0.036), (0.050, 0.046, 0.046)), ball((0, 0.120, -0.070), (0.034, 0.030, 0.046)))
    def paint(P, N):
        c = mix(np.array(BROWN) * 0.85, np.array(BROWN) * 1.15, 0.5 + 0.5 * noise(P, 0.02, 3))
        under = step(0.012, -0.018, P[:, 1] - 0.112 + (P[:, 2]) * -0.30)
        c = mix(c, WHITE, under)
        d = np.linalg.norm((P - V(0, 0.142, 0.070)) / V(0.060, 0.056, 0.060), axis=1)
        return mix(c, mix(np.array(BREAST) * 0.88, np.array(BREAST) * 1.1, 0.5 + 0.5 * noise(P, 0.015, 5)), step(1.04, 0.92, d + noise(P, 0.02, 7) * 0.05))
    tail = turned(box((0, 0.128, -0.142), (0.020, 0.0055, 0.056), 0.005), rx(-0.20), (0, 0.128, -0.09))
    return [piece(trunk, (-0.09, 0.02, -0.14), (0.09, 0.22, 0.12), 900, paint, 0.9, voxel=0.0050, sharp=None, shade=0.02),
            piece(tail, (-0.03, 0.09, -0.22), (0.03, 0.19, -0.07), 130, flat((0.40, 0.29, 0.19), 2, 0.2), 0.9, voxel=0.0045, sharp=0.8)]


def robin_head():
    """Turns about (0, 0, 0), which is the neck."""
    skull = blend(0.02, ball((0, 0.046, 0.022), (0.056, 0.053, 0.055)), ball((0, 0.010, 0.010), (0.044, 0.030, 0.040)))
    def paint(P, N):
        c = mix(np.array(BROWN) * 0.88, np.array(BROWN) * 1.15, 0.5 + 0.5 * noise(P, 0.02, 3))
        d = np.linalg.norm((P - V(0, 0.022, 0.066)) / V(0.053, 0.046, 0.050), axis=1)
        return mix(c, mix(np.array(BREAST) * 0.9, np.array(BREAST) * 1.1, 0.5 + 0.5 * noise(P, 0.015, 5)), step(1.06, 0.94, d))
    beak = limb((0, 0.040, 0.070), (0, 0.035, 0.108), 0.0100, 0.0026)
    eyes = mirror(ball((0.0375, 0.055, 0.056), 0.0115)); glint = mirror(ball((0.0425, 0.0600, 0.0655), 0.0040))
    return [piece(skull, (-0.07, -0.03, -0.045), (0.07, 0.11, 0.09), 760, paint, 0.9, voxel=0.0046, sharp=None, shade=0.015),
            piece(beak, (-0.02, 0.02, 0.05), (0.02, 0.06, 0.12), 110, flat((0.26, 0.20, 0.17), 2), 0.6, voxel=0.0028, sharp=None),
            piece(eyes, (-0.055, 0.04, 0.04), (0.055, 0.07, 0.072), 260, flat((0.05, 0.035, 0.035), 1, 0.05), 0.15, voxel=0.0026, sharp=None, shade=0.004),
            piece(glint, (-0.05, 0.053, 0.058), (0.05, 0.067, 0.073), 90, flat((1, 1, 1), 1, 0.0), 0.3, voxel=0.0016, sharp=None, shade=0.002)]


def _wing(s):
    """Folded flat along the body; it hangs from its shoulder at (0, 0, 0) and reaches out sideways."""
    lobes = blend(0.012, ball((s * 0.040, 0, -0.006), (0.050, 0.0085, 0.036)), ball((s * 0.085, 0, -0.022), (0.052, 0.0065, 0.030)), ball((s * 0.118, 0, -0.036), (0.038, 0.0055, 0.018)))
    def paint(P, N):
        c = mix(np.array(BROWN) * 0.80, np.array(BROWN) * 1.08, 0.5 + 0.5 * np.sin(P[:, 0] * 190 + P[:, 2] * 60))
        return mix(c, (0.80, 0.68, 0.50), step(0.004, 0.0, np.abs(np.abs(P[:, 0]) - 0.068)) * 0.6)
    lo, hi = min(0, s * 0.17) - 0.015, max(0, s * 0.17) + 0.015
    return [piece(lobes, (lo, -0.02, -0.07), (hi, 0.02, 0.05), 260, paint, 0.9, voxel=0.0042, sharp=None, shade=0.01)]


def robin_wing_left(): return _wing(1)
def robin_wing_right(): return _wing(-1)


def robin_legs():
    legs = []
    for s in (-1, 1):
        legs.append(path([(s * 0.026, 0.062, 0.0), (s * 0.027, 0.034, -0.010), (s * 0.028, 0.004, 0.004)], 0.0042))
        for a in (-0.5, 0.0, 0.5, 3.14):
            legs.append(limb((s * 0.028, 0.004, 0.004), (s * 0.028 + np.sin(a) * 0.022, 0.003, 0.004 + np.cos(a) * 0.024), 0.0036, 0.0026))
    return [piece(union(*legs), (-0.06, -0.004, -0.035), (0.06, 0.07, 0.04), 420, flat((0.42, 0.27, 0.18), 2), 0.7, voxel=0.0026, sharp=None, shade=0.006)]


ALL = [drying_rack, rack_meat, dried_meat, dried_herb, robin_body, robin_head, robin_wing_left, robin_wing_right, robin_legs]

if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for make in ALL:
        if want and make.__name__ not in want:
            continue
        clear()
        ob = join([p.build(material(p.rough, p.metal)) for p in make()], make.__name__)
        export(os.path.join(OUT, make.__name__ + ".glb"))
        print("MADE", make.__name__, len(ob.data.polygons), "triangles")
