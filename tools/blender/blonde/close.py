# close pictures: blend out  then ang,x,y,z,size ...
import bpy,sys,math,os
from mathutils import Vector
a=sys.argv[sys.argv.index("--")+1:]; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from img import *; import numpy as np
bpy.ops.wm.open_mainfile(filepath=a[0]); sc=bpy.context.scene; w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.75,.78,.85,1); w.node_tree.nodes["Background"].inputs[1].default_value=.7
for e,(rx,rz) in ((2.5,(.8,.6)),(1.0,(1.0,-1.2)),(1.0,(.9,2.8))):
    l=bpy.data.objects.new("s",bpy.data.lights.new("s","SUN")); l.data.energy=e; l.rotation_euler=(rx,0,rz); sc.collection.objects.link(l)
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(c); sc.camera=c; c.data.type='ORTHO'; sc.render.engine='BLENDER_EEVEE'; sc.render.resolution_x=sc.render.resolution_y=800; sc.view_settings.view_transform='Standard'; row=[]
for s in a[2:]:
    g,x,y,z,k=map(float,s.split(",")); t=math.radians(g); c.data.ortho_scale=k; c.location=Vector((x+math.sin(t)*5,y-math.cos(t)*5,z)); c.rotation_euler=(math.pi/2,0,t); f=a[1]+"_.png"; sc.render.filepath=f; bpy.ops.render.render(write_still=True); row.append(load(f)); os.remove(f)
save(np.concatenate(row,1),a[1])
