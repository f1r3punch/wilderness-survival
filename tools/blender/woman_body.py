"""Her body, hands and feet, sculpted from scratch. She is shaped with her arms held out, then the arms are laid
straight down to where the game's bones are. Directions: x to the side, y up, z forward."""
from woman_head import *

ARM = 0.146; HIP = 0.088; SHOULDER = 1.350; WRIST = SHOULDER - 0.470; OUT = 0.50
JOINTS = {"hips": (None, (0, 0.93, 0)), "spine": ("hips", (0, 1.03, 0)), "chest": ("spine", (0, 1.16, -0.005)),
          "head": ("chest", (0, 1.440, -0.008)), "lids": ("head", (0, CHIN + float(EYE[1]), float(EYE[2]))), "tail1": ("head", (0, 1.545, -0.075)), "tail2": ("tail1", (0, 1.440, -0.085))}
for k, s in (("r", -1), ("l", 1)):
    JOINTS["arm_" + k] = ("chest", (s * ARM, SHOULDER, -0.012)); JOINTS["elbow_" + k] = ("arm_" + k, (s * ARM, SHOULDER - 0.260, -0.012))
    JOINTS["hand_" + k] = ("elbow_" + k, (s * ARM, SHOULDER - 0.487, -0.004)); JOINTS["knuckle_" + k] = ("hand_" + k, (s * ARM, SHOULDER - 0.572, -0.002))
    JOINTS["finger_" + k] = ("knuckle_" + k, (s * ARM, SHOULDER - 0.609, -0.002)); JOINTS["leg_" + k] = ("hips", (s * HIP, 0.93, 0))
    JOINTS["knee_" + k] = ("leg_" + k, (s * (HIP + 0.004), 0.50, 0.006)); JOINTS["foot_" + k] = ("knee_" + k, (s * (HIP + 0.006), 0.085, -0.012))
BONES = list(JOINTS)
from sculpt import tube, box

# ---- the trunk, as slices: height, half width, half depth, how far forward
SLICES = np.array([(0.79, 0.040, 0.040, -0.010), (0.83, 0.092, 0.074, -0.012), (0.87, 0.134, 0.095, -0.013), (0.91, 0.146, 0.101, -0.013), (0.95, 0.140, 0.097, -0.010), (1.00, 0.124, 0.087, -0.005), (1.05, 0.107, 0.077, 0.000), (1.10, 0.0975, 0.0715, 0.002),
                   (1.15, 0.0995, 0.0735, 0.002), (1.20, 0.109, 0.080, -0.001), (1.25, 0.120, 0.085, -0.006), (1.30, 0.126, 0.082, -0.012), (1.345, 0.128, 0.066, -0.017), (1.375, 0.104, 0.052, -0.019), (1.40, 0.056, 0.038, -0.020), (1.43, 0.018, 0.018, -0.020)])


def smooth_line(t, x, y):
    """A smooth curve through a few heights."""
    d = np.gradient(y, x); i = np.clip(np.searchsorted(x, t) - 1, 0, len(x) - 2); h = x[i + 1] - x[i]; f = np.clip((t - x[i]) / h, 0, 1)
    return (2 * f ** 3 - 3 * f ** 2 + 1) * y[i] + (f ** 3 - 2 * f ** 2 + f) * h * d[i] + (-2 * f ** 3 + 3 * f ** 2) * y[i + 1] + (f ** 3 - f ** 2) * h * d[i + 1]


def trunk(P):
    y = P[:, 1]; a, b, c = (smooth_line(y, SLICES[:, 0], SLICES[:, i]) for i in (1, 2, 3)); q = np.column_stack([P[:, 0] / a, (P[:, 2] - c) / b]); k = (np.abs(q) ** 2.25).sum(1) ** (1 / 2.25)
    r = np.hypot(P[:, 0], P[:, 2] - c); d = np.where(r < 1e-4, -b, r * (1 - 1 / np.maximum(k, 1e-3))); return np.maximum(d * 0.9, np.maximum(SLICES[0, 0] + 0.02 - y, y - 1.43))


def one_leg(P):
    leg = tube([(0.080, 0.910, -0.004, 0.072), (0.0855, 0.800, 0.002, 0.0715), (0.0890, 0.700, 0.006, 0.0610), (0.0910, 0.600, 0.009, 0.0490), (0.0920, 0.520, 0.011, 0.0415), (0.0925, 0.460, 0.002, 0.0405), (0.0935, 0.380, -0.009, 0.0455), (0.0935, 0.290, -0.010, 0.0385), (0.0940, 0.180, -0.010, 0.0285), (0.0940, 0.090, -0.011, 0.0275)], 5)
    return leg(P)


def legs(P):
    m = P * V(-1, 1, 1); return smin(one_leg(P), one_leg(m), 0.012)


def trunk_and_legs(P):
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]]); d = smin(trunk(P), legs(P), 0.040)
    d = smin(d, ball((0.066, 0.885, -0.050), (0.068, 0.070, 0.062))(q), 0.040)
    return smin(d, ball((0.052, 1.262, 0.040), (0.050, 0.050, 0.046))(q), 0.034)


def arm_rest(P):
    """One arm (x above 0) hanging down, without the hand."""
    return tube([(ARM - 0.014, SHOULDER - 0.010, -0.013, 0.0365), (ARM - 0.001, SHOULDER - 0.065, -0.012, 0.0385), (ARM, SHOULDER - 0.140, -0.011, 0.0355), (ARM, SHOULDER - 0.230, -0.012, 0.0310), (ARM, SHOULDER - 0.265, -0.012, 0.0310), (ARM, SHOULDER - 0.320, -0.009, 0.0325), (ARM, SHOULDER - 0.400, -0.006, 0.0265), (ARM, SHOULDER - 0.470, -0.004, 0.0205), (ARM, SHOULDER - 0.520, -0.004, 0.0195)], 5)(P)


def swing(P, a):
    """Turns points round the shoulder: her arm goes out by the angle a."""
    x, y = P[:, 0] - ARM, P[:, 1] - SHOULDER; c, s = np.cos(a), np.sin(a); return np.column_stack([ARM + x * c - y * s, SHOULDER + x * s + y * c, P[:, 2]]).astype(np.float32)


def held_out(P):
    """Her body with the arms held out, no head, hands or feet."""
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]]); d = smin(trunk_and_legs(P), arm_rest(swing(q, -OUT)), 0.042); return smin(d, limb((0, 1.350, -0.022), (0, 1.480, -0.020), 0.0345, 0.0345)(P), 0.030)


FINGERS = [(0.0275, -0.571, -0.650), (0.0095, -0.575, -0.663), (-0.0088, -0.571, -0.655), (-0.0265, -0.562, -0.635)]


def thumb(P):
    q = P - V(ARM, SHOULDER, -0.004); return tube([(-0.004, -0.515, 0.016, 0.0125), (-0.009, -0.543, 0.036, 0.0118), (-0.0135, -0.570, 0.0465, 0.0092), (-0.0165, -0.590, 0.0490, 0.0086), (-0.0185, -0.603, 0.0490, 0.0066)], 5)(q)


def hand(P):
    """One hand (x above 0), palm toward her side, thumb forward."""
    q = P - V(ARM, SHOULDER, -0.004); palm = limb((0, -0.500, 0), (0, -0.516, 0), 0.0170, 0.0160)
    for z, y, tip in FINGERS:
        palm = blend(0.012, palm, limb((0.0, -0.512, z * 0.45), (0.001, y + 0.006, z), 0.0130, 0.0092))
    d = np.minimum(palm(q), arm_rest(P)); d = smin(d, ball((-0.0075, -0.535, 0.017), (0.0120, 0.025, 0.0145))(q), 0.010); d = smin(d, ball((-0.0060, -0.535, -0.015), (0.0105, 0.027, 0.0115))(q), 0.010)
    f = np.minimum.reduce([tube([(0.001, y + 0.010, z, 0.0092), (0.0005, y - 0.008, z * 1.02, 0.0083), (-0.002, y * 0.5 + tip * 0.5 + 0.002, z * 1.06, 0.0080), (-0.006, tip + 0.018, z * 1.08, 0.0071), (-0.0095, tip + 0.005, z * 1.08, 0.0058)], 4)(q) for z, y, tip in FINGERS])
    return smin(smin(d, f, 0.005), thumb(P), 0.009)


def foot(P):
    """One foot (x above 0) with toes."""
    d = blend(0.018, ball((0.094, 0.030, -0.030), (0.0270, 0.0300, 0.0300)), limb((0.094, 0.095, -0.011), (0.094, 0.060, -0.010), 0.0275, 0.0290), limb((0.094, 0.060, 0.000), (0.099, 0.027, 0.080), 0.0290, 0.0180), limb((0.086, 0.021, 0.090), (0.112, 0.018, 0.070), 0.0170, 0.0150))(P)
    for i, (x, z, r) in enumerate(((0.0790, 0.137, 0.0118), (0.0975, 0.138, 0.0086), (0.1110, 0.130, 0.0080), (0.1225, 0.120, 0.0074), (0.1325, 0.107, 0.0068))):
        d = smin(d, limb((x * 0.75 + 0.024, 0.016, 0.088), (x, r + 0.001, z), 0.0110, r)(P), 0.006)
    return np.maximum(d, 0.0015 - P[:, 1])


_head = sculpt_head(False)


def whole(P):
    """Neck, chest and head as one smooth shape, for her head to grow out of her shoulders."""
    return smin(_head(P - V(0, CHIN, 0)), held_out(P), 0.016)


# ---- which bone moves which corner
def weights(P, arm=None, thumb=0):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]; out = {}; arm = np.zeros(len(P), np.float32) if arm is None else arm; mid = 1 - arm
    head = step(1.375, 1.455, y); a = step(0.96, 1.08, y); b = step(1.09, 1.22, y); up = step(0.83, 0.975, y + np.abs(z) * 0.25)
    out["head"] = mid * head; out["chest"] = mid * (1 - head) * b; out["spine"] = mid * (1 - head) * a * (1 - b); out["hips"] = mid * (1 - head) * (1 - a) * up
    right = step(0.022, -0.022, x); shin = step(0.555, 0.445, y); foot_ = step(0.130, 0.070, y)
    for k, s in (("r", -1), ("l", 1)):
        side = right if k == "r" else 1 - right; leg = mid * (1 - a) * (1 - up) * side
        out["leg_" + k] = leg * (1 - shin); out["knee_" + k] = leg * shin * (1 - foot_); out["foot_" + k] = leg * shin * foot_
        mine = arm * (x * s > 0); e = step(SHOULDER - 0.215, SHOULDER - 0.305, y); W = SHOULDER - 0.487
        w = step(W + 0.020, W - 0.018, y); u = step(W - 0.074, W - 0.096, y) * (1 - thumb) + 0.42 * thumb * step(W - 0.040, W - 0.070, y); v = step(W - 0.113, W - 0.131, y) * (1 - thumb)
        out["arm_" + k] = mine * (1 - e); out["elbow_" + k] = mine * e * (1 - w); out["hand_" + k] = mine * e * w * (1 - u)
        out["knuckle_" + k] = mine * e * w * u * (1 - v); out["finger_" + k] = mine * e * w * u * v
    return {b: q.astype(np.float32) for b, q in out.items()}


def make_body(size=0.0118):
    """Her body in neat squares, with the arms laid down onto their bones, and two ways to lay it out on a picture."""
    s, N = meshed(held_out, (-0.52, 0.055, -0.16), (0.52, 1.52, 0.16), size); P = s.P
    for _ in range(3):
        k = (P[:, 1] < 1.430) & (P[:, 1] > 1.36); P[k] -= gradient(whole, P[k]) * np.clip(whole(P[k]), -0.004, 0.004)[:, None]
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]]); r = swing(q, -OUT); arm = step(-0.020, 0.020, trunk_and_legs(q) - arm_rest(r)); along = SHOULDER - r[:, 1]; arm = s.smoothed(np.maximum(arm * step(-0.050, 0.030, along), step(0.10, 0.12, along) * (arm > 0.4)), 3); arm = np.where(along > 0.13, np.round(arm), arm); arm[P[:, 1] < 1.0] = np.round(arm[P[:, 1] < 1.0])
    down = q * (1 - arm)[:, None] + r * arm[:, None]; pit = np.clip(1 - np.abs(s.smoothed(arm, 2) - 0.5) * 2, 0, 1); down[:, 0] *= np.sign(P[:, 0] + 1e-9)
    s.P = down.astype(np.float32); s.P += (s.smoothed(s.P, 5) - s.P) * pit[:, None] * 0.8; s.more = {"arm": arm.astype(np.float32), "ao": np.maximum(occlusion(whole, P, N), 0.80 * step(1.30, 1.38, P[:, 1])).astype(np.float32)}
    W = weights(s.P, arm); s.more["bones"] = np.column_stack([W.get(b, np.zeros(len(P))) for b in BONES]).astype(np.float32)
    L = s.loops(); size = np.array([len(f) for f in s.faces]); face = np.repeat(np.arange(len(size)), size); mean = lambda v: (np.bincount(face, v) / size)[face]; A = mean(arm[L]) > 0.5; X = mean(s.P[L, 0]); y = s.P[L, 1]; right = X > 0
    turn = lambda x0, z0: wound(s.P - V(x0, 0, 0), s.faces, (0, z0), None) / (2 * np.pi)
    # one way for shirts: her trunk, with the arms beside it; one for trousers: a leg on each half
    a = np.where(right, turn(ARM, -0.010), turn(-ARM, -0.010)); s.tops = np.where(A[:, None], np.column_stack([0.865 + a * 0.235, 0.02 + 0.49 * right + (y - WRIST + 0.06) / 0.58 * 0.46]), np.column_stack([0.365 + turn(0, -0.010) * 0.66, 0.01 + (y - 0.78) / 0.72 * 0.98]))
    a = np.where(right, turn(0.080, -0.004), turn(-0.080, -0.004)); s.bottoms = np.column_stack([0.25 + 0.5 * right + a * 0.44, 0.01 + (y - 0.05) / 1.05 * 0.98]); s.tops, s.bottoms = (np.clip(u, 0.001, 0.999).astype(np.float32) for u in (s.tops, s.bottoms)); s.uv = s.tops
    return s, N


def two(s, N):
    """The shape and its mirror image."""
    m = Shape(s.P * V(-1, 1, 1), [f[::-1] for f in s.faces], None, dict(s.more)); st = s.starts(); m.uv = np.concatenate([s.uv[st[k]:st[k + 1]][::-1] for k in range(len(s.faces))]); return joined([s, m]), np.concatenate([N, N * V(-1, 1, 1)])


def make_hands(tris=2300):
    s, N = meshed(hand, (ARM - 0.050, SHOULDER - 0.680, -0.055), (ARM + 0.035, WRIST + 0.012, 0.070), 0.0012, tris); q = s.P - V(ARM, SHOULDER, -0.004)
    s.more = {"ao": occlusion(hand, s.P, N, (0.003, 0.008)).astype(np.float32), "thumb": (thumb(s.P) < 0.0015).astype(np.float32) * step(-0.530, -0.545, q[:, 1]) * (q[:, 2] > 0.030)}
    n = s.normals()[s.loops()]; L = s.loops(); back = np.repeat(np.array([n_.mean() for n_ in np.split(n[:, 0], s.starts()[1:-1])]) > 0, [len(f) for f in s.faces])
    s.uv = np.column_stack([0.25 + 0.5 * back + q[L, 2] / 0.13 * 0.46, 0.02 + (q[L, 1] + 0.685) / 0.24 * 0.96]).clip(0.001, 0.999).astype(np.float32); return two(s, N)


def make_feet(tris=2000):
    s, N = meshed(foot, (0.055, 0.0, -0.065), (0.150, 0.118, 0.158), 0.0014, tris); s.more = {"ao": np.maximum(occlusion(foot, s.P, N, (0.003, 0.008)), step(0.045, 0.065, s.P[:, 1])).astype(np.float32)}; L = s.loops(); n = s.normals()[L]
    under = np.repeat(np.array([m.mean() for m in np.split(n[:, 1], s.starts()[1:-1])]) < -0.3, [len(f) for f in s.faces]); a = wound(s.P - V(0.096, 0, 0), s.faces, (0, 0.03), None) / (2 * np.pi)
    s.uv = np.where(under[:, None], np.column_stack([0.02 + (s.P[L, 0] - 0.055) / 0.095 * 0.30, 0.70 + (s.P[L, 2] + 0.065) / 0.223 * 0.28]), np.column_stack([0.5 + a * 0.9, 0.02 + s.P[L, 1] / 0.118 * 0.64])).clip(0.001, 0.999).astype(np.float32); return two(s, N)
