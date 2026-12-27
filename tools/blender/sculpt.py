"""A little sculpting kit for Blender. Shapes are distance functions (how far is this point from the
surface?), which blend into each other smoothly like clay. They become meshes, get trimmed down so
the iPads can draw them, and are painted per corner with soft shadows in the creases.

Everything here uses the game's directions: x to the side, y up, z forward."""
import os, bpy, numpy as np, openvdb
from concurrent.futures import ThreadPoolExecutor

V = lambda *a: np.array(a, dtype=np.float32)


# ---- shapes: each returns f(P) -> distance, for P of shape (N, 3)

def ball(c, r):
    c = V(*c); r = V(*(r if hasattr(r, "__len__") else (r, r, r)))
    def f(P):
        q = (P - c) / r
        k0 = np.linalg.norm(q, axis=1); k1 = np.linalg.norm(q / r, axis=1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
    return f


def limb(a, b, ra, rb, flat=(1.0, 1.0, 1.0)):
    """A rounded cone from a to b. `flat` squashes it along each axis."""
    a = V(*a); b = V(*b); s = V(*flat)
    def f(P):
        p = (P - a) / s; d = (b - a) / s
        t = np.clip(p @ d / max(float(d @ d), 1e-9), 0, 1)
        return (np.linalg.norm(p - t[:, None] * d, axis=1) - (ra + (rb - ra) * t)) * float(s.min())
    return f


def path(points, radii):
    """A tube through many points, with a radius at each."""
    pts = [V(*p) for p in points]
    rad = list(radii) if hasattr(radii, "__len__") else [radii] * len(pts)
    def f(P):
        best = None
        for i in range(len(pts) - 1):
            d = pts[i + 1] - pts[i]; p = P - pts[i]
            t = np.clip(p @ d / max(float(d @ d), 1e-9), 0, 1)
            v = np.linalg.norm(p - t[:, None] * d, axis=1) - (rad[i] + (rad[i + 1] - rad[i]) * t)
            best = v if best is None else np.minimum(best, v)
        return best
    return f


def curve(points, n=6):
    """More points along a smooth curve through a few."""
    p = [np.array(q, dtype=float) for q in points]; out = []
    for i in range(len(p) - 1):
        a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [p[-1]]


def tube(points, n=6):
    """A tube through points of (x, y, z, radius) that swells and narrows smoothly, like an arm or a leg."""
    line = curve(points, n)
    return path([q[:3] for q in line], [float(q[3]) for q in line])


def pleat(t):
    """Folds in cloth: round on top, sharp where they meet. One fold for every full turn of t."""
    return 1 - 2 * np.abs(np.sin(t * 0.5))


def box(c, half, round_=0.0, turn=None):
    c = V(*c); h = V(*half) - round_
    def f(P):
        p = P - c
        if turn is not None:
            p = p @ turn
        q = np.abs(p) - h
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - round_
    return f


def ring(c, axis, R, r, squash=1.0):
    """A torus round `axis` (0, 1 or 2)."""
    c = V(*c); o = [i for i in range(3) if i != axis]
    def f(P):
        p = P - c
        q = np.sqrt(p[:, o[0]] ** 2 + p[:, o[1]] ** 2) - R
        return np.sqrt(q * q + (p[:, axis] / squash) ** 2) - r
    return f


def poly2(points, u, v):
    """Signed distance to a flat outline drawn in the (z, y) plane."""
    n = len(points); d = np.full(u.shape, 1e9, np.float32); s = np.ones(u.shape, np.float32)
    for i in range(n):
        ax, ay = points[i]; bx, by = points[i - 1]
        ex, ey = bx - ax, by - ay; wx, wy = u - ax, v - ay
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-12), 0, 1)
        d = np.minimum(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
        c1, c2, c3 = v >= ay, v < by, ex * wy > ey * wx
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * np.sqrt(d)


def blade(outline, thick, slope, axis=0, at=0.0, edge=0.001):
    """A plate with the given outline that thins toward its rim: `slope` is how fast. The outline is in
    the plane across `axis`: for 0 it is (z, y), for 1 it is (z, x), for 2 it is (x, y)."""
    o = {0: (2, 1), 1: (2, 0), 2: (0, 1)}[axis]
    def f(P):
        d = poly2(outline, P[:, o[0]], P[:, o[1]])
        half = np.minimum(np.maximum(-d, 0) * slope + edge, thick)
        side = np.abs(P[:, axis] - at) - half
        return np.maximum(side / np.sqrt(1 + slope * slope), d)
    return f


# ---- joining them

def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def blend(k, *fs):
    def f(P):
        d = fs[0](P)
        for g in fs[1:]:
            d = smin(d, g(P), k)
        return d
    return f


def union(*fs):
    return lambda P: np.minimum.reduce([g(P) for g in fs])


def carve(a, b, k=0.004):
    return lambda P: -smin(-a(P), b(P), k)


def both(a, b, k=0.004):
    return lambda P: -smin(-a(P), -b(P), k)


def grow(a, by):
    return lambda P: a(P) - by


def shell(a, thick):
    return lambda P: np.abs(a(P)) - thick


def mirror(f):
    """Makes the shape twice, on both sides of x = 0."""
    return lambda P: f(np.column_stack([np.abs(P[:, 0]), P[:, 1:]]))


def turned(f, m, c=(0, 0, 0)):
    """The shape turned by the 3x3 matrix `m` around c."""
    c = V(*c); m = np.asarray(m, np.float32)
    return lambda P: f((P - c) @ m + c)


def moved(f, by):
    by = V(*by)
    return lambda P: f(P - by)


def rx(a): c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], np.float32)
def ry(a): c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], np.float32)
def rz(a): c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], np.float32)


def noise(P, size, seed=0):
    """Smooth random bumps between -1 and 1, about `size` metres across."""
    rng = np.random.default_rng(seed); out = np.zeros(len(P), np.float32)
    for k in range(5):
        w = rng.normal(size=3); w = w / np.linalg.norm(w) * (4.4 / size) * (0.7 + 0.25 * k)
        out += np.sin(P @ w.astype(np.float32) + rng.uniform(0, 6.28)) / 5 * 1.7
    return out


def chipped(f, size, deep, seed=1):
    """Knapped stone: the surface breaks up into flat flakes about `size` metres across."""
    rng = np.random.default_rng(seed)
    def g(P):
        d = f(P)
        near = np.abs(d) < deep * 3
        if near.any():
            Q = P[near]
            cell = np.floor(Q / size).astype(np.int32)
            best = np.full(len(Q), 1e9, np.float32); cut = np.zeros(len(Q), np.float32)
            for i in (-1, 0, 1):
                for j in (-1, 0, 1):
                    for k in (-1, 0, 1):
                        c = cell + np.array([i, j, k])
                        h = np.stack([_hash(c, seed + n) for n in range(6)], axis=1)
                        o = Q - (c + h[:, :3]) * size
                        r = (o * o).sum(axis=1)
                        flake = (o * (h[:, 3:] * 2 - 1)).sum(axis=1) / size * deep * 1.6 + h[:, 0] * deep * 0.5
                        t = r < best
                        best = np.where(t, r, best); cut = np.where(t, flake, cut)
            d = d.copy(); d[near] += np.clip(cut, -deep, deep)
        return d
    return g


def _hash(c, n):
    v = np.sin((c * np.array([127.1, 311.7, 74.7])).sum(axis=1) + n * 57.3) * 43758.5453
    return (v - np.floor(v)).astype(np.float32)


# ---- turning a shape into a painted mesh

def lin(c):
    c = np.asarray(c, dtype=np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def mix(a, b, t):
    t = np.clip(t, 0, 1)[:, None]
    return np.asarray(a, np.float32) * (1 - t) + np.asarray(b, np.float32) * t


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Part:
    """One painted piece. paint(P, N) gives a colour (0 to 1, as on screen) for every corner."""
    def __init__(self, f, lo, hi, voxel, tris, paint, rough=0.8, metal=0.0, name="part", sharp=None, shade=0.03, weights=None, dark=0.55, keep=None, tex=None):
        self.__dict__.update(locals())

    def build(self, material):
        lo = np.array(self.lo, np.float32); hi = np.array(self.hi, np.float32); vx = self.voxel
        n = np.ceil((hi - lo) / vx).astype(int) + 1
        xs, ys, zs = [lo[i] + np.arange(n[i], dtype=np.float32) * vx for i in range(3)]
        vol = np.empty(n, np.float32)
        yy, zz = np.meshgrid(ys, zs, indexing="ij")
        slab = max(1, 150000 // yy.size)
        def fill(i):
            xx = xs[i:i + slab]
            P = np.column_stack([np.repeat(xx, yy.size), np.tile(yy.ravel(), len(xx)), np.tile(zz.ravel(), len(xx))])
            vol[i:i + slab] = self.f(P).reshape(len(xx), *yy.shape)
        with ThreadPoolExecutor(max(2, min(8, (os.cpu_count() or 4) // 2))) as pool:
            list(pool.map(fill, range(0, n[0], slab)))
        vol = np.clip(vol, -4 * vx, 4 * vx)
        grid = openvdb.FloatGrid(4 * vx)
        grid.copyFromArray(vol)
        pts, tri, quads = grid.convertToPolygons(isovalue=0.0, adaptivity=0.0)
        pts = pts * vx + lo
        faces = [tuple(int(i) for i in q[::-1]) for q in quads] + [tuple(int(i) for i in t[::-1]) for t in tri]
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([(p[0], -p[2], p[1]) for p in pts.astype(float)], [], faces)
        me.validate()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        have = sum(len(p.vertices) - 2 for p in me.polygons)
        if have > self.tris:
            d = ob.modifiers.new("trim", "DECIMATE"); d.ratio = self.tris / have
            if self.keep is not None:  # where to leave more triangles, for a face
                g = ob.vertex_groups.new(name="trim"); much = np.clip(self.keep(pts), 0, 1)
                for k in range(11):
                    g.add(np.nonzero(np.round(much * 10) == k)[0].tolist(), k / 10, "REPLACE")
                d.vertex_group = "trim"; d.invert_vertex_group = True; d.vertex_group_factor = 1.0
            bpy.ops.object.modifier_apply(modifier="trim")
            ob.vertex_groups.clear()
        me = ob.data
        # Outward faces, whatever order the converter used.
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        me.validate()
        for p in me.polygons:
            p.use_smooth = True
        if self.sharp is not None:
            me.set_sharp_from_angle(angle=self.sharp)
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
        no = np.empty(len(me.vertices) * 3, np.float32); me.vertex_normals.foreach_get("vector", no); no = no.reshape(-1, 3)
        P = np.column_stack([co[:, 0], co[:, 2], -co[:, 1]]); N = np.column_stack([no[:, 0], no[:, 2], -no[:, 1]])
        self.P, self.N = P, N
        color = self.paint(P, N)
        ao = np.ones(len(P), np.float32)
        for k in (0.35, 1.0):
            ao = np.minimum(ao, np.clip((self.world(P + N * self.shade * k) if hasattr(self, "world") else self.f(P + N * self.shade * k)) / (self.shade * k), 0, 1) * 0.5 + 0.5)
        color = np.asarray(color, np.float32) * (self.dark + (1 - self.dark) * (ao[:, None] * 2 - 1).clip(0, 1))
        if self.tex:  # darker down in the folds
            color = color * (0.74 + 0.26 * np.clip(self.f(P + N * 0.008) / 0.0072, 0, 1))[:, None]
            uv = me.uv_layers.new(name="UVMap"); size = TILE[self.tex]
            flat = np.empty(len(me.polygons) * 3, np.float32); me.polygons.foreach_get("normal", flat); flat = np.abs(flat.reshape(-1, 3))
            loops = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", loops)
            Q = P[loops]; side = np.repeat((flat[:, 0] > flat[:, 1]), 3); top = np.repeat(flat[:, 2] > 0.8, 3)
            uv.data.foreach_set("uv", (np.column_stack([np.where(side & ~top, Q[:, 2], Q[:, 0]), np.where(top, Q[:, 2], Q[:, 1])]) / size).astype(np.float32).ravel())
        att = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        att.data.foreach_set("color", np.column_stack([lin(np.clip(color, 0, 1)), np.ones(len(P))]).astype(np.float32).ravel())
        me.color_attributes.render_color_index = 0; me.color_attributes.active_color_index = 0
        me.materials.append(material)
        ob.select_set(False)
        return ob


TILE = {"weave": 0.040, "leather": 0.070}  # how many metres one picture covers


def bumps(tex):
    """A small picture of bumps that repeats: woven threads, or the grain of leather."""
    n = 128; y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi
    if tex == "weave":
        k = 14; over = np.sign(np.sin(x * k) * np.sin(y * k)); uneven = 1 + 0.25 * np.sin(x * 3 + 1) * np.sin(y * 2) + 0.2 * np.sin(y * 5 + x)
        h = np.where(over > 0, np.abs(np.sin(x * k)), np.abs(np.sin(y * k))) * uneven * 0.9
    else:
        rng = np.random.default_rng(4); at = rng.random((150, 2)) * n; gy, gx = np.mgrid[0:n, 0:n]
        d = np.stack([np.hypot((gx - a + n / 2) % n - n / 2, (gy - b + n / 2) % n - n / 2) for a, b in at]); d.sort(axis=0)
        h = np.clip((d[1] - d[0]) / 3.5, 0, 1) * 1.3
    nx = np.roll(h, 1, 1) - np.roll(h, -1, 1); ny = np.roll(h, 1, 0) - np.roll(h, -1, 0)
    v = np.stack([nx * 0.55, ny * 0.55, np.ones_like(h)], axis=2); v /= np.linalg.norm(v, axis=2)[:, :, None]
    image = bpy.data.images.new(tex, n, n, alpha=False); image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(np.concatenate([v * 0.5 + 0.5, np.ones((n, n, 1))], axis=2).astype(np.float32).ravel()); image.pack()
    return image


_mats = {}
def material(rough, metal, tex=None):
    key = (round(rough, 2), round(metal, 2), tex)
    if key not in _mats:
        m = bpy.data.materials.new("paint_%d_%d%s" % (rough * 100, metal * 100, "_" + tex if tex else "")); m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
        a = m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Color"
        m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
        if tex:
            t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.get(tex) or bumps(tex)
            n = m.node_tree.nodes.new("ShaderNodeNormalMap"); n.inputs["Strength"].default_value = 0.28 if tex == "weave" else 0.5
            m.node_tree.links.new(t.outputs["Color"], n.inputs["Color"]); m.node_tree.links.new(n.outputs["Normal"], b.inputs["Normal"])
        _mats[key] = m
    return _mats[key]


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()


def join(obs, name):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name; obs[0].data.name = name
    return obs[0]


def export(file, **more):
    bpy.ops.export_scene.gltf(filepath=file, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_animations=False, export_apply=False, **more)
