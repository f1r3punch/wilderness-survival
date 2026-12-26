"""The trader: a friendly older man with a grey beard, a straw hat and a leather apron, as models/trader.glb.
He has the camper's bones, so scripts/woman.gd moves him just like her; his boots and hands are made the same way as hers.
Run:  blender -b --factory-startup -P tools/blender/make_trader.py
then: godot --path . --headless --import"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_camper import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "trader.glb")

GREY = (0.62, 0.58, 0.53); GREEN = (0.30, 0.47, 0.40); BROWN = (0.40, 0.31, 0.23)
LEATHER = (0.56, 0.36, 0.21); STRAW = (0.90, 0.75, 0.45); RED = (0.74, 0.24, 0.18)

# ---- his head: a broader jaw and a bigger nose than hers
skull = blend(0.03, ball((0, 1.603, -0.014), (0.0755, 0.090, 0.092)), ball((0, 1.545, 0.022), (0.0610, 0.0640, 0.0600)))
face = blend(0.016, skull, ball((0, 1.496, 0.050), (0.030, 0.020, 0.024)), mirror(ball((0.040, 1.563, 0.043), (0.027, 0.024, 0.024))))
face = carve(face, mirror(ball((0.0305, 1.594, 0.101), (0.0200, 0.0130, 0.022))), 0.012)
face = blend(0.010, face, mirror(limb((0.012, 1.6165, 0.0785), (0.048, 1.6165, 0.0590), 0.0085, 0.0065)))
face = blend(0.009, face, limb((0, 1.602, 0.0795), (0, 1.5640, 0.1030), 0.0075, 0.0120), mirror(ball((0.0110, 1.5605, 0.0910), 0.0085)))
face = blend(0.005, face, mirror(limb((0, 1.5250, 0.0785), (0.019, 1.5305, 0.0700), 0.0058, 0.0040)), mirror(limb((0.017, 1.5830, 0.0795), (0.044, 1.5850, 0.0660), 0.0048, 0.0042)))
ears = mirror(carve(ball((0.0785, 1.576, -0.012), (0.010, 0.029, 0.018)), ball((0.088, 1.578, -0.006), (0.006, 0.019, 0.010)), 0.004))
head_shape = head_space(blend(0.006, face, ears))
skin_m = blend(0.018, head_shape, limb((0, 1.36, -0.030), (0, 1.52, -0.010), 0.060, 0.054))


def skin_m_paint(P, N):
    q = (P - V(*HC)) / H + V(*HC); x = np.abs(q[:, 0]); y = q[:, 1]; z = q[:, 2]
    base = np.array(SKIN) * V(0.96, 0.93, 0.90)
    c = mix(base, base * V(1.03, 1.05, 1.06), 0.5 + 0.5 * noise(P, 0.05, 2))
    c = mix(c, (0.90, 0.47, 0.37), np.exp(-(((x - 0.043) / 0.020) ** 2 + ((y - 1.562) / 0.015) ** 2)) * (z > 0.02) * 0.55)
    c = mix(c, (0.90, 0.48, 0.38), np.exp(-((x / 0.016) ** 2 + ((y - 1.564) / 0.014) ** 2)) * (z > 0.085) * 0.55)
    c = mix(c, (0.76, 0.42, 0.35), step(1.25, 0.80, np.sqrt((x / 0.020) ** 2 + ((y - 1.5255 - x * 0.28) / 0.0062) ** 2)) * (z > 0.055) * 0.7)
    crow = np.exp(-((x - 0.056) / 0.007) ** 2) * (np.sin((y - 1.59) * 900) > 0.55) * (np.abs(y - 1.592) < 0.013) * (z > 0.02)
    c = mix(c, base * 0.72, crow * 0.45)  # laughing lines beside his eyes
    socket = np.exp(-(((x - 0.0305) / 0.021) ** 2 + ((y - 1.597) / 0.013) ** 2)) * (z > 0.045)
    return mix(c, (0.68, 0.41, 0.31), socket * 0.45)


def lids_m(P):
    best = None
    for s in (-1, 1):
        d = P - eye_at(s).astype(np.float32)
        v = np.abs(np.linalg.norm(d, axis=1) - 0.0184) - 0.0014
        cut = (d * V(0, -0.86, 0.51)).sum(axis=1) + 0.0012 - 0.10 * np.abs(d[:, 0]) + 0.0003 * s
        v = np.maximum(v, cut)
        best = v if best is None else np.minimum(best, v)
    return best


def hairs(P, N):
    s = np.sin(P[:, 0] * 420 + noise(P, 0.03, 7) * 3) * 0.6 + np.sin(P[:, 1] * 160 + noise(P, 0.02, 8) * 4) * 0.4
    return mix(np.array(GREY) * 0.74, np.minimum(np.array(GREY) * 1.32, 1), 0.5 + 0.5 * s)


ruffled = lambda f, much: (lambda P: f(P) + much * (np.sin(P[:, 0] * 420 + noise(P, 0.03, 7) * 3) + noise(P, 0.018, 9)))
short = carve(grow(ball((0, 1.603, -0.016), (0.0755, 0.0900, 0.092)), 0.0085), blend(0.014, face_hole, ball((0, 1.475, 0.0), (0.13, 0.060, 0.14))), 0.006)
sideburns = mirror(limb((0.0745, 1.600, 0.012), (0.0700, 1.545, 0.020), 0.0085, 0.0110))
cheeks = blend(0.012, ball((0, 1.492, 0.048), (0.058, 0.034, 0.052)), mirror(limb((0.070, 1.560, 0.012), (0.050, 1.505, 0.040), 0.015, 0.023)))
beard = both(grow(face, 0.0115), cheeks, 0.010)
beard = blend(0.012, beard, limb((0, 1.487, 0.062), (0, 1.458, 0.062), 0.024, 0.011, (1.25, 1, 0.8)))
moustache = mirror(path(curve([(0.001, 1.5430, 0.0980), (0.017, 1.5425, 0.0940), (0.035, 1.5355, 0.0810), (0.051, 1.5400, 0.0680)], 5), np.interp(np.linspace(0, 1, 16), [0, 0.4, 1], [0.0075, 0.0098, 0.0025])))
whiskers = head_space(ruffled(blend(0.004, blend(0.008, short, sideburns, beard), moustache), 0.0009))
brow_m = [(0.0120, 1.6225, 0.090), (0.0270, 1.6275, 0.086), (0.0420, 1.6235, 0.077), (0.0530, 1.6135, 0.065)]
brows_m = head_space(ruffled(mirror(path(snug(curve(brow_m, 5), face, 0.0012), np.interp(np.linspace(0, 1, 16), [0, 0.4, 1], [0.0042, 0.0050, 0.0018]))), 0.0004))

# ---- straw hat, pushed back a little so you can see his face
HAT = (0, 1.668, -0.014)
def hat_raw(P):
    x, y, z = P[:, 0], P[:, 1] - HAT[1], P[:, 2] - HAT[2]
    r = np.sqrt(x * x + (z / 1.08) ** 2)
    curl = 0.10 * np.maximum(r - 0.10, 0) - 1.4 * np.maximum(r - 0.12, 0) ** 2 + 0.004 * np.sin(np.arctan2(x, z) * 3 + 1)
    brim = np.maximum(r - 0.192, np.abs(y + curl) - 0.0045)
    wide = 0.0985 - 0.17 * np.maximum(y, 0)
    crown = np.maximum((r - wide) * 0.98, np.maximum(y - 0.090 + 0.35 * np.maximum(0.030 - np.abs(x), 0) * (z > -0.04), -y - 0.004))
    return smin(brim, crown, 0.010) + 0.0009 * np.sin(r * 900) * (y < 0.012)
tilt = rx(-0.20)
hat = head_space(turned(hat_raw, tilt, HAT))
band_raw = lambda P: np.maximum(np.abs(hat_raw(P) - 0.0015) - 0.0035, np.abs(P[:, 1] - HAT[1] - 0.026) - 0.0125)
hat_band = head_space(turned(band_raw, tilt, HAT))
def straw_paint(P, N):
    q = (P - V(*HC)) / H + V(*HC); q = (q - V(*HAT)) @ tilt
    r = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2); a = np.arctan2(q[:, 0], q[:, 2])
    weave = np.sin(np.where(q[:, 1] > 0.012, q[:, 1], r) * 700) * 0.6 + np.sin(a * 60) * 0.4
    return mix(np.array(STRAW) * 0.78, np.minimum(np.array(STRAW) * 1.12, 1), 0.5 + 0.5 * weave)

# ---- a stout body in a green shirt with a leather apron
belly = ball((0, 1.100, 0.022), (0.138, 0.140, 0.118))
trunk_m = blend(0.05, ball((0, 1.265, -0.004), (0.142, 0.150, 0.100)), belly, shoulders, ball((0, 0.965, -0.004), (0.148, 0.100, 0.108)))
shirt_m = both(lambda P: trunk_m(P) - 0.012 + 0.0040 * noise(P * V(1, 1.5, 1), 0.075, 31), lambda P: np.maximum(0.925 - P[:, 1], P[:, 1] - 1.430), 0.010)
collar = mirror(path(curve([(0, 1.452, -0.080), (0.054, 1.447, -0.040), (0.058, 1.434, 0.015), (0.056, 1.420, 0.040)], 6), 0.0135))
shirt_m = blend(0.006, shirt_m, collar)
legs_m = mirror(leg)
around_m = blend(0.03, trunk_m, legs_m)
outline = lambda P: np.maximum(np.abs(P[:, 0]) - np.interp(P[:, 1], [0.60, 1.08, 1.14, 1.32, 1.34], [0.150, 0.150, 0.100, 0.078, 0.074]).astype(np.float32), np.maximum(0.610 - P[:, 1], P[:, 1] - 1.325))
def hang(P):
    """The apron lies on his belly and hangs straight down from there."""
    Q = P.copy(); Q[:, 1] = np.maximum(P[:, 1], 1.075)
    return np.where(P[:, 1] < 1.075, np.minimum(trunk_m(Q), around_m(P)), trunk_m(P))
apron = both(lambda P: np.abs(hang(P) - 0.0215 + 0.0025 * noise(P * V(1.6, 0.5, 1), 0.09, 35)) - 0.0050, lambda P: np.maximum(outline(P), 0.012 - P[:, 2]), 0.004)
apron_pocket = both(lambda P: np.abs(hang(P) - 0.0290) - 0.0045, lambda P: np.maximum(np.maximum(np.abs(P[:, 0]) - 0.078, np.abs(P[:, 1] - 0.965) - 0.055), 0.012 - P[:, 2]), 0.004)
apron_all = blend(0.003, apron, apron_pocket)
def apron_paint(P, N):
    c = mix(np.array(LEATHER) * 0.80, np.array(LEATHER) * 1.18, 0.5 + 0.5 * noise(P, 0.07, 36))
    stitch = (np.abs(outline(P) + 0.010) < 0.0028) & (np.sin((P[:, 0] + P[:, 1]) * 480) > -0.2)
    seam = (np.abs(P[:, 1] - 1.012) < 0.004) & (np.abs(P[:, 0]) < 0.078) | (np.abs(P[:, 0]) < 0.0025) & (np.abs(P[:, 1] - 0.965) < 0.052)
    return mix(mix(c, (0.92, 0.78, 0.55), stitch * 0.6), np.array(LEATHER) * 0.55, seam * 0.7)
loop_line = snug(curve([(0.068, 1.315, 0.115), (0.074, 1.385, 0.060), (0.070, 1.440, -0.010), (0.045, 1.440, -0.070), (0, 1.440, -0.092)], 7), lambda P: trunk_m(P) - 0.012, 0.005)
ties = lambda P: np.maximum(np.abs(trunk_m(P) - 0.0175) - 0.0050, np.abs(P[:, 1] - 1.085) - 0.0100)
apron_straps = blend(0.003, mirror(path(loop_line, 0.0085)), ties)
knot = blend(0.004, ball((0, 1.085, -0.122), (0.014, 0.012, 0.010)), mirror(path([(0.004, 1.086, -0.124), (0.040, 1.104, -0.128), (0.044, 1.078, -0.128), (0.004, 1.083, -0.124)], 0.0055)), mirror(limb((0.004, 1.080, -0.124), (0.022, 1.010, -0.126), 0.0055, 0.0065)))

def sleeve_m_paint(P, N):
    c = cloth(GREEN, 43)(P, N)
    return mix(c, np.array(GREEN) * 0.72, (P[:, 1] < 0.930) * 0.8)

stout = blend(0.022, both(grow(trunk_m, 0.004), lambda P: np.maximum(P[:, 1] - 1.02, 0.88 - P[:, 1]), 0.02), legs_m)
kerchief = scarf
brass_pin = ball((0.070, 1.300, 0.128), (0.010, 0.010, 0.006))

def boots(name):
    return next(p for p in PIECES if p[9] == name)

TRADER = [
    (skin_m, (-0.12, 1.37, -0.13), (0.12, 1.73, 0.14), 0.0030, 2600, skin_m_paint, 0.65, 0, one("head"), "skin"),
    (eyes, (-0.07, 1.57, 0.03), (0.07, 1.65, 0.12), 0.0016, 900, eyes_paint, 0.18, 0, one("head"), "eyes"),
    (lids_m, (-0.08, 1.57, 0.03), (0.08, 1.66, 0.125), 0.0011, 700, plain(np.array(SKIN) * V(0.90, 0.80, 0.77), 6, 0.05), 0.6, 0, one("lids"), "lids"),
    (whiskers, (-0.13, 1.42, -0.15), (0.13, 1.75, 0.15), 0.0028, 3000, hairs, 0.85, 0, one("head"), "hair"),
    (brows_m, (-0.08, 1.59, 0.03), (0.08, 1.67, 0.13), 0.0016, 420, plain(np.array(GREY) * 0.85, 5), 0.85, 0, one("head"), "brows"),
    (hat, (-0.24, 1.56, -0.26), (0.24, 1.84, 0.24), 0.0040, 2200, straw_paint, 0.9, 0, one("head"), "hat"),
    (hat_band, (-0.14, 1.64, -0.16), (0.14, 1.80, 0.14), 0.0030, 500, plain(RED, 94), 0.85, 0, one("head"), "band"),
    (shirt_m, (-0.20, 0.90, -0.16), (0.20, 1.48, 0.18), 0.0045, 2200, cloth(GREEN, 81), 0.85, 0, torso_w, "shirt"),
    (kerchief, (-0.10, 1.29, -0.12), (0.10, 1.50, 0.15), 0.0038, 800, cloth(RED, 86, 0.03, 1.12, 0.78), 0.9, 0, one("chest"), "scarf"),
    (apron_all, (-0.18, 0.59, 0.0), (0.18, 1.34, 0.19), 0.0036, 1900, apron_paint, 0.7, 0, torso_w, "apron"),
    (apron_straps, (-0.20, 1.06, -0.15), (0.20, 1.48, 0.17), 0.0036, 800, plain(np.array(LEATHER) * 0.75, 90, 0.18), 0.7, 0, torso_w, "straps"),
    (knot, (-0.06, 0.99, -0.15), (0.06, 1.12, -0.10), 0.0030, 260, plain(np.array(LEATHER) * 0.75, 91, 0.18), 0.7, 0, torso_w, "knot"),
    (sleeves, (-0.26, 0.88, -0.09), (0.26, 1.45, 0.07), 0.0045, 1900, sleeve_m_paint, 0.85, 0, arm_w, "sleeves"),
    (hands, (-0.22, 0.70, -0.06), (0.22, 0.95, 0.08), 0.0023, 1800, hand_paint, 0.65, 0, hand_w, "hands"),
    (stout, (-0.22, 0.20, -0.15), (0.22, 1.05, 0.15), 0.0052, 1700, cloth(BROWN, 53, 0.06, 1.15, 0.85), 0.85, 0, leg_w, "pants"),
    boots("boots"), boots("soles"), boots("socks"),
]

if __name__ == "__main__":
    build(TRADER, OUT, "trader")
