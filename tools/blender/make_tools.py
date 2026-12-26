"""Every tool and weapon, stone and iron, as models/<id>.glb. The hand holds each at (0, 0, 0), the shaft
runs along y and the working side faces z.
Run:  blender -b --factory-startup -P tools/blender/make_tools.py [-- axe iron_axe]
then: godot --path . --headless --import"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models")

WOOD = (0.60, 0.40, 0.23); PALE = (0.74, 0.54, 0.34); DARK = (0.38, 0.23, 0.13)
ROPE = (0.80, 0.67, 0.44); LEATHER = (0.42, 0.24, 0.14)
STONE = (0.55, 0.56, 0.60); IRON = (0.47, 0.50, 0.56); EDGE = (0.86, 0.89, 0.93)


def wood(base, seed=0, ends=None):
    """Grain running along y, a few knots."""
    def paint(P, N):
        g = noise(P * V(1, 0.10, 1), 0.016, seed) * 0.6 + noise(P * V(1, 0.05, 1), 0.007, seed + 1) * 0.4
        c = mix(base, np.array(base) * 0.66, step(0.0, 0.9, g))
        c = mix(c, np.array(base) * 1.22, step(0.2, 1.0, -g) * 0.7)
        if ends is not None:  # freshly cut wood at the tips
            c = mix(c, PALE, step(0.75, 0.95, np.abs(N[:, 1])) * (1.0 if ends else 0.0))
        return c
    return paint


def stone(base=STONE, seed=0):
    def paint(P, N):
        c = mix(np.array(base) * 0.80, np.array(base) * 1.16, 0.5 + 0.5 * noise(P, 0.09, seed))
        c = mix(c, np.array(base) * 1.35, step(0.35, 1.0, noise(P, 0.02, seed + 3)) * 0.35)
        return mix(c, (0.62, 0.55, 0.47), step(0.3, 0.9, noise(P, 0.13, seed + 5)) * 0.35)
    return paint


def forged(outline=None, axis=0, wide=0.03, seed=0, base=IRON):
    """Dark hammered iron, ground bright along the cutting edge."""
    def paint(P, N):
        c = mix(np.array(base) * 0.82, np.array(base) * 1.14, 0.5 + 0.5 * noise(P, 0.035, seed))
        if outline is not None:
            o = {0: (2, 1), 1: (2, 0), 2: (0, 1)}[axis]
            d = -poly2(outline, P[:, o[0]], P[:, o[1]])
            c = mix(c, EDGE, 1 - step(wide * 0.6, wide, d))
        return c
    return paint


def flat(c, seed=0, much=0.12):
    return lambda P, N: mix(np.array(c) * (1 - much), np.array(c) * (1 + much), 0.5 + 0.5 * noise(P, 0.02, seed))


def shaft(points, r, base=WOOD, tris=700, seed=0, knobs=0.0015, n=6):
    pts = curve(points, n)
    rad = r if hasattr(r, "__len__") else [r] * len(points)
    rad = np.interp(np.linspace(0, len(points) - 1, len(pts)), range(len(points)), rad)
    tube = path(pts, rad)
    f = lambda P: tube(P) + noise(P, 0.07, seed) * knobs
    a = np.array(pts); pad = max(rad) + 0.012
    return Part(f, a.min(0) - pad, a.max(0) + pad, 0.0045, tris, wood(base, seed, True), 0.8, name="shaft")


def lashing(y0, y1, r, thick=0.0062, color=ROPE, x=0.0, z=0.0, tris=900, squash=(1.0, 1.0)):
    """Cord wound round and round something."""
    n = max(2, int(round((y1 - y0) / (thick * 1.75))))
    ys = np.linspace(y0, y1, n)
    def f(P):
        p = (P - V(x, 0, z)) * V(1 / squash[0], 1, 1 / squash[1])
        q = np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - r
        slant = p[:, 1] + p[:, 0] * 0.10
        near = np.min(np.abs(slant[:, None] - ys[None]), axis=1)
        return (np.sqrt(q * q + near * near) - thick) * min(squash)
    m = (r + thick + 0.008) * max(squash)
    def paint(P, N):
        t = np.sin((P[:, 1] * 160 + np.arctan2(P[:, 0] - x, P[:, 2] - z) * 9))
        return mix(np.array(color) * 0.78, np.array(color) * 1.08, 0.5 + 0.5 * t)
    return Part(f, (x - m, y0 - thick - 0.012, z - m), (x + m, y1 + thick + 0.012, z + m), 0.0032, tris, paint, 0.9, name="cord", shade=0.012)


def cross(y, r, reach, thick=0.007, color=ROPE, tris=500):
    """Two cords crossing in an X over a stone head, on both faces."""
    fs = []
    for side in (-1, 1):
        for s in (-1, 1):
            fs.append(path([(side * r, y - s * reach, -r * 0.9), (side * (r + 0.004), y, 0), (side * r, y + s * reach, r * 1.3)], thick))
    m = r + reach + 0.03
    return Part(union(*fs), (-m, y - m, -m), (m, y + m, m), 0.0035, tris, flat(color, 4, 0.2), 0.9, name="cross", shade=0.012)


def leather(y0, y1, r, tris=700, color=LEATHER):
    def f(P):
        q = np.sqrt(P[:, 0] ** 2 + P[:, 2] ** 2)
        wind = np.sin((P[:, 1] / 0.026 + np.arctan2(P[:, 0], P[:, 2]) / 6.2832) * 6.2832)
        return np.maximum(q - r - 0.0016 * wind, np.maximum(y0 - P[:, 1], P[:, 1] - y1)) * 0.8
    def paint(P, N):
        wind = np.sin((P[:, 1] / 0.026 + np.arctan2(P[:, 0], P[:, 2]) / 6.2832) * 6.2832)
        return mix(np.array(color) * 0.6, np.array(color) * 1.2, 0.5 + 0.5 * wind)
    m = r + 0.012
    return Part(f, (-m, y0 - 0.01, -m), (m, y1 + 0.01, m), 0.0035, tris, paint, 0.7, name="grip", shade=0.012)


def piece(f, lo, hi, tris, paint, rough=0.8, metal=0.0, voxel=0.0035, sharp=0.6, shade=0.02):
    return Part(f, lo, hi, voxel, tris, paint, rough, metal, "piece", sharp, shade)


def feather(at, color, tip, turn=None, long=0.17):
    out = [(0.0, 0.0), (0.022, -long * 0.25), (0.024, -long * 0.7), (0.0, -long), (-0.016, -long * 0.72), (-0.016, -long * 0.25)]
    f = blade(out, 0.0035, 0.5, 0, edge=0.002)
    if turn is not None:
        f = turned(f, turn)
    f = moved(f, at)
    a = V(*at); m = long + 0.03
    def paint(P, N):
        return mix(tip, color, step(0.25, 0.6, (a[1] - P[:, 1]) / long))
    return Part(f, a - m, a + m, 0.0032, 120, paint, 0.9, name="feather", shade=0.01)


# ---- the tools

def axe():
    edge = [(-0.075, 0.50), (0.02, 0.555), (0.13, 0.60), (0.205, 0.60), (0.235, 0.49), (0.20, 0.375), (0.12, 0.40), (0.02, 0.43), (-0.075, 0.455)]
    head = chipped(blade(edge, 0.040, 0.62), 0.055, 0.007, 5)
    return [shaft([(0, -0.20, -0.015), (0, 0.02, 0.0), (0, 0.30, 0.008), (0, 0.62, 0.0)], [0.026, 0.022, 0.021, 0.027], seed=1),
            piece(head, (-0.06, 0.34, -0.10), (0.06, 0.64, 0.26), 700, stone(seed=2), 0.75, sharp=0.35),
            cross(0.49, 0.043, 0.058), lashing(0.415, 0.445, 0.026), lashing(0.545, 0.575, 0.028),
            lashing(-0.05, 0.05, 0.0225, 0.0045, (0.62, 0.42, 0.26))]


def iron_axe():
    edge = [(-0.055, 0.545), (0.0, 0.55), (0.05, 0.545), (0.12, 0.575), (0.205, 0.625), (0.235, 0.53), (0.232, 0.43), (0.185, 0.315), (0.13, 0.40), (0.06, 0.455), (0.0, 0.46), (-0.055, 0.465)]
    head = blend(0.012, blade(edge, 0.026, 0.42), box((0, 0.505, -0.005), (0.032, 0.05, 0.045), 0.012))
    return [shaft([(0, -0.24, 0.035), (0, -0.17, 0.0), (0, 0.05, -0.008), (0, 0.32, 0.012), (0, 0.58, 0.0)], [0.029, 0.023, 0.021, 0.021, 0.023], (0.62, 0.37, 0.18), seed=3),
            piece(head, (-0.05, 0.29, -0.08), (0.05, 0.65, 0.26), 1100, forged(edge, 0, 0.034, 3), 0.36, 0.45, voxel=0.003, sharp=0.7),
            leather(-0.13, 0.07, 0.0255), piece(ring((0, 0.452, 0.004), 1, 0.024, 0.006), (-0.05, 0.43, -0.05), (0.05, 0.475, 0.05), 200, flat((0.72, 0.52, 0.26)), 0.4, 0.4)]


def pickaxe():
    arc = curve([(0, 0.415, -0.27), (0, 0.52, -0.14), (0, 0.555, 0.0), (0, 0.52, 0.15), (0, 0.40, 0.29)], 6)
    rad = np.interp(np.linspace(0, 1, len(arc)), [0, 0.3, 0.5, 0.7, 1], [0.006, 0.036, 0.046, 0.036, 0.006])
    head = chipped(path(arc, rad), 0.05, 0.008, 1)
    return [shaft([(0, -0.20, 0.01), (0, 0.05, 0.0), (0, 0.32, -0.008), (0, 0.64, 0.0)], [0.027, 0.022, 0.022, 0.027], seed=5),
            piece(head, (-0.07, 0.36, -0.31), (0.07, 0.63, 0.33), 750, stone(seed=6), 0.75, sharp=0.35),
            cross(0.55, 0.047, 0.055), lashing(0.455, 0.49, 0.026), lashing(0.605, 0.63, 0.028),
            lashing(-0.05, 0.05, 0.0225, 0.0045, (0.62, 0.42, 0.26))]


def iron_pickaxe():
    arc = curve([(0, 0.40, -0.30), (0, 0.515, -0.16), (0, 0.55, 0.0), (0, 0.515, 0.16), (0, 0.40, 0.30)], 7)
    square = lambda P: np.maximum(np.abs(P[:, 0]) - np.interp(np.abs(P[:, 2]), [0, 0.08, 0.30], [0.024, 0.021, 0.005]), path(arc, np.interp(np.linspace(0, 1, len(arc)), [0, 0.35, 0.5, 0.65, 1], [0.006, 0.027, 0.034, 0.027, 0.006]))(P))
    head = blend(0.01, square, box((0, 0.54, 0), (0.034, 0.052, 0.040), 0.009))
    def paint(P, N):
        return mix(forged(None, seed=5)(P, N), EDGE, step(0.215, 0.255, np.abs(P[:, 2])))
    return [shaft([(0, -0.24, 0.0), (0, -0.18, 0.0), (0, 0.05, -0.005), (0, 0.35, 0.004), (0, 0.63, 0.0)], [0.029, 0.023, 0.021, 0.022, 0.026], (0.62, 0.37, 0.18), seed=7),
            piece(head, (-0.05, 0.37, -0.33), (0.05, 0.62, 0.33), 1000, paint, 0.36, 0.45, voxel=0.0032, sharp=0.7),
            leather(-0.13, 0.07, 0.0255), piece(ring((0, 0.475, 0), 1, 0.024, 0.006), (-0.05, 0.45, -0.05), (0.05, 0.50, 0.05), 200, flat((0.72, 0.52, 0.26)), 0.4, 0.4)]


def spear():
    leaf = [(0.0, 1.45), (0.048, 1.30), (0.066, 1.19), (0.036, 1.10), (0.020, 1.04), (-0.020, 1.04), (-0.036, 1.10), (-0.066, 1.19), (-0.048, 1.30)]
    head = chipped(blade(leaf, 0.021, 0.45), 0.036, 0.0045, 9)
    return [shaft([(0, -0.46, 0.0), (0, 0.0, 0.004), (0, 0.6, -0.006), (0, 1.12, 0.0)], [0.017, 0.0185, 0.018, 0.019], tris=800, seed=11),
            piece(head, (-0.04, 1.02, -0.09), (0.04, 1.48, 0.09), 600, stone((0.50, 0.55, 0.62), 12), 0.5, sharp=0.32),
            lashing(1.035, 1.115, 0.0215, 0.0055), lashing(-0.06, 0.07, 0.0185, 0.0045, (0.62, 0.42, 0.26)),
            feather((0.018, 1.03, 0.012), (0.80, 0.24, 0.17), (0.93, 0.86, 0.72), rz(0.16)), feather((-0.018, 1.02, -0.012), (0.62, 0.42, 0.27), (0.93, 0.86, 0.72), rz(-0.2))]


def iron_spear():
    leaf = [(0.0, 1.50), (0.030, 1.37), (0.052, 1.24), (0.044, 1.17), (0.016, 1.11), (-0.016, 1.11), (-0.044, 1.17), (-0.052, 1.24), (-0.030, 1.37)]
    rib = limb((0, 1.09, 0), (0, 1.44, 0), 0.012, 0.004)
    head = blend(0.008, blade(leaf, 0.012, 0.34), rib, limb((0, 0.96, 0), (0, 1.12, 0), 0.0245, 0.017))
    lug = blend(0.006, limb((0, 1.045, -0.07), (0, 1.03, 0), 0.007, 0.011), limb((0, 1.045, 0.07), (0, 1.03, 0), 0.007, 0.011))
    return [shaft([(0, -0.50, 0.0), (0, 0.0, 0.0), (0, 0.6, 0.0), (0, 1.0, 0.0)], [0.018, 0.0185, 0.0185, 0.019], (0.55, 0.32, 0.16), 700, seed=13, knobs=0.0006),
            piece(head, (-0.04, 0.95, -0.07), (0.04, 1.52, 0.07), 1000, forged(leaf, 0, 0.022, 14), 0.32, 0.5, voxel=0.0028, sharp=0.7),
            piece(lug, (-0.03, 1.0, -0.09), (0.03, 1.07, 0.09), 200, forged(None, seed=15), 0.36, 0.45),
            piece(limb((0, -0.53, 0), (0, -0.45, 0), 0.012, 0.0225), (-0.035, -0.56, -0.035), (0.035, -0.42, 0.035), 200, forged(None, seed=16), 0.36, 0.45),
            leather(-0.10, 0.10, 0.022), leather(0.80, 0.90, 0.0215, 400, (0.62, 0.20, 0.14))]


def _bow_arc(reach, tall, back, recurve):
    pts = []
    for i in range(17):
        a = -1.0 + i / 8.0
        z = 0.03 - back * abs(a) ** 1.8 + recurve * max(abs(a) - 0.74, 0) / 0.26
        pts.append((0, a * tall, z))
    return pts


def bow():
    pts = _bow_arc(0, 0.66, 0.30, 0.0)
    rad = [0.011 + 0.010 * (1 - abs(i - 8) / 8.0) for i in range(17)]
    limbs = path(pts, rad); f = lambda P: limbs(P) + noise(P, 0.06, 21) * 0.0016
    z = pts[0][2]
    return [piece(f, (-0.035, -0.69, -0.32), (0.035, 0.69, 0.07), 900, wood((0.62, 0.42, 0.24), 21, True), 0.8, voxel=0.0042, sharp=None),
            piece(path([(0, -0.645, z + 0.012), (0, 0.645, z + 0.012)], 0.0035), (-0.012, -0.66, z - 0.01), (0.012, 0.66, z + 0.03), 90, flat((0.93, 0.90, 0.80)), 0.9, voxel=0.0025, sharp=None),
            lashing(-0.055, 0.065, 0.0235, 0.0055, ROPE, z=0.028), lashing(0.61, 0.635, 0.0145, 0.004, ROPE, z=pts[-1][2] + 0.022, tris=250), lashing(-0.635, -0.61, 0.0145, 0.004, ROPE, z=pts[0][2] + 0.022, tris=250)]


def iron_bow():
    pts = _bow_arc(0, 0.70, 0.36, 0.13)
    rad = [0.0105 + 0.010 * (1 - abs(i - 8) / 8.0) for i in range(17)]
    limbs = path(pts, rad)
    z = pts[2][2] + 0.0
    plates = []
    for s in (0, 1):
        p = pts[1:6] if s == 0 else pts[11:16]
        r = rad[1:6] if s == 0 else rad[11:16]
        front = [(0, q[1], q[2] + 0.007) for q in p]
        plates.append(piece(path(front, [x + 0.0005 for x in r]), (-0.04, min(q[1] for q in p) - 0.03, -0.36), (0.04, max(q[1] for q in p) + 0.03, 0.06), 350, forged(None, seed=23 + s), 0.32, 0.5, voxel=0.0035))
    tip = [ball((0, y * 0.70, pts[0][2]), (0.013, 0.02, 0.013)) for y in (-1, 1)]
    return [piece(limbs, (-0.035, -0.74, -0.36), (0.035, 0.74, 0.07), 900, wood((0.40, 0.21, 0.12), 22), 0.55, voxel=0.0042, sharp=None)] + plates + [
            piece(union(*tip), (-0.03, -0.75, -0.30), (0.03, 0.75, -0.05), 240, flat((0.86, 0.66, 0.30)), 0.35, 0.5),
            piece(path([(0, -0.66, z), (0, 0.66, z)], 0.0035), (-0.012, -0.68, z - 0.02), (0.012, 0.68, z + 0.02), 90, flat((0.95, 0.93, 0.86)), 0.9, voxel=0.0025, sharp=None),
            moved_part(leather(-0.065, 0.075, 0.026, 700, (0.62, 0.20, 0.14)), (0, 0, 0.028)),
            piece(blend(0.004, ring((0, 0.088, 0.027), 1, 0.024, 0.006), ring((0, -0.078, 0.027), 1, 0.024, 0.006)), (-0.04, -0.10, -0.02), (0.04, 0.11, 0.07), 300, flat((0.86, 0.66, 0.30)), 0.35, 0.5)]


def moved_part(p, by):
    f = p.f; paint = p.paint; b = V(*by)
    p.f = moved(f, by); p.paint = lambda P, N: paint(P - b, N)
    p.lo = np.array(p.lo) + b; p.hi = np.array(p.hi) + b
    return p


def _arrow(tip, vane, seed):
    parts = [shaft([(0, -0.50, 0), (0, 0.0, 0.0), (0, 0.33, 0)], 0.0095, (0.70, 0.50, 0.30), 200, seed, 0.0004)]
    for k in range(3):
        out = [(0.006, -0.29), (0.050, -0.36), (0.052, -0.46), (0.030, -0.49), (0.006, -0.47)]
        parts.append(piece(turned(blade(out, 0.004, 0.5, 0, edge=0.0025), ry(k * 2.094)), (-0.06, -0.51, -0.06), (0.06, -0.27, 0.06), 110, flat(vane[k % len(vane)], k), 0.9, sharp=None, shade=0.01))
    return parts + tip


def arrow():
    head = [(0.0, 0.46), (0.032, 0.37), (0.012, 0.35), (0.010, 0.31), (-0.010, 0.31), (-0.012, 0.35), (-0.032, 0.37)]
    return _arrow([piece(chipped(blade(head, 0.013, 0.5), 0.022, 0.0025, 3), (-0.025, 0.29, -0.05), (0.025, 0.48, 0.05), 260, stone((0.50, 0.55, 0.62), 2), 0.5, voxel=0.0025, sharp=0.32),
                   lashing(0.295, 0.335, 0.0125, 0.0035, tris=260)], [(0.92, 0.86, 0.74), (0.60, 0.40, 0.25)], 31)


def iron_arrow():
    head = [(0.0, 0.485), (0.022, 0.41), (0.036, 0.345), (0.010, 0.365), (-0.010, 0.365), (-0.036, 0.345), (-0.022, 0.41)]
    return _arrow([piece(blend(0.004, blade(head, 0.010, 0.4), limb((0, 0.30, 0), (0, 0.42, 0), 0.0135, 0.006)), (-0.025, 0.28, -0.05), (0.025, 0.50, 0.05), 320, forged(head, 0, 0.014, 2), 0.3, 0.5, voxel=0.0025, sharp=0.7)],
                  [(0.80, 0.22, 0.17), (0.95, 0.92, 0.86)], 32)


def hoe():
    # The blade hangs from the end of the shaft and faces the ground in front.
    plate = [(-0.028, 0.80), (0.05, 0.845), (0.15, 0.80), (0.215, 0.715), (0.17, 0.70), (0.06, 0.745), (-0.028, 0.755)]
    wide = lambda P: np.maximum(np.abs(P[:, 0]) - np.interp(P[:, 2], [0.0, 0.08, 0.2], [0.03, 0.075, 0.092]), 0)
    base = blade(plate, 0.2, 9.0)
    slab = lambda P: np.maximum(base(P), np.abs(P[:, 0]) - np.interp(P[:, 2], [0.0, 0.08, 0.2], [0.03, 0.075, 0.092]))
    head = chipped(slab, 0.05, 0.007, 12)
    return [shaft([(0, -0.32, 0.0), (0, 0.0, 0.004), (0, 0.45, -0.006), (0, 0.86, 0.0)], [0.023, 0.020, 0.020, 0.024], seed=41),
            piece(head, (-0.11, 0.67, -0.05), (0.11, 0.87, 0.24), 650, stone(seed=42), 0.75, sharp=0.35),
            cross(0.78, 0.034, 0.045), lashing(0.70, 0.735, 0.024), lashing(0.825, 0.845, 0.025), lashing(-0.05, 0.05, 0.0215, 0.0045, (0.62, 0.42, 0.26))]


def iron_hoe():
    out = [(0.13, -0.045), (0.155, -0.085), (0.265, -0.105), (0.272, 0.0), (0.265, 0.105), (0.155, 0.085), (0.13, 0.045)]
    # A plate drawn flat, then tipped to bite the ground.
    plate = turned(moved(blade(out, 0.007, 0.35, 1, edge=0.0015), (0, 0, -0.13)), rx(0.95))
    plate = moved(plate, (0, 0.80, 0.115))
    neck = path(curve([(0, 0.79, 0.0), (0, 0.835, 0.055), (0, 0.80, 0.125)], 6), 0.0125)
    head = blend(0.012, plate, neck, limb((0, 0.70, 0), (0, 0.80, 0), 0.0275, 0.0225))
    def paint(P, N):
        return mix(forged(None, seed=44)(P, N), EDGE, 1 - step(0.695, 0.720, P[:, 1] + (P[:, 2] < 0.05) * 1.0))
    return [shaft([(0, -0.36, 0.0), (0, 0.0, 0.0), (0, 0.45, 0.0), (0, 0.76, 0.0)], [0.023, 0.0205, 0.0205, 0.021], (0.62, 0.37, 0.18), seed=43, knobs=0.0006),
            piece(head, (-0.12, 0.65, -0.05), (0.12, 0.87, 0.26), 900, paint, 0.36, 0.45, voxel=0.0032, sharp=0.7), leather(-0.09, 0.09, 0.0245)]


def rod():
    tip = (0, 1.29, 0.54)
    return [shaft([(0, -0.26, -0.07), (0, 0.0, 0.0), (0, 0.45, 0.13), (0, 0.9, 0.30), tip], [0.021, 0.018, 0.0135, 0.0095, 0.006], (0.68, 0.49, 0.29), 700, seed=51),
            turned_part(lashing(-0.06, 0.09, 0.0195, 0.0045, ROPE), rx(0.27)), turned_part(lashing(0.42, 0.44, 0.0145, 0.004, (0.80, 0.24, 0.17), tris=250), rx(0.275)),
            piece(path([tip, (0, 1.21, 0.565), (0, 1.16, 0.55)], 0.003), (-0.012, 1.14, 0.52), (0.012, 1.31, 0.59), 80, flat((0.95, 0.93, 0.88)), voxel=0.0025, sharp=None)]


def turned_part(p, m):
    f = p.f; paint = p.paint; m = np.asarray(m, np.float32)
    corners = np.array([[x, y, z] for x in (p.lo[0], p.hi[0]) for y in (p.lo[1], p.hi[1]) for z in (p.lo[2], p.hi[2])]) @ m.T
    p.f = turned(f, m); p.paint = lambda P, N: paint(P @ m, N @ m)
    p.lo, p.hi = corners.min(0), corners.max(0)
    return p


def iron_rod():
    tip = (0, 1.29, 0.54)
    line = curve([(0, -0.02, -0.005), (0, 0.45, 0.13), (0, 0.9, 0.30), tip], 5)
    guides = union(*[moved(ring((0, 0, 0), 1, 0.013, 0.0032), (0, y, z - 0.018 + 0.036)) for y, z in ((0.42, 0.12), (0.72, 0.228), (1.0, 0.348), (1.22, 0.48))])
    reel = turned(blend(0.003, box((0.0, 0.17, 0.085), (0.024, 0.042, 0.042), 0.018), ring((0.026, 0.17, 0.085), 0, 0.038, 0.006), ring((-0.026, 0.17, 0.085), 0, 0.038, 0.006),
                        limb((0.02, 0.17, 0.085), (0.052, 0.17, 0.085), 0.006, 0.006), limb((0.052, 0.17, 0.085), (0.052, 0.21, 0.085), 0.005, 0.005), limb((0, 0.17, 0.04), (0, 0.17, 0.0), 0.009, 0.009)), rx(0.0))
    return [shaft([(0, -0.02, -0.006), (0, 0.45, 0.13), (0, 0.9, 0.30), tip], [0.0165, 0.0125, 0.009, 0.0055], (0.33, 0.17, 0.10), 600, seed=53, knobs=0.0),
            piece(path([(0, -0.28, -0.075), (0, 0.10, 0.028)], [0.022, 0.0205]), (-0.03, -0.32, -0.11), (0.03, 0.13, 0.06), 350, lambda P, N: mix((0.86, 0.68, 0.46), (0.70, 0.50, 0.32), step(0.2, 0.9, noise(P, 0.012, 9))), 0.9, sharp=None),
            piece(reel, (-0.045, 0.10, -0.02), (0.075, 0.24, 0.15), 900, forged(None, seed=54), 0.3, 0.5, voxel=0.0028, sharp=0.7),
            piece(guides, (-0.025, 0.38, 0.08), (0.025, 1.26, 0.53), 320, flat((0.86, 0.66, 0.30)), 0.35, 0.5, voxel=0.0028, sharp=None),
            piece(path([(0, -0.31, -0.083), (0, -0.27, -0.072)], 0.0245), (-0.035, -0.35, -0.12), (0.035, -0.23, -0.03), 160, forged(None, seed=55), 0.35, 0.5),
            piece(path([tip, (0, 1.21, 0.565), (0, 1.16, 0.55)], 0.003), (-0.012, 1.14, 0.52), (0.012, 1.31, 0.59), 80, flat((0.95, 0.93, 0.88)), voxel=0.0025, sharp=None)]


def _can(metal):
    c = (0, 0.05)
    def body(P):
        q = np.sqrt(P[:, 0] ** 2 + (P[:, 2] - c[1]) ** 2)
        r = np.interp(P[:, 1], [-0.32, -0.02], [0.128, 0.108])
        if not metal:
            a = np.arctan2(P[:, 0], P[:, 2] - c[1])
            r = r - 0.0045 * (np.abs(np.sin(a * 7)) < 0.10)
        d = np.maximum(q - r, np.maximum(-0.30 - P[:, 1], P[:, 1] + 0.03))
        hollow = np.maximum(q - r + 0.012, -0.07 - P[:, 1])
        return np.maximum(d, -hollow)
    spout = path(curve([(0, -0.24, 0.15), (0, -0.14, 0.24), (0, -0.01, 0.33)], 6), np.linspace(0.026, 0.017, 13))
    rose = turned(lambda P: np.maximum(np.sqrt((P[:, 0]) ** 2 + (P[:, 2]) ** 2) - np.interp(P[:, 1], [-0.03, 0.03], [0.016, 0.042]), np.abs(P[:, 1]) - 0.028), rx(0.75))
    rose = moved(rose, (0, 0.012, 0.35))
    hoops = blend(0.002, ring((0, -0.26, c[1]), 1, 0.125, 0.0085, 1.5), ring((0, -0.07, c[1]), 1, 0.1125, 0.0085, 1.5))
    handle = path(curve([(0, -0.055, c[1] - 0.10), (0, 0.0, c[1] - 0.085), (0, 0.012, 0.0), (0, 0.012, c[1] + 0.04), (0, -0.01, c[1] + 0.085), (0, -0.06, c[1] + 0.10)], 6), 0.0125)
    back = path(curve([(0, -0.09, c[1] - 0.105), (0, -0.10, c[1] - 0.18), (0, -0.20, c[1] - 0.18), (0, -0.24, c[1] - 0.115)], 6), 0.010)
    if metal:
        tin = lambda P, N: mix(mix((0.40, 0.56, 0.62), (0.52, 0.70, 0.75), 0.5 + 0.5 * noise(P, 0.06, 61)), (0.62, 0.42, 0.30), step(0.45, 0.95, noise(P, 0.05, 63)) * 0.35)
        trim = forged(None, seed=62)
        return [piece(body, (-0.15, -0.33, -0.10), (0.15, 0.0, 0.20), 900, tin, 0.35, 0.35, voxel=0.0045, sharp=0.7),
                piece(blend(0.006, spout, rose), (-0.06, -0.28, 0.12), (0.06, 0.07, 0.41), 500, tin, 0.35, 0.35, voxel=0.0038, sharp=0.7),
                piece(union(hoops, handle, back), (-0.15, -0.29, -0.16), (0.15, 0.05, 0.20), 1200, trim, 0.35, 0.45, voxel=0.0042, sharp=None)]
    return [piece(body, (-0.15, -0.33, -0.10), (0.15, 0.0, 0.20), 1100, wood((0.66, 0.45, 0.26), 61, True), 0.8, voxel=0.0045, sharp=0.7),
            piece(blend(0.006, spout, rose), (-0.06, -0.28, 0.12), (0.06, 0.07, 0.41), 450, wood((0.55, 0.36, 0.20), 64), 0.8, voxel=0.0038, sharp=0.7),
            piece(union(hoops, grow(back, 0.001)), (-0.15, -0.29, -0.16), (0.15, -0.03, 0.20), 800, flat(ROPE, 3, 0.2), 0.9, voxel=0.0042, sharp=None),
            piece(grow(handle, 0.002), (-0.03, -0.08, -0.09), (0.03, 0.04, 0.19), 400, wood(DARK, 65), 0.8, voxel=0.0042, sharp=None)]


def can(): return _can(False)
def iron_can(): return _can(True)


def torch():
    """A knotty branch with rags wound round the top, soaked and scorched. The flame stands on it: see Torch.FLAME."""
    core = blend(0.012, limb((0, 0.25, 0.004), (0, 0.43, 0.004), 0.034, 0.046), ball((0, 0.44, 0.004), (0.043, 0.032, 0.043)))
    head = lambda P: core(P) + noise(P, 0.022, 71) * 0.0035 + np.abs(np.sin((P[:, 1] + P[:, 0] * 0.35 + P[:, 2] * 0.2) * 95)) * 0.0035
    def rags(P, N):
        c = mix((0.72, 0.60, 0.42), (0.50, 0.38, 0.25), 0.5 + 0.5 * noise(P, 0.02, 72))
        c = mix(c, (0.09, 0.07, 0.06), step(0.30, 0.40, P[:, 1] + noise(P, 0.03, 73) * 0.03))
        return mix(c, (0.85, 0.30, 0.08), step(0.42, 0.47, P[:, 1] + noise(P, 0.018, 74) * 0.02) * 0.75)
    return [shaft([(0, -0.30, 0.004), (0.004, 0.0, 0.0), (-0.005, 0.18, 0.004), (0, 0.32, 0.004)], [0.021, 0.0195, 0.022, 0.024], (0.50, 0.33, 0.20), seed=70, knobs=0.004),
            piece(head, (-0.06, 0.22, -0.06), (0.06, 0.49, 0.06), 900, rags, 0.95, voxel=0.0035, sharp=0.9),
            lashing(0.245, 0.262, 0.036), lashing(0.325, 0.336, 0.0425, color=(0.30, 0.22, 0.15))]


ALL = [torch, axe, iron_axe, pickaxe, iron_pickaxe, spear, iron_spear, bow, iron_bow, arrow, iron_arrow, hoe, iron_hoe, rod, iron_rod, can, iron_can]

if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    os.makedirs(OUT, exist_ok=True)
    for make in ALL:
        if want and make.__name__ not in want:
            continue
        clear()
        ob = join([p.build(material(p.rough, p.metal)) for p in make()], make.__name__)
        export(os.path.join(OUT, make.__name__ + ".glb"))
        print("MADE", make.__name__, len(ob.data.polygons), "triangles")
