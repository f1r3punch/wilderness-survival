"""Her head, sculpted from scratch: skull, cheeks, jaw, nose, lips, ears and eyelids are all shapes made here.
Sizes come from the sample picture. Heights here are measured from under her chin (CHIN in the game's metres)."""
from sculpt import ball, limb, path, curve, blend, carve, union, mirror, smin, turned, ry, rx, rz
from fabric import *

CHIN = 1.437
EYE = V(0.0390, 0.1165, 0.0500); BALL = 0.0310; MOUTH = 0.0450; WIDE = 0.0285
SKIN = V(0.895, 0.635, 0.515); HAIR = V(0.335, 0.170, 0.140)


def lid_lines(u):
    """The edges of her upper and lower lid, as angles up, for an angle across the eye (outward is more)."""
    s = np.clip(u / 0.80, -1, 1); tilt = 0.02 + 0.075 * s
    up = tilt + 0.345 * np.clip(1 - np.abs(s - 0.06) ** 2.3, 0, 1); low = tilt - 0.335 * np.clip(1 - np.abs(s - 0.05) ** 2.6, 0, 1); return up, low


def eye_angles(P):
    q = np.column_stack([np.abs(P[:, 0]), P[:, 1:]]) - EYE; r = np.linalg.norm(q, axis=1); return np.arctan2(q[:, 0], q[:, 2]), np.arcsin(np.clip(q[:, 1] / np.maximum(r, 1e-6), -1, 1)), r, q[:, 2]


def lids(face):
    def f(P):
        u, v, r, z = eye_angles(P); up, low = lid_lines(u); near = step(0.034, 0.030, r) * (z > 0)
        crease = np.exp(-((v - up - 0.20 - 0.05 * np.cos(u)) / 0.055) ** 2) * step(1.0, 0.6, np.abs(u)) * step(0.040, 0.032, r) * 0.0006
        d = smin(face(P), r - BALL - 0.0021, 0.0065) + crease * (z > 0)
        hole = np.maximum(np.maximum(v - up, low - v), np.abs(u) - 0.80) * r; hole = np.where(z > 0, hole, 1.0) + step(0.018, 0.009, np.abs(P[:, 0])) * 0.03
        return np.maximum(-smin(-d, hole, 0.0016), -(r - BALL + 0.0012))
    return f


def lips():
    xs = np.linspace(-1, 1, 15); up = []; low = []; ru = []; rl = []
    for t in xs:
        x = t * WIDE; a = abs(t); z = 0.0890 - 0.0150 * a ** 2.2; y = MOUTH + 0.0056 * a ** 2.4
        bow = 0.0010 * np.exp(-((a - 0.28) / 0.16) ** 2) - 0.0008 * np.exp(-(a / 0.12) ** 2)
        up.append((x, y + 0.0036 * (1 - a ** 2) + bow, z)); ru.append(0.0042 * (1 - a ** 2.6) + 0.0010); low.append((x, y - 0.0050 * (1 - a ** 2.2), z + 0.0002)); rl.append(0.0052 * (1 - a ** 2.4) + 0.0008)
    return union(path(up, ru), path(low, rl))


def ear():
    m = ry(0.42) @ rz(-0.10); c = (0.0815, 0.1080, -0.0060)
    lobe = blend(0.004, turned(ball(c, (0.0065, 0.0265, 0.0165)), m, c), ball((0.0790, 0.0850, -0.0020), (0.0060, 0.0085, 0.0085)))
    rim = [(0.0830, 0.0900, -0.0160), (0.0880, 0.1080, -0.0225), (0.0890, 0.1240, -0.0190), (0.0860, 0.1335, -0.0080), (0.0820, 0.1290, 0.0035), (0.0800, 0.1150, 0.0060)]
    out = blend(0.0075, carve(lobe, ball((0.0905, 0.1080, -0.0050), (0.0085, 0.0165, 0.0095)), 0.004), path(curve(rim, 4), 0.0034), path(curve([(0.0850, 0.0960, -0.0120), (0.0870, 0.1090, -0.0140), (0.0855, 0.1200, -0.0090)], 4), 0.0024), ball((0.0800, 0.1020, 0.0070), (0.0035, 0.0055, 0.0040)))
    return out


def sculpt_head(neck=True):
    skull = blend(0.030, ball((0, 0.1500, -0.0060), (0.0775, 0.0900, 0.0920)), ball((0, 0.0890, 0.0240), (0.0610, 0.0780, 0.0620)), ball((0, 0.1480, 0.0350), (0.0600, 0.0520, 0.0480)))
    temple = mirror(ball((0.0510, 0.1230, 0.0330), (0.0240, 0.0300, 0.0260))); jaw = mirror(limb((0.0370, 0.0680, 0.0080), (0.0100, 0.0190, 0.0600), 0.0185, 0.0145)); cheeks = mirror(ball((0.0370, 0.0800, 0.0470), (0.0320, 0.0330, 0.0310)))
    face = blend(0.028, skull, temple, jaw, cheeks, ball((0, 0.0490, 0.0640), (0.0310, 0.0260, 0.0230)))
    face = blend(0.014, face, ball((0, 0.0150, 0.0680), (0.0170, 0.0135, 0.0150)))
    face = carve(face, mirror(ball((0.0390, 0.1210, 0.1040), (0.0230, 0.0180, 0.0190))), 0.016)
    face = blend(0.012, face, mirror(limb((0.0160, 0.1470, 0.0800), (0.0560, 0.1480, 0.0590), 0.0070, 0.0060)))
    nose = blend(0.008, limb((0, 0.1500, 0.0765), (0, 0.1080, 0.0750), 0.0090, 0.0075), limb((0, 0.1080, 0.0750), (0, 0.0810, 0.0905), 0.0075, 0.0078), ball((0, 0.0790, 0.0955), (0.0097, 0.0090, 0.0104)), mirror(ball((0.0088, 0.0755, 0.0890), (0.0064, 0.0062, 0.0088))))
    face = blend(0.0150, face, nose)
    face = blend(0.0042, face, lips())
    face = blend(0.020, face, mirror(ball((0.0265, 0.0510, 0.0430), (0.0240, 0.0280, 0.0280))))
    face = blend(0.020, face, limb((0, -0.0800 if neck else 0.03, -0.0200), (0, 0.0650, -0.0200), 0.0345, 0.0345))
    face = carve(face, mirror(ball((0.0170, 0.1165, 0.0960), (0.0125, 0.0135, 0.0195))), 0.014)
    return blend(0.006, lids(face), mirror(ear()))


def gradient(f, P, e=0.0007):
    g = np.column_stack([f(P + V(*(e * (i == k) for i in range(3)))) - f(P - V(*(e * (i == k) for i in range(3)))) for k in range(3)]); return g / np.maximum(np.linalg.norm(g, axis=1), 1e-9)[:, None]


def occlusion(f, P, N, far=(0.004, 0.010, 0.022)):
    """How open the place is: 1 in the open, less down in a crease."""
    out = np.ones(len(P), np.float32)
    for d in far:
        out = np.minimum(out, 0.35 + 0.65 * np.clip(f(P + N * d) / d, 0, 1))
    return out


def brow(P):
    """Thick, soft-edged and low over the eyes: 1 on the brow."""
    x = np.abs(P[:, 0]); s = np.clip((x - 0.0125) / 0.0560, 0, 1); left = P[:, 0] > 0
    mid = 0.1432 + 0.0082 * np.sin(np.clip(s * 1.25, 0, 1) * np.pi * 0.62) - 0.0105 * step(0.55, 1.05, s) + 0.0015 * left; half = np.interp(s, [0, 0.08, 0.45, 0.8, 1], [0.0042, 0.0062, 0.0060, 0.0036, 0.0008])
    return step(1.12, 0.78, np.abs(P[:, 1] - mid) / half) * step(0.0100, 0.0165, x) * step(0.0705, 0.0670, x) * (P[:, 2] > 0.02)


def under_brow(P):
    """How far below the brow's lower edge, so that blinking leaves the brow alone."""
    x = np.abs(P[:, 0]); s = np.clip((x - 0.0125) / 0.0560, 0, 1); return 0.1432 + 0.0082 * np.sin(np.clip(s * 1.25, 0, 1) * np.pi * 0.62) - 0.0105 * step(0.55, 1.05, s) - np.interp(s, [0, 0.08, 0.45, 0.8, 1], [0.0042, 0.0062, 0.0060, 0.0036, 0.0008]) - P[:, 1]


def face_colour(P, N, more):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; g = lambda x0, y0, a, b: np.exp(-(((x - x0) / a) ** 2 + ((y - y0) / b) ** 2)); front = step(0.005, 0.045, z)
    warm = V(0.90, 0.50, 0.42); c = mix(SKIN, V(0.95, 0.745, 0.625), g(0, 0.175, 0.045, 0.035) * front * 0.7 + g(0, 0.095, 0.007, 0.03) * front * 0.5)
    c = c * (1 + noise(P, 0.004, 3) * 0.008 + noise(P, 0.02, 5) * 0.010)[:, None]
    c = mix(c, warm, g(0.046, 0.076, 0.022, 0.017) * front * 0.60); c = mix(c, warm, g(0, 0.073, 0.014, 0.011) * (z > 0.085) * 0.42); c = mix(c, warm, g(0, 0.012, 0.018, 0.012) * front * 0.16)
    c = mix(c, V(0.88, 0.46, 0.37), step(0.0770, 0.0830, x) * step(0.060, 0.075, y) * step(0.146, 0.132, y) * step(0.018, 0.006, z) * step(-0.045, -0.034, z) * 0.55)
    # her eyes: warm shade in the sockets, dark along the lashes
    u, v, r, ez = eye_angles(P); up, low = lid_lines(u); near = step(0.044, 0.033, r) * (ez > 0); side = step(1.25, 0.75, np.abs(u))
    c = mix(c, V(0.62, 0.33, 0.26), g(0.0400, 0.1300, 0.027, 0.0105) * front * 0.55); c = mix(c, V(0.66, 0.36, 0.30), near * side * np.exp(-((v - up) / 0.26) ** 2) * (v > up - 0.02) * 0.62)
    c = mix(c, V(0.16, 0.075, 0.065), near * step((0.13 + 0.05 * step(0, 0.8, u)) * step(1.08, 0.70, np.abs(u)) + 0.02, 0.01, v - up) * (v > up - 0.04) * step(1.02, 0.84, np.abs(u)) * 0.96)
    c = mix(c, V(0.42, 0.20, 0.165), near * step(0.12, 0.01, low - v) * (v < low + 0.04) * step(1.0, 0.8, np.abs(u)) * 0.72); c = mix(c, V(0.74, 0.42, 0.35), near * side * np.exp(-((v - low + 0.16) / 0.13) ** 2) * (v < low) * 0.45)
    c = mix(c, V(0.185, 0.095, 0.080), brow(P) * 0.96)
    # lips
    t = np.clip(x / WIDE, 0, 1); line = MOUTH + 0.0056 * t ** 2.4; bow = 0.0012 * np.exp(-((t - 0.28) / 0.16) ** 2) - 0.0012 * np.exp(-(t / 0.12) ** 2)
    top = 0.0078 * (1 - t ** 1.9) + bow + 0.0006; under = 0.0104 * (1 - t ** 2.2) + 0.0005; d = np.where(y > line, (y - line) / top, (line - y) / under); lip = step(1.12, 0.84, d) * (x < WIDE + 0.001) * (z > 0.055)
    red = mix(V(0.80, 0.345, 0.285), V(0.68, 0.265, 0.22), step(line - 0.0008, line + 0.0012, y)); red = mix(red, V(0.94, 0.50, 0.43), g(0, MOUTH - 0.0062, 0.011, 0.0024) * 0.55); c = mix(c, red, lip * 0.93)
    c = mix(c, V(0.30, 0.075, 0.065), np.exp(-((y - line) / 0.0009) ** 2) * step(WIDE + 0.0025, WIDE - 0.002, x) * (z > 0.055) * 0.85); c = mix(c, V(0.33, 0.13, 0.10), g(0.0062, 0.0688, 0.0031, 0.0028) * (z > 0.080) * step(0.1, -0.5, N[:, 1]) * 0.75)
    c = mix(c, HAIR * 0.9, scalp(P) * 0.97)
    ear_ = step(0.0765, 0.0800, x) * (y > 0.068) * (y < 0.145) * (z < 0.02) * (z > -0.036); bowl = 1 - 0.55 * np.exp(-((y - 0.106) / 0.017) ** 2 - ((z + 0.004) / 0.009) ** 2)
    shade = (more["ao"] * (1 - ear_) + bowl * ear_)[:, None]; return c * (shade + (1 - shade) * V(0.42, 0.22, 0.17))


def scalp(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; a = np.arctan2(x, z + 0.005); line = np.interp(a, [0, 0.4, 0.8, 1.1, 1.35, 1.55, 1.8, 2.2, 3.15], [0.1990, 0.1990, 0.1920, 0.1700, 0.1400, 0.1400, 0.1350, 0.0650, 0.0450])
    return step(-0.004, 0.004, y - line)


def eyeball(s):
    n, m = 14, 32; P = [(0, 0, 1)]; faces = []
    for i in range(1, n + 1):
        a = i / n * 1.65; P += [(np.sin(a) * np.cos(b), np.sin(a) * np.sin(b), np.cos(a)) for b in np.arange(m) / m * 2 * np.pi]
    at = lambda i, j: 0 if i == 0 else 1 + (i - 1) * m + j % m
    for i in range(n):
        for j in range(m):
            faces.append((0, at(1, j), at(1, j + 1)) if i == 0 else (at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)))
    P = np.array(P, np.float32); a = np.arccos(np.clip(P[:, 2], -1, 1)); b = np.arctan2(P[:, 1], P[:, 0]); flat = np.column_stack([np.cos(b), np.sin(b)]) * (a / 1.70 * 0.5)[:, None] + 0.5
    P = P * (1 + 0.030 * np.exp(-(a / 0.34) ** 2))[:, None]; t = 0.05 * s; c, d = np.cos(t), np.sin(t); R = np.array([[c, 0, -d], [0, 1, 0], [d, 0, c]], np.float32); L = [i for f in faces for i in f]
    return Shape(P @ R * (BALL - 0.0004) + EYE * V(s, 1, 1) + V(0, CHIN, 0), faces, flat[L], {"flat": flat})


def eye_colour(P, N, more):
    q = (more["flat"] - 0.5) * 2 * 1.70; a = np.linalg.norm(q, axis=1); b = np.arctan2(q[:, 1], q[:, 0]); R = 0.345
    c = mix(V(0.95, 0.93, 0.915), V(0.80, 0.62, 0.57), step(0.55, 0.95, a) * 0.8); ray = 0.5 + 0.25 * np.sin(b * 29 + np.sin(b * 7) * 2) + 0.25 * np.sin(b * 53 + 1)
    iris = mix(V(0.48, 0.52, 0.48), V(0.27, 0.32, 0.305), step(0.16, 0.34, a)) * (0.84 + 0.32 * ray)[:, None]; iris = mix(iris, V(0.70, 0.77, 0.72), np.exp(-((a - 0.25) / 0.06) ** 2 - ((b + 1.4) / 0.9) ** 2) * 0.6)
    iris = mix(iris, V(0.055, 0.075, 0.080), step(0.31, R, a) * 0.92); c = mix(iris, c, step(R - 0.015, R + 0.02, a)); c = mix(c, V(0.012, 0.012, 0.016), step(0.175, 0.150, a))
    c = c * (1 - 0.62 * step(0.02, 0.42, q[:, 1]) * step(1.2, 0.6, a))[:, None]; glint = step(0.070, 0.050, np.hypot(q[:, 0] - 0.10, q[:, 1] - 0.17)) + 0.4 * step(0.040, 0.025, np.hypot(q[:, 0] + 0.13, q[:, 1] + 0.15)); return mix(c, V(1, 1, 1), glint)


def wound(P, faces, axis, u_of):
    """A place on the picture for each corner, wrapped round an axis without tearing at the back."""
    a = np.arctan2(P[:, 0] - axis[0], P[:, 2] - axis[1]); out = []
    for f in faces:
        q = np.array([a[i] for i in f]); q = np.where(q - q[0] > np.pi, q - 2 * np.pi, np.where(q - q[0] < -np.pi, q + 2 * np.pi, q)); out.append(q)
    return np.concatenate(out)


def meshed(f, lo, hi, vx, tris=0):
    """The surface of a shape inside a box, trimmed to a number of triangles (or left in neat squares)."""
    import openvdb
    from concurrent.futures import ThreadPoolExecutor
    lo, hi = np.array(lo, np.float32), np.array(hi, np.float32); n = np.ceil((hi - lo) / vx).astype(int) + 1; ax = [lo[i] + np.arange(n[i], dtype=np.float32) * vx for i in range(3)]; vol = np.empty(n, np.float32); yy, zz = np.meshgrid(ax[1], ax[2], indexing="ij")
    def fill(i):
        vol[i] = f(np.column_stack([np.full(yy.size, ax[0][i], np.float32), yy.ravel(), zz.ravel()])).reshape(yy.shape)
    with ThreadPoolExecutor(8) as pool:
        list(pool.map(fill, range(n[0])))
    g = openvdb.FloatGrid(4 * vx); g.copyFromArray(np.clip(vol, -3.9 * vx, 3.9 * vx)); pts, tri, qd = g.convertToPolygons(isovalue=0.0, adaptivity=0.0); pts = pts * vx + lo
    me = bpy.data.meshes.new("m"); me.from_pydata([tuple(map(float, p)) for p in pts], [], [tuple(map(int, q[::-1])) for q in qd] + [tuple(map(int, q[::-1])) for q in tri]); ob = bpy.data.objects.new("m", me); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    if tris:
        d = ob.modifiers.new("t", "DECIMATE"); d.ratio = min(1, tris / sum(len(p.vertices) - 2 for p in me.polygons))
        bpy.ops.object.modifier_apply(modifier="t")
    me = ob.data; P = np.array([v.co for v in me.vertices], np.float32); F = [tuple(p.vertices) for p in me.polygons]; bpy.data.objects.remove(ob)
    if not tris:  # evens out the squares
        P = Shape(P, F).smoothed(P, 4)
    for _ in range(3):  # back onto the true surface
        P = P - gradient(f, P) * np.clip(f(P), -vx, vx)[:, None]
    s = Shape(P, F); G = gradient(f, P)
    if (s.normals() * G).sum() < 0:
        F = [q[::-1] for q in F]
    return Shape(P, F), G


def make_head(f, tris=12500):
    s, N = meshed(f, (-0.100, -0.034, -0.110), (0.100, 0.250, 0.125), 0.0014, tris); s.more["ao"] = np.maximum(occlusion(f, s.P, N), 0.80 * step(0.040, 0.028, s.P[:, 1])).astype(np.float32); s.more["local"] = s.P.copy()
    s.P = s.P - N * (0.0005 * step(-0.018, -0.026, s.P[:, 1]))[:, None]; r = eye_angles(s.P)[2]; n = s.normals(); seen = np.array([max(r[list(q)]) > BALL - 0.0002 for q in s.faces])  # the walls behind her eyes are never seen
    s.more["N"] = N; s.uv = np.zeros((len(s.loops()), 2), np.float32); s = s.only(seen); N = s.more.pop("N"); s.uv = islands(s, N); return s, N, f


def islands(s, N):
    """Where each corner lies on the picture: her face rolled out flat, with the eyelids and ears on pieces of their own."""
    a = wound(s.P, s.faces, (0, -0.005), None); L = s.loops(); y = s.P[L, 1]; front = np.sign(a) * np.where(np.abs(a) < 1.25, np.abs(a) / 1.25 * 0.38, 0.38 + (np.abs(a) - 1.25) / (np.pi - 1.25) * 0.11); uv = np.column_stack([0.5 + front, 0.31 + (y + 0.035) / 0.285 * 0.68])
    size = np.array([len(f) for f in s.faces]); face = np.repeat(np.arange(len(size)), size); mean = lambda q: (np.bincount(face, q) / size)[face]
    u, v, r, z = eye_angles(s.P); x = mean(s.P[L, 0]); side = np.where(x > 0, 1, 0); eye = (mean(r[L]) < 0.0400) & (mean(z[L]) > 0.003) & (np.abs(x) > 0.006)
    uv[eye] = np.column_stack([0.128 + 0.256 * side + np.clip(u[L] / 1.5, -1, 1) * 0.122, 0.130 + np.clip(v[L] / 1.5, -1, 1) * 0.122])[eye]
    ear_ = (np.abs(x) > 0.0755) & (mean(s.P[L, 2]) > -0.034) & (mean(s.P[L, 2]) < 0.018) & (y > 0.070) & (y < 0.142) & (sculpt_ear(s.P)[L] < 0.0015); out = mean((N[:, 0] * np.sign(s.P[:, 0]))[L]) > 0
    ear_ = mean(ear_.astype(float)) > 0.9; uv[ear_] = np.column_stack([0.525 + 0.125 * side + np.where(out, 0, 0.062) + (s.P[L, 2] + 0.034) / 0.052 * 0.058, 0.01 + (y - 0.070) / 0.072 * 0.24])[ear_]
    flat = np.array([np.cross(s.P[q[1]] - s.P[q[0]], s.P[q[2]] - s.P[q[0]]) for q in s.faces]); flat = (flat[:, 1] / np.maximum(np.linalg.norm(flat, axis=1), 1e-12))[face]; high = mean(y)
    under = ~ear_ & ~eye & ((flat < -0.22) & (high < 0.045) | (flat < -0.50) & ((high > 0.054) & (high < 0.075) & (mean(s.P[L, 2]) > 0.082))) & (mean(s.P[L, 2]) > 0.012)
    uv[under] = np.column_stack([0.885 + s.P[L, 0] / 0.11 * 0.20, 0.01 + (s.P[L, 2] + 0.012 * (high > 0.05) - 0.005) / 0.12 * 0.27])[under]
    return np.clip(uv, 0.0005, 0.9995).astype(np.float32)


def sculpt_ear(P):
    return mirror(ear())(P)


# ---- her hair: two sheets of thick locks, one each side of the parting. Each row is one path from the parting to the tip.
FALL = [[(0.027, 0.2020, 0.0640), (-0.022, 0.1950, 0.0830), (-0.060, 0.1660, 0.0700), (-0.0760, 0.1250, 0.0600), (-0.0790, 0.0700, 0.0530), (-0.0735, 0.0100, 0.0460), (-0.0720, -0.0500, 0.0430)],
        [(0.020, 0.2370, 0.0350), (-0.038, 0.2270, 0.0420), (-0.082, 0.1680, 0.0340), (-0.0985, 0.1120, 0.0240), (-0.0990, 0.0450, 0.0180), (-0.0900, -0.0100, 0.0180), (-0.0870, -0.0550, 0.0180)],
        [(0.012, 0.2520, 0.0000), (-0.050, 0.2330, -0.0100), (-0.094, 0.1600, -0.0180), (-0.1040, 0.1000, -0.0200), (-0.1010, 0.0400, -0.0180), (-0.0910, -0.0100, -0.0150), (-0.0880, -0.0580, -0.0120)],
        [(0.008, 0.2520, -0.0350), (-0.047, 0.2270, -0.0640), (-0.080, 0.1500, -0.0850), (-0.0860, 0.0900, -0.0880), (-0.0810, 0.0300, -0.0860), (-0.0740, -0.0150, -0.0860), (-0.0720, -0.0540, -0.0850)],
        [(0.004, 0.2430, -0.0620), (0.000, 0.1950, -0.1040), (0.000, 0.1300, -0.1190), (0.0000, 0.0700, -0.1150), (0.0000, 0.0150, -0.1080), (0.0000, -0.0250, -0.1080), (0.0000, -0.0560, -0.1080)]]
TUCK = [[(0.029, 0.2020, 0.0640), (0.053, 0.1950, 0.0670), (0.0760, 0.1660, 0.0470), (0.0870, 0.1430, 0.0100), (0.0960, 0.1120, -0.0360), (0.0920, 0.0400, -0.0400), (0.0870, -0.0500, -0.0260)],
        [(0.022, 0.2370, 0.0350), (0.056, 0.2260, 0.0320), (0.0880, 0.1680, 0.0140), (0.0990, 0.1300, -0.0200), (0.1000, 0.0620, -0.0460), (0.0920, -0.0050, -0.0400), (0.0880, -0.0550, -0.0330)],
        [(0.014, 0.2520, 0.0000), (0.056, 0.2330, -0.0120), (0.0940, 0.1650, -0.0260), (0.1010, 0.1100, -0.0450), (0.0980, 0.0400, -0.0520), (0.0900, -0.0100, -0.0500), (0.0850, -0.0580, -0.0460)],
        [(0.010, 0.2520, -0.0350), (0.050, 0.2270, -0.0640), (0.0800, 0.1500, -0.0850), (0.0830, 0.0900, -0.0900), (0.0770, 0.0300, -0.0890), (0.0700, -0.0150, -0.0880), (0.0680, -0.0540, -0.0870)],
        [(0.006, 0.2430, -0.0620), (0.002, 0.1950, -0.1040), (0.002, 0.1300, -0.1190), (0.0020, 0.0700, -0.1150), (0.0020, 0.0150, -0.1080), (0.0020, -0.0250, -0.1080), (0.0020, -0.0560, -0.1080)]]


def through(rows, n):
    """A smooth line through a few rows of numbers, at n even places."""
    rows = np.asarray(rows, float); k = len(rows); t = np.linspace(0, k - 1, n); i = np.minimum(t.astype(int), k - 2); f = (t - i).reshape(-1, *[1] * (rows.ndim - 1)); pad = np.concatenate([[2 * rows[0] - rows[1]], rows, [2 * rows[-1] - rows[-2]]]); a, b, c, d = pad[i], pad[i + 1], pad[i + 2], pad[i + 3]
    return 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3)


def make_hair(head, n=50, m=24):
    rng = np.random.default_rng(11); out = []; soft = []
    for side, lines in ((-1, FALL), (1, TUCK)):
        G = through(np.swapaxes(through(np.swapaxes(np.array(lines), 0, 1), m), 0, 1), n); u = np.linspace(0, 1, n); v = np.linspace(0, 1, m)
        locks = 9; edges = np.concatenate([[0], np.cumsum(rng.uniform(0.7, 1.4, locks))]); edges /= edges[-1]; which = np.clip(np.searchsorted(edges, u, "right") - 1, 0, locks - 1); t = (u - edges[which]) / (edges[which + 1] - edges[which]) * 2 - 1
        hump = np.sqrt(np.clip(1 - t ** 2, 0, 1)); fine = 0.5 + 0.5 * np.cos(t * np.pi * 2.0 + which * 1.3); tip = rng.uniform(-0.010, 0.012, locks)[which] + 0.011 * np.abs(t) ** 1.6
        G[:, :, 1] += tip[:, None] * step(0.72, 1.0, v)[None]
        Q = G.reshape(-1, 3).astype(np.float32)  # never inside her head
        near = np.repeat(np.interp(v, [0, 0.10, 0.6, 0.8], [0.0035, 0.0095, 0.0090, 0.002])[None], n, 0).ravel()
        for _ in range(4):
            Q = Q + gradient(head, Q, 0.002) * np.maximum(near - head(Q), 0)[:, None]
        G = Q.reshape(n, m, 3); 
        for _ in range(2):
            G[1:-1] += (G[:-2] + G[2:] - 2 * G[1:-1]) * 0.2; G[:, 1:-1] += (G[:, :-2] + G[:, 2:] - 2 * G[:, 1:-1]) * 0.2
        D = np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0)) * (1 if side < 0 else -1); D /= np.maximum(np.linalg.norm(D, axis=2), 1e-9)[..., None]
        if (D[n // 2, m // 2] * G[n // 2, m // 2])[0] < 0:
            D = -D
        thin = np.interp(v, [0, 0.10, 0.85, 1], [0.35, 1, 0.9, 0.12]); relief = (hump[:, None] * 0.0062 + fine[:, None] * hump[:, None] * 0.0014) * thin[None]; back = 0.0045 * thin[None] * np.ones((n, 1))
        P = np.concatenate([(G + D * relief[..., None]).reshape(-1, 3), (G - D * back[..., None]).reshape(-1, 3)]); at = lambda i, j, k: k * n * m + i * m + j; cell = lambda i, j: (0.5 * (side > 0) + 0.002 + 0.496 * i / (n - 1), 0.002 + 0.996 * j / (m - 1)); faces = []; uv = []
        def quad(c, k):
            faces.append(tuple(at(i, j, z) for (i, j), z in zip(c, k))); uv.extend(cell(i, j) for i, j in c)
        for i in range(n - 1):
            for j in range(m - 1):
                c = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; quad(c, (0,) * 4); quad(c[::-1], (1,) * 4)
            quad([(i, m - 1), (i, m - 1), (i + 1, m - 1), (i + 1, m - 1)], (0, 1, 1, 0)); quad([(i, 0), (i + 1, 0), (i + 1, 0), (i, 0)], (0, 0, 1, 1))
        for i, k in ((0, (0, 1, 1, 0)), (n - 1, (0, 0, 1, 1))):
            for j in range(m - 1):
                quad([(i, j), (i, j), (i, j + 1), (i, j + 1)] if i == 0 else [(i, j), (i, j + 1), (i, j + 1), (i, j)], k)
        T = np.tile(np.repeat(u, m), 2); more = {"in": np.repeat([0.0, 1.0], n * m).astype(np.float32), "u": T.astype(np.float32), "v": np.tile(v, 2 * n).astype(np.float32), "low": np.tile(np.repeat(1 - hump, m), 2).astype(np.float32)}; sh = Shape(P, faces, uv, more)
        if (sh.normals()[: n * m] * D.reshape(-1, 3)).sum(1).mean() < 0:
            s_ = sh.starts(); sh = Shape(P, [f[::-1] for f in faces], np.concatenate([sh.uv[s_[k]:s_[k + 1]][::-1] for k in range(len(faces))]), more)
        out.append(sh); soft.append(np.concatenate([D.reshape(-1, 3), -D.reshape(-1, 3)]))
    s = joined(out); N = s.normals() * 0.8 + np.concatenate(soft) * 0.2; s.P = s.P + V(0, CHIN, 0); return s, (N / np.linalg.norm(N, axis=1)[:, None]).astype(np.float32)


def strands(more):
    u, v = more["u"], more["v"]; w = u + 0.004 * np.sin(v * 9 + u * 30); return 0.5 * np.sin(w * 260 + 2 * np.sin(w * 41)) + 0.3 * np.sin(w * 520 + 1.7 * np.sin(w * 77)) + 0.2 * np.sin(w * 137)


def hair_colour(P, N, more):
    k = strands(more); v = more["v"]; c = HAIR * (1 + 0.22 * k)[:, None]; shine = np.exp(-((v - 0.24 - 0.015 * k) / 0.09) ** 2) + 0.35 * np.exp(-((v - 0.62) / 0.12) ** 2)
    c = mix(c, V(0.54, 0.320, 0.265), shine * (0.42 + 0.30 * k)); c = c * (1 - 0.55 * more["low"] ** 3)[:, None]; c = c * (1 - 0.45 * step(0.06, 0.0, v))[:, None]; return mix(c, HAIR * 0.40, more["in"])


def hair_bump(P, N, more):
    return strands(more) * 0.00010
