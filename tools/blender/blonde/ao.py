import bpy,sys,numpy as np
d=sys.argv[-1]; bpy.ops.wm.open_mainfile(filepath=d+"/flat.blend"); sc=bpy.context.scene
o=[o for o in bpy.data.objects if o.type=='MESH'][0]; bpy.context.view_layer.objects.active=o; o.select_set(True)
im=bpy.data.images.new("ao",1024,1024,float_buffer=True); nt=o.data.materials[0].node_tree; n=nt.nodes.new("ShaderNodeTexImage"); n.image=im; nt.nodes.active=n
sc.render.engine='CYCLES'; sc.cycles.samples=64; w=bpy.data.worlds.new("w"); sc.world=w; w.light_settings.distance=.06
bpy.ops.object.bake(type='AO',margin=6); a=np.empty(1024*1024*4,np.float32); im.pixels.foreach_get(a); np.save(d+"/ao.npy",a.reshape(1024,1024,4)[...,0])
