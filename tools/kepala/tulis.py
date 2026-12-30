# tulis.py: kepala_dekat.npz -> kepala.glb (kerangka dan skin disalin dari pemain.glb)
import json,struct,sys,numpy as np;sys.path.insert(0,'.')
from dasar import D
z=np.load('kepala_dekat.npz');nama=[str(x) for x in z['nama']]
b=open(__import__('os').environ.get('GAME','../..')+'/assets/pemain.glb','rb').read();n=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+n]);lama=b[20+n+8:]
buf=bytearray();acc=[];bv=[];mesh=[];mat=[]
def A(x,jenis,mm=False,norm=False):
    x=np.ascontiguousarray(x);buf.extend(b'\0'*(-len(buf)%4));bv.append(dict(buffer=0,byteOffset=len(buf),byteLength=x.nbytes));buf.extend(x.tobytes())
    d=dict(bufferView=len(bv)-1,componentType={'f':5126,'H':5123,'I':5125,'B':5121}[x.dtype.char],count=len(x),type=jenis)
    if mm: d['min'],d['max']=x.min(0).tolist(),x.max(0).tolist()
    if norm: d['normalized']=True
    acc.append(d);return len(acc)-1
def M(nm):
    for i,m in enumerate(mat):
        if m['name']==nm: return i
    mat.append(dict(name=nm,pbrMetallicRoughness=dict(metallicFactor=0)));return len(mat)-1
nz=lambda v:v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
def normal(X,T):
    f=np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]);n=np.zeros_like(X);[np.add.at(n,T[:,k],f) for k in range(3)];return nz(n)
KEP=54
def prim(X,N,U,T,C,J,W,G,NG,m):
    a=dict(POSITION=A(X.astype('f'),'VEC3',True),NORMAL=A(nz(N).astype('f'),'VEC3'),TEXCOORD_0=A(np.c_[U[:,0],1-U[:,1]].astype('f'),'VEC2'),COLOR_0=A((np.clip(C,0,1)*255+.5).astype('B'),'VEC4',norm=True),JOINTS_0=A(J.astype('H'),'VEC4'),WEIGHTS_0=A(W.astype('f'),'VEC4'))
    return dict(attributes=a,indices=A(T.ravel().astype('H'),'SCALAR'),material=M(m),targets=[dict(POSITION=A(g.astype('f'),'VEC3',True),NORMAL=A(q.astype('f'),'VEC3')) for g,q in zip(G,NG)])
sk=j['skins'][0];kp=[k for k,i in enumerate(sk['joints']) if j['nodes'][i]['name']=='Head'][0];print('tulang kepala',kp)
def kaku(n): J=np.zeros((n,4),int);J[:,0]=kp;W=np.zeros((n,4));W[:,0]=1;return J,W
def muka(k): return prim(z[k+'X'],z[k+'N'],z[k+'U'],z[k+'T'],z[k+'C'],z[k+'J'],z[k+'W'],z[k+'G'],z[k+'NG'],'Muka')
def mata():
    X=z['mataX'];U=z['mataU'].copy();U[:,0]=(np.clip(U[:,0],0.002,.998)+z['mataS'])/2;U[:,1]=1-U[:,1];J,W=kaku(len(X));G=z['mataG'];return prim(X,z['mataN'],U,z['mataT'],np.ones((len(X),4)),J,W,G,G*0,'Mata baru')
def gigi():
    X=z['gigiX'];J,W=kaku(len(X));G=z['gigiG'];Tp=np.fromfile(D+'m_Teeth.pos.bin',np.float32).reshape(-1,3).astype(float);Tc=np.fromfile(D+'m_Teeth.color.bin',np.float32).reshape(-1,3)
    import kepala_letak as KL;Tp=KL.letak(Tp@KL.MA[:3,:3]+KL.MA[3,:3]);C=np.zeros((len(X),4));C[:,3]=1
    for i in range(0,len(X),100): C[i:i+100,:3]=Tc[((X[i:i+100,None]-Tp[None,::3])**2).sum(-1).argmin(1)*3]
    print('warna gigi',C.min(0),C.max(0));C[:,:3]=np.clip(C[:,:3],0,1)**(1/2.2);T=z['gigiT'];return prim(X,z['gigiN'],z['gigiU'],T,C,J,W,G,np.stack([normal(X+g,T)-normal(X,T) for g in G]),'Gigi baru')
def bulu():
    X=z['buluX'];J,W=kaku(len(X));G=z['buluG'];return prim(X,z['buluN'],np.c_[z['buluU'][:,0],1-z['buluU'][:,1]],z['buluT'],np.c_[(X[:,1]<z['mataX'][:,1].mean()+.0005)*1.,np.zeros((len(X),2)),np.ones(len(X))],J,W,G,G*0,'Bulu mata')
for nm,p in (('Kepala',[muka('dekat'),mata()]),('Rinci',[gigi(),bulu()]),('KepalaTinggi',[muka('tinggi'),mata()]),('KepalaRapi',[muka('rapi'),mata()]),('KepalaJauh',[muka('jauh'),mata()])): mesh.append(dict(name=nm,primitives=p,extras=dict(targetNames=nama),weights=[0.]*len(nama)))
# kerangka
nd=[{k:v for k,v in x.items()} for x in j['nodes']];pakai=0
lamamesh=[i for i,x in enumerate(nd) if 'mesh' in x]
for q,i in enumerate(lamamesh[:5]): nd[i]={**nd[i],'mesh':q,'name':mesh[q]['name']}
buang=set(lamamesh[5:])
for x in nd:
    if 'children' in x: x['children']=[c for c in x['children'] if c not in buang]
for i in buang: nd[i]={'name':'x%d'%i}
sc=[dict(name='Scene',nodes=[i for i in j['scenes'][0]['nodes'] if i not in buang])]
ib=j['accessors'][sk['inverseBindMatrices']];v=j['bufferViews'][ib['bufferView']];o=v.get('byteOffset',0)+ib.get('byteOffset',0);IB=np.frombuffer(lama,np.float32,ib['count']*16,o).reshape(-1,16)
sk={**sk,'inverseBindMatrices':A(IB,'MAT4')}
buf.extend(b'\0'*(-len(buf)%4));J=dict(asset=dict(version='2.0'),scene=0,scenes=sc,nodes=nd,meshes=mesh,materials=mat,accessors=acc,bufferViews=bv,buffers=[dict(byteLength=len(buf))],skins=[sk])
t=json.dumps(J,separators=(',',':')).encode();t+=b' '*(-len(t)%4);f=sys.argv[1];open(f,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(t)+len(buf))+struct.pack('<I4s',len(t),b'JSON')+t+struct.pack('<I4s',len(buf),b'BIN\0')+bytes(buf));print(f,(len(buf)+len(t))//1024,'KB')
