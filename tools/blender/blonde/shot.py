"""Pictures of chosen pieces: blender -b -P shot.py -- <blend> <out.png> mesh,mesh,... ang,x,z,size ..."""
import bpy, sys, math, os
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from img import *; import numpy as np
bpy.ops.wm.open_mainfile(filepath=os.path.abspath(a[0])); sc = bpy.context.scene; w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.75, .78, .85, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
show = a[2].split(",")
for o in bpy.data.objects:
    if o.type == "MESH": o.hide_render = o.name not in show
for e, (rx, rz) in ((2.5, (.8, .6)), (1.0, (1.0, -1.2)), (1.0, (.9, 2.8))):
    l = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); l.data.energy = e; l.rotation_euler = (rx, 0, rz); sc.collection.objects.link(l)
c = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(c); sc.camera = c; c.data.type = 'ORTHO'; sc.render.engine = 'BLENDER_EEVEE'; sc.render.resolution_x = 560; sc.render.resolution_y = 1000; sc.view_settings.view_transform = 'Standard'; row = []
if os.environ.get("SQ"): sc.render.resolution_x = 900; sc.render.resolution_y = 900
for s in a[3:]:
    g, x, z, k = map(float, s.split(",")); t = math.radians(g); c.data.ortho_scale = k; c.location = Vector((x * math.cos(t) + math.sin(t) * 5, x * math.sin(t) - math.cos(t) * 5, z)); c.rotation_euler = (math.pi / 2, 0, t); f = os.path.abspath("_t%d.png" % os.getpid()); sc.render.filepath = f; bpy.ops.render.render(write_still=True); row.append(load(f)); os.remove(f)
save(np.concatenate(row, 1), os.path.abspath(a[1]))
