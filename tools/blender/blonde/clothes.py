"""The blonde camper with every set of clothes as pieces of their own: worn-out (level 1), linen (level 2, the outfit from her picture,
cut out of her.blend's one mesh) and leather (level 3).
Run in this order:
  blender -b -P split.py   -- <her.blend> <parts.npz>
  blender -b --factory-startup -P ../make_packs.py -- <packs.blend>
  blender -b -P clothes.py -- <her.blend> <parts.npz> <out.blend> <out.glb> <packs.blend>
Without the last one she keeps her.blend's old backpacks, which the game no longer knows how to hang things from."""
import bpy, sys, os
if __name__ == "__main__":
    ARGS = [os.path.abspath(p) for p in sys.argv[sys.argv.index("--") + 1:]]; bpy.ops.wm.open_mainfile(filepath=ARGS[0])
    for o in list(bpy.data.objects):  # keep the bones, the backpacks and the straps
        if o.type == "MESH" and not o.name.endswith("_backpack"):
            bpy.data.objects.remove(o)
    for m in bpy.data.materials:
        if m.name in ("body", "face", "arms", "hands"): m.use_fake_user = True
    bpy.data.materials["bits"].name = "old_bits"
    for i in ("bits", "bits_bumps"): bpy.data.images[i].name = "old_" + i
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blonde_body as bb
import make_woman as mw
from make_woman import *
import straight
from mathutils import Vector
SKIN = bb.SKIN; mw.SKIN = SKIN; ARM = bb.ARM
# ---- the colours
SAGE = V(0.585, 0.665, 0.565); KHAKI = V(0.560, 0.465, 0.350); CARAMEL = V(0.665, 0.435, 0.245); COCOA = V(0.385, 0.250, 0.165); CREAM = V(0.985, 0.915, 0.790); RUST = V(0.600, 0.330, 0.225)
mw.TEE = SAGE; mw.RAG = KHAKI; mw.HIDE = CARAMEL; mw.CREAM = CREAM
_pics = mw.bits_pictures


def bits_pictures(size=1536):
    pics = _pics(size); im = pics[0]; px = np.empty(size * size * 4, np.float32); im.pixels.foreach_get(px); px = px.reshape(size, size, 4); c = size // CELLS
    def tint(kind, col, was):
        i = K[kind]; y, x = i // CELLS * c, i % CELLS * c; px[y:y + c, x:x + c, :3] = np.clip(px[y:y + c, x:x + c, :3] / np.maximum(was, 0.01) * col, 0, 1)
    tint("boot", COCOA * 1.12, CARAMEL * 0.80); tint("belt", COCOA * 0.92, mw.BELT); tint("rag", RUST, V(0.45, 0.27, 0.20)); tint("denim", COCOA * 1.22, mw.DENIM * 1.05); tint("shirt", V(0.80, 0.62, 0.32), mw.BLUE); i = K["denim"]; y, x = i // CELLS * c, i % CELLS * c; px[y:y + c, x:x + c, :3] = np.minimum(px[y:y + c, x:x + c, :3], V(0.66, 0.50, 0.33))
    im.pixels.foreach_set(px.ravel()); im.pack(); return pics


mw.bits_pictures = bits_pictures
B2G = lambda P: np.column_stack([P[:, 0], P[:, 2], -P[:, 1]]).astype(np.float32)


# ---- what is cut out of the one mesh she came as
def came_with(z, which, mats):
    """One kind of thing out of her.blend's mesh: 0 her, 1 shirt, 2 trousers, 3 shoes."""
    names = [str(g) for g in z["groups"]]; order = [names.index(b) if b in names else -1 for b in BONES]; W = np.column_stack([z["W"][:, i] if i >= 0 else np.zeros(len(z["P"])) for i in order]).astype(np.float32)
    k = np.isin(z["mi"], mats); T = z["T"][k]; lv = z["lv"]; N = np.zeros((len(z["P"]), 3), np.float32); np.add.at(N, lv, z["nl"]); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    s = Shape(B2G(z["P"]), lv[T], z["uv"][T].reshape(-1, 2), {"bones": W, "n": B2G(N)})
    if which is not None:
        u = z["u"]; rest = np.delete(u, which, 1).max(1); s = s.cut(u[:, which] - rest)
    return s


def filled(s, most=60):
    """Closes the small holes in a piece, in the colour round them."""
    st = s.starts(); at = {}; uv = {}
    for k, f in enumerate(s.faces):
        for i, v in enumerate(f): at[(v, f[(i + 1) % len(f)])] = 1; uv[v] = s.uv[st[k] + i]
    nxt = {}
    for a, b in at:
        if (b, a) not in at: nxt.setdefault(b, []).append(a)
    P = list(s.P); F = list(s.faces); U = [s.uv]; more = {k: list(v) for k, v in s.more.items()}; done = set(); n = 0
    for v0 in list(nxt):
        if v0 in done: continue
        ring = [v0]; done.add(v0)
        while True:
            q = [b for b in nxt.get(ring[-1], []) if b not in done]
            if not q: break
            ring.append(q[0]); done.add(q[0])
        if 3 <= len(ring) <= most and ring[0] in nxt.get(ring[-1], []):
            c = len(P); P.append(np.mean([s.P[i] for i in ring], 0)); n += 1
            for k in more: more[k].append(np.mean([s.more[k][i] for i in ring], 0))
            for i in range(len(ring)): F.append((ring[i], ring[(i + 1) % len(ring)], c)); U.append(np.array([uv[ring[0]]] * 3, np.float32))
    print("MADE filled", n); return Shape(np.array(P), F, np.concatenate(U), {k: np.array(v, np.float32) for k, v in more.items()})


def tidied(s, at=(-0.152, 1.283, -0.089), reach=0.045):
    """The back of her right sleeve, where the ponytail was stuck to the shirt: cut out and closed again, smooth and blue."""
    d = np.linalg.norm(s.P - V(*at), axis=1); L = s.loops(); st = s.starts(); im = next(i for i in bpy.data.images if "body_color" in i.name + i.filepath); px = np.empty(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(px); px = px.reshape(im.size[1], im.size[0], 4)
    def seen(uv): return px[(uv[:, 1] * im.size[1]).astype(int) % im.size[1], (uv[:, 0] * im.size[0]).astype(int) % im.size[0], :3]
    near = np.nonzero((d[L] > reach * 1.1) & (d[L] < reach * 1.5) & (s.P[L, 0] < -0.150))[0]; C = seen(s.uv[near]); blue = C[:, 2] > C[:, 0] + 0.25; near = near[blue]; C = C[blue]; usual = np.median(C, 0); all_ = np.nonzero(np.abs(seen(s.uv) - usual).sum(1) < 0.04)[0]; around = np.array([seen(s.uv[all_] + V(i, j) / im.size[0]) for i in range(-24, 25, 6) for j in range(-24, 25, 6)]); clean = s.uv[all_[np.argmin(np.abs(around - usual).sum(2).max(0))]].copy(); print("MADE patch colour", usual)
    gone = np.array([d[list(f)].min() < reach for f in s.faces]); F = [f for f, g in zip(s.faces, gone) if not g]; U = s.uv[np.repeat(~gone, np.diff(st))]
    fix = Shape(s.P, F, U, dict(s.more)); at_ = {(f[i], f[(i + 1) % len(f)]) for f in F for i in range(len(f))}; nxt = {b: a for a, b in at_ if (b, a) not in at_ and d[a] < reach * 1.8 and d[b] < reach * 1.8}
    P = list(s.P); more = {k: list(v) for k, v in s.more.items()}; new = []; made = []; left = set(nxt)
    while left:
        ring = [left.pop()]
        while nxt.get(ring[-1]) in left: ring.append(nxt[ring[-1]]); left.discard(ring[-1])
        if len(ring) < 3 or nxt.get(ring[-1]) != ring[0]: continue
        print("MADE patch", len(ring)); mid = {k: np.mean([more[k][i] for i in ring], 0) for k in more}; c = np.mean([P[i] for i in ring], 0); last = ring
        for t in (0.8, 0.6, 0.4, 0.2):
            row = []
            for i in ring:
                row.append(len(P)); P.append(c + (P[i] - c) * t)
                for k in more: more[k].append(mid[k] + (np.asarray(more[k][i]) - mid[k]) * t)
            for q in range(len(ring)):
                r = (q + 1) % len(ring); new += [(last[q], last[r], row[r]), (last[q], row[r], row[q])]
            last = row; made += row
        P.append(c); made.append(len(P) - 1)
        for k in more: more[k].append(mid[k])
        new += [(last[q], last[(q + 1) % len(ring)], len(P) - 1) for q in range(len(ring))]
    out = Shape(np.array(P), F + new, np.concatenate([U, np.tile(clean, (3 * len(new), 1))]).astype(np.float32), {k: np.array(v, np.float32) for k, v in more.items()})
    d = np.linalg.norm(out.P - V(*at), axis=1); e = out.edges(); count = np.maximum(np.bincount(e.ravel(), minlength=len(d)), 1)[:, None]; w = np.clip((reach * 1.22 - d) / (reach * 0.3), 0, 1)[:, None] * 0.5; N = out.more["n"].astype(float); w[made] = 1
    def mean(q): t = np.zeros_like(q); np.add.at(t, e[:, 0], q[e[:, 1]]); np.add.at(t, e[:, 1], q[e[:, 0]]); return t / count
    for _ in range(150): out.P = out.P + w * (mean(out.P) - out.P); N += w * (mean(N) - N)
    out.more["n"] = (N / np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]).astype(np.float32); st = out.starts()
    for k, f in enumerate(out.faces):  # and no face there that runs from one part of the picture to another
        if d[list(f)].min() < reach * 1.6:
            u = out.uv[st[k]:st[k + 1]]; u = np.concatenate([u, (u + np.roll(u, 1, 0)) / 2, u.mean(0)[None]]); q = np.concatenate([seen(u + V(i, j) / im.size[0]) for i in (-8, 0, 8) for j in (-8, 0, 8)])
            if np.ptp(out.uv[st[k]:st[k + 1]], 0).max() > 0.03 or (q[:, 2] < q[:, 0] + 0.25).any(): out.uv[st[k]:st[k + 1]] = clean
    return out


def outside(s, other, gap, axis=lambda y: (0.0, 0.0), where=None, soft=6, reach=0.35, inward=False):
    """Pushes a piece of clothing out until it lies over another one."""
    t = BVHTree.FromPolygons([tuple(map(float, p)) for p in other.P], other.faces); need = np.zeros(len(s.P), np.float32); D = np.zeros_like(s.P)
    for i, p in enumerate(s.P):
        if where is not None and not where[i]:
            continue
        cx, cz = axis(p); d = np.array([p[0] - cx, 0, p[2] - cz]); r = np.linalg.norm(d); d /= max(r, 1e-6); D[i] = d
        hit = t.ray_cast(Vector((cx + d[0] * reach, float(p[1]), cz + d[2] * reach)), Vector(tuple(-d)), reach)[0]
        if hit is not None:
            far = np.hypot(hit[0] - cx, hit[2] - cz); need[i] = max(r - far + gap, 0) if inward else max(far + gap - r, 0)
    need = need * (1 if where is None else np.asarray(where, np.float32)); wide = need.copy(); e = s.edges()
    for _ in range(soft):
        q = wide.copy(); np.maximum.at(q, e[:, 0], wide[e[:, 1]] * 0.85); np.maximum.at(q, e[:, 1], wide[e[:, 0]] * 0.85); wide = q
    wide = np.maximum(s.smoothed(wide, 4), need); s.P = s.P + D * wide[:, None] * (-1 if inward else 1); return s


DRAFT = 2 if os.environ.get("DRAFT") else 1  # smaller pictures, for a quick look


def laid(s):
    """Lays the cloth out flat on its picture, with no overlaps."""
    me = bpy.data.meshes.new("t"); me.from_pydata(s.P.tolist(), [], s.faces); me.uv_layers.new(name="UVMap"); o = bpy.data.objects.new("t", me); bpy.context.scene.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.006, area_weight=0.6); bpy.ops.object.mode_set(mode="OBJECT")
    u = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", u); s.uv = u.reshape(-1, 2).clip(0.001, 0.999); bpy.data.objects.remove(o); return s


def garment(name, cloth_, paint, bump, pieces, rough=0.85, size=1024, hem=True, fluff=()):
    obs = []
    if cloth_ is not None:
        whole = laid(cloth_.hemmed() if hem else cloth_); obs.append(built(name, whole, stuff(name, painted(name, whole, size // DRAFT, paint, bump), rough), bodied(whole)))
    if len(fluff):
        p = joined(fluff); obs.append(built(name + "_fleece", p, fleece_stuff(), bodied(p)))
    if pieces:
        p = joined(pieces); obs.append(built(name + "_bits", p, bits_stuff(), bodied(p), soft_fur(p)))
    return as_one(name, obs)


def hang(s, rows):
    """Cloth hangs straight past her waist instead of following it in. rows: height, half width, half depth, at least."""
    rows = np.array(sorted(rows)); y = s.P[:, 1]; hw, hd = (np.interp(y, rows[:, 0], rows[:, i]) for i in (1, 2)); k = ((np.abs(s.P[:, 0]) / hw) ** 2.5 + (np.abs(s.P[:, 2]) / hd) ** 2.5) ** 0.4
    on = (s.more["arm"] < 0.3) * step(rows[-1, 0] + 0.06, rows[-1, 0], y); f = 1 + (1 / np.clip(k, 0.3, 1) - 1) * on; s.P[:, 0] *= f; s.P[:, 2] *= f; return s


def edged(s, behind=False):
    """Turns in only the big openings, not the small holes she came with."""
    n = len(s.faces); e = s.rims(); up = {}
    def f(i):
        while up.setdefault(i, i) != i: i = up[i]
        return i
    for a, b in e: up[f(int(a))] = f(int(b))
    root = {i: f(i) for i in list(up)}; many = {}
    for q in root.values(): many[q] = many.get(q, 0) + 1
    small = {i for i, q in root.items() if many[q] < 45 or (behind and 0.9 < s.P[i, 1] < 1.1 and s.P[i, 2] < 0.02)}; h = s.hemmed(0.003, 0.009); new = []; last = False
    for k in range(n, len(h.faces), 2): new += [not (set(h.faces[k][:2]) & small)] * 2
    return h.only(np.array([True] * n + new))


def leg_axis(p):
    s = np.sign(p[0]); return s * np.interp(p[1], [0.1, 0.2, 0.3, 0.4, 0.5, 0.7], [0.0985, 0.0945, 0.089, 0.082, 0.079, 0.087]), np.interp(p[1], [0.1, 0.3, 0.5, 0.7], [-0.012, -0.014, 0.0, 0.008])


def skin_only(name, keep, low, size=1024 // DRAFT):
    key = "skin_low" if low else "skin_neck"
    if key not in mw._skin:
        body.uv = body.bottoms if low else body.tops; mw._skin[key] = stuff(key, painted(key, body, size, mw.skin_colour, None, BODY_N), 0.55)
    body.uv = body.bottoms if low else body.tops; body.more["n"] = BODY_N; s = body.only(keep); del body.more["n"]; n = s.more.pop("n"); return built(name, s, mw._skin[key], bodied(s), n)


MAT = lambda n: bpy.data.materials[n]
def taken(name, s, mat, hem=True):
    if hem: s = edged(s, name == "linen_shirt")
    return built(name, s, MAT(mat), bodied(s), s.more["n"])


TEE_SHAPE = []; JACKET = []; JEANS = []; HEAD = []; THROAT = lambda p: (0.0, -0.034)


# ---- level 1: worn out
def undershirt(under):
    """A faded T-shirt, patched and frayed."""
    S = bb.wb.SHOULDER; low = S - 0.158
    c = cloth((body.P[:, 1] > 0.80) * (body.P[:, 1] < 1.44) * ((ARMS < 0.02) | (body.P[:, 1] > S - 0.23)), lambda P: 0.0065 + 0.0075 * step(S - 0.08, S - 0.17, P[:, 1]) * (ARMS > 0.5), None, 0.95, 0, 12); c.P += c.normals() * (noise(c.P * V(1, 0.6, 1), 0.10, 3) * 0.0026)[:, None]
    c = hang(c, [(1.20, 0.128, 0.106), (1.10, 0.131, 0.107), (1.05, 0.141, 0.109), (1.00, 0.156, 0.113), (0.93, 0.172, 0.118), (0.86, 0.180, 0.122)]); c = outside(c, under, 0.0055, where=(c.P[:, 1] < 1.06) & (c.more["arm"] < 0.3))
    x, y, z = X(c.P), c.P[:, 1], c.P[:, 2]; arm = c.more["arm"]; TEE_SHAPE[:] = [c]; outside(c, HEAD[0], 0.0045, THROAT, where=(c.P[:, 1] > 1.33) & (np.abs(c.P[:, 0]) < 0.09), soft=2, reach=0.12)
    c = c.cut(np.minimum.reduce([np.where(arm > 0.5, y - low - ragged(c.P, 1, 0.007), y - 0.895 - ragged(c.P, 2, 0.012)), 1.396 - y - 0.36 * np.maximum(z + 0.030, 0)])); on = On(c); bits = []
    # the neckband, a little stretched
    for P, N, B in rims_of(c):
        if P[:, 1].mean() > 1.3:
            q = P + V(0, 0.0015, 0) + N * 0.0012; s = swept(np.concatenate([q, q[:1]]), np.concatenate([N, N[:1]]), np.full(len(q) + 1, 0.0068), np.full(len(q) + 1, 0.0034), 8, sharp=0.6); bits.append(piece(s, on, K["tee"], np.column_stack([0.25 + np.tile(np.arange(8) / 8, len(q) + 1) * 0.5, 0.3 + 0.4 * s.more["along"]]), K["tee"]))
    bits.append(patch(on, [(-0.088, 1.000), (-0.034, 1.008), (-0.037, 1.062), (-0.092, 1.054)], K["rag"], K["rag"], 0.0022)); bits.append(patch(on, [(0.040, 1.225), (0.088, 1.217), (0.091, 1.266), (0.045, 1.273)], K["belt"], K["shirt"], 0.0022))
    bits.append(patch(on, [(0.02, 1.13), (0.080, 1.14), (0.074, 1.198), (0.018, 1.19)], K["rag"], K["rag"], 0.0022, back=True)); bits[-2] = patch(on, [(0.040, 1.225), (0.088, 1.217), (0.091, 1.266), (0.045, 1.273)], K["shirt"], K["shirt"], 0.0022)
    rips = ((0.062, 1.045, 0.9, 0.019, 1), (-0.052, 1.165, -0.7, 0.016, 1), (-0.05, 1.05, 0.6, 0.021, -1))
    def paint(P, N, more):
        x, y, z = X(P), P[:, 1], P[:, 2]; arm = more["arm"]; q = SAGE * (1 + noise(P, 0.0040, 21)[:, None] * 0.030 + noise(P, 0.05, 1)[:, None] * 0.05); q = mix(q, SAGE * 1.20, step(0.1, 1.1, noise(P, 0.14, 9)) * 0.40)
        q = mix(q, V(0.40, 0.35, 0.25), step(0.5, 1.2, noise(P, 0.13, 8)) * 0.18 + step(0.985, 0.89, y) * 0.34 * (arm < 0.3) + step(low + 0.03, low, y) * (arm > 0.6) * 0.25)
        tear = sum(line_at((P[:, 0] - a) + (y - b) * k, 0.0013) * step(l, l * 0.5, np.abs(y - b)) * (z * f > 0) for a, b, k, l, f in rips); q = mix(q, V(0.20, 0.17, 0.12), np.clip(tear, 0, 1) * 0.85)
        darn = sum((np.abs((P[:, 0] - a) + (y - b) * k) < 0.0060) * (np.sin((y - b) * 6.28 / 0.0075) > 0.45) * (np.abs(y - b) < l) * (z * f > 0) for a, b, k, l, f in rips); q = mix(q, V(0.93, 0.88, 0.76), np.clip(darn, 0, 1) * 0.85)
        seam = line_at(x - 0.140 + 0.10 * np.maximum(1.33 - y, 0), 0.0014) * (y > 1.27) + line_at(z + 0.004 - BACKZ(y), 0.0012) * (N[:, 0] ** 2 > 0.4) * (arm < 0.3) * (y < 1.25) + line_at(y - low - 0.016, 0.0010) * (arm > 0.6) + line_at(y - 0.925, 0.0010) * (arm < 0.3) * (y < 1.0); return mix(q, SAGE * 0.60, np.clip(seam, 0, 1) * 0.6)
    return garment("undershirt", c, paint, lambda P, N, more: noise(P * V(1.0, 0.7, 1.0), 0.06, 4) * 0.0018 + noise(P * V(0.7, 2.6, 0.7), 0.10, 14) * 0.0014 * step(1.14, 1.0, P[:, 1])  + noise(P, 0.0040, 21) * 0.00014, bits, 0.95)


BACKZ = lambda y: -0.012 * 0 * y


def lower(top, off, ease, soft):
    """Cloth from her waist down, close to her at the waist so that any shirt lies over it."""
    return cloth((body.P[:, 1] < 1.09) * (ARMS < 0.02) * (body.P[:, 1] > 0.05), lambda P: off(P) * step(1.03, 0.94, P[:, 1]) + 0.0035 * step(0.94, 1.03, P[:, 1]), None, ease, 0, soft, True)


def shorts(shirt):
    c = lower(1.045, lambda P: 0.0065 + 0.0125 * step(0.88, 0.62, P[:, 1]), 0.95, 10); c.P += c.normals() * (noise(c.P * V(1, 0.6, 1), 0.08, 5) * 0.0024 * step(1.0, 0.9, c.P[:, 1]))[:, None]
    c = outside(c, JEANS[0], -0.0020, where=step(0.820, 0.970, c.P[:, 1]) * step(0.070, 0.125, X(c.P)), soft=5, inward=True); c = outside(c, shirt, 0.0050, where=c.P[:, 1] > 0.925, soft=3, inward=True); y = c.P[:, 1]; c = c.cut(np.minimum(1.040 - y, y - 0.612 - ragged(c.P, 3, 0.012))); on = On(c); bits = []
    bits.append(patch(on, [(0.058, 0.690), (0.112, 0.697), (0.110, 0.757), (0.056, 0.750)], K["rag"], K["rag"], 0.0022)); bits.append(patch(on, [(-0.130, 0.790), (-0.082, 0.785), (-0.080, 0.838), (-0.128, 0.843)], K["tee"], K["tee"], 0.0022)); bits.append(patch(on, [(-0.120, 0.800), (-0.055, 0.800), (-0.055, 0.880), (-0.120, 0.874)], K["wood"] * 0 + K["rag"], K["rag"], 0.0022, back=True))
    def paint(P, N, more):
        x, y, z = X(P), P[:, 1], P[:, 2]; q = KHAKI * (1 + noise(P, 0.0042, 21)[:, None] * 0.045 + noise(P, 0.05, 1)[:, None] * 0.07); q = mix(q, KHAKI * 1.42, step(0.2, 1.2, noise(P, 0.13, 2)) * 0.22 + np.exp(-((y - 0.74) / 0.07) ** 2) * step(0.3, 0.9, N[:, 2]) * 0.30)
        q = mix(q, V(0.22, 0.175, 0.13), step(0.665, 0.605, y) * 0.40); seam = line_at(P[:, 0], 0.0012) * (y > 0.86) + line_at(z - 0.004, 0.0014) * (np.abs(N[:, 0]) > 0.75) * (x > 0.06) + line_at(np.hypot((x - 0.140) / 0.060, (y - 0.985) / 0.075) - 1, 0.022) * (z > 0) * (y < 0.975) + line_at(y - 0.985, 0.0012)
        return mix(q, V(0.21, 0.16, 0.12), np.clip(seam, 0, 1) * 0.6)
    return garment("shorts", c, paint, lambda P, N, more: noise(P * V(1, 0.7, 1), 0.05, 4) * 0.0016 + noise(P, 0.0042, 21) * 0.00018, bits, 0.95)


# ---- level 3: leather, for the cold
def leather(P, base_, seed, worn=0.25):
    """Soft brushed leather: fine grain, paler where it rubs."""
    grain = noise(P, 0.0040, 11) * 0.5 + noise(P, 0.0090, 12) * 0.5; q = base_ * (1 + grain[:, None] * 0.07 + noise(P, 0.09, seed)[:, None] * 0.07); return mix(q, np.minimum(base_ * 1.32, 1), step(0.35, 1.1, noise(P, 0.055, seed + 1)) * worn)


def stitched(d, along, gap=0.0040):
    """A seam with a row of stitches on each side."""
    return line_at(d, 0.0013), (line_at(d - gap, 0.0008) + line_at(d + gap, 0.0008)) * (np.sin(along * 6.28 / 0.0075) > -0.3)


_fleece = None


def fleece_stuff(size=512):
    """Small woolly curls, as a picture that repeats every 6 cm."""
    global _fleece
    if _fleece: return _fleece
    rng = np.random.default_rng(4); n = 13; g = (np.stack(np.meshgrid(np.arange(n), np.arange(n)), -1).reshape(-1, 2) + 0.5 + rng.uniform(-0.38, 0.38, (n * n, 2))) / n; a = (np.arange(size) + 0.5) / size; x, y = np.meshgrid(a, a); best = np.full((size, size), 9.0); near_ = np.zeros((size, size), int); ang = np.zeros((size, size))
    for k, (px, py) in enumerate(g):
        dx = (x - px + 0.5) % 1 - 0.5; dy = (y - py + 0.5) % 1 - 0.5; d = np.hypot(dx, dy) * n; m = d < best; best[m] = d[m]; near_[m] = k; ang[m] = np.arctan2(dy, dx)[m]
    turn = rng.uniform(0, 6.28, n * n)[near_]; way = np.where(rng.uniform(size=n * n) > 0.5, 1, -1)[near_]; h = np.clip(1 - (best / 0.80) ** 2, 0, 1); curl = 0.5 + 0.5 * np.sin(ang * way + best * 11 + turn); h = h ** 0.6 * (0.78 + 0.22 * curl)
    img = mix(CREAM * 0.80, np.minimum(CREAM * 1.03, 1), h ** 0.8) * (1 + 0.03 * (rng.uniform(size=n * n)[near_] - 0.5))[..., None]; k = 11.0 * size / 512
    nx, ny = -(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k, -(np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k; m = np.stack([nx, ny, np.ones_like(nx) * 1.6], axis=2); m /= np.linalg.norm(m, axis=2)[..., None]
    _fleece = stuff("fleece", [picture("fleece", np.clip(img, 0, 1).astype(np.float32)), picture("fleece_bumps", (m * 0.5 + 0.5).astype(np.float32), True)], 0.95); return _fleece


def fleece(ring, N, on, wide, thick, closed=True, seed=1, bones=None):
    """Shearling: a thick, soft, lumpy roll."""
    P = np.concatenate([ring, ring[:1]]) if closed else ring; M = np.concatenate([N, N[:1]]) if closed else N; d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); n = max(int(d[-1] / 0.0062), 12); t = np.linspace(0, d[-1], n); k_ = 16; T = 0.060
    at = lambda q: np.column_stack([np.interp(t, d, q[:, i]) for i in range(3)]); L = at(P); O = at(M); O /= np.linalg.norm(O, axis=1)[:, None]; s = swept(L + O * thick * 0.45, O, np.full(n, wide), np.full(n, thick), k_, sharp=0.8); nn = s.normals()
    lump = noise(s.P, 0.016, seed) * 0.0011 + np.abs(noise(s.P, 0.010, seed + 3)) * 0.0016; s.P = (s.P + nn * lump[:, None]).astype(np.float32); s.P[(n - 1) * k_:] = s.P[:k_] if closed else s.P[(n - 1) * k_:]
    around = max(round(2.6 * (wide + thick) / T), 1); along = max(round(d[-1] / T), 1); u = [];
    for i in range(n - 1):
        for j in range(k_):
            u += [(q / k_ * around, r_ / (n - 1) * along) for q, r_ in ((j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1))]
    s = Shape(s.P, s.faces[:(n - 1) * k_], np.array(u)); w = on.bones(s.P) if bones is None else np.array([bones[np.linalg.norm(ring - v, axis=1).argmin()] for v in s.P], np.float32); s.more = {"bones": w}; return s


def leather_jacket(under):
    S = bb.wb.SHOULDER; cuff = S - 0.462; fluff = []
    c = cloth((body.P[:, 1] > 0.78) * (body.P[:, 1] < 1.45) * ((ARMS < 0.5) | (body.P[:, 1] > S - 0.50)) * (HAND < 0.6), lambda P: 0.0130, None, 0.95, 0, 12)
    c = hang(c, [(1.20, 0.134, 0.112), (1.10, 0.138, 0.112), (1.05, 0.147, 0.115), (1.00, 0.159, 0.119), (0.93, 0.172, 0.123)]); c = outside(c, under, 0.0075, where=(c.P[:, 1] < 1.06) & (c.more["arm"] < 0.3)); c.P += c.normals() * (noise(c.P * V(1, 1.8, 1), 0.10, 3) * 0.0024)[:, None]
    y = c.P[:, 1]; z = c.P[:, 2]; arm = c.more["arm"]; c = c.cut(np.minimum(np.where(arm > 0.5, y - cuff, y - 0.932), 1.392 - y - 0.30 * np.maximum(z + 0.03, 0))); JACKET[:] = [c]; on = On(c); bits = []
    for P, N, B in rims_of(c):
        m = P.mean(0)
        if m[1] > 1.3:  # a deep collar, open at her throat
            f = np.clip(P[:, 2] - P[:, 2].min(), 0, None); f /= f.max(); o = np.column_stack([P[:, 0], P[:, 0] * 0 + 0.030, P[:, 2] + 0.034]); o /= np.linalg.norm(o, axis=1)[:, None]; fluff.append(fleece(P + o * 0.012 + np.column_stack([P[:, 0] * 0, 0.010 - 0.018 * f, 0.004 * f]), o, on, 0.0290, 0.0215, True, 3, B))
        elif abs(m[0]) > 0.06:
            fluff.append(fleece(P + V(0, 0.012, 0) + N * V(1, 0, 1) * 0.0060, N * V(1, 0.1, 1), on, 0.0185, 0.0120, True, 4, B))
        else:
            fluff.append(fleece(P + V(0, 0.010, 0), N * V(1, 0.1, 1), on, 0.0170, 0.0095, True, 5, B))
    K1 = K["hide"]
    for y in (1.270, 1.180, 1.090, 1.000):  # wooden toggles on leather loops
        pts = [on.front(x, y)[0] + [0, 0, 0.0050 + 0.002 * np.exp(-(x / 0.02) ** 2)] for x in np.linspace(-0.034, 0.040, 7)]; s = swept(curve(pts, 3), np.tile([0.0, 0, 1], (19, 1)), np.full(19, 0.0040), np.full(19, 0.0022), 6); bits.append(piece(s, on, K["belt"], np.column_stack([np.tile(np.arange(6) / 6, 19), s.more["along"]]), K["belt"]))
        p = on.front(0.006, y)[0] + [0, 0, 0.0125]; s = swept([p + [h, 0, 0] for h in (-0.019, -0.016, 0, 0.016, 0.019)], np.tile([0.0, 0, 1], (5, 1)), [0.002, 0.0052, 0.0064, 0.0052, 0.002], [0.002, 0.0052, 0.0064, 0.0052, 0.002], 8); bits.append(piece(s, on, K["wood"], np.column_stack([np.tile(np.arange(8) / 8, 5), s.more["along"]]), K["wood"]))
    for s in (-1, 1):
        a, b = s * 0.050, s * 0.116; bits.append(patch(on, [(a, 0.978), (b, 0.984), (b, 1.048), (a, 1.042)], K1, K1, 0.0034)); bits.append(patch(on, [(a - s * 0.002, 1.026), (b + s * 0.002, 1.032), (b + s * 0.002, 1.056), (a - s * 0.002, 1.050)], K["belt"], K["belt"], 0.0066, edge=lambda u, v: (0, -0.007 * (1 - abs(u - 0.5) * 2) * (1 - v))))
        p, n = on.front((a + b) / 2, 1.029); bits.append(button(on, (p[0], p[1], 0.5), (0, 0, -1), 0.0050, K["wood"], K["wood"], 0.0022, 0.0085))
    def paint(P, N, more):
        x, y, z = X(P), P[:, 1], P[:, 2]; arm = more["arm"]; q = leather(P, CARAMEL, 1); hip = (arm < 0.3); parts = [(np.abs(P[:, 0] - 0.006) - 0.0185, y, (z > 0)), (x - 0.148 + 0.10 * np.maximum(1.33 - y, 0), y, (y > 1.265)), (z + 0.004, y, (np.abs(N[:, 0]) > 0.6) & (y < 1.24) & hip), (y - 1.275, P[:, 0], (z < -0.02) & hip), (y - 1.285, P[:, 0], (z > 0.0) & hip & (np.abs(P[:, 0] - 0.006) > 0.0225)), (y - (S - 0.262), z, (arm > 0.6) & (N[:, 0] * np.sign(P[:, 0]) > 0) & False)]
        for d, l, k in parts:
            a, b = stitched(d, l); q = mix(q, CARAMEL * 0.50, a * k * 0.8); q = mix(q, V(0.90, 0.76, 0.55), b * k * 0.75)
        return mix(q, CARAMEL * 0.72, step(1.005, 0.935, y) * hip * 0.4 + step(cuff + 0.07, cuff, y) * (arm > 0.6) * 0.4)
    def bump(P, N, more):
        y = P[:, 1]; arm = more["arm"]; bend = np.exp(-((y - (S - 0.262)) / 0.045) ** 2) * (arm > 0.5); return noise(P * V(1, 1.7, 1), 0.06, 4) * 0.0022 + bend * noise(P * V(0.5, 3.2, 0.5), 0.05, 6) * 0.0022 + step(1.18, 1.05, y) * (arm < 0.3) * noise(P * V(0.6, 2.4, 0.6), 0.09, 7) * 0.0014 + noise(P, 0.0040, 11) * 0.00016
    return garment("leather_jacket", c, paint, bump, bits, 0.80, fluff=fluff)


def leather_trousers(shirt):
    c = lower(1.045, lambda P: 0.0095 - 0.002 * step(0.35, 0.2, P[:, 1]), 0.85, 4); c.P += c.normals() * (creases(c.P) * 0.0028)[:, None]; c = outside(c, JEANS[0], -0.0020, where=step(0.820, 0.970, c.P[:, 1]) * step(0.070, 0.125, X(c.P)), soft=5, inward=True); c = outside(c, shirt, 0.0050, where=c.P[:, 1] > 0.925, soft=3, inward=True); y = c.P[:, 1]; c = c.cut(np.minimum(1.040 - y, y - 0.178)); on = On(c); bits = []
    for P, N, B in rims_of(c):
        if P[:, 1].mean() < 0.5:
            s = swept(np.concatenate([P, P[:1]]) + V(0, 0.010, 0), np.concatenate([N, N[:1]]) * V(1, 0.1, 1), np.full(len(P) + 1, 0.0115), np.full(len(P) + 1, 0.0032), 8, sharp=0.4); bits.append(piece(s, on, K["denim"], np.column_stack([np.tile(np.arange(8) / 8, len(P) + 1), s.more["along"]]), K["belt"]))
    for s in (-1, 1):
        a, b = s * 0.040, s * 0.118; bits.append(patch(on, [(a, 0.478), (b, 0.478), (b, 0.600), (a, 0.600)], K["denim"], K["denim"], 0.0036, 10, edge=lambda u, v: (0, 0.010 * np.sin(u * np.pi) * (v * 2 - 1))))
    def paint(P, N, more):
        x, y, z = X(P), P[:, 1], P[:, 2]; q = leather(P, COCOA, 5, 0.30); q = mix(q, COCOA * 0.55, np.clip(creases(P), 0, 1) * 0.35); a, b = stitched(z - 0.002, y); k = (np.abs(N[:, 0]) > 0.72) * (x > 0.06); q = mix(q, COCOA * 0.45, a * k * 0.8); q = mix(q, V(0.72, 0.56, 0.38), b * k * 0.7)
        d = np.hypot((x - 0.145) / 0.062, (y - 0.985) / 0.078) - 1; q = mix(q, V(0.72, 0.56, 0.38), line_at(d, 0.018) * (z > 0) * (y < 0.975) * 0.6); return mix(q, COCOA * 0.45, line_at(P[:, 0], 0.0013) * (y > 0.86) * 0.7)
    return garment("leather_trousers", c, paint, lambda P, N, more: creases(P) * 0.0024 + noise(P, 0.0040, 11) * 0.00016 + noise(P * V(1, 0.6, 1), 0.05, 8) * 0.0010, bits, 0.80), c


def leather_boots(under):
    """Winter boots: wide enough for trousers to go inside, with a fleece top and two straps."""
    out = []; fluff = []; uppers = []; m = 44; a = np.arange(m) / m * 2 * np.pi; fx, fz = np.sin(a), np.cos(a)
    for sd in (-1, 1):
        x0 = sd * 0.1000; wide = np.interp(fz, [-1, -0.5, 0.0, 0.45, 0.8, 1], [0.042, 0.045, 0.047, 0.056, 0.053, 0.043]); O = np.column_stack([np.sign(fx) * np.abs(fx) ** 0.74 * wide, np.sign(fz) * np.abs(fz) ** 0.80 * 0.132]); O[:, 0] += sd * 0.009 * np.clip(fz, 0, 1); z0 = 0.070; toe = (fz + 1) / 2; tall = np.interp(toe, [0, 0.35, 0.7, 1], [0.074, 0.071, 0.066, 0.062]); G = []; high = 0.292
        ring = lambda y: np.column_stack([fx * np.interp(y, [0.12, 0.17, 0.21, 0.25, 0.30], [0.0410, 0.0425, 0.0500, 0.0560, 0.0580]) - sd * np.interp(y, [0.12, 0.30], [0.0015, 0.0100]), np.full(m, y), fz * np.interp(y, [0.12, 0.17, 0.21, 0.25, 0.30], [0.0450, 0.0460, 0.0530, 0.0590, 0.0620]) - 0.012 - 0.004 * (y - 0.12) / 0.17])
        top = ring(0.125)
        for t in np.linspace(0, 1, 13):
            row = []
            for j in range(m):
                p0 = np.array([O[j, 0], 0.024, O[j, 1] + z0]); p1 = np.array([O[j, 0] * 1.03, 0.024 + tall[j], O[j, 1] * 1.01 + z0]); e = top[j]; k = 0.45 - 0.13 * toe[j]; p2 = p1 * k + e * (1 - k); p2[1] = 0.030 + tall[j] * 1.10 + 0.024 * (1 - toe[j]) - 0.008 * toe[j]; row.append((1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * e)
            G.append(row)
        G += [ring(y) for y in np.arange(0.145, high + 0.001, 0.021)]; G = np.array(G); n = len(G); inn = G[-1]; mid = inn.mean(0); G = np.concatenate([G, (mid + (inn - mid) * 0.92 - [0, 0.002, 0])[None], (mid + (inn - mid) * 0.89 - [0, 0.040, 0])[None]]); lv = np.concatenate([np.linspace(0, 1, n), [0.96, 0.95]])
        def grid(G, lv, kind):
            n = len(G); P = G.reshape(-1, 3) + [x0, 0, 0]; F = []; U = []; at = lambda i, j: i * m + j % m
            for i in range(n - 1):
                for j in range(m):
                    F.append((at(i, j), at(i, j + 1), at(i + 1, j + 1), at(i + 1, j))); U += [(j / m, lv[i]), ((j + 1) / m, lv[i]), ((j + 1) / m, lv[i + 1]), (j / m, lv[i + 1])]
            u = (np.array(U) * 0.92 + 0.04 + V(K[kind] % CELLS, K[kind] // CELLS)) / CELLS; y = P[:, 1]; w = np.zeros((len(P), len(BONES)), np.float32); s_ = "l" if sd > 0 else "r"; f = step(0.175, 0.105, y); w[:, BONES.index("foot_" + s_)] = f; w[:, BONES.index("knee_" + s_)] = 1 - f
            return Shape(P, F, u, {"bones": w, "st": np.zeros((len(P), 2), np.float32), "kind": np.full(len(P), K[kind], np.float32), "out": np.zeros((len(P), 3), np.float32)})
        b = grid(G, lv, "boot"); b = outside(b, under, 0.0045, leg_axis, where=(b.P[:, 1] > 0.17), soft=3, reach=0.085); 
        i = n * m; r = b.P[i - m:i]; mid = r.mean(0); b.P[i:i + m] = mid + (r - mid) * 0.93 - V(0, 0.002, 0); b.P[i + m:i + 2 * m] = mid + (r - mid) * 0.90 - V(0, 0.040, 0); on = On(b); b.more["toe"] = np.tile(fz, len(b.P) // m).astype(np.float32); b.more["up"] = np.repeat(lv, m).astype(np.float32); uppers.append(b)
        S_ = [np.array([O[j, 0] * k, y, O[j, 1] * k + z0]) for k, y in ((0.0, 0.0), (0.92, 0.0), (1.02, 0.004), (1.065, 0.012), (1.060, 0.024), (0.97, 0.027)) for j in range(m)]; out.append(grid(np.array(S_).reshape(6, m, 3), [0.0, 0.1, 0.35, 0.6, 0.85, 1.0], "bootsole"))
        N = np.column_stack([fx, fx * 0, fz]).astype(float); fluff.append(fleece(r + V(0, -0.006, 0), N, on, 0.0185, 0.0110, True, 7))
        for y in (0.142, 0.205):
            cx, cz = leg_axis(np.array([sd * 0.1, y])); pts = [on.hit((cx + np.sin(q) * 0.2, y + 0.010 * np.cos(q), cz + np.cos(q) * 0.2), (-np.sin(q), 0, -np.cos(q)))[0] for q in np.linspace(0, 2 * np.pi, 25)]; out.append(strap(on, pts, 0.0068, 0.0026, K["belt"], K["belt"], 0.0015, 2, closed=True))
            p, nn = on.hit((cx + sd * 0.2, y + 0.002, cz + 0.02), (-sd, 0, 0)); f = p + nn * 0.0065; tz = np.cross(nn, [0, 1, 0]); tz /= np.linalg.norm(tz); up = np.array([0, 1.0, 0])
            for q, r_ in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
                A = f + tz * q[0] * 0.0095 + up * q[1] * 0.0095; C = f + tz * r_[0] * 0.0095 + up * r_[1] * 0.0095; l = np.linspace(A, C, 4); s = swept(l, np.tile(nn, (4, 1)), np.full(4, 0.0024), np.full(4, 0.0020), 6); out.append(piece(s, on, K["bronze"], np.column_stack([np.tile(np.arange(6) / 6, 4), s.more["along"]]), K["bronze"]))
    whole = joined(uppers); BOOT = COCOA * 1.18
    def paint(P, N, more):
        y, toe, up = P[:, 1], more["toe"], more["up"]; q = leather(P, BOOT, 9, 0.35); cap = P[:, 2] - 0.128 + 0.9 * np.maximum(y - 0.03, 0); back = P[:, 2] + 0.022 - 0.35 * np.maximum(y - 0.05, 0)
        for d, l, k in ((cap, P[:, 0], y < 0.10), (back, y, y < 0.125), (np.abs(P[:, 0]) - 0.100, y, (P[:, 2] < -0.03) & (y > 0.12))):
            a, b = stitched(d, l); q = mix(q, BOOT * 0.45, a * k * 0.8); q = mix(q, V(0.76, 0.60, 0.40), b * k * 0.7)
        q = mix(q, BOOT * 0.72, step(0.004, -0.004, back) * (y < 0.125) * 0.45 + step(-0.004, 0.004, cap) * (y < 0.10) * 0.45); return mix(q, BOOT * 0.55, step(0.050, 0.026, y) * 0.5)
    def bump(P, N, more):
        return noise(P * V(0.5, 3.0, 0.5), 0.05, 6) * 0.0018 * step(0.09, 0.13, P[:, 1]) + noise(P * V(1, 2, 1), 0.05, 7) * 0.0010 + noise(P, 0.0040, 11) * 0.00016
    return garment("leather_boots", whole, paint, bump, out, 0.80, hem=False, fluff=fluff)


def feet():
    """Her bare feet and ankles."""
    f = lambda P: smin(bb.wb.foot(P), bb.one_leg(P), 0.012); s, N = meshed(lambda P: np.maximum(f(P), 0.0015 - P[:, 1]), (0.050, 0.0, -0.075), (0.156, 0.262, 0.165), 0.0016, 3000); s.uv = np.zeros((len(s.loops()), 2), np.float32); s = s.cut(0.256 - s.P[:, 1]); up = 1 - 0.14 * step(0.236, 0.250, s.P[:, 1]); top = s.P[:, 1] > 0.23; mid = s.P[top].mean(0); s.P[:, 0] = mid[0] + (s.P[:, 0] - mid[0]) * up; s.P[:, 2] = mid[2] + (s.P[:, 2] - mid[2]) * up; s.more = {"ao": np.maximum(bb.occlusion(f, s.P, gradient(f, s.P), (0.003, 0.008)), step(0.045, 0.065, s.P[:, 1])).astype(np.float32)}; L = s.loops(); N = gradient(f, s.P); N[s.P[:, 1] < 0.003] = (0, -1, 0); n = N[L]
    under = np.repeat(np.array([m.mean() for m in np.split(n[:, 1], s.starts()[1:-1])]) < -0.3, [len(q) for q in s.faces]); a = wound(s.P - V(0.0985, 0, 0), s.faces, (0, -0.005), None) / (2 * np.pi)
    s.uv = np.where(under[:, None], np.column_stack([0.02 + (s.P[L, 0] - 0.055) / 0.100 * 0.30, 0.70 + (s.P[L, 2] + 0.070) / 0.235 * 0.28]), np.column_stack([0.5 + a * 0.9, 0.02 + s.P[L, 1] / 0.262 * 0.66])).clip(0.001, 0.999).astype(np.float32); s, N = two(s, N)
    return built("feet", s, stuff("feet", painted("feet", s, 768 // DRAFT, mw.foot_colour, None, N), 0.55), bb.weights(s.P), N)


def straps(name, top):
    """Two shoulder straps lying on this top."""
    a = top.more["bones"][:, [i for i, b in enumerate(BONES) if b[:3] in ("arm", "elb")]].sum(1); hit = [f for f in top.faces if a[list(f)].max() < 0.35 and 1.02 < top.P[list(f), 1].max() < 1.408]; t = BVHTree.FromPolygons([tuple(map(float, p)) for p in top.P], hit); V_ = []; F_ = []; B_ = []
    way = [(.048, 1.235, -.16), (.058, 1.32, -.16), (.072, 1.370, -.12), (.088, 1.395, -.05), (.090, 1.390, .01), (.086, 1.34, .09), (.082, 1.28, .16), (.100, 1.215, .13), (.140, 1.165, .05), (.150, 1.13, -.02), (.110, 1.10, -.12), (.066, 1.09, -.16)]
    for sg in (-1, 1):
        p = np.array(curve([(sg * x - 0.0045, y, z) for x, y, z in way], 8)); m = len(p)
        def lay(p):
            r_ = [t.find_nearest(Vector(tuple(q))) for q in p]; return np.array([q[0] for q in r_]), np.array([q[1] for q in r_])
        for _ in range(6):
            p, nr = lay(p); p[1:-1] = p[1:-1] * .4 + (p[:-2] + p[2:]) * .3
        p, nr = lay(p); nr *= np.sign((nr * (p - [0, 0, -0.01]) * [1, 0.3, 1]).sum(1) + 1e-9)[:, None]
        for _ in range(6): nr[1:-1] = nr[1:-1] * .4 + (nr[:-2] + nr[2:]) * .3; nr /= np.linalg.norm(nr, axis=1)[:, None]
        T = np.gradient(p, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; side = np.cross(T, nr); side /= np.linalg.norm(side, axis=1)[:, None]; lift = []
        for k in range(m):  # high enough that no fold comes through
            need = 0
            for u in (-.0125, -.006, 0, .006, .0125):
                q = p[k] + side[k] * u; h = t.ray_cast(Vector(tuple(q + nr[k] * .03)), Vector(tuple(-nr[k])), .06)[0]
                if h is not None: need = max(need, (np.array(h) - q) @ nr[k])
            lift.append(min(need, .0100) + .0014)
        lift = np.array([max(lift[max(k - 1, 0):k + 2]) for k in range(m)]); lift[1:-1] = lift[1:-1] * .5 + (lift[:-2] + lift[2:]) * .25; b0 = len(V_)
        for k in range(m):
            near_ = np.argsort(((top.P - p[k]) ** 2).sum(1) + (a > 0.35))[:4]; w = top.more["bones"][near_].mean(0)
            for x, h in ((-.0125, -.003), (-.0125, .0026), (-.0100, .0040), (.0100, .0040), (.0125, .0026), (.0125, -.003)): V_.append(p[k] + side[k] * x + nr[k] * (lift[k] + h)); B_.append(w)
        for k in range(m - 1):
            for q in range(6): c, e = b0 + k * 6 + q, b0 + k * 6 + (q + 1) % 6; F_.append((c, e, e + 6, c + 6))
    s = Shape(V_, F_); mid = s.normals(); 
    if (mid * (s.P - [0, 1.25, -0.01])).sum() < 0: s = Shape(V_, [f[::-1] for f in F_])
    n = len(s.loops()); s.uv = np.tile((V(K["belt"] % CELLS, K["belt"] // CELLS) + 0.5) / CELLS, (n, 1)).astype(np.float32); s.more = {"bones": np.array(B_, np.float32)}; return built(name, s, bits_stuff(), bodied(s))


def everything(parts):
    z = np.load(parts); shirt, jeans, shoes = (filled(came_with(z, k, [0])) for k in (1, 2, 3)); obs = []; shirt = tidied(shirt); jeans = straight.legs(jeans); shoes = straight.shoes(shoes, BONES)
    head = came_with(z, 0, [0]); obs.append(taken("head", head, "body", False)); obs.append(taken("face", came_with(z, None, [1]), "face", False)); obs.append(taken("hands", came_with(z, None, [3]), "hands", False))
    y, a = MID_Y, MID_ARM; out = []; HEAD[:] = [head]; JEANS[:] = [jeans]
    out.append(taken("arms", came_with(z, None, [2]), "arms", False)); out.append(skin_only("legs", (a < 0.02) & (y < 0.80) & (y >= 0.235), True)); out.append(skin_only("ankles", (a < 0.02) & (y < 0.235) & (y >= 0.095), True)); out.append(feet())
    # the jeans go on a little way up under the shirt
    dark = np.argmin(np.abs(jeans.P - V(0.05, 0.94, 0.11)).sum(1)); L = jeans.loops(); uu = jeans.uv[np.nonzero(L == dark)[0][0]]
    b = lower(1.045, lambda P: 0.002, 0.9, 4); hidden = Shape(np.concatenate([jeans.P, shirt.P]), list(jeans.faces) + [tuple(i + len(jeans.P) for i in f) for f in shirt.faces]); b = outside(b, hidden, 0.0090, soft=2, inward=True); yb = b.P[:, 1]; b = b.cut(np.minimum(1.040 - yb, yb - 0.925)); b.uv = np.tile(uu, (len(b.loops()), 1)).astype(np.float32); hb = b.hemmed(0.002, 0.006); band = built("band", hb, MAT("body"), bodied(hb))
    j = as_one("linen_trousers", [taken("linen_trousers", jeans, "body"), band]); out += [taken("linen_shirt", shirt, "body"), j, taken("linen_shoes", shoes, "body")]
    trousers, c3 = leather_trousers(shirt); short = shorts(shirt); both = Shape(np.concatenate([jeans.P, c3.P]), list(jeans.faces) + [tuple(i + len(jeans.P) for i in f) for f in c3.faces])
    one = os.environ.get('OUTFIT'); tee = undershirt(both) if one != '3' else None; top = [head, shirt] + TEE_SHAPE; keep = (a < 0.3) & (y < 1.40) & (y > 1.335) & (np.abs(MID_X) < 0.085); was = body.P.copy(); n0 = 0; P_ = []; F_ = []
    for q in top: P_.append(q.P); F_ += [tuple(i + n0 for i in f) for f in q.faces]; n0 += len(q.P)
    for q in top: outside(body, q, 0.0030, THROAT, where=(was[:, 1] > 1.325) & (was[:, 1] < 1.43) & (np.abs(was[:, 0]) < 0.095), soft=0, reach=0.12, inward=True)
    obs.append(skin_only("neck", keep, False, 512)); body.P = was; out.insert(0, as_one("her", obs)); out += [tee, short] if tee else [short]; out += [trousers] + ([leather_jacket(both), leather_boots(both)] if one != '1' else []); 
    out += [straps(n, t) for n, t in (("linen_straps", shirt), ("worn_straps", TEE_SHAPE[0] if TEE_SHAPE else None), ("leather_straps", JACKET[0] if JACKET else None)) if t]; return out


def new_packs(file, sk):
    """The backpacks from make_packs.py in place of the old ones, and the bedrolls and trinkets that hang from them.
    Those stay loose, each with its origin where it hangs: the game swings them (woman.gd, gear.gd)."""
    for o in [o for o in bpy.data.objects if o.name.endswith("_backpack")]: bpy.data.objects.remove(o)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    with bpy.data.libraries.load(file) as (have, to): to.objects = [n for n in have.objects if n.endswith(("_backpack", "_roll")) or n.startswith("charm_")]
    for o in to.objects:
        bpy.context.scene.collection.objects.link(o)
        if o.name.endswith("_backpack"):
            o.vertex_groups.clear(); o.vertex_groups.new(name="chest").add(range(len(o.data.vertices)), 1.0, "REPLACE"); o.parent = sk; o.modifiers.new("bones", "ARMATURE").object = sk
        o.data.calc_loop_triangles(); print("MADE", o.name, len(o.data.loop_triangles), "triangles")
    for kind in (bpy.data.images, bpy.data.materials):  # one of each picture and colour is enough
        for d in sorted(kind, key=lambda d: d.name):
            plain = kind.get(d.name.split(".0")[0])
            if plain and plain != d and (d.name.startswith("paint_") or kind == bpy.data.images and d.name.split(".0")[0] in ("leather", "weave", "fleece") and tuple(plain.size) == tuple(d.size)): d.user_remap(plain)


if __name__ == "__main__":
    sk = bpy.data.objects["bones"]
    if len(ARGS) > 4: new_packs(ARGS[4], sk)
    for o in everything(ARGS[1]):
        o.parent = sk; m = o.modifiers.new("bones", "ARMATURE"); m.object = sk; o.data.calc_loop_triangles(); print("MADE", o.name, len(o.data.loop_triangles), "triangles", [m_.name for m_ in o.data.materials])
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    for kind in (bpy.data.images, bpy.data.meshes, bpy.data.materials):  # plain names where the old clothes no longer hold them
        for d in sorted(kind, key=lambda d: d.name):
            plain = d.name.split(".0")[0]
            if plain not in kind: d.name = plain
    bpy.ops.wm.save_as_mainfile(filepath=ARGS[2], compress=True)
    if len(ARGS) > 3: bpy.ops.export_scene.gltf(filepath=ARGS[3], export_format="GLB", export_yup=True, export_extras=True, export_animations=False, export_image_format="JPEG", export_jpeg_quality=92)
