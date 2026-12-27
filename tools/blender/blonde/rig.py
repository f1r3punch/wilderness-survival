"""Straightens her, joins the arms, and ties everything to the game's bones."""
import bpy,sys,bmesh,math,os,numpy as np
from mathutils import Matrix
a=sys.argv[sys.argv.index("--")+1:]; d=a[0]; proj=a[1]
sys.path.insert(0,d); from img import *
step=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
bpy.ops.wm.open_mainfile(filepath=d+"/painted.blend"); sc=bpy.context.scene; o=bpy.data.objects["tripo"]; me=o.data
# fewer triangles on the body; the face keeps all of its own
g=o.vertex_groups.new(name="thin"); mi=np.empty(len(me.polygons),np.int32); me.polygons.foreach_get("material_index",mi); lp=np.empty(len(me.loops),np.int32); me.loops.foreach_get("vertex_index",lp); fv=np.unique(lp.reshape(-1,3)[mi==1]); L_=[]
for k in ("hair","skin","blue","white","jeans","shoe"): v=np.empty(len(me.vertices),np.float32); me.attributes["l_"+k].data.foreach_get("value",v); L_.append(v)
pz=np.empty(len(me.vertices)*3); me.vertices.foreach_get("co",pz); pz=pz.reshape(-1,3); L_=np.array(L_); near=(L_.max(0)<.93)|(L_[0]>.5)|((np.abs(pz[:,2]-1.176)<.008)&(pz[:,1]<.02))|((np.abs(pz[:,0]+.1135)<.014)&(pz[:,1]>.0)&(pz[:,2]>1.5)); print("kept whole",near.sum()); fv=np.union1d(fv,np.where(near)[0]); g.add([int(i) for i in np.setdiff1d(np.arange(len(me.vertices)),fv)],1.,"REPLACE")
m=o.modifiers.new("d","DECIMATE"); m.ratio=.60; m.vertex_group="thin"; bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier="d"); o.vertex_groups.clear()
bm=bmesh.new(); bm.from_mesh(me); seen=set(); bm.verts.ensure_lookup_table()
for v in list(bm.verts):
    if v in seen: continue
    st=[v]; isl=[]; seen.add(v)
    while st:
        w_=st.pop(); isl.append(w_)
        for e in w_.link_edges:
            k_=e.other_vert(w_)
            if k_ not in seen: seen.add(k_); st.append(k_)
    if len(isl)<60: bmesh.ops.delete(bm,geom=isl,context="VERTS")
    elif len(isl)<600:
        print("loose flap",len(isl))
        for k_ in isl:
            if k_.co.z>1.13: f_=min((k_.co.z-1.13)/.04,1); k_.co.x-=.030*f_; k_.co.y+=.012*f_
be=[e for e in bm.edges if e.is_boundary]; print('loose open edges',len(be)); bmesh.ops.holes_fill(bm,edges=be,sides=40)
lh=bm.verts.layers.float["l_hair"]; luv=bm.loops.layers.uv.active; zone=lambda v:v.co.x<-.075 and v.co.z<1.445 and v.co.y>-.03
for v in bm.verts:
    if zone(v): v[lh]=1. if v[lh]>.5 else 0.
cut=[f for f in bm.faces if any(zone(v) for v in f.verts) and max(v[lh] for v in f.verts)>.5>min(v[lh] for v in f.verts)]; print("loose: cut hair from sleeve",len(cut)); bmesh.ops.delete(bm,geom=cut,context="FACES")
for v in [v for v in bm.verts if not v.link_faces]: bm.verts.remove(v)
old_=set(bm.faces); be=[e for e in bm.edges if e.is_boundary]; new_=bmesh.ops.holes_fill(bm,edges=be,sides=0)["faces"]; print("loose: closed",len(be),"edges with",[len(f.verts) for f in new_])
new_=bmesh.ops.triangulate(bm,faces=new_)["faces"]
for f in new_:
    f.smooth=True; f.material_index=0; got=[l_[luv].uv.copy() for v in f.verts for l_ in v.link_loops if l_.face in old_]
    for l_ in f.loops:
        if got: l_[luv].uv=got[0]
print("loose: still open",sum(e.is_boundary for e in bm.edges)); bm.normal_update()
bm.to_mesh(me); bm.free(); me.update()
n=len(me.vertices); P=np.empty(n*3); me.vertices.foreach_get("co",P); P=P.reshape(-1,3)
def at(k): v=np.empty(n,np.float32); me.attributes["l_"+k].data.foreach_get("value",v); return v
hs=step(.25,.75,at("hair")); hair=hs>.5
P[:,1]+=np.interp(P[:,2],[0,.12,.18,.24,.30,.40,.50,.60,.70,.78,.93,1.7],[-.035,-.035,-.037,-.043,-.046,-.042,-.024,0,.013,.018,.018,.018])
SH,ARM=1.350,.164; ax,h=np.abs(P[:,0]),P[:,2]; arm=np.where(h>1.42,0,step(.112,.165,ax)*step(1.145,1.168,h))*(1-hs)
for s in(-1,1):
    m=(P[:,0]*s>0); t=-s*math.radians(27)*arm[m]*-1; x,z=P[m,0]-s*ARM,P[m,2]-SH; t=s*math.radians(19)*arm[m]; c,q=np.cos(t),np.sin(t); P[m,0]=s*ARM+x*c+z*q; P[m,2]=SH-x*q+z*c
me.vertices.foreach_set("co",P.ravel()); me.update()
J={"hips":(None,(0,0,.93)),"spine":("hips",(0,0,1.03)),"chest":("spine",(0,.005,1.16)),"head":("chest",(0,.008,1.44)),"lids":("head",(-.0045,-.027,1.5445)),"tail1":("head",(-.110,.095,1.600)),"tail2":("tail1",(-.190,.100,1.430))}
for k,s in(("r",-1),("l",1)):
    J.update({"arm_"+k:("chest",(s*ARM,.036,SH)),"elbow_"+k:("arm_"+k,(s*ARM,.036,SH-.26)),"hand_"+k:("elbow_"+k,(s*ARM,.028,SH-.487)),"knuckle_"+k:("hand_"+k,(s*ARM,.026,SH-.572)),"finger_"+k:("knuckle_"+k,(s*ARM,.026,SH-.609)),"leg_"+k:("hips",(s*.088,0,.93)),"knee_"+k:("leg_"+k,(s*.086,-.006,.50)),"foot_"+k:("knee_"+k,(s*.100,.010,.10))})
x,y,z=P.T; W={}; mid=1-arm
hd=np.where(hair&(z>1.38),1,step(1.375,1.455,z)); aa=step(.96,1.08,z); b=step(1.09,1.22,z); up=step(.83,.975,z+np.abs(y)*.25)
W["head"]=mid*hd; W["chest"]=mid*(1-hd)*b; W["spine"]=mid*(1-hd)*aa*(1-b); W["hips"]=mid*(1-hd)*(1-aa)*up
right=step(.022,-.022,x); shin=step(.565,.435,z); ft=step(.175,.105,z)
for k,sd in(("r",right),("l",1-right)):
    leg=mid*(1-aa)*(1-up)*sd; W["leg_"+k]=leg*(1-shin); W["knee_"+k]=leg*shin*(1-ft); W["foot_"+k]=leg*shin*ft; W["arm_"+k]=arm*(x*(-1 if k=="r" else 1)>0)
tail=hair&((x<-.10)|((x<-.03)&(y>.10)&(z<1.50))); t1=tail*step(-.095,-.150,x); t1=np.where((hs>0)&(x<-.05)&(z<1.52),1.,t1); t2=step(1.50,1.33,z); 
T=np.where(z<1.44,hs*(tail|(hs>0)&(x<-.05)&(y>.02)),tail*1.)
for k in W: W[k]=W[k]*(1-T)
W["head"]=W["head"]+T*(1-t1); W["tail1"]=T*t1*(1-t2); W["tail2"]=T*t1*t2
for k,w in W.items():
    g=o.vertex_groups.new(name=k); w=np.asarray(w,float)
    for i in np.where(w>.004)[0]: g.add([int(i)],float(w[i]),"REPLACE")
# eyelids: a copy of the skin over each eye, waiting folded up inside her forehead
bm=bmesh.new(); bm.from_mesh(me); uv=bm.loops.layers.uv.active; piv=J["lids"][1]; keep=[]
for f in bm.faces:
    c=f.calc_center_median(); e=min((((abs(c.x+.0045)-.0475)/.0345)**2+((c.z-1.5465)/.0280)**2),9)
    if f.material_index==1 and e<1.05: keep.append(f)
ks=set(keep); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f not in ks],context="FACES"); bm.normal_update()
for f in bm.faces:
    for l in f.loops: l[uv].uv=(.5,(1.600-1.42)/.22)
from mathutils.bvhtree import BVHTree as Bv_; from mathutils import Vector as Ve_
bv=Bv_.FromBMesh(bm); lash=[]
for s in(-1,1):                                                                                      # the lash line of the shut eye
    rows=[]
    for k_ in range(25):
        q=-1+k_/12; T_=max(1-q*q,0); xx=-.0045+s*(.0475+.0285*q); zz=1.5445-.0125*T_**.7+.0030*q; th=.0005+.0016*T_**.5*(.75+.25*q)
        pr=[]
        for dz in(th,-th):
            loc,_,_,_=bv.ray_cast(Ve_((xx,-1,zz+dz)),Ve_((0,1,0))); pr.append(loc)
        if None not in pr: rows.append([p_+Ve_((0,-.0022,0)) for p_ in pr])
    for a_,b_ in zip(rows,rows[1:]): lash.append((a_[0],a_[1],b_[1],b_[0]) if s>0 else (b_[0],b_[1],a_[1],a_[0]))
print("loose: lash pieces",len(lash))
LV=[]
for q4 in lash:
    vs=[bm.verts.new(p_) for p_ in q4]; LV+=vs; f=bm.faces.new(vs); f.material_index=1; f.smooth=True
    for l in f.loops: l[uv].uv=(.5+.0475/.22,(1.5457-1.42)/.22)
LV=set(LV)
R=Matrix.Rotation(-.95,3,"X"); from mathutils import Vector; pv=Vector(piv)
for v in bm.verts: v.co=pv+R@((v.co if v in LV else v.co+v.normal*.0016)-pv)
lm=bpy.data.meshes.new("lids"); bm.to_mesh(lm); 
for m in me.materials: lm.materials.append(m)
lo=bpy.data.objects.new("lids_",lm); sc.collection.objects.link(lo); g=lo.vertex_groups.new(name="lids"); g.add(list(range(len(lm.vertices))),1.,"REPLACE")
# her arms and hands, in her own skin colour
with bpy.data.libraries.load(d+"/arms.blend") as (f,t): t.objects=["arms","hands"]
parts=[o,lo]; SKIN=np.array((.950,.735,.610))
for q in t.objects:
    sc.collection.objects.link(q); q.parent=None
    for v in q.data.vertices: v.co.x+=math.copysign(ARM-.146,v.co.x); v.co.y+=.024; tp=max(v.co.z-1.205,0); v.co.z+=tp*1.3; sg=math.copysign(ARM,v.co.x); sh=1-.45*min(tp/.058,1); v.co.x=sg+(v.co.x-sg)*sh; v.co.y=.036+(v.co.y-.036)*sh
    q.modifiers.clear(); used=sorted({p.material_index for p in q.data.polygons}); mt=q.data.materials[used[0]]; q.data.materials.clear(); q.data.materials.append(mt); q.data.polygons.foreach_set("material_index",np.zeros(len(q.data.polygons),np.int32))
    for nd in mt.node_tree.nodes:
        if nd.type=="TEX_IMAGE":
            i=nd.image; w_,h_=i.size; px=np.empty(w_*h_*4,np.float32); i.pixels.foreach_get(px); px=px.reshape(h_,w_,4); v_=px[...,:3].reshape(-1,3); base=np.median(v_[v_.sum(1)>.9],0); print(q.name,i.name,w_,"skin was",base)
            px[...,:3]=np.clip(px[...,:3]*SKIN/base,0,1); st=1 if q.name=="hands" else 2; px=px[::st,::st]; nw=bpy.data.images.new(q.name+"_color",w_//st,h_//st); nw.pixels.foreach_set(px.ravel()); nw.pack(); nd.image=nw
    mt.name=q.name; parts.append(q)
from mathutils.bvhtree import BVHTree
tr=BVHTree.FromPolygons([v.co.copy() for v in me.vertices],[tuple(p_.vertices) for p_ in me.polygons]); bl=np.empty(n,np.float32); me.attributes["l_blue"].data.foreach_get("value",bl)
for nm,ang,cen,rr in (("a",60,(.0835,-.029,1.193),.009),("b",180,(-.150,0,1.283),.015)):       # two little cloth patches behind the holes in the shirt
    t_=math.radians(ang); rt=Vector((math.cos(t_),math.sin(t_),0)); vd=Vector((-math.sin(t_),math.cos(t_),0)); pts=[]; best=None
    for k_ in range(16):
        a_=k_*math.pi/8; q_=Vector(cen)+rt*math.cos(a_)*rr+Vector((0,0,1))*math.sin(a_)*rr; loc,nr,fi,ds=tr.ray_cast(q_-vd*.4,vd)
        if loc is None: continue
        if bl[list(me.polygons[fi].vertices)].min()>.9: pts.append(loc); best=fi
    if len(pts)<6: print("no patch",nm,len(pts)); continue
    dep=sorted(p_.dot(vd) for p_ in pts)[len(pts)//2]; pts=[p_ for p_ in pts if abs(p_.dot(vd)-dep)<.02] if nm=='a' else [(lambda q_:q_+vd*(dep-.001-q_.dot(vd)))(Vector(cen)+rt*math.cos(k_*math.pi/8)*.021+Vector((0,0,1))*math.sin(k_*math.pi/8)*.021) for k_ in range(16)]; ce=sum(pts,Vector())/len(pts); print("patch",nm,len(pts),tuple(round(v,3) for v in ce))
    pm=bpy.data.meshes.new("patch"); pm.from_pydata([ce-vd*.0010]+[p_+vd*.0008 for p_ in pts],[],[(0,i_+1,(i_+1)%len(pts)+1) for i_ in range(len(pts))]); pm.update()
    ul=pm.uv_layers.new(name="UVMap"); src=me.uv_layers.active.data; bf=me.polygons[best]; uu=sum((src[i_].uv for i_ in bf.loop_indices),Vector((0,0)))/len(bf.loop_indices)
    for l_ in ul.data: l_.uv=uu
    if pm.polygons[0].normal.dot(vd)>0: pm.flip_normals()
    pm.materials.append(me.materials[0]); po_=bpy.data.objects.new("patch",pm); sc.collection.objects.link(po_)
    for ge in me.vertices[bf.vertices[0]].groups: po_.vertex_groups.new(name=o.vertex_groups[ge.group].name).add(list(range(len(pm.vertices))),ge.weight,"REPLACE")
    parts.append(po_)
bpy.ops.object.select_all(action="DESELECT")
for q in parts: q.select_set(True); q.data.polygons.foreach_set("use_smooth",np.ones(len(q.data.polygons),bool)); [u_.__setattr__("name","UVMap") for u_ in q.data.uv_layers]
bpy.context.view_layer.objects.active=o; bpy.ops.object.join(); o.name=o.data.name="her"
for k in ("hair","skin","blue","white","jeans","shoe"):
    if "l_"+k in o.data.attributes: o.data.attributes.remove(o.data.attributes["l_"+k])
ar=bpy.data.armatures.new("bones"); sk=bpy.data.objects.new("bones",ar); sc.collection.objects.link(sk); bpy.context.view_layer.objects.active=sk; bpy.ops.object.mode_set(mode="EDIT")
for k,(u_,p) in J.items(): e=ar.edit_bones.new(k); e.head=p; e.tail=(p[0],p[1],p[2]+.05); e.parent=ar.edit_bones[u_] if u_ else None
bpy.ops.object.mode_set(mode="OBJECT"); o.parent=sk; m=o.modifiers.new("bones","ARMATURE"); m.object=sk
o.data.calc_loop_triangles(); print("triangles",len(o.data.loop_triangles),"materials",[m.name for m in o.data.materials],"scale",tuple(o.scale),"lowest",min(v.co.z for v in o.data.vertices),"highest",max(v.co.z for v in o.data.vertices))
bpy.ops.wm.save_as_mainfile(filepath=d+"/rigged.blend")
bpy.ops.export_scene.gltf(filepath=d+"/camper_new.glb",export_format="GLB",export_yup=True,export_animations=False,export_image_format="AUTO",export_tangents=True)
