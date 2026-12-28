"""The stones, logs, berry bushes and pier of the forest, as models/world/<name>.glb. Only the shapes and the painted
corners are kept from here (moss, soot, shade in the creases): the game adds the surfaces from textures/world.
Run:  blender -b --factory-startup -P tools/blender/make_world.py [-- stones iron logs bush pier road]
then: godot --path . --headless --import"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "world")
MOSS = (0.50, 0.86, 0.28)


def out(name):
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in obs:
        o.select_set(True)
    export(os.path.join(OUT, name + ".glb"))
    print("MADE", name, {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs})


# ---- stones ----

def stone(seed, cuts=13, soft=.07, lump=0.0, tall=1.0):
    """A ball with slices knocked off it, which leaves big flat faces with soft edges."""
    r = np.random.default_rng(seed)
    at = []
    for i in range(cuts):  # spread evenly, then nudged
        y = 1 - 2 * (i + .5) / cuts; a = i * 2.39996 + r.uniform(-.5, .5); w = math.sqrt(1 - y * y)
        n = V(w * math.cos(a), y + r.uniform(-.25, .25), w * math.sin(a)); at.append((n / np.linalg.norm(n), r.uniform(.74, 1.02)))
    big = ball((0, 0, 0), (1.12, 1.08, 1.12))
    extra = ball((r.uniform(-.6, .6), -.35, r.uniform(-.6, .6)), .62)
    cracks = []
    for _ in range(3):
        n = r.normal(size=3); n /= np.linalg.norm(n); m = np.cross(n, r.normal(size=3)); m /= np.linalg.norm(m)
        cracks.append((n.astype(np.float32), r.uniform(-.45, .45), m.astype(np.float32), r.uniform(-.2, .5)))
    def f(P):
        P = P / V(1, tall, 1)
        d = big(P)
        for n, off in at:
            d = -smin(-d, -(P @ n - off), soft)
        if lump:
            d = smin(d, extra(P) + lump, .10)
        d = d + noise(P, .55, seed) * .030 + noise(P, .17, seed + 5) * .010
        near = np.abs(d) < .16
        if near.any():
            Q = P[near]; e = d[near]
            for n, off, m, stop in cracks:  # long cracks that peter out
                gap = np.abs(Q @ n - off + noise(Q, .5, seed + 9) * .06)
                e = e + .075 * np.clip(1 - gap / .055, 0, 1) * step(-.1, .25, Q @ m - stop)
            d[near] = e
        return d
    return f


def stone_paint(f, seed, moss=1.0, base=(1, 1, 1)):
    def paint(P, N):
        c = mix(np.array(base) * .88, np.array(base) * 1.05, .5 + .5 * noise(P, .5, seed + 2))
        edge = np.clip(-(f(P - N * .09) + .09) / .03, -1, 1)  # corners stand out paler, as if worn
        worn = np.clip((f(P + N * .10) - .085) * 40, 0, 1) * .0 + np.clip(edge, 0, 1)
        c = c * (1 + .10 * worn)[:, None]
        low = P[:, 1].min()
        c = c * (.62 + .38 * step(low, low + .75, P[:, 1]))[:, None]  # damp earth at the foot
        green = step(.30, .85, N[:, 1] + .55 * noise(P, .42, seed + 3) + .22 * noise(P, .13, seed + 4) - .30) * moss
        shade = .80 + .25 * (.5 + .5 * noise(P, .09, seed + 6))
        return np.clip(c * (1 - green[:, None]) + np.array(MOSS) * shade[:, None] * green[:, None], 0, 1)
    return paint


def stones():
    clear(); m = material(.9, 0)
    for i in range(6):  # big ones
        f = stone(10 + i, 12 + i % 3 * 2, .06 + .02 * (i % 2), .0 if i % 2 else .02)
        Part(f, (-1.35, -1.25, -1.35), (1.35, 1.25, 1.35), .042, 1100, stone_paint(f, 10 + i, [1, .75, 1, .5, .9, .65][i]), name="big%d" % i, shade=.10, dark=.42).build(m)
    for i in range(6):  # and little ones, which are everywhere
        f = stone(30 + i, 10 + i % 3, .10, .0)
        Part(f, (-1.35, -1.25, -1.35), (1.35, 1.25, 1.35), .075, 170, stone_paint(f, 30 + i, 0), name="small%d" % i, shade=.12, dark=.5).build(m)
    out("stones")


def iron():
    """Dark rock split by seams of ore: rusty where the rain gets at it, bright where it has been knocked."""
    clear()
    for i in range(3):
        r = np.random.default_rng(60 + i)
        body = blend(.10, stone(50 + i, 13, .06), moved(lambda P, g=stone(55 + i, 11, .07): g(P / .58) * .58, (.78, -.30, .42)))
        seams = []
        for k in range(4):
            n = r.normal(size=3); n[1] *= .5; n /= np.linalg.norm(n); seams.append((n.astype(np.float32), r.uniform(-.55, .55), k))
        def vein(P, seams=seams, body=body, i=i):
            d = body(P); e = np.full(len(P), 9., np.float32)
            near = np.abs(d) < .35
            if near.any():
                Q = P[near]; s = np.full(len(Q), 9., np.float32)
                for n, off, k in seams:
                    wide = .075 + .060 * noise(Q, .45, 70 + i * 5 + k)
                    s = np.minimum(s, np.abs(Q @ n - off + noise(Q, .7, 80 + i * 5 + k) * .16 + noise(Q, .2, 90 + k) * .03) - wide)
                e[near] = np.maximum(s * .8, np.abs(d[near] + .01) - .085)
            return e
        ore = chipped(vein, .17, .040, 5 + i)
        lo, hi = (-1.45, -1.3, -1.45), (1.65, 1.3, 1.65)
        hole = carve(body, lambda P, v=vein: v(P) - .025, .03)
        a = Part(hole, lo, hi, .046, 1300, stone_paint(body, 50 + i, .25, (.98, .94, .97)), name="vein%d" % i, shade=.10, dark=.40).build(material(.85, 0))
        def ore_paint(P, N, i=i):
            c = mix((.66, .30, .13), (.95, .52, .22), .5 + .5 * noise(P, .16, 20 + i))
            bright = step(.15, .75, noise(P, .22, 30 + i) + .25 * N[:, 1])
            return mix(c, (1.0, .84, .70), bright)
        b = Part(ore, lo, hi, .040, 1000, ore_paint, name="ore%d" % i, shade=.05, dark=.45, sharp=.55).build(material(.35, .7))
    out("iron")


# ---- things built from rows of corners, with a picture wrapped round them ----

class Skin:
    def __init__(self):
        self.v, self.f, self.uv, self.c, self.m = [], [], [], [], []

    def tube(self, rows, color, mat, wide=1.0, long=1.0, closed=True):
        """rows: a list of rings of points. The picture's height runs along the tube."""
        first = len(self.v); n = len(rows[0]); gone = 0
        for j, row in enumerate(rows):
            if j:
                gone += float(np.linalg.norm(np.mean(row, 0) - np.mean(rows[j - 1], 0)))
            for k in range(n + 1):
                self.v.append(np.array(row[k % n], float)); self.c.append(color(j, k % n, row[k % n])); self.uv.append((k / n * wide, gone / long))
        for j in range(len(rows) - 1):
            for k in range(n):
                a = first + j * (n + 1) + k; b = a + n + 1
                self.f.append((a, a + 1, b + 1, b)); self.m.append(mat)

    def lid(self, ring, middle, color, mat, turn=0.0, size=None):
        first = len(self.v); mid = np.array(middle, float); ring = [np.array(p, float) for p in ring]
        n = np.cross(ring[0] - mid, ring[1] - mid); n /= np.linalg.norm(n)
        side = ring[0] - mid; side = side - n * (side @ n); side /= np.linalg.norm(side); up = np.cross(n, side)
        r = size or max(np.linalg.norm(p - mid) for p in ring) * 2.06
        for p in [mid] + ring:
            q = p - mid; self.v.append(p); self.c.append(color(p)); self.uv.append((.5 + (q @ side) / r, .5 + (q @ up) / r))
        for k in range(len(ring)):
            self.f.append((first, first + 1 + k, first + 1 + (k + 1) % len(ring))); self.m.append(mat)

    def plank(self, size, at, turn, color, mat, long=.9, bevel=.014, r=None, wear=0.0):
        """A board with worn edges, its grain along the longest side."""
        h = np.array(size) / 2; axis = int(np.argmax(size)); o = [i for i in range(3) if i != axis]
        r = r or np.random.default_rng(1); shift = r.random(2)
        steps = np.linspace(-1, 1, 5)
        prof = [(-1, -1, 1, 0), (1, -1, -1, 0), (1, -1, 0, 1), (1, 1, 0, -1), (1, 1, -1, 0), (-1, 1, 1, 0), (-1, 1, 0, -1), (-1, -1, 0, 1)]
        ends = []
        around = 2 * (size[o[0]] + size[o[1]])
        first = len(self.v); n = 8; sag = r.normal(0, wear, (5, 2))
        for j, t in enumerate(steps):
            inset = bevel * .8 if j in (0, 4) else 0
            ring = []; run = 0; last = None
            for k in range(n + 1):
                sx, sy, bx, by = prof[k % n]
                p = np.zeros(3); p[axis] = t * h[axis]
                p[o[0]] = sx * (h[o[0]] - inset) + bx * bevel + sag[j, 0]; p[o[1]] = sy * (h[o[1]] - inset) + by * bevel + sag[j, 1]
                if last is not None:
                    run += np.linalg.norm(p - last)
                last = p
                q = turn @ p + np.array(at); ring.append(q)
                self.v.append(q); self.c.append(color(q, j in (0, 4))); self.uv.append((shift[0] + run / .55, shift[1] + t * h[axis] / long))
            ends.append(ring[:-1])
        flip = np.linalg.det(np.array([np.eye(3)[o[0]], np.eye(3)[o[1]], np.eye(3)[axis]])) < 0
        for j in range(4):
            for k in range(n):
                a = first + j * (n + 1) + k; b = a + n + 1
                self.f.append((a, b, b + 1, a + 1) if flip else (a, a + 1, b + 1, b)); self.m.append(mat)
        for ring, way in ((ends[0], 1), (ends[4], -1)):
            rr = ring[::way] if not flip else ring[::-way]
            self.lid(rr[::-1], np.mean(ring, 0), lambda p: np.array(color(p, True)) * .8, mat, size=1.1)

    def build(self, name, mats, sharp=.7):
        me = bpy.data.meshes.new(name)
        me.from_pydata([(p[0], -p[2], p[1]) for p in self.v], [], self.f)
        ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
        for m in mats:
            me.materials.append(named(m))
        me.polygons.foreach_set("material_index", self.m)
        uv = me.uv_layers.new(name="UVMap"); loops = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", loops)
        uv.data.foreach_set("uv", np.array(self.uv, np.float32)[loops].ravel())
        att = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        att.data.foreach_set("color", np.column_stack([lin(np.clip(np.array(self.c), 0, 1)), np.ones(len(self.v))]).astype(np.float32).ravel())
        me.color_attributes.render_color_index = 0; me.color_attributes.active_color_index = 0
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=sharp)
        return ob


def named(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    a = m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Color"
    m.node_tree.links.new(a.outputs["Color"], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    return m


def log(skin, radius, long, seed, sides=18, rows=13, bend=.012, stubs=(), moss=0.0, soot=0.0, lump=.055, taper=0.0, at=(0, 0, 0), turn=np.eye(3)):
    """A log lying along x, with its middle at 0. The bark stops short of the sawn ends."""
    r = np.random.default_rng(seed); phase = r.uniform(0, 6.28, 6)
    def place(p):
        return np.asarray(turn, float) @ np.asarray(p, float) + np.array(at, float)
    def wide(t, a):
        w = 1 + lump * (np.sin(3 * a + phase[0] + t * 2.2) * .5 + np.sin(5 * a + phase[1] - t * 3) * .35 + np.sin(2 * a + t * 5 + phase[2]) * .4)
        for u, b, big in stubs:
            q = math.hypot((t - u) * long / 2, ((a - b + math.pi) % (2 * math.pi) - math.pi) * radius)
            w += .30 * math.exp(-(q / (big * 1.7)) ** 2)
        return radius * w * (1 - taper * (t * .5 + .5))
    def spine(t):
        return np.array([t * long / 2, bend * math.sin(t * 2.4 + phase[3]), bend * math.cos(t * 2.9 + phase[4])])
    ring = lambda t, k=1.0: [place(spine(t) + np.array([0, math.cos(a), math.sin(a)]) * wide(t, a) * k) for a in np.arange(sides) * 2 * math.pi / sides]
    ts = [-1, -.985] + list(np.linspace(-.95, .95, rows - 4)) + [.985, 1]
    body = [ring(t, .955 if abs(t) == 1 else 1.0) for t in ts]
    def paint(j, k, p):
        q = np.asarray(p) - np.array(at); a = k * 2 * math.pi / sides; up = math.cos(a)
        c = np.array([1., 1., 1.]) * (.78 + .22 * (.5 + .5 * up)) * r.uniform(.92, 1.06)
        g = moss * step(.35, 1.0, np.array([up * .8 + .55 * math.sin(ts[j] * 5 + phase[5]) + .35 * math.sin(ts[j] * 11 + a * 3)]))[0]
        c = c * (1 - g) + np.array(MOSS) * 1.05 * g
        s = soot * step(.0, .9, np.array([ts[j]]))[0]
        return c * (1 - .88 * s)
    skin.tube(body, paint, 0, 1.0 if radius < .12 else 2.0, .85 if radius >= .12 else .5)
    for t, way in ((-1, 1), (1, -1)):
        edge = ring(t, .955)[::way]
        dark = soot if t > 0 else 0
        skin.lid(edge[::-1], place(spine(t) + np.array([t * .004, 0, 0])), lambda p, d=dark: np.array([1., 1., 1.]) * (1 - .9 * d), 1, 0)
    for u, b, big in stubs:  # where a branch was sawn off
        axis = np.array([.35, math.cos(b), math.sin(b)]); axis /= np.linalg.norm(axis); root = spine(u) + np.array([0, math.cos(b), math.sin(b)]) * radius * .9
        s1 = np.cross(axis, [1, 0, 0]); s1 /= np.linalg.norm(s1); s2 = np.cross(axis, s1)
        rows_ = [[place(root + axis * h * big * 2.6 + (s1 * math.cos(k * 2 * math.pi / 9) + s2 * math.sin(k * 2 * math.pi / 9)) * big * w) for k in range(9)] for h, w in ((-.2, 1.25), (.35, 1.0), (.95, .92), (1., .85))]
        skin.tube(rows_, lambda j, k, p: np.array([.9, .9, .9]), 0, .6, .5)
        skin.lid(rows_[-1], place(root + axis * big * 2.62), lambda p: np.array([1., 1., 1.]), 1)


def mushrooms(skin, spots, mat):
    for x, y, z, s in spots:
        base = np.array([x, y, z]); n = 9
        ring = lambda h, w: [base + np.array([math.cos(k * 2 * math.pi / n) * w * s, h * s, math.sin(k * 2 * math.pi / n) * w * s]) for k in range(n)][::-1]
        skin.tube([ring(0, .22), ring(.62, .17)], lambda j, k, p: np.array([.98, .93, .82]), mat)
        cap = [ring(.56, .20), ring(.54, .62), ring(.66, .66), ring(.88, .46), ring(1.0, .16), ring(1.02, .01)]
        tone = [(.90, .80, .66), (.92, .78, .60), (.86, .34, .22), (.90, .38, .24), (.95, .46, .30), (.97, .52, .34)]
        skin.tube(cap, lambda j, k, p: np.array(tone[j]) * (1.0 if j < 2 or (k * 7 + j * 3) % 5 else 1.0), mat)


def logs():
    clear()
    s = Skin(); log(s, .25, 1.70, 3, 20, 15, .012, ((-.55, 1.25, .050), (.42, 4.6, .042)), .75)
    mushrooms(s, [(.62, .02, .245, .075), (.70, -.05, .235, .055), (.545, -.08, .25, .045)], 2)
    s.build("seat0", ["bark", "rings", "paint"])
    s = Skin(); log(s, .245, 1.70, 8, 20, 15, .016, ((.25, 1.1, .055), (-.35, 5.1, .040)), .55)
    mushrooms(s, [(-.66, -.03, .24, .07), (-.58, -.09, .235, .05)], 2)
    s.build("seat1", ["bark", "rings", "paint"])
    s = Skin()  # what burns in the campfire: five logs leaning together, black at the top
    r = np.random.default_rng(5)
    for i in range(5):
        a = i * 2 * math.pi / 5 + r.uniform(-.12, .12); tilt = .72 + r.uniform(-.06, .06)
        way = np.array([-math.cos(a) * math.cos(tilt), math.sin(tilt), -math.sin(a) * math.cos(tilt)])
        side = np.cross([0, 1, 0], way); side /= np.linalg.norm(side)
        t = np.column_stack([way, np.cross(side, way) * -1, side]); t = np.column_stack([way, np.cross(way, side) * -1, side])
        if np.linalg.det(t) < 0:
            t[:, 2] *= -1
        log(s, .088 + r.uniform(-.008, .010), .84, 20 + i, 11, 9, .010, ((-.3, 1.0 + i, .024),) if i % 2 else (), 0, .92, .07, .10, np.array([math.cos(a) * .27, .27, math.sin(a) * .27]), t)
    s.build("fire", ["bark", "rings"])
    s = Skin(); log(s, .12, .80, 12, 13, 9, .008, ((.3, 1.0, .030),), .25)  # one log to carry
    s.build("wood", ["bark", "rings"])
    out("logs")


# ---- berry bushes ----

def bush():
    clear()
    for i in range(3):
        r = np.random.default_rng(100 + i)
        lumps = [((0, .46, 0), .50), ((.46, .31, .10), .37), ((-.43, .33, -.08), .39), ((.06, .30, .43), .36), ((-.05, .31, -.43), .37), ((.24, .58, -.20), .26), ((-.22, .60, .18), .25)]
        lumps = [(np.array(c) + r.uniform(-.05, .05, 3), q) for c, q in lumps]
        verts, norms, cols, faces = [], [], [], []
        def add(p, n, c):
            verts.append(p); norms.append(n / np.linalg.norm(n)); cols.append(c); return len(verts) - 1
        middle = np.array([0, .30, 0])
        # A dark heart, so no light shows through.
        for c, q in lumps:
            nx, ny = 9, 5; first = len(verts)
            for j in range(ny + 1):
                for k in range(nx):
                    a, b = k * 2 * math.pi / nx, j * math.pi / ny; n = np.array([math.sin(b) * math.cos(a), math.cos(b), math.sin(b) * math.sin(a)])
                    p = c + n * q * .80; p[1] = max(p[1], .0); add(p, n + [0, .01, 0], np.array([.13, .29, .11]))
            for j in range(ny):
                for k in range(nx):
                    a0 = first + j * nx + k; a1 = first + j * nx + (k + 1) % nx; faces.append((a0, a1, a1 + nx, a0 + nx))
        spots = []
        for c, q in lumps:
            many = int(620 * q * q)
            for k in range(many):
                y = 1 - 2 * (k + .5) / many; a = k * 2.39996 + r.uniform(-.2, .2); w = math.sqrt(max(1 - y * y, 0)); n = np.array([w * math.cos(a), y, w * math.sin(a)])
                p = c + n * q * r.uniform(.84, 1.06)
                if p[1] < .03 or any(np.linalg.norm(p - c2) < q2 * .80 for c2, q2 in lumps):
                    continue
                away = p - middle; away /= np.linalg.norm(away)
                spots.append((p, n, away))
        for p, n, away in spots:
            face = n * .8 + away * .5 + r.normal(0, .33, 3) + np.array([0, .25, 0]); face /= np.linalg.norm(face)
            tip = np.cross(face, r.normal(size=3)); tip = tip / np.linalg.norm(tip) + np.array([0, -.35, 0]) + away * .35
            tip -= face * (tip @ face) * .8; tip /= np.linalg.norm(tip); side = np.cross(face, tip)
            long = r.uniform(.130, .200); wide = long * r.uniform(.32, .40)
            up = .5 + .5 * n[1]; tone = r.uniform(.82, 1.18) * (.62 + .52 * up) * (.78 + .30 * min(p[1] / .8, 1))
            col = np.array([.235, .47, .185]) * tone + np.array([.10, .07, .0]) * max(r.normal(0, .5), 0) * up
            soft = away * .75 + face * .45
            rib = col * 1.28
            a = add(p - tip * long * .35, soft, col * .72)
            m = add(p + tip * long * .15 - face * .014, soft, rib)
            l = add(p + tip * long * .12 + side * wide, soft + side * .35, col); s_ = add(p + tip * long * .12 - side * wide, soft - side * .35, col * .94)
            e = add(p + tip * long * .72 - face * .022, soft + tip * .2, col * 1.15)
            faces += [(a, m, l), (a, s_, m), (m, e, l), (m, s_, e)]
        me = bpy.data.meshes.new("leaves%d" % i); me.from_pydata([(v[0], -v[2], v[1]) for v in verts], [], faces)
        ob = bpy.data.objects.new("leaves%d" % i, me); bpy.context.scene.collection.objects.link(ob); me.materials.append(named("leaves"))
        att = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        att.data.foreach_set("color", np.column_stack([lin(np.clip(np.array(cols), 0, 1)), np.ones(len(cols))]).astype(np.float32).ravel())
        me.color_attributes.render_color_index = 0; me.color_attributes.active_color_index = 0
        for q in me.polygons:
            q.use_smooth = True
        me.normals_split_custom_set_from_vertices([(n[0], -n[2], n[1]) for n in norms])
        # Berries hang in little bunches on the outside, each with a tiny crown.
        s = Skin(); outer = [t for t in spots if t[1] @ t[2] > .45 and t[0][1] > .14]; r.shuffle(outer); had = []
        for p, n, away in outer:
            if len(had) >= 15:
                break
            if any(np.linalg.norm(p - h) < .21 for h in had):
                continue
            had.append(p)
            for k in range(3):
                off = np.cross(away, [0, 1, 0.01]); off /= np.linalg.norm(off)
                c = p + away * .045 + off * [-.040, .042, .0][k] + np.array([0, [.0, .012, -.050][k], 0]); q = [.045, .041, .043][k]
                axis = away * .6 + np.array([0, -.8, 0]); axis /= np.linalg.norm(axis); s1 = np.cross(axis, [.3, .1, 1]); s1 /= np.linalg.norm(s1); s2 = np.cross(axis, s1)
                rows = []
                for b in np.linspace(.12, math.pi - .05, 5):
                    rows.append([c - axis * math.cos(b) * q + (s1 * math.cos(u) + s2 * math.sin(u)) * math.sin(b) * q for u in np.arange(7) * 2 * math.pi / 7])
                s.tube(rows, lambda j, k_, p_: np.array([1., 1., 1.]) * [.62, .85, 1., 1., .55][j], 0)
        s.build("berries%d" % i, ["berry"], 3.2)
    out("bush")


# ---- the pier ----

def pier():
    """Built to the sizes in scripts/pier.gd: its shore end at 0, out along z, the boards' tops at 0.24."""
    LONG, TOP = 7.2, .24
    clear(); r = np.random.default_rng(41); s = Skin()
    wet = lambda y: step(-.42, .0, np.array([y]))[0]
    tones = [np.array(t) for t in ((.84, .74, .60), (.74, .67, .57), (.92, .81, .65), (.72, .69, .63))]
    def board(tone):
        return lambda p, end: tone * (.90 if end else 1.0)
    s.plank((1.45, .09, .36), (.03, .10, -.22), ry(.02), board(tones[1]), 0, r=r, wear=.004)
    for side in (-1, 1):
        s.plank((.13, .15, LONG - .1), (side * .62, TOP - .145, LONG / 2), np.eye(3), lambda p, e: np.array([.46, .36, .28]), 0, r=r)
    many = int(LONG / .3); each = LONG / many
    for i in range(many):
        wide = 1.70 + r.uniform(-.09, .07); z = (i + .5) * each; x = r.uniform(-.03, .03); y = TOP - .034 + r.uniform(-.009, .003); tone = tones[r.integers(4)] * r.uniform(.90, 1.08)
        s.plank((wide, .068, .272 + r.uniform(-.012, .008)), (x, y, z), ry(r.uniform(-.022, .022)) @ rz(r.uniform(-.009, .009)), board(tone), 0, r=r, wear=.0025)
        for side in (-1, 1):  # nails
            for dz in (-.07, .07):
                c = np.array([side * .62 + r.uniform(-.012, .012), y + .036, z + dz + r.uniform(-.01, .01)]); ring = [c + np.array([math.cos(k * math.pi / 3), 0, math.sin(k * math.pi / 3)]) * .013 for k in range(6)]
                s.lid(ring[::-1], c + [0, .006, 0], lambda p: np.array([.30, .27, .27]), 2)
    for i in range(5):
        z = .35 + i * (LONG - .5) / 4; tall = .62 if i == 4 else .30 if i % 2 == 0 else .12
        for side in (-1, 1):
            low, high = -1.9, TOP + tall; lean = r.uniform(-.03, .03, 2); n = 12; ph = r.uniform(0, 6)
            ys = [low, -.9, -.35, -.05, .12, high - .05, high]
            def ring(y, k=1.0):
                rad = (.100 - .012 * (y - low) / (high - low)) * k
                return [np.array([side * .86 + lean[0] * (y - TOP) + math.cos(-q) * rad * (1 + .05 * math.sin(3 * q + ph + y * 3)), y, z + lean[1] * (y - TOP) + math.sin(-q) * rad * (1 + .05 * math.cos(2 * q + ph))]) for q in np.arange(n) * 2 * math.pi / n]
            def post(j, k, p):
                c = np.array([.60, .47, .36]) * (.42 + .58 * wet(p[1])); slime = (1 - abs(p[1] + .16) / .22) if abs(p[1] + .16) < .22 else 0
                return c * (1 - .6 * slime) + np.array([.34, .46, .22]) * .6 * slime
            s.tube([ring(y, .86 if y == high else 1.0) for y in ys], post, 0, 1.0, .9)
            s.lid(ring(high, .86), np.mean(ring(high), 0) + [0, .012, 0], lambda p: np.array([1., .95, .88]), 1)
            if tall > .2:  # a few turns of rope, with the end hanging down
                turns = 4 if i == 4 else 3; pts = []
                for q in np.linspace(0, turns * 2 * math.pi, turns * 12):
                    y = TOP + tall * .50 + q / (2 * math.pi) * .036; rad = .100 + .014
                    pts.append(np.array([side * .86 + lean[0] * (y - TOP) + math.cos(q) * rad, y, z + lean[1] * (y - TOP) + math.sin(q) * rad]))
                last = pts[0]; pts = [last + np.array([side * .035, -.17, .02]), last + np.array([side * .035, -.09, .012]), last + np.array([side * .012, -.02, .0])] + pts
                rows = []
                for j, p in enumerate(pts):
                    d = pts[min(j + 1, len(pts) - 1)] - pts[max(j - 1, 0)]; d /= np.linalg.norm(d); a1 = np.cross(d, [0, 1, 0.01]); a1 /= np.linalg.norm(a1); a2 = np.cross(d, a1); w = .019 if j else .027
                    rows.append([p + (a1 * math.cos(u) + a2 * math.sin(u)) * w for u in np.arange(6) * 2 * math.pi / 6])
                s.tube(rows, lambda j, k, p: np.array([.86, .76, .55]) * (.80 + .2 * ((j + k) % 2)), 2)
    s.build("pier", ["wood", "rings", "paint"], .6)
    out("pier")


# ---- beside the road to the trader ----

UPRIGHT = np.array([[0, -1, 0], [1, 0, 0], [0, 0, 1]], float)  # turns something lying along x to stand on end


def road():
    clear(); METAL = np.array([.23, .21, .22])
    grey = lambda v: (lambda p, end: np.array([.78, .70, .60]) * v)
    # A lamp on a crooked post. The lantern hangs at (0.34, 1.27, 0) and the game puts a candle in it.
    s = Skin(); log(s, .062, 1.85, 31, 11, 9, .022, ((.1, 2.4, .022),), 0, 0, .06, .16, (0, .72, 0), UPRIGHT)
    s.plank((.56, .055, .055), (.17, 1.50, 0), rz(.05), grey(.95), 3, r=np.random.default_rng(2), bevel=.008)
    s.plank((.34, .040, .040), (.13, 1.37, 0), rz(.78), grey(.85), 3, r=np.random.default_rng(3), bevel=.007)
    c = np.array([.34, 1.27, 0])
    def bar(a, b, w=.007):
        a, b = np.array(a, float) + c, np.array(b, float) + c; d = (b - a) / np.linalg.norm(b - a); u = np.cross(d, [.3, .2, 1]); u /= np.linalg.norm(u); v = np.cross(d, u)
        s.tube([[q + (u * math.cos(k * math.pi / 2) + v * math.sin(k * math.pi / 2)) * w for k in range(4)] for q in (a, b)], lambda j, k, p: METAL, 2)
    for k in range(4):
        x, z = [(-1, -1), (1, -1), (1, 1), (-1, 1)][k]; x2, z2 = [(-1, -1), (1, -1), (1, 1), (-1, 1)][(k + 1) % 4]; q = .068
        bar((x * q, -.095, z * q), (x * q * .92, .075, z * q * .92)); bar((x * q, -.02, z * q), (x2 * q, -.02, z2 * q), .004)
    s.plank((.165, .022, .165), c + [0, -.105, 0], np.eye(3), lambda p, e: METAL * 1.1, 2, bevel=.005)
    roof = [[c + np.array([sx * w, y, sz * w]) for sx, sz in ((-1, -1), (-1, 1), (1, 1), (1, -1))][::-1] for w, y in ((.10, .072), (.095, .088), (.030, .135), (.022, .150))]
    s.tube(roof, lambda j, k, p: METAL * (1.0 + .15 * j), 2); s.lid(roof[-1], c + [0, .152, 0], lambda p: METAL * 1.4, 2); s.lid(roof[0][::-1], c + [0, .072, 0], lambda p: METAL * .7, 2)
    ring = [c + np.array([math.cos(q) * .024, .172 + math.sin(q) * .028, 0]) for q in np.linspace(0, 2 * math.pi, 11)]
    for a, b in zip(ring, ring[1:]):
        bar(a - c, b - c, .005)
    s.build("lamp", ["bark", "rings", "paint", "wood"])

    # A signpost: an arrow of old board, pointing along +x.
    s = Skin(); log(s, .070, 1.75, 35, 11, 9, .016, (), .3, 0, .06, .10, (0, .62, 0), UPRIGHT)
    for y, long, turn, tone in ((1.22, .74, .04, 1.0), ):
        t = rz(turn); h = .115; z = .085
        outline = [(-.30, -h), (long * .62, -h * .96), (long * .62, -h * 1.45), (long * .62 + .24, .0), (long * .62, h * 1.45), (long * .62, h * .96), (-.30, h), (-.26, h * .3), (-.31, .0), (-.27, -h * .4)]
        front = [t @ np.array([x, q, .022]) + np.array([0, y, z]) for x, q in outline]; back = [t @ np.array([x, q, -.022]) + np.array([0, y, z]) for x, q in outline]
        n = len(outline); first = len(s.v)
        for ring, way in ((front, 1), (back, -1)):
            at = len(s.v); mid = t @ np.array([.2, 0, .022 * way]) + np.array([0, y, z])
            for p, (x, q) in zip([mid] + ring, [(.2, 0)] + outline):
                s.v.append(p); s.c.append(np.array([.92, .80, .62]) * tone); s.uv.append((q / .6 + .3, x / .9))
            for k in range(n):
                a, b = at + 1 + k, at + 1 + (k + 1) % n; s.f.append((at, a, b) if way > 0 else (at, b, a)); s.m.append(3)
        at = len(s.v)
        for k in range(n + 1):
            for p in (front[k % n], back[k % n]):
                s.v.append(p); s.c.append(np.array([.66, .54, .40])); s.uv.append((p[2], k * .13))
        for k in range(n):
            a = at + k * 2; s.f.append((a, a + 1, a + 3, a + 2)); s.m.append(3)
        for x in (-.03, .04):
            m = t @ np.array([x, .03 * (1 if x > 0 else -1), .028]) + np.array([0, y, z]); s.lid([m + np.array([math.cos(k * math.pi / 3), math.sin(k * math.pi / 3), 0]) * .016 for k in range(6)], m + [0, 0, .008], lambda p: METAL, 2)
    s.build("sign", ["bark", "rings", "paint", "wood"])

    # Two bits of old fence, one with its lower rail fallen.
    for i in range(2):
        s = Skin(); r = np.random.default_rng(50 + i)
        for x in (-.95, .95):
            t = rz(r.uniform(-.08, .08)) @ rx(r.uniform(-.08, .08)) @ UPRIGHT
            log(s, .068, 1.12, 40 + i * 3 + int(x > 0), 10, 6, .010, (), .5, 0, .06, .08, (x, .30, 0), t)
        log(s, .046, 2.35, 44 + i, 9, 9, .020, ((.3, 1.1, .018),), .35, 0, .05, .12, (.02, .66, .085), rz(.03))
        log(s, .044, 2.25, 47 + i, 9, 9, .022, (), .5, 0, .05, .12, (-.05, .36, .085) if i == 0 else (.10, .22, .16), rz(-.02) if i == 0 else rz(.32) @ ry(-.10))
        s.build("fence%d" % i, ["bark", "rings"])
    out("road")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for w in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["stones", "iron", "logs", "bush", "pier", "road"]):
        globals()[w]()
