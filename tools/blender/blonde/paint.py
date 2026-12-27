"""Repaints the Tripo model: every texel is coloured by where it lies on her, with her face on a picture of its own."""
import bpy,sys,time,numpy as np
d=sys.argv[-1]; sys.path.insert(0,d); from img import save
z=np.load(d+"/mesh.npz"); P,F,uv=z["P"],z["F"],z["uv"]; z=np.load(d+"/field.npz"); u,N=z["u"],z["N"]; ao=np.load(d+"/ao.npy")
e_=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1),axis=0); deg=np.bincount(e_.ravel(),minlength=len(P)).astype(float)
def soft(a,n):
    for _ in range(n):
        s=np.stack([np.bincount(e_[:,0],a[e_[:,1],k],len(P))+np.bincount(e_[:,1],a[e_[:,0],k],len(P)) for k in range(a.shape[1])],1); a=.4*a+.6*s/np.maximum(deg,1)[:,None]
    return a
cw=((P[:,2]>1.33)&(P[:,2]<1.425))[:,None]; u=np.where(cw,soft(u,16),soft(u,6)); cloth=((u[:,2]+u[:,3]>.6)|cw[:,0]&(u[:,0]<.3))[:,None]; P=np.where(cloth,soft(P,4),P); 
for _ in range(5):
    P1=soft(P,1); P1=P1-1.04*(soft(P1,1)-P1); P=np.where((u[:,0]>.6)[:,None],P1,P)
np.savez(d+'/soft.npz',P=P,u=u); av=np.zeros(len(P)); ac=np.zeros(len(P))
for k in range(3):
    q_=uv[:,k]*.9+uv.mean(1)*.1; np.add.at(av,F[:,k],ao[np.clip((q_[:,1]*1024).astype(int),0,1023),np.clip((q_[:,0]*1024).astype(int),0,1023)]); np.add.at(ac,F[:,k],1)
av=soft((av/np.maximum(ac,1))[:,None],3)[:,0]
AX=.0555; lab=u[F].mean(1).argmax(1); Mv=P[F].mean(1); fn=N[F].mean(1)
V=lambda *a:np.array(a,np.float32)
step=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
mix=lambda a,b,t:a+(b-a)*np.asarray(t)[:,None]
def noise(p,seed=1):
    i=np.floor(p).astype(np.int64); f=p-i; f=f*f*(3-2*f); o=0
    for k in range(8):
        c=np.array([k&1,k>>1&1,k>>2&1]); q=i+c; h=(q[:,0]*374761393+q[:,1]*668265263+q[:,2]*2147483647+seed*974711)&0xffffffff; h=((h^(h>>13))*1274126177)&0xffffffff; h=((h^(h>>16))&0xffff)/65535.
        o=o+h*np.prod(np.where(c,f,1-f),1)
    return o*2-1
face=(lab==1)&(Mv[:,2]>1.425)&(fn[:,1]<-.25)&(np.abs(Mv[:,0]-AX)<.084)&(Mv[:,1]<-.03)
fuv=lambda p:np.stack([.5+(p[...,0]-AX)/.22,(p[...,2]-1.42)/.22],-1)
UV=uv.copy(); UV[face]=fuv(P[F[face]])
def raster(faces,size):
    """Which triangle covers each pixel, and where in it."""
    tri=np.full((size,size),-1,np.int32); bc=np.zeros((size,size,3),np.float32)
    for i in faces:
        q=UV[i]*size-.5; x0,y0=np.maximum(np.floor(q.min(0)-.6).astype(int),0); x1,y1=np.minimum(np.ceil(q.max(0)+.6).astype(int),size-1)
        (ax,ay),(bx,by),(cx,cy)=q; D=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
        if abs(D)<1e-12 or x1<x0 or y1<y0: continue
        gx,gy=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); a=((by-cy)*(gx-cx)+(cx-bx)*(gy-cy))/D; b=((cy-ay)*(gx-cx)+(ax-cx)*(gy-cy))/D; c=1-a-b
        m=np.minimum(np.minimum(a,b),c); e=.6*np.sqrt(max((q[1]-q[0])@(q[1]-q[0]),(q[2]-q[1])@(q[2]-q[1])))/abs(D)
        ok=(m>=-1e-4)|((m>-e)&(tri[y0:y1+1,x0:x1+1]<0)); tri[y0:y1+1,x0:x1+1][ok]=i; bc[y0:y1+1,x0:x1+1][ok]=np.stack([a,b,c],-1)[ok]
    return tri,bc
SKIN=V(.950,.735,.610); HAIR=V(.950,.815,.560)
def skin(p,n):
    x,y,h=p[:,0]-AX,p[:,1],p[:,2]; c=SKIN*(1+noise(p*260)*.010)[:,None]; r=V(.93,.52,.44)
    bl=np.exp(-((np.abs(x)-.050)/.020)**2-((h-1.503)/.016)**2)*(y<-.03); c=mix(c,r,bl*.34)
    c=mix(c,r,np.exp(-(x/.011)**2-((h-1.506)/.010)**2)*(y<-.09)*.26); c=mix(c,r,step(.080,.10,np.abs(x))*(h>1.47)*(h<1.57)*.25); return c
def eyes(c,rough,p):
    x,h=p[:,0]-AX,p[:,2]
    for s in(-1,1):
        X=(x*s-.0475); H=h-1.5445; t=X/.0275; T=np.clip(1-t*t,0,1); top=.0205*T**.62+.0028*t; bot=-.0165*T**.72+.0028*t
        inside=np.where(np.abs(t)<1,np.minimum(top-H,H-bot),-.01); hood=step(.030,.022,np.abs(X))*(np.abs(t)<1.05)
        c=mix(c,V(.80,.50,.41),np.exp(-((H-top-.0062)/.0011)**2)*step(1.02,.85,np.abs(t))*.65)      # crease of the lid
        c=mix(c,V(.86,.60,.50),step(.0062,.0,H-top)*(H>top-.002)*(np.abs(t)<1.0)*.45)
        e=np.tile(V(.965,.965,.975),(len(x),1)); r=np.hypot(X+.0015*s*0,H-.0012); ang=np.arctan2(H,X); g=r/.0172
        iris=mix(np.tile(V(.42,.80,.97),(len(x),1)),V(.10,.42,.82),step(.35,.92,g)); iris=iris*(1+.13*noise(np.stack([np.cos(ang)*9,np.sin(ang)*9,g*1.2],1),5)*step(.3,.6,g))[:,None]
        iris=mix(iris,V(.55,.90,1.),step(.2,-.9,H/.0172)*step(.95,.7,g)*step(.42,.6,g)*.55); iris=mix(iris,V(.03,.13,.36),step(.86,.99,g)); iris=mix(iris,V(.015,.02,.05),step(.49,.44,g))
        e=mix(e,iris,step(1.03,.97,g)); e=mix(e,e*V(.50,.55,.68),step(.0085,.0,top-H)*.75)
        hx=x-s*.0475
        e=mix(e,V(1,1,1),step(.0044,.0036,np.hypot(hx+.0058,H-.0080))); e=mix(e,V(1,1,1),step(.0022,.0015,np.hypot(hx-.0060,H+.0062))*.8)
        w=step(-.0003,.0004,inside); c=mix(c,e,w); rough=np.where(w>.5,.12,rough)
        thick=.0016+.0022*step(-.9,.9,t); up=np.abs(H-top-thick*.35); c=mix(c,V(.045,.030,.035),step(thick,thick*.72,up)*(np.abs(t)<1.0))
        c=mix(c,V(.30,.17,.14),step(.0009,.0004,np.abs(H-bot))*(np.abs(t)<.97)*.75)
        for a0,ln in((.0225,.0110),(.0195,.0095),(.0160,.0078)):                                     # lashes at the outer corner
            q0=.0205*max(1-(a0/.0275)**2,0)**.62+.0028*a0/.0275; v=(X-a0)/ln; c=mix(c,V(.045,.030,.035),(v>-.1)*(v<1)*step(.0011*1.0,.0006,np.abs(H-q0-.0062*v**1.4*(v>0) if False else H-q0-.0065*np.clip(v,0,1)**1.3)/np.maximum(1-np.clip(v,0,.95),.05)))
        b=(x*s-.0455)/.0265; arch=1.5835+.0065*(1-(b-.25)**2*1.1)-.0010*b; th=.0037*step(1.0,.1,b)*step(-1.05,-.8,b)+.0002; c=mix(c,V(.22,.13,.09),step(th,th*.6,np.abs(h-arch))*(np.abs(b)<1)*.93)
    return c,rough
def mouth(c,rough,p):
    x,h=p[:,0]-AX,p[:,2]; t=x/.0265; line=1.4722+.0074*t*t; T=np.clip(1-t*t,0,1); bow=.0066*T**.8*(1-.20*np.exp(-(x/.0035)**2)); low=.0074*T**.75
    w=step(-.0004,.0008,line+bow-h)*step(-.0004,.0008,h-line+low)*(np.abs(t)<1); c=mix(c,mix(np.tile(V(.86,.44,.42),(len(x),1)),V(.95,.62,.58),np.exp(-(x/.010)**2-((h-line+.0045)/.0022)**2)),w*.85)
    c=mix(c,V(.42,.16,.15),step(.00125,.0005,np.abs(h-line))*step(1.16,1.02,np.abs(t))*.9); rough=np.where(w>.5,.36,rough)
    for s in(-1,1): c=mix(c,V(.72,.40,.33),np.exp(-((x-s*.0062)/.0022)**2-((h-1.4985)/.0014)**2)*.6)
    return c,rough
def tailmap():
    """Every hair point's place along the ponytail and across it, measured over the surface from the tie."""
    import heapq
    hv=u[:,0]>.4; tl=hv&(P[:,0]<-.045)&((P[:,1]>.02)|(P[:,2]<1.45)); nb=[[] for _ in range(len(P))]
    for a,b in e_[tl[e_].all(1)]: l=float(np.linalg.norm(P[a]-P[b])); nb[a].append((b,l)); nb[b].append((a,l))
    D=np.full(len(P),np.inf); st=np.where(tl&(P[:,0]>-.060)&(P[:,2]>1.52))[0]; D[st]=0; hp=[(0.,int(a)) for a in st]
    while hp:
        q,a=heapq.heappop(hp)
        if q>D[a]: continue
        for b,l in nb[a]:
            if q+l<D[b]: D[b]=q+l; heapq.heappush(hp,(q+l,int(b)))
    ok=np.isfinite(D); L=D[ok].max(); bs=np.linspace(0,L,26); C=[];W=[];K=[]
    for q in bs:
        m=ok&(np.abs(D-q)<L/26)
        if m.sum()>5: C.append(P[m].mean(0)); W.append(np.sqrt(((P[m]-P[m].mean(0))**2).sum(1).mean())); K.append(q)
    C,W,K=np.array(C),np.array(W),np.array(K)
    for _ in range(3): C[1:-1]=(C[:-2]+2*C[1:-1]+C[2:])/4; W[1:-1]=(W[:-2]+2*W[1:-1]+W[2:])/4
    T=np.gradient(C,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; I=lambda A,s:np.stack([np.interp(s,K,A[:,k]) for k in range(3)],1)
    s=np.where(ok,D,0); fs=np.linspace(0,K[-1],400); fc=I(C,fs); i0=np.where(ok)[0]; dd=((P[i0][:,None]-fc[None])**2).sum(2)+.05*(D[i0][:,None]-fs[None])**2; wt=np.exp(-(dd-dd.min(1)[:,None])/2e-4); s[i0]=(wt*fs).sum(1)/wt.sum(1)
    c=I(C,s); tt=I(T,s); a=np.cross(tt,V(0,1,0)); a/=np.linalg.norm(a,axis=1)[:,None]; b=np.cross(tt,a); w=np.maximum(np.interp(s,K,W),.004); q=P-c
    print("tail length",L,"points",ok.sum(),"width",W.round(3)); r=np.stack([(q*a).sum(1)/w,(q*b).sum(1)/w,s],1); r[ok]=soft(r,4)[ok]; return r,ok
TM,TOK=tailmap(); PS=soft(P,2)
def strands(p,tm,tw):
    """Combed strands: each keeps its own shade for its whole length, whichever way it runs."""
    c=V(AX,.0,1.555); ax=V(-.045,.085,1.600)-c; ax/=np.linalg.norm(ax); q=p-c; q/=np.maximum(np.linalg.norm(q,axis=1),1e-6)[:,None]; e1=np.cross(ax,V(0,0,1)); e1/=np.linalg.norm(e1); e2=np.cross(ax,e1)
    an=np.arctan2(q@e2,q@e1); po=np.arccos(np.clip(q@ax,-1,1)); x,h=p[:,0]-AX,p[:,2]; rad=np.hypot(x*1.1,h-1.545); ph=np.arctan2(h-1.545,np.abs(x))
    wf=step(-.050,-.082,p[:,1]); wi=((np.abs(x)>.080)&(h<1.53)&(p[:,1]<.0)&(p[:,1]>-.07))*1.; tot=0
    for k,(fr,sd,amp) in enumerate(((14,21,.20),(48,22,.34),(120,23,.60))):
        hd=noise(np.stack([np.cos(an)*fr,np.sin(an)*fr,po*1.6+3],1),sd); fg=noise(np.stack([rad*fr*11,p[:,1]*12+rad*0,ph*1.0+np.sign(x)*9],1),sd+5); wp=noise(np.stack([p[:,0]*fr*3,p[:,1]*fr*3,p[:,2]*6],1),sd+9)
        tl=noise(np.stack([tm[:,0]*fr*.30,tm[:,1]*fr*.30,tm[:,2]*3],1),sd+13)
        v=hd*(1-wf)+fg*wf; v=v*(1-wi)+wp*wi; v=v*(1-tw)+tl*tw; tot=tot+v*amp*2.0
    return tot
def paint(tri,bc,size,isface):
    ok=tri>=0; t=tri[ok]; b=bc[ok]; vi=F[t]; p=(P[vi]*b[...,None]).sum(1); n=(N[vi]*b[...,None]).sum(1); n/=np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]; q=(u[vi]*b[...,None]).sum(1)
    old=(uv[t]*b[...,None]).sum(1); A=(av[vi]*b).sum(1); A=np.clip(A,0,1)
    if isface: q[:]=0; q[:,1]=1
    front=p[:,1]<-.0; bw=q[:,2]+q[:,3]; line=(p[:,1]<.0)&(np.abs(p[:,2]-1.176)<.02)&(np.abs(p[:,0]-.06)<.098)
    q[line,2]=bw[line]*(p[line,2]>1.176); q[line,3]=bw[line]*(p[line,2]<=1.176)
    k=q.argmax(1); x,y,h=p[:,0]-.06,p[:,1],p[:,2]; c=np.zeros_like(p); rough=np.full(len(p),.6)
    m=k==1; c[m]=skin(p[m],n[m]); rough[m]=.52
    if isface: c,rough=eyes(c,rough,p); c,rough=mouth(c,rough,p)
    m=k==0; pp=p[m]; tw=np.clip((TOK[vi[m]]*b[m]).sum(1),0,1); tw=tw*step(-.045,-.060,pp[:,0]); s=strands((PS[vi[m]]*b[m][...,None]).sum(1),(TM[vi[m]]*b[m][...,None]).sum(1),tw); hc=mix(np.tile(HAIR,(len(pp),1)),V(.80,.61,.35),np.clip(-s,0,1)*.46); hc=mix(hc,V(1.,.945,.78),np.clip(s,0,1)*.52); hc=mix(hc,V(.70,.50,.27),step(.75,.30,A[m])*.38)
    band=(np.abs(pp[:,0]+.0535)<.0075)&(pp[:,1]>.02)&(pp[:,2]>1.52); hc[band]=V(.06,.065,.09); c[m]=hc; rough[m]=.50
    weave=noise(p*900,8)*.018
    m=k==2; c[m]=V(.140,.470,.820)*(1+weave[m]+noise(p[m]*40,9)*.02)[:,None]; rough[m]=.86
    m=k==3; c[m]=V(.930,.925,.910)*(1+weave[m]*.7)[:,None]; rough[m]=.86
    m=k==4; o=tex(TC,old[m]); lum=o.mean(1); lum=np.where((p[m][:,1]>-.03)&(h[m]>.90),.23,lum); denim=mix(np.tile(V(.205,.335,.500),(m.sum(),1)),V(.600,.700,.800),step(.24,.60,lum)*.85)*(.80+np.minimum(lum,.4)*.7)[:,None]; blueish=(o[:,2]-o[:,0]>.02)&(o[:,2]-o[:,0]<.33); rip=step(1.,.75,np.hypot((x[m]+.115)/.055,(h[m]-.785)/.085))*front[m]*step(.42,.54,lum); rip=step(.42,.62,rip+noise(p[m]*V(60,60,330),31)*.30*(rip>.05)); thr=step(.05,.40,noise(p[m]*V(22,22,230),32))
    denim=denim*(1+noise(p[m]*V(700,700,160),11)*.05+noise(p[m]*V(160,160,700),12)*.03)[:,None]; denim=mix(denim,mix(np.tile(SKIN*.93,(m.sum(),1)),V(.93,.93,.92),np.maximum(step(.52,.68,lum),thr*.85)),rip); c[m]=np.where((~blueish&(rip<.05))[:,None],V(.205,.335,.500)*(1.+noise(p[m]*500,11)*.05)[:,None],denim); rough[m]=.82
    m=k==5; sc=np.tile(V(.935,.935,.940),(m.sum(),1)); sc=mix(sc,V(.80,.81,.84),np.exp(-((h[m]-.043)/.0022)**2)*.6); sc=mix(sc,V(.62,.63,.66),step(.006,.002,h[m])); c[m]=sc; rough[m]=.48
    sh=1-A; dark=np.where((k==1)[:,None],V(.66,.38,.30),np.where((k==0)[:,None],V(.55,.38,.20),V(.42,.45,.55))); c=c*(1-(sh*(.45 if not isface else .30))[:,None]*(1-dark))
    C=np.zeros((size,size,3),np.float32); R=np.zeros((size,size,3),np.float32); C[ok]=np.clip(c,0,1)
    if not isface: fl=np.zeros((size,size),bool); fl[ok]=(k==1)|(k==2)|(k==3); TNflat[fl]=V(.5,.5,1); hr=np.zeros((size,size),bool); hr[ok]=k==0; TNflat[hr]=V(.5,.5,1)+(TNflat[hr]-V(.5,.5,1))*.25; save(TNflat[::-1],d+'/normal.png')
    R[ok]=np.stack([A,rough,A*0],1)
    f=ok.copy()
    for _ in range(10):                                                                               # bleed past the edges, so no seams show
        for ax,r in((0,1),(0,-1),(1,1),(1,-1)):
            g=np.roll(f,r,ax)&~f; C[g]=np.roll(C,r,ax)[g]; R[g]=np.roll(R,r,ax)[g]; f|=g
    C[~f]=C[ok].mean(0); R[~f]=V(1,.7,0); return C,R
def picture(name):
    i=[i for i in bpy.data.images if i.name.startswith(name)][0]; w,h=i.size; a=np.empty(w*h*4,np.float32); i.pixels.foreach_get(a); return a.reshape(h,w,4)[...,:3].copy()
tex=lambda T,q:T[np.clip((q[:,1]*len(T)).astype(int),0,len(T)-1),np.clip((q[:,0]*len(T)).astype(int),0,len(T)-1)]
bpy.ops.wm.open_mainfile(filepath=d+"/flat.blend"); TC=picture("Color"); TN=picture("Normal"); TNflat=TN.copy()
t0=time.time()
for nm,fs,size,isf in(("face",np.where(face)[0],1024,True),("body",np.where(~face)[0],2048,False)):
    ch=d+f'/raster_{nm}.npz'; import os
    if not os.path.exists(ch): a_,b_=raster(fs,size); np.savez(ch,a=a_,b=b_)
    z_=np.load(ch); C,R=paint(z_['a'],z_['b'],size,isf); save(C[::-1],d+f"/{nm}_color.png"); save(R[::-1],d+f"/{nm}_orm.png"); print(nm,time.time()-t0)
# ---- the model again, standing on the ground and facing forward
bpy.ops.wm.read_factory_settings(use_empty=True); P2=P.copy(); P2[:,0]-=.06
me=bpy.data.meshes.new("tripo"); me.from_pydata(P2.tolist(),[],F.tolist()); me.uv_layers.new(name="UVMap").data.foreach_set("uv",UV.reshape(-1).astype(np.float32)); o=bpy.data.objects.new("tripo",me); bpy.context.scene.collection.objects.link(o)
def stuff(nm,normal):
    m=bpy.data.materials.new(nm); m.use_nodes=True; nt=m.node_tree; b=nt.nodes["Principled BSDF"]
    def pic(f,data):
        n=nt.nodes.new("ShaderNodeTexImage"); n.image=bpy.data.images.load(f); n.image.colorspace_settings.name='Non-Color' if data else 'sRGB'; n.image.pack(); return n
    nt.links.new(pic(d+f"/{nm}_color.png",0).outputs[0],b.inputs["Base Color"]); s=nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(pic(d+f"/{nm}_orm.png",1).outputs[0],s.inputs[0]); nt.links.new(s.outputs[1],b.inputs["Roughness"]); nt.links.new(s.outputs[2],b.inputs["Metallic"])
    if normal: k=nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(pic(d+"/normal.png",1).outputs[0],k.inputs[1]); k.inputs[0].default_value=.8; nt.links.new(k.outputs[0],b.inputs["Normal"])
    return m
me.materials.append(stuff("body",True)); me.materials.append(stuff("face",False)); me.polygons.foreach_set("material_index",face.astype(np.int32)); me.polygons.foreach_set("use_smooth",np.ones(len(F),bool)); np.save(d+"/face.npy",face)

for k,n_ in enumerate(("hair","skin","blue","white","jeans","shoe")): me.attributes.new("l_"+n_,"FLOAT","POINT").data.foreach_set("value",u[:,k].astype(np.float32))
bpy.ops.wm.save_as_mainfile(filepath=d+"/painted.blend")
