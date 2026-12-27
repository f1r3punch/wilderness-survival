"""Painted pictures for sculpted models (make_woman.py): lays a mesh out on a picture,
works out a colour and a bump height for every dot from where it is on her body, and builds the Blender mesh."""
import bpy, numpy as np

V = lambda *a: np.array(a, np.float32)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.clip(np.asarray(t, np.float32), 0, 1)[..., None]
    return np.asarray(a, np.float32) * (1 - t) + np.asarray(b, np.float32) * t


def noise(P, size, seed=0):
    """Smooth random bumps between -1 and 1, about `size` metres across."""
    rng = np.random.default_rng(seed); out = np.zeros(len(P), np.float32)
    for k in range(6):
        w = rng.normal(size=3); w = w / np.linalg.norm(w) * (4.4 / size) * (0.6 + 0.2 * k)
        out += np.sin(P @ w.astype(np.float32) + rng.uniform(0, 6.28)) / 6 * 1.8
    return out


class Shape:
    """A mesh as plain arrays. P: corners; faces: lists of corners; uv: a place on the picture for every
    corner of every face. `more` holds anything else known about each corner, such as where it was before posing."""
    def __init__(self, P, faces, uv=None, more=None):
        self.P = np.asarray(P, np.float32); self.faces = [tuple(int(i) for i in f) for f in faces]
        self.uv = None if uv is None else np.asarray(uv, np.float32); self.more = more or {}

    def loops(self):
        return np.fromiter((i for f in self.faces for i in f), int)

    def starts(self):
        return np.concatenate([[0], np.cumsum([len(f) for f in self.faces])]).astype(int)

    def tris(self):
        """Triangles as places in loops()."""
        s = self.starts(); return np.array([(s[k], s[k] + i, s[k] + i + 1) for k, f in enumerate(self.faces) for i in range(1, len(f) - 1)], int)

    def normals(self):
        L = self.loops()[self.tris()]; a, b, c = (self.P[L[:, i]] for i in range(3)); n = np.cross(b - a, c - a)
        out = np.zeros_like(self.P)
        for i in range(3):
            np.add.at(out, L[:, i], n)
        return out / np.maximum(np.linalg.norm(out, axis=1), 1e-9)[:, None]

    def edges(self):
        e = np.array([(f[i], f[(i + 1) % len(f)]) for f in self.faces for i in range(len(f))], int)
        return np.unique(np.sort(e, axis=1), axis=0)

    def rims(self):
        """Edges with a face on one side only."""
        e = np.sort(np.array([(f[i], f[(i + 1) % len(f)]) for f in self.faces for i in range(len(f))], int), axis=1)
        u, n = np.unique(e, axis=0, return_counts=True); return u[n == 1]

    def smoothed(self, what, times, k=0.5, hold=None):
        """`what` (one row per corner) averaged with its neighbours, a number of times."""
        e = self.edges(); n = np.zeros(len(self.P), np.float32); np.add.at(n, e[:, 0], 1); np.add.at(n, e[:, 1], 1)
        x = np.array(what, np.float32); n = np.maximum(n, 1).reshape(-1, *[1] * (x.ndim - 1))
        for _ in range(times):
            s = np.zeros_like(x); np.add.at(s, e[:, 0], x[e[:, 1]]); np.add.at(s, e[:, 1], x[e[:, 0]])
            y = x + (s / n - x) * k
            x = y if hold is None else np.where(hold.reshape(-1, *[1] * (x.ndim - 1)), x, y)
        return x

    def only(self, keep):
        """Just some of the faces."""
        s = self.starts(); ids = np.nonzero(keep)[0]; used = np.unique([i for k in ids for i in self.faces[k]]); new = np.full(len(self.P), -1); new[used] = np.arange(len(used))
        uv = None if self.uv is None else np.concatenate([self.uv[s[k]:s[k + 1]] for k in ids])
        return Shape(self.P[used], [tuple(new[list(self.faces[k])]) for k in ids], uv, {a: b[used] for a, b in self.more.items()})


    def finer(self):
        """Every face cut in four, with its new corners eased onto a smooth surface."""
        e = self.edges(); n = len(self.P); mid = {(int(a), int(b)): n + i for i, (a, b) in enumerate(e)}; m = lambda a, b: mid[(a, b) if a < b else (b, a)]
        N = self.normals(); d = self.P[e[:, 1]] - self.P[e[:, 0]]
        bulge = ((d * N[e[:, 0]]).sum(1) - (d * N[e[:, 1]]).sum(1)) / 8  # follows the curve of the surface
        E = (self.P[e[:, 0]] + self.P[e[:, 1]]) / 2 + ((N[e[:, 0]] + N[e[:, 1]]) / 2) * bulge[:, None]
        P = [self.P, E, np.array([self.P[list(f)].mean(0) * -1 + (E[[m(f[i], f[(i + 1) % len(f)]) - n for i in range(len(f))]].mean(0)) * 2 for f in self.faces], np.float32)]
        more = {k: np.concatenate([v, (v[e[:, 0]] + v[e[:, 1]]) / 2, np.array([v[list(f)].mean(0) for f in self.faces], np.float32)]) for k, v in self.more.items()}
        faces = []; uv = []; s = self.starts(); c0 = n + len(e)
        for k, f in enumerate(self.faces):
            u = self.uv[s[k]:s[k + 1]]; c = u.mean(0); z = len(f)
            for i in range(z):
                faces.append((f[i], m(f[i], f[(i + 1) % z]), c0 + k, m(f[i - 1], f[i]))); uv += [u[i], (u[i] + u[(i + 1) % z]) / 2, c, (u[i - 1] + u[i]) / 2]
        return Shape(np.concatenate(P), faces, uv, more)

    def cut(self, v):
        """Keeps only where v (a number per corner) is above nought, with a clean edge there."""
        v = np.where(np.abs(v) < 1e-5, 1e-5, v); P = list(self.P); more = {k: list(q) for k, q in self.more.items()}; made = {}; faces = []; uv = []; s = self.starts()
        for k, f in enumerate(self.faces):
            on = [v[i] > 0 for i in f]
            if not any(on):
                continue
            u = self.uv[s[k]:s[k + 1]]; nf = []; nu = []
            for i in range(len(f)):
                a, b = f[i], f[(i + 1) % len(f)]
                if on[i]:
                    nf.append(a); nu.append(u[i])
                if (v[a] > 0) != (v[b] > 0):
                    t = v[a] / (v[a] - v[b]); key = (min(a, b), max(a, b))
                    if key not in made:
                        made[key] = len(P); P.append(self.P[a] + (self.P[b] - self.P[a]) * t)
                        for q in more:
                            more[q].append(self.more[q][a] + (self.more[q][b] - self.more[q][a]) * t)
                    nf.append(made[key]); nu.append(u[i] + (u[(i + 1) % len(f)] - u[i]) * t)
            if len(nf) >= 3:
                faces.append(tuple(nf)); uv += nu
        out = Shape(np.array(P), faces, uv, {k: np.array(q, np.float32) for k, q in more.items()}); return out.only(np.ones(len(faces), bool))

    def hemmed(self, thick=0.003, deep=0.010):
        """Turns every open edge inward, so the cloth has a thickness."""
        N = self.normals(); e = {}; s = self.starts(); seen = {}
        for k, f in enumerate(self.faces):
            for i in range(len(f)):
                a, b = f[i], f[(i + 1) % len(f)]; seen[(a, b)] = (k, i)
        rim = [(a, b, k, i) for (a, b), (k, i) in seen.items() if (b, a) not in seen]
        if not rim:
            return self
        ids = sorted({a for a, *_ in rim} | {b for _, b, *_ in rim}); new = {v: j for j, v in enumerate(ids)}; back = np.zeros((len(ids), 3), np.float32)
        for a, b, k, i in rim:
            d = np.cross(N[a] + N[b], self.P[b] - self.P[a]); d /= max(np.linalg.norm(d), 1e-9); back[new[a]] += d; back[new[b]] += d
        back /= np.maximum(np.linalg.norm(back, axis=1), 1e-9)[:, None]; n = len(self.P); m = len(ids); at = self.P[ids]
        P = np.concatenate([self.P, at - N[ids] * thick, at - N[ids] * thick * 1.3 + back * deep]); faces = list(self.faces); uv = [self.uv]
        for a, b, k, i in rim:
            f = self.faces[k]; u = self.uv[s[k]:s[k + 1]]; c = u.mean(0); ua = u[i] + (c - u[i]) * 0.1; ub = u[(i + 1) % len(f)] + (c - u[(i + 1) % len(f)]) * 0.1
            faces += [(b, a, n + new[a], n + new[b]), (n + new[b], n + new[a], n + m + new[a], n + m + new[b])]; uv.append(np.array([ub, ua, ua, ub, ub, ua, ua, ub]))
        return Shape(P, faces, np.concatenate(uv), {k: np.concatenate([q, q[ids], q[ids]]) for k, q in self.more.items()})


def joined(shapes):
    P = []; faces = []; uv = []; more = {}; n = 0
    for s in shapes:
        P.append(s.P); faces += [tuple(i + n for i in f) for f in s.faces]; uv.append(s.uv); n += len(s.P)
    for key in shapes[0].more:
        more[key] = np.concatenate([s.more[key] for s in shapes])
    return Shape(np.concatenate(P), faces, np.concatenate(uv), more)


def lay_out(shape, size, *what):
    """What every dot of a square picture shows: a mask, and each of `what` (one row per corner) at that dot."""
    T = shape.tris(); L = shape.loops(); uv = shape.uv * size - 0.5
    got = np.zeros((size, size), bool); out = [np.zeros((size, size) + w.shape[1:], np.float32) for w in what]
    for t in T:
        a, b, c = uv[t]; lo = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1, 0); hi = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2, size)
        d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9 or (hi <= lo).any():
            continue
        x, y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
        v = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / d; w = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / d
        edge = 0.6 / max(np.sqrt(abs(d)), 1)  # half a dot over the edge, so no gaps show
        ok = (v >= -edge) & (w >= -edge) & (v + w <= 1 + edge) & (~got[y, x] | ((v >= 0) & (w >= 0) & (v + w <= 1)))
        x, y, v, w = x[ok], y[ok], v[ok], w[ok]; got[y, x] = True; i = L[t]
        for o, q in zip(out, what):
            r = lambda z: z.reshape(-1, *[1] * (q.ndim - 1))
            o[y, x] = q[i[0]] * r(1 - v - w) + q[i[1]] * r(v) + q[i[2]] * r(w)
    return [got] + out


def spread(got, img, far=8):
    """Bleeds colours past the edges of each piece, so none of the empty picture shows at the seams."""
    got = got.copy(); img = img.copy()
    for _ in range(far):
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            g = np.roll(got, (dy, dx), (0, 1)); new = g & ~got
            img[new] = np.roll(img, (dy, dx), (0, 1))[new]; got |= new
    return img


def painted(name, shape, size, paint, bump=None, N=None, strong=1.0):
    """Makes the colour picture and the bump picture. paint(P, N, more) -> colours, bump(P, N, more) -> metres."""
    N = shape.normals() if N is None else N; keys = list(shape.more)
    got, P, Q, *rest = lay_out(shape, size, shape.P, N, *[shape.more[k] for k in keys])
    more = {k: r[got] for k, r in zip(keys, rest)}
    img = np.zeros((size, size, 3), np.float32); img[got] = np.clip(paint(P[got], Q[got], more), 0, 1)
    pics = [picture(name, spread(got, img))]
    if bump:
        h = np.zeros((size, size), np.float32); h[got] = bump(P[got], Q[got], more); h = spread(got, h, 3)
        full = spread(got, P, 3)
        far = lambda axis: np.maximum(np.linalg.norm(np.roll(full, -1, axis) - np.roll(full, 1, axis), axis=2), 1e-5)
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / far(1); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / far(0)
        big = (far(1) > 0.03) | (far(0) > 0.03); gx[big] = 0; gy[big] = 0
        n = np.stack([-gx * strong, -gy * strong, np.ones_like(h)], axis=2); n[~got] = (0, 0, 1); n /= np.linalg.norm(n, axis=2)[:, :, None]
        pics.append(picture(name + "_bumps", n * 0.5 + 0.5, True))
    return pics


def picture(name, img, data=False):
    h, w = img.shape[:2]; im = bpy.data.images.new(name, w, h, alpha=False)
    im.colorspace_settings.name = "Non-Color" if data else "sRGB"
    im.pixels.foreach_set(np.concatenate([img, np.ones((h, w, 1), np.float32)], axis=2).astype(np.float32).ravel()); im.pack()
    return im


def stuff(name, pics, rough=0.8, metal=0.0, two_sided=False):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal; m.use_backface_culling = not two_sided
    c = t.nodes.new("ShaderNodeTexImage"); c.image = pics[0]; t.links.new(c.outputs["Color"], b.inputs["Base Color"])
    if len(pics) > 1:
        c = t.nodes.new("ShaderNodeTexImage"); c.image = pics[1]; n = t.nodes.new("ShaderNodeNormalMap")
        t.links.new(c.outputs["Color"], n.inputs["Color"]); t.links.new(n.outputs["Normal"], b.inputs["Normal"])
    return m


def built(name, shape, material, weights=None, normals=None):
    """The Blender mesh. weights: bone -> how much of it moves each corner."""
    me = bpy.data.meshes.new(name); me.from_pydata([(float(p[0]), -float(p[2]), float(p[1])) for p in shape.P], [], shape.faces)
    u = me.uv_layers.new(name="UVMap"); u.data.foreach_set("uv", shape.uv.astype(np.float32).ravel())
    for p in me.polygons:
        p.use_smooth = True
    if normals is not None:
        me.normals_split_custom_set_from_vertices([(float(q[0]), -float(q[2]), float(q[1])) for q in normals])
    me.materials.append(material); ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    for bone, w in (weights or {}).items():
        g = ob.vertex_groups.new(name=bone)
        for i in np.nonzero(w > 0.004)[0]:
            g.add([int(i)], float(w[i]), "REPLACE")
    return ob
