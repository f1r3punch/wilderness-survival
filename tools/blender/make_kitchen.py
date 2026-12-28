"""The stove and what is cooked on it, the compost bin, the larder and the ice skates, as models/<name>.glb.
Run:  blender -b --factory-startup -P tools/blender/make_kitchen.py [-- stove stove_door]
then: godot --path . --headless --import"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_items import *

CAST = (0.20, 0.21, 0.24); OAK = (0.62, 0.42, 0.25); CLAY = (0.68, 0.40, 0.26); CREAM = (0.90, 0.83, 0.68)
FIRE = (-0.31, 0.27, 0.175, 0.17)   # the hole for the fire: middle x and y, half its width and height
OVEN = (0.28, 0.45, 0.250, 0.165)   # and the oven's


def iron(seed=0, base=CAST, rust=0.4):
    def paint(P, N):
        c = mix(np.array(base) * 0.85, np.array(base) * 1.45, 0.5 + 0.5 * noise(P, 0.06, seed))
        return mix(c, (0.42, 0.25, 0.15), step(0.40, 0.95, noise(P, 0.09, seed + 4)) * rust)
    return paint


def _hole(h, deep=0.75):
    """An opening with a rounded top, in the front."""
    x, y, w, t = h
    return lambda P: np.maximum(np.maximum(np.hypot(np.maximum(np.abs(P[:, 0] - x) - w + 0.09, 0), np.maximum(np.abs(P[:, 1] - y) - t + 0.09, 0)) - 0.09, 0.45 - deep - P[:, 2]), -1.0)


def _cobbles(out, rows, high, y0, span, wide, place, seed, tris=70, cut=None):
    """Rows of field stones. place(along, y) gives the middle of each and its half size."""
    rnd = np.random.default_rng(seed)
    for r in range(rows):
        x = span[0]; y = y0 + high * (r + 0.5)
        while x < span[1] - 0.02:
            w = min(wide * rnd.uniform(0.75, 1.3), span[1] - x)
            if span[1] - x - w < wide * 0.45:
                w = span[1] - x
            c, half = place(x + w / 2, y, w / 2 - 0.007, high / 2 - 0.007); k = int(rnd.integers(1000)); x += w
            f = box(c, half, 0.036); lump = lambda P, f=f, k=k: f(P) + noise(P, 0.11, k) * 0.010
            if cut is not None:
                probe = np.array([[c[0] + a * half[0] * 0.98, c[1] + b * half[1] * 0.98, 0.45] for a in np.linspace(-1, 1, 7) for b in np.linspace(-1, 1, 7)], np.float32)
                if (cut(probe) > 0.03).mean() < 0.12:
                    continue
                lump = carve(lump, cut, 0.012)
            base = [STONE, (0.62, 0.58, 0.53), (0.49, 0.47, 0.47), (0.58, 0.52, 0.46)][int(rnd.integers(4))]
            out.append(Part(lump, V(*c) - V(*half) - 0.03, V(*c) + V(*half) + 0.03, 0.0125, tris, stone(base, k), 0.92, name="stone", sharp=0.7, shade=0.05))


def stove():
    """A stone hearth with a fire on the left, an oven on the right, an iron top and a chimney. It faces z. The oven's door,
    the lid of the pot, the flames and the steam are the game's."""
    out = []; holes = union(_hole(FIRE), _hole(OVEN, 0.62))
    core = carve(box((0, 0.42, -0.02), (0.60, 0.42, 0.37), 0.02), holes, 0.01)
    def soot(P, N):
        c = mix((0.34, 0.30, 0.28), (0.43, 0.38, 0.35), 0.5 + 0.5 * noise(P, 0.05, 2))
        return mix(c, (0.07, 0.055, 0.05), step(0.375, 0.345, P[:, 2]) * (np.abs(P[:, 0]) < 0.57) * (P[:, 2] > -0.36) * (P[:, 1] < 0.8))
    out.append(piece(core, (-0.64, -0.02, -0.43), (0.64, 0.88, 0.39), 1100, soot, 0.95, voxel=0.0125, sharp=0.7, shade=0.05))
    _cobbles(out, 4, 0.207, 0.0, (-0.66, 0.66), 0.235, lambda a, y, w, h: ((a, y, 0.375), (w, h, 0.065)), 5, 110, holes)
    for s in (-1, 1):
        _cobbles(out, 4, 0.207, 0.0, (-0.40, 0.31), 0.24, lambda a, y, w, h: ((s * 0.615, y, a), (0.060, h, w)), 8 + s, 60)
    _cobbles(out, 4, 0.207, 0.0, (-0.66, 0.66), 0.33, lambda a, y, w, h: ((a, y, -0.40), (w, h, 0.055)), 12, 44)
    # A hearth stone before the fire, and a thick iron top with two round plates.
    f = box((-0.31, 0.028, 0.53), (0.27, 0.030, 0.13), 0.022)
    out.append(Part(lambda P: f(P) + noise(P, 0.13, 6) * 0.007, (-0.61, -0.02, 0.37), (-0.01, 0.09, 0.69), 0.011, 110, stone((0.55, 0.52, 0.50), 6), 0.92, name="stone", sharp=0.7))
    top = blend(0.006, box((0, 0.852, 0.015), (0.695, 0.030, 0.435), 0.014), limb((-0.66, 0.846, 0.452), (0.66, 0.846, 0.452), 0.016, 0.016))
    plates = union(ring((-0.33, 0.884, 0.12), 1, 0.165, 0.007), ring((0.27, 0.884, 0.12), 1, 0.150, 0.007), ring((0.27, 0.884, 0.12), 1, 0.070, 0.005))
    out.append(piece(union(top, plates), (-0.74, 0.79, -0.45), (0.74, 0.91, 0.50), 1300, iron(3), 0.45, 0.45, voxel=0.0085, sharp=0.7))
    # A frame of iron round the oven's mouth, and bars across the foot of the fire.
    x, y, w, t = OVEN
    frame = lambda P: np.maximum(np.abs(_hole((x, y, w + 0.018, t + 0.018))(P)) - 0.020, np.abs(P[:, 2] - 0.437) - 0.022)
    out.append(piece(frame, (x - w - 0.07, y - t - 0.07, 0.40), (x + w + 0.07, y + t + 0.07, 0.47), 700, iron(7), 0.5, 0.45, voxel=0.0075, sharp=0.7))
    fx, fy, fw, ft = FIRE
    bars = union(limb((fx - fw - 0.02, 0.165, 0.42), (fx + fw + 0.02, 0.165, 0.42), 0.011, 0.011), *[limb((fx + k * 0.075, 0.075, 0.42), (fx + k * 0.075, 0.185, 0.42), 0.009, 0.007) for k in (-2, -1, 0, 1, 2)])
    out.append(piece(bars, (fx - 0.22, 0.05, 0.39), (fx + 0.22, 0.21, 0.45), 480, iron(9), 0.5, 0.45, voxel=0.0062, sharp=None))
    for i in range(3):
        v = [(-0.13, 0.02, 0.05), (-0.12, 0.05, -0.06), (-0.10, 0.10, 0.0)][i]
        rod = limb((fx + v[0], 0.10 + v[1], 0.20 + v[2]), (fx - v[0], 0.10 + v[1] * 1.3, 0.20 - v[2]), 0.034, 0.030)
        out.append(Part(rod, (fx - 0.19, 0.05, 0.05), (fx + 0.19, 0.30, 0.36), 0.0095, 130, lambda P, N: mix((0.37, 0.23, 0.13), (0.10, 0.07, 0.06), 0.5 + 0.5 * noise(P, 0.07, 3)), 0.9, name="log"))
    # The chimney: it narrows as it climbs, with a cap of flat stones.
    out.append(piece(lambda P: np.maximum(box((0, 1.40, -0.285), (0.27, 0.56, 0.115), 0.01)(P), np.abs(P[:, 0]) - np.interp(P[:, 1], [0.88, 1.25, 1.96], [0.32, 0.215, 0.175])), (-0.35, 0.82, -0.42), (0.35, 1.99, -0.15), 200, flat((0.38, 0.34, 0.32), 2), 0.95, voxel=0.016))
    for r in range(6):
        w = float(np.interp(0.965 + 0.17 * r, [0.88, 1.25, 1.96], [0.375, 0.265, 0.215]))
        _cobbles(out, 1, 0.170, 0.880 + 0.170 * r, (-w, w), 0.205 if r % 2 else 0.24, lambda a, y, ww, h: ((a, y, -0.185), (ww, h, 0.052)), 30 + r, 66)
        for s in (-1, 1):
            _cobbles(out, 1, 0.170, 0.880 + 0.170 * r, (-0.40, -0.15), 0.25, lambda a, y, ww, h: ((s * (w - 0.03), y, a), (0.050, h, ww)), 50 + r * 2 + s, 44)
        _cobbles(out, 1, 0.170, 0.880 + 0.170 * r, (-w, w), 0.30, lambda a, y, ww, h: ((a, y, -0.385), (ww, h, 0.045)), 70 + r, 36)
    cap = carve(box((0, 1.925, -0.285), (0.275, 0.038, 0.185), 0.022), box((0, 1.98, -0.285), (0.12, 0.05, 0.055), 0.02))
    out.append(piece(lambda P: cap(P) + noise(P, 0.12, 4) * 0.008, (-0.32, 1.86, -0.50), (0.32, 1.99, -0.07), 320, lambda P, N: mix(stone((0.52, 0.49, 0.47), 4)(P, N), (0.06, 0.05, 0.05), (box((0, 1.98, -0.285), (0.135, 0.09, 0.07), 0.02)(P) < 0) * 1.0), 0.92, voxel=0.0115, sharp=0.7))
    # An oak shelf on the chimney with two jars, a ladle and a bunch of herbs hanging under it.
    out.append(plank((0, 1.36, -0.105), (0.36, 0.026, 0.075), 41, OAK))
    for x0, h, c in ((-0.23, 0.115, CLAY), (-0.09, 0.085, (0.52, 0.56, 0.55))):
        jar = blend(0.012, ball((x0, 1.386 + h * 0.45, -0.105), (0.050, h * 0.52, 0.050)), limb((x0, 1.39, -0.105), (x0, 1.386 + h, -0.105), 0.030, 0.030))
        out.append(piece(union(jar, ball((x0, 1.392 + h, -0.105), (0.040, 0.016, 0.040))), (x0 - 0.07, 1.37, -0.18), (x0 + 0.07, 1.42 + h, -0.03), 220, lambda P, N, h=h, c=c: mix(flat(c, 3)(P, N), CREAM, step(h + 1.372, h + 1.380, P[:, 1])), 0.6, voxel=0.0062, sharp=None))
    ladle = union(limb((0.20, 1.325, -0.10), (0.205, 1.115, -0.095), 0.0085, 0.0085), carve(ball((0.207, 1.085, -0.075), (0.045, 0.036, 0.042)), ball((0.207, 1.105, -0.062), (0.037, 0.030, 0.034))))
    out.append(piece(ladle, (0.14, 1.03, -0.13), (0.27, 1.35, -0.02), 320, iron(5, (0.45, 0.46, 0.50), 0.0), 0.4, 0.6, voxel=0.0055, sharp=None))
    bunch = union(*[leaf((-0.20, 1.315, -0.095), i * 1.05, -1.25 + 0.10 * (i % 2), 0.19, 0.022, 0.0055) for i in range(6)])
    out.append(piece(bunch, (-0.30, 1.09, -0.19), (-0.10, 1.34, 0.0), 420, greens((0.36, 0.52, 0.24), 5), 0.85, voxel=0.0058, sharp=0.9))
    # A pot with soup in it on the left and a pan on the right.
    c = V(-0.33, 0.985, 0.12)
    def pot(P):
        p = P - c; r = np.hypot(p[:, 0], p[:, 2])
        wall = np.maximum(np.abs(r - np.interp(p[:, 1], [-0.09, -0.05, 0.10], [0.115, 0.140, 0.143])) - 0.008, np.abs(p[:, 1]) - 0.095)
        foot = np.maximum(r - 0.125, np.abs(p[:, 1] + 0.085) - 0.010)
        return np.minimum(np.minimum(wall, foot), np.hypot(r - 0.147, p[:, 1] - 0.094) - 0.011) * 0.85
    ears = union(ring((c[0] - 0.158, c[1] + 0.055, c[2]), 1, 0.030, 0.0085), ring((c[0] + 0.158, c[1] + 0.055, c[2]), 1, 0.030, 0.0085))
    soup = lambda P: np.maximum(np.hypot(P[:, 0] - c[0], P[:, 2] - c[2]) - 0.140, np.abs(P[:, 1] - c[1] - 0.045) - 0.006)
    out.append(piece(union(pot, ears), c - V(0.21, 0.11, 0.18), c + V(0.21, 0.12, 0.18), 1100, iron(11, (0.24, 0.25, 0.28), 0.2), 0.42, 0.5, voxel=0.0068, sharp=0.8))
    out.append(piece(soup, c - V(0.15, 0.0, 0.15), c + V(0.15, 0.07, 0.15), 100, flat((0.74, 0.42, 0.17), 3, 0.2), 0.3, voxel=0.0095))
    q = V(0.27, 0.905, 0.12)
    pan = lambda P: np.maximum(np.maximum(np.hypot(P[:, 0] - q[0], P[:, 2] - q[2]) - np.interp(P[:, 1] - q[1], [-0.02, 0.03], [0.115, 0.135]), np.abs(P[:, 1] - q[1]) - 0.024), 0.012 - np.maximum(np.hypot(P[:, 0] - q[0], P[:, 2] - q[2]) - np.interp(P[:, 1] - q[1], [-0.02, 0.03], [0.100, 0.122]) + 0.012, q[1] - 0.006 - P[:, 1])) * 0.85
    out.append(piece(union(pan, limb((0.36, 0.915, 0.20), (0.50, 0.935, 0.335), 0.013, 0.015)), (0.11, 0.87, -0.04), (0.54, 0.965, 0.38), 700, iron(13, (0.17, 0.17, 0.19), 0.1), 0.42, 0.5, voxel=0.0062, sharp=0.8))
    return out


def stove_door():
    """The oven's door. It hangs from (0, 0, 0), its foot, and falls open toward z."""
    x, y, w, t = OVEN
    plate = lambda P: np.maximum(np.hypot(np.maximum(np.abs(P[:, 0]) - w + 0.075, 0), np.maximum(np.abs(P[:, 1] - t) - t + 0.075, 0)) - 0.075 - 0.008, np.abs(P[:, 2]) - 0.013)
    rim = lambda P: np.maximum(np.abs(np.hypot(np.maximum(np.abs(P[:, 0]) - w + 0.075, 0), np.maximum(np.abs(P[:, 1] - t) - t + 0.075, 0)) - 0.060) - 0.010, np.abs(P[:, 2] - 0.012) - 0.009)
    # A little pine tree raised on it, for looks.
    tree = lambda P: np.maximum(union(*[lambda P, k=k: np.maximum(np.abs(P[:, 0]) - (0.075 - k * 0.012) * np.clip((0.115 + k * 0.045 + 0.075 - P[:, 1]) / 0.075, 0, 1), np.maximum(0.115 + k * 0.045 - P[:, 1], P[:, 1] - 0.190 - k * 0.045)) for k in range(3)], lambda P: np.maximum(np.abs(P[:, 0]) - 0.011, np.abs(P[:, 1] - 0.10) - 0.025))(P), np.abs(P[:, 2] - 0.014) - 0.007) * 0.7
    handle = union(limb((-0.10, 0.285, 0.050), (0.10, 0.285, 0.050), 0.014, 0.014), limb((-0.08, 0.285, 0.0), (-0.08, 0.285, 0.05), 0.008, 0.008), limb((0.08, 0.285, 0.0), (0.08, 0.285, 0.05), 0.008, 0.008))
    return [piece(union(plate, rim), (-0.28, -0.03, -0.03), (0.28, 0.36, 0.035), 700, iron(21), 0.45, 0.45, voxel=0.0065, sharp=0.7),
            piece(tree, (-0.10, 0.06, 0.0), (0.10, 0.30, 0.035), 260, iron(22, (0.45, 0.43, 0.42), 0.2), 0.45, 0.5, voxel=0.0045, sharp=0.6),
            piece(handle, (-0.13, 0.25, -0.01), (0.13, 0.32, 0.08), 280, lambda P, N: mix(np.array(OAK), np.array(CAST), step(0.04, 0.03, P[:, 2])), 0.6, voxel=0.0055, sharp=None)]


def stove_lid():
    """The lid of the pot, from the middle of its rim. It rattles while something cooks."""
    dome = lambda P: np.maximum(np.maximum(ball((0, -0.10, 0), (0.205, 0.150, 0.205))(P), -0.004 - P[:, 1]), np.hypot(P[:, 0], P[:, 2]) - 0.153)
    knob = union(limb((0, 0.04, 0), (0, 0.068, 0), 0.010, 0.010), ball((0, 0.080, 0), (0.024, 0.016, 0.024)))
    return [piece(union(dome, ring((0, 0, 0), 1, 0.150, 0.007)), (-0.17, -0.02, -0.17), (0.17, 0.065, 0.17), 480, iron(25, (0.24, 0.25, 0.28), 0.1), 0.42, 0.5, voxel=0.0068, sharp=0.8),
            piece(knob, (-0.04, 0.035, -0.04), (0.04, 0.11, 0.04), 150, flat(OAK, 2), 0.7, voxel=0.005, sharp=None)]


def compost_bin():
    """A crate of rough slats with gaps to let the air in, open at the top. What rots in it is a heap of its own."""
    out = []; grey = (0.52, 0.39, 0.27); n = 0
    for x in (-0.50, 0.50):
        for z in (-0.40, 0.40):
            out.append(plank((x, 0.43, z), (0.045, 0.43, 0.045), 100 + n, (0.38, 0.27, 0.18))); n += 1
    for r in range(5):
        y = 0.105 + r * 0.150; h = 0.056
        if r < 4:  # the front is lower, to reach in
            out.append(plank((0.004 * (-1) ** r, y, 0.455), (0.54, h, 0.017), 110 + n, grey, rz(0.012 * (-1) ** r))); n += 1
        out.append(plank((0, y, -0.455), (0.54, h, 0.017), 110 + n, grey, rz(-0.010 * (-1) ** r))); n += 1
        for s in (-1, 1):
            out.append(plank((s * 0.555, y, 0), (0.017, h, 0.45), 110 + n, (0.56, 0.42, 0.29) if r % 2 else grey, rx(0.010 * s * (-1) ** r))); n += 1
    out.append(piece(union(*[ball((x, 0.105 + r * 0.15, 0.473), (0.011, 0.011, 0.006)) for x in (-0.50, 0.50) for r in range(4)]), (-0.53, 0.07, 0.46), (0.53, 0.58, 0.485), 260, iron(3), 0.5, 0.4, voxel=0.0055, sharp=None))
    # A fork leaning in the corner and a tuft of grass at its foot.
    fork = union(limb((0.40, 0.25, -0.30), (0.62, 1.16, -0.50), 0.0165, 0.0155))
    out.append(piece(fork, (0.36, 0.2, -0.55), (0.66, 1.20, -0.26), 200, flat((0.68, 0.49, 0.30), 4, 0.2), 0.85, voxel=0.0085))
    out.append(piece(limb((0.565, 1.17, -0.50), (0.68, 1.15, -0.505), 0.017, 0.017), (0.53, 1.12, -0.54), (0.71, 1.20, -0.47), 90, flat((0.60, 0.42, 0.25), 4, 0.2), 0.85, voxel=0.0075))
    tufts = [leaf((-0.52 + 0.03 * i, 0.0, 0.50 + 0.012 * (i % 3)), 0.6 * i - 1.5, 1.05 + 0.1 * (i % 2), 0.17 - 0.012 * (i % 4), 0.014, 0.005, 0.25) for i in range(7)]
    out.append(piece(union(*tufts), (-0.70, -0.01, 0.42), (-0.16, 0.20, 0.68), 420, greens((0.42, 0.60, 0.22), 8), 0.9, voxel=0.0075, sharp=0.9))
    return out


def compost_heap():
    """What is in the bin: dark earth, leaves and peel. Its foot is at y 0 and the game lifts it as it fills."""
    mound = lambda P: np.maximum(np.maximum(ball((0, -0.12, 0), (0.80, 0.27, 0.66))(P) + noise(P, 0.14, 2) * 0.022 + noise(P, 0.05, 3) * 0.008, box((0, 0, 0), (0.525, 0.3, 0.425), 0.03)(P)), -0.10 - P[:, 1])
    def earth(P, N):
        c = mix((0.17, 0.105, 0.065), (0.33, 0.22, 0.13), 0.5 + 0.5 * noise(P, 0.05, 5))
        return mix(c, (0.38, 0.37, 0.16), step(0.5, 1.0, noise(P, 0.08, 9)) * 0.5)
    out = [piece(mound, (-0.55, -0.11, -0.45), (0.55, 0.19, 0.45), 1500, earth, 1.0, voxel=0.0135, sharp=0.8, shade=0.05)]
    rnd = np.random.default_rng(4); high = lambda x, z: -0.12 + 0.27 * np.sqrt(max(1 - (x / 0.80) ** 2 - (z / 0.66) ** 2, 0))
    greeny, browny = [], []
    for i in range(16):
        x, z = rnd.uniform(-0.42, 0.42), rnd.uniform(-0.33, 0.33)
        (greeny if i % 2 else browny).append(leaf((x, high(x, z) + 0.012, z), rnd.uniform(0, 6), rnd.uniform(0.05, 0.4), 0.13, 0.030, 0.0065, 0.3))
    out.append(piece(union(*greeny), (-0.6, 0.0, -0.5), (0.6, 0.26, 0.5), 520, greens((0.45, 0.55, 0.20), 2), 0.9, voxel=0.0085, sharp=0.9))
    out.append(piece(union(*browny), (-0.6, 0.0, -0.5), (0.6, 0.26, 0.5), 520, greens((0.60, 0.42, 0.20), 3), 0.9, voxel=0.0085, sharp=0.9))
    # A carrot end, a bone, a curl of pumpkin rind.
    x, z = 0.22, 0.20; y = high(x, z) + 0.03
    out.append(piece(limb((x, y, z), (x + 0.12, y + 0.015, z + 0.05), 0.030, 0.010), (x - 0.05, y - 0.05, z - 0.05), (x + 0.16, y + 0.06, z + 0.09), 110, flat((0.90, 0.46, 0.13), 2, 0.2), 0.8, voxel=0.0075))
    x, z = -0.24, 0.16; y = high(x, z) + 0.03
    bone = blend(0.01, limb((x - 0.07, y, z), (x + 0.07, y + 0.02, z + 0.03), 0.013, 0.013), *[ball((x + a, y + b, z + d), 0.020) for a, b, d in ((-0.08, 0.0, 0.014), (-0.08, 0.0, -0.014), (0.08, 0.02, 0.044), (0.08, 0.02, 0.016))])
    out.append(piece(bone, (x - 0.12, y - 0.04, z - 0.05), (x + 0.12, y + 0.06, z + 0.08), 220, flat((0.93, 0.89, 0.78), 1), 0.8, voxel=0.0065, sharp=None))
    x, z = 0.0, -0.10; y = high(x, z) + 0.02
    rind = both(shell(ball((x, y - 0.03, z), 0.10), 0.010), lambda P: np.maximum(np.abs(P[:, 0] - x) - 0.036, y - 0.01 - P[:, 1]))
    out.append(piece(rind, (x - 0.06, y - 0.03, z - 0.13), (x + 0.06, y + 0.10, z + 0.13), 200, flat((0.94, 0.56, 0.15), 6, 0.2), 0.8, voxel=0.0075, sharp=0.8))
    return out


def compost_spread():
    """Compost lying on a garden square: dark crumbs and bits of leaf, sitting on the furrows."""
    rnd = np.random.default_rng(7); crumbs, bits = [], []
    for i in range(46):
        x, z = rnd.uniform(-0.52, 0.52), rnd.uniform(-0.52, 0.52)
        r = rnd.uniform(0.018, 0.042)
        crumbs.append(ball((x, 0.105 + r * 0.2, z), (r * 1.3, r * 0.8, r)))
        if i % 5 == 0:
            bits.append(leaf((x + 0.05, 0.135, z), rnd.uniform(0, 6), rnd.uniform(0.05, 0.3), 0.075, 0.018, 0.0055, 0.3))
    earth = lambda P, N: mix((0.11, 0.065, 0.04), (0.25, 0.16, 0.09), 0.5 + 0.5 * noise(P, 0.03, 5))
    return [piece(union(*crumbs), (-0.6, 0.06, -0.6), (0.6, 0.18, 0.6), 900, earth, 1.0, voxel=0.0095, sharp=0.8),
            piece(union(*bits), (-0.62, 0.08, -0.62), (0.62, 0.2, 0.62), 260, greens((0.50, 0.55, 0.20), 2), 0.9, voxel=0.0075, sharp=0.9)]


def _jar(out, x, y, z, r, h, base, cap, seed):
    def f(P):
        p = P - V(x, y, z); q = np.hypot(p[:, 0], p[:, 2])
        return np.maximum(q - r * np.interp(p[:, 1] / h, [0, 0.12, 0.55, 0.80, 0.90, 1.0], [0.74, 0.88, 1.0, 0.86, 0.70, 0.72]), np.maximum(-p[:, 1], p[:, 1] - h)) * 0.85
    def cloth(P):
        p = P - V(x, y + h, z); q = np.hypot(p[:, 0], p[:, 2]); a = np.arctan2(p[:, 0], p[:, 2])
        skirt = r * (0.80 + 0.07 * np.sin(a * 9)) - p[:, 1] * 0.10
        return np.maximum(q - skirt, np.maximum(p[:, 1] - 0.013 + q * q * 0.8, -0.034 - p[:, 1])) * 0.75
    out.append(piece(f, (x - r - 0.02, y - 0.012, z - r - 0.02), (x + r + 0.02, y + h + 0.012, z + r + 0.02), 260, lambda P, N: mix(flat(base, seed)(P, N), np.array(base) * 0.6, step(0.50, 0.58, (P[:, 1] - y) / h) * step(0.68, 0.60, (P[:, 1] - y) / h) * 0.7), 0.5, voxel=0.0075, sharp=0.9))
    out.append(piece(cloth, (x - r - 0.02, y + h - 0.045, z - r - 0.02), (x + r + 0.02, y + h + 0.025, z + r + 0.02), 260, weave(cap, seed), 0.95, voxel=0.0062, sharp=0.9))


def larder():
    """A tall cupboard for keeping food: a cool stone foot, two doors below, and open shelves of sealed jars, with herbs hung to dry."""
    out = []; dark = (0.40, 0.26, 0.16); n = 0
    _cobbles(out, 1, 0.13, 0.0, (-0.54, 0.54), 0.22, lambda a, y, w, h: ((a, y, 0.20), (w, h, 0.070)), 3, 70)
    for s in (-1, 1):
        _cobbles(out, 1, 0.13, 0.0, (-0.27, 0.13), 0.21, lambda a, y, w, h: ((s * 0.475, y, a), (0.068, h, w)), 6 + s, 50)
    out.append(plank((0, 0.95, -0.245), (0.50, 0.80, 0.016), 150, (0.50, 0.33, 0.20), tris=60))
    for s in (-1, 1):
        out.append(plank((s * 0.50, 0.93, 0.0), (0.024, 0.80, 0.245), 151 + s, OAK))
        out.append(plank((s * 0.505, 0.93, 0.245), (0.034, 0.81, 0.022), 155 + s, dark))
    for y, seed in ((0.150, 160), (0.80, 161), (1.235, 162)):
        out.append(plank((0, y, 0.0), (0.485, 0.020, 0.235), seed, OAK))
    out.append(plank((0, 1.755, 0.015), (0.60, 0.030, 0.305), 163, dark))
    out.append(plank((0, 1.700, 0.262), (0.52, 0.035, 0.016), 164, OAK))
    for y in (0.83, 1.265):  # rails, so nothing falls out
        out.append(plank((0, y + 0.028, 0.250), (0.475, 0.016, 0.009), 166 + int(y * 10), dark, tris=70))
    for s in (-1, 1):  # the doors, with iron straps
        for k in range(3):
            out.append(plank((s * (0.080 + k * 0.154), 0.475, 0.252), (0.0745, 0.285, 0.015), 170 + n, [(0.66, 0.45, 0.27), (0.59, 0.39, 0.23)][n % 2])); n += 1
        for y in (0.285, 0.665):
            strap = blade([(s * 0.465, y - 0.018), (s * 0.465, y + 0.018), (s * 0.14, y + 0.012), (s * 0.095, y), (s * 0.14, y - 0.012)][::s], 0.006, 0.8, 2, 0.272)
            out.append(piece(strap, (min(s * 0.08, s * 0.48), y - 0.03, 0.26), (max(s * 0.08, s * 0.48), y + 0.03, 0.285), 100, iron(5), 0.5, 0.45, voxel=0.0055))
        out.append(piece(ring((s * 0.045, 0.475, 0.278), 2, 0.026, 0.006), (s * 0.045 - 0.04, 0.43, 0.262), (s * 0.045 + 0.04, 0.52, 0.292), 220, iron(6), 0.45, 0.5, voxel=0.0045, sharp=None))
    red, blue, white = (0.76, 0.26, 0.20), (0.36, 0.52, 0.66), (0.93, 0.88, 0.76)
    for x, z, r, h, base, cap in ((-0.36, 0.02, 0.095, 0.235, CLAY, white), (-0.13, 0.05, 0.085, 0.185, (0.86, 0.60, 0.28), red), (0.09, 0.0, 0.098, 0.260, (0.55, 0.50, 0.44), blue), (0.33, 0.04, 0.100, 0.200, (0.62, 0.24, 0.26), white)):
        _jar(out, x, 0.822, z, r, h, base, cap, n); n += 1
    for x, z, r, h, base, cap in ((-0.34, 0.03, 0.082, 0.165, (0.45, 0.58, 0.36), blue), (0.36, 0.02, 0.085, 0.205, CLAY, red)):
        _jar(out, x, 1.257, z, r, h, base, cap, n); n += 1
    # A round of cheese-like dried fruit, a sausage of dried meat and herbs hanging from the top.
    out.append(piece(box((0.03, 1.300, 0.03), (0.15, 0.043, 0.105), 0.02), (-0.14, 1.24, -0.09), (0.20, 1.36, 0.15), 170, weave((0.84, 0.74, 0.54), 4), 0.95, voxel=0.009))
    for i in range(5):
        x = -0.02 + 0.058 * (i - 1); out.append(piece(ball((x, 1.352 + 0.006 * (i % 2), 0.03 + 0.05 * ((i % 3) - 1)), (0.034, 0.028, 0.034)), (x - 0.05, 1.31, -0.07), (x + 0.05, 1.40, 0.13), 90, flat([(0.78, 0.18, 0.16), (0.90, 0.52, 0.16)][i % 2], i), 0.6, voxel=0.0075, sharp=None))
    for x, c in ((-0.14, (0.42, 0.55, 0.26)), (0.17, (0.55, 0.46, 0.62))):
        f = union(limb((x, 1.72, 0.09), (x, 1.62, 0.09), 0.007, 0.012), *[leaf((x, 1.65, 0.09), i * 1.26, -1.20 + 0.12 * (i % 2), 0.20, 0.026, 0.006) for i in range(5)])
        out.append(piece(f, (x - 0.10, 1.43, -0.02), (x + 0.10, 1.74, 0.20), 380, greens(c, 3), 0.9, voxel=0.0065, sharp=0.9))
    return out


# ---- what comes off the stove: each stands on its own plate, its foot near y -0.05

def _plate(out, r=0.128, y=-0.050, base=(0.60, 0.41, 0.25), z=1.0, seed=3):
    def f(P):
        q = np.sqrt(P[:, 0] ** 2 + (P[:, 2] / z) ** 2); up = P[:, 1] - y
        low = np.maximum(q - r, 0) + np.clip((q - r * 0.62) / (r * 0.38), 0, 1) ** 2 * 0.016
        return np.maximum(np.abs(up - low) - 0.0060, q - r) * 0.75
    def paint(P, N):
        q = np.sqrt(P[:, 0] ** 2 + (P[:, 2] / z) ** 2)
        c = mix(np.array(base) * 0.80, np.array(base) * 1.12, 0.5 + 0.5 * noise(P * V(0.15, 1, 1), 0.012, seed))
        return mix(c, np.array(base) * 1.30, step(r * 0.93, r * 0.97, q) * 0.7)
    out.append(piece(f, (-r - 0.012, y - 0.014, -r * z - 0.012), (r + 0.012, y + 0.035, r * z + 0.012), 620, paint, 0.75, voxel=0.0044, sharp=0.9, shade=0.012))


def baked(base, dark, seed=0, high=None):
    """Food out of the oven: golden, darker in the hollows and on top."""
    def paint(P, N):
        c = mix(base, dark, step(-0.2, 0.9, noise(P, 0.028, seed)) * 0.75)
        c = mix(c, np.array(base) * 1.22, step(0.1, 0.9, -noise(P, 0.015, seed + 2)) * 0.35)
        return c if high is None else mix(c, dark, step(high[0], high[1], P[:, 1]) * 0.55)
    return paint


def _berries(out, spots, c=(0.80, 0.09, 0.13), r=0.0155, tris=70):
    for i, s in enumerate(spots):
        k = r * (1 + 0.12 * ((i * 5) % 3 - 1)); s = V(*s)
        def paint(P, N, s=s, k=k):
            p = (P - s) / k
            return mix(flat(c, i)(P, N), (1.0, 0.72, 0.68), np.exp(-((p[:, 0] + 0.35) ** 2 + (p[:, 1] - 0.75) ** 2 + (p[:, 2] - 0.40) ** 2) / 0.10) * 0.9)
        out.append(piece(ball(s, k), s - k - 0.006, s + k + 0.006, tris, paint, 0.25, voxel=0.0040, sharp=None, shade=0.008))


def _sprig(out, at, yaw=0.4, size=1.0, n=5, seed=4):
    fs = [leaf(at, yaw + (i - n / 2 + 0.5) * 0.75, 0.45, 0.062 * size, 0.015 * size, 0.0032, 0.4) for i in range(n)]
    a = V(*at); m = 0.075 * size
    out.append(piece(union(*fs), a - V(m, 0.02, m), a + V(m, 0.05 * size + 0.01, m), 60 * n, greens((0.32, 0.56, 0.20), seed), 0.8, voxel=0.0033, sharp=0.9, shade=0.01))


def pot_pie():
    """Rabbit pie: a clay dish with a pinched golden crust, a leaf of pastry on top and gravy at the slits."""
    out = []
    dish = lambda P: np.maximum(np.hypot(P[:, 0], P[:, 2]) - np.interp(P[:, 1], [-0.055, 0.0], [0.090, 0.112]), np.abs(P[:, 1] + 0.027) - 0.028) * 0.9
    out.append(piece(dish, (-0.125, -0.065, -0.125), (0.125, 0.012, 0.125), 420, lambda P, N: mix(flat(CLAY, 4)(P, N), CREAM, step(0.4, 0.8, np.sin(np.arctan2(P[:, 0], P[:, 2]) * 14)) * step(-0.018, -0.012, P[:, 1]) * 0.6), 0.45, voxel=0.0046, sharp=0.8))
    def crust(P):
        q = np.hypot(P[:, 0], P[:, 2]); a = np.arctan2(P[:, 0], P[:, 2])
        dome = ball((0, -0.030, 0), (0.122, 0.082, 0.122))(P) + noise(P, 0.045, 3) * 0.0028
        slits = union(*[limb((np.sin(k) * 0.030, 0.06, np.cos(k) * 0.030), (np.sin(k) * 0.066, 0.036, np.cos(k) * 0.066), 0.0052, 0.0052) for k in np.arange(6) * 1.0472 + 0.5])
        rim = np.hypot(q - 0.110, P[:, 1] - 0.006) - 0.0125 - 0.0035 * np.sin(a * 26)
        return np.minimum(-smin(-np.maximum(dome, -0.004 - P[:, 1]), slits(P), 0.004), rim) * 0.85
    def gold(P, N):
        c = baked((0.93, 0.66, 0.30), (0.74, 0.40, 0.14), 5, (0.030, 0.055))(P, N)
        return mix(c, (0.42, 0.17, 0.07), step(0.004, -0.001, np.minimum.reduce([limb((np.sin(k) * 0.030, 0.06, np.cos(k) * 0.030), (np.sin(k) * 0.066, 0.036, np.cos(k) * 0.066), 0.0052, 0.0052)(P) for k in np.arange(6) * 1.0472 + 0.5])) * 0.9)
    out.append(piece(crust, (-0.135, -0.015, -0.135), (0.135, 0.062, 0.135), 1900, gold, 0.55, voxel=0.0042, sharp=0.9, shade=0.015))
    fs = [leaf((0, 0.052, 0), k, 0.05, 0.046, 0.016, 0.0052, 0.35) for k in (0.0, 2.09, 4.19)]
    out.append(piece(union(*fs, ball((0, 0.056, 0), 0.0105)), (-0.055, 0.035, -0.055), (0.055, 0.074, 0.055), 330, baked((0.88, 0.56, 0.22), (0.70, 0.36, 0.12), 8), 0.55, voxel=0.0034, sharp=0.9))
    return out


def berry_venison():
    """Slices of roast venison fanned over carrots, under a spoonful of glossy berries."""
    out = []; _plate(out)
    for i in range(5):
        x = -0.062 + i * 0.027
        f = turned(ball((x, 0.0, -0.006), (0.0125, 0.046, 0.056)), rz(0.42), (x, 0, 0))
        def meat(P, N, x=x):
            p = (P - V(x, 0, 0)) @ rz(0.42); q = np.hypot(p[:, 1] / 0.046, (p[:, 2] + 0.006) / 0.056)
            return mix(mix((0.78, 0.33, 0.27), (0.60, 0.25, 0.18), 0.5 + 0.5 * noise(P, 0.012, 3)), (0.33, 0.15, 0.08), step(0.70, 0.90, q))
        out.append(piece(lambda P, f=f: f(P) + noise(P, 0.03, i) * 0.0018, (x - 0.045, -0.055, -0.070), (x + 0.045, 0.055, 0.058), 260, meat, 0.45, voxel=0.0042, sharp=0.9, shade=0.012))
    for i in range(3):
        a = (-0.055 + i * 0.030, -0.030, 0.066 + 0.004 * i)
        out.append(piece(limb(a, (a[0] + 0.052, -0.029, a[2] + 0.018 - 0.004 * i), 0.0125, 0.0055), V(*a) - 0.02, V(*a) + V(0.07, 0.02, 0.04), 100, baked((0.98, 0.52, 0.14), (0.80, 0.34, 0.08), i), 0.5, voxel=0.0042))
    _berries(out, [(-0.028, 0.048, 0.010), (0.0, 0.050, 0.026), (0.014, 0.048, -0.008), (-0.010, 0.060, 0.004), (0.036, 0.026, 0.034), (0.070, -0.022, 0.030), (0.083, -0.024, 0.000), (0.066, -0.024, -0.030)])
    _sprig(out, (-0.080, -0.028, -0.040), 3.9, 1.0)
    return out


def turkey_roast():
    """A whole little turkey, browned, on slices of pumpkin with berries round it."""
    out = []; _plate(out, 0.134, z=0.90)
    body = blend(0.022, ball((0, 0.004, -0.008), (0.060, 0.045, 0.072)), ball((0, 0.022, 0.022), (0.043, 0.032, 0.046)))
    legs = [blend(0.010, ball((s * 0.052, 0.004, 0.030), (0.024, 0.026, 0.040)), limb((s * 0.050, 0.010, 0.050), (s * 0.030, 0.030, 0.094), 0.014, 0.0075)) for s in (-1, 1)]
    wings = [turned(ball((s * 0.060, 0.006, -0.030), (0.013, 0.017, 0.032)), rx(-0.3), (0, 0, -0.03)) for s in (-1, 1)]
    skin = blend(0.012, body, *legs, *wings)
    out.append(piece(lambda P: skin(P) + noise(P, 0.03, 4) * 0.0014, (-0.090, -0.050, -0.092), (0.090, 0.066, 0.108), 1500, baked((0.86, 0.52, 0.20), (0.56, 0.26, 0.09), 6, (0.025, 0.060)), 0.35, voxel=0.0042, sharp=0.9, shade=0.018))
    knobs = [blend(0.004, limb((s * 0.030, 0.030, 0.092), (s * 0.026, 0.034, 0.106), 0.0055, 0.0055), ball((s * 0.029, 0.037, 0.109), 0.0078), ball((s * 0.021, 0.035, 0.109), 0.0078)) for s in (-1, 1)]
    out.append(piece(union(*knobs), (-0.05, 0.015, 0.082), (0.05, 0.052, 0.122), 260, flat((0.96, 0.91, 0.80), 2), 0.7, voxel=0.0032, sharp=None))
    for i, (x, z, a) in enumerate(((-0.095, 0.020, 0.2), (0.095, 0.010, -0.3), (0.082, -0.054, 0.6), (-0.082, -0.052, -0.6))):
        w = both(ball((x, -0.026, z), (0.024, 0.022, 0.036)), turned(lambda P: P[:, 1] + 0.030 + 0.0, ry(a)), 0.002)
        f = turned(carve(ball((x, -0.030, z), (0.022, 0.026, 0.040)), ball((x, 0.004, z), (0.040, 0.024, 0.040))), ry(a), (x, 0, z))
        out.append(piece(f, (x - 0.05, -0.062, z - 0.05), (x + 0.05, 0.002, z + 0.05), 150, baked((0.97, 0.58, 0.16), (0.82, 0.38, 0.08), i + 2), 0.5, voxel=0.0042, sharp=0.8))
    _berries(out, [(-0.050, -0.024, 0.090), (-0.026, -0.026, 0.100), (0.054, -0.024, 0.088), (0.072, -0.026, 0.066), (-0.072, -0.026, 0.066)], r=0.0125)
    _sprig(out, (0.0, -0.028, -0.098), 3.14, 0.9)
    return out


def fish_bake():
    """A whole fish baked on rounds of potato, with herbs and slices of carrot down its side."""
    out = []; _plate(out, 0.150, z=0.66, base=(0.74, 0.70, 0.62), seed=6)
    for i in range(8):
        a = i * 0.785; x, z = np.cos(a) * 0.092, np.sin(a) * 0.050
        f = turned(lambda P, x=x, z=z: np.maximum(np.hypot(P[:, 0] - x, P[:, 2] - z) - 0.024, np.abs(P[:, 1] + 0.030) - 0.0055), rx(0.18 * (-1) ** i), (x, -0.030, z))
        out.append(piece(f, (x - 0.032, -0.050, z - 0.032), (x + 0.032, -0.014, z + 0.032), 90, baked((0.95, 0.82, 0.48), (0.80, 0.52, 0.20), i), 0.5, voxel=0.0042, sharp=0.8))
    body = lambda P: np.maximum(np.sqrt((P[:, 2] / 0.92) ** 2 + ((P[:, 1] + 0.002) / 0.62) ** 2) - 0.043 * np.sqrt(np.clip(np.interp(P[:, 0], [-0.125, -0.10, -0.03, 0.05, 0.095, 0.11], [0, 0.42, 1.0, 0.62, 0.12, 0.08]), 0, 1)), np.maximum(-0.124 - P[:, 0], P[:, 0] - 0.11)) * 0.7
    tail = blade([(0.095, 0.0), (0.148, 0.036), (0.136, 0.0), (0.148, -0.036)], 0.0045, 0.5, 1, -0.002)
    tail = lambda P: np.maximum(np.maximum(np.abs(P[:, 1] + 0.002) - 0.0045, np.abs(P[:, 2]) - np.interp(P[:, 0], [0.090, 0.145], [0.008, 0.036])), np.maximum(0.088 - P[:, 0], P[:, 0] - 0.145 + (0.036 - np.minimum(np.abs(P[:, 2]), 0.036)) * 0.35)) * 0.75
    cuts = union(*[limb((-0.05 + k * 0.034, 0.030, -0.026), (-0.062 + k * 0.034, 0.030, 0.026), 0.0062, 0.0062) for k in range(4)])
    fish = carve(blend(0.006, body, tail), cuts, 0.003)
    def skin(P, N):
        c = baked((0.88, 0.62, 0.30), (0.62, 0.33, 0.13), 3)(P, N)
        c = mix(c, (0.98, 0.90, 0.76), step(0.002, -0.0035, cuts(P)))
        c = mix(c, (0.98, 0.95, 0.88), step(0.0085, 0.0070, np.hypot(P[:, 0] + 0.098, P[:, 2] - 0.014)))
        return mix(c, (0.12, 0.09, 0.08), step(0.0045, 0.0032, np.hypot(P[:, 0] + 0.098, P[:, 2] - 0.014)))
    out.append(piece(fish, (-0.135, -0.040, -0.050), (0.155, 0.040, 0.050), 1100, skin, 0.38, voxel=0.0038, sharp=0.9, shade=0.012))
    for i, (x, z) in enumerate(((-0.040, 0.066), (0.0, 0.070), (0.040, 0.064))):
        f = turned(lambda P, x=x, z=z: np.maximum(np.hypot(P[:, 0] - x, P[:, 2] - z) - 0.015, np.abs(P[:, 1] + 0.018) - 0.0045), rx(0.3), (x, -0.018, z))
        out.append(piece(f, (x - 0.022, -0.036, z - 0.022), (x + 0.022, 0.0, z + 0.022), 80, flat((0.98, 0.54, 0.14), i, 0.15), 0.5, voxel=0.0038, sharp=0.8))
    _sprig(out, (0.010, 0.026, 0.004), 1.6, 0.85, 4)
    return out


def stuffed_pumpkin():
    """A small roast pumpkin heaped with meat and berries, its lid leaning on it."""
    out = []
    def lobes(c, r, h):
        c = V(*c)
        def f(P):
            p = P - c; a = np.arctan2(p[:, 0], p[:, 2]); k = 1 - 0.055 * (1 - np.abs(np.cos(a * 4.5)))
            return ball((0, 0, 0), (r, h, r))(p / np.column_stack([k, np.ones_like(k), k])) * 0.85
        return f
    rind = lobes((0, 0, 0), 0.105, 0.078)
    bowl = carve(rind, lambda P: np.maximum(-(P[:, 1] - 0.030), -1.0), 0.004)
    bowl = carve(bowl, ball((0, 0.040, 0), (0.074, 0.050, 0.074)), 0.004)
    def skin(P, N):
        a = np.arctan2(P[:, 0], P[:, 2]); q = np.hypot(P[:, 0], P[:, 2])
        c = mix(baked((0.95, 0.53, 0.13), (0.76, 0.33, 0.07), 4)(P, N), (0.66, 0.28, 0.06), step(0.55, 1.0, 1 - np.abs(np.cos(a * 4.5))) * 0.55)
        return mix(c, (1.0, 0.76, 0.36), step(0.026, 0.030, P[:, 1]))
    out.append(piece(bowl, (-0.115, -0.085, -0.115), (0.115, 0.040, 0.115), 1300, skin, 0.42, voxel=0.0045, sharp=0.9, shade=0.018))
    rnd = np.random.default_rng(3)
    lumps = [ball((0, 0.018, 0), (0.074, 0.040, 0.074))] + [ball((np.sin(i * 2.4) * 0.016 * np.sqrt(i), 0.060 - 0.0022 * i, np.cos(i * 2.4) * 0.016 * np.sqrt(i)), rnd.uniform(0.013, 0.019)) for i in range(15)]
    out.append(piece(union(*lumps), (-0.085, -0.01, -0.085), (0.085, 0.088, 0.085), 1100, baked((0.62, 0.36, 0.19), (0.38, 0.18, 0.09), 7), 0.55, voxel=0.0045, sharp=0.9, shade=0.018))
    _berries(out, [(0.022, 0.074, 0.018), (-0.028, 0.072, 0.012), (0.0, 0.078, -0.022), (0.044, 0.056, -0.018), (-0.030, 0.062, -0.040), (0.0, 0.066, 0.048)], r=0.0125)
    m = rz(-1.02) @ rx(0.15); at = V(0.128, -0.016, 0.028)
    lid = moved(turned(union(both(lobes((0, -0.052, 0), 0.080, 0.078), lambda P: -P[:, 1], 0.004), limb((0, 0.022, 0), (0.010, 0.058, 0.004), 0.0125, 0.0085)), m), at)
    out.append(piece(lid, at - 0.10, at + 0.10, 480, lambda P, N: mix(baked((0.95, 0.53, 0.13), (0.76, 0.33, 0.07), 4)(P, N), (0.42, 0.45, 0.17), step(0.021, 0.027, ((P - at) @ m)[:, 1])), 0.45, voxel=0.0045, sharp=0.9))
    _sprig(out, (0.0, 0.080, 0.004), 0.8, 0.75, 4)
    return out


def herb_tea():
    """A clay mug of tea with a purple flower floating in it."""
    c, h = V(0, 0, 0), 0.062
    def mug(P):
        q = np.hypot(P[:, 0], P[:, 2]); r = np.interp(P[:, 1], [-h, -h * 0.6, 0.02, h], [0.044, 0.053, 0.055, 0.052])
        return np.maximum(np.maximum(q - r, np.abs(P[:, 1]) - h), 0.0065 - np.maximum(q - r + 0.0065, -h + 0.008 - P[:, 1]) - 0.0065) * 0.85
    wall = lambda P: np.maximum(np.abs(np.hypot(P[:, 0], P[:, 2]) - np.interp(P[:, 1], [-h, -h * 0.6, 0.02, h], [0.041, 0.050, 0.052, 0.049])) - 0.0042, np.abs(P[:, 1]) - h) * 0.85
    foot = lambda P: np.maximum(np.hypot(P[:, 0], P[:, 2]) - 0.046, np.abs(P[:, 1] + h - 0.006) - 0.006)
    ear = path(curve([(0.050, 0.034, 0), (0.080, 0.032, 0), (0.088, 0.0, 0), (0.076, -0.028, 0), (0.049, -0.034, 0)], 5), 0.0085)
    def glaze(P, N):
        c = mix(flat((0.36, 0.52, 0.56), 3, 0.18)(P, N), (0.76, 0.60, 0.44), step(-0.030, -0.036, P[:, 1] + 0.004 * np.sin(np.arctan2(P[:, 0], P[:, 2]) * 5)))
        return mix(c, (0.80, 0.86, 0.80), step(h - 0.012, h - 0.006, P[:, 1]) * 0.6)
    tea = lambda P: np.maximum(np.hypot(P[:, 0], P[:, 2]) - 0.049, np.abs(P[:, 1] - 0.040) - 0.0035)
    petals, cone = flower((0.012, 0.046, 0.008), 0.34, 9)
    out = [piece(blend(0.004, wall, foot, ear), (-0.065, -0.07, -0.065), (0.105, 0.07, 0.065), 1100, glaze, 0.28, voxel=0.0036, sharp=0.9, shade=0.014),
           piece(tea, (-0.055, 0.030, -0.055), (0.055, 0.050, 0.055), 110, lambda P, N: mix((0.72, 0.50, 0.14), (0.52, 0.32, 0.08), step(0.02, 0.05, np.hypot(P[:, 0], P[:, 2]))), 0.12, voxel=0.0046, sharp=0.8),
           piece(petals, (-0.035, 0.036, -0.035), (0.055, 0.062, 0.055), 420, petal_paint, 0.75, voxel=0.0024, sharp=0.9),
           piece(cone, (-0.01, 0.040, -0.015), (0.035, 0.066, 0.03), 100, cone_paint, 0.8, voxel=0.0026, sharp=None)]
    out.append(piece(leaf((-0.022, 0.044, -0.010), 2.2, 0.05, 0.030, 0.0085, 0.0022), (-0.04, 0.036, -0.045), (0.02, 0.054, 0.01), 80, greens(GREEN, 2), 0.8, voxel=0.0026, sharp=0.9))
    return out


def compost():
    """A small open sack of dark crumbly compost with a sprout in it."""
    def sack(P):
        q = np.hypot(P[:, 0], P[:, 2] * 1.12); a = np.arctan2(P[:, 0], P[:, 2])
        r = np.interp(P[:, 1], [-0.105, -0.085, -0.02, 0.040, 0.062], [0.066, 0.090, 0.096, 0.076, 0.080]) + 0.0028 * np.sin(a * 11 + P[:, 1] * 30) * step(-0.04, 0.05, P[:, 1])
        out = np.maximum(q - r, np.abs(P[:, 1] + 0.021) - 0.084)
        roll = np.hypot(q - r - 0.001, P[:, 1] - 0.060) - 0.0125
        return np.minimum(out, roll) * 0.8 + noise(P, 0.05, 4) * 0.0016
    heap = lambda P: ball((0, 0.050, 0), (0.074, 0.044, 0.068))(P) + noise(P, 0.020, 6) * 0.0045
    stalk = path(curve([(0.006, 0.085, 0.0), (0.010, 0.112, 0.004), (0.004, 0.136, 0.006)], 4), 0.0042)
    out = [piece(sack, (-0.115, -0.115, -0.105), (0.115, 0.080, 0.105), 1300, weave((0.74, 0.60, 0.39), 5), 0.95, voxel=0.0046, sharp=0.9, shade=0.02),
           piece(heap, (-0.085, 0.035, -0.08), (0.085, 0.104, 0.08), 800, lambda P, N: mix((0.17, 0.105, 0.065), (0.36, 0.24, 0.14), 0.5 + 0.5 * noise(P, 0.016, 5)), 1.0, voxel=0.0046, sharp=0.8, shade=0.015),
           piece(union(stalk, leaf((0.004, 0.132, 0.006), 0.9, 0.55, 0.060, 0.017, 0.0036, 0.4), leaf((0.004, 0.132, 0.006), 4.0, 0.60, 0.054, 0.016, 0.0036, 0.4)), (-0.06, 0.075, -0.05), (0.065, 0.180, 0.06), 360, greens((0.44, 0.70, 0.24), 3), 0.8, voxel=0.0034, sharp=0.9)]
    out.append(piece(leaf((0, 0, 0), 0.0, 0.0, 0.066, 0.020, 0.0030), (-0.03, -0.01, -0.005), (0.03, 0.012, 0.075), 90, greens((0.33, 0.50, 0.20), 3), 0.9, voxel=0.0034, sharp=0.9))
    return [out[0], out[1], out[2], moved_part(turned_part(out[3], rx(-1.5708 + 0.05)), (0, -0.055, 0.0885))]


def spoiled_food():
    """Food gone bad: a slumped brown lump with furry mould, by a bare fish bone."""
    lump = blend(0.02, ball((-0.022, -0.012, 0), (0.066, 0.046, 0.058)), ball((0.030, -0.024, 0.016), (0.050, 0.032, 0.044)))
    dents = union(ball((-0.050, 0.032, 0.030), 0.018), ball((0.022, 0.016, -0.026), 0.016))
    f = carve(lambda P: lump(P) + noise(P, 0.035, 3) * 0.005, dents, 0.010)
    fur = [(-0.030, 0.036, -0.008, 0.028), (0.034, 0.006, 0.030, 0.022), (-0.062, 0.0, 0.034, 0.018)]
    def rot(P, N):
        c = mix((0.40, 0.25, 0.13), (0.25, 0.15, 0.09), 0.5 + 0.5 * noise(P, 0.03, 4))
        for x, y, z, r in fur:
            c = mix(c, (0.52, 0.58, 0.34), step(r * 1.6, r * 0.9, np.linalg.norm(P - V(x, y, z), axis=1)) * 0.8)
        return c
    out = [piece(f, (-0.10, -0.066, -0.07), (0.095, 0.046, 0.07), 900, rot, 0.75, voxel=0.0046, sharp=0.9, shade=0.02)]
    for i, (x, y, z, r) in enumerate(fur):
        g = both(lambda P: lump(P) - 0.0045 + noise(P, 0.009, i) * 0.0030, ball((x, y, z), r), 0.003)
        out.append(piece(g, V(x, y, z) - r - 0.01, V(x, y, z) + r + 0.01, 260, lambda P, N, i=i: mix((0.55, 0.68, 0.50), (0.86, 0.90, 0.80), 0.5 + 0.5 * noise(P, 0.012, i)), 1.0, voxel=0.0040, sharp=None))
    spine = [limb((0.02, -0.052, 0.078), (0.108, -0.050, 0.044), 0.0045, 0.0035)]
    for k in range(5):
        b = V(0.036 + 0.014 * k, -0.051, 0.0715 - 0.0055 * k); l = 0.019 - 0.002 * k
        spine.append(limb(b - V(0.36, 0, 0.93) * l, b + V(0.36, 0, 0.93) * l, 0.0028, 0.0028))
    spine.append(ball((0.010, -0.050, 0.082), (0.016, 0.010, 0.013)))
    out.append(piece(union(*spine), (-0.015, -0.070, 0.015), (0.125, -0.034, 0.105), 520, flat((0.93, 0.90, 0.80), 2), 0.8, voxel=0.0032, sharp=None))
    return out


# ---- ice skates

STEEL = (0.82, 0.87, 0.93)


def _runner(long=0.285, high=0.060):
    """A skate's blade under a sole: the sole's middle is at (0, 0, 0), the toe points along z."""
    a = long / 2
    outline = [(-a, -high + 0.010), (-a + 0.012, -high), (a - 0.035, -high), (a - 0.006, -high + 0.012), (a + 0.004, -high + 0.034), (a - 0.010, -high + 0.034), (a - 0.022, -high + 0.021), (-a + 0.004, -high + 0.021)]
    edge = blade(outline, 0.0026, 0.9, 0, edge=0.0009)
    posts = [blade([(z - 0.020, -0.004), (z + 0.020, -0.004), (z + 0.011, -high + 0.016), (z - 0.011, -high + 0.016)], 0.0050, 0.8, 0) for z in (-a * 0.62, a * 0.56)]
    plates = [box((0, -0.004, -a * 0.62), (0.026, 0.0048, 0.040), 0.003), box((0, -0.004, a * 0.52), (0.034, 0.0048, 0.052), 0.003)]
    return edge, union(*posts, *plates)


def skate_blade():
    """The runner that goes under a boot. Its top, where the sole rests, is at (0, 0, 0)."""
    edge, mount = _runner()
    shine = lambda P, N: mix(flat(STEEL, 2, 0.06)(P, N), (0.95, 0.98, 1.0), step(-0.050, -0.057, P[:, 1]) * 0.9)
    return [piece(edge, (-0.010, -0.066, -0.155), (0.010, -0.018, 0.160), 420, shine, 0.22, 0.35, voxel=0.0030, sharp=0.6, shade=0.006),
            piece(mount, (-0.040, -0.056, -0.140), (0.040, 0.006, 0.140), 420, iron(4, (0.52, 0.55, 0.60), 0.0), 0.4, 0.4, voxel=0.0034, sharp=0.6, shade=0.008)]


def _boot(at, m):
    """One laced leather boot on its runner, moved to `at` and turned by m."""
    shaft_ = lambda P: np.maximum(np.hypot(P[:, 0], (P[:, 2] + 0.060) * 0.86) - np.interp(P[:, 1], [0.03, 0.10, 0.19], [0.048, 0.044, 0.050]), np.maximum(0.01 - P[:, 1], P[:, 1] - 0.185)) * 0.85
    foot = blend(0.030, ball((0, 0.036, 0.078), (0.047, 0.036, 0.066)), ball((0, 0.040, -0.066), (0.044, 0.044, 0.058)), limb((0, 0.046, -0.04), (0, 0.040, 0.06), 0.044, 0.038))
    f = both(blend(0.028, shaft_, foot), lambda P: -P[:, 1], 0.004); f = carve(f, limb((0, 0.13, -0.060), (0, 0.24, -0.060), 0.034, 0.042), 0.004)
    sole = lambda P: np.maximum(np.hypot(P[:, 0] / np.interp(P[:, 2], [-0.13, -0.06, 0.0, 0.08, 0.145], [0.030, 0.042, 0.036, 0.049, 0.030]), 0) * 0.04 - 0.04, np.maximum(np.abs(P[:, 1] - 0.003) - 0.007, np.abs(P[:, 2] - 0.008) - 0.138)) * 0.8
    cuff = lambda P: np.hypot(np.hypot(P[:, 0], (P[:, 2] + 0.060) * 0.86) - 0.048, P[:, 1] - 0.186) - 0.0135
    laces = []
    for k in range(5):
        y, z = 0.086 + k * 0.022, 0.0 - k * 0.0025 - 0.004 + (0.018 if k == 0 else 0)
        for s in (-1, 1):
            laces.append(limb((-s * 0.020, y - 0.007, z), (s * 0.020, y + 0.009, z - 0.001), 0.0034, 0.0034))
    bow = union(ring((-0.017, 0.186, 0.004), 2, 0.012, 0.0032), ring((0.017, 0.186, 0.004), 2, 0.012, 0.0032))
    edge, mount = _runner()
    parts = [piece(f, (-0.065, -0.005, -0.135), (0.065, 0.195, 0.155), 900, grain((0.55, 0.33, 0.18), 3), 0.6, voxel=0.0048, sharp=0.9),
             piece(sole, (-0.06, -0.010, -0.14), (0.06, 0.016, 0.155), 240, flat((0.25, 0.15, 0.09), 2), 0.8, voxel=0.0045, sharp=0.7),
             piece(cuff, (-0.075, 0.165, -0.14), (0.075, 0.205, 0.015), 340, weave((0.94, 0.90, 0.80), 3), 0.95, voxel=0.0045, sharp=None),
             piece(union(*laces, bow), (-0.04, 0.07, -0.03), (0.04, 0.205, 0.03), 620, flat((0.96, 0.93, 0.85), 1), 0.9, voxel=0.0028, sharp=None),
             piece(edge, (-0.010, -0.066, -0.155), (0.010, -0.018, 0.160), 300, lambda P, N: mix(flat(STEEL, 2, 0.06)(P, N), (0.95, 0.98, 1.0), step(-0.050, -0.057, P[:, 1]) * 0.9), 0.22, 0.35, voxel=0.0030, sharp=0.6, shade=0.006),
             piece(mount, (-0.040, -0.056, -0.140), (0.040, 0.006, 0.140), 300, iron(4, (0.52, 0.55, 0.60), 0.0), 0.4, 0.4, voxel=0.0036, sharp=0.6, shade=0.008)]
    return [moved_part(turned_part(p, m), at) for p in parts]


def ice_skates():
    """The pair, side by side, one a little ahead."""
    return _boot((-0.062, -0.05, -0.012), ry(0.10)) + _boot((0.062, -0.05, 0.030), ry(-0.16))


# ---- the chimney of a stove that stands in a house

LEAD = (0.40, 0.37, 0.34)


def flue_course():
    """Two rows of stones, 0.34 high, that stack into a chimney. Its middle is over (0, 0, 0)."""
    out = [piece(box((0, 0.17, 0), (0.165, 0.170, 0.085), 0.004), (-0.18, -0.01, -0.10), (0.18, 0.35, 0.10), 60, flat((0.38, 0.34, 0.32), 2), 0.95, voxel=0.016)]
    for r in range(2):
        y0 = 0.170 * r
        for s in (-1, 1):
            _cobbles(out, 1, 0.170, y0, (-0.205, 0.205), 0.20 if r else 0.25, lambda a, y, w, h: ((a, y, s * 0.098), (w, h, 0.046)), 90 + r * 2 + s, 60)
            _cobbles(out, 1, 0.170, y0, (-0.115, 0.115), 0.30, lambda a, y, w, h: ((s * 0.178, y, a), (0.046, h, w)), 96 + r * 2 + s, 50)
    return out


def flue_top():
    """What stands out of the roof at the end of it: a slab with a clay pot for the smoke."""
    slab = box((0, 0.040, 0), (0.285, 0.040, 0.205), 0.024)
    out = [piece(lambda P: slab(P) + noise(P, 0.12, 4) * 0.008, (-0.33, -0.02, -0.25), (0.33, 0.11, 0.25), 320, stone((0.55, 0.51, 0.48), 4), 0.92, voxel=0.0115, sharp=0.7)]
    mortar = blend(0.03, ball((0, 0.075, 0), (0.17, 0.055, 0.135)), ball((0, 0.09, 0), (0.12, 0.06, 0.11)))
    out.append(piece(mortar, (-0.20, 0.03, -0.16), (0.20, 0.17, 0.16), 200, flat((0.60, 0.56, 0.51), 6), 0.95, voxel=0.010, sharp=None))
    rims = union(ring((0, 0.375, 0), 1, 0.094, 0.018), ring((0, 0.300, 0), 1, 0.090, 0.010))
    def pot(P):
        w = np.interp(P[:, 1], [0.10, 0.34, 0.38], [0.112, 0.084, 0.088])
        return np.minimum(np.maximum(np.abs(np.hypot(P[:, 0], P[:, 2]) - w + 0.012) - 0.014, np.abs(P[:, 1] - 0.24) - 0.14), rims(P)) * 0.85
    def baked(P, N):
        c = mix(np.array(CLAY) * 0.85, np.array(CLAY) * 1.15, 0.5 + 0.5 * noise(P, 0.06, 8))
        return mix(c, (0.09, 0.07, 0.06), np.maximum(step(0.33, 0.40, P[:, 1]) * 0.75, step(0.080, 0.070, np.hypot(P[:, 0], P[:, 2]))))
    out.append(piece(pot, (-0.14, 0.08, -0.14), (0.14, 0.41, 0.14), 560, baked, 0.85, voxel=0.0075, sharp=0.8))
    return out


def _square(P, x, z):
    """How far outside a square hole, x and z half its size, looking down."""
    a, b = np.abs(P[:, 0]) - x, np.abs(P[:, 2]) - z
    return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0)


def flue_collar():
    """The sheet of lead round the chimney where it leaves the roof, 1 high here: the game makes it as high as it must be."""
    f = lambda P: np.maximum(np.abs(_square(P, 0.240, 0.162)) - 0.010, np.abs(P[:, 1] - 0.5) - 0.5)
    return [piece(f, (-0.27, -0.03, -0.19), (0.27, 1.03, 0.19), 260, iron(31, LEAD, 0.0), 0.6, 0.3, voxel=0.0085, sharp=0.7)]


def flue_plate():
    """And the plate of lead that lies on the boards round it, tipped the way the roof slopes."""
    plate = lambda P: np.maximum(box((0, 0, 0), (0.365, 0.012, 0.335), 0.010)(P), -_square(P, 0.235, 0.160))
    nails = union(*[ball((x, 0.013, z), (0.012, 0.007, 0.012)) for x in (-0.335, 0.0, 0.335) for z in (-0.305, 0.305)])
    return [piece(plate, (-0.38, -0.025, -0.35), (0.38, 0.025, 0.35), 360, iron(33, LEAD, 0.0), 0.6, 0.3, voxel=0.0085, sharp=0.7),
            piece(nails, (-0.36, 0.0, -0.33), (0.36, 0.025, 0.33), 160, iron(3), 0.5, 0.4, voxel=0.0055, sharp=None)]


ALL = [stove, stove_door, stove_lid, compost_bin, compost_heap, compost_spread, larder, pot_pie, berry_venison, turkey_roast, fish_bake, stuffed_pumpkin, herb_tea, compost, spoiled_food, skate_blade, ice_skates, flue_course, flue_top, flue_collar, flue_plate]

if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for make in ALL:
        if want and make.__name__ not in want:
            continue
        clear()
        ob = join([p.build(material(p.rough, p.metal)) for p in make()], make.__name__)
        export(os.path.join(OUT, make.__name__ + ".glb"))
        print("MADE", make.__name__, len(ob.data.polygons), "triangles")
