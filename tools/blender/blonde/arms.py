import bpy,sys,os
d=sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath("models/camper.glb"))
for o in list(bpy.data.objects):
    if o.type=='MESH' and o.name not in('arms','her'): bpy.data.objects.remove(o)
h=bpy.data.objects['her']; print([m.name for m in h.data.materials])
import bmesh
bm=bmesh.new(); bm.from_mesh(h.data)
i=[k for k,m in enumerate(h.data.materials) if m.name.startswith('hands')][0]
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index!=i],context='FACES'); bm.to_mesh(h.data); h.name='hands'
for o in bpy.data.objects: print(o.name,o.type,tuple(o.scale),len(o.data.vertices) if o.type=='MESH' else [ (b.name,tuple(round(v,3) for v in b.head_local)) for b in o.data.bones] if o.type=='ARMATURE' else '')
bpy.ops.wm.save_as_mainfile(filepath=d+"/arms.blend")
