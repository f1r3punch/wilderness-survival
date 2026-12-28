"""Her jeans and sneakers made straight. The model they came from stood with one foot turned out and bowed legs.
Each trouser leg is drawn onto a straight line with an even taper; the better shoe is turned to point ahead,
set under her ankle and mirrored for the other foot."""
import numpy as np
from fabric import Shape, V, step

ANKLE = V(0.0965, 0.0, -0.012)  # the middle of her left ankle


def _kept(s, was):
    """The picture's own soft shading, turned with the surface."""
    n = s.more["n"] + (s.normals() - was); s.more["n"] = (n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]).astype(np.float32); return s


def legs(s):
    was = s.normals(); P = s.P.copy(); y = P[:, 1]; at = np.arange(0.18, 0.90, 0.01); new = P.copy()
    for sd in (-1, 1):
        leg = P[:, 0] * sd > 0; got = []
        for h in at:
            q = P[leg & (np.abs(y - h) < 0.014)]
            if len(q) < 8: got.append([np.nan] * 4); continue
            a, b = np.percentile(q[:, 0] * sd, [1, 99]); c, d = np.percentile(q[:, 2], [1, 99]); got.append([(a + b) / 2, (b - a) / 2, (c + d) / 2, (d - c) / 2])
        got = np.array(got); ok = ~np.isnan(got[:, 0]); got = np.array([np.interp(at, at[ok], got[ok, k]) for k in range(4)])
        got = np.array([np.convolve(np.pad(g, 1, "edge"), [0.25, 0.5, 0.25], "valid") for g in got])
        want = [np.interp(at, [0.18, 0.75], [0.0960, 0.0930]), np.interp(at, [0.20, 0.32, 0.45, 0.60, 0.75], [0.0480, 0.0530, 0.0560, 0.0640, 0.0800]),
                np.interp(at, [0.20, 0.45, 0.75], [-0.0140, -0.0060, 0.0100]), np.interp(at, [0.20, 0.32, 0.45, 0.60, 0.75], [0.0510, 0.0560, 0.0600, 0.0680, 0.0850])]
        m, w, mz, wz = (np.interp(y, at, g) for g in got); M, W, Mz, Wz = (np.interp(y, at, g) for g in want); k = step(0.78, 0.66, y) * leg
        new[:, 0] += k * (sd * (M + (P[:, 0] * sd - m) * W / w) - P[:, 0]); new[:, 2] += k * (Mz + (P[:, 2] - mz) * Wz / wz - P[:, 2])
    s.P = new.astype(np.float32); s = _kept(s, was); return s.cut(s.P[:, 1] - 0.240)  # and an even hem


def shoes(s, bones, turn=-0.20, size=0.93):
    c = np.array([s.P[list(f), 0].mean() for f in s.faces]); a = s.only(c > 0); P = a.P - ANKLE * V(1, 0, 1); k, i = np.cos(turn), np.sin(turn)
    R = np.array([[k, 0, i], [0, 1, 0], [-i, 0, k]], np.float32); P = P @ R.T * size; a.more["n"] = a.more["n"] @ R.T; heel = (P[:, 2] < -0.045) & (P[:, 1] > 0.03); P[:, 0] -= (P[heel, 0].min() + P[heel, 0].max()) / 2 - 0.001; a.P = (P + ANKLE * V(1, 0, 1)).astype(np.float32)
    names = list(bones); swap = [names.index(b[:-1] + {"l": "r", "r": "l"}[b[-1]] if b[-2:] in ("_l", "_r") else b) for b in names]; n = len(a.P); st = a.starts()
    uv = np.concatenate([a.uv] + [a.uv[st[f]:st[f + 1]][::-1] for f in range(len(a.faces))]); more = {}
    for q, v in a.more.items():
        v = np.asarray(v); more[q] = np.concatenate([v, v[:, swap] if q == "bones" else v * V(-1, 1, 1) if q == "n" else v])
    return Shape(np.concatenate([a.P, a.P * V(-1, 1, 1)]), a.faces + [tuple(j + n for j in f[::-1]) for f in a.faces], uv, more)
