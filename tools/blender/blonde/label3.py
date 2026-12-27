import bpy,sys,numpy as np
d=sys.argv[-1]; z=np.load(d+"/mesh.npz"); P,F,C=z["P"],z["F"],z["C"]; Q0=np.load(d+"/Q.npy"); n=len(P)
def spread(vals):
    o=np.zeros((n,)+vals.shape[1:]); c=np.zeros(n)
    for k in range(3): np.add.at(o,F[:,k],vals); np.add.at(c,F[:,k],1)
    return o/np.maximum(c,1).reshape((-1,)+(1,)*(vals.ndim-1))
v=P[F]; fn=np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0]); N=spread(fn); N/=np.maximum(np.linalg.norm(N,axis=1),1e-12)[:,None]
C=spread(C); Q0=spread(Q0)
e=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1),axis=0); a,b=e.T
D=P[b]-P[a]; L=np.linalg.norm(D,axis=1); dot=(N[a]*N[b]).sum(1); bend=((D*N[a]).sum(1)-(D*N[b]).sum(1))/np.maximum(L,1e-9)
w=np.where(bend>0,np.exp(-np.clip(1-dot,0,2)*22),np.exp(-np.clip(1-dot,0,2)*3))+1e-4
X,Y,Z=P.T; x=X-.0600; ax=np.abs(x); K=["hair","skin","blue","white","jeans","shoe"]
yellow=(C[:,0]>C[:,2]+.15); white=(C.min(1)>.6); front=Y<0
S=np.full(n,-1)
def seed(m,k): S[m]=k
seed((Z>.09)&(Z<.13)&white,5); seed(Z<.085,5)
seed((Z>.172)&(Z<.205)&(Y>.012)&(np.minimum(np.abs(x-.075),np.abs(x+.075))<.05),1)
seed((Z>.238)&(Z<.90),4); seed(front&(Z<.955)&(ax<.08)&(Q0[:,4]>.7),4)
seed(front&(Z<1.165)&(Z>.95)&(Q0[:,3]>.8),3); seed((Y>-.012)&(Z>1.018)&(Z<1.05)&(x>-.17),3); seed((Y>.0)&(Z>.88)&(Z<.985),4)
seed((Z>1.187)&(Z<1.375)&(Y<.05)&(x>-.17),2); seed((Z>1.08)&(Z<1.36)&(Y>.0)&(x>-.12),2); seed((Z>1.10)&(Z<1.36)&(x>.12),2)
seed((Z>1.35)&(Z<1.385)&(np.hypot(x,Y)>.085)&(x>-.12)&(Y<.08),2)
seed((x<-.145)&(Z>1.40),0); seed((Y>.115)&(x<-.05)&(Z>1.12)&yellow,0); seed((x<-.25)&yellow,0)
r=np.hypot(x,Y-.012); seed((r<.05)&(Z>1.395)&(Z<1.435),1)
H=Z>1.41
seed(H&(ax<.052)&(Z>1.44)&(Z<1.60)&(Y<-.03),1); seed(H&(ax>.055)&(Y>-.06)&(Y<-.022)&(Z>1.465)&(Z<1.53),1)
seed(H&(ax>.082)&(ax<.115)&(Z>1.495)&(Z<1.55)&(np.abs(Y-.005)<.022),1); seed(H&(Y>.02)&(Z<1.468)&(r<.075),1)
seed(H&(Z>1.655),0); seed(H&(Y>.055)&(Z>1.50),0); seed(H&(ax>.06)&(Y>-.06)&(Z>1.582),0)
seed(H&(Y<-.045)&(ax>.072)&(Z>1.565)&(Z<1.65),0); seed(H&(x<-.076)&(Y<-.075)&(Z>1.52),0); seed(H&(x>-.066)&(x<-.05)&(Z<1.62)&(Z>1.5)&(N[:,1]<-.6)&(Y>-.108),1); seed((x>.088)&(Y<-.035)&(Y>-.062)&(Z>1.485)&(Z<1.54),0); seed((Y<0)&(ax<.035)&(Z>1.374)&(Z<1.42),1)
seed((ax>.098)&(Z<1.492)&(Z>1.40)&(Y<.02)&(x>0),0); seed((ax>.080)&(Z<1.46)&(Z>1.40)&(Y<.0),0); seed((x<-.095)&(Y<-.03)&(Z>1.48)&(Z<1.53),0)
for k in range(6): print(K[k],(S==k).sum())
free=S<0; B=np.eye(6)[np.maximum(S,0)]*(~free)[:,None]
def lap(u):
    f=w[:,None]*(u[a]-u[b]); return np.stack([np.bincount(a,f[:,k],n)-np.bincount(b,f[:,k],n) for k in range(u.shape[1])],1)
dg=(np.bincount(a,w,n)+np.bincount(b,w,n)+1e-9)[:,None]
u=B.copy(); R=-lap(u)*free[:,None]; p_=z_=R/dg; rz=(R*z_).sum(0)
for it in range(1500):
    Ap=lap(p_)*free[:,None]; al=rz/np.maximum((p_*Ap).sum(0),1e-30); u+=al*p_; R=R-al*Ap; z_=R/dg; q=(R*z_).sum(0); p_=z_+q/np.maximum(rz,1e-30)*p_; rz=q
    if q.max()<1e-10: break
m_=H&(np.abs(x+.058)<.006)&(np.abs(Z-1.57)<.03); print('forehead y',np.percentile(Y[m_],[0,20,50,80,100])); print("solved in",it); np.savez(d+"/field.npz",u=u,N=N,cx=.06)
lab=u[F].mean(1).argmax(1)
bpy.ops.wm.read_factory_settings(use_empty=True)
me=bpy.data.meshes.new("s"); me.from_pydata(P.tolist(),[],F.tolist()); o=bpy.data.objects.new("s",me); bpy.context.scene.collection.objects.link(o)
for k,c in zip(K,[(.9,.6,.1),(.9,.4,.35),(.05,.3,.9),(.6,.8,.8),(.05,.08,.25),(.8,.8,.8)]):
    m=bpy.data.materials.new(k); m.use_nodes=True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(*c,1); me.materials.append(m)
me.polygons.foreach_set("material_index",lab.astype(np.int32)); bpy.ops.wm.save_as_mainfile(filepath=d+"/lab.blend")
