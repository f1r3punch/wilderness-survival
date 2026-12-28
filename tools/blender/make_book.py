"""The camp journal the Make menu is drawn on: an open leather book, its bookmarks and what lies pressed between its pages.
     blender -b --factory-startup -P tools/blender/make_book.py -- [book] [tab] [fern] [daisy] [leaf]    -> icons/book/<name>.png
     blender -b --factory-startup -P tools/blender/make_book.py -- ink <folder>   (makes the ink drawings, see below)
Then import with Godot. One Blender unit is 100 pixels of the menu, and pictures are made at twice that size.
The ink drawings start as big photos of the item models:
     godot --path . -s res://tools/make_icons.gd -- big <folder>"""
import bpy, math, os, random, sys
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "icons", "book")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
os.makedirs(OUT, exist_ok=True)
# Keep in step with scripts/book.gd: the whole picture, and each page, in menu pixels.
WIDE, HIGH = 12.6, 7.0
PAGE_W, PAGE_H = 5.75, 6.3


def nodes(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m, m.node_tree.nodes, m.node_tree.links, m.node_tree.nodes["Principled BSDF"]


def ramp(n, stops):
    r = n.new("ShaderNodeValToRGB")
    while len(r.color_ramp.elements) < len(stops):
        r.color_ramp.elements.new(.5)
    for e, (at, c) in zip(r.color_ramp.elements, stops):
        e.position = at
        e.color = (*c, 1)
    return r


def noise(n, l, coord, scale, detail=4, rough=.55):
    t = n.new("ShaderNodeTexNoise")
    t.inputs["Scale"].default_value = scale
    t.inputs["Detail"].default_value = detail
    t.inputs["Roughness"].default_value = rough
    l.new(coord, t.inputs["Vector"])
    return t


def bumped(n, l, b, height, strength, distance):
    k = n.new("ShaderNodeBump")
    k.inputs["Strength"].default_value = strength
    k.inputs["Distance"].default_value = distance
    l.new(height, k.inputs["Height"])
    l.new(k.outputs["Normal"], b.inputs["Normal"])


def leather():
    m, n, l, b = nodes("leather")
    c = n.new("ShaderNodeTexCoord").outputs["Object"]
    big = noise(n, l, c, 1.1, 6)
    r = ramp(n, [(.3, (.075, .028, .012)), (.55, (.17, .068, .026)), (.75, (.27, .12, .048))])
    l.new(big.outputs[0], r.inputs[0])
    l.new(r.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = .52
    v = n.new("ShaderNodeTexVoronoi")
    v.inputs["Scale"].default_value = 16
    l.new(c, v.inputs["Vector"])
    bumped(n, l, b, v.outputs["Distance"], .35, .03)
    return m


def paper():
    m, n, l, b = nodes("paper")
    c = n.new("ShaderNodeTexCoord").outputs["Object"]
    stain = noise(n, l, c, .55, 5, .6)
    r = ramp(n, [(.28, (.75, .60, .38)), (.50, (.85, .73, .51)), (.72, (.89, .78, .57))])
    l.new(stain.outputs[0], r.inputs[0])
    fibre = noise(n, l, c, 26, 3)
    f = ramp(n, [(.35, (.90, .88, .84)), (.65, (1, 1, 1))])
    l.new(fibre.outputs[0], f.inputs[0])
    # Browner toward the outer edges, like an old book.
    s = n.new("ShaderNodeSeparateXYZ")
    l.new(c, s.inputs[0])

    def edge(out, half):
        a = n.new("ShaderNodeMath"); a.operation = "ABSOLUTE"
        l.new(out, a.inputs[0])
        k = n.new("ShaderNodeMapRange")
        k.inputs["From Min"].default_value = half - .75
        k.inputs["From Max"].default_value = half
        k.interpolation_type = "SMOOTHSTEP"
        l.new(a.outputs[0], k.inputs["Value"])
        return k.outputs[0]
    both = n.new("ShaderNodeMath"); both.operation = "MAXIMUM"
    l.new(edge(s.outputs["X"], PAGE_W), both.inputs[0])
    l.new(edge(s.outputs["Y"], PAGE_H / 2), both.inputs[1])
    amount = n.new("ShaderNodeMath"); amount.operation = "MULTIPLY"
    l.new(both.outputs[0], amount.inputs[0])
    amount.inputs[1].default_value = .55

    def mix(kind, a, bb, by):
        x = n.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = kind
        if isinstance(by, float):
            x.inputs[0].default_value = by
        else:
            l.new(by, x.inputs[0])
        l.new(a, x.inputs[6])
        if isinstance(bb, tuple):
            x.inputs[7].default_value = (*bb, 1)
        else:
            l.new(bb, x.inputs[7])
        return x.outputs[2]
    one = mix("MULTIPLY", r.outputs[0], f.outputs[0], 1.0)
    two = mix("MULTIPLY", one, (.66, .44, .24), amount.outputs[0])
    # And dark in the fold.
    a = n.new("ShaderNodeMath"); a.operation = "ABSOLUTE"
    l.new(s.outputs["X"], a.inputs[0])
    k = n.new("ShaderNodeMapRange")
    k.inputs["From Min"].default_value, k.inputs["From Max"].default_value = 0, .62
    k.inputs["To Min"].default_value, k.inputs["To Max"].default_value = 1, 0
    l.new(a.outputs[0], k.inputs["Value"])
    q = n.new("ShaderNodeMath"); q.operation = "POWER"; q.inputs[1].default_value = 1.9
    l.new(k.outputs[0], q.inputs[0])
    l.new(mix("MULTIPLY", two, (.30, .17, .09), q.outputs[0]), b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = .92
    bumped(n, l, b, fibre.outputs[0], .12, .02)
    return m


def plain(name, colour, rough=.7, metal=0.0, grain=0.0):
    m, n, l, b = nodes(name)
    b.inputs["Base Color"].default_value = (*colour, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if grain:
        c = n.new("ShaderNodeTexCoord").outputs["Object"]
        bumped(n, l, b, noise(n, l, c, grain).outputs[0], .35, .03)
    return m


def mesh(name, verts, faces, mat, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = smooth
    return o


def slab(name, w, h, z, thick, mat, radius=.25, bevel=.05, at=(0, 0)):
    """A flat piece with round corners."""
    pts = []
    for cx, cy, a in [(1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)]:
        for i in range(9):
            t = math.radians(a + i * 90 / 8)
            pts.append((at[0] + cx * (w / 2 - radius) + radius * math.cos(t), at[1] + cy * (h / 2 - radius) + radius * math.sin(t)))
    k = len(pts)
    verts = [(x, y, z) for x, y in pts] + [(x, y, z + thick) for x, y in pts]
    faces = [tuple(range(k))[::-1], tuple(range(k, 2 * k))] + [(i, (i + 1) % k, k + (i + 1) % k, k + i) for i in range(k)]
    o = mesh(name, verts, faces, mat, False)
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = 4
        b.limit_method = "ANGLE"
    return o


def rise(t):
    """How high a page lies, from the fold (0) to its outer edge (1)."""
    return .10 + .42 * (1 - math.exp(-t * 9)) - .20 * t ** 1.6


def pages(mat):
    random.seed(8)
    for side in (-1, 1):
        for layer in range(9, -1, -1):  # the top one last; those under it peep out a little further
            out = layer * .011
            w, h = PAGE_W + out + (random.uniform(-.012, .012) if layer else 0), PAGE_H + (random.uniform(-.02, .03) if layer else 0)
            drop = layer * .034
            verts, faces, cols, rows = [], [], 90, 24
            for i in range(cols + 1):
                t = i / cols
                for j in range(rows + 1):
                    y = (j / rows - .5) * h
                    wave = .012 * math.sin(y * 1.7 + side) * t * t
                    verts.append((side * t * w, y, rise(t) - drop * (1 - math.exp(-t * 14)) + wave))
            for i in range(cols):
                for j in range(rows):
                    a = i * (rows + 1) + j
                    f = (a, a + rows + 1, a + rows + 2, a + 1)
                    faces.append(f if side > 0 else f[::-1])
            mesh("page", verts, faces, mat)


def capsule(a, b, thick, mat):
    a, b = Vector(a), Vector(b)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=1, location=(a + b) / 2)
    o = bpy.context.object
    o.scale = ((b - a).length / 2, thick, thick)
    o.rotation_euler = (0, 0, math.atan2(b.y - a.y, b.x - a.x))
    o.data.materials.append(mat)
    for p in o.data.polygons:
        p.use_smooth = True


def stitches(w, h, z, mat, gap=.17, long=.105):
    for y in (-h / 2, h / 2):
        for i in range(int(w / gap)):
            x = -w / 2 + (i + .5) * w / int(w / gap)
            capsule((x - long / 2, y - .012, z), (x + long / 2, y + .012, z), .016, mat)
    for x in (-w / 2, w / 2):
        for i in range(int(h / gap)):
            y = -h / 2 + (i + .5) * h / int(h / gap)
            capsule((x - .012, y - long / 2, z), (x + .012, y + long / 2, z), .016, mat)


def book():
    hide, brass, thread = leather(), plain("brass", (.62, .38, .12), .34, 1.0, 9), plain("thread", (.80, .62, .36), .8)
    slab("cover", WIDE - .12, HIGH - .12, -.30, .22, hide, .30, .07)
    stitches(WIDE - .33, HIGH - .33, -.075, thread)
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y, s = sx * (WIDE / 2 - .05), sy * (HIGH / 2 - .05), .80
            pts = [(x - sx * .2, y), (x - sx * s, y), (x - sx * (s - .16), y - sy * .20), (x - sx * .34, y - sy * .34), (x - sx * .20, y - sy * (s - .16)), (x, y - sy * s), (x, y - sy * .2), (x - sx * .06, y - sy * .06)]
            if sx * sy < 0:
                pts = pts[::-1]
            k = len(pts)
            o = mesh("corner", [(a, b, -.10) for a, b in pts] + [(a, b, -.03) for a, b in pts],
                     [tuple(range(k))[::-1], tuple(range(k, 2 * k))] + [(i, (i + 1) % k, k + (i + 1) % k, k + i) for i in range(k)], brass, False)
            b = o.modifiers.new("b", "BEVEL"); b.width = .03; b.segments = 3
            for d in ((.52, .1), (.1, .52)):
                bpy.ops.mesh.primitive_uv_sphere_add(radius=.045, location=(x - sx * d[0], y - sy * d[1], -.02))
                bpy.context.object.data.materials.append(brass)
    pages(paper())
    # A ribbon out of the fold at the bottom.
    red = plain("ribbon", (.42, .045, .035), .6, 0, 30)
    verts, rows = [], 30
    for i in range(rows + 1):
        t = i / rows
        y, x = -HIGH / 2 + .95 - t * .93, .03 + .05 * math.sin(t * 4)
        z = .27 if t < .67 else .27 - .24 * (t - .67) / .33
        verts += [(x - .085, y, z), (x + .085, y, z)]
    verts[-2] = (verts[-2][0], verts[-2][1] - .0, verts[-2][2])
    mesh("ribbon", verts, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(rows)], red)


def tab():
    """One cloth bookmark, white so that the menu can dye it. Its lower end is hidden behind the pages."""
    cloth, n, l, b = nodes("cloth")
    c = n.new("ShaderNodeTexCoord").outputs["Object"]
    w1 = n.new("ShaderNodeTexWave"); w1.inputs["Scale"].default_value = 14; l.new(c, w1.inputs["Vector"])
    w2 = n.new("ShaderNodeTexWave"); w2.bands_direction = "Y"; w2.inputs["Scale"].default_value = 14; l.new(c, w2.inputs["Vector"])
    a = n.new("ShaderNodeMath"); l.new(w1.outputs[1], a.inputs[0]); l.new(w2.outputs[1], a.inputs[1])
    r = ramp(n, [(.2, (.62, .62, .62)), (.8, (.86, .86, .86))])
    l.new(noise(n, l, c, 2.4).outputs[0], r.inputs[0])
    l.new(r.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = .9
    bumped(n, l, b, a.outputs[0], .25, .02)
    slab("tab", 1.32, 1.04, 0, .05, cloth, .20, .025)
    stitches(1.16, .88, .055, plain("thread", (.95, .92, .84), .8), .13, .08)


def frond(points, mat, thick=.02, z=.03):
    c = bpy.data.curves.new("stem", "CURVE")
    c.dimensions = "3D"
    c.bevel_depth = thick
    s = c.splines.new("POLY")
    s.points.add(len(points) - 1)
    for p, q in zip(s.points, points):
        p.co = (q[0], q[1], z, 1)
    c.materials.append(mat)
    bpy.context.collection.objects.link(bpy.data.objects.new("stem", c))


def blade(at, way, long, wide, mat, z=.03, blunt=.8):
    """A flat pressed leaf or petal with a crease down the middle."""
    verts, faces, k = [], [], 14
    d, s = Vector((math.cos(way), math.sin(way))), Vector((-math.sin(way), math.cos(way)))
    for i in range(k + 1):
        t = i / k
        w = wide * math.sin(math.pi * t ** blunt) * (1 + .06 * math.sin(i * 2.3)) + .001
        p = Vector(at) + d * long * t
        for o, up in ((-w, .035), (0, 0), (w, .035)):
            verts.append((p.x + s.x * o, p.y + s.y * o, z + up + .02 * math.sin(t * 5 + way)))
    for i in range(k):
        for j in (0, 1):
            faces.append((i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3))
    mesh("blade", verts, faces, mat)


def fern():
    greens = [plain("g%d" % i, c, .85, 0, 14) for i, c in enumerate([(.10, .17, .05), (.14, .20, .06), (.20, .22, .08)])]
    random.seed(3)
    line = [(.10 * math.sin(t * 2.4) * 2.2 + .3 * t, -1.55 + 3.1 * t) for t in np.linspace(0, 1, 34)]
    frond(line, greens[0], .022)
    for i in range(5, 34):
        t = (i - 5) / 28
        long = .92 * math.sin(math.pi * min(1, (t * .82 + .20))) + .05
        way = math.atan2(line[i][1] - line[i - 1][1], line[i][0] - line[i - 1][0])
        for side in (-1, 1):
            blade(line[i], way + side * (1.15 - .45 * t) + random.uniform(-.05, .05), long * random.uniform(.92, 1.05), .040, random.choice(greens), .02 + .004 * i, .7)


def daisy():
    white, gold, green = plain("w", (.72, .66, .60), .9, 0, 10), plain("y", (.62, .36, .05), .9, 0, 26), plain("g", (.13, .19, .06), .85, 0, 14)
    random.seed(5)
    for (x, y), size, bend in (((.35, .75), .62, .25), ((-.62, .28), .46, -.3)):
        frond([(x * t ** 1.5 + bend * math.sin(t * math.pi) * .4, -1.5 + (y + 1.5) * t) for t in np.linspace(0, 1, 20)], green, .022, .01)
        for i in range(15):
            blade((x, y), i * math.tau / 15 + random.uniform(-.06, .06), size * random.uniform(.9, 1.05), size * .15, white, .05 + .006 * (i % 3), 2.3)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=size * .25, location=(x, y, .1))
        o = bpy.context.object
        o.scale.z = .35
        o.data.materials.append(gold)
    for y, way in ((-.75, .7), (-.45, 2.6), (-1.05, 2.3)):
        blade((-.02 + .08 * (y + 1), y), way, .62, .10, green, .03)


def leaf():
    rust = [plain("r%d" % i, c, .85, 0, 12) for i, c in enumerate([(.42, .13, .03), (.52, .22, .04)])]
    dark = plain("d", (.22, .07, .02), .85)
    # An oak leaf from its outline.
    def half(t):
        return (.16 + .62 * math.sin(math.pi * t ** .85)) * (1 + .26 * math.cos(t * math.tau * 3.6)) * min(1, (1 - t) * 6) * min(1, t * 7 + .1)
    for (x, y), turn, size, mat in (((-.35, .25), .45, 1.0, rust[0]), ((.55, -.45), -.6, .72, rust[1])):
        c, s = math.cos(turn), math.sin(turn)
        put = lambda u, v, z: (x + size * (u * c - v * s), y + size * (u * s + v * c), z)
        verts, faces, k = [], [], 60
        for i in range(k + 1):
            t = i / k
            for f in (-1, -.5, 0, .5, 1):
                verts.append(put(f * half(t), -1.0 + 2.0 * t, .03 + .07 * abs(f) + .02 * math.sin(t * 9) + (.06 if size < 1 else 0)))
        for i in range(k):
            for j in range(4):
                faces.append((i * 5 + j, i * 5 + j + 1, i * 5 + j + 6, i * 5 + j + 5))
        mesh("leaf", verts, faces, mat)
        up = .06 if size < 1 else 0
        frond([put(.03 * math.sin(t * 3), -1.42 + 2.3 * t, 0)[:2] for t in np.linspace(0, 1, 12)], dark, .022 * size, .055 + up)
        for i in range(1, 5):
            t = i / 5
            for side in (-1, 1):
                frond([put(0, -.95 + 1.7 * t, 0)[:2], put(side * .75 * half(min(.95, t + .12)), -.95 + 1.7 * t + .32, 0)[:2]], dark, .006 * size, .095 + up)


def shoot(name, w, h, shadow=False):
    """Straight down from above, lit from the top left, on a see-through ground."""
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = 96
    s.cycles.use_denoising = True
    try:
        p = bpy.context.preferences.addons["cycles"].preferences
        p.compute_device_type = "CUDA"
        p.get_devices()
        for d in p.devices:
            d.use = True
        s.cycles.device = "GPU"
    except Exception as e:
        print("no graphics card:", e)
    s.render.film_transparent = True
    s.view_settings.view_transform = "Standard"
    s.render.resolution_x, s.render.resolution_y = int(w * 200), int(h * 200)
    s.world = s.world or bpy.data.worlds.new("w")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (1.0, .93, .84, 1)
    s.world.node_tree.nodes["Background"].inputs[1].default_value = .55
    lamp = bpy.data.lights.new("sun", "SUN")
    lamp.energy = 2.3
    lamp.angle = .25
    lamp.color = (1, .93, .82)
    o = bpy.data.objects.new("sun", lamp)
    o.rotation_euler = (math.radians(-38), math.radians(-34), 0)
    s.collection.objects.link(o)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    cam.ortho_scale = max(w, h)
    c = bpy.data.objects.new("cam", cam)
    c.location = (0, 0, 20)
    s.collection.objects.link(c)
    s.camera = c
    if shadow:
        bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -.02))
        bpy.context.object.is_shadow_catcher = True
    s.render.filepath = os.path.abspath(os.path.join(OUT, name + ".png"))
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    bpy.ops.render.render(write_still=True)
    print("MADE", s.render.filepath)


# ---- the ink drawings

def blur(x, r):
    k = np.exp(-.5 * (np.arange(-int(3 * r) - 1, int(3 * r) + 2) / r) ** 2)
    k /= k.sum()
    pad = len(k) // 2
    for axis in (0, 1):
        y = np.moveaxis(x, axis, 0)
        y = np.concatenate([np.repeat(y[:1], pad, 0), y, np.repeat(y[-1:], pad, 0)])
        y = sum(w * y[i:i + len(x if axis == 0 else np.moveaxis(x, axis, 0))] for i, w in enumerate(k))
        x = np.moveaxis(y, 0, axis)
    return x


def ink(folder):
    """Turns photos of the models into pen drawings washed with watercolour."""
    for file in sorted(os.listdir(folder)):
        if not file.endswith(".png"):
            continue
        im = bpy.data.images.load(os.path.join(folder, file))
        w, h = im.size
        px = np.empty(w * h * 4, np.float32)
        im.pixels.foreach_get(px)
        px = px.reshape(h, w, 4).astype(float)
        rgb, a = px[..., :3], px[..., 3]
        rng = np.random.default_rng(len(file) * 7 + ord(file[0]))
        # A slightly shaky hand: everything is shifted by a slow wobble.
        wob = [blur(rng.standard_normal((h, w)), 14) for _ in (0, 1)]
        yy, xx = np.mgrid[0:h, 0:w]
        yy = np.clip(yy + wob[0] / wob[0].std() * 1.1, 0, h - 1.001)
        xx = np.clip(xx + wob[1] / wob[1].std() * 1.1, 0, w - 1.001)
        y0, x0 = yy.astype(int), xx.astype(int)
        fy, fx = (yy - y0)[..., None], (xx - x0)[..., None]
        px = np.dstack([rgb * a[..., None], a])
        px = (px[y0, x0] * (1 - fx) + px[y0, x0 + 1] * fx) * (1 - fy) + (px[y0 + 1, x0] * (1 - fx) + px[y0 + 1, x0 + 1] * fx) * fy
        a = px[..., 3]
        rgb = px[..., :3] / np.maximum(a, 1e-4)[..., None]
        full = rgb * a[..., None] + (1 - a[..., None])
        soft = blur(full, 1.6)
        grey = soft.mean(axis=2)
        # Lines where the colour or the outline changes quickly.
        def slope(x):
            gy, gx = np.gradient(x)
            return np.hypot(gx, gy)
        inside = np.clip((np.max([slope(soft[..., i]) for i in range(3)], axis=0) - .022) * 17, 0, 1)
        outline = np.clip(slope(blur(a, 1.5)) * 8.5, 0, 1)
        grain = blur(rng.standard_normal((h, w)), 1.2)
        grain /= grain.std()
        line = np.clip(np.maximum(inside * .75, outline) * (1 + .16 * grain), 0, 1)
        # Pen strokes in the shade, slanting.
        dark = np.clip((.40 - grey) * 3.2, 0, 1) * np.clip((blur(a, 3.5) - .93) * 16, 0, 1) * (1 - line)
        stroke = np.clip(np.sin((np.arange(w)[None, :] + np.arange(h)[:, None]) * .72 + wob[0] / wob[0].std() * .8) * 1.6 - .35, 0, 1)
        line = np.maximum(line, stroke * dark * .55)
        # A pale wash that pools at its edges and misses the outline a little.
        wash = blur(full, 3.2)
        mean = wash.mean(axis=2, keepdims=True)
        wash = np.clip(mean + (wash - mean) * 1.25, 0, 1) ** .72
        cloud = blur(rng.standard_normal((h, w)), 11)
        cloud /= cloud.std()
        cover = np.clip(blur(a, 2.4) * 1.25 - .12, 0, 1) * np.clip(.74 + .10 * cloud, .45, .95)
        pen = np.array([.17, .095, .05])
        out_a = line + cover * (1 - line)
        out = (pen * line[..., None] + wash * (cover * (1 - line))[..., None]) / np.maximum(out_a, 1e-4)[..., None]
        res = bpy.data.images.new(file, w, h, alpha=True)
        res.pixels.foreach_set(np.dstack([out, out_a]).astype(np.float32).ravel())
        res.filepath_raw = os.path.abspath(os.path.join(OUT, "ink_" + file))
        res.file_format = "PNG"
        res.save()
    print("INKED")


if ARGS and ARGS[0] == "ink":
    ink(ARGS[1])
else:
    for what in ARGS or ["book", "tab", "fern", "daisy", "leaf"]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        {"book": book, "tab": tab, "fern": fern, "daisy": daisy, "leaf": leaf}[what]()
        shoot(what, *{"book": (WIDE, HIGH), "tab": (1.36, 1.08), "fern": (2.6, 3.4), "daisy": (2.6, 3.4), "leaf": (2.8, 3.2)}[what])
