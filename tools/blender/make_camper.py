"""The FIRST camper, a woman with a ponytail; the game now uses make_woman.py. Kept because make_trader.py borrows her
hands, boots and bones. It only writes to a file you name, so it can't replace the new one. Every set of clothes she can wear is a mesh of its own on the same bones.
She stands with her arms straight down; scripts/camper.gd moves her bones.
Her first jacket, trousers and boots (PIECES) are the level 2 clothes, dyed like leather.
Run:  blender -b --factory-startup -P tools/blender/make_camper.py -- <file.glb>"""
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


def neck_w(P):
    t = step(1.415, 1.495, P[:, 1])
    return {"chest": 1 - t, "head": t}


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
    top = step(0.152, 0.112, np.abs(P[:, 0])) * step(1.30, 1.37, P[:, 1]) * 0.8  # her shoulder goes some of the way with her chest
    out = {b: w * (1 - top) for b, w in out.items()}; out["chest"] = top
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


def snug(points, f, off):
    """Moves points along until they lie `off` outside a surface."""
    P = np.array(points, np.float32)
    for _ in range(12):
        e = 0.002; g = np.stack([(f(P + V(*(e if i == j else 0 for j in range(3)))) - f(P - V(*(e if i == j else 0 for j in range(3))))) / (2 * e) for i in range(3)], axis=1)
        P = P - (f(P) - off)[:, None] * g / np.maximum((g * g).sum(axis=1), 0.2)[:, None]
    return [tuple(float(x) for x in p) for p in P]

skull = blend(0.022, ball((0, 1.607, -0.016), (0.0735, 0.0880, 0.0910)), ball((0, 1.640, 0.026), (0.0540, 0.0420, 0.0470)), ball((0, 1.566, 0.014), (0.0530, 0.0690, 0.0650)))
face = blend(0.020, skull, mirror(limb((0.0440, 1.5450, -0.002), (0.0100, 1.5010, 0.0490), 0.0160, 0.0130)), ball((0, 1.4985, 0.0560), (0.0150, 0.0125, 0.0135)), ball((0, 1.5150, 0.0480), (0.0260, 0.0200, 0.0190)),
             mirror(ball((0.0400, 1.5700, 0.0415), (0.0215, 0.0170, 0.0205))), mirror(ball((0.0260, 1.5430, 0.0390), (0.0210, 0.0240, 0.0200))), ball((0, 1.5365, 0.0570), (0.0270, 0.0210, 0.0205)))
face = carve(face, mirror(ball((0.0305, 1.5940, 0.0990), (0.0190, 0.0125, 0.0215))), 0.012)
face = blend(0.016, face, mirror(limb((0.0140, 1.6185, 0.0745), (0.0460, 1.6200, 0.0580), 0.0050, 0.0042)))
# Nose: a slim bridge, a small round tip and its two wings
face = blend(0.010, face, limb((0, 1.6060, 0.0760), (0, 1.5700, 0.0890), 0.0042, 0.0054), ball((0, 1.5650, 0.0915), (0.0068, 0.0062, 0.0064)))
face = blend(0.004, face, mirror(ball((0.0076, 1.5615, 0.0850), (0.0046, 0.0044, 0.0060))))
face = carve(face, mirror(ball((0.0042, 1.5575, 0.0885), (0.0022, 0.0018, 0.0034))), 0.0025)
face = carve(face, limb((0, 1.5535, 0.0860), (0, 1.5450, 0.0850), 0.0012, 0.0016), 0.0040)
# Lips: a bow on top, fuller below, and the line between them turned up a little at the ends
def on_face(points, n, off, f=face):
    return curve(snug(points, f, off), n)
LINE = on_face([(-0.0225, 1.5392, 0.069), (-0.0165, 1.5362, 0.073), (-0.0090, 1.5350, 0.079), (0, 1.5345, 0.081), (0.0090, 1.5350, 0.079), (0.0165, 1.5362, 0.073), (0.0225, 1.5392, 0.069)], 4, 0.0012)
upper_lip = path(on_face([(-0.0212, 1.5388, 0.069), (-0.0125, 1.5388, 0.077), (-0.0042, 1.5391, 0.080), (0, 1.5378, 0.080), (0.0042, 1.5391, 0.080), (0.0125, 1.5388, 0.077), (0.0212, 1.5388, 0.069)], 4, 0.0002), np.interp(np.linspace(0, 1, 25), [0, 0.25, 0.5, 0.75, 1], [0.0006, 0.0026, 0.0031, 0.0026, 0.0006]))
lower_lip = path(on_face([(-0.0190, 1.5358, 0.071), (-0.0115, 1.5316, 0.077), (0, 1.5311, 0.079), (0.0115, 1.5316, 0.077), (0.0190, 1.5358, 0.071)], 5, 0.0004), np.interp(np.linspace(0, 1, 21), [0, 0.25, 0.5, 0.75, 1], [0.0006, 0.0032, 0.0040, 0.0032, 0.0006]))
face = blend(0.0028, face, upper_lip, lower_lip, path(LINE, 0.0014))
def lip_line(P):
    """How far above or below the line between her lips a point is."""
    x, y = np.array([q[0] for q in LINE]), np.array([q[1] for q in LINE])
    return np.abs(P[:, 1] - np.interp(P[:, 0], x, y)) + np.maximum(np.abs(P[:, 0]) - 0.0215, 0)
# Eyelids are part of her face, open in an almond shape. Behind the upper one waits the lid that blinks.
EYE = (0.0300, 1.5945, 0.0640); BALL = 0.0168
def almond(d):
    """How far outside the opening a direction from the middle of the eye is (x is away from her nose)."""
    u = np.arctan2(d[:, 0], d[:, 2]); v = np.arctan2(d[:, 1], np.hypot(d[:, 0], d[:, 2]))
    v = v - 0.07 * u; k = np.maximum(1 - (np.abs(u) / 0.98) ** 2.2, -1)
    return np.where(d[:, 2] > 0.001, np.maximum(v - 0.52 * k, -0.36 * k - v), 1.0)
def eye_opening(P):
    d = P - V(*EYE); return almond(d) * 0.0150
face = blend(0.010, face, mirror(ball(EYE, BALL / H + 0.0034)))
face = carve(face, mirror(eye_opening), 0.0012)
ears = mirror(blend(0.003, carve(ball((0.0760, 1.5780, -0.012), (0.0085, 0.0260, 0.0160)), ball((0.0860, 1.5810, -0.009), (0.0085, 0.0185, 0.0100)), 0.002), ball((0.0755, 1.5570, -0.006), (0.0050, 0.0065, 0.0060)), limb((0.0800, 1.5700, 0.001), (0.0790, 1.5880, 0.000), 0.0026, 0.0022)))
head_shape = head_space(blend(0.006, face, ears))
neck = tube([(0, 1.360, -0.014, 0.0600), (0, 1.400, -0.018, 0.0540), (0, 1.440, -0.020, 0.0465), (0, 1.480, -0.018, 0.0415), (0, 1.530, -0.014, 0.0410)])
skin_f = blend(0.014, head_shape, neck)
def face_keep(P):
    """More triangles for the front of her face, most of all round her eyes and mouth."""
    q = (P - V(*HC)) / H + V(*HC); x = np.abs(q[:, 0])
    near = np.exp(-((x / 0.026) ** 2 + ((q[:, 1] - 1.545) / 0.024) ** 2)) + np.exp(-(((x - 0.030) / 0.022) ** 2 + ((q[:, 1] - 1.595) / 0.016) ** 2))
    return np.where(q[:, 2] > 0.035, 0.35 + 0.65 * np.clip(near * 1.4, 0, 1), np.where(x > 0.074, 0.45, 0.10))

def eye_at(s):
    c = np.array(HC); return (np.array(EYE) * (s, 1, 1) - c) * H + c


def skin_paint(P, N):
    q = (P - V(*HC)) / H + V(*HC); x = np.abs(q[:, 0]); y = q[:, 1]; z = q[:, 2]
    c = mix(np.array(SKIN) * 0.985, np.array(SKIN) * V(1.02, 1.03, 1.04), 0.5 + 0.5 * noise(P, 0.05, 2))
    c = mix(c, np.array(SKIN) * V(0.90, 0.84, 0.80), step(1.520, 1.470, y) * 0.55)  # under her jaw
    blush = np.exp(-(((x - 0.041) / 0.020) ** 2 + ((y - 1.562) / 0.015) ** 2)) * (z > 0.02)
    c = mix(c, (0.90, 0.53, 0.44), blush * 0.38)
    c = mix(c, (0.90, 0.57, 0.47), np.exp(-((x / 0.011) ** 2 + ((y - 1.563) / 0.010) ** 2)) * (z > 0.085) * 0.35)
    c = mix(c, (0.90, 0.55, 0.45), step(0.0735, 0.0800, x) * (y > 1.545) * 0.45)  # ears
    lips = np.minimum(upper_lip(q), lower_lip(q))
    c = mix(c, (0.79, 0.44, 0.39), step(0.0014, 0.0000, lips) * (z > 0.055) * 0.80)
    c = mix(c, (0.46, 0.20, 0.19), step(0.0017, 0.0004, lip_line(q)) * (z > 0.055) * 0.70)
    c = mix(c, (0.50, 0.27, 0.21), np.exp(-(((x - 0.0042) / 0.0026) ** 2 + ((y - 1.5577) / 0.0022) ** 2)) * (z > 0.080) * 0.7)  # nostrils
    socket = np.exp(-(((x - 0.0305) / 0.021) ** 2 + ((y - 1.598) / 0.012) ** 2)) * (z > 0.045)
    c = mix(c, (0.70, 0.43, 0.35), socket * 0.20)
    rim = np.abs(eye_opening(np.column_stack([x, y, z])))
    return mix(c, (0.62, 0.33, 0.28), step(0.0016, 0.0002, rim) * (z > 0.05) * (x > 0.0165) * 0.35)


def eyes_paint(P, N):
    c = np.tile(V(0.93, 0.905, 0.88), (len(P), 1))
    for s in (-1, 1):
        e = eye_at(s); mine = P[:, 0] * s > 0
        d = (P - e); d = d / np.linalg.norm(d, axis=1)[:, None]
        look = V(s * 0.05, -0.02, 1.0); look = look / np.linalg.norm(look)
        a = np.arccos(np.clip(d @ look, -1, 1)); turn = np.arctan2(d[:, 0], d[:, 1])
        white = mix(c, (0.84, 0.64, 0.58), step(0.75, 1.25, a) * 0.6)
        t = mix((0.45, 0.31, 0.14), (0.37, 0.43, 0.24), step(0.27, 0.50, a) * (0.8 + 0.2 * np.sin(turn * 23)))
        t = mix(t, (0.11, 0.09, 0.07), step(0.52, 0.63, a))
        t = mix(t, (0.03, 0.025, 0.025), step(0.31, 0.25, a))
        t = np.where((a < 0.64)[:, None], t, white)
        t = mix(t, t * 0.55, step(0.10, 0.42, d[:, 1]))  # in the shade of the lid
        shine = V(0.20, 0.26, 0.94); shine = np.linalg.norm(d - shine / np.linalg.norm(shine), axis=1) < 0.12
        t = np.where(shine[:, None], V(1, 1, 1), t)
        c = np.where(mine[:, None], t, c)
    return c


def lash_line(s):
    out = []
    for u in np.linspace(-0.72, 0.98, 9):
        v = 0.52 * max(1 - (abs(u) / 0.98) ** 2.2, 0) + 0.07 * u + (0.10 if u > 0.9 else 0.0)
        out.append(eye_at(s) + np.array([np.sin(u) * np.cos(v) * s, np.sin(v), np.cos(u) * np.cos(v)]) * (BALL + 0.0034))
    return path(out, [0.0004, 0.0008, 0.0011, 0.0013, 0.0014, 0.0014, 0.0013, 0.0011, 0.0004])


def lids_f(P):
    best = None
    for s in (-1, 1):
        d = P - eye_at(s).astype(np.float32)
        v = np.abs(np.linalg.norm(d, axis=1) - BALL - 0.0013) - 0.0010
        v = np.minimum(np.maximum(v, (d * V(0, -0.84, 0.54)).sum(axis=1)), lash_line(s)(P))
        best = v if best is None else np.minimum(best, v)
    return best


def lids_paint(P, N):
    c = np.tile(V(*SKIN) * V(0.93, 0.82, 0.79), (len(P), 1)); dark = np.zeros(len(P), np.float32)
    for s in (-1, 1):
        dark = np.maximum(dark, step(0.0014, 0.0002, lash_line(s)(P)))
    return mix(c, (0.13, 0.07, 0.05), dark)


brow_line = [(0.0135, 1.6232, 0.086), (0.0265, 1.6268, 0.082), (0.0390, 1.6262, 0.074), (0.0500, 1.6195, 0.064)]
brows = None  # made below, once snug() exists

# Hair: every lock runs from the hairline back to the tie, where a high ponytail starts, and a few are loose beside her face.
TIE = V(0, 1.698, -0.100)
def flow(P):
    """Which way round the head a point is, seen from the tie: the same all along a strand."""
    a = V(0, 1.585, 0.035) - TIE; a = a / np.linalg.norm(a); u = V(1, 0, 0); v = np.cross(a, u); d = P - TIE
    return np.arctan2(d @ u, d @ v)
def strands(P):
    a = flow(P) + noise(P, 0.10, 7) * 0.035
    return np.sin(a * 34) * 0.45 + np.sin(a * 71 + 1.3) * 0.35 + np.sin(a * 137) * 0.20

cap_plain = grow(ball((0, 1.609, -0.018), (0.0740, 0.0890, 0.0920)), 0.0085)
face_hole = blend(0.014, ball((0.003, 1.565, 0.100), (0.0610, 0.0850, 0.080)), mirror(ball((0.078, 1.545, 0.030), (0.030, 0.050, 0.030))), ball((0, 1.475, 0.0), (0.12, 0.052, 0.13)))  # the trader's
def hairline(a):
    """How low her hair grows, going round from the front (0) past the ear (1.5) to the back."""
    return np.interp(np.abs(a), [0, 0.35, 0.70, 0.95, 1.12, 1.20, 1.30, 1.38, 1.70, 1.85, 2.2, 3.15], [1.666, 1.667, 1.656, 1.632, 1.604, 1.572, 1.570, 1.602, 1.602, 1.580, 1.548, 1.522]).astype(np.float32)
round_head = lambda P: np.arctan2(P[:, 0], P[:, 2] + 0.018)
cap = both(cap_plain, lambda P: (hairline(round_head(P)) - P[:, 1]) * 0.7, 0.004)
def on_head(a, y):
    """The point on her hair at angle a and height y."""
    k = np.sqrt(max(1 - ((y - 1.609) / 0.0975) ** 2, 0)); return np.array([0.0825 * k * np.sin(a), y, -0.018 + 0.1005 * k * np.cos(a)])
def locks_back():
    """Locks swept back from all along the hairline."""
    out = []; rng = np.random.default_rng(12)
    for a in np.linspace(-0.98, 0.98, 19):
        at = on_head(a, float(hairline(np.array([a]))[0]) + 0.007); to = np.array(TIE, float) + np.array([at[0] * 0.12, 0, 0])
        side = 0.012 * np.sign(at[0] + 0.022) * np.exp(-((a + 0.25) / 0.5) ** 2)  # falls away from a side parting
        pts = [at] + [at * (1 - t) + to * t + np.array([side * np.sin(t * 3.1), 0.050 * np.sin(t * 3.1), 0]) for t in (0.25, 0.5, 0.75)] + [to]
        line = curve(snug(pts, cap_plain, -0.0045 + rng.uniform(-0.0008, 0.0012)), 5); t = np.linspace(0, 1, len(line))
        out.append(path(line, 0.0088 * np.interp(t, [0, 0.25, 0.75, 1], [0.45, 1, 0.9, 0.5])))
    return out
def make_hair():
    base = blend(0.0035, cap, *locks_back())
    return head_space(lambda P: base(P) - strands(P) * 0.0009)
def make_wisps():
    """A few loose strands beside her face."""
    out = []
    for s, a, dx, end, r in ((1, 0.62, 0.0, 1.500, 0.0034), (1, 0.70, 0.003, 1.520, 0.0030), (1, 0.82, 0.006, 1.545, 0.0026), (-1, 0.70, 0.0, 1.515, 0.0033), (-1, 0.80, 0.003, 1.535, 0.0028), (-1, 0.92, 0.005, 1.555, 0.0024)):
        a0 = on_head(a, float(hairline(np.array([a]))[0]) + 0.010); drop = a0[1] - end
        pts = [a0 + np.array([0, 0.004, -0.004]), a0 + np.array([0.006, -0.10 * drop, 0.006]), (0.0655 + dx, a0[1] - 0.38 * drop, 0.0545 - dx * 1.6), (0.0660 + dx, a0[1] - 0.72 * drop, 0.0520 - dx * 1.6), (0.0600 + dx, end, 0.0540 - dx * 1.6)]
        line = curve([(p[0] * s, p[1], p[2]) for p in pts], 5)
        out.append(path(line, np.interp(np.linspace(0, 1, len(line)), [0, 0.35, 0.75, 1], [r * 0.6, r, r * 0.8, r * 0.12])))
    return head_space(blend(0.0015, *out))
tail_pts = curve([(0, 1.690, -0.100), (0, 1.712, -0.150), (0.004, 1.655, -0.205), (0.010, 1.560, -0.205), (0.012, 1.490, -0.190), (0.006, 1.425, -0.205)], 6)
def make_tail():
    """Locks side by side that part toward the ends."""
    out = []; rng = np.random.default_rng(5); n = len(tail_pts); t = np.linspace(0, 1, n)
    wide = np.interp(t, [0, 0.10, 0.30, 0.62, 0.88, 1], [0.010, 0.014, 0.024, 0.024, 0.017, 0.012])
    for i in range(11):
        a = i * 2.4; far = 0.0 if i == 0 else rng.uniform(0.75, 1.05); end = int(n * rng.uniform(0.80, 1.0)); twist = rng.uniform(-0.8, 0.8)
        line = [np.array(q) + np.array([np.cos(a + twist * v), 0.10 * np.sin(a), np.sin(a + twist * v)]) * w * far for q, w, v in zip(tail_pts, wide, t)][:end]
        u = np.linspace(0, 1, end)
        out.append(path(line, np.interp(u, [0, 0.12, 0.4, 0.75, 1], [0.010, 0.0125, 0.0150, 0.0110, 0.0012])))
    f = blend(0.004, *out)
    return lambda P: f(P) + 0.0010 * np.sin(np.arctan2(P[:, 0], P[:, 2] + 0.20) * 26 + noise(P, 0.10, 9) * 2.0)
def hair_paint(P, N):
    q = (P - V(*HC)) / H + V(*HC)
    s = np.where(P[:, 2] < -0.130, np.sin(np.arctan2(P[:, 0], P[:, 2] + 0.20) * 26 + noise(P, 0.08, 9) * 3), strands(q))
    c = mix(np.array(HAIR) * 0.66, np.array(HAIR) * 1.22, 0.5 + 0.5 * s)
    c = mix(c, np.array(HAIR) * 0.55, step(0.045, 0.012, np.linalg.norm(q - TIE, axis=1)) * 0.6)  # darker where it's gathered
    return mix(c, GLINT, np.exp(-((N[:, 1] - 0.62) / 0.24) ** 2) * (0.22 + 0.22 * s))
tie = turned(ring((0, 0, 0), 1, 0.0225, 0.0085), rx(-0.9))
tie = moved(tie, (0, 1.703, -0.121))


# Her body under the clothes
ribs = ball((0, 1.265, -0.006), (0.128, 0.150, 0.090)); waist = ball((0, 1.105, 0.0), (0.102, 0.110, 0.077))
hips = ball((0, 0.965, -0.010), (0.146, 0.100, 0.104)); bust = mirror(ball((0.056, 1.278, 0.050), (0.054, 0.050, 0.046)))
shoulders = blend(0.03, limb((-0.108, 1.376, -0.018), (0.108, 1.376, -0.018), 0.043, 0.043), limb((0, 1.36, -0.02), (0, 1.43, -0.02), 0.07, 0.052), mirror(limb((0.104, 1.380, -0.020), (0.036, 1.418, -0.026), 0.0380, 0.0330)))
body = blend(0.05, ribs, waist, shoulders)
body = blend(0.030, body, bust)
trunk = blend(0.05, body, hips)

# How cloth folds on her: it bunches where she bends and where it is held in, and hangs in long folds where it's loose.
def sleeve_folds(P, much=1.0, end=0.955):
    a = np.arctan2(P[:, 0] - ARM, P[:, 2] + 0.010); y = P[:, 1]; inner = 0.35 + 0.65 * (0.5 + 0.5 * np.cos(a))
    elbow = np.exp(-((y - 1.115) / 0.062) ** 2) * inner * pleat((y + 0.020 * np.abs(np.sin(a * 0.5)) + 0.011 * noise(P, 0.075, 41)) * 6.283 / 0.036)
    wrist = np.exp(-((y - end) / 0.036) ** 2) * pleat((y + 0.007 * np.sin(a * 2 + 0.7) + 0.005 * noise(P, 0.05, 44)) * 6.283 / 0.026)
    pulled = np.exp(-((y - 1.300) / 0.060) ** 2) * pleat(a * 4 + y * 45)
    return much * (0.0042 * elbow + 0.0030 * wrist + 0.0022 * pulled + 0.0013 * noise(P * V(1, 0.6, 1), 0.075, 42))


def leg_folds(P, much=1.0, end=0.30):
    a = np.arctan2(P[:, 0] - HIP, P[:, 2]); y = P[:, 1]; behind = 0.35 + 0.65 * (0.5 - 0.5 * np.cos(a))
    knee = np.exp(-((y - 0.505) / 0.070) ** 2) * behind * pleat((y + 0.026 * np.abs(np.cos(a * 0.5)) + 0.014 * noise(P, 0.09, 51)) * 6.283 / 0.046)
    ankle = np.exp(-((y - end) / 0.055) ** 2) * pleat((y + 0.010 * np.sin(a * 2 + 1.0) + 0.011 * noise(P, 0.07, 52)) * 6.283 / 0.038)
    crotch = np.exp(-((y - 0.865) / 0.060) ** 2) * pleat(np.arctan2(y - 0.925, np.abs(P[:, 0]) + 0.015) * 11)
    long = step(0.90, 0.75, y) * step(0.42, 0.55, y) * pleat(a * 3 + y * 7 + 0.6)
    return much * (0.0046 * knee + 0.0042 * ankle + 0.0028 * crotch + 0.0016 * long + 0.0015 * noise(P * V(1, 0.5, 1), 0.09, 53))


def body_folds(P, much=1.0, held=1.072):
    a = np.arctan2(P[:, 0], P[:, 2]); y = P[:, 1]; x = np.abs(P[:, 0])
    armpit = np.exp(-np.hypot(x - 0.125, y - 1.285) / 0.055) * pleat(np.arctan2(y - 1.285, 0.150 - x) * 9)
    waist = np.exp(-((y - held - 0.035) / 0.036) ** 2) * pleat(a * 15 + noise(P * V(1, 0.3, 1), 0.10, 31) * 1.8)
    skirts = step(held, held - 0.13, y) * pleat(a * 10 + noise(P * V(1, 0.3, 1), 0.12, 32) * 1.5)
    return much * (0.0040 * armpit + 0.0034 * waist + 0.0042 * skirts + 0.0016 * noise(P * V(1, 0.7, 1), 0.10, 33))


# Shirt, and the open jacket over it
shirt_f = both(grow(trunk, 0.005), lambda P: 1.10 - P[:, 1], 0.01)
flare = lambda P: 0.016 + 0.012 * step(1.05, 0.93, P[:, 1])
folds = body_folds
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
coat_all = blend(0.004, coat, pockets, chest_pocket)
lapels = blend(0.004, lapel_snug, back_collar)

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
sleeve_f = tube([(0.110, 1.386, -0.014, 0.0430), (0.144, 1.364, -0.012, 0.0465), (0.162, 1.315, -0.012, 0.0455), (0.168, 1.240, -0.012, 0.0432), (0.167, 1.112, -0.012, 0.0395), (0.166, 1.000, -0.008, 0.0360), (0.166, 0.900, -0.005, 0.0315)])
def sleeve(P):
    return np.maximum(sleeve_f(P) + sleeve_folds(P), 0.898 - P[:, 1])
cuff = lambda P: np.maximum(limb((ARM, 0.935, -0.006), (ARM, 0.89, -0.004), 0.0350, 0.0350)(P), np.abs(P[:, 1] - 0.911) - 0.0165)
patch = both(grow(sleeve, 0.004), ball((ARM + 0.01, 1.112, -0.051), (0.030, 0.046, 0.032)), 0.003)
sleeves = mirror(blend(0.004, sleeve, cuff, patch))
def sleeve_paint(P, N):
    c = cloth(JACKET, 43)(P, N)
    c = mix(c, np.array(JACKET) * 0.70, (P[:, 1] < 0.930) * 0.8)
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]])
    return mix(c, STRAP, step(0.004, 0.0, ball((ARM + 0.01, 1.112, -0.051), (0.030, 0.046, 0.032))(q)) * 0.9)

# Hands, palms toward her sides
palm = blend(0.012, limb((ARM, 0.915, -0.004), (ARM, 0.878, -0.003), 0.0205, 0.0200, (0.82, 1, 1.12)), box((ARM - 0.001, 0.838, -0.001), (0.0112, 0.040, 0.0345), 0.011), ball((ARM - 0.010, 0.850, 0.022), (0.0110, 0.0240, 0.0150)), ball((ARM - 0.008, 0.838, -0.022), (0.0085, 0.0240, 0.0110)))
fingers = []; FINGERS = [(0.0265, 0.070, 0.0080), (0.0090, 0.079, 0.0084), (-0.0088, 0.074, 0.0081), (-0.0258, 0.058, 0.0070)]
for z, long, r in FINGERS:
    at = lambda t, x=0.0, z=z, long=long: (ARM - 0.001 - 0.010 * t * t + x, 0.806 - long * t, z)
    fingers.append(blend(0.002, path([at(-0.12), at(0.24), at(0.42), at(0.60), at(0.72), at(0.86), at(1.0)], [r * 1.05, r * 0.94, r * 1.02, r * 0.88, r * 0.94, r * 0.86, r * 0.68]), ball(at(-0.02, 0.0055), (0.0055, 0.0075, 0.0070))))
thumb = path(curve([(ARM - 0.004, 0.878, 0.018), (ARM - 0.011, 0.850, 0.039), (ARM - 0.016, 0.828, 0.0485), (ARM - 0.021, 0.804, 0.0520)], 4), np.interp(np.linspace(0, 1, 13), [0, 0.3, 0.62, 0.72, 0.9, 1], [0.0140, 0.0118, 0.0092, 0.0098, 0.0086, 0.0064]))
hands = mirror(blend(0.0048, palm, blend(0.0016, *fingers), thumb))
def nails(P):
    """How much of a fingernail a point is on: on the back of each finger, near its tip."""
    x = np.abs(P[:, 0]); best = np.zeros(len(P), np.float32)
    for z, long, r in FINGERS:
        q = ((P[:, 1] - (0.806 - long * 0.93)) / 0.0070) ** 2 + ((P[:, 2] - z) / (r * 0.62)) ** 2
        best = np.maximum(best, step(1.25, 0.75, q) * (x > ARM - 0.008))
    return best
def hand_paint(P, N):
    c = mix(np.array(SKIN) * 0.98, np.array(SKIN) * 1.05, 0.5 + 0.5 * noise(P, 0.03, 3))
    joints = sum(np.exp(-((P[:, 1] - (0.806 - long * t)) / 0.0045) ** 2) * (np.abs(P[:, 2] - z) < 0.0085) for z, long, r in FINGERS for t in (-0.02, 0.42)) * (np.abs(P[:, 0]) > ARM)
    c = mix(c, (0.90, 0.56, 0.46), step(0.80, 0.735, P[:, 1]) * 0.28 + joints * 0.30)
    return mix(c, (0.97, 0.78, 0.70), nails(P) * 0.85)

# Trousers
leg_f = tube([(HIP - 0.006, 0.915, -0.012, 0.0850), (HIP - 0.003, 0.820, -0.008, 0.0785), (HIP + 0.002, 0.700, 0.000, 0.0675), (HIP + 0.003, 0.590, 0.006, 0.0585), (HIP + 0.004, 0.500, 0.007, 0.0535), (HIP + 0.005, 0.400, -0.006, 0.0525), (HIP + 0.005, 0.320, -0.012, 0.0490), (HIP + 0.006, 0.230, -0.010, 0.0410)])
def leg(P):
    return np.maximum(leg_f(P) + leg_folds(P, 1.0, 0.335), 0.262 - P[:, 1])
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


brows = head_space(mirror(path(snug(curve(brow_line, 5), blend(0.006, face, ears), 0.0006), np.interp(np.linspace(0, 1, 16), [0, 0.35, 1], [0.0020, 0.0025, 0.0009]))))
eyes = union(ball(eye_at(-1), BALL), ball(eye_at(1), BALL))
hair_shape = make_hair(); tail_f = make_tail(); wisps_f = make_wisps()
PIECES = [
    # shape, low corner, high corner, voxel, triangles, paint, roughness, metal, bones, name
    (skin_f, (-0.11, 1.37, -0.13), (0.11, 1.73, 0.13), 0.0012, 9000, skin_paint, 0.58, 0, neck_w, "skin"),
    (eyes, (-0.07, 1.57, 0.03), (0.07, 1.65, 0.12), 0.0012, 1400, eyes_paint, 0.12, 0, one("head"), "eyes"),
    (lids_f, (-0.08, 1.57, 0.03), (0.08, 1.66, 0.125), 0.0009, 1500, lids_paint, 0.6, 0, one("lids"), "lids"),
    (hair_shape, (-0.12, 1.46, -0.15), (0.12, 1.75, 0.13), 0.0022, 6500, hair_paint, 0.55, 0, one("head"), "hair"),
    (wisps_f, (-0.11, 1.46, -0.01), (0.11, 1.74, 0.11), 0.0014, 1500, hair_paint, 0.55, 0, one("head"), "wisps"),
    (brows, (-0.07, 1.59, 0.03), (0.07, 1.66, 0.12), 0.0016, 360, plain(np.array(HAIR) * 0.62, 5), 0.8, 0, one("head"), "brows"),
    (tail_f, (-0.08, 1.36, -0.27), (0.08, 1.76, -0.07), 0.0026, 3200, hair_paint, 0.55, 0, tail_w, "tail"),
    (tie, (-0.05, 1.66, -0.17), (0.05, 1.75, -0.07), 0.0032, 180, plain(SCARF), 0.8, 0, one("head"), "tie"),
    (shirt_f, (-0.15, 1.09, -0.02), (0.15, 1.45, 0.14), 0.0055, 500, cloth(SHIRT, 81, 0.04, 1.04, 0.92), 0.85, 0, torso_w, "shirt"),
    (coat_all, (-0.20, 0.86, -0.16), (0.20, 1.48, 0.17), 0.0036, 5200, coat_paint, 0.85, 0, torso_w, "coat"),
    (lapels, (-0.09, 1.20, -0.12), (0.09, 1.48, 0.15), 0.0030, 1400, cloth(LINING, 34, 0.02, 1.08, 0.84), 0.95, 0, torso_w, "lining"),
    (belt_f, (-0.16, 1.04, -0.14), (0.16, 1.10, 0.14), 0.0040, 380, plain(STRAP, 83), 0.6, 0, torso_w, "belt"),
    (buckle, (-0.03, 1.04, 0.07), (0.03, 1.10, 0.14), 0.0022, 160, plain(BRASS, 84, 0.08), 0.35, 0.5, torso_w, "buckle"),
    (pouch, (-0.17, 0.99, 0.02), (-0.05, 1.10, 0.14), 0.0035, 260, plain(STRAP, 85, 0.2), 0.65, 0, torso_w, "pouch"),
    (scarf, (-0.10, 1.29, -0.12), (0.10, 1.50, 0.15), 0.0038, 900, cloth(SCARF, 86, 0.03, 1.10, 0.80), 0.9, 0, one("chest"), "scarf"),
    (sleeves, (-0.26, 0.88, -0.09), (0.26, 1.45, 0.07), 0.0036, 3600, sleeve_paint, 0.85, 0, arm_w, "sleeves"),
    (hands, (-0.22, 0.70, -0.06), (0.22, 0.95, 0.08), 0.0018, 3600, hand_paint, 0.62, 0, hand_w, "hands"),
    (pants_f, (-0.22, 0.20, -0.15), (0.22, 1.07, 0.13), 0.0042, 4600, pants_paint, 0.85, 0, leg_w, "pants"),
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
bare_arm = tube([(0.108, 1.383, -0.014, 0.0350), (0.146, 1.367, -0.012, 0.0425), (0.163, 1.318, -0.012, 0.0415), (0.166, 1.245, -0.010, 0.0358), (0.166, 1.170, -0.011, 0.0322), (0.166, 1.112, -0.012, 0.0298), (0.167, 1.055, -0.008, 0.0308), (0.167, 0.985, -0.006, 0.0268), (0.166, 0.925, -0.004, 0.0215), (0.166, 0.895, -0.004, 0.0200)])
XB = HIP + 0.006
bare_leg = blend(0.012, tube([(HIP - 0.006, 0.930, -0.012, 0.0800), (HIP - 0.002, 0.840, -0.005, 0.0735), (HIP + 0.002, 0.700, 0.004, 0.0605), (HIP + 0.003, 0.585, 0.008, 0.0488), (HIP + 0.004, 0.505, 0.009, 0.0432), (HIP + 0.005, 0.445, 0.000, 0.0422), (HIP + 0.005, 0.370, -0.014, 0.0462), (HIP + 0.006, 0.285, -0.017, 0.0395), (HIP + 0.006, 0.185, -0.015, 0.0288), (XB, 0.115, -0.014, 0.0268)]),
                 ball((HIP + 0.004, 0.508, 0.036), (0.0220, 0.0270, 0.0165)))
foot = blend(0.016, ball((XB, 0.030, -0.030), (0.0265, 0.0310, 0.0270)), limb((XB, 0.128, -0.014), (XB, 0.062, -0.010), 0.0255, 0.0290),
             limb((XB, 0.060, 0.000), (XB + 0.002, 0.026, 0.074), 0.0265, 0.0190, (1.12, 1, 1)), limb((XB + 0.010, 0.022, -0.020), (XB + 0.014, 0.019, 0.060), 0.0175, 0.0165), ball((XB - 0.012, 0.021, 0.074), (0.0190, 0.0185, 0.0210)), ball((XB + 0.020, 0.019, 0.062), (0.0165, 0.0165, 0.0230)),
             ball((XB - 0.0245, 0.082, -0.008), (0.0075, 0.0100, 0.0090)), ball((XB + 0.0245, 0.074, -0.014), (0.0075, 0.0100, 0.0090)))
toes = union(*[limb((XB + x, 0.0160, z - 0.018), (XB + x + 0.001, r * 1.02, z), r * 0.92, r) for x, z, r in ((-0.0170, 0.1040, 0.0118), (0.0010, 0.1055, 0.0085), (0.0135, 0.1005, 0.0080), (0.0248, 0.0930, 0.0074), (0.0345, 0.0830, 0.0068))])
bare_foot = lambda P, g=blend(0.0035, foot, toes): np.maximum(g(P), 0.001 - P[:, 1])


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
tee_base = blend(0.05, grow(trunk, 0.0075), skirt(1.010, 0.128, 0.094, 0.900, 0.178, 0.119))
tee = lambda P: tee_base(P) + body_folds(P, 0.75, 1.03)
tee = both(tee, lambda P: np.maximum(0.905 - P[:, 1], P[:, 1] - 1.432), 0.006)
tee = carve(tee, no_neck, 0.006)
tee_sleeve_f = tube([(0.106, 1.388, -0.014, 0.0400), (0.143, 1.366, -0.012, 0.0455), (0.163, 1.318, -0.012, 0.0452), (0.170, 1.235, -0.012, 0.0455)])
tee_sleeve = lambda P: np.maximum(tee_sleeve_f(P) + 0.0020 * pleat(np.arctan2(P[:, 0] - ARM, P[:, 2] + 0.01) * 5 + P[:, 1] * 30) * step(1.36, 1.27, P[:, 1]) + 0.0010 * noise(P, 0.06, 22), 1.262 - P[:, 1])
tee_sleeves = mirror(tee_sleeve)


def tee_paint(P, N):
    c = cloth(SHIRTING, 23, 0.06, 1.05, 0.93)(P, N)
    hem = (np.abs(P[:, 1] - 0.922) < 0.0022) | ((np.abs(P[:, 1] - 1.276) < 0.0022) & (np.abs(P[:, 0]) > 0.12))
    return mix(c, np.array(SHIRTING) * 0.74, hem * 0.7 + (no_neck(P) < 0.0085) * 0.45)


short_leg = lambda P: np.maximum(limb((HIP - 0.004, 0.905, -0.010), (HIP + 0.006, 0.66, 0.002), 0.0860, 0.0745)(P) + leg_folds(P, 0.9, 0.0), 0.690 - P[:, 1])
shorts = blend(0.024, both(grow(trunk, 0.006), lambda P: np.maximum(P[:, 1] - 1.030, 0.88 - P[:, 1]), 0.010), mirror(short_leg))


def shorts_paint(P, N):
    c = cloth(SHORTS, 25, 0.06, 1.12, 0.88)(P, N)
    c = mix(c, np.array(SHORTS) * 0.72, (np.abs(P[:, 1] - 0.706) < 0.0024) * 0.7)
    return mix(c, np.array(SHORTS) * 1.3, ((np.abs(P[:, 0]) > HIP + 0.062) & (P[:, 1] < 0.97)) * step(0.013, 0.009, np.abs(P[:, 2])) * 0.75)


# Level 1: a loose linen shirt laced at the neck, linen trousers with a drawstring, and cloth shoes with rope soles
tunic_folds = lambda P: body_folds(P, 1.15)
tunic_base = blend(0.05, grow(trunk, 0.0125), skirt(1.000, 0.146, 0.118, 0.830, 0.205, 0.142))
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


loose_f = tube([(0.108, 1.388, -0.014, 0.0430), (0.144, 1.365, -0.012, 0.0470), (0.163, 1.315, -0.012, 0.0470), (0.169, 1.240, -0.012, 0.0460), (0.168, 1.112, -0.012, 0.0440), (0.167, 1.020, -0.009, 0.0425), (0.166, 0.945, -0.006, 0.0390)])
def loose_sleeve(P):
    return np.maximum(loose_f(P) + sleeve_folds(P, 1.25, 0.985), 0.952 - P[:, 1])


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


loose_leg_f = tube([(HIP - 0.005, 0.912, -0.012, 0.0880), (HIP - 0.001, 0.820, -0.008, 0.0835), (HIP + 0.004, 0.700, 0.000, 0.0765), (HIP + 0.006, 0.500, 0.005, 0.0670), (XB + 0.001, 0.360, -0.010, 0.0650), (XB + 0.001, 0.250, -0.012, 0.0625), (XB + 0.001, 0.165, -0.012, 0.0560)])
def loose_leg(P):
    return np.maximum(loose_leg_f(P) + leg_folds(P, 1.25, 0.200), 0.130 - P[:, 1])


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
    "her": [BY_NAME[n] for n in ("skin", "eyes", "lids", "hair", "wisps", "brows", "tail", "tie", "hands")],
    "straps": [(thin_straps, (-0.20, 1.05, -0.15), (0.20, 1.48, 0.17), 0.0040, 700, plain(STRAP, 90, 0.18), 0.65, 0, one("chest"), "straps")],
    "arms": [(mirror(bare_arm), (-0.24, 0.86, -0.08), (0.24, 1.43, 0.06), 0.0036, 1600, limb_paint, 0.62, 0, arm_w, "sleeves")],
    "legs": [(mirror(bare_leg), (-0.19, 0.08, -0.10), (0.19, 1.0, 0.10), 0.0040, 2200, limb_paint, 0.62, 0, leg_w, "legs")],
    "feet": [(mirror(bare_foot), (-0.16, -0.01, -0.09), (0.16, 0.15, 0.14), 0.0021, 2600, limb_paint, 0.62, 0, boot_w, "feet")],
    "undershirt": [(tee, (-0.19, 0.88, -0.14), (0.19, 1.46, 0.14), 0.0038, 3200, tee_paint, 0.9, 0, hem_w, "tee"),
                   (tee_sleeves, (-0.25, 1.24, -0.08), (0.25, 1.44, 0.06), 0.0036, 900, tee_paint, 0.9, 0, arm_w, "sleeves")],
    "shorts": [(shorts, (-0.21, 0.67, -0.14), (0.21, 1.05, 0.13), 0.0040, 2200, shorts_paint, 0.9, 0, leg_w, "shorts")],
    "linen_shirt": [(tunic, (-0.23, 0.80, -0.17), (0.23, 1.46, 0.17), 0.0038, 5000, tunic_paint, 0.9, 0, hem_w, "tunic"),
                    (loose_sleeves, (-0.26, 0.91, -0.09), (0.26, 1.45, 0.07), 0.0036, 3600, loose_sleeve_paint, 0.9, 0, arm_w, "sleeves"),
                    (trim_low, (-0.23, 0.86, -0.17), (0.23, 0.90, 0.17), 0.0036, 1100, cloth(INDIGO, 41, 0.04, 1.12, 0.86), 0.9, 0, hem_w, "trim"),
                    (trim_neck, (-0.10, 1.25, -0.12), (0.10, 1.45, 0.14), 0.0030, 900, cloth(INDIGO, 42, 0.04, 1.12, 0.86), 0.9, 0, torso_w, "neck"),
                    (lacing, (-0.05, 1.28, 0.04), (0.05, 1.41, 0.16), 0.0024, 500, plain(ROPE, 36), 0.9, 0, one("chest"), "lacing"),
                    (union(sash_f, knot), (-0.18, 0.95, -0.16), (0.18, 1.09, 0.17), 0.0036, 900, plain(ROPE, 37, 0.2, 0.012), 0.9, 0, torso_w, "sash")],
    "linen_trousers": [(linen_legs, (-0.23, 0.10, -0.15), (0.23, 1.06, 0.13), 0.0042, 4600, linen_legs_paint, 0.9, 0, leg_w, "trousers")],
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
OUTFITS["leather_jacket"] = [dyed("coat", "coat", (0.66, 0.30, 0.16), JACKET, 0.50), dyed("sleeves", "sleeves", (0.66, 0.30, 0.16), JACKET, 0.50)] + [BY_NAME[n] for n in ("shirt", "lining", "belt", "buckle", "pouch", "scarf")]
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
    still = union(*[p[0] for p in everything if p[9] not in ("lids", "eyes", "brows", "wisps") + swings])
    arms = union(*[p[0] for p in everything if p[9] in swings]) if any(p[9] in swings for p in everything) else still
    made = []
    for f, lo, hi, vx, tris, paint, rough, metal, bones, name in pieces:
        tex = None if name_ in ("her", "arms", "legs", "feet") or metal else "weave" if rough >= 0.85 else "leather" if 0.45 < rough < 0.75 else None
        part = Part(f, lo, hi, vx, tris, paint, rough, metal, name, None, 0.022 if name in ("skin", "hands") else 0.035, dark=0.50, keep=face_keep if name == "skin" and f is skin_f else None, tex=tex)
        if name not in ("lids", "eyes", "brows", "wisps"):
            part.world = arms if name in ("hands", "sleeves") else still
        ob = part.build(material(rough, metal, tex))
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
    # "-- <file> <mesh> ..." makes only those meshes, somewhere else, to look at while working on them.
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not only:
        sys.exit("Name a .glb file to write after --; the camper in the game comes from make_woman.py")
    for name, pieces in OUTFITS.items():
        if len(only) > 1 and name not in only[1:]:
            continue
        dress(pieces, name, rig, skin if name != "her" else ())
    export(only[0], export_skins=True)
