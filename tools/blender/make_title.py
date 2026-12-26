"""The game's name in letters nailed together from logs, for the main menu.
     blender -b --factory-startup -P tools/blender/make_title.py      -> icons/title.png"""
import bpy, math, os, random
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "icons", "title.png")
random.seed(4)
# Each letter: its width, then the logs it's made of, on a grid 1 high.
LETTERS = {
    "W": (1.12, [((0, 1), (.27, 0)), ((.27, 0), (.56, .78)), ((.56, .78), (.85, 0)), ((.85, 0), (1.12, 1))]),
    "I": (.10, [((.05, 0), (.05, 1))]),
    "L": (.56, [((.05, 1), (.05, 0)), ((.0, .04), (.56, .04))]),
    "D": (.70, [((.05, 0), (.05, 1)), ((0, .96), (.42, .96)), ((.40, .97), (.68, .70)), ((.68, .74), (.68, .26)), ((.68, .30), (.40, .03)), ((.42, .04), (0, .04))]),
    "E": (.58, [((.05, 0), (.05, 1)), ((0, .96), (.58, .96)), ((.04, .5), (.48, .5)), ((0, .04), (.58, .04))]),
    "R": (.66, [((.05, 0), (.05, 1)), ((0, .96), (.44, .96)), ((.42, .98), (.62, .74)), ((.62, .76), (.42, .47)), ((.46, .48), (.04, .48)), ((.28, .48), (.66, 0))]),
    "N": (.70, [((.05, 0), (.05, 1)), ((.05, .98), (.65, .02)), ((.65, 0), (.65, 1))]),
    "S": (.62, [((.60, .90), (.16, .96)), ((.18, .98), (.04, .66)), ((.03, .68), (.58, .36)), ((.58, .40), (.44, .03)), ((.48, .04), (0, .10))]),
    "U": (.68, [((.05, 1), (.05, .26)), ((.04, .30), (.26, .03)), ((.22, .04), (.48, .04)), ((.44, .03), (.64, .30)), ((.63, .26), (.63, 1))]),
    "V": (.76, [((0, 1), (.38, 0)), ((.38, 0), (.76, 1))]),
    "A": (.80, [((0, 0), (.40, 1)), ((.40, 1), (.80, 0)), ((.18, .36), (.62, .36))]),
}
THICK = .088


def paint(name, dark, light, rough=.75, scale=(3, 3, 26)):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    c = n.new("ShaderNodeTexCoord"); g = n.new("ShaderNodeMapping"); g.inputs["Scale"].default_value = (scale[2], scale[2], scale[0])
    t = n.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = 1.0; t.inputs["Detail"].default_value = 3
    r = n.new("ShaderNodeValToRGB")
    r.color_ramp.elements[0].position = .35; r.color_ramp.elements[0].color = (*dark, 1)
    r.color_ramp.elements[1].position = .65; r.color_ramp.elements[1].color = (*light, 1)
    bump = n.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = .35; bump.inputs["Distance"].default_value = .02
    l.new(c.outputs["Object"], g.inputs["Vector"]); l.new(g.outputs["Vector"], t.inputs["Vector"])
    l.new(t.outputs[0], r.inputs[0]); l.new(r.outputs["Color"], b.inputs["Base Color"])
    l.new(t.outputs[0], bump.inputs["Height"]); l.new(bump.outputs["Normal"], b.inputs["Normal"])
    return m


def flat(name, colour, rough=.8, glow=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*colour, 1)
    b.inputs["Roughness"].default_value = rough
    if glow:
        b.inputs["Emission Color"].default_value = (*colour, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


def log(a, b, depth, bark, cut):
    a, b = Vector((a[0], depth, a[1])), Vector((b[0], depth + random.uniform(-.02, .02), b[1]))
    way = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=THICK, depth=way.length + THICK * .9, location=(a + b) / 2)
    o = bpy.context.object
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(way)
    grow = random.uniform(.92, 1.1)
    for v in o.data.vertices:  # a little thicker at one end, and not quite round
        k = grow * (1 + .07 * (v.co.z / max(way.length, .01))) * random.uniform(.94, 1.05)
        v.co.x *= k; v.co.y *= k
    o.data.materials.append(bark); o.data.materials.append(cut)
    for p in o.data.polygons:
        if len(p.vertices) > 4:
            p.material_index = 1
        else:
            p.use_smooth = True
    bev = o.modifiers.new("b", "BEVEL"); bev.width = .012; bev.segments = 2; bev.limit_method = "ANGLE"
    return o


def rope(at, way, colour):
    for k in (-.022, 0, .022):
        bpy.ops.mesh.primitive_torus_add(major_radius=THICK * 1.13, minor_radius=.013, major_segments=20, minor_segments=6, location=Vector((at[0], -.01, at[1])) + way * k)
        o = bpy.context.object
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(way)
        o.data.materials.append(colour)
        bpy.ops.object.shade_smooth()


def leaf(at, turn, size, colour):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=size, location=(at[0], -.12, at[1]))
    o = bpy.context.object
    o.scale = (1.0, .22, .48); o.rotation_euler = (.3, turn, .2)
    o.data.materials.append(colour); bpy.ops.object.shade_smooth()


def main():
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete()
    barks = [paint("bark%d" % i, d, li) for i, (d, li) in enumerate([((.20, .075, .025), (.46, .20, .07)), ((.25, .10, .035), (.54, .25, .09)), ((.17, .065, .025), (.40, .17, .06))])]
    cut = paint("cut", (.72, .42, .17), (.95, .66, .32), scale=(20, 20, 8))
    twine = flat("rope", (.85, .62, .32))
    greens = [flat("leaf1", (.12, .30, .04)), flat("leaf2", (.24, .42, .06)), flat("leaf3", (.42, .46, .06))]
    ember = flat("berry", (.75, .035, .02), .3)
    for word, size, base, gap in (("WILDERNESS", 1.0, 1.28, .20), ("SURVIVAL", 1.0, 0, .22)):
        wide = sum(LETTERS[c][0] for c in word) + gap * (len(word) - 1)
        x = -wide / 2
        for i, c in enumerate(word):
            up = random.uniform(-.025, .025)
            for j, (a, b) in enumerate(LETTERS[c][1]):
                put = lambda p: (x + p[0] * size, base + up + p[1] * size)
                log(put(a), put(b), (j % 2) * .035, barks[(i + j) % 3], cut)
            a, b = LETTERS[c][1][0]
            if c in "LDERNU" and i % 2 == 0 or c in "I":
                p = (x + a[0] + (b[0] - a[0]) * .5, base + up + a[1] + (b[1] - a[1]) * (.5 if c == "I" else .28))
                rope(p, Vector((b[0] - a[0], 0, b[1] - a[1])).normalized(), twine)
            x += LETTERS[c][0] * size + gap
        for end in (-1, 1):  # a sprig at each end
            for k in range(6):
                leaf((end * (wide / 2 + .03 + .10 * (k % 3)), base + (.02 if end < 0 or word == "SURVIVAL" else .98) + .05 * (k % 3) * (1 if end < 0 else -1)), end * (.5 + k * .6), random.uniform(.10, .15), greens[k % 3])
            for k in range(3):
                bpy.ops.mesh.primitive_uv_sphere_add(radius=.045, location=(end * (wide / 2 + .06 + .07 * k), -.20, base + (.06 if end < 0 or word == "SURVIVAL" else .92) + .05 * (k % 2)))
                bpy.context.object.data.materials.append(ember); bpy.ops.object.shade_smooth()

    bpy.ops.object.camera_add(location=(0, -12, 1.14), rotation=(math.pi / 2, 0, 0))
    cam = bpy.context.object; cam.data.type = "ORTHO"; cam.data.ortho_scale = 9.0
    s = bpy.context.scene; s.camera = cam
    for at, colour, power, size in (((-4, -5, 6), (1, .84, .62), 900, 3), ((5, -4, -2), (1, .42, .14), 420, 3), ((0, -7, 2), (.6, .7, 1), 260, 6)):
        bpy.ops.object.light_add(type="AREA", location=at)
        li = bpy.context.object; li.data.color = colour; li.data.energy = power; li.data.size = size
        li.rotation_euler = (Vector((0, 0, 1.1)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    s.render.engine = "CYCLES"; s.cycles.samples = 48; s.cycles.use_denoising = True
    s.render.film_transparent = True
    s.render.resolution_x, s.render.resolution_y = 1720, 620
    s.view_settings.view_transform = "Standard"
    s.render.filepath = os.path.abspath(OUT)
    bpy.ops.render.render(write_still=True)


main()
