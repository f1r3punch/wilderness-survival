import bpy,sys,bmesh,numpy as np,collections
d=sys.argv[-1]; sys.path.insert(0,d); from img import *
bpy.ops.wm.open_mainfile(filepath=d+"/flat.blend")
o=[o for o in bpy.data.objects if o.type=='MESH'][0]; me=o.data
bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); bm.to_mesh(me); me.update()
n=len(me.vertices); P=np.empty(n*3); me.vertices.foreach_get("co",P); P=P.reshape(-1,3)
mw=np.array(o.matrix_world); P=P@mw[:3,:3].T+mw[:3,3]
P=np.stack([P[:,1],-P[:,0],P[:,2]],1)*1.693; P[:,2]-=P[:,2].min(); print("bounds",P.min(0),P.max(0))
F=np.empty(len(me.polygons)*3,int); me.polygons.foreach_get("vertices",F); F=F.reshape(-1,3)
uv=np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get("uv",uv); uv=uv.reshape(-1,3,2)
im=[i for i in bpy.data.images if i.name.startswith("Color")][0]; w,h=im.size; t=np.empty(w*h*4,np.float32); im.pixels.foreach_get(t); t=t.reshape(h,w,4)[...,:3]
q=uv.mean(1); C=t[np.clip((q[:,1]*h).astype(int),0,h-1),np.clip((q[:,0]*w).astype(int),0,w-1)]
# loose pieces
par=np.arange(n)
def f(i):
    while par[i]!=i: par[i]=par[par[i]]; i=par[i]
    return i
for a,b,c in F: par[f(a)]=f(b); par[f(b)]=f(c)
comp=np.array([f(i) for i in range(n)])[F[:,0]]
for c,k in collections.Counter(comp).most_common(14):
    v=P[F[comp==c]].reshape(-1,3); print(k,v.min(0).round(3),v.max(0).round(3),C[comp==c].mean(0).round(2))
print("pieces",len(set(comp)))
e=collections.Counter(tuple(sorted(x)) for tri in F for x in((tri[0],tri[1]),(tri[1],tri[2]),(tri[2],tri[0]))); print("edges by use",collections.Counter(e.values()))
np.savez(d+"/mesh.npz",P=P,F=F,uv=uv,C=C,comp=comp)
