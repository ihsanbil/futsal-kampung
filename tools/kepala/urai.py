# urai.py: jahitan + uv di jaring penuh -> urai.npz (X,T,uv per sudut)
import numpy as np, bpy, bmesh, time, heapq
from mathutils.bvhtree import BVHTree
from mathutils import Vector
t0=time.time();z=np.load('penuh.npz');N=24049;X=z['X'][:N].astype(float);T=z['T']
pakai=(X[:,1]>1.40)&(abs(X[:,0])<.0985);T=T[pakai[T].all(1)]
# buang serpihan yang terlepas
import collections
ind=np.arange(N)
def akar(i):
    while ind[i]!=i: ind[i]=ind[ind[i]];i=ind[i]
    return i
for t in T: r=akar(t[0]);ind[akar(t[1])]=r;ind[akar(t[2])]=r
ak=np.array([akar(i) for i in range(N)]);c=collections.Counter(ak[T[:,0]]);print('pulau',c.most_common(4));T=T[ak[T[:,0]]==c.most_common(1)[0][0]]
f=np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]);nr=np.zeros_like(X);[np.add.at(nr,T[:,k],f) for k in range(3)];nr/=np.linalg.norm(nr,axis=1,keepdims=True)+1e-15
# terbuka ke luar? sinar ke 60 arah
tr=BVHTree.FromPolygons([Vector(x) for x in X],[tuple(t) for t in T.tolist()])
rg=np.random.default_rng(1);A=rg.normal(size=(60,3));A/=np.linalg.norm(A,axis=1,keepdims=True)
pk=np.unique(T);buka=np.ones(N)
for i in pk:
    p=X[i]+nr[i]*.0004;n=h=0
    for d in A:
        if d@nr[i]<.1: continue
        n+=1;h+=tr.ray_cast(Vector(p),Vector(d),.25)[0] is not None
    buka[i]=1-h/max(n,1)
print('sudut',time.time()-t0)
E_=np.unique(np.sort(np.r_[T[:,:2],T[:,1:],T[:,[2,0]]],1),axis=0);der=np.bincount(E_.ravel(),minlength=N)+1e-9
def rata(x,n):
    x=x.astype(float)
    for _ in range(n):
        y=np.zeros(N);np.add.at(y,E_[:,0],x[E_[:,1]]);np.add.at(y,E_[:,1],x[E_[:,0]]);x=.5*x+.5*y/der
    return x
np.save('buka.npy',buka)
b=rata(buka,3)
mulut=(b<.12)&(X[:,1]>1.555)&(X[:,1]<1.605)&(abs(X[:,0])<.05)
hidung=(b<.10)&(X[:,1]>1.60)&(X[:,1]<1.635)&(abs(X[:,0])<.03)&(X[:,2]>.06)
# mulut: ambil bagian yang tersambung terbesar
def terbesar(m):
    Tm=T[m[T].all(1)];i2=np.arange(N)
    def ak(i):
        while i2[i]!=i: i2[i]=i2[i2[i]];i=i2[i]
        return i
    for t in Tm: r=ak(t[0]);i2[ak(t[1])]=r;i2[ak(t[2])]=r
    r=np.array([ak(i) for i in range(N)]);c=collections.Counter(r[Tm[:,0]]).most_common(2);print(c);return [(r==k)&m for k,_ in c]
mul=terbesar(mulut)[0]
print('mulut titik',mul.sum(),X[mul].min(0).round(3),X[mul].max(0).round(3),'hidung',hidung.sum())
dal=mul[T].all(1)
# jalur belakang: jalan terpendek dari ubun-ubun ke tepi bawah lewat x=0
tet=collections.defaultdict(list)
for a_,b_ in E_: tet[a_].append(b_);tet[b_].append(a_)
def jalur(s,g,biaya):
    H=[(0,s)];d={s:0};p={}
    while H:
        q,i=heapq.heappop(H)
        if i==g: break
        if q>d[i]: continue
        for k in tet[i]:
            c=q+np.linalg.norm(X[i]-X[k])*(1+biaya(k))
            if c<d.get(k,9e9): d[k]=c;p[k]=i;heapq.heappush(H,(c,k))
    o=[g]
    while o[-1]!=s: o.append(p[o[-1]])
    return o
dek=lambda q,m=None:pk[np.argmin(((X[pk]-q)**2).sum(1))]
ubun=dek(np.array([0,1.758,-.005]));e=collections.Counter(tuple(sorted((int(t[k]),int(t[(k+1)%3])))) for t in T for k in range(3));tepi=np.unique([k for k,v in e.items() if v==1])
bl=tepi[np.argmin(abs(X[tepi,0])*3+X[tepi,2])]
bi=lambda k:abs(X[k,0])*400+(50 if X[k,2]>.0 and X[k,1]<1.7 else 0)
J=jalur(ubun,bl,bi);print('jalur',len(J),X[bl])
me=bpy.data.meshes.new('k');Xw=X.copy()
# muka dibesarkan, belakang kepala dan leher dikecilkan supaya muka dapat piksel paling banyak
pusat=np.array([0,1.635,.02]);v=X-pusat;depan=np.clip((X[:,2]-.0)/.07,0,1);tinggi=np.clip((X[:,1]-1.50)/.05,0,1)*np.clip((1.735-X[:,1])/.03,0,1)
fk=.50+.50*(depan**2*(3-2*depan))*tinggi;Xw=pusat+v*rata(fk,20)[:,None]
me.from_pydata([Vector(x) for x in Xw],[],T.tolist());o=bpy.data.objects.new('k',me);bpy.context.collection.objects.link(o);bpy.context.view_layer.objects.active=o;o.select_set(True)
ps=set(tuple(sorted(x)) for x in zip(J,J[1:]))
bm=bmesh.new();bm.from_mesh(me);bm.verts.ensure_lookup_table();bm.faces.ensure_lookup_table()
for ed in bm.edges:
    k=tuple(sorted((ed.verts[0].index,ed.verts[1].index)))
    if k in ps: ed.seam=True
    q=[f_.index for f_ in ed.link_faces]
    if len(q)==2 and dal[q[0]]!=dal[q[1]]: ed.seam=True
bm.to_mesh(me);bm.free()
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
try: bpy.ops.uv.unwrap(method='MINIMUM_STRETCH',fill_holes=True,margin=.004,iterations=60)
except Exception as x: print('SLIM gagal',x);bpy.ops.uv.unwrap(method='ANGLE_BASED',margin=.004)
bpy.ops.object.mode_set(mode='OBJECT')
uv=np.zeros(len(me.loops)*2,np.float32);me.uv_layers.active.data.foreach_get('uv',uv);uv=uv.reshape(-1,3,2)
print('urai',time.time()-t0,uv.min((0,1)),uv.max((0,1)))
np.savez('urai.npz',X=X,T=T,uv=uv,nr=nr,buka=buka,dalam=dal,hidung=hidung)
from PIL import Image,ImageDraw
im=Image.new('RGB',(1400,1400),(40,40,40));d=ImageDraw.Draw(im)
w=(nr@np.array([.4,.5,.75])).clip(0,1)
for t,u in zip(T,uv):
    g=int(60+190*w[t].mean());d.polygon([(p[0]*1400,(1-p[1])*1400) for p in u],fill=(g,int(g*.8),int(g*.7)))
im.save('uv.jpg',quality=88)
