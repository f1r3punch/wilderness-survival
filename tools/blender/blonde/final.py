"""The finished camper: the rigged new her, with the packs, straps and loose clothes fitted on. blender -b -P final.py -- <work folder> <old camper.glb> <out.glb> <out.blend>"""
import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
d,old,out,blend=sys.argv[-4:]
bpy.ops.wm.open_mainfile(filepath=d+"/rigged.blend"); sk=[o for o in bpy.data.objects if o.type=="ARMATURE"][0]; her=bpy.data.objects["her"]; have=set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=old); new=[o for o in bpy.data.objects if o not in have]; drop=("her","arms","legs","feet","Icosphere","undershirt","shorts","thick_straps")
for o in new:
    if o.type!="MESH" or o.name.split(".")[0] in drop: bpy.data.objects.remove(o); continue
    mw=o.matrix_world.copy(); o.parent=None; o.data.transform(mw); o.matrix_world.identity(); o.parent=sk; o.modifiers.clear(); m=o.modifiers.new("bones","ARMATURE"); m.object=sk
sk.name="bones"
# her shirt alone: no hair, no arms
me=her.data; gi={g.index:g.name for g in her.vertex_groups}; w={k:np.zeros(len(me.vertices)) for k in ("arm","tail","head")}
for v in me.vertices:
    for g in v.groups:
        for k in w:
            if gi[g.group].startswith(k): w[k][v.index]+=g.weight
bodymat=me.materials.find("body"); fs=[tuple(p.vertices) for p in me.polygons if p.material_index==bodymat and max(w["tail"][list(p.vertices)])<.1 and max(w["arm"][list(p.vertices)])<.6]
tr=BVHTree.FromPolygons([v.co.copy() for v in me.vertices],fs)
s=bpy.data.objects["straps"]; mat=s.data.materials[0]; uu=s.data.uv_layers.active.data[0].uv.copy(); V=[];Fc=[]; src=[]
body=[f for f in fs if max(w["arm"][list(f)])<.35 and max(me.vertices[i].co.z for i in f)<1.408 and max(abs(me.vertices[i].co.x+.0045) for i in f)>.055*(max(me.vertices[i].co.z for i in f)>1.36)]; tb=BVHTree.FromPolygons([v.co.copy() for v in me.vertices],body)
way=[(.048,.16,1.235),(.058,.16,1.32),(.072,.12,1.370),(.088,.05,1.395),(.090,-.01,1.390),(.086,-.09,1.34),(.082,-.16,1.28),(.100,-.13,1.215),(.140,-.05,1.165),(.150,.02,1.13),(.110,.12,1.10),(.066,.16,1.09)]
for sg in(-1,1):
    W=np.array([(sg*a-(.0045),b,c) for a,b,c in way]); pts=[]
    for k in range(len(W)-1):
        a,b,c,e=W[max(k-1,0)],W[k],W[k+1],W[min(k+2,len(W)-1)]
        for q in np.arange(0,1,.125): pts.append(.5*((2*b)+(c-a)*q+(2*a-5*b+4*c-e)*q*q+(3*b-a-3*c+e)*q**3))
    p=np.array(pts+[W[-1]]); m=len(p)
    def proj(p):
        r=[tb.find_nearest(Vector(q)) for q in p]; return np.array([x[0] for x in r]),np.array([x[1] for x in r])
    for _ in range(6):
        p,nr=proj(p); p[1:-1]=p[1:-1]*.4+(p[:-2]+p[2:])*.3
    p,nr=proj(p)
    for _ in range(6): nr[1:-1]=nr[1:-1]*.4+(nr[:-2]+nr[2:])*.3; nr/=np.linalg.norm(nr,axis=1)[:,None]
    T=np.gradient(p,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; sidev=np.cross(T,nr); sidev/=np.linalg.norm(sidev,axis=1)[:,None]
    lift=[]
    for k in range(m):                                                                                # high enough that no fold of the shirt comes through
        need=0
        for u in(-.0125,-.006,0,.006,.0125):
            q=p[k]+sidev[k]*u; loc,_,_,_=tb.ray_cast(Vector(q+nr[k]*.03),Vector(-nr[k]),.06)
            if loc is not None: need=max(need,(np.array(loc)-q)@nr[k])
        lift.append(min(need,.0085)+.0012)
    lift=np.array(lift); lift=np.array([lift[max(k-1,0):k+2].max() for k in range(m)]); lift[1:-1]=lift[1:-1]*.5+(lift[:-2]+lift[2:])*.25; print("RES lift",lift.max().round(4))
    b0=len(V); prof=((-.0125,-.002),(-.0125,.0026),(-.0100,.0040),(.0100,.0040),(.0125,.0026),(.0125,-.002))
    for k in range(m):
        for a,h in prof: V.append(p[k]+sidev[k]*a+nr[k]*(lift[k]+h)); src.append(p[k])
    for k in range(m-1):
        for q in range(6): a,b=b0+k*6+q,b0+k*6+(q+1)%6; Fc.append((a,b,b+6,a+6))
nm=bpy.data.meshes.new("straps"); nm.from_pydata([tuple(q) for q in V],[],Fc); nm.materials.append(mat); ul=nm.uv_layers.new(name="UVMap")
for l in ul.data: l.uv=uu
import bmesh; bm=bmesh.new(); bm.from_mesh(nm); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(nm); bm.free(); nm.polygons.foreach_set("use_smooth",[True]*len(nm.polygons)); s.data=nm; s.vertex_groups.clear()
from mathutils.kdtree import KDTree
vs=sorted({i for f in body for i in f}); kd=KDTree(len(vs)); [kd.insert(me.vertices[i].co,i) for i in vs]; kd.balance(); gr={}
for i,q in enumerate(src):
    for _,vi,ds in kd.find_n(Vector(q),4):
        for g in me.vertices[vi].groups:
            nme_=gi[g.group]; gr.setdefault(nme_,s.vertex_groups.get(nme_) or s.vertex_groups.new(name=nme_)).add([i],g.weight/4,"ADD")
print("RES straps",len(V),list(gr))
for nme in("small_backpack","linen_backpack","leather_backpack"):
    o=bpy.data.objects[nme]; gap=[]
    for v in o.data.vertices:
        if abs(v.co.x)>.07: continue
        loc,_,_,_=tr.ray_cast(Vector((v.co.x,.6,v.co.z)),Vector((0,-1,0)))
        if loc: gap.append(v.co.y-loc.y)
    gap=np.array(gap); mv=-(np.percentile(gap,4)+.004); o.data.transform(__import__("mathutils").Matrix.Translation((0,float(mv),0))); print("RES",nme,"gap was",round(gap.min(),3),"moved",round(float(mv),3))
bpy.context.view_layer.update(); print("RES",[(o.name) for o in bpy.data.objects])
bpy.ops.outliner.orphans_purge(do_recursive=True); bpy.ops.wm.save_as_mainfile(filepath=blend,compress=True)
bpy.ops.export_scene.gltf(filepath=out,export_format="GLB",export_yup=True,export_animations=False,export_image_format="JPEG",export_jpeg_quality=92)
