"""The hide and linen backpacks, as big as the leather one, and the little charms that dangle from all three.
     blender -b --factory-startup -P tools/blender/make_packs.py -- <out.blend>
Every charm is an object of its own whose origin is the point it hangs from, so the game can swing it.
Directions are the game's (x to the side, y up, z forward), so her back is toward -z."""
import bpy, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from sculpt import *

C = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
TAN, RUST, CREAM, BARK, BONE = C("b9824f"), C("94532b"), C("efe0c2"), C("6b4a30"), C("f1e8d2")
OAT, BLUE, DEEP, ROSE, WOOD, CORD = C("d9c8a2"), C("4f7597"), C("3c5a78"), C("c9776b"), C("8a5a34"), C("7a5230")
BRASS, GOLD = C("d9a93c"), C("f0b93a")


def flat(c, spot=0.05, size=0.03):
    return lambda P, N: np.asarray(c)[None] * (1 + spot * noise(P, size, 3))[:, None]


def part(f, lo, hi, paint, voxel=0.0025, tris=1500, rough=0.85, metal=0.0, tex=None, shade=0.02, dark=0.55, sharp=None):
    return Part(f, lo, hi, voxel, tris, paint, rough, metal, shade=shade, dark=dark, tex=tex, sharp=sharp).build(material(rough, metal, tex))


def cords(lines, color, r=0.0025, sides=6, rough=0.8, metal=0.0, wide=1.0, out=None):
    """Swept tubes: lacing, stitches and strings. With `wide` and `out` they are flat straps lying on a surface."""
    V_, F = [], []
    for line in lines:
        p = np.array(line, float); n = len(p); t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1)[:, None] + 1e-9
        first = len(V_)
        for i in range(n):
            up = np.array(out if out is not None else ([0, 0, 1.] if abs(t[i][2]) < 0.8 else [1., 0, 0]), float)
            if callable(getattr(up, "tolist", None)) and up.ndim == 2:
                up = up[i]
            side = np.cross(t[i], up); side /= np.linalg.norm(side) + 1e-9; up = np.cross(side, t[i])
            for k in range(sides):
                a = 2 * np.pi * (k + 0.5) / sides; V_.append(p[i] + side * np.cos(a) * r * wide + up * np.sin(a) * r)
        for i in range(n - 1):
            for k in range(sides):
                a, b = first + i * sides + k, first + i * sides + (k + 1) % sides; F.append((a, b, b + sides, a + sides))
        F.append(tuple(first + k for k in range(sides))); F.append(tuple(first + (n - 1) * sides + k for k in reversed(range(sides))))
    me = bpy.data.meshes.new("cords"); me.from_pydata([(v[0], -v[2], v[1]) for v in V_], [], F)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    for q in me.polygons: q.use_smooth = True
    c = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", np.tile(np.append(lin(color), 1), len(me.vertices)).astype(np.float32))
    ob = bpy.data.objects.new("cords", me); bpy.context.scene.collection.objects.link(ob); me.materials.append(material(rough, metal)); return ob


def onto(f, start, way, up=0.0):
    """Where a line from `start` first meets the shape, lifted off it by `up`."""
    p = np.array([start], np.float32); w = np.array(way, np.float32)
    best, near = p, 9.0
    for _ in range(60):
        d = float(f(p)[0])
        if d < near: best, near = p, d
        if d < 0.0003 or d > near + 0.1: break
        p = p + w * d * 0.9
    return best[0] - w * up


def lying(f, xy, up=0.001):
    """Points on the pack's face as she's seen from behind."""
    return [onto(f, (x, y, -0.32), (0, 0, 1), up) for x, y in xy]


def stitches(f, xy, color, length=0.007, gap=0.005, r=0.0010):
    """A dashed seam that follows a line across the pack's face."""
    line = np.array(xy, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]; out = []
    for a in np.arange(gap, s[-1] - length, length + gap):
        out.append(lying(f, [(np.interp(q, s, line[:, 0]), np.interp(q, s, line[:, 1])) for q in (a, a + length / 2, a + length)], 0.0004))
    return cords(out, color, r, 5)


def cut(f, keep):
    return lambda P: np.maximum(f(P), keep(P))


def lumpy(f, size, deep, seed=1):
    return lambda P: f(P) + noise(P, size, seed) * deep


LO, HI = (-0.19, 0.94, -0.275), (0.19, 1.38, -0.085)
xs = np.linspace(-1, 1, 25)


def roll(y, z, r, half, paint, bump=0.0, tex="weave"):
    """A blanket rolled up along the top, with the turns showing at its ends."""
    def f(P):
        q = P - V(0, y, z); rad = np.hypot(q[:, 1], q[:, 2]); turn = np.arctan2(q[:, 2], q[:, 1])
        ends = np.abs(q[:, 0]) - half + 0.006 * (rad / r) ** 6 + 0.0022 * np.sin(rad / r * 19 - turn)
        return np.maximum(rad - r - bump * (0.6 * noise(P, 0.017, 5) + 0.4 * noise(P, 0.008, 2)) * step(0.008, 0.016, np.abs(np.abs(q[:, 0]) - 0.085)) + 0.004 * np.exp(-((np.abs(q[:, 0]) - 0.085) / 0.010) ** 2), ends) * 0.8
    return f, part(f, (-half - .01, y - r - .012, z - r - .012), (half + .01, y + r + .012, z + r + .012), paint, 0.0018, 3600, tex=tex, shade=0.008)


def around(f, edge, wide, sides, up=0.0):
    """A line along the flap's edge: down one side of the pack, across its face and up the other side."""
    a = [onto(f, (-0.30, edge(0.14), z), (1, 0, 0), up) for z in sides]
    return a + [onto(f, (x, edge(x), -0.32), (0, 0, 1), up) for x in xs * wide] + [q * V(-1, 1, 1) for q in reversed(a)]


def quilt(y, z, r, half, stripes, base):
    """The striped quilt, built ring by ring so that its stripes stay crisp. stripes: (middle, half width, colour)."""
    cuts = sorted({round(v, 5) for a, w, _ in stripes for m in (-1, 1) for v in (m * a - w, m * a + w)} | {round(v, 5) for v in np.linspace(-half + .006, half - .006, 26)})
    n = 28; rings, col = [], []
    def hue(x):
        for a, w, k in stripes:
            if abs(abs(x) - a) < w: return k
        return base
    def add(x, rad, c, wave=0.0):
        t = np.arange(n) * 2 * np.pi / n
        dip = 0.0045 * np.exp(-((abs(x) - 0.085) / 0.010) ** 2); rr = rad - dip * (rad / r) + 0.0009 * np.sin(t * 5 + x * 70) * (rad / r)
        rings.append(np.stack([x + np.sign(x) * wave * np.sin(rad / r * 19 - t), y + np.cos(t) * rr, z + np.sin(t) * rr], 1)); col.append(c)
    for q in np.linspace(0.02, 0.93, 9): add(-half, q * r, base * (0.80 + 0.2 * np.sin(q * 19)), 0.0022)
    for i, x in enumerate(cuts):
        before, after = hue(x - 1e-4), hue(x + 1e-4); add(x, r, before)
        if before is not after: add(x + 2e-5, r, after)
    for q in np.linspace(0.93, 0.02, 9): add(half, q * r, base * (0.80 + 0.2 * np.sin(q * 19)), 0.0022)
    P = np.concatenate(rings); F = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(len(rings) - 1) for k in range(n)]
    me = bpy.data.meshes.new("quilt"); me.from_pydata([(a, -c, b) for a, b, c in P.astype(float)], [], F)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    for q in me.polygons: q.use_smooth = True
    shade = 0.80 + 0.20 * np.clip((P[:, 1] - y) / r * 0.8 + 0.9, 0, 1); c = np.repeat(np.array(col), n, 0) * shade[:, None]
    me.color_attributes.new("Color", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.column_stack([lin(c), np.ones(len(P))]).astype(np.float32).ravel())
    uv = me.uv_layers.new(name="UVMap"); at = np.array([l.vertex_index for l in me.loops]); ang = np.arctan2(P[:, 2] - z, P[:, 1] - y) * r
    uv.data.foreach_set("uv", (np.column_stack([P[at, 0], ang[at]]) / TILE["weave"]).astype(np.float32).ravel())
    o = bpy.data.objects.new("quilt", me); bpy.context.scene.collection.objects.link(o); me.materials.append(material(0.85, 0.0, "weave")); return o


def bands(y, z, r, color):
    a = np.linspace(0, 2 * np.pi, 21); out = np.stack([0 * a, np.cos(a), np.sin(a)], 1)
    return [cords([[(x, y + np.cos(t) * r, z + np.sin(t) * r) for t in a]], color, 0.0022, 6, wide=3.4, out=out) for x in (-0.085, 0.085)]


# ---------------------------------------------------------------- level 1: deer hide on a frame of two sticks

def small():
    made = []
    body = lumpy(blend(0.05, box((0, 1.115, -0.168), (0.128, 0.152, 0.066), 0.05), ball((0, 1.06, -0.180), (0.138, 0.095, 0.074))), 0.09, 0.0035)
    seam = lambda P: body(P) + 0.0035 * np.exp(-((np.abs(P[:, 0]) - 0.108) / 0.0035) ** 2)
    made.append(part(seam, LO, HI, lambda P, N: mix(TAN, RUST, 0.30 + 0.35 * noise(P, 0.07, 2) + 0.5 * step(1.02, 0.95, P[:, 1])), tris=2600, tex="leather"))
    edge = lambda x: 1.108 + 0.050 * np.minimum(np.abs(x / 0.13), 1.05) ** 3
    flap = cut(lambda P: body(P) - 0.0085, lambda P: np.maximum(edge(P[:, 0]) - P[:, 1], P[:, 2] + 0.112))
    rng = np.random.default_rng(5); dots = []
    while len(dots) < 17:
        q = np.array([rng.uniform(-0.115, 0.115), rng.uniform(1.15, 1.262)])
        if all(np.linalg.norm(q - d) > 0.027 for d in dots) and abs(abs(q[0]) - 0.062) > 0.014 and np.hypot(max(abs(q[0]) - 0.078, 0), max(q[1] - 1.217, 0)) < 0.038: dots.append(q)
    def fawn(P, N):
        c = mix(RUST, C("7d4322"), 0.4 + 0.5 * noise(P, 0.05, 7))
        return mix(c, C("b06a38"), 0.5 * step(1.17, 1.12, P[:, 1]))
    made.append(part(flap, LO, HI, fawn, tris=2400, tex="leather"))
    # A fawn's spots, laid on so they stay crisp.
    for q in dots:
        c = onto(flap, (q[0], q[1], -0.32), (0, 0, 1)); s = rng.uniform(0.0055, 0.0085)
        blob = cut(lambda P, c=c, s=s: np.linalg.norm((P - c)[:, :2], axis=1) - s, lambda P: flap(P) - 0.0012)
        made.append(part(both(blob, lambda P, c=c: np.linalg.norm(P - c, axis=1) - 0.02, 0.0005), c - 0.012, c + 0.012, flat(CREAM), 0.0010, 60, shade=0.004, dark=0.85))
    # Soft fur along the flap's edge.
    trim = path(around(flap, lambda x: edge(x) + 0.004, 0.122, (-0.122, -0.150, -0.180, -0.200)), 0.0105)
    def fur(P):
        return trim(P) + 0.0034 * noise(P * V(1, 0.55, 1), 0.012, 9) + 0.0012 * noise(P * V(1, 0.5, 1), 0.007, 4)
    made.append(part(fur, LO, HI, lambda P, N: mix(CREAM, C("c9a878"), 0.35 + 0.6 * noise(P, 0.012, 6)), 0.0018, 3800, shade=0.008))
    # A pouch on the front, laced round its edge, with an antler toggle.
    pouch = lumpy(box((0, 1.022, -0.246), (0.066, 0.040, 0.018), 0.015), 0.05, 0.0015)
    made.append(part(pouch, LO, (0.19, 1.09, -0.19), lambda P, N: mix(C("a56c3c"), RUST, 0.3 + 0.4 * noise(P, 0.04, 8)), 0.0022, 700, tex="leather"))
    lid = cut(lambda P: pouch(P) - 0.004, lambda P: 1.026 + 3.2 * P[:, 0] ** 2 - P[:, 1])
    made.append(part(lid, LO, (0.19, 1.09, -0.19), lambda P, N: mix(RUST, C("7d4322"), 0.4 + 0.4 * noise(P, 0.04, 2)), 0.0020, 600, tex="leather"))
    made.append(stitches(pouch, [(-0.056, 1.045), (-0.057, 1.000), (-0.046, 0.989), (0.046, 0.989), (0.057, 1.000), (0.056, 1.045)], CREAM))
    made.append(stitches(lid, [(x, 1.031 + 3.2 * x * x) for x in xs * 0.055], CREAM))
    # Straps over the flap, each held by an antler toggle.
    whole = union(body, flap, fur, pouch)
    for x in (-0.062, 0.062):
        p = lying(union(body, flap, fur), [(x, y) for y in np.linspace(1.262, 1.080, 26)], 0.0030)
        made.append(cords([p], CORD, 0.0020, 6, wide=4.2, out=(0, 0, -1)))
        q = p[-1]; made.append(part(blend(0.004, limb(q + V(-0.016, -0.001, -0.007), q + V(0.016, 0.002, -0.007), 0.0062, 0.0048)), q - 0.03, q + 0.03, lambda P, N: mix(BONE, C("c9b48a"), 0.3 + 0.5 * noise(P * V(0.3, 1, 1), 0.006, 3)), 0.0012, 200, rough=0.5, shade=0.006))
        made.append(cords([[q + V(0, 0.010, -0.004), q + V(0, 0.004, -0.014), q + V(0, -0.006, -0.014), q + V(0, -0.010, -0.003)]], CORD, 0.0018))
    # The frame: a stick up each side, tied on.
    for s in (-1, 1):
        x = s * 0.150
        stick = lumpy(blend(0.006, limb((x, 0.965, -0.150), (x + s * 0.003, 1.352, -0.146), 0.0115, 0.0100), limb((x, 1.23, -0.147), (x + s * 0.012, 1.247, -0.152), 0.007, 0.0055)), 0.02, 0.0012)
        made.append(part(stick, (x - .03, .94, -.18), (x + .03, 1.38, -.12), lambda P, N: mix(mix(BARK, C("8d6846"), 0.5 + 0.6 * noise(P * V(1, 0.12, 1), 0.008, 2)), C("dcb888"), step(1.3575, 1.3595, P[:, 1]) + step(0.9575, 0.9555, P[:, 1])), 0.0020, 500, shade=0.008))
        for y in (1.030, 1.205):
            a = np.linspace(0, 2 * np.pi, 13)
            made.append(cords([[(x + np.cos(t) * 0.0135 - s * 0.002, y + k * 0.0055 + s * np.cos(t) * 0.002, -0.149 + np.sin(t) * 0.0135) for t in a] for k in (-1, 0, 1)] + [[(x - s * 0.010, y, -0.150), (x - s * 0.036, y - 0.002, -0.160)]], CREAM * 0.88, 0.0026))
    # A soft fleece rolled up on top.
    y, z, r = 1.311, -0.165, 0.044
    _, o = roll(y, z, r, 0.136, lambda P, N: mix(mix(CREAM, C("d8bd92"), 0.35 + 0.6 * noise(P, 0.022, 4)), RUST, step(0.1295, 0.1325, np.abs(P[:, 0])) * (0.35 + 0.4 * np.sin(np.hypot(P[:, 1] - y, P[:, 2] - z) / r * 19))), 0.0045, None)
    made.append(o); made += bands(y, z, r + 0.001, CORD)
    return join(made, "small_backpack")


# ---------------------------------------------------------------- level 2: linen, with a blue flap and daisies

def linen():
    made = []
    main = blend(0.03, box((0, 1.112, -0.166), (0.130, 0.152, 0.066), 0.040), ball((0, 1.05, -0.180), (0.132, 0.085, 0.070)))
    body = lambda P: main(P) + 0.0026 * noise(P * V(1, 0.6, 1), 0.07, 4) + 0.0007 * noise(P, 0.030, 8)
    made.append(part(body, LO, HI, lambda P, N: mix(OAT, C("c4ae84"), 0.25 + 0.4 * noise(P, 0.05, 2)), tris=2600, tex="weave"))
    made.append(part(cut(lambda P: body(P) - 0.0022, lambda P: P[:, 1] - 0.997), LO, HI, lambda P, N: mix(BLUE, DEEP, 0.45 + 0.35 * noise(P, 0.05, 5)), tris=1300, tex="weave", dark=0.7))
    made.append(stitches(lambda P: body(P) - 0.0022, [(x, 0.991) for x in xs * 0.112], CREAM))
    edge = lambda x: 1.128 + 0.004 * np.cos(np.minimum(np.abs(x), 0.108) * 60) + 0.028 * step(0.100, 0.138, np.abs(np.asarray(x, float)))
    flap = cut(lambda P: body(P) - 0.0080, lambda P: np.maximum(edge(P[:, 0]) - P[:, 1], P[:, 2] + 0.110))
    made.append(part(flap, LO, HI, lambda P, N: mix(BLUE, DEEP, 0.30 + 0.35 * noise(P, 0.05, 5)), tris=2600, tex="weave"))
    made.append(cords([around(flap, lambda x: edge(x) + 0.0012, 0.124, (-0.114, -0.135, -0.155, -0.175, -0.195))], CREAM, 0.0030, 7))
    made.append(stitches(flap, [(x, edge(x) + 0.011) for x in xs * 0.115], CREAM))
    # Daisies and leaves sewn on the flap.
    for x, y, s, turn in ((0.004, 1.193, 1.0, 0.0), (-0.032, 1.166, 0.72, 0.4), (0.034, 1.170, 0.66, 0.2)):
        c = onto(flap, (x, y, -0.32), (0, 0, 1), 0.0008); petals = []
        for k in range(8):
            a = turn + k * np.pi / 4; d = V(np.cos(a), np.sin(a), 0)
            petals.append(limb(c + d * 0.0060 * s, c + d * 0.0125 * s, 0.0026 * s, 0.0040 * s, (1, 1, 0.5)))
        made.append(part(union(*petals), c - 0.022, c + 0.022, flat(C("fbf6e8"), 0.02), 0.0009, 420, shade=0.003, dark=0.8))
        made.append(part(ball(c - V(0, 0, 0.0015), (0.0052 * s, 0.0052 * s, 0.0034 * s)), c - 0.012, c + 0.012, flat(GOLD), 0.0009, 80, shade=0.003, dark=0.8))
    for x, y, a in ((-0.056, 1.180, 2.6), (0.058, 1.186, 0.5), (-0.014, 1.158, 4.2), (0.016, 1.156, 5.2), (-0.018, 1.212, 2.2), (0.026, 1.210, 0.9)):
        c = onto(flap, (x, y, -0.32), (0, 0, 1), 0.0014); d = V(np.cos(a), np.sin(a), 0)
        made.append(part(blend(0.002, limb(c - d * 0.007, c, 0.0010, 0.0034, (1, 1, 0.5)), limb(c, c + d * 0.008, 0.0034, 0.0006, (1, 1, 0.5))), c - 0.014, c + 0.014, flat(C("8fae6e")), 0.0009, 70, shade=0.003, dark=0.8))
    # Front pocket with a wooden button, and a pocket on each side.
    front = lumpy(box((0, 1.040, -0.244), (0.074, 0.046, 0.018), 0.014), 0.04, 0.0016, 6)
    made.append(part(front, LO, (0.19, 1.11, -0.19), lambda P, N: mix(OAT, C("c4ae84"), 0.45 + 0.4 * noise(P, 0.04, 3)), 0.0022, 900, tex="weave"))
    lid = cut(lambda P: front(P) - 0.0040, lambda P: 1.052 + 5 * P[:, 0] ** 2 - P[:, 1])
    made.append(part(lid, LO, (0.19, 1.11, -0.19), lambda P, N: mix(OAT, CREAM, 0.6 + 0.3 * noise(P, 0.04, 5)), 0.0020, 700, tex="weave"))
    made.append(cords([lying(lid, [(x, 1.053 + 5 * x * x) for x in xs * 0.067], 0.0)], BLUE, 0.0019, 6))
    made.append(stitches(front, [(-0.064, 1.066), (-0.065, 1.012), (-0.054, 1.003), (0.054, 1.003), (0.065, 1.012), (0.064, 1.066)], BLUE))
    for s in (-1, 1):
        side = lumpy(box((s * 0.142, 1.045, -0.162), (0.026, 0.052, 0.044), 0.018), 0.04, 0.0016, 7)
        made.append(part(side, LO, HI, lambda P, N: mix(OAT, C("c4ae84"), 0.35 + 0.4 * noise(P, 0.04, 9)), 0.0024, 600, tex="weave"))
        made.append(part(cut(lambda P, side=side: side(P) - 0.0020, lambda P: 1.078 - P[:, 1]), LO, HI, lambda P, N: mix(BLUE, DEEP, 0.3 + 0.35 * noise(P, 0.05, 5)), 0.0022, 420, tex="weave", dark=0.75))
    def button(c, r):
        b = cut(ring(c, 2, r * 0.45, r * 0.55, 0.55), lambda P: -9 + 0 * P[:, 0]); d = union(b, ball(c, (r * 0.8, r * 0.8, 0.0022)))
        holes = union(*[limb(c + V(x, 0, -0.02), c + V(x, 0, 0.02), 0.0013, 0.0013) for x in (-0.0028, 0.0028)])
        return [part(carve(d, holes, 0.0006), c - 0.015, c + 0.015, lambda P, N: mix(WOOD, C("b98450"), 0.4 + 0.6 * noise(P * V(0.4, 1, 1), 0.006, 2)), 0.0008, 420, rough=0.55, shade=0.003), cords([[c + V(-0.0028, 0, -0.0015), c + V(0.0028, 0, -0.0015)]], CREAM, 0.0012)]
    made += button(onto(lid, (0, 1.063, -0.32), (0, 0, 1), 0.002), 0.0085)
    # Two leather straps down over the flap, buttoned.
    for x in (-0.084, 0.084):
        p = lying(union(body, flap), [(x, y) for y in np.linspace(1.262, 1.098, 14)], 0.0020)
        made.append(cords([p], CORD, 0.0019, 6, wide=4.4, out=(0, 0, -1))); made += button(p[-3] + V(0, 0, -0.0035), 0.0082)
    # A striped quilt rolled up on top.
    y, z, r = 1.309, -0.165, 0.045
    o = quilt(y, z, r, 0.160, [(0.0, 0.011, ROSE), (0.022, 0.0025, GOLD), (0.042, 0.007, BLUE), (0.056, 0.0025, BLUE), (0.114, 0.007, BLUE), (0.130, 0.0025, GOLD), (0.145, 0.007, ROSE)], CREAM)
    made.append(o); made += bands(y, z, r + 0.001, CORD)
    return join(made, "linen_backpack")


# ---------------------------------------------------------------- the charms: hung by a string from (0, 0, 0)

def string(length, color=CORD, r=0.0011):
    a = np.linspace(0, 2 * np.pi, 11)
    return [cords([[(0, 0.002, 0), (0.0006, -length * 0.5, 0), (0, -length, 0)]], color, r, 5), cords([[(np.cos(t) * 0.0042, -0.003 + np.sin(t) * 0.0042, 0) for t in a]], BRASS, 0.0009, 5, 0.35, 0.8)]


def bead(y, color, r=0.0045):
    return part(ball((0, y, 0), (r, r * 0.85, r)), (-.01, y - .01, -.01), (.01, y + .01, .01), flat(color), 0.0009, 90, rough=0.45, shade=0.004, dark=0.8)


def bit(f, size, low, paint, tris=400, voxel=0.0009, rough=0.7, metal=0.0, **k):
    return part(f, (-size, low, -size), (size, 0.0, size), paint, voxel, tris, rough, metal, shade=0.006, dark=0.65, **k)


def acorn():
    y = -0.030
    nut = blend(0.004, ball((0, y - 0.010, 0), (0.0098, 0.0125, 0.0098)), limb((0, y - 0.018, 0), (0, y - 0.0245, 0), 0.0030, 0.0008))
    cap = cut(ball((0, y - 0.002, 0), (0.0122, 0.0095, 0.0122)), lambda P: y - 0.004 - P[:, 1])
    dimple = lambda P: cap(P) + 0.0007 * np.sin(np.arctan2(P[:, 2], P[:, 0]) * 14 + P[:, 1] * 900) * np.sin(P[:, 1] * 1500)
    return string(0.024) + [bead(-0.016, ROSE), bit(nut, 0.015, -0.06, lambda P, N: mix(C("c98a3f"), C("a5682c"), 0.4 + 0.6 * noise(P * V(1, 0.2, 1), 0.006, 2)), rough=0.35), bit(union(dimple, limb((0, y + 0.004, 0), (0, y + 0.010, 0), 0.0024, 0.0018)), 0.015, -0.045, flat(C("7a5230"), 0.2, 0.004), 420)]


def feather():
    def f(P):
        t = np.clip((-0.020 - P[:, 1]) / 0.052, 0, 1); w = 0.0125 * np.sin(np.pi * np.clip(t * 0.93 + 0.05, 0, 1)) ** 0.7
        w = w - 0.0030 * step(0.90, 1.0, np.sin(P[:, 1] * 250 + np.abs(P[:, 0]) * 170 + np.sign(P[:, 0]) * 1.3)) * step(0.15, 0.3, t) * step(0.85, 0.7, t)
        bend = 0.006 * t * t
        return np.maximum(np.maximum(np.abs(P[:, 0]) - w, np.abs(P[:, 2] - bend - 0.12 * np.abs(P[:, 0])) - 0.0011), np.maximum(-0.074 - P[:, 1], P[:, 1] + 0.020)) * 0.7
    def paint(P, N):
        t = (-0.020 - P[:, 1]) / 0.052; c = mix(C("5f9fcf"), C("2f5f93"), t)
        c = mix(c, C("1f2f48"), 0.85 * step(0.55, 0.9, np.sin(P[:, 1] * 620 + np.abs(P[:, 0]) * 180)) * step(0.25, 0.4, t)); return mix(c, C("fbf6ea"), step(0.90, 0.97, t) + step(0.0014, 0.0008, np.abs(P[:, 0])))
    return string(0.020) + [bead(-0.012, C("7fae8a")), bead(-0.019, GOLD, 0.0036), bit(f, 0.018, -0.080, paint, 1300, 0.0006)]


def paw():
    y = -0.034; disc = lambda P: np.maximum(np.hypot(P[:, 0], P[:, 1] - y) - 0.0165, np.abs(P[:, 2]) - 0.0032) - 0.0008
    pads = union(*[ball((a, y + b, s * 0.0040), (r, r * k, 0.0010)) for s in (-1, 1) for a, b, r, k in ((0, -0.004, 0.0062, 0.8), (-0.0088, 0.0015, 0.0025, 1.3), (-0.0034, 0.0062, 0.0027, 1.3), (0.0034, 0.0062, 0.0027, 1.3), (0.0088, 0.0015, 0.0025, 1.3))])
    def wood(P, N):
        r = np.hypot(P[:, 0], P[:, 1] - y); return mix(mix(C("e6c797"), C("cfa268"), 0.5 + 0.5 * np.sin(r * 2600)), BARK, step(0.0148, 0.0158, r))
    return string(0.0175) + [bit(disc, 0.020, -0.056, wood, 700, 0.0008), bit(pads, 0.014, -0.048, flat(C("5d3a22")), 420, 0.0006)]


def bunny():
    y = -0.034; cloth = lambda P, N: mix(C("f0e6d0"), C("dcc9a4"), 0.35 + 0.4 * noise(P, 0.01, 3))
    head = ball((0, y, 0), (0.0115, 0.0102, 0.0100)); ears = union(*[blend(0.002, limb((s * 0.0050, y + 0.007, 0), (s * 0.0078, y + 0.0205, 0.001), 0.0030, 0.0040, (1, 1, 0.6)), limb((s * 0.0078, y + 0.0205, 0.001), (s * 0.0120, y + 0.0265, 0.001), 0.0040, 0.0024, (1, 1, 0.6))) for s in (-1, 1)])
    trunk = blend(0.004, ball((0, y - 0.0185, 0), (0.0100, 0.0112, 0.0088)), *[limb((s * 0.0075, y - 0.012, -0.001), (s * 0.0135, y - 0.0200, -0.003), 0.0034, 0.0036) for s in (-1, 1)], *[limb((s * 0.0052, y - 0.026, -0.001), (s * 0.0068, y - 0.0340, -0.0035), 0.0040, 0.0044) for s in (-1, 1)])
    out = string(0.026) + [bit(blend(0.002, head, ears, trunk), 0.020, -0.078, cloth, 1300, 0.0008, tex="weave")]
    face = -0.0098
    out.append(bit(union(*[ball((s * 0.0044, y + 0.0015, face + 0.0006), 0.0013) for s in (-1, 1)]), 0.013, -0.045, flat(C("2b2320")), 90, 0.0005, 0.3))
    out.append(bit(ball((0, y - 0.0018, face - 0.0002), (0.0015, 0.0011, 0.0010)), 0.013, -0.045, flat(C("d9857c")), 50, 0.0004))
    out.append(bit(union(*[ball((s * 0.0072, y - 0.0022, face + 0.0022), (0.0020, 0.0014, 0.0009)) for s in (-1, 1)]), 0.013, -0.045, flat(C("eeb0a2")), 80, 0.0005))
    out.append(bit(union(ring((0, y - 0.0098, 0), 1, 0.0072, 0.0021, 1.0), ball((0.0035, y - 0.0145, -0.0098), (0.0022, 0.0046, 0.0012)), ball((-0.0020, y - 0.0140, -0.0100), (0.0020, 0.0038, 0.0012))), 0.013, -0.06, flat(BLUE), 380, 0.0007))
    return out


def bell():
    y = -0.027; f = blend(0.002, cut(ball((0, y, 0), (0.0085, 0.0105, 0.0085)), lambda P: y - 0.0040 - P[:, 1]), ring((0, y - 0.0045, 0), 1, 0.0092, 0.0014))
    return string(0.018, ROSE) + [bit(f, 0.014, -0.045, flat(BRASS, 0.02), 460, 0.0008, 0.3, 0.75), bit(ball((0, y - 0.0068, 0), 0.0032), 0.014, -0.045, flat(C("9a7426")), 60, 0.0007, 0.35, 0.7)]


def tassel():
    def f(P):
        a = np.arctan2(P[:, 2], P[:, 0]); t = np.clip((-0.022 - P[:, 1]) / 0.026, 0, 1); r = np.hypot(P[:, 0], P[:, 2])
        return np.maximum(r - (0.0042 + 0.0034 * t) - 0.0007 * np.sin(a * 11), np.maximum(P[:, 1] + 0.022, -0.048 - 0.0014 * np.sin(a * 7) - P[:, 1])) * 0.8
    return string(0.022, CREAM) + [bead(-0.0205, WOOD, 0.0055), bit(f, 0.012, -0.053, lambda P, N: mix(ROSE, C("a85850"), 0.5 + 0.5 * np.sin(np.arctan2(P[:, 2], P[:, 0]) * 11)), 520, 0.0007), cords([[(np.cos(t) * 0.0050, -0.0275, np.sin(t) * 0.0050) for t in np.linspace(0, 6.283, 11)]], GOLD, 0.0012, 5)]


def mushroom():
    y = -0.030; cap = cut(ball((0, y - 0.004, 0), (0.0150, 0.0135, 0.0150)), lambda P: y - 0.0045 - P[:, 1]); stem = blend(0.003, limb((0, y - 0.004, 0), (0, y - 0.0200, 0), 0.0050, 0.0066))
    top = ball((0, y - 0.004, 0), (0.0150, 0.0135, 0.0150)); dots = []
    for a, h in ((-1.6, 0.35), (-0.6, 0.15), (-2.6, 0.2), (0.4, 0.4), (1.5, 0.3), (2.5, 0.45), (-1.1, 0.75), (-2.3, 0.75), (1.0, 0.8)):
        w = np.sqrt(1 - h * h); dots.append(ball((np.cos(a) * w * 0.0150, y - 0.004 + h * 0.0135, np.sin(a) * w * 0.0150), 0.0024))
    return string(0.0225) + [bit(cap, 0.018, -0.055, flat(C("c8463a")), 560, 0.0009, 0.4), bit(stem, 0.018, -0.062, flat(C("f3e8d2")), 260), bit(both(union(*dots), lambda P: top(P) - 0.0009, 0.0004), 0.018, -0.040, flat(C("fdf6e6"), 0.0), 520, 0.0007)]


def mug():
    y = -0.036; cup = carve(lambda P: np.maximum(np.hypot(P[:, 0], P[:, 2]) - 0.0135, np.abs(P[:, 1] - y) - 0.0130) - 0.0008, lambda P: np.maximum(np.hypot(P[:, 0], P[:, 2]) - 0.0118, y - 0.0115 - P[:, 1]), 0.0005)
    grip = cut(ring((0.0150, y, 0), 2, 0.0078, 0.0017), lambda P: 0.0138 - P[:, 0]); lip = ring((0, y + 0.0132, 0), 1, 0.0134, 0.0012)
    m = [bit(cup, 0.027, -0.056, lambda P, N: mix(C("5f8f8a"), C("4a7571"), 0.4 + 0.4 * noise(P, 0.012, 3)), 760, 0.0008, 0.35), bit(union(grip, lip), 0.028, -0.056, flat(C("f1ead8"), 0.02), 520, 0.0008, 0.35)]
    for o in m:  # hung by its handle, so it tips over
        o.data.transform(__import__("mathutils").Matrix.Translation((0, 0, -0.030)) @ __import__("mathutils").Matrix.Rotation(-1.15, 4, "Y") @ __import__("mathutils").Matrix.Translation((-0.0205, 0, 0.036)))
    return string(0.030) + m


def star():
    y = -0.032; pts = [((0.0165 if k % 2 == 0 else 0.0080) * np.sin(k * np.pi / 5), y + (0.0165 if k % 2 == 0 else 0.0080) * np.cos(k * np.pi / 5)) for k in range(10)]
    return string(0.0165) + [bit(lambda P, g=blade(pts, 0.0040, 0.5, 2): g(P) - 0.0010, 0.020, -0.056, flat(GOLD, 0.02), 520, 0.0008, 0.35, 0.6)]


# which pack each hangs from, and the point it hangs by
CHARMS = {"small_backpack": [(acorn, (0.110, 1.128, -0.258)), (feather, (0.152, 1.198, -0.168)), (paw, (-0.112, 1.128, -0.256))],
          "linen_backpack": [(bunny, (0.113, 1.128, -0.250)), (bell, (-0.104, 1.128, -0.254)), (tassel, (-0.147, 1.152, -0.200))],
          "leather_backpack": [(mug, (0.118, 1.128, -0.258)), (mushroom, (-0.108, 1.132, -0.258)), (star, (-0.140, 1.158, -0.205))]}


if __name__ == "__main__":
    clear()
    for f in (small, linen):
        o = f(); o.data.calc_loop_triangles(); c = np.array([v.co for v in o.data.vertices]); print("MADE", o.name, len(o.data.loop_triangles), c.min(0).round(3), c.max(0).round(3))
    for pack, many in CHARMS.items():
        for f, (x, y, z) in many:
            o = join(f(), "charm_" + f.__name__); o.location = (x, -z, y); o["pack"] = pack; o.data.calc_loop_triangles(); print("MADE", o.name, len(o.data.loop_triangles), "%.0f mm long" % (o.dimensions.z * 1000))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(sys.argv[sys.argv.index("--") + 1]), compress=True)
