# blender -b -P look.py -- <model.glb|.blend> <out.png> [top_z bottom_z]
import bpy,sys,math,os
from mathutils import Vector
a=sys.argv[sys.argv.index("--")+1:]
if a[0].endswith(".blend"): bpy.ops.wm.open_mainfile(filepath=a[0])
else:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=a[0])
sc=bpy.context.scene; ms=[o for o in sc.objects if o.type=='MESH' and not o.hide_render]
bpy.context.view_layer.update()
P=[o.matrix_world@Vector(c) for o in ms for c in o.bound_box]
lo=Vector([min(p[i] for p in P) for i in range(3)]); hi=Vector([max(p[i] for p in P) for i in range(3)])
for o in ms: print(o.name,len(o.data.vertices),len(o.data.polygons),[m.name for m in o.data.materials],tuple(o.rotation_euler),tuple(o.scale))
print("bounds",tuple(lo),tuple(hi)); print("images",[(i.name,tuple(i.size)) for i in bpy.data.images])
z1,z0=(float(a[2]),float(a[3])) if len(a)>3 else (hi.z,lo.z)
H=(z1-z0)*1.04; mid=(lo+hi)/2; mid.z=(z0+z1)/2
w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True
w.node_tree.nodes["Background"].inputs[0].default_value=(.75,.78,.85,1); w.node_tree.nodes["Background"].inputs[1].default_value=.7
for e,(rx,rz) in ((2.5,(.8,.6)),(1.0,(1.0,-1.2)),(1.0,(.9,2.8))):
    l=bpy.data.objects.new("s",bpy.data.lights.new("s","SUN")); l.data.energy=e; l.rotation_euler=(rx,0,rz); sc.collection.objects.link(l)
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(c); sc.camera=c
c.data.type='ORTHO'; c.data.ortho_scale=H
sc.render.engine='BLENDER_EEVEE'; sc.render.resolution_x=sc.render.resolution_y=700; sc.view_settings.view_transform='Standard'
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from img import *
row=[]
for i,ang in enumerate((0,45,90,180,270)):
    t=math.radians(ang); c.location=mid+Vector((math.sin(t)*10,-math.cos(t)*10,0)); c.rotation_euler=(math.pi/2,0,t)
    sc.render.filepath=a[1]+f".{i}.png"; bpy.ops.render.render(write_still=True); row.append(load(sc.render.filepath)); os.remove(sc.render.filepath)
import numpy as np
save(np.concatenate(row,1)[:, :],a[1])
