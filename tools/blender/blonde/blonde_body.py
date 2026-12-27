"""The blonde camper's own body, made to fit inside her outfit (measured from her.blend), for the clothes to be cut from.
Borrows the old camper's sculpting (woman_body.py, make_woman.py) and gives it her measurements.
Import this before make_woman."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
for p in (HERE, os.path.join(HERE, "..")):
    sys.path.insert(0, p)
import woman_body as wb
from woman_body import *

ARM = wb.ARM = 0.164; BACK = -0.036; SKIN = V(0.950, 0.735, 0.610)
# height, half width, half depth, how far forward
wb.SLICES = np.array([(0.79, 0.050, 0.045, 0.000), (0.83, 0.110, 0.080, 0.006), (0.87, 0.160, 0.092, 0.006), (0.91, 0.166, 0.097, 0.004), (0.95, 0.152, 0.099, 0.003), (1.00, 0.122, 0.095, 0.000), (1.05, 0.103, 0.087, -0.003), (1.10, 0.0975, 0.085, -0.006),
                      (1.15, 0.0990, 0.090, -0.006), (1.20, 0.107, 0.096, -0.005), (1.25, 0.120, 0.094, -0.011), (1.30, 0.132, 0.085, -0.020), (1.345, 0.138, 0.064, -0.030), (1.372, 0.108, 0.046, -0.035), (1.392, 0.052, 0.032, -0.034), (1.42, 0.016, 0.016, -0.034)])


def one_leg(P):
    return tube([(0.084, 0.900, 0.004, 0.082), (0.0880, 0.800, 0.008, 0.0775), (0.0870, 0.720, 0.008, 0.0690), (0.0820, 0.630, 0.007, 0.0525), (0.0785, 0.540, 0.008, 0.0450), (0.0795, 0.470, -0.002, 0.0455), (0.0820, 0.390, -0.012, 0.0490), (0.0860, 0.300, -0.013, 0.0420), (0.0945, 0.200, -0.012, 0.0300), (0.0985, 0.110, -0.012, 0.0285)], 5)(P)


def arm_rest(P):
    S = wb.SHOULDER; z = BACK
    return tube([(ARM - 0.018, S - 0.024, z, 0.0330), (ARM - 0.002, S - 0.070, z, 0.0365), (ARM, S - 0.140, z + 0.001, 0.0355), (ARM, S - 0.230, z, 0.0310), (ARM, S - 0.265, z, 0.0310), (ARM, S - 0.320, z + 0.003, 0.0325), (ARM, S - 0.400, z + 0.006, 0.0265), (ARM, S - 0.470, z + 0.008, 0.0205), (ARM, S - 0.520, z + 0.008, 0.0195)], 5)(P)


def trunk_and_legs(P):
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]]); d = smin(wb.trunk(P), wb.legs(P), 0.040)
    d = smin(d, ball((0.074, 0.895, -0.034), (0.074, 0.066, 0.058))(q), 0.040)
    return smin(d, ball((0.052, 1.235, 0.042), (0.050, 0.052, 0.050))(q), 0.034)


def held_out(P):
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]]); d = smin(trunk_and_legs(P), arm_rest(swing(q, -wb.OUT)), 0.042)
    return smin(d, limb((0, 1.350, -0.036), (0, 1.480, -0.031), 0.0385, 0.0385)(P), 0.022)


def weights(P, arm=None, thumb=0):
    """The same as rig.py gave the rest of her."""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]; out = {}; arm = np.zeros(len(P), np.float32) if arm is None else arm; mid = 1 - arm; S = wb.SHOULDER
    head = step(1.375, 1.455, y); a = step(0.96, 1.08, y); b = step(1.09, 1.22, y); up = step(0.83, 0.975, y + np.abs(z) * 0.25)
    out["head"] = mid * head; out["chest"] = mid * (1 - head) * b; out["spine"] = mid * (1 - head) * a * (1 - b); out["hips"] = mid * (1 - head) * (1 - a) * up
    right = step(0.022, -0.022, x); shin = step(0.565, 0.435, y); foot_ = step(0.175, 0.105, y)
    for k, s in (("r", -1), ("l", 1)):
        side = right if k == "r" else 1 - right; leg = mid * (1 - a) * (1 - up) * side
        out["leg_" + k] = leg * (1 - shin); out["knee_" + k] = leg * shin * (1 - foot_); out["foot_" + k] = leg * shin * foot_
        mine = arm * (x * s > 0); e = step(S - 0.215, S - 0.305, y); W = S - 0.487; w = step(W + 0.020, W - 0.018, y)
        out["arm_" + k] = mine * (1 - e); out["elbow_" + k] = mine * e * (1 - w); out["hand_" + k] = mine * e * w
    return {b_: q.astype(np.float32) for b_, q in out.items()}


for f in (one_leg, arm_rest, trunk_and_legs, held_out, weights):
    setattr(wb, f.__name__, f)
wb.whole = held_out
# her feet stand where her shoes do: a little further out and back than the old camper's
FOOT = V(0.0045, 0.0, -0.002)
_foot = wb.foot
_arch = limb((0.095, 0.026, -0.020), (0.100, 0.021, 0.075), 0.0225, 0.0185)  # her feet are not so hollow underneath
wb.foot = lambda P: np.maximum(smin(_foot(P - FOOT), _arch(P - FOOT), 0.012), 0.0015 - P[:, 1])
