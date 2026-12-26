"""Every kind of tree, as models/trees/<name>.glb. Each stands on (0, 0, 0) with y up, and has two materials:
"bark" and "leaves". The game swaps in its own (the leaves sway); the colours painted here stay.
Run:  blender -b --factory-startup -P tools/blender/make_trees.py [-- oak1 birch1]
then: godot --path . --headless --import"""
import bpy, math, os, random, sys
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "trees")
V = lambda *a: np.array(a, float)
UP = V(0, 1, 0)


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def mix(a, b, t):
    return np.array(a) * (1 - t) + np.array(b) * t


class Tree:
    def __init__(self, seed):
        self.r = random.Random(seed)
        self.v, self.n, self.c, self.f, self.m = [], [], [], [], []

    def add(self, at, normal, color):
        self.v.append(at); self.n.append(unit(normal)); self.c.append(np.clip(color, 0, 1))
        return len(self.v) - 1

    def face(self, idx, mat, toward=None):
        """`toward` is the side it should be seen from."""
        if toward is not None:
            a, b, c = (self.v[i] for i in idx[:3])
            if np.dot(np.cross(b - a, c - a), toward) < 0:
                idx = idx[::-1]
        self.f.append(list(idx)); self.m.append(mat)

    # ---- wood ----

    def limb(self, points, radii, color, sides=7, marks=None, lumps=0.08):
        """A bent, tapering trunk or branch through some points, closed to a tip."""
        P = [np.array(p, float) for p in points]
        rows = []
        side = unit(np.cross(UP + V(.13, 0, .21), P[1] - P[0]))
        for i, p in enumerate(P):
            along = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
            side = unit(side - along * np.dot(side, along))
            other = np.cross(along, side)
            row = []
            for k in range(sides):
                a = k * math.tau / sides
                out = side * math.cos(a) + other * math.sin(a)
                rough = 1 + self.r.uniform(-lumps, lumps)
                c = np.array(color) * self.r.uniform(.84, 1.12)
                if marks is not None:
                    c = marks(p, k, c)
                row.append(self.add(p + out * radii[i] * rough, out, c))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for k in range(sides):
                j = (k + 1) % sides
                q = [a[k], a[j], b[j], b[k]]
                self.face(q, 0, self.n[a[k]] + self.n[b[j]])
        top = self.add(P[-1] + unit(P[-1] - P[-2]) * radii[-1], P[-1] - P[-2], np.array(color))
        for k in range(sides):
            self.face([rows[-1][k], rows[-1][(k + 1) % sides], top], 0, unit(P[-1] - P[-2]) + self.n[rows[-1][k]])

    def roots(self, r, color, many=4, reach=1.9):
        """Feet spreading into the ground."""
        for i in range(many):
            a = i * math.tau / many + self.r.uniform(-.35, .35)
            d = V(math.cos(a), 0, math.sin(a))
            self.limb([d * r * .45 + UP * r * 1.5, d * r * 1.1 + UP * r * .42, d * r * reach - UP * .10], [r * .42, r * .36, r * .10], color, 5)

    # ---- leaves ----

    def clump(self, at, size, low, high, spread, squash=.82, tufts=44, leaf=.27, detail=2, sag=0.0):
        """A lumpy ball of foliage with leaves standing off it. `spread` = (lowest, highest) of the whole crown, for shading."""
        at = np.array(at, float)
        size_ = V(size, size * squash, size)
        verts, faces = ICO[detail]
        phase = [self.r.uniform(0, 9) for _ in range(6)]
        def bump(d):
            w = sum(math.sin(d[k] * 4.3 + phase[k]) * math.cos(d[(k + 1) % 3] * 3.7 + phase[k + 3]) for k in range(3))
            return 1 + w * .085
        def shade(p, d):
            t = (p[1] - spread[0]) / (spread[1] - spread[0])
            t = np.clip(t * .55 + (d[1] * .5 + .5) * .62 - .12, 0, 1)
            return mix(low, high, t)
        ids = []
        for d in verts:
            p = at + d * size_ * bump(d)
            if sag and d[1] < 0:
                p[1] += d[1] * sag
            ids.append(self.add(p, d + UP * .15, shade(p, d) * self.r.uniform(.90, 1.06)))
        for f in faces:
            self.face([ids[i] for i in f], 1, verts[f[0]] + verts[f[1]] + verts[f[2]])
        for i in range(tufts):
            # Spread evenly over the ball, fewer underneath.
            y = 1 - (i + .5) / tufts * 1.62
            a = i * 2.39996 + phase[0]
            q = math.sqrt(max(1 - y * y, 0))
            d = V(math.cos(a) * q, y, math.sin(a) * q)
            p = at + d * size_ * bump(d) * .97
            if sag and d[1] < 0:
                p[1] += d[1] * sag
            self.leaf(p, d, leaf * self.r.uniform(.75, 1.25), shade(p, d) * self.r.uniform(.92, 1.34))

    def leaf(self, p, out, size, color, droop=.45, thin=.27):
        """One pointed leaf (or spray of them) lying against the crown with its tip lifted off."""
        side = unit(np.cross(out, V(self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-1, 1))))
        along = unit(np.cross(side, out))
        if along[1] > 0:
            along = -along  # tips hang downward
        tip = unit(along + out * .95 - UP * droop)
        a = self.add(p - along * size * .12, out + UP * .1, color * .92)
        b = self.add(p + tip * size * .35 + side * size * thin, out + UP * .1, color)
        c = self.add(p + tip * size, out + UP * .1, color * 1.10)
        d = self.add(p + tip * size * .35 - side * size * thin, out + UP * .1, color)
        self.face([a, b, c, d], 1, out)

    def skirt(self, y, r, tall, points, low, high, spread, droop=.36, sway=.12, turn=0.0):
        """One layer of a fir: boughs coming off the trunk and hanging down at the tips."""
        # Rings from the trunk outward: [how far out, how far down].
        rings = [(0.10, 0.0), (0.52, .40), (1.0, 1.0)]
        rows = []
        for j, (out, down) in enumerate(rings):
            row = []
            for k in range(points * 2):
                a = turn + k * math.pi / points
                tip = k % 2 == 0
                d = V(math.cos(a), 0, math.sin(a))
                far = out if tip or j == 0 else out * (.86 if j == 1 else .66)
                far *= 1 + (self.jag[k] - .5) * sway * 2 * (j > 0)
                low_ = down * tall * (1.0 if tip or j < 2 else .74) + (droop * r * .25 if tip and j == 2 else 0)
                p = V(0, y + tall * .5 - low_, 0) + d * r * far
                t = np.clip((p[1] - spread[0]) / (spread[1] - spread[0]) * .5 + (.62 if tip else .02) * (j / 2) , 0, 1)
                c = mix(low, high, t) * self.r.uniform(.93, 1.07) * (1.0 if j else .62)
                row.append(self.add(p, d * .8 + UP * .75 + V(0, .25 if tip else -.25, 0), c))
            rows.append(row)
        n = points * 2
        for a, b in zip(rows, rows[1:]):
            for k in range(n):
                self.face([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]], 1, self.n[a[k]])
        # A dark underside, so you can't see up through it.
        middle = self.add(V(0, y + tall * .5 - tall * .62, 0), -UP, np.array(low) * .55)
        under = [self.add(self.v[i] + V(0, -.012, 0), -UP + self.n[i] * .3, np.array(low) * .62) for i in rows[-1]]
        for k in range(n):
            self.face([middle, under[k], under[(k + 1) % n]], 1, -UP)

    def save(self, name):
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o)
        me = bpy.data.meshes.new(name)
        me.from_pydata([(p[0], -p[2], p[1]) for p in self.v], [], self.f)
        for mat in ["bark", "leaves"]:
            me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
        me.polygons.foreach_set("material_index", self.m)
        me.polygons.foreach_set("use_smooth", [True] * len(self.f))
        col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.c):
            col.data[i].color = (*c, 1)
        me.normals_split_custom_set_from_vertices([(n[0], -n[2], n[1]) for n in self.n])
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        ob.select_set(True)
        os.makedirs(OUT, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
        tris = sum(len(f) - 2 for f in self.f)
        tall = max(p[1] for p in self.v); wide = max(math.hypot(p[0], p[2]) for p in self.v)
        print("TREE %-8s %5d triangles, %.1f tall, %.1f wide" % (name, tris, tall, wide * 2))


def _ico(detail):
    t = (1 + 5 ** .5) / 2
    v = [unit(V(*p)) for p in [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
         (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(detail - 1):
        seen, out = {}, []
        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in seen:
                v.append(unit(v[a] + v[b])); seen[k] = len(v) - 1
            return seen[k]
        for a, b, c in f:
            x, y, z = mid(a, b), mid(b, c), mid(c, a)
            out += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        f = out
    return v, f


ICO = {1: _ico(1), 2: _ico(2)}

BROWN = (.200, .098, .046); GREY = (.190, .135, .095); PALE = (.80, .77, .70)


def fir(seed, layers, tall, wide, low, high, points=9, start=.75):
    t = Tree(seed)
    t.limb([(0, -.1, 0), (0, start, 0), (.02, tall * .8, 0)], [.21, .15, .04], BROWN, 7)
    t.roots(.20, BROWN, 4, 1.8)
    for i in range(layers):
        k = i / (layers - 1)
        t.jag = [t.r.random() for _ in range(points * 2)]
        r = wide * (1 - k) ** .85 + .20
        h = (tall - start) / layers * 1.75
        y = start + (tall - start) * (k * .86 + .10)
        t.skirt(y, r, h, points if k < .7 else points - 2, low, high, (start - .3, tall), turn=i * .7 + t.r.random() * .4)
    tip = t.add(V(0, tall + .22, 0), UP, np.array(high) * 1.1)
    ring = [t.add(V(math.cos(a) * .13, tall - .28, math.sin(a) * .13), V(math.cos(a), .4, math.sin(a)), high) for a in np.linspace(0, math.tau, 6)[:5]]
    for k in range(5):
        t.face([ring[k], ring[(k + 1) % 5], tip], 1, t.n[ring[k]])
    return t


def fir1(): return fir(1, 6, 4.0, 1.30, (.010, .050, .030), (.070, .185, .060))
def fir2(): return fir(2, 7, 4.7, 1.18, (.012, .058, .036), (.050, .165, .085), 8, .85)
def fir3(): return fir(3, 5, 3.1, 1.25, (.016, .070, .026), (.120, .250, .050), 9, .5)


def pine1():
    """A tall Scots pine: a bare reddish trunk with flat cushions of needles near the top."""
    t = Tree(11)
    bark = (.300, .120, .052)
    t.limb([(0, -.1, 0), (.05, .9, .02), (-.04, 2.1, .05), (.10, 3.2, 0), (.08, 4.1, .02)], [.23, .18, .15, .11, .05], bark, 7,
           lambda p, k, c: mix(c, BROWN, .75 if p[1] < 1.2 else 0))
    t.roots(.21, BROWN)
    low, high = (.014, .066, .036), (.095, .215, .075)
    for a, y, far, s in [(0.4, 2.35, 1.00, .62), (2.6, 2.75, 1.05, .66), (4.6, 3.05, .85, .60), (1.4, 3.45, .75, .62), (3.6, 3.85, .55, .60), (0, 4.35, .05, .74)]:
        end = V(math.cos(a) * far, y + .28, math.sin(a) * far)
        if far > .1:
            t.limb([(.03, y - .15, .02), end * V(.5, 1, .5) - UP * .06, end], [.07, .05, .03], bark, 5)
        t.clump(end + UP * .08, s, low, high, (2.2, 4.8), .48, 44, .27, 2)
    return t


def crown(t, blobs, low, high, spread, **more):
    for x, y, z, s in blobs:
        t.clump((x, y, z), s, low, high, spread, **more)


def oak(seed, low, high, lean=1.0):
    t = Tree(seed)
    t.limb([(0, -.1, 0), (.06 * lean, .7, .02), (-.05 * lean, 1.4, .05), (.03, 2.2, 0)], [.31, .24, .21, .14], GREY, 8, lumps=.11)
    t.roots(.30, GREY, 5, 2.0)
    blobs = []
    for i in range(5):
        a = i * math.tau / 5 + t.r.uniform(-.3, .3)
        far = t.r.uniform(.80, 1.02); y = t.r.uniform(2.05, 2.55)
        end = V(math.cos(a) * far, y, math.sin(a) * far)
        t.limb([(0, 1.35 + (i % 3) * .15, 0), end * V(.55, 1, .55) - UP * .30, end], [.12, .085, .05], GREY, 5)
        blobs.append((*(end + UP * .22), t.r.uniform(.66, .78)))
    blobs += [(.05, 3.05, 0, .98), (-.42, 3.45, .30, .62), (.45, 3.40, -.32, .60)]
    crown(t, blobs, low, high, (1.7, 4.0), tufts=48, leaf=.27)
    return t


def oak1(): return oak(21, (.026, .085, .016), (.200, .330, .045))
def oak2(): return oak(22, (.034, .098, .018), (.150, .285, .055), -1.3)
def maple1(): return oak(23, (.170, .040, .010), (.640, .235, .030), .6)


def birch(seed, bend, low, high):
    """Slim and pale, with dark scars, and airy leaves in small bunches."""
    t = Tree(seed)
    def scars(p, k, c):
        dark = (int(p[1] / .15) * 5 + k * 3) % 11 < 2 or p[1] < .2
        return mix(c, (.045, .038, .034), .88) if dark else c
    P = [(0, -.1, 0)] + [(bend * math.sin(y * .75) * .25, y, bend * .10 * math.cos(y)) for y in np.arange(.18, 3.9, .15)]
    t.limb(P, list(np.linspace(.155, .035, len(P))), PALE, 7, scars, .04)
    t.roots(.14, (.10, .085, .07), 3, 1.7)
    blobs = []
    for i in range(8):
        a = i * 2.4 + seed
        k = i / 7
        y = 1.75 + k * 2.0
        far = .78 - k * .42
        end = V(math.cos(a) * far + bend * math.sin(y * .75) * .25, y + .30, math.sin(a) * far)
        t.limb([(bend * math.sin(y * .75) * .25, y - .15, 0), end], [.038, .018], (.30, .26, .22), 4)
        blobs.append((*end, .52 - k * .07))
    blobs.append((bend * .08, 4.15, 0, .46))
    crown(t, blobs, low, high, (1.5, 4.5), squash=1.0, tufts=34, leaf=.24, detail=1, sag=.12)
    return t


def birch1(): return birch(31, 1.0, (.090, .150, .018), (.420, .480, .070))
def birch2(): return birch(32, -1.4, (.230, .140, .014), (.760, .480, .055))


def willow1():
    """For the waterside: long curtains of leaves hanging from a low, wide crown."""
    t = Tree(41)
    t.limb([(0, -.1, 0), (.12, .7, 0), (.05, 1.5, .06), (.12, 2.3, 0)], [.30, .24, .20, .14], GREY, 8, lumps=.12)
    t.roots(.29, GREY, 5, 2.1)
    low, high = (.040, .115, .024), (.270, .400, .085)
    for i in range(5):
        a = i * math.tau / 5
        t.limb([(.08, 1.7, 0), (math.cos(a) * .5, 2.5, math.sin(a) * .5), (math.cos(a) * .95, 2.65, math.sin(a) * .95)], [.10, .07, .04], GREY, 5)
        t.clump((math.cos(a) * .85, 2.75, math.sin(a) * .85), .62, low, high, (.9, 3.7), .66, 30, .28)
    t.clump((.05, 3.1, 0), .92, low, high, (.9, 3.7), .62, 40, .28)
    for i in range(84):
        a = i * 2.39996
        far = 1.45 - (i % 4) * .17
        d = V(math.cos(a), 0, math.sin(a))
        top = d * far * .93 + UP * (2.78 + (i % 4) * .10)
        long = t.r.uniform(1.1, 1.9)
        side = np.cross(UP, d) * t.r.uniform(.085, .135)
        rows = []
        for k in range(4):
            q = k / 3
            p = top + d * (.18 * math.sin(q * 2.2)) - UP * long * q
            c = mix(high, low, q * .55 + (i % 3) * .18) * t.r.uniform(.92, 1.1)
            w = side * (1 - q * .72) * (1.25 if k == 1 else 1)
            rows.append((t.add(p - w, d + UP * .3, c), t.add(p + w, d + UP * .3, c)))
        for r0, r1 in zip(rows, rows[1:]):
            t.face([r0[0], r0[1], r1[1], r1[0]], 1, d)
    return t


def snag1():
    """An old dead tree, silver-grey, with a little moss."""
    t = Tree(51)
    grey = (.250, .215, .180)
    moss = lambda p, k, c: mix(c, (.075, .135, .030), .8) if k < 3 and p[1] < 1.7 else c
    t.limb([(0, -.1, 0), (.07, .8, 0), (-.05, 1.7, .08), (.12, 2.6, .02), (.05, 3.3, -.05)], [.28, .20, .17, .11, .03], grey, 8, moss, .13)
    t.roots(.27, grey, 5, 2.1)
    for a, y, far, up in [(.5, 1.5, .95, .55), (2.7, 1.9, .90, .75), (4.3, 2.2, .70, .60), (1.6, 2.6, .55, .55), (5.6, 1.2, .50, .25)]:
        d = V(math.cos(a), 0, math.sin(a))
        bend = d * far * .55 + UP * (y + up * .35)
        end = d * far + UP * (y + up)
        t.limb([(0, y - .1, 0), bend, end], [.075, .055, .018], grey, 5)
        t.limb([bend, bend + unit(d + V(-d[2], .6, d[0])) * .38], [.035, .010], grey, 4)
    return t


ALL = [fir1, fir2, fir3, pine1, oak1, oak2, maple1, birch1, birch2, willow1, snag1]
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for make in ALL:
    if not want or make.__name__ in want:
        make().save(make.__name__)
