"""NOT IN THE GAME ANY MORE: the camper is now the blonde woman in tools/blender/blonde. Running this without a file name would overwrite her.
The old camper: a woman with loose dark hair, sculpted from scratch after a sample picture, with every set of clothes
as a mesh of its own on the same bones. woman_head.py shapes her head, face and hair; woman_body.py her body, hands and feet.
Run:  blender -b --factory-startup -P tools/blender/make_woman.py            (add  -- <file.glb> her linen_shirt  for only some meshes)
then: godot --path . --headless --import"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
from woman_body import *
from sculpt import curve

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_FILE = os.path.join(HERE, "..", "..", "models", "camper.glb")


def swept(line, out, wide, thick, sides=8, uv=(0, 0, 1, 1), sharp=1.0):
    """A strip along `line`, flat against the direction `out` at every point, with rounded edges and closed ends."""
    n = len(line); line = np.asarray(line, float); T = np.gradient(line, axis=0); T /= np.maximum(np.linalg.norm(T, axis=1), 1e-9)[:, None]
    O = np.asarray(out, float); O = O - (O * T).sum(1)[:, None] * T; O /= np.maximum(np.linalg.norm(O, axis=1), 1e-9)[:, None]; S = np.cross(O, T)
    a = np.arange(sides) / sides * 2 * np.pi; ca, sa = np.cos(a), np.sin(a); ca = np.sign(ca) * np.abs(ca) ** sharp; sa = np.sign(sa) * np.abs(sa) ** sharp
    P = (line[:, None] + S[:, None] * (ca * np.asarray(wide).reshape(-1, 1))[:, :, None] + O[:, None] * (sa * np.asarray(thick).reshape(-1, 1))[:, :, None]).reshape(-1, 3)
    faces = []; U = []; u0, v0, u1, v1 = uv
    for i in range(n - 1):
        for j in range(sides):
            k = (j + 1) % sides; faces.append((i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j))
            for q, r in ((j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1)):
                U.append((u0 + (u1 - u0) * q / sides, v0 + (v1 - v0) * r / (n - 1)))
    for e, order in ((0, range(sides - 1, -1, -1)), (n - 1, range(sides))):
        faces.append(tuple(e * sides + j for j in order)); U += [(u0 + (u1 - u0) * j / sides, v0 if e == 0 else v1) for j in order]
    return Shape(P, faces, U, {"along": np.repeat(np.linspace(0, 1, n), sides).astype(np.float32), "out": np.repeat(O, sides, axis=0).astype(np.float32)})


# ---- clothes, cut from the shape of her own body
from mathutils.bvhtree import BVHTree
from mathutils import Matrix
body, _ = make_body(); ARMS = body.more["arm"]; SMOOTH = body.smoothed(body.P, 14); BODY_N = body.normals(); HAND = (ARMS > 0.5) * step(WRIST + 0.01, WRIST - 0.01, body.P[:, 1])


def cloth(mask, loose, folds=None, ease=0.8, fine=0, soft=0, low=False):
    """A piece of cloth over some of her body. loose: how far off her skin; ease: how much it bridges over the dips."""
    N = body.smoothed(BODY_N, 4); N /= np.linalg.norm(N, axis=1)[:, None]; off = loose(body.P) if callable(loose) else loose
    flat = body.P + (SMOOTH - body.P) * ease; under = ((flat - body.P) * N).sum(1)
    P = body.P + N * (np.maximum(under, 0) + off)[:, None]; s = Shape(P, body.faces, body.bottoms if low else body.tops, {"bones": body.more["bones"]})
    s.more["arm"] = ARMS.astype(np.float32); s = s.only(np.array([mask[list(f)].min() > 0 for f in s.faces]))
    if soft:  # hangs instead of following every curve
        out = s.smoothed(s.P, soft); n = s.normals(); s.P = out + n * np.maximum(((s.P - out) * n).sum(1), 0)[:, None]
    for _ in range(fine):
        s = s.finer()
    if folds:
        n = s.normals(); s.P = s.P + n * folds(s.P, s.more["arm"])[:, None]
    return s


class On:
    """Finds places on the outside of a piece of clothing, to put pockets, buttons and straps there."""
    def __init__(self, shape):
        self.s = shape; self.t = BVHTree.FromPolygons([tuple(map(float, p)) for p in shape.P], shape.faces); self.N = shape.normals()

    def hit(self, at, way):
        """From outside, looking along `way`."""
        p, n, i, d = self.t.ray_cast(tuple(map(float, at)), tuple(map(float, way)))
        if p is None:
            p, n, i, d = self.t.find_nearest(tuple(map(float, at)))
        n = np.array(n); return np.array(p), (n if n @ np.asarray(way) < 0 else -n)

    def front(self, x, y, back=False):
        return self.hit((x, y, -0.6 if back else 0.6), (0, 0, 1 if back else -1))

    def bones(self, P):
        """The bones that move the nearest bit of the clothing."""
        return np.array([self.s.more["bones"][min(self.s.faces[self.t.find_nearest(tuple(map(float, p)))[2]], key=lambda v: np.sum((self.s.P[v] - p) ** 2))] for p in P], np.float32)


CELLS = 4  # small pieces all share one picture, with a square for each kind of stuff


def piece(shape, on, cell, st, kind):
    """Gets a small piece ready to join the others."""
    s = shape.starts(); u = np.zeros((s[-1], 2), np.float32); L = shape.loops(); u = st[L] * 0.92 + 0.04; u = (u + V(cell % CELLS, cell // CELLS)) / CELLS
    return Shape(shape.P, shape.faces, u, {"bones": on.bones(shape.P), "st": st.astype(np.float32), "kind": np.full(len(shape.P), kind, np.float32), "out": np.zeros((len(shape.P), 3), np.float32)})


def patch(on, corners, cell, kind, lift=0.0022, n=10, back=False, edge=None):
    """A pocket or flap: a sheet between four corners (x, y), laid on the cloth."""
    a, b, c, d = (np.array(q, float) for q in corners); P = []; st = []
    for j in range(n + 1):
        for i in range(n + 1):
            u, v = i / n, j / n; q = (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v
            if edge is not None:
                q = q + np.array(edge(u, v))
            p, m = on.front(q[0], q[1], back); rim = i in (0, n) or j in (0, n); P.append(p + m * (-0.0010 if rim else lift)); st.append((u, v))
    f = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(n) for i in range(n)]
    s = Shape(P, f)
    way = s.normals().mean(0)[2]
    if (way < 0) != back:
        s = Shape(P, [q[::-1] for q in f])
    return piece(s, on, cell, np.array(st, np.float32), kind)


def strap(on, points, wide, thick, cell, kind, lift=0.001, n=4, way=None, closed=False):
    """A strip lying on the cloth along points in space (each is pushed in to the surface)."""
    line = curve(points, n); P = []; N = []
    for p in line:
        q, i, k, d = on.t.find_nearest(tuple(map(float, p))); m = np.array(p) - np.array(q); m = on.N[min(on.s.faces[k], key=lambda v: np.sum((on.s.P[v] - np.array(q)) ** 2))]; P.append(np.array(q) + m * lift); N.append(m)
    P = np.array(P); N = np.array(N); N = np.apply_along_axis(lambda c: np.convolve(np.pad(c, 2, "wrap" if closed else "edge"), np.ones(5) / 5, "valid"), 0, N)
    s = swept(P, N, np.full(len(P), wide), np.full(len(P), thick), 8, sharp=0.35); a = np.tile(np.arange(8) / 8, len(P)); st = np.column_stack([a, 0.2 + 0.6 * s.more["along"]])
    return piece(s, on, cell, st, kind)


def button(on, at, way, r, cell, kind, thick=0.0022, lift=0.0026):
    p, n = on.hit(np.array(at) - np.array(way, float) * 0.5, way); p = p + n * lift; up = np.array([0, 1.0, 0]); s = np.cross(up, n); s /= np.linalg.norm(s); u = np.cross(n, s); P = []; st = []; m = 12
    for rad, h in ((1.0, -0.4), (1.0, 0.7), (0.82, 1.0), (0.55, 0.70), (0.0, 0.62)):
        for j in range(m):
            a = j / m * 2 * np.pi; P.append(p + (s * np.cos(a) + u * np.sin(a)) * r * rad + n * thick * h); st.append((0.5 + np.cos(a) * rad * 0.5, 0.5 + np.sin(a) * rad * 0.5))
    f = [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(4) for j in range(m)]
    return piece(Shape(P, f), on, cell, np.array(st, np.float32), kind)


# ---- the picture the small pieces share
KINDS = ["shirt", "button", "belt", "bronze", "denim", "shoe", "sole", "lace", "rag", "hide", "fur", "wood", "tee", "rope", "boot", "bootsole"]
K = {k: i for i, k in enumerate(KINDS)}
BLUE = V(0.285, 0.555, 0.690); DENIM = V(0.098, 0.138, 0.205); TAN = V(0.72, 0.52, 0.30); BELT = V(0.36, 0.20, 0.115); SHOE = V(0.33, 0.135, 0.090)
TEE = V(0.66, 0.60, 0.50); RAG = V(0.40, 0.33, 0.25); HIDE = V(0.40, 0.255, 0.155); CREAM = V(0.76, 0.66, 0.53)


def weave(P, size=0.0016):
    return 0.5 * np.sin(P[:, 0] * 6.28 / size + P[:, 2] * 6.28 / size) * np.sin(P[:, 1] * 6.28 / size)


def bits_pictures(size=1536):
    c = size // CELLS; img = np.zeros((size, size, 3), np.float32); hgt = np.zeros((size, size), np.float32); a = (np.arange(c) + 0.5) / c; u, v = np.meshgrid((a - 0.04) / 0.92, (a - 0.04) / 0.92)
    Q = np.column_stack([u.ravel(), v.ravel(), u.ravel() * 0]).astype(np.float32); n = lambda s, k: noise(Q, s, k).reshape(c, c); edge = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)); r = np.hypot(u - 0.5, v - 0.5) * 2
    thread = 0.5 * np.sin(u * 6.28 * 40) * np.sin(v * 6.28 * 40); dash = (np.sin((u + v) * 6.28 * 14) > -0.35).astype(float); stitch = np.exp(-((edge - 0.09) / 0.014) ** 2) * dash
    full = lambda col, k: col * (1 + k)[..., None]
    for name, i in K.items():
        h = thread * 0.0002 * (name not in ("shirt", "denim"))
        if name in ("shirt", "tee", "rag", "denim"):
            base_ = {"shirt": BLUE, "tee": TEE * 0.86, "rag": V(0.45, 0.27, 0.20), "denim": DENIM * 1.05}[name]; q = full(base_, thread * 0.03 + n(0.3, i) * 0.06); q = mix(q, base_ * 0.62, step(0.06, 0.0, edge) * 0.7)
            q = mix(q, {"shirt": BLUE * 0.68, "denim": TAN}.get(name, V(0.88, 0.80, 0.66)), (stitch if name != "shirt" else np.exp(-((edge - 0.07) / 0.010) ** 2)) * (0.45 if name == "shirt" else 0.85)); h = h + stitch * 0.0006 * (name != "shirt")
        elif name == "button":
            hole = sum(step(0.13, 0.08, np.hypot(u - 0.5 - dx, v - 0.5 - dy) * 1.0) for dx in (-0.1, 0.1) for dy in (-0.1, 0.1)); q = full(V(0.07, 0.065, 0.075), n(0.5, 3) * 0.2 + step(0.7, 0.95, r) * 0.8); q = mix(q, V(0.01, 0.01, 0.01), hole)
        elif name in ("belt", "hide", "shoe", "boot"):
            base_ = {"belt": BELT, "hide": HIDE, "shoe": SHOE, "boot": HIDE * 0.80}[name]; grain = (noise(Q * V(4, 1, 1), 0.10, 5) * 0.5 + noise(Q * V(4, 1, 1), 0.045, 6) * 0.5).reshape(c, c); q = full(base_, grain * 0.10 + n(0.35, i) * 0.12); h = grain * 0.00012
            if name == "shoe":  # u goes round the shoe from the toe, v up from the sole
                front = np.cos(u * 2 * np.pi); cap = np.exp(-((v - 0.42 - 0.10 * front) / 0.012) ** 2) * step(0.45, 0.60, front); back_ = np.exp(-((np.abs(u - 0.5) - 0.13) / 0.006) ** 2) * (v < 0.93)
                line = np.clip(cap + back_ + np.exp(-((v - 0.93) / 0.010) ** 2), 0, 1); q = q * (0.72 + 0.28 * step(0, 0.16, v))[..., None]; q = mix(q, base_ * 0.45, line * 0.85); q = mix(q, base_ * 1.45, step(0.6, 0.98, front) * np.exp(-((v - 0.30) / 0.13) ** 2) * 0.45); h = h - line * 0.0016
            elif name != "boot":
                q = mix(q, base_ * 0.5, step(0.10, 0.0, np.minimum(u, 1 - u) if name == "belt" else edge) * 0.8); q = mix(q, TAN * 0.9, stitch * (name == "hide") * 0.8)
        elif name == "bronze":
            q = full(V(0.45, 0.275, 0.135), n(0.25, 7) * 0.22 + n(0.06, 8) * 0.10)
        elif name in ("sole", "bootsole"):
            q = full(V(0.70, 0.50, 0.32) if name == "sole" else V(0.23, 0.15, 0.10), n(0.12, 9) * 0.05); q = mix(q, V(0.38, 0.24, 0.15), np.exp(-((v - 0.62) / 0.035) ** 2) * 0.7)
        elif name == "lace":
            q = full(V(0.23, 0.10, 0.07), thread * 0.5)
        elif name == "fur":  # v runs from the root to the tip of each tuft
            hairs = np.sin(u * 6.28 * 17 + n(0.3, 2) * 2) * 0.5 + np.sin(u * 6.28 * 41) * 0.3; col = CREAM; q = mix(col * 0.74, col * 1.05, step(0.0, 0.75, v)) * (1 + hairs * 0.10)[..., None]; h = hairs * 0.0009
        elif name == "wood":
            q = full(V(0.62, 0.44, 0.27), np.sin(v * 40 + n(0.4, 4) * 3) * 0.10)
        else:
            q = full(V(0.62, 0.50, 0.33), np.sin((v * 34 + u * 5) * 6.28) * 0.25); h = np.sin((v * 34 + u * 5) * 6.28) * 0.0008
        y0, x0 = i // CELLS * c, i % CELLS * c; img[y0:y0 + c, x0:x0 + c] = np.clip(q, 0, 1); hgt[y0:y0 + c, x0:x0 + c] = h
    k = c * 9.0; nx = -(np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * k; ny = -(np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * k; m = np.stack([nx, ny, np.ones_like(nx)], axis=2); m /= np.linalg.norm(m, axis=2)[..., None]
    return [picture("bits", img), picture("bits_bumps", (m * 0.5 + 0.5).astype(np.float32), True)]


_bits = None


def bits_stuff():
    global _bits
    _bits = _bits or stuff("bits", bits_pictures(), 0.72); return _bits


def rims_of(shape):
    """The open edges of a piece of clothing as rings of points, each with the way out of the cloth and the way past its edge."""
    N = shape.normals(); mid = shape.P.mean(0); nb = {}
    for a, b in shape.rims():
        nb.setdefault(int(a), []).append(int(b)); nb.setdefault(int(b), []).append(int(a))
    left = set(nb); out = []
    while left:
        a = left.pop(); ring = [a]
        while True:
            q = [b for b in nb[ring[-1]] if b in left]
            if not q:
                break
            left.discard(q[0]); ring.append(q[0])
        if len(ring) > 11:
            P = shape.P[ring]; M = N[ring]; k = np.ones(5) / 5; f = lambda q: np.apply_along_axis(lambda c: np.convolve(np.pad(c, 2, "wrap"), k, "valid"), 0, q); P = f(f(P)); M = f(M); out.append((P, M / np.linalg.norm(M, axis=1)[:, None], shape.more["bones"][ring]))
    return out


def fur(ring, N, on, way, long=0.030, rows=3, wide=0.016, gap=0.008, kind="fur", closed=True, seed=1, tube=0.011, skip=None, bones=None):
    """A thick trim of fur along a line: a soft roll, covered in tufts that lean `way`."""
    mine = (lambda q: bones[np.linalg.norm(q[:, None] - ring[None], axis=2).argmin(1)]) if bones is not None else on.bones  # a trim moves with the edge it's sewn to
    rng = np.random.default_rng(seed); P = np.concatenate([ring, ring[:1]]) if closed else ring; M = np.concatenate([N, N[:1]]) if closed else N; d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); n = max(int(d[-1] / 0.0070), 8)
    at = lambda t, q: np.column_stack([np.interp(t, d, q[:, i]) for i in range(3)]); t = np.linspace(0, d[-1], n); way = np.asarray(way, float); tube *= 1.45; k_ = 12; base_ = swept(at(t, P) + at(t, M) * tube * 0.35, at(t, M), np.full(n, wide * 1.12), np.full(n, tube), k_); bn = base_.normals(); base_.P = base_.P + bn * (np.abs(noise(base_.P, 0.013, seed)) * 0.0050 + noise(base_.P, 0.03, seed + 1) * 0.0018)[:, None]
    a = np.tile(np.arange(k_) / k_, n); out = [piece(base_, on, K[kind], np.column_stack([0.25 + a * 0.5, 0.62 + 0.30 * np.abs(noise(base_.P, 0.013, seed))]).clip(0, 1), K[kind])]; out[0].more["bones"] = mine(out[0].P).astype(np.float32); PP = []; F = []; st = []; B = []; root = []
    for row in range(rows):
        across = (row / max(rows - 1, 1) - 0.5) * 2; m = max(int(d[-1] / gap), 3)
        for i in range(m):
            q = ((i + (row % 2) * 0.5 + rng.uniform(-0.2, 0.2)) / m * d[-1]) % d[-1]; p = at([q], P)[0]; o = at([q], M)[0]; o /= np.linalg.norm(o); T = at([min(q + 0.004, d[-1])], P)[0] - at([max(q - 0.004, 0)], P)[0]; T /= max(np.linalg.norm(T), 1e-9); S = np.cross(T, o)
            if skip and skip(p):
                continue
            g = o * 0.55 + S * across * 0.75 + way * 0.55 + rng.normal(0, 0.34, 3); g /= np.linalg.norm(g); L = long * 0.46 * rng.uniform(0.45, 1.15); b = p + S * across * wide * 0.75 + o * tube * (0.9 - 0.5 * abs(across)); side = np.cross(g, o); side /= max(np.linalg.norm(side), 1e-9); up = np.cross(side, g); w = 0.0072 * rng.uniform(0.8, 1.3); k = len(PP)
            for h, r in ((0, 1.0), (0.45, 0.85)):
                c = b + g * L * h + way * L * 0.30 * h * h
                for x, y in ((-1, -0.3), (0, 0.55), (1, -0.3)):
                    PP.append(c + side * x * w * r + up * y * w * r); st.append((0.5 + x * 0.4, 0.15 + h)); B.append(o * 0.7 + up * 0.3 + side * x * 0.35)
            PP.append(b + g * L + way * L * 0.42); st.append((0.5, 1.0)); B.append(o * 0.7 + g * 0.3); root += [p] * 7
            for j in range(3):
                e = (j + 1) % 3; F += [(k + e, k + j, k + 3 + j, k + 3 + e), (k + 3 + e, k + 3 + j, k + 6)]
    s = Shape(PP, F); u = np.array(st)[s.loops()] * 0.92 + 0.04; u = (u + V(K[kind] % CELLS, K[kind] // CELLS)) / CELLS; seen = {}
    ids = np.array(root); q, back = np.unique(np.round(ids, 5), axis=0, return_inverse=True); sewn = mine(q)[back.ravel()].astype(np.float32)
    out.append(Shape(PP, F, u, {"bones": sewn, "st": np.array(st, np.float32), "kind": np.full(len(PP), K[kind], np.float32), "out": np.array(B, np.float32) / np.linalg.norm(B, axis=1)[:, None].astype(np.float32)})); return out


def round_neck(shape, a, y):
    """How far the neck reaches from its middle at an angle (0 behind her, pi in front) and height."""
    if not hasattr(shape, "tree"):
        shape.tree = BVHTree.FromPolygons([tuple(map(float, p)) for p in shape.P], shape.faces)
    d = (float(np.sin(a)), 0.0, float(-np.cos(a))); p, n, i, far = shape.tree.ray_cast((0.0, float(y), -0.012), d, 0.25); return far if far else 0.05


def collar(on, half, tall, leaf, point, lift=0.0, top=1.428, kind="shirt", n=30, puff=0.0):
    """A shirt collar: stands up round her neck, then folds over, with two points in front."""
    P = []; st = []; a_ = np.linspace(-half, half, n)
    for i, a in enumerate(a_):
        f = abs(a) / half; y1 = top - (top - 1.392 + 0.006) * f ** 2.2; r = round_neck(body, a, y1) + 0.007 + lift; d = np.array([np.sin(a), 0, -np.cos(a)]); down = leaf + point * step(0.72, 1.0, f); c = np.array([0, 0, -0.012])
        low = y1 - down; rows = [(r - 0.002, y1 - tall), (r + 0.0005, y1 - 0.003), (r + 0.003 + puff, y1 + 0.001), (r + 0.007 + puff, y1 - 0.004)]
        for v in (0.35, 0.7, 1.0):
            y = y1 + (low - y1) * v; rr = r + 0.010 + (0.019 + 0.012 * step(0.75, 1.0, f)) * v + puff * (1 - v); q = c + d * rr + [np.sign(a) * 0.026 * v * step(0.55, 0.95, f), 0, 0]; p, m = on.hit((q[0], 1.9, q[2]), (0, -1, 0)); y = max(y, p[1] + 0.0075) if p[1] > 1.2 and np.hypot(p[0] - q[0], p[2] - q[2]) < 0.004 else y; rows.append((rr, y, q[0], q[2]))
        lean = d * 1.0
        for j, (rr, y, *xz) in enumerate(rows):
            P.append(np.array([xz[0], y, xz[1]]) if xz else c + lean * rr + [0, y, 0]); st.append((0.07 + 0.86 * i / (n - 1), [0.45, 0.6, 0.7, 0.7, 0.5, 0.25, 0.0][j]))
    P = np.array(P); m = 7; G = P.reshape(n, m, 3); G[1:-1, 4:] += (G[:-2, 4:] + G[2:, 4:] - 2 * G[1:-1, 4:]) * 0.25
    back = G.reshape(-1, 3) - np.repeat([[np.sin(a), 0, -np.cos(a)] for a in a_], m, axis=0) * 0.0022; at = lambda i, j, k: k * n * m + i * m + j; F = []
    for i in range(n - 1):
        for j in range(m - 1):
            F += [(at(i, j, 0), at(i, j + 1, 0), at(i + 1, j + 1, 0), at(i + 1, j, 0)), (at(i + 1, j, 1), at(i + 1, j + 1, 1), at(i, j + 1, 1), at(i, j, 1))]
        F.append((at(i, m - 1, 0), at(i, m - 1, 1), at(i + 1, m - 1, 1), at(i + 1, m - 1, 0)))
    for i in (0, n - 1):
        for j in range(m - 1):
            q = (at(i, j, 0), at(i, j, 1), at(i, j + 1, 1), at(i, j + 1, 0)); F.append(q if i == 0 else q[::-1])
    s = Shape(np.concatenate([G.reshape(-1, 3), back]), F); mid = s.normals().reshape(2, n, m, 3)[0, :, 5]; out = np.array([[np.sin(a), 0, -np.cos(a)] for a in a_])
    if (mid * out).sum() < 0:
        s = Shape(s.P, [f[::-1] for f in F])
    return piece(s, on, K[kind], np.array(st + st, np.float32), K[kind])


def shoe(side, high=0.105, fat=0.0, kind="shoe", sole="sole"):
    """A lace-up shoe or a boot, closed all round the foot, on a sole of its own."""
    x0 = side * 0.097; m = 40; a = np.arange(m) / m * 2 * np.pi; out = []
    fx, fz = np.sin(a), np.cos(a); wide = np.interp(fz, [-1, -0.5, 0.0, 0.45, 0.8, 1], [0.034, 0.036, 0.039, 0.047, 0.044, 0.036]) + fat; O = np.column_stack([np.sign(fx) * np.abs(fx) ** 0.72 * wide, np.sign(fz) * np.abs(fz) ** 0.78 * (0.118 + fat)]); O[:, 0] += side * 0.007 * np.clip(fz, 0, 1); z0 = 0.079
    toe = (fz + 1) / 2; tall = np.interp(toe, [0, 0.35, 0.7, 1], [0.062, 0.060, 0.056, 0.055]) + fat * 0.6; ankle = np.column_stack([fx * (0.0325 + fat * 1.3), fz * (0.0345 + fat * 1.3)]); az = -0.004; G = []; lv = np.linspace(0, 1, 13)
    for k, t in enumerate(lv):
        ring = []
        for j in range(m):
            p0 = np.array([O[j, 0], 0.016, O[j, 1] + z0]); p1 = np.array([O[j, 0] * 1.03, 0.016 + tall[j] * 1.0, O[j, 1] * 1.01 + z0]); e = np.array([ankle[j, 0], min(high, 0.105), ankle[j, 1] + az]); k = 0.45 - 0.13 * toe[j]; p2 = p1 * k + e * (1 - k); p2[1] = 0.022 + tall[j] * 1.10 + 0.020 * (1 - toe[j]) - 0.008 * toe[j]
            ring.append((1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * e)
        G.append(ring)
    for y in np.arange(0.125, high + 0.001, 0.022) if high > 0.12 else []:
        k = (y - 0.105) / max(high - 0.105, 0.01); G.append([np.array([ankle[j, 0] * (1 + 0.22 * k), y, ankle[j, 1] * (1 + 0.10 * k) + az - 0.004 * k]) for j in range(m)])
    G = np.array(G); n = len(G); inner = G[-1] * 1.0; mid = inner.mean(0); G = np.concatenate([G, (mid + (inner - mid) * 0.90 - [0, 0.002, 0])[None], (mid + (inner - mid) * 0.86 - [0, 0.028, 0])[None]]); n = len(G); lv = np.concatenate([np.linspace(0, 1, n - 2), [0.96, 0.95]])
    def grid(G, lv, kind, flip=False):
        n = len(G); P = G.reshape(-1, 3) + [x0, 0, 0]; F = []; U = []; at = lambda i, j: i * m + j % m
        for i in range(n - 1):
            for j in range(m):
                F.append((at(i, j), at(i, j + 1), at(i + 1, j + 1), at(i + 1, j))); U += [(j / m, lv[i]), ((j + 1) / m, lv[i]), ((j + 1) / m, lv[i + 1]), (j / m, lv[i + 1])]
        u = (np.array(U) * 0.92 + 0.04 + V(K[kind] % CELLS, K[kind] // CELLS)) / CELLS; y = P[:, 1]; w = np.zeros((len(P), len(BONES)), np.float32); s = "l" if side > 0 else "r"; f = step(0.150, 0.070, y); w[:, BONES.index("foot_" + s)] = f; w[:, BONES.index("knee_" + s)] = 1 - f
        return Shape(P, F, u, {"bones": w, "st": np.zeros((len(P), 2), np.float32), "kind": np.full(len(P), K[kind], np.float32), "out": np.zeros((len(P), 3), np.float32)})
    out.append(grid(G, lv, kind)); S = []
    for k, y in ((0.0, 0.0), (0.93, 0.0), (1.02, 0.004), (1.055, 0.011), (1.045, 0.019), (0.97, 0.021)):
        S.append([np.array([O[j, 0] * k, y, O[j, 1] * k + z0]) for j in range(m)])
    out.append(grid(np.array(S), [0.0, 0.1, 0.35, 0.6, 0.85, 1.0], sole)); return out


def laced(on, side, rows, kind="lace"):
    """Laces across the front of a shoe, and a little bow."""
    out = []; x0 = side * 0.097
    for i in range(rows):
        t = i / (rows - 1); z = 0.112 - 0.066 * t; y = 0.3; pts = []
        for x in np.linspace(-0.019, 0.019, 5):
            p, n = on.hit((x0 + side * 0.004 + x, y, z + 0.002 * (-1) ** i * x / 0.019), (0, -1, 0)); pts.append(p + n * 0.001)
        out.append(strap(on, pts, 0.0030, 0.0022, K[kind], K[kind], 0.0012, 2))
    return out


def bodied(shape):
    """Bone weights for clothing, from the ones carried along on its corners."""
    w = shape.more["bones"]; w = w / np.maximum(w.sum(1), 1e-6)[:, None]; return {b: w[:, i] for i, b in enumerate(BONES) if w[:, i].max() > 0.004}


def garment(name, cloth_, paint, bump, pieces, rough=0.85, size=1024):
    obs = []
    if cloth_ is not None:
        whole = cloth_.hemmed(); obs.append(built(name, whole, stuff(name, painted(name, whole, size, paint, bump), rough), bodied(whole)))
    if pieces:
        p = joined(pieces); obs.append(built(name + "_bits", p, bits_stuff(), bodied(p), soft_fur(p)))
    return as_one(name, obs)


def soft_fur(p):
    """Fur is lit as one soft roll, not tuft by tuft."""
    n = p.normals(); out = p.more["out"]; has = np.linalg.norm(out, axis=1) > 0; n[has] = n[has] * 0.30 + out[has] * 0.70; return n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]


def as_one(name, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name; obs[0].data.name = name; return obs[0]


# ---- what she can wear
def X(P):
    return np.abs(P[:, 0])


def line_at(d, wide=0.0011):
    return np.exp(-(d / wide) ** 2)


SHIRT_V = 1.262


def linen_shirt():
    c = cloth((body.P[:, 1] > 0.92) * (body.P[:, 1] < 1.44) * ((ARMS < 0.5) | (body.P[:, 1] > SHOULDER - 0.18)), lambda P: 0.0045 + 0.0035 * step(SHOULDER - 0.10, SHOULDER - 0.14, P[:, 1]) * (ARMS > 0.5), None, 0.85)
    x, y, z = X(c.P), c.P[:, 1], c.P[:, 2]; arm = c.more["arm"]; low = SHOULDER - 0.150
    c = c.cut(np.minimum.reduce([np.where(arm > 0.5, y - low, y - 0.966), 1.397 - y - 0.22 * np.maximum(z, 0), np.maximum(x - (y - SHIRT_V) * 0.40, -(z + 0.012))]))
    c.P += c.normals() * (np.where(c.more["arm"] > 0.6, step(low + 0.034, low + 0.031, c.P[:, 1]) * 0.0035, 0))[:, None]; on = On(c); K1 = K["shirt"]; bits = []
    bits.append(collar(on, 2.60, 0.014, 0.027, 0.020))
    bits.append(strap(on, [on.front(0.004, y)[0] for y in np.linspace(SHIRT_V + 0.006, 0.965, 9)], 0.0125, 0.0016, K1, K1, 0.0008, 4))
    bits += [button(on, (0.004, y, 0.2), (0, 0, -1), 0.0058, K["button"], K["button"]) for y in np.linspace(SHIRT_V - 0.010, 1.005, 6)]
    for s in (-1, 1):
        flap = lambda u, v: (0, -0.010 * (1 - abs(u - 0.5) * 2) * (1 - v)); a, b = s * 0.033, s * 0.092
        bits.append(patch(on, [(a, 1.232), (b, 1.234), (b, 1.262), (a, 1.258)], K1, K1, 0.0042, 10, edge=flap))
    def paint(P, N, more):
        x, y, z = X(P), P[:, 1], P[:, 2]; arm = more["arm"]; q = BLUE * (1 + noise(P, 0.012, 21)[:, None] * 0.03 + noise(P, 0.07, 1)[:, None] * 0.05)
        seams = line_at(x - 0.058 - 0.10 * np.maximum(y - 1.10, 0)) * (arm < 0.3) * (y < 1.235) + line_at(z + 0.004) * (N[:, 0] ** 2 > 0.4) * (arm < 0.3) * (y < 1.25) + line_at(x - 0.128 + 0.10 * np.maximum(1.33 - y, 0), 0.0013) * (y > 1.285) + line_at(y - 1.355 + 0.10 * x, 0.0012) * (z < -0.02) * (arm < 0.4)
        cuff = (arm > 0.6) * (line_at(y - low - 0.032, 0.0014) + 0.6 * line_at(y - low - 0.006, 0.0010)); q = mix(q, BLUE * 0.55, np.clip(seams, 0, 1) * 0.65); q = mix(q, BLUE * 0.45, np.clip(cuff, 0, 1) * 0.8)
        return mix(q, BLUE * 0.66, step(0.02, -0.02, N[:, 1] + 0.35) * 0.4 + step(1.0, 0.955, y) * (arm < 0.3) * 0.4)
    def bump(P, N, more):
        x, y, z = X(P), P[:, 1], P[:, 2]; arm = more["arm"]; pull = noise(P * V(0.8, 3.0, 0.8), 0.11, 4) * step(1.17, 1.02, y) * (arm < 0.3) + noise(P * V(1.0, 2.4, 1.0), 0.09, 6) * step(0.1, 0.6, arm) * 0.8
        return pull * 0.0016 - 0.0010 * line_at(x - 0.058 - 0.10 * np.maximum(y - 1.10, 0), 0.0018) * (arm < 0.3) * (y < 1.235)
    return garment("linen_shirt", c, paint, bump, bits)


def creases(P):
    """The folds that legs make in trousers: behind and in front of the knee, at the ankle and at the hip."""
    x, y, z = X(P), P[:, 1], P[:, 2]; w = noise(P, 0.05, 3) * 0.010; k = sum(line_at(y - q + w + 0.10 * z, 0.0048) * a for q, a in ((0.545, 0.7), (0.522, 1.0), (0.496, 1.0), (0.470, 0.7)))
    foot = sum(line_at(y - q + noise(P, 0.045, 5 + i) * 0.009, 0.0058) for i, q in enumerate((0.118, 0.142, 0.168, 0.198))); hip = sum(line_at(y - 0.875 + d - (x - 0.02) * 0.55, 0.004) * step(0.02, 0.05, x) * step(0.11, 0.07, x) * (z > 0.02) for d in (0.0, 0.020))
    return k * 1.0 + foot * 1.0 + hip * 0.8


def linen_trousers():
    c = cloth((body.P[:, 1] < 1.05) * (ARMS < 0.02) * (body.P[:, 1] > 0.05), lambda P: 0.0050 + 0.0105 * step(0.17, 0.10, P[:, 1]), None, 0.75, 0, 0, True); c.P += c.normals() * (creases(c.P) * 0.0022)[:, None]
    y = c.P[:, 1]; c = c.cut(np.minimum(1.000 - y, y - 0.097)); on = On(c); bits = []; ring = [(np.sin(a) * 0.3, 0.984, np.cos(a) * 0.3) for a in np.linspace(0, 2 * np.pi, 25)]
    ring = [on.hit(p, (-p[0], 0, -p[2]))[0] for p in ring]; bits.append(strap(on, ring, 0.0155, 0.0030, K["belt"], K["belt"], 0.0022, 3, closed=True))
    for a in (0.55, -0.55, 1.6, -1.6, np.pi):
        p, n = on.hit((np.sin(a) * 0.4, 0.984, np.cos(a) * 0.4), (-np.sin(a), 0, -np.cos(a))); bits.append(strap(on, [p + n * 0.003 + (0, h, 0) for h in (-0.022, 0, 0.022)], 0.0055, 0.0018, K["denim"], K["denim"], 0.0062, 3))
    p, n = on.front(0, 0.984); f = p + n * 0.0075
    for q in (((-0.021, -0.017), (0.021, -0.017)), ((0.021, -0.017), (0.021, 0.017)), ((0.021, 0.017), (-0.021, 0.017)), ((-0.021, 0.017), (-0.021, -0.017))):
        l = np.linspace(f + [*q[0], 0], f + [*q[1], 0], 4); l = l + (l[-1] - l[0]) / np.linalg.norm(l[-1] - l[0]) * np.linspace(-0.004, 0.004, 4)[:, None]; s = swept(l, np.tile(n, (4, 1)), np.full(4, 0.0048), np.full(4, 0.0030), 8, sharp=0.6); bits.append(piece(s, on, K["bronze"], np.column_stack([np.tile(np.arange(8) / 8, 4), s.more["along"]]), K["bronze"]))
    s = swept(np.linspace(f + [-0.018, 0, 0.002], f + [0.022, 0, 0.002], 4), np.tile(n, (4, 1)), np.full(4, 0.0024), np.full(4, 0.0022), 6); bits.append(piece(s, on, K["bronze"], np.column_stack([np.tile(np.arange(6) / 6, 4), s.more["along"]]), K["bronze"]))
    for s in (-1, 1):
        a, b = s * 0.030, s * 0.088; bits.append(patch(on, [(a, 0.850), (b, 0.850), (b, 0.922), (a, 0.916)], K["denim"], K["denim"], 0.0026, 10, True, lambda u, v: (0, -0.010 * (1 - abs(u - 0.5) * 2) * (1 - v))))
    def paint(P, N, more):
        x, y, z = X(P), P[:, 1], P[:, 2]; q = DENIM * (1 + noise(P, 0.007, 21)[:, None] * 0.10 + noise(P, 0.03, 2)[:, None] * 0.05); fade = np.exp(-((y - 0.72) / 0.12) ** 2) * step(0.15, 0.75, N[:, 2]) * 0.55 + np.exp(-((y - 0.49) / 0.05) ** 2) * step(0.2, 0.8, N[:, 2]) * 0.42 + np.exp(-((y - 0.87) / 0.05) ** 2) * step(-0.3, -0.9, N[:, 2]) * 0.30 + np.exp(-((y - 0.30) / 0.10) ** 2) * step(0.2, 0.9, N[:, 2]) * 0.12
        q = mix(q, V(0.285, 0.355, 0.420), fade * (0.85 + 0.15 * noise(P, 0.02, 5))); cr = creases(P); q = mix(q, DENIM * 0.55, np.clip(cr, 0, 1) * 0.35)
        dash = 0.75 + 0.25 * np.sign(np.sin(y * 6.28 / 0.006)); side_ = line_at(z - 0.012 + 0.02 * (y < 0.5), 0.0016) * (np.abs(N[:, 0]) > 0.75) * (x > 0.06); q = mix(q, DENIM * 0.45, side_ * 0.8)
        pocket = line_at(np.hypot((x - 0.108) / 0.055, (y - 0.985) / 0.062) - 1, 0.022) * (z > 0.0) * (x < 0.112) * (y < 0.975); fly = line_at(np.where(y > 0.915, P[:, 0] - 0.016, np.hypot(P[:, 0] + 0.002, y - 0.915) - 0.018), 0.0010) * (P[:, 0] > -0.002) * (y > 0.892) * (y < 0.975) * (z > 0.03)
        q = mix(q, DENIM * 0.4, line_at(P[:, 0] + 0.001, 0.0010) * (y > 0.85) * (y < 0.975) * 0.8); hem = line_at(y - 0.109, 0.0010); return mix(q, TAN * 0.85, np.clip(pocket + fly + hem + line_at(y - 0.966, 0.0009) * 0.6, 0, 1) * dash * 0.75)
    return garment("linen_trousers", c, paint, lambda P, N, more: creases(P) * 0.0022 + noise(P, 0.007, 21) * 0.00010 + noise(P * V(1, 0.45, 1), 0.04, 9) * 0.0006, bits)


def footwear(name, high, fat, kind, sole, fluffy=False):
    out = []
    for s in (-1, 1):
        a = shoe(s, high, fat, kind, sole); on = On(a[0]); out += a
        out += laced(on, s, 5) if not fluffy else []
        if fluffy:
            t = np.linspace(0, 2 * np.pi, 28, endpoint=False)
            for h, k in ((high - 0.006, 3), (0.125, 2)):
                ring = np.array([on.hit((s * 0.097 + np.sin(b) * 0.2, h, -0.014 + np.cos(b) * 0.2), (-np.sin(b), 0, -np.cos(b)))[0] for b in t]); N = np.column_stack([np.sin(t), t * 0, np.cos(t)])
                if k == 3:
                    out += fur(ring, N, on, (0, -0.8, 0), 0.034, 3, 0.015, 0.0130, "fur", True, 7, 0.009)
            for h in (0.135, 0.175, 0.215):
                pts = [on.hit((s * 0.097 + np.sin(b) * 0.2, h + 0.012 * np.cos(b * 1.0), -0.014 + np.cos(b) * 0.2), (-np.sin(b), 0, -np.cos(b)))[0] for b in np.linspace(0, 2 * np.pi, 17)]; out.append(strap(on, pts, 0.0050, 0.0026, K["hide"], K["belt"], 0.0015, 2, closed=True))
    return garment(name, None, None, None, out)


def ragged(P, seed, deep):
    """An uneven torn edge."""
    a = np.arctan2(P[:, 0] - np.sign(P[:, 0]) * 0.09 * (np.abs(P[:, 0]) > 0.0), P[:, 2]); return deep * (0.55 * np.sin(a * 5 + seed) + 0.45 * np.abs(np.sin(a * 8.5 + seed * 2.1 + np.sign(P[:, 0]))) + 0.35 * np.sin(a * 23 + seed))


def undershirt():
    c = cloth((body.P[:, 1] > 0.84) * (body.P[:, 1] < 1.44) * ((ARMS < 0.02) | (body.P[:, 1] > SHOULDER - 0.16)), lambda P: 0.0070 + 0.004 * step(1.06, 0.96, P[:, 1]) * (ARMS < 0.5), None, 0.95, 0, 14); c.P += c.normals() * (noise(c.P * V(1, 0.6, 1), 0.10, 3) * 0.0022)[:, None]
    x, y, z = X(c.P), c.P[:, 1], c.P[:, 2]; arm = c.more["arm"]
    c = c.cut(np.minimum.reduce([np.where(arm > 0.5, y - (SHOULDER - 0.105) - ragged(c.P, 1, 0.009), y - 0.905 - ragged(c.P, 2, 0.013)), 1.400 - y - 0.30 * np.maximum(z, 0) - 0.4 * np.maximum(0.045 - x, 0) * (z > 0)])); on = On(c); bits = []
    bits.append(patch(on, [(-0.075, 1.015), (-0.028, 1.022), (-0.031, 1.070), (-0.079, 1.063)], K["rag"], K["rag"], 0.0020)); bits.append(patch(on, [(0.036, 1.245), (0.076, 1.238), (0.079, 1.282), (0.040, 1.288)], K["tee"], K["tee"], 0.0020)); bits.append(patch(on, [(0.02, 1.16), (0.075, 1.17), (0.07, 1.225), (0.018, 1.215)], K["rag"], K["rag"], 0.0020, back=True))
    def paint(P, N, more):
        x, y, z = X(P), P[:, 1], P[:, 2]; q = TEE * (1 + weave(P, 0.0100)[:, None] * 0.07 + noise(P, 0.05, 1)[:, None] * 0.07); q = mix(q, V(0.42, 0.34, 0.25), step(0.30, 0.95, noise(P, 0.075, 8)) * 0.42 + step(0.97, 0.90, y) * 0.35)
        tear = sum(line_at((P[:, 0] - a) + (y - b) * k, 0.0011) * step(l, l * 0.5, np.abs(y - b)) * (z * f > 0) for a, b, k, l, f in ((0.055, 1.05, 0.9, 0.020, 1), (-0.050, 1.17, -0.7, 0.016, 1), (-0.04, 1.10, 0.6, 0.022, -1))); q = mix(q, V(0.20, 0.15, 0.11), np.clip(tear, 0, 1) * 0.85)
        darn = sum((np.abs((P[:, 0] - a) + (y - b) * k) < 0.0055) * (np.sin((y - b) * 6.28 / 0.0065) > 0.55) * (np.abs(y - b) < l) * (z * f > 0) for a, b, k, l, f in ((0.055, 1.05, 0.9, 0.018, 1), (-0.050, 1.17, -0.7, 0.014, 1), (-0.04, 1.10, 0.6, 0.020, -1))); return mix(q, V(0.30, 0.22, 0.16), np.clip(darn, 0, 1) * 0.8)
    return garment("undershirt", c, paint, lambda P, N, more: noise(P * V(1.0, 0.7, 1.0), 0.06, 4) * 0.0016 + weave(P, 0.0100) * 0.00022, bits, 0.95)


def shorts():
    c = cloth((body.P[:, 1] < 1.05) * (ARMS < 0.02) * (body.P[:, 1] > 0.58), lambda P: 0.0050 + 0.010 * step(0.90, 0.70, P[:, 1]), None, 0.95, 0, 10, True); y = c.P[:, 1]; c.P += c.normals() * (noise(c.P * V(1, 0.6, 1), 0.08, 5) * 0.0022)[:, None]; c = c.cut(np.minimum(0.99 - y, y - 0.690 - ragged(c.P, 3, 0.014))); on = On(c); bits = []
    ring = [on.hit((np.sin(a) * 0.3, 0.972, np.cos(a) * 0.3), (-np.sin(a), 0, -np.cos(a)))[0] for a in np.linspace(0, 2 * np.pi, 25)]; bits.append(strap(on, ring, 0.0055, 0.0050, K["rope"], K["rope"], 0.003, 3, closed=True)); bits.append(patch(on, [(0.060, 0.745), (0.108, 0.752), (0.106, 0.808), (0.058, 0.800)], K["rag"], K["rag"], 0.0020)); bits.append(patch(on, [(-0.10, 0.83), (-0.05, 0.825), (-0.05, 0.885), (-0.10, 0.88)], K["tee"], K["tee"], 0.0020, back=True))
    def paint(P, N, more):
        y = P[:, 1]; q = RAG * (1 + weave(P, 0.0110)[:, None] * 0.09 + noise(P, 0.05, 1)[:, None] * 0.10); q = mix(q, V(0.55, 0.47, 0.37), step(0.35, 1.0, noise(P, 0.06, 2)) * 0.35); return mix(q, V(0.20, 0.16, 0.12), step(0.76, 0.69, y) * 0.35 + line_at(P[:, 0], 0.0011) * (y > 0.84) * 0.7 + line_at(P[:, 2] - 0.01, 0.0013) * (np.abs(N[:, 0]) > 0.75) * 0.6)
    return garment("shorts", c, paint, lambda P, N, more: noise(P * V(1, 0.7, 1), 0.05, 4) * 0.0016 + weave(P, 0.0110) * 0.00025, bits, 0.95)


def suede(P, N, base_, seed):
    grain = noise(P, 0.0045, 11) * 0.5 + noise(P, 0.010, 12) * 0.5; q = base_ * (1 + grain[:, None] * 0.10 + noise(P, 0.09, seed)[:, None] * 0.12); return mix(q, base_ * 1.35, step(0.4, 1.1, noise(P, 0.05, seed + 1)) * 0.25)


def leather_jacket():
    c = cloth((body.P[:, 1] > 0.80) * (body.P[:, 1] < 1.45) * ((ARMS < 0.5) | (body.P[:, 1] > SHOULDER - 0.50)) * (HAND < 0.6), lambda P: 0.0150 + (0.004 * step(1.04, 0.90, P[:, 1]) + 0.008 * np.exp(-((P[:, 1] - 0.985) / 0.035) ** 2)) * (ARMS < 0.5), None, 0.95, 0, 12); c.P += c.normals() * (noise(c.P * V(1, 1.8, 1), 0.10, 3) * 0.0026)[:, None]
    x, y, z = X(c.P), c.P[:, 1], c.P[:, 2]; arm = c.more["arm"]; c = c.cut(np.minimum(np.where(arm > 0.5, y - (SHOULDER - 0.462), y - 0.865), 1.400 - y - 0.25 * np.maximum(z, 0))); on = On(c); bits = []
    for P, N, B in rims_of(c):
        mid = P.mean(0); neck = mid[1] > 1.3; hem = mid[1] < 1.0 and abs(mid[0]) < 0.05; N = N * V(1, 0.4, 1)
        if neck:
            bits += fur(P, N, on, (0, 0.10, 0), 0.036, 5, 0.024, 0.0130, "fur", True, 3, 0.018, lambda p: p[2] < -0.02 and abs(p[0]) < 0.085, B)
        else:
            bits += fur(P + [0, 0.008, 0], N, on, (0, -0.8, 0), 0.034 if hem else 0.024, 3, 0.017 if hem else 0.015, 0.0130, "fur", True, 4, 0.010, None, B)
    line = np.array([on.front(0.004, y)[0] for y in np.linspace(1.335, 0.885, 26)]); N = np.tile([0.0, 0.0, 1.0], (26, 1)); bits += fur(line, N, on, (0, -0.45, 0.1), 0.026, 3, 0.012, 0.0130, "fur", False, 5, 0.007)
    for y in (1.255, 1.155, 1.055, 0.955):
        pts = [on.front(x, y + 0.0015)[0] + [0, 0, 0.014 * np.exp(-(x / 0.02) ** 2)] for x in np.linspace(-0.040, 0.040, 7)]; s = swept(curve(pts, 3), np.tile([0.0, 0, 1], (19, 1)), np.full(19, 0.0042), np.full(19, 0.0026), 6); bits.append(piece(s, on, K["belt"], np.column_stack([np.tile(np.arange(6) / 6, 19), s.more["along"]]), K["belt"]))
        p = on.front(0.012, y)[0] + [0, 0, 0.024]; s = swept([p + [0, h, 0] for h in (-0.019, -0.016, 0, 0.016, 0.019)], np.tile([0.0, 0, 1], (5, 1)), [0.002, 0.0055, 0.0068, 0.0055, 0.002], [0.002, 0.0055, 0.0068, 0.0055, 0.002], 8); bits.append(piece(s, on, K["wood"], np.column_stack([np.tile(np.arange(8) / 8, 5), s.more["along"]]), K["wood"]))
    for s in (-1, 1):
        a, b = s * 0.045, s * 0.108; bits.append(patch(on, [(a, 0.925), (b, 0.930), (b, 0.995), (a, 0.990)], K["hide"], K["hide"], 0.0036)); pts = [on.front(a + (b - a) * t, 0.996)[0] for t in np.linspace(0, 1, 6)]; bits += fur(np.array(pts), np.tile([0.0, 0, 1], (6, 1)), on, (0, -0.8, 0), 0.016, 2, 0.007, 0.0130, "fur", False, 8, 0.004)
    def paint(P, N, more):
        y = P[:, 1]; arm = more["arm"]; q = suede(P, N, HIDE, 1); s = line_at(np.abs(P[:, 0]) - 0.136 + 0.10 * np.maximum(1.33 - y, 0), 0.0017) * (y > 1.275) + line_at(P[:, 2] + 0.004, 0.0016) * (np.abs(N[:, 0]) > 0.6) + line_at(y - 1.29, 0.0016) * (P[:, 2] < 0) * (arm < 0.4); return mix(q, HIDE * 0.42, np.clip(s, 0, 1) * 0.8)
    return garment("leather_jacket", c, paint, lambda P, N, more: noise(P * V(1, 1.7, 1), 0.06, 4) * 0.0028 + noise(P, 0.0045, 11) * 0.00018, bits, 0.92)


def leather_trousers():
    c = cloth((body.P[:, 1] < 1.05) * (ARMS < 0.02) * (body.P[:, 1] > 0.06), 0.0130, None, 0.85, 0, 4, True); c.P += c.normals() * (creases(c.P) * 0.0030)[:, None]; y = c.P[:, 1]; c = c.cut(np.minimum(1.000 - y, y - 0.115)); on = On(c); bits = []
    ring = [on.hit((np.sin(a) * 0.3, 0.984, np.cos(a) * 0.3), (-np.sin(a), 0, -np.cos(a)))[0] for a in np.linspace(0, 2 * np.pi, 25)]; bits.append(strap(on, ring, 0.0150, 0.0032, K["belt"], K["belt"], 0.0022, 3, closed=True))
    for s in (-1, 1):
        a, b = s * 0.052, s * 0.132; bits.append(patch(on, [(a, 0.455), (b, 0.455), (b, 0.570), (a, 0.570)], K["hide"], K["hide"], 0.0040, 10, edge=lambda u, v: (0, 0.010 * np.sin(u * np.pi) * (v * 2 - 1))))
    return garment("leather_trousers", c, lambda P, N, more: mix(suede(P, N, HIDE * 0.80, 5), HIDE * 0.35, np.clip(creases(P), 0, 1) * 0.35), lambda P, N, more: creases(P) * 0.0026 + noise(P, 0.0045, 11) * 0.00018, bits, 0.92)


# ---- her own body, in the parts that different clothes leave bare
def skin_colour(P, N, more):
    c = SKIN * (1 + noise(P, 0.004, 3) * 0.008 + noise(P, 0.02, 5) * 0.010)[:, None]; rosy = V(0.90, 0.50, 0.42); arm = np.abs(P[:, 0]) > 0.105; y = P[:, 1] - SHOULDER
    c = mix(c, rosy, np.exp(-((P[:, 1] - 0.505) / 0.035) ** 2) * (P[:, 2] > 0.01) * 0.18 + np.exp(-((y + 0.26) / 0.020) ** 2) * (P[:, 2] < -0.025) * arm * 0.18)
    shade = more["ao"][:, None]; return c * (shade + (1 - shade) * V(0.62, 0.38, 0.30))


def hand_colour(P, N, more):
    q = P * V(1, 1, 1) - V(0, SHOULDER, -0.004); x = np.abs(P[:, 0]) - ARM; y, z = q[:, 1], q[:, 2]; c = skin_colour(P, N, more); rosy = V(0.90, 0.48, 0.40); c = mix(c, rosy, step(-0.60, -0.655, y) * 0.28 + np.exp(-((y + 0.574) / 0.009) ** 2) * (x > 0.004) * 0.22 + np.exp(-((y + 0.609) / 0.006) ** 2) * (x > 0.002) * 0.16)
    nail = np.zeros(len(P))
    for fz, _, tip in FINGERS:
        nail = np.maximum(nail, step(1.12, 0.88, np.sqrt(((z - fz * 1.08) / 0.0046) ** 2 + ((y - tip - 0.0075) / 0.0066) ** 2)) * (N[:, 0] * np.sign(P[:, 0]) > 0.35))
    return mix(c, V(0.94, 0.72, 0.64), nail * 0.75)


def foot_colour(P, N, more):
    c = skin_colour(P, N, more); c = mix(c, V(0.90, 0.48, 0.40), step(0.10, 0.135, P[:, 2]) * 0.22 + step(-0.2, -0.8, N[:, 1]) * 0.25); nail = np.zeros(len(P)); x = np.abs(P[:, 0])
    for a, b, r in ((0.0790, 0.137, 0.0118), (0.0975, 0.138, 0.0086), (0.1110, 0.130, 0.0080), (0.1225, 0.120, 0.0074), (0.1325, 0.107, 0.0068)):
        nail = np.maximum(nail, step(1.1, 0.85, np.sqrt(((x - a) / (r * 0.62)) ** 2 + ((P[:, 2] - b - r * 0.35) / (r * 0.62)) ** 2)) * (N[:, 1] > 0.2))
    return mix(c, V(0.95, 0.74, 0.66), nail * 0.75)


_skin = {}


def bare(name, keep, low=False):
    """Some of her body's own skin. keep: a yes or no for every face."""
    if low not in _skin:
        body.uv = body.bottoms if low else body.tops; _skin[low] = stuff("skin_low" if low else "skin", painted("skin_low" if low else "skin", body, 1024, skin_colour, None, BODY_N), 0.55)
    body.uv = body.bottoms if low else body.tops; body.more["n"] = BODY_N; s = body.only(keep); del body.more["n"]; n = s.more.pop("n")
    if name == "arms":  # they end inside the sleeves: a little thinner there, and moving with the arm alone
        k = 0.22 * step(SHOULDER - 0.135, SHOULDER - 0.100, s.P[:, 1]); s.P[:, 0] += (np.sign(s.P[:, 0]) * ARM - s.P[:, 0]) * k; s.P[:, 2] += (-0.012 - s.P[:, 2]) * k; return built(name, s, _skin[low], weights(s.P, np.ones(len(s.P))), n)
    return built(name, s, _skin[low], bodied(s), n)


def lid_weight(P):
    """Her upper eyelids turn with the "lids" bone to blink."""
    u, v, r, z = eye_angles(P); return step(1.32, 1.08, r / BALL) * step(-0.02, 0.10, v) * step(1.15, 0.72, v) * step(1.25, 0.95, np.abs(u)) * step(0.0005, 0.0060, under_brow(P)) * (z > 0)


def hair_weights(P):
    y = P[:, 1]; sway = 1 - 0.75 * step(-0.045, 0.02, P[:, 2]); a = step(1.545, 1.47, y) * sway; b = step(1.46, 1.36, y); return {"head": 1 - a, "tail1": a * (1 - b), "tail2": a * b}


def her():
    y, a = MID_Y, MID_ARM; obs = [bare("neck", (a < 0.20) & (y < 1.412) & ((y > 1.345) | (y > 1.235) & (np.abs(MID_X) < 0.062) & (MID_Z > 0)))]
    s, N, f = make_head(lambda P: whole(P + V(0, CHIN, 0))); paint = lambda P, N, more: face_colour(more["local"], N, more); s.P = s.P + V(0, CHIN, 0); w = weights(s.P); lid = lid_weight(s.more["local"]); w["head"] = np.where(s.P[:, 1] > 1.455, 1, w["head"]) * (1 - lid); w["lids"] = lid
    obs.append(built("face", s, stuff("face", painted("face", s, 2048, paint, None, N), 0.50), w, N))
    e = joined([eyeball(-1), eyeball(1)]); obs.append(built("eyes", e, stuff("eyes", painted("eyes", e, 512, eye_colour), 0.20), {"head": np.ones(len(e.P))}))
    h, N = make_hair(f); obs.append(built("hair", h, stuff("hair", painted("hair", h, 1024, hair_colour, hair_bump, N), 0.68), hair_weights(h.P), N))
    h, N = make_hands(); obs.append(built("hands", h, stuff("hands", painted("hands", h, 1024, hand_colour, None, N), 0.52), weights(h.P, np.ones(len(h.P)), h.more["thumb"]), N)); return as_one("her", obs)


def feet():
    s, N = make_feet(); return built("feet", s, stuff("feet", painted("feet", s, 512, foot_colour, None, N), 0.55), weights(s.P), N)


def straps(name, off):
    c = cloth((body.P[:, 1] > 0.98) * (body.P[:, 1] < 1.44) * (ARMS < 0.6), off, None, 0.9, 0, 4); on = On(c); bits = []
    for s in (-1, 1):
        way = [(0.050, 1.10, -0.10), (0.048, 1.22, -0.12), (0.052, 1.33, -0.10), (0.064, 1.42, -0.02), (0.070, 1.36, 0.09), (0.074, 1.27, 0.16), (0.092, 1.18, 0.14), (0.120, 1.11, 0.05), (0.100, 1.08, -0.05), (0.050, 1.08, -0.10)]
        bits.append(strap(on, [(s * x, y, z) for x, y, z in way], 0.0125, 0.0036, K["belt"], K["belt"], 0.0025, 5))
    return garment(name, None, None, None, bits)


def backpack(name, down, near):
    with bpy.data.libraries.load(os.path.join(HERE, "base", "packs.blend"), link=False) as (_, to):
        to.objects = [name]
    o = to.objects[0]; bpy.context.scene.collection.objects.link(o); o.data.transform(Matrix.Translation((0, -near, -down))); g = o.vertex_groups.new(name="chest"); g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE"); o.name = name; o.data.name = name; return o


MID_X, MID_Y, MID_Z = np.array([body.P[list(f)].mean(0) for f in body.faces]).T; MID_ARM = np.array([ARMS[list(f)].mean() for f in body.faces])


def skeleton():
    arm = bpy.data.armatures.new("bones"); ob = bpy.data.objects.new("bones", arm); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; bpy.ops.object.mode_set(mode="EDIT")
    for name, (up, (x, y, z)) in JOINTS.items():
        b = arm.edit_bones.new(name); b.head = (x, -z, y); b.tail = (x, -z, y + 0.05); b.parent = arm.edit_bones[up] if up else None
    bpy.ops.object.mode_set(mode="OBJECT"); return ob


def everything(only=()):
    parts = {"her": her, "arms": lambda: bare("arms", (MID_ARM > 0.5) & (MID_Y < SHOULDER - 0.095) & (MID_Y >= WRIST - 0.004)), "legs": lambda: bare("legs", (MID_ARM < 0.02) & (MID_Y < 0.80) & (MID_Y >= 0.100), True), "feet": feet,
             "undershirt": undershirt, "shorts": shorts, "linen_shirt": linen_shirt, "linen_trousers": linen_trousers, "linen_shoes": lambda: footwear("linen_shoes", 0.105, 0.0, "shoe", "sole"),
             "leather_jacket": leather_jacket, "leather_trousers": leather_trousers, "leather_boots": lambda: footwear("leather_boots", 0.265, 0.007, "boot", "bootsole", True),
             "straps": lambda: straps("straps", 0.011), "thick_straps": lambda: straps("thick_straps", 0.024), "small_backpack": lambda: backpack("small_backpack", 0.0, 0.040), "linen_backpack": lambda: backpack("linen_backpack", 0.035, 0.026), "leather_backpack": lambda: backpack("leather_backpack", 0.085, 0.026)}
    obs = [f() for n, f in parts.items() if not only or n in only]; sk = skeleton()
    for o in obs:
        o.parent = sk; m = o.modifiers.new("bones", "ARMATURE"); m.object = sk; o.data.calc_loop_triangles(); print(o.name, len(o.data.loop_triangles), "triangles")
    return obs


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    everything(args[1:]); bpy.ops.export_scene.gltf(filepath=os.path.abspath(args[0] if args else OUT_FILE), export_format="GLB", export_yup=True, export_animations=False, export_image_format="JPEG", export_jpeg_quality=90)
