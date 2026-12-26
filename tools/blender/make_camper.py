"""The camper: a woman with a ponytail and a backpack, as models/camper.glb, with every set of clothes she can
wear as a mesh of its own on the same bones; scripts/woman.gd shows the ones she has on.
She stands with her arms straight down; scripts/camper.gd moves her bones.
Her first jacket, trousers and boots (PIECES) are the level 2 clothes, dyed like leather.
Run:  blender -b --factory-startup -P tools/blender/make_camper.py
then: godot --path . --headless --import"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "camper.glb")

SKIN = (0.93, 0.70, 0.55); HAIR = (0.44, 0.23, 0.12); GLINT = (0.72, 0.43, 0.22)
JACKET = (0.70, 0.31, 0.19); LINING = (0.90, 0.80, 0.62); SHIRT = (0.92, 0.87, 0.76)
PANTS = (0.27, 0.33, 0.44); BOOT = (0.40, 0.25, 0.16); SOLE = (0.20, 0.15, 0.12)
PACK = (0.40, 0.47, 0.27); STRAP = (0.45, 0.28, 0.17); BRASS = (0.88, 0.68, 0.32); SCARF = (0.87, 0.64, 0.24)

ARM = 0.166   # how far out the shoulders are
HIP = 0.088
JOINTS = {  # name -> (parent, where)
    "hips": (None, (0, 0.93, 0)), "spine": ("hips", (0, 1.03, 0)), "chest": ("spine", (0, 1.16, -0.005)),
    "head": ("chest", (0, 1.462, -0.008)), "lids": ("head", (0, 1.6070, 0.0741)),
    "tail1": ("head", (0, 1.690, -0.112)), "tail2": ("tail1", (0, 1.575, -0.185))}
for k, s in (("r", -1), ("l", 1)):
    JOINTS["arm_" + k] = ("chest", (s * ARM, 1.372, -0.012))
    JOINTS["elbow_" + k] = ("arm_" + k, (s * ARM, 1.112, -0.012))
    JOINTS["hand_" + k] = ("elbow_" + k, (s * ARM, 0.885, -0.004))
    JOINTS["knuckle_" + k] = ("hand_" + k, (s * ARM, 0.800, -0.002))
    JOINTS["finger_" + k] = ("knuckle_" + k, (s * ARM, 0.763, -0.002))
    JOINTS["leg_" + k] = ("hips", (s * HIP, 0.93, 0)); JOINTS["knee_" + k] = ("leg_" + k, (s * (HIP + 0.004), 0.50, 0.006))
    JOINTS["foot_" + k] = ("knee_" + k, (s * (HIP + 0.006), 0.085, -0.012))


# ---- which bone moves which part

def one(bone):
    return lambda P: {bone: np.ones(len(P), np.float32)}


def torso_w(P):
    y = P[:, 1]
    a = step(0.97, 1.08, y); b = step(1.10, 1.22, y)
    return {"hips": 1 - a, "spine": a * (1 - b), "chest": a * b}


def arm_w(P):
    out = {}
    for k, s in (("r", -1), ("l", 1)):
        mine = (P[:, 0] * s > 0).astype(np.float32)
        e = step(1.155, 1.070, P[:, 1])
        out["arm_" + k] = mine * (1 - e); out["elbow_" + k] = mine * e
    return out


def hand_w(P):
    out = {}
    for k, s in (("r", -1), ("l", 1)):
        mine = (P[:, 0] * s > 0).astype(np.float32)
        thumb = step(0.030, 0.040, P[:, 2])
        w = step(0.905, 0.868, P[:, 1]); a = step(0.812, 0.790, P[:, 1]) * (1 - thumb); b = step(0.772, 0.754, P[:, 1]) * (1 - thumb)
        out["elbow_" + k] = mine * (1 - w); out["hand_" + k] = mine * w * (1 - a)
        out["knuckle_" + k] = mine * w * a * (1 - b); out["finger_" + k] = mine * w * a * b
    return out


def leg_w(P):
    out = {}
    up = step(0.86, 0.985, P[:, 1] + np.abs(P[:, 2]) * 0.25)
    right = step(0.022, -0.022, P[:, 0])
    out["hips"] = up
    for k in ("r", "l"):
        mine = right if k == "r" else 1 - right
        shin = step(0.555, 0.445, P[:, 1])
        out["leg_" + k] = (1 - up) * mine * (1 - shin); out["knee_" + k] = (1 - up) * mine * shin
    return out


def boot_w(P):
    out = {}
    foot = step(0.135, 0.075, P[:, 1])
    for k, s in (("r", -1), ("l", 1)):
        mine = (P[:, 0] * s > 0).astype(np.float32)
        out["knee_" + k] = mine * (1 - foot); out["foot_" + k] = mine * foot
    return out


def tail_w(P):
    a = step(1.655, 1.545, P[:, 1]) * step(-0.12, -0.155, P[:, 2])
    r = step(-0.095, -0.13, P[:, 2])
    return {"head": 1 - r, "tail1": r * (1 - a), "tail2": r * a}


# ---- her shape

H = 1.09   # her head is a touch larger than life, so her face reads from far away
HC = (0, 1.462, 0)
def head_space(f):
    c = V(*HC)
    return lambda P: f((P - c) / H + c) * H


skull = blend(0.03, ball((0, 1.603, -0.014), (0.0745, 0.090, 0.092)), ball((0, 1.548, 0.022), (0.054, 0.060, 0.058)))
face = blend(0.016, skull, ball((0, 1.497, 0.054), (0.021, 0.017, 0.019)), mirror(ball((0.038, 1.564, 0.041), (0.026, 0.024, 0.024))), mirror(ball((0.034, 1.534, 0.036), (0.027, 0.029, 0.027))),
             mirror(limb((0.047, 1.527, 0.010), (0.012, 1.498, 0.048), 0.018, 0.016)))
face = carve(face, mirror(ball((0.0305, 1.594, 0.101), (0.0200, 0.0135, 0.022))), 0.012)
face = blend(0.010, face, mirror(limb((0.014, 1.6165, 0.0775), (0.047, 1.6165, 0.0585), 0.0068, 0.0055)))
face = blend(0.009, face, limb((0, 1.602, 0.0785), (0, 1.5665, 0.0985), 0.0062, 0.0082), mirror(ball((0.0088, 1.5625, 0.0885), 0.0070)))
face = blend(0.005, face, mirror(limb((0.0045, 1.5385, 0.0800), (0.0185, 1.5362, 0.0690), 0.0042, 0.0022)), limb((-0.008, 1.5300, 0.0765), (0.008, 1.5300, 0.0765), 0.0050, 0.0050), mirror(limb((0.017, 1.5835, 0.0795), (0.044, 1.5860, 0.0660), 0.0042, 0.0038)))
face = carve(face, path([(-0.0225, 1.5392, 0.071), (-0.011, 1.5347, 0.0820), (0, 1.5345, 0.0845), (0.011, 1.5347, 0.0820), (0.0225, 1.5392, 0.071)], 0.0010), 0.003)
ears = mirror(carve(ball((0.0765, 1.578, -0.012), (0.009, 0.026, 0.016)), ball((0.086, 1.580, -0.006), (0.006, 0.017, 0.009)), 0.004))
head_shape = head_space(blend(0.006, face, ears))
neck = limb((0, 1.36, -0.030), (0, 1.52, -0.010), 0.050, 0.044)
skin_f = blend(0.018, head_shape, neck)

EYE = (0.0300, 1.5950, 0.0680)
def eye_at(s):
    c = np.array(HC); return (np.array(EYE) * (s, 1, 1) - c) * H + c


def skin_paint(P, N):
    q = (P - V(*HC)) / H + V(*HC); x = np.abs(q[:, 0]); y = q[:, 1]; z = q[:, 2]
    c = mix(np.array(SKIN), np.array(SKIN) * V(1.03, 1.05, 1.06), 0.5 + 0.5 * noise(P, 0.05, 2))
    blush = np.exp(-(((x - 0.041) / 0.019) ** 2 + ((y - 1.560) / 0.015) ** 2)) * (z > 0.02)
    c = mix(c, (0.93, 0.52, 0.42), blush * 0.50)
    c = mix(c, (0.93, 0.56, 0.44), np.exp(-((x / 0.012) ** 2 + ((y - 1.565) / 0.012) ** 2)) * (z > 0.085) * 0.45)
    lips = step(1.25, 0.80, np.sqrt((x / 0.0205) ** 2 + ((y - 1.5338 - x * 0.16) / 0.0076) ** 2)) * (z > 0.055)
    c = mix(c, (0.80, 0.42, 0.36), lips * 0.8)
    brow_y = 1.6215 + 0.0055 * np.sin(np.clip((x - 0.012) / 0.042, 0, 1) * 2.6)
    brow = step(1.0, 0.45, np.abs(y - brow_y) / (0.0052 * (1.15 - np.clip((x - 0.012) / 0.042, 0, 1) * 0.6))) * step(0.008, 0.014, x) * step(0.056, 0.050, x) * (z > 0.03)
    c = mix(c, np.array(HAIR) * 0.75, brow * 0.35)
    socket = np.exp(-(((x - 0.0305) / 0.021) ** 2 + ((y - 1.597) / 0.013) ** 2)) * (z > 0.045)
    return mix(c, (0.70, 0.42, 0.32), socket * 0.45)


def eyes_paint(P, N):
    c = np.tile(V(0.97, 0.95, 0.92), (len(P), 1))
    for s in (-1, 1):
        e = eye_at(s); mine = P[:, 0] * s > 0
        d = (P - e); d = d / np.linalg.norm(d, axis=1)[:, None]
        look = V(s * 0.05, -0.03, 1.0); look = look / np.linalg.norm(look)
        a = np.arccos(np.clip(d @ look, -1, 1))
        t = mix((0.36, 0.24, 0.12), (0.46, 0.50, 0.24), step(0.30, 0.66, a))
        t = mix(t, (0.10, 0.07, 0.05), step(0.62, 0.76, a))
        t = mix(t, (0.04, 0.03, 0.03), step(0.40, 0.31, a))
        t = np.where((a < 0.78)[:, None], t, c)
        shine = np.linalg.norm(d - V(0.16, 0.24, 0.95) / np.linalg.norm(V(0.16, 0.24, 0.95)), axis=1) < 0.17
        t = np.where(shine[:, None], V(1, 1, 1), t)
        c = np.where(mine[:, None], t, c)
    return c


def lids_f(P):
    best = None
    for s in (-1, 1):
        e = eye_at(s).astype(np.float32); d = P - e
        r = np.linalg.norm(d, axis=1)
        v = np.abs(r - 0.0184) - 0.0013
        cut = (d * V(0, -0.86, 0.51)).sum(axis=1) - 0.0004 - 0.10 * np.abs(d[:, 0]) + 0.0003 * s  # open below this slanting line
        lash = path([e + V(s * -0.0125, 0.0040, 0.0138), e + V(s * -0.003, 0.0088, 0.0170), e + V(s * 0.009, 0.0080, 0.0148), e + V(s * 0.0190, 0.0085, 0.0070)], [0.0010, 0.0021, 0.0022, 0.0007])(P)
        v = np.minimum(np.maximum(v, cut), lash)
        best = v if best is None else np.minimum(best, v)
    return best


def lids_paint(P, N):
    c = np.tile(V(*SKIN) * V(0.93, 0.84, 0.82), (len(P), 1)); dark = np.zeros(len(P), np.float32)
    for s in (-1, 1):
        e = eye_at(s).astype(np.float32)
        lash = path([e + V(s * -0.0125, 0.0040, 0.0138), e + V(s * -0.003, 0.0088, 0.0170), e + V(s * 0.009, 0.0080, 0.0148), e + V(s * 0.0190, 0.0085, 0.0070)], [0.0010, 0.0021, 0.0022, 0.0007])(P)
        dark = np.maximum(dark, step(0.0022, 0.0006, lash))
    return mix(c, (0.13, 0.07, 0.05), dark)


brow_line = [(0.0135, 1.6195, 0.086), (0.0280, 1.6245, 0.082), (0.0410, 1.6225, 0.074), (0.0510, 1.6150, 0.064)]
brows = None  # made below, once snug() exists

# Hair: swept back from a side parting into a high ponytail, with two loose locks beside the face.
def strands(P, way=3):
    a = np.arctan2(P[:, 0], P[:, 1] - 1.60) if way == 3 else P[:, 0] * 55
    return np.sin(a * 23 + noise(P, 0.09, 7) * 2.0) * 0.6 + np.sin(a * 53 + noise(P, 0.07, 8) * 4.0) * 0.4

cap = grow(ball((0, 1.606, -0.016), (0.0745, 0.0905, 0.092)), 0.0105)
face_hole = blend(0.014, ball((0.003, 1.565, 0.100), (0.0610, 0.0850, 0.080)), mirror(ball((0.078, 1.545, 0.030), (0.030, 0.050, 0.030))), ball((0, 1.475, 0.0), (0.12, 0.052, 0.13)))
cap = carve(cap, face_hole, 0.008)
fringe = blend(0.008, path(curve([(-0.022, 1.690, 0.046), (0.018, 1.676, 0.071), (0.050, 1.643, 0.068), (0.071, 1.600, 0.047)], 5), np.interp(np.linspace(0, 1, 16), [0, 0.4, 1], [0.009, 0.0125, 0.005])),
               path(curve([(-0.022, 1.690, 0.046), (-0.050, 1.660, 0.056), (-0.071, 1.612, 0.044)], 5), np.interp(np.linspace(0, 1, 11), [0, 0.5, 1], [0.009, 0.0110, 0.005])))
locks = blend(0.004, path(curve([(0.071, 1.612, 0.054), (0.078, 1.565, 0.052), (0.070, 1.520, 0.058), (0.073, 1.492, 0.055)], 5), np.linspace(0.0085, 0.0018, 16)),
              path(curve([(-0.070, 1.628, 0.050), (-0.077, 1.575, 0.048), (-0.071, 1.530, 0.055), (-0.074, 1.505, 0.051)], 5), np.linspace(0.0080, 0.0018, 16)))
hair_f = head_space(blend(0.012, cap, fringe, locks))
hair_shape = lambda P: hair_f(P) + strands(P) * 0.0009
tail_pts = curve([(0, 1.690, -0.100), (0, 1.712, -0.150), (0.004, 1.655, -0.205), (0.010, 1.560, -0.205), (0.012, 1.490, -0.190), (0.006, 1.425, -0.205)], 6)
tail_r = np.interp(np.linspace(0, 1, len(tail_pts)), [0, 0.10, 0.30, 0.62, 0.88, 1], [0.020, 0.026, 0.040, 0.037, 0.022, 0.003])
tail_c = path(tail_pts, tail_r)
tail_f = lambda P: tail_c(P) + (np.sin(np.arctan2(P[:, 0], P[:, 2] + 0.20) * 9 + noise(P, 0.10, 9) * 2.5)) * 0.0030
def hair_paint(P, N):
    s = np.where(P[:, 2] < -0.125, np.sin(np.arctan2(P[:, 0], P[:, 2] + 0.20) * 18 + noise(P, 0.08, 9) * 3), strands(P))
    c = mix(np.array(HAIR) * 0.72, np.array(HAIR) * 1.25, 0.5 + 0.5 * s)
    band = np.exp(-((N[:, 1] - 0.62) / 0.26) ** 2)
    return mix(c, GLINT, band * (0.35 + 0.25 * s))
tie = turned(ring((0, 0, 0), 1, 0.0225, 0.0085), rx(-0.9))
tie = moved(tie, (0, 1.703, -0.121))


# Her body under the clothes
ribs = ball((0, 1.265, -0.006), (0.128, 0.150, 0.090)); waist = ball((0, 1.105, 0.0), (0.102, 0.110, 0.077))
hips = ball((0, 0.965, -0.010), (0.146, 0.100, 0.104)); bust = mirror(ball((0.056, 1.278, 0.050), (0.054, 0.050, 0.046)))
shoulders = blend(0.03, limb((-0.108, 1.376, -0.018), (0.108, 1.376, -0.018), 0.043, 0.043), limb((0, 1.36, -0.02), (0, 1.43, -0.02), 0.07, 0.048))
body = blend(0.05, ribs, waist, shoulders)
body = blend(0.030, body, bust)
trunk = blend(0.05, body, hips)

# Shirt, and the open jacket over it
shirt_f = both(grow(trunk, 0.005), lambda P: 1.10 - P[:, 1], 0.01)
flare = lambda P: 0.016 + 0.012 * step(1.05, 0.93, P[:, 1])
folds = lambda P: 0.0042 * noise(P * V(1, 1.5, 1), 0.075, 31) + 0.005 * step(1.17, 1.10, P[:, 1]) * step(1.02, 1.09, P[:, 1]) * np.sin(P[:, 0] * 95 + P[:, 2] * 60)
coat = lambda P: trunk(P) - flare(P) + folds(P)
coat = both(coat, lambda P: np.maximum(0.900 + 0.02 * np.abs(P[:, 0]) / 0.15 - P[:, 1], P[:, 1] - 1.425), 0.012)
opening = blade([(-0.052, 1.50), (0.052, 1.50), (0.040, 1.36), (0.0065, 1.215), (0.005, 0.85), (-0.005, 0.85), (-0.0065, 1.215), (-0.040, 1.36)], 0.3, 50, 2, at=0.15)
front = lambda P: np.maximum(opening(P), 0.02 - P[:, 2])
coat = carve(coat, front, 0.006)
lapel = mirror(path(curve([(0.048, 1.432, 0.012), (0.056, 1.385, 0.066), (0.042, 1.320, 0.108), (0.013, 1.225, 0.118)], 6), np.interp(np.linspace(0, 1, 19), [0, 0.4, 1], [0.013, 0.015, 0.006])))
back_collar = path(curve([(0.050, 1.432, 0.012), (0.052, 1.445, -0.040), (0, 1.450, -0.078), (-0.052, 1.445, -0.040), (-0.050, 1.432, 0.012)], 6), 0.0145)
pockets = mirror(both(grow(coat, 0.006), box((0.082, 0.985, 0.10), (0.036, 0.034, 0.08), 0.008), 0.004))
chest_pocket = both(grow(coat, 0.005), box((0.078, 1.300, 0.12), (0.027, 0.026, 0.07), 0.006), 0.004)
def lapel_snug(P):
    return np.maximum(lapel(P), coat(P) - 0.012)
coat_all = blend(0.004, coat, lapel_snug, back_collar, pockets, chest_pocket)

def cloth(base, seed, size=0.05, light=1.12, low=0.86):
    def paint(P, N):
        c = mix(np.array(base) * low, np.array(base) * light, 0.5 + 0.5 * noise(P, size, seed))
        weave = np.sin(P[:, 1] * 900) * np.sin((P[:, 0] + P[:, 2]) * 900)
        c = c * (1 + 0.03 * weave[:, None])
        return mix(c, np.minimum(np.array(base) * 1.35, 1), step(0.55, 1.0, N[:, 1]) * 0.25)
    return paint

def coat_paint(P, N):
    c = cloth(JACKET, 33)(P, N)
    seam = (np.abs(np.abs(P[:, 0]) - 0.020) < 0.0035) & (P[:, 2] > 0.05) & (P[:, 1] < 1.22)
    c = mix(c, np.array(JACKET) * 0.6, seam * 0.6)
    trim = np.minimum(np.abs(lapel(P)), np.abs(back_collar(P))) < 0.004
    c = mix(c, LINING, trim * 0.85)
    hem = P[:, 1] < 0.925
    c = mix(c, np.array(JACKET) * 0.68, hem * 0.7)
    edge = (np.abs(P[:, 1] - 1.0135) < 0.004) & (np.abs(np.abs(P[:, 0]) - 0.082) < 0.037) & (P[:, 2] > 0.05)
    edge |= (np.abs(P[:, 1] - 1.319) < 0.004) & (np.abs(P[:, 0] - 0.078) < 0.028) & (P[:, 2] > 0.05)
    return mix(c, np.array(JACKET) * 0.55, edge * 0.8)

belt_f = lambda P: np.maximum(np.abs(trunk(P) - 0.0205) - 0.006, np.abs(P[:, 1] - 1.072 + P[:, 2] * 0.03) - 0.0145)
buckle = both(carve(box((0, 1.072, 0.103), (0.021, 0.018, 0.02), 0.004), box((0, 1.072, 0.12), (0.013, 0.010, 0.03), 0.002), 0.002), grow(trunk, 0.034), 0.002)
pouch = blend(0.004, box((-0.103, 1.045, 0.070), (0.030, 0.033, 0.020), 0.010, ry(-0.75)), box((-0.106, 1.066, 0.074), (0.032, 0.014, 0.022), 0.008, ry(-0.75)))

# Scarf
scarf_ring = path(curve([(0.058, 1.437, 0.020), (0.050, 1.447, -0.045), (0, 1.455, -0.082), (-0.050, 1.447, -0.045), (-0.058, 1.437, 0.020), (-0.030, 1.418, 0.066), (0.005, 1.408, 0.078), (0.036, 1.420, 0.062), (0.058, 1.437, 0.020)], 5), 0.0205)
scarf = blend(0.010, lambda P: scarf_ring(P) + np.sin(P[:, 1] * 210 + np.arctan2(P[:, 0], P[:, 2]) * 3) * 0.0030, ball((0.010, 1.398, 0.090), (0.019, 0.017, 0.014)),
              path([(0.012, 1.392, 0.094), (0.026, 1.350, 0.107), (0.030, 1.312, 0.121)], [0.009, 0.014, 0.011]), path([(0.006, 1.392, 0.094), (-0.010, 1.360, 0.104), (-0.012, 1.335, 0.114)], [0.009, 0.013, 0.010]))

# Sleeves
def sleeve(P):
    base = blend(0.02, limb((ARM - 0.014, 1.366, -0.012), (ARM + 0.002, 1.24, -0.012), 0.0495, 0.0425), limb((ARM + 0.002, 1.25, -0.012), (ARM, 1.112, -0.012), 0.0425, 0.0385), limb((ARM, 1.112, -0.012), (ARM, 0.905, -0.005), 0.0385, 0.0305))(P)
    near = np.exp(-((P[:, 1] - 1.112) / 0.050) ** 2)
    wr = 0.0028 * noise(P * V(1, 1.7, 1), 0.050, 41) + near * 0.0040 * np.sin(P[:, 1] * 190 + P[:, 2] * 30)
    return np.maximum(base + wr, 0.898 - P[:, 1])
cuff = lambda P: np.maximum(limb((ARM, 0.935, -0.006), (ARM, 0.89, -0.004), 0.0350, 0.0350)(P), np.abs(P[:, 1] - 0.911) - 0.0165)
patch = both(grow(sleeve, 0.004), ball((ARM + 0.01, 1.112, -0.051), (0.030, 0.046, 0.032)), 0.003)
sleeves = mirror(blend(0.004, sleeve, cuff, patch))
def sleeve_paint(P, N):
    c = cloth(JACKET, 43)(P, N)
    c = mix(c, np.array(JACKET) * 0.70, (P[:, 1] < 0.930) * 0.8)
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]])
    return mix(c, STRAP, step(0.004, 0.0, ball((ARM + 0.01, 1.112, -0.051), (0.030, 0.046, 0.032))(q)) * 0.9)

# Hands, palms toward her sides
palm = blend(0.012, limb((ARM, 0.915, -0.004), (ARM, 0.875, -0.003), 0.0225, 0.0215, (0.85, 1, 1.1)), box((ARM - 0.001, 0.838, -0.001), (0.0125, 0.041, 0.0355), 0.012))
fingers = []
for i, (z, long, r) in enumerate([(0.0275, 0.070, 0.0088), (0.0090, 0.079, 0.0092), (-0.0095, 0.074, 0.0088), (-0.0270, 0.058, 0.0077)]):
    fingers.append(path([(ARM - 0.001, 0.812, z * 0.95), (ARM - 0.003, 0.803 - long * 0.5, z), (ARM - 0.009, 0.803 - long, z)], [r * 1.08, r, r * 0.86]))
thumb = path([(ARM - 0.004, 0.872, 0.022), (ARM - 0.012, 0.842, 0.045), (ARM - 0.020, 0.812, 0.052)], [0.0145, 0.0112, 0.0090])
hands = mirror(blend(0.0055, palm, blend(0.0025, *fingers), thumb))
def hand_paint(P, N):
    c = mix(np.array(SKIN) * 0.98, np.array(SKIN) * 1.05, 0.5 + 0.5 * noise(P, 0.03, 3))
    return mix(c, (0.92, 0.57, 0.46), step(0.80, 0.735, P[:, 1]) * 0.35)

# Trousers
def leg(P):
    f = blend(0.03, limb((HIP - 0.006, 0.915, -0.012), (HIP + 0.002, 0.70, 0.0), 0.0850, 0.0670), limb((HIP + 0.002, 0.71, 0.0), (HIP + 0.004, 0.50, 0.008), 0.0670, 0.0510),
              limb((HIP + 0.004, 0.50, 0.006), (HIP + 0.005, 0.36, -0.012), 0.0500, 0.0525), limb((HIP + 0.005, 0.36, -0.012), (HIP + 0.006, 0.23, -0.010), 0.0510, 0.0410))(P)
    near = np.exp(-((P[:, 1] - 0.50) / 0.060) ** 2)
    f = f + 0.0028 * noise(P * V(1, 1.5, 1), 0.060, 51) + near * 0.0025 * np.sin(P[:, 1] * 150 + P[:, 0] * 40)
    return np.maximum(f, 0.262 - P[:, 1])
knee_patch = both(grow(leg, 0.0045), box((HIP + 0.004, 0.505, 0.06), (0.037, 0.050, 0.05), 0.012), 0.004)
cargo = both(grow(leg, 0.009), box((HIP + 0.075, 0.700, 0.0), (0.05, 0.055, 0.043), 0.010), 0.005)
pants_f = blend(0.022, both(grow(trunk, 0.006), lambda P: np.maximum(P[:, 1] - 1.05, 0.88 - P[:, 1]), 0.02), mirror(blend(0.003, leg, knee_patch, cargo)))
def pants_paint(P, N):
    c = cloth(PANTS, 53, 0.06, 1.15, 0.85)(P, N)
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]])
    c = mix(c, np.array(PANTS) * 0.72, step(0.004, 0.0, box((HIP + 0.004, 0.505, 0.06), (0.037, 0.050, 0.05), 0.012)(q)) * 0.75)
    flap = (np.abs(P[:, 1] - 0.733) < 0.005) & (np.abs(P[:, 0]) > HIP + 0.04) & (np.abs(P[:, 2]) < 0.045)
    return mix(c, (0.47, 0.41, 0.34), step(0.42, 0.24, P[:, 1]) * 0.35 + flap * 0.3)

# Boots
X = HIP + 0.006
upper = blend(0.022, limb((X, 0.30, -0.012), (X, 0.12, -0.014), 0.0600, 0.0445), ball((X, 0.062, -0.022), (0.043, 0.060, 0.052)), limb((X, 0.075, 0.015), (X + 0.003, 0.050, 0.098), 0.044, 0.036, (1, 0.95, 1)))
upper = lambda P, g=upper: np.maximum(np.maximum(g(P), P[:, 1] - 0.292), 0.016 - P[:, 1]) + 0.002 * noise(P, 0.05, 61) * (P[:, 1] > 0.1)
sole_ = lambda P: np.maximum(np.sqrt(((P[:, 0] - X - 0.002) / 0.046) ** 2 + 0 * P[:, 1]) - 10, 0)
def sole(P):
    t = np.clip((P[:, 2] + 0.035) / 0.130, 0, 1)
    d = np.sqrt((P[:, 0] - X - 0.003 * t) ** 2 + (P[:, 2] - (-0.035 + 0.130 * t)) ** 2) - (0.0440 + 0.0035 * np.sin(t * 3.0))
    high = 0.032
    arch = 0.011 * np.exp(-((P[:, 2] - 0.008) / 0.020) ** 2)
    return np.maximum(d, np.maximum(P[:, 1] - high, arch - P[:, 1]))
sock = lambda P: np.maximum(ring((X, 0.297, -0.012), 1, 0.0500, 0.0145)(P) + 0.0025 * np.sin(np.arctan2(P[:, 0] - X, P[:, 2]) * 22), -1)
laces = union(*[path([(X - 0.021, y, z - 0.004), (X, y + 0.004, z + 0.004), (X + 0.021, y, z - 0.004)], 0.0036) for y, z in ((0.255, 0.043), (0.220, 0.040), (0.185, 0.0365), (0.150, 0.036), (0.120, 0.047), (0.103, 0.066))])
def boot_paint(P, N):
    c = mix(np.array(BOOT) * 0.80, np.array(BOOT) * 1.22, 0.5 + 0.5 * noise(P, 0.045, 63))
    c = mix(c, np.array(BOOT) * 0.62, step(0.092, 0.080, P[:, 1]) * step(0.07, 0.10, P[:, 2]) * 0.8)
    return mix(c, (0.62, 0.50, 0.36), step(0.55, 1.0, noise(P, 0.03, 64)) * 0.25)

# Backpack with a bedroll, and straps that follow her shoulders
Z = -0.160
bag = blend(0.018, box((0, 1.205, Z), (0.118, 0.150, 0.062), 0.045), box((0, 1.12, Z - 0.012), (0.125, 0.070, 0.066), 0.045))
bag = lambda P, g=bag: g(P) + 0.0035 * noise(P, 0.085, 71)
flap = both(grow(bag, 0.009), lambda P: np.maximum(1.262 + 0.02 * np.cos(P[:, 0] * 18) * 0 - P[:, 1] - 0.03 * step(0, 0.1, 0.1 - np.abs(P[:, 0])), P[:, 2] - (Z + 0.045)), 0.006)
pocket = blend(0.008, box((0, 1.120, Z - 0.068), (0.072, 0.052, 0.024), 0.018), mirror(box((0.128, 1.125, Z), (0.022, 0.055, 0.042), 0.018)))
pack_f = blend(0.004, bag, flap, pocket)
def pack_paint(P, N):
    c = cloth(PACK, 73, 0.07, 1.14, 0.84)(P, N)
    c = mix(c, np.array(PACK) * 0.76, step(0.003, 0.0, np.abs(flap(P))) * (P[:, 1] > 1.22) * 0.6)
    return mix(c, np.array(PACK) * 0.62, ((np.abs(P[:, 1] - 1.145) < 0.004) & (P[:, 2] < Z - 0.07)) * 0.8)

def snug(points, f, off):
    """Moves points along until they lie `off` outside a surface."""
    P = np.array(points, np.float32)
    for _ in range(12):
        e = 0.002; g = np.stack([(f(P + V(*(e if i == j else 0 for j in range(3)))) - f(P - V(*(e if i == j else 0 for j in range(3))))) / (2 * e) for i in range(3)], axis=1)
        P = P - (f(P) - off)[:, None] * g / np.maximum((g * g).sum(axis=1), 0.2)[:, None]
    return [tuple(float(x) for x in p) for p in P]

around = lambda P: np.minimum(trunk(P) - 0.018, shoulders(P) - 0.018)
strap_line = snug(curve([(0.086, 1.375, -0.125), (0.090, 1.440, -0.030), (0.094, 1.400, 0.060), (0.100, 1.300, 0.110), (0.112, 1.200, 0.095), (0.140, 1.120, 0.030), (0.128, 1.095, -0.090)], 7), around, 0.004)
def ribbon(points, wide, thick):
    line = path(points, 0.0)
    return lambda P: np.maximum(line(P) - wide, np.abs(around(P) - 0.004) - thick)
straps = mirror(ribbon(strap_line, 0.0195, 0.0065))
bands = mirror(both(grow(pack_f, 0.0045), box((0.058, 1.20, Z - 0.05), (0.0105, 0.20, 0.10), 0.003), 0.002))
clips = mirror(both(grow(pack_f, 0.009), box((0.058, 1.232, Z - 0.09), (0.014, 0.012, 0.05), 0.003), 0.002))
roll = lambda P: limb((-0.150, 1.392, Z), (0.150, 1.392, Z), 0.050, 0.050)(P) + 0.0022 * np.sin(np.sqrt((P[:, 1] - 1.392) ** 2 + (P[:, 2] - Z) ** 2) * 420) * (np.abs(P[:, 0]) > 0.150)
roll = both(roll, lambda P: np.abs(P[:, 0]) - 0.170, 0.006)
roll_ties = mirror(ring((0.085, 1.392, Z), 0, 0.0525, 0.0055, 1.8))
def roll_paint(P, N):
    r = np.sqrt((P[:, 1] - 1.392) ** 2 + (P[:, 2] - Z) ** 2)
    c = cloth((0.72, 0.42, 0.28), 75)(P, N)
    c = mix(c, (0.93, 0.84, 0.68), (np.sin(P[:, 0] * 120) > 0.80) * 0.75)
    return mix(c, mix((0.80, 0.52, 0.36), (0.45, 0.25, 0.17), 0.5 + 0.5 * np.sin(r * 420)), np.abs(N[:, 0]) > 0.75)


def plain(c, seed=0, much=0.14, size=0.03):
    return lambda P, N: mix(np.array(c) * (1 - much), np.minimum(np.array(c) * (1 + much), 1), 0.5 + 0.5 * noise(P, size, seed))


brows = head_space(mirror(path(snug(curve(brow_line, 5), blend(0.006, face, ears), 0.0006), np.interp(np.linspace(0, 1, 16), [0, 0.35, 1], [0.0026, 0.0032, 0.0012]))))
eyes = union(ball(eye_at(-1), 0.0168), ball(eye_at(1), 0.0168))
PIECES = [
    # shape, low corner, high corner, voxel, triangles, paint, roughness, metal, bones, name
    (skin_f, (-0.11, 1.37, -0.13), (0.11, 1.73, 0.13), 0.0030, 3000, skin_paint, 0.62, 0, one("head"), "skin"),
    (eyes, (-0.07, 1.57, 0.03), (0.07, 1.65, 0.12), 0.0016, 900, eyes_paint, 0.18, 0, one("head"), "eyes"),
    (lids_f, (-0.08, 1.57, 0.03), (0.08, 1.66, 0.125), 0.0011, 900, lids_paint, 0.6, 0, one("lids"), "lids"),
    (hair_shape, (-0.12, 1.46, -0.15), (0.12, 1.75, 0.13), 0.0030, 2600, hair_paint, 0.55, 0, one("head"), "hair"),
    (brows, (-0.07, 1.59, 0.03), (0.07, 1.66, 0.12), 0.0016, 360, plain(np.array(HAIR) * 0.62, 5), 0.8, 0, one("head"), "brows"),
    (tail_f, (-0.07, 1.36, -0.27), (0.07, 1.76, -0.07), 0.0036, 1100, hair_paint, 0.55, 0, tail_w, "tail"),
    (tie, (-0.05, 1.66, -0.17), (0.05, 1.75, -0.07), 0.0032, 180, plain(SCARF), 0.8, 0, one("head"), "tie"),
    (shirt_f, (-0.15, 1.09, -0.02), (0.15, 1.45, 0.14), 0.0055, 500, cloth(SHIRT, 81, 0.04, 1.04, 0.92), 0.85, 0, torso_w, "shirt"),
    (coat_all, (-0.20, 0.86, -0.16), (0.20, 1.48, 0.17), 0.0042, 3000, coat_paint, 0.85, 0, torso_w, "coat"),
    (belt_f, (-0.16, 1.04, -0.14), (0.16, 1.10, 0.14), 0.0040, 380, plain(STRAP, 83), 0.6, 0, torso_w, "belt"),
    (buckle, (-0.03, 1.04, 0.07), (0.03, 1.10, 0.14), 0.0022, 160, plain(BRASS, 84, 0.08), 0.35, 0.5, torso_w, "buckle"),
    (pouch, (-0.17, 0.99, 0.02), (-0.05, 1.10, 0.14), 0.0035, 260, plain(STRAP, 85, 0.2), 0.65, 0, torso_w, "pouch"),
    (scarf, (-0.10, 1.29, -0.12), (0.10, 1.50, 0.15), 0.0038, 900, cloth(SCARF, 86, 0.03, 1.10, 0.80), 0.9, 0, one("chest"), "scarf"),
    (sleeves, (-0.26, 0.88, -0.09), (0.26, 1.45, 0.07), 0.0045, 1900, sleeve_paint, 0.85, 0, arm_w, "sleeves"),
    (hands, (-0.22, 0.70, -0.06), (0.22, 0.95, 0.08), 0.0023, 2000, hand_paint, 0.62, 0, hand_w, "hands"),
    (pants_f, (-0.22, 0.20, -0.15), (0.22, 1.07, 0.13), 0.0052, 2300, pants_paint, 0.85, 0, leg_w, "pants"),
    (mirror(upper), (-0.17, 0.0, -0.09), (0.17, 0.31, 0.15), 0.0042, 1300, boot_paint, 0.6, 0, boot_w, "boots"),
    (mirror(sole), (-0.17, -0.01, -0.10), (0.17, 0.05, 0.16), 0.0036, 420, plain(SOLE, 87), 0.8, 0, boot_w, "soles"),
    (mirror(sock), (-0.17, 0.27, -0.09), (0.17, 0.32, 0.07), 0.0036, 420, plain((0.88, 0.82, 0.70), 88), 0.95, 0, boot_w, "socks"),
    (mirror(laces), (-0.14, 0.09, 0.02), (0.14, 0.27, 0.09), 0.0026, 380, plain(SCARF, 89), 0.9, 0, boot_w, "laces"),
    (pack_f, (-0.18, 1.0, -0.30), (0.18, 1.39, -0.07), 0.0050, 1500, pack_paint, 0.85, 0, one("chest"), "pack"),
    (straps, (-0.20, 1.05, -0.15), (0.20, 1.48, 0.17), 0.0040, 700, plain(STRAP, 90, 0.18), 0.65, 0, one("chest"), "straps"),
    (bands, (-0.09, 1.0, -0.30), (0.09, 1.40, -0.08), 0.0040, 420, plain(STRAP, 91, 0.18), 0.65, 0, one("chest"), "bands"),
    (clips, (-0.09, 1.20, -0.30), (0.09, 1.26, -0.12), 0.0028, 160, plain(BRASS, 92, 0.08), 0.35, 0.5, one("chest"), "clips"),
    (roll, (-0.19, 1.32, -0.25), (0.19, 1.46, -0.11), 0.0045, 700, roll_paint, 0.9, 0, one("chest"), "roll"),
    (roll_ties, (-0.12, 1.31, -0.26), (0.12, 1.47, -0.10), 0.0036, 300, plain(STRAP, 93, 0.18), 0.65, 0, one("chest"), "ties"),
]


# ---- her clothes, from the skin out

SHIRTING = (0.86, 0.84, 0.79); SHORTS = (0.50, 0.56, 0.62)
FLAX = (0.84, 0.74, 0.56); OAT = (0.55, 0.47, 0.34); INDIGO = (0.30, 0.42, 0.55); ROPE = (0.78, 0.62, 0.40)
no_neck = blend(0.02, ball((0, 1.452, 0.012), (0.066, 0.050, 0.078)), limb((0, 1.45, -0.02), (0, 1.52, -0.02), 0.060, 0.060))

# Bare arms, legs and feet
bare_arm = blend(0.018, limb((ARM - 0.016, 1.360, -0.012), (ARM, 1.24, -0.012), 0.0430, 0.0360), limb((ARM, 1.25, -0.012), (ARM, 1.112, -0.012), 0.0365, 0.0300),
                 limb((ARM, 1.112, -0.012), (ARM + 0.001, 1.04, -0.010), 0.0300, 0.0305), limb((ARM + 0.001, 1.04, -0.010), (ARM, 0.895, -0.004), 0.0305, 0.0215))
XB = HIP + 0.006
bare_leg = blend(0.026, limb((HIP - 0.004, 0.900, -0.010), (HIP + 0.002, 0.70, 0.002), 0.0760, 0.0590), limb((HIP + 0.002, 0.70, 0.002), (HIP + 0.004, 0.505, 0.008), 0.0590, 0.0430),
                 ball((HIP + 0.004, 0.505, 0.022), (0.036, 0.042, 0.034)), limb((HIP + 0.004, 0.49, 0.002), (HIP + 0.006, 0.36, -0.018), 0.0420, 0.0475), limb((HIP + 0.006, 0.36, -0.018), (XB, 0.115, -0.014), 0.0465, 0.0285))
foot = blend(0.020, ball((XB, 0.034, -0.026), (0.028, 0.036, 0.029)), limb((XB, 0.125, -0.014), (XB, 0.055, -0.006), 0.0275, 0.0315),
             limb((XB, 0.058, 0.005), (XB + 0.003, 0.024, 0.078), 0.0270, 0.0195, (1.25, 1, 1)), limb((XB - 0.014, 0.022, 0.082), (XB + 0.024, 0.019, 0.066), 0.0190, 0.0160))
toes = union(*[ball((XB + x, 0.0145, z), (r, r * 0.95, r * 1.35)) for x, z, r in ((-0.0185, 0.103, 0.0135), (-0.0010, 0.106, 0.0100), (0.0130, 0.101, 0.0092), (0.0250, 0.093, 0.0086), (0.0350, 0.082, 0.0080))])
bare_foot = lambda P, g=blend(0.006, foot, toes): np.maximum(g(P), 0.001 - P[:, 1])


def limb_paint(P, N):
    c = mix(np.array(SKIN) * 0.97, np.array(SKIN) * V(1.03, 1.05, 1.06), 0.5 + 0.5 * noise(P, 0.06, 4))
    y = P[:, 1]
    rosy = np.exp(-((y - 0.505) / 0.030) ** 2) * (P[:, 2] > 0.02) + np.exp(-((y - 1.112) / 0.022) ** 2) * (P[:, 2] < -0.02) + (y < 0.05) * step(0.06, 0.11, P[:, 2])
    return mix(c, (0.93, 0.56, 0.44), rosy * 0.32)


def skirt(y0, wide0, deep0, y1, wide1, deep1):
    """The part of a shirt that hangs straight down from her hips."""
    def f(P):
        t = np.clip((y0 - P[:, 1]) / (y0 - y1), 0, 1.2)
        a = wide0 + (wide1 - wide0) * t; b = deep0 + (deep1 - deep0) * t
        r = (np.abs(P[:, 0] / a) ** 2.7 + np.abs((P[:, 2] + 0.008) / b) ** 2.7) ** (1 / 2.7)
        return np.maximum((r - 1) * b, P[:, 1] - y0)
    return f


def hem_w(P):
    """Below the hips a long shirt goes some of the way with her legs."""
    k = step(0.94, 0.83, P[:, 1]) * 0.75
    out = {b: w * (1 - k) for b, w in torso_w(P).items()}
    for b, w in leg_w(P).items():
        out[b] = out.get(b, 0) + w * k
    return out


# A plain undershirt with short sleeves, and shorts to the middle of the thigh
tee_base = blend(0.03, grow(trunk, 0.0085), skirt(0.985, 0.150, 0.110, 0.900, 0.181, 0.120))
tee = lambda P: tee_base(P) + 0.0026 * noise(P * V(1, 1.4, 1), 0.07, 21)
tee = both(tee, lambda P: np.maximum(0.905 - P[:, 1], P[:, 1] - 1.432), 0.006)
tee = carve(tee, no_neck, 0.006)
tee_sleeve = lambda P: np.maximum(limb((ARM - 0.018, 1.366, -0.012), (ARM + 0.004, 1.245, -0.012), 0.0480, 0.0450)(P) + 0.0018 * noise(P, 0.05, 22), 1.262 - P[:, 1])
tee_sleeves = mirror(tee_sleeve)


def tee_paint(P, N):
    c = cloth(SHIRTING, 23, 0.06, 1.05, 0.93)(P, N)
    hem = (np.abs(P[:, 1] - 0.922) < 0.0022) | ((np.abs(P[:, 1] - 1.276) < 0.0022) & (np.abs(P[:, 0]) > 0.12))
    return mix(c, np.array(SHIRTING) * 0.74, hem * 0.7 + (no_neck(P) < 0.0085) * 0.45)


short_leg = lambda P: np.maximum(limb((HIP - 0.004, 0.905, -0.010), (HIP + 0.006, 0.66, 0.002), 0.0860, 0.0745)(P) + 0.0030 * noise(P * V(1, 1.4, 1), 0.06, 24), 0.690 - P[:, 1])
shorts = blend(0.024, both(grow(trunk, 0.006), lambda P: np.maximum(P[:, 1] - 1.030, 0.88 - P[:, 1]), 0.010), mirror(short_leg))


def shorts_paint(P, N):
    c = cloth(SHORTS, 25, 0.06, 1.12, 0.88)(P, N)
    c = mix(c, np.array(SHORTS) * 0.72, (np.abs(P[:, 1] - 0.706) < 0.0024) * 0.7)
    return mix(c, np.array(SHORTS) * 1.3, ((np.abs(P[:, 0]) > HIP + 0.062) & (P[:, 1] < 0.97)) * step(0.013, 0.009, np.abs(P[:, 2])) * 0.75)


# Level 1: a loose linen shirt laced at the neck, linen trousers with a drawstring, and cloth shoes with rope soles
tunic_folds = lambda P: 0.0036 * noise(P * V(1, 1.3, 1), 0.085, 26) + 0.0035 * step(1.16, 0.98, P[:, 1]) * np.sin(np.arctan2(P[:, 0], P[:, 2]) * 13 + noise(P, 0.1, 27) * 2)
tunic_base = blend(0.03, grow(trunk, 0.0135), skirt(0.985, 0.156, 0.118, 0.830, 0.205, 0.142))
tunic = lambda P: tunic_base(P) + tunic_folds(P)
tunic = both(tunic, lambda P: np.maximum(0.838 + 0.010 * np.cos(np.arctan2(P[:, 0], P[:, 2]) * 2) - P[:, 1], P[:, 1] - 1.436), 0.006)
slit = blade([(-0.030, 1.47), (0.030, 1.47), (0.018, 1.36), (0.0, 1.275), (-0.018, 1.36)], 0.3, 50, 2, at=0.15)
tunic = carve(tunic, lambda P: np.minimum(no_neck(P), np.maximum(slit(P), 0.02 - P[:, 2])), 0.006)
tunic_neck = lambda P: np.minimum(np.abs(no_neck(P)), np.maximum(np.abs(slit(P)), 0.02 - P[:, 2]))


def tunic_paint(P, N):
    c = cloth(FLAX, 28, 0.05, 1.10, 0.88)(P, N)
    return mix(c, np.array(FLAX) * 0.74, step(0.860, 0.848, P[:, 1]) * 0.35)


# The blue trim is sewn on, so its edges stay crisp
trim_low = both(grow(tunic, 0.0016), lambda P: np.abs(P[:, 1] - 0.881) - 0.0085, 0.0015)
trim_neck = both(grow(tunic, 0.0016), lambda P: np.maximum(tunic_neck(P) - 0.0095, 1.262 - P[:, 1]), 0.0015)


def loose_sleeve(P):
    f = blend(0.02, limb((ARM - 0.016, 1.366, -0.012), (ARM + 0.003, 1.24, -0.012), 0.0500, 0.0455), limb((ARM + 0.003, 1.25, -0.012), (ARM, 1.112, -0.012), 0.0455, 0.0425), limb((ARM, 1.112, -0.012), (ARM, 0.945, -0.006), 0.0425, 0.0385))(P)
    near = np.exp(-((P[:, 1] - 1.112) / 0.055) ** 2)
    return np.maximum(f + 0.0036 * noise(P * V(1, 1.6, 1), 0.055, 29) + near * 0.0035 * np.sin(P[:, 1] * 170 + P[:, 2] * 30), 0.952 - P[:, 1])


wristband = lambda P: np.maximum(limb((ARM, 0.965, -0.006), (ARM, 0.915, -0.004), 0.0345, 0.0315)(P) + 0.0012 * np.sin(P[:, 1] * 500), np.abs(P[:, 1] - 0.940) - 0.0185)
loose_sleeves = mirror(blend(0.010, loose_sleeve, wristband))


def loose_sleeve_paint(P, N):
    c = cloth(FLAX, 30, 0.05, 1.10, 0.88)(P, N)
    return mix(c, INDIGO, step(0.950, 0.944, P[:, 1]) * 0.85)


lacing = union(*[path(snug([(-0.018 * w, y0, 0.12), (0.0, (y0 + y1) / 2, 0.13), (0.018 * w, y1, 0.12)], tunic, 0.001), 0.0026) for y0, y1, w in ((1.385, 1.365, 1.0), (1.365, 1.385, 1.0), (1.350, 1.332, 0.8), (1.332, 1.350, 0.8), (1.318, 1.302, 0.6), (1.302, 1.318, 0.6))],
              path(snug(curve([(-0.016, 1.383, 0.12), (-0.030, 1.360, 0.13), (-0.024, 1.325, 0.13), (-0.031, 1.300, 0.13)], 4), tunic, 0.003), 0.0028), path(snug(curve([(0.016, 1.383, 0.12), (0.028, 1.352, 0.13), (0.034, 1.318, 0.13)], 4), tunic, 0.003), 0.0028))
sash = lambda P: np.abs(np.abs(P[:, 1] - 1.066 + P[:, 2] * 0.03) - 0.0065) - 0.0062
sash_f = lambda P: np.sqrt(np.maximum(sash(P), 0) ** 2 + np.maximum(np.abs(tunic(P) - 0.002) - 0.0040, 0) ** 2) - 0.0022 + 0.0010 * np.sin(np.arctan2(P[:, 0], P[:, 2]) * 60 + P[:, 1] * 400)
knot = blend(0.004, ball((0.052, 1.064, 0.098), (0.013, 0.014, 0.011)), path([(0.052, 1.060, 0.103), (0.060, 1.010, 0.115), (0.057, 0.965, 0.122)], [0.0055, 0.0050, 0.0068]), path([(0.050, 1.060, 0.103), (0.042, 1.020, 0.113), (0.044, 0.985, 0.119)], [0.0055, 0.0050, 0.0068]))


def loose_leg(P):
    f = blend(0.03, limb((HIP - 0.005, 0.912, -0.012), (HIP + 0.004, 0.70, 0.0), 0.0880, 0.0760), limb((HIP + 0.004, 0.71, 0.0), (HIP + 0.006, 0.50, 0.006), 0.0760, 0.0650),
              limb((HIP + 0.006, 0.50, 0.004), (XB + 0.001, 0.36, -0.012), 0.0655, 0.0665), limb((XB + 0.001, 0.36, -0.012), (XB + 0.001, 0.17, -0.012), 0.0665, 0.0560))(P)
    near = np.exp(-((P[:, 1] - 0.50) / 0.07) ** 2) + np.exp(-((P[:, 1] - 0.19) / 0.05) ** 2)
    return np.maximum(f + 0.0042 * noise(P * V(1, 1.3, 1), 0.070, 32) + near * 0.0030 * np.sin(P[:, 1] * 130 + P[:, 0] * 40), 0.130 - P[:, 1])


ankle_cuff = lambda P: np.maximum(limb((XB, 0.17, -0.012), (XB, 0.13, -0.013), 0.0540, 0.0500)(P), np.abs(P[:, 1] - 0.143) - 0.017)
linen_knees = both(grow(loose_leg, 0.0035), box((HIP + 0.006, 0.510, 0.07), (0.034, 0.042, 0.05), 0.010), 0.004)
linen_legs = blend(0.024, both(grow(trunk, 0.0075), lambda P: np.maximum(P[:, 1] - 1.045, 0.88 - P[:, 1]), 0.012), mirror(blend(0.004, loose_leg, ankle_cuff, linen_knees)))


def linen_legs_paint(P, N):
    c = cloth(OAT, 34, 0.06, 1.16, 0.86)(P, N)
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]])
    c = mix(c, np.array(OAT) * 1.32, step(0.004, 0.0, box((HIP + 0.006, 0.510, 0.07), (0.034, 0.042, 0.05), 0.010)(q)) * 0.7)
    return mix(c, np.array(OAT) * 0.68, (np.abs(P[:, 1] - 0.160) < 0.0028) * 0.75)


shoe = blend(0.018, ball((XB, 0.052, -0.030), (0.036, 0.050, 0.041)), limb((XB, 0.100, -0.014), (XB, 0.060, 0.000), 0.0360, 0.0370), limb((XB, 0.060, 0.010), (XB + 0.003, 0.040, 0.088), 0.0370, 0.0310, (1.1, 0.95, 1)))
shoe = lambda P, g=shoe: np.maximum(np.maximum(g(P) + 0.0014 * noise(P, 0.03, 35), P[:, 1] - 0.112), 0.012 - P[:, 1])


def rope_sole(P):
    t = np.clip((P[:, 2] + 0.033) / 0.126, 0, 1)
    d = np.sqrt((P[:, 0] - X - 0.003 * t) ** 2 + (P[:, 2] - (-0.033 + 0.126 * t)) ** 2) - (0.0370 + 0.0035 * np.sin(t * 3.0))
    braid = 0.0016 * np.sin(P[:, 2] * 420 + P[:, 0] * 300 + (P[:, 1] > 0.013) * 1.6)
    return np.maximum(d + braid - 0.002 * np.cos((P[:, 1] - 0.013) * 480), np.maximum(P[:, 1] - 0.026, -P[:, 1]))


ties = union(ring((XB, 0.108, -0.013), 1, 0.0385, 0.0052), path([(XB - 0.026, 0.100, 0.018), (XB, 0.082, 0.040), (XB + 0.028, 0.066, 0.046)], 0.0046), path([(XB + 0.026, 0.100, 0.018), (XB, 0.084, 0.040), (XB - 0.026, 0.066, 0.046)], 0.0046),
             path([(XB, 0.108, 0.026), (XB - 0.017, 0.098, 0.040), (XB - 0.006, 0.112, 0.034)], 0.0036), path([(XB, 0.108, 0.026), (XB + 0.017, 0.098, 0.040), (XB + 0.006, 0.112, 0.034)], 0.0036))

# Backpack straps that lie on thin clothes instead of the jacket
near_skin = lambda P: np.minimum(trunk(P) - 0.0135, shoulders(P) - 0.0135)
thin_line = snug(curve([(0.086, 1.375, -0.125), (0.090, 1.440, -0.030), (0.094, 1.400, 0.060), (0.100, 1.300, 0.110), (0.112, 1.200, 0.095), (0.140, 1.120, 0.030), (0.128, 1.095, -0.090)], 7), near_skin, 0.003)
thin_f = path(thin_line, 0.0)
thin_straps = mirror(lambda P: np.maximum(thin_f(P) - 0.0190, np.abs(near_skin(P) - 0.003) - 0.0060))

BY_NAME = {p[9]: p for p in PIECES}
OUTFITS = {  # mesh -> its pieces
    "her": [BY_NAME[n] for n in ("skin", "eyes", "lids", "hair", "brows", "tail", "tie", "hands")],
    "straps": [(thin_straps, (-0.20, 1.05, -0.15), (0.20, 1.48, 0.17), 0.0040, 700, plain(STRAP, 90, 0.18), 0.65, 0, one("chest"), "straps")],
    "arms": [(mirror(bare_arm), (-0.24, 0.86, -0.08), (0.24, 1.43, 0.06), 0.0042, 900, limb_paint, 0.62, 0, arm_w, "sleeves")],
    "legs": [(mirror(bare_leg), (-0.19, 0.08, -0.10), (0.19, 1.0, 0.10), 0.0050, 1300, limb_paint, 0.62, 0, leg_w, "legs")],
    "feet": [(mirror(bare_foot), (-0.16, -0.01, -0.09), (0.16, 0.15, 0.14), 0.0028, 1500, limb_paint, 0.62, 0, boot_w, "feet")],
    "undershirt": [(tee, (-0.19, 0.88, -0.14), (0.19, 1.46, 0.14), 0.0046, 1500, tee_paint, 0.9, 0, hem_w, "tee"),
                   (tee_sleeves, (-0.25, 1.24, -0.08), (0.25, 1.44, 0.06), 0.0042, 460, tee_paint, 0.9, 0, arm_w, "sleeves")],
    "shorts": [(shorts, (-0.21, 0.67, -0.14), (0.21, 1.05, 0.13), 0.0050, 1100, shorts_paint, 0.9, 0, leg_w, "shorts")],
    "linen_shirt": [(tunic, (-0.23, 0.80, -0.17), (0.23, 1.46, 0.17), 0.0046, 2600, tunic_paint, 0.9, 0, hem_w, "tunic"),
                    (loose_sleeves, (-0.26, 0.91, -0.09), (0.26, 1.45, 0.07), 0.0045, 1700, loose_sleeve_paint, 0.9, 0, arm_w, "sleeves"),
                    (trim_low, (-0.23, 0.86, -0.17), (0.23, 0.90, 0.17), 0.0036, 1100, cloth(INDIGO, 41, 0.04, 1.12, 0.86), 0.9, 0, hem_w, "trim"),
                    (trim_neck, (-0.10, 1.25, -0.12), (0.10, 1.45, 0.14), 0.0030, 900, cloth(INDIGO, 42, 0.04, 1.12, 0.86), 0.9, 0, torso_w, "neck"),
                    (lacing, (-0.05, 1.28, 0.04), (0.05, 1.41, 0.16), 0.0024, 500, plain(ROPE, 36), 0.9, 0, one("chest"), "lacing"),
                    (union(sash_f, knot), (-0.18, 0.95, -0.16), (0.18, 1.09, 0.17), 0.0036, 900, plain(ROPE, 37, 0.2, 0.012), 0.9, 0, torso_w, "sash")],
    "linen_trousers": [(linen_legs, (-0.23, 0.10, -0.15), (0.23, 1.06, 0.13), 0.0052, 2300, linen_legs_paint, 0.9, 0, leg_w, "trousers")],
    "linen_shoes": [(mirror(shoe), (-0.16, 0.0, -0.10), (0.16, 0.13, 0.15), 0.0036, 900, cloth(FLAX, 38, 0.04, 1.08, 0.84), 0.9, 0, boot_w, "shoes"),
                    (mirror(rope_sole), (-0.16, -0.01, -0.10), (0.16, 0.035, 0.15), 0.0032, 700, plain(ROPE, 39, 0.22, 0.010), 0.95, 0, boot_w, "soles"),
                    (mirror(ties), (-0.16, 0.05, -0.07), (0.16, 0.13, 0.07), 0.0028, 620, plain(INDIGO, 40), 0.9, 0, boot_w, "ties")],
}


def dyed(name, new, to=None, was=None, rough=None):
    """One of the PIECES under a new name, dyed from one colour to another."""
    p = list(BY_NAME[name]); p[9] = new
    if to is not None:
        paint = p[5]; ratio = np.array(to, np.float32) / np.array(was, np.float32)
        p[5] = lambda P, N: np.clip(paint(P, N) * ratio * (1 + 0.10 * noise(P, 0.022, 77))[:, None], 0, 1)
    if rough:
        p[6] = rough
    return tuple(p)


# Level 2: her first outfit, in tanned leather.
OUTFITS["leather_jacket"] = [dyed("coat", "coat", (0.66, 0.30, 0.16), JACKET, 0.50), dyed("sleeves", "sleeves", (0.66, 0.30, 0.16), JACKET, 0.50)] + [BY_NAME[n] for n in ("shirt", "belt", "buckle", "pouch", "scarf")]
OUTFITS["leather_trousers"] = [dyed("pants", "pants", (0.38, 0.245, 0.15), PANTS, 0.55)]
OUTFITS["leather_boots"] = [BY_NAME[n] for n in ("boots", "soles", "socks", "laces")]

# Backpacks. The big leather one is the one she used to start with; the linen one is a sack
# with a drawstring; the small one is a pouch of raw hide with the fur still on its flap.
OUTFITS["leather_backpack"] = [dyed("pack", "pack", (0.50, 0.29, 0.15), PACK, 0.60)] + [BY_NAME[n] for n in ("bands", "clips", "roll", "ties")]
OUTFITS["thick_straps"] = [BY_NAME["straps"]]
S = -0.142
sack = blend(0.022, ball((0, 1.150, S), (0.098, 0.088, 0.058)), box((0, 1.205, S + 0.004), (0.082, 0.085, 0.046), 0.040))
sack_neck = lambda P: np.maximum(np.hypot(P[:, 0] / 1.25, P[:, 2] - S - 0.006) - np.interp(P[:, 1], [1.27, 1.302, 1.330], [0.052, 0.030, 0.044]) + 0.0045 * np.sin(np.arctan2(P[:, 0], P[:, 2] - S) * 11), np.maximum(1.255 - P[:, 1], P[:, 1] - 1.332)) * 0.7
sack = blend(0.016, sack, sack_neck)
small_f = lambda P, g=sack: g(P) + 0.0034 * noise(P, 0.075, 72)
small_flap = both(grow(small_f, 0.0065), lambda P: np.maximum(1.205 + 0.9 * P[:, 0] ** 2 * 6 - P[:, 1], np.maximum(P[:, 1] - 1.272, P[:, 2] - S)), 0.005)
small_band = both(grow(small_f, 0.0035), lambda P: np.maximum(np.abs(P[:, 1] - 1.105) - 0.010, P[:, 2] - S - 0.03), 0.003)
cord = union(ring((0, 1.300, S + 0.006), 1, 0.037, 0.0052), path([(0.012, 1.300, S - 0.034), (0.026, 1.262, S - 0.068), (0.022, 1.222, S - 0.076)], 0.0036), path([(-0.012, 1.300, S - 0.034), (-0.020, 1.255, S - 0.068), (-0.026, 1.208, S - 0.076)], 0.0036))
toggle = limb((-0.013, 1.196, S - 0.0705), (0.013, 1.196, S - 0.0705), 0.0058, 0.0058)
def small_paint(P, N):
    c = cloth(FLAX, 74, 0.05, 1.10, 0.80)(P, N)
    return mix(c, np.array(FLAX) * 0.62, step(0.003, 0.0, np.abs(small_flap(P))) * (P[:, 1] < 1.225) * 0.5)
sack_parts = [
    (blend(0.002, small_f, small_flap), (-0.13, 1.03, -0.24), (0.13, 1.35, -0.06), 0.0044, 1500, small_paint, 0.95, 0, one("chest"), "sack"),
    (small_band, (-0.13, 1.08, -0.24), (0.13, 1.13, -0.06), 0.0034, 420, cloth(INDIGO, 43, 0.04, 1.12, 0.86), 0.95, 0, one("chest"), "band"),
    (cord, (-0.06, 1.19, -0.24), (0.06, 1.32, -0.08), 0.0026, 420, plain(ROPE, 44), 0.9, 0, one("chest"), "cord"),
    (toggle, (-0.025, 1.18, -0.23), (0.025, 1.21, -0.20), 0.0022, 90, plain(HAIR, 45), 0.6, 0, one("chest"), "toggle")]


def bigger(piece, k, pin):
    """A piece k times the size, growing away from a point that stays put."""
    p = list(piece); f, paint = p[0], p[5]; c = V(*pin)
    p[0] = lambda P: f((P - c) / k + c) * k
    p[1], p[2] = (tuple(float(x) for x in (V(*q) - c) * k + c) for q in p[1:3])
    p[5] = lambda P, N: paint((P - c) / k + c, N)
    return tuple(p)


OUTFITS["linen_backpack"] = [bigger(p, 1.20, (0, 1.235, -0.088)) for p in sack_parts]

HIDE = (0.71, 0.43, 0.26); FURRY = (0.86, 0.70, 0.50)
hide_f = blend(0.020, box((0, 1.165, S + 0.004), (0.080, 0.078, 0.042), 0.036), ball((0, 1.125, S), (0.090, 0.062, 0.056)))
hide_f = lambda P, g=hide_f: g(P) + 0.0030 * noise(P, 0.060, 81)
def hide_edge(P):  # how far above the flap's ragged edge
    x = P[:, 0]
    return P[:, 1] - (1.148 + 5.0 * x ** 2 + 0.0055 * np.sin(x * 210) + 0.0035 * np.sin(x * 390 + 1.0))
hide_flap = both(grow(hide_f, 0.0095), lambda P: np.maximum(-hide_edge(P), P[:, 2] - S - 0.030), 0.005)
def hide_paint(P, N):
    return mix(np.array(HIDE) * 0.84, np.minimum(np.array(HIDE) * 1.12, 1), 0.5 + 0.5 * noise(P, 0.045, 82))
def flap_paint(P, N):
    c = mix(np.array(HIDE) * 0.80, np.array(HIDE) * 1.02, 0.5 + 0.5 * noise(P * V(1, 0.35, 1), 0.016, 83))
    spots = step(0.42, 0.62, noise(P, 0.034, 84))
    return mix(mix(c, FURRY, spots * 0.75), FURRY, step(0.022, 0.006, hide_edge(P)))
hide_front = S - 0.060
hide_thongs = mirror(path(snug(curve([(0.034, 1.236, S - 0.030), (0.035, 1.205, hide_front), (0.034, 1.150, hide_front), (0.034, 1.108, hide_front)], 6), grow(hide_f, 0.0095), 0.0015), 0.0042))
hide_pegs = mirror(limb((0.020, 1.112, S - 0.0715), (0.048, 1.112, S - 0.0715), 0.0062, 0.0062))
hide_seam = union(*[limb((s * 0.083, y - 0.007, S - 0.016), (s * 0.083, y + 0.007, S + 0.016), 0.0036, 0.0036) for s in (-1, 1) for y in (1.105, 1.130, 1.155)])
OUTFITS["small_backpack"] = [
    (hide_f, (-0.12, 1.04, -0.23), (0.12, 1.27, -0.07), 0.0044, 1100, hide_paint, 0.8, 0, one("chest"), "pouch"),
    (hide_flap, (-0.12, 1.12, -0.24), (0.12, 1.28, -0.07), 0.0034, 1000, flap_paint, 0.95, 0, one("chest"), "flap"),
    (hide_thongs, (-0.05, 1.09, -0.24), (0.05, 1.26, -0.13), 0.0026, 420, plain(STRAP, 85), 0.7, 0, one("chest"), "thongs"),
    (hide_pegs, (-0.06, 1.10, -0.23), (0.06, 1.13, -0.20), 0.0024, 180, plain((0.90, 0.84, 0.70), 86), 0.6, 0, one("chest"), "pegs"),
    (hide_seam, (-0.10, 1.08, -0.19), (0.10, 1.18, -0.10), 0.0026, 420, plain(STRAP, 87), 0.8, 0, one("chest"), "seam")]


def armature():
    data = bpy.data.armatures.new("bones"); rig = bpy.data.objects.new("rig", data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig; rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, at) in JOINTS.items():
        b = data.edit_bones.new(name)
        b.head = (at[0], -at[2], at[1]); b.tail = (at[0], -at[2], at[1] + 0.05)
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT"); rig.select_set(False)
    return rig


def dress(pieces, name_, rig, near=()):
    """Makes one mesh on the bones. `near` is what else shades it."""
    # What casts soft shadows on what. Her arms swing about, so they mustn't stain her clothes.
    swings = ("hands", "sleeves")
    everything = list(pieces) + list(near)
    still = union(*[p[0] for p in everything if p[9] not in ("lids", "eyes", "brows") + swings])
    arms = union(*[p[0] for p in everything if p[9] in swings]) if any(p[9] in swings for p in everything) else still
    made = []
    for f, lo, hi, vx, tris, paint, rough, metal, bones, name in pieces:
        part = Part(f, lo, hi, vx, tris, paint, rough, metal, name, None, 0.022 if name in ("skin", "hands") else 0.035, dark=0.50)
        if name not in ("lids", "eyes", "brows"):
            part.world = arms if name in ("hands", "sleeves") else still
        ob = part.build(material(rough, metal))
        P = np.array([(v.co[0], v.co[2], -v.co[1]) for v in ob.data.vertices], np.float32)
        for bone, w in bones(P).items():
            g = ob.vertex_groups.new(name=bone)
            for i in np.nonzero(w > 0.004)[0]:
                g.add([int(i)], float(w[i]), "REPLACE")
        print("  ", name, len(ob.data.polygons)); made.append(ob)
    ob = join(made, name_)
    ob.parent = rig
    m = ob.modifiers.new("bones", "ARMATURE"); m.object = rig
    print("MADE", name_, len(ob.data.polygons), "triangles")


def build(pieces, out, name_):
    """Makes a whole model as one mesh. Used by make_trader.py."""
    clear()
    dress(pieces, name_, armature())
    export(out, export_skins=True)


if __name__ == "__main__":
    clear()
    rig = armature()
    skin = [OUTFITS["her"][0]]
    for name, pieces in OUTFITS.items():
        dress(pieces, name, rig, skin if name != "her" else ())
    export(OUT, export_skins=True)
