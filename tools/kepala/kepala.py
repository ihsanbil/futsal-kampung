# kepala.py: membuat kepala game dari bentuk Humanoit. Keluaran: kepala.npz (jaring ringan, geseran, bobot tulang, uv) dan penuh.npz untuk memanggang gambar.
import sys, numpy as np, time; sys.path.insert(0,'.'); sys.path.insert(0,'../skrip')
from resep import *; from baca import muat as mg
import bpy, bmesh
from mathutils.bvhtree import BVHTree
from mathutils import Vector
t0=time.time()
T=np.fromfile(D+'t_segi.bin',np.uint32).reshape(-1,3).astype(int)
GAME=__import__('os').environ.get('GAME','../..')+'/assets/pemain.glb'
j,a=mg(GAME);nm={x['mesh']:x['name'] for x in j['nodes'] if 'mesh' in x};LAMA={}
for i,m in enumerate(j['meshes']):
    p=m['primitives'][0]
    if nm[i]=='Kepala':
        A=p['attributes'];LAMA=dict(X=a(A['POSITION']).astype(float),T=a(p['indices']).reshape(-1,3).astype(int),U=a(A['TEXCOORD_0']),J=a(A['JOINTS_0']),W=a(A['WEIGHTS_0']),C=a(A['COLOR_0']),
            G={n:a(t['POSITION']) for n,t in zip(m['extras']['targetNames'],p['targets'])})
Xo,To=LAMA['X'],LAMA['T']
halus=lambda x:np.clip(x,0,1)**2*(3-2*np.clip(x,0,1))
# ---- letak: puncak 1.76, dagu 1.54, mata depan 0.1122
S=.22/.2385;atas=B0[:N,1].max();dz=.1122-S*B0[N:N+1540,2].max()
letak=lambda X:np.c_[X[:,0]*S,1.76+(X[:,1]-atas)*S,X[:,2]*S+dz]
P0=letak(B0)
def pohon(X,T): return BVHTree.FromPolygons([Vector(x) for x in X],[tuple(t) for t in T.tolist()])
def bary(X,T,i,p):
    A,B,C=X[T[i,0]],X[T[i,1]],X[T[i,2]];u,v,w=B-A,C-A,p-A;d00,d01,d11=(u*u).sum(1),(u*v).sum(1),(v*v).sum(1);d20,d21=(w*u).sum(1),(w*v).sum(1);den=d00*d11-d01*d01+1e-20
    b=(d11*d20-d01*d21)/den;c=(d00*d21-d01*d20)/den;z=np.clip(np.c_[1-b-c,b,c],0,1);return z/z.sum(1,keepdims=True)
def terdekat(tree,P):
    r=[tree.find_nearest(Vector(p)) for p in P];return np.array([q[0] for q in r]),np.array([q[2] for q in r]),np.array([q[3] for q in r])
def normal(X,T):
    f=np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]);n=np.zeros_like(X);[np.add.at(n,T[:,k],f) for k in range(3)];return n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-15)
K0=P0[:N];tl=pohon(Xo,To)
LEBAR=1.06                                             # tempurung baru sedikit lebih lebar dari yang lama; rambut dilebarkan sama
Xl=Xo*[LEBAR,1,1];tl2=pohon(Xl,To)
q,it,ds=terdekat(tl2,K0);bl=bary(Xl,To,it,q)
qn,itn,_=terdekat(tl,K0)
# ---- daerah rambut: gelap di foto kulit lama
from PIL import Image
fk=np.asarray(Image.open(__import__('os').environ.get('GAME','../..')+'/assets/pemain/kulit_a.jpg').convert('L')).astype(float)/255
uv=(LAMA['U'][To[it]]*bl[...,None]).sum(1);cepak=1-halus((fk[(uv[:,1]*2047).astype(int),(uv[:,0]*2047).astype(int)]-.25)/.3)
E_=np.unique(np.sort(np.r_[T[:,:2],T[:,1:],T[:,[2,0]]],1),axis=0);der=np.bincount(E_.ravel(),minlength=N)[:,None]
def ratakan(x,n):
    x=x.reshape(N,-1).astype(float)
    for _ in range(n):
        y=np.zeros_like(x);np.add.at(y,E_[:,0],x[E_[:,1]]);np.add.at(y,E_[:,1],x[E_[:,0]]);x=.5*x+.5*y/der
    return x
dalam=(K0[:,1]>1.55)&(K0[:,2]<.10)&(ds>.012)&(abs(K0[:,0])<.045)&(K0[:,1]<1.63)         # rongga mulut dan hidung
telinga=halus((abs(K0[:,0])-.068)/.006)*(K0[:,1]>1.60)*(K0[:,1]<1.68)
wt=ratakan(cepak*(K0[:,1]>1.60)*(1-telinga),25)[:,0]*(1-telinga)
rahang=1.532+np.clip((.085-K0[:,2])/.10,0,1)*.05
wl=halus((rahang-K0[:,1])/.040)
w=np.maximum(wt,wl);w[dalam]=0
tujuan=np.where(wl[:,None]>=wt[:,None],qn,q)
GES=ratakan((tujuan-K0)*w[:,None],6)
K1=K0+GES
hidup=(1-wl)*(1-ratakan(wt,10)[:,0])                                                   # geseran muka tidak menyentuh leher dan tempurung
print('letak',time.time()-t0,'geser tempurung maks',np.abs(GES).max().round(4))
# ---- semua bentuk
def bentuk(X):                                       # titik penuh hasil resep -> geseran di ruang game
    P=letak(X)-P0;G=P.copy();G[:N]*=hidup[:,None];return G
B={}
def tambah(n,G): B[n]=G.astype(np.float32)
sudut_mulut=np.where((K0[:,1]>1.56)&(K0[:,1]<1.60)&(K0[:,2]>.08))[0]
nn=lambda k:as2[k]-B0
tambah('kedip',bentuk(B0+nn('e_blink')))
tambah('mulut',bentuk(B0+nn('e_jawOpen')*.72+nn('e_upperLip')*.12+nn('e_lowerLip')*.15))
tambah('senyum',bentuk(B0+nn('e_smile')*.85+nn('e_cheekRaise')*.45+nn('e_squint')*.15))
tambah('garang',bentuk(B0+nn('e_browDown')+nn('e_wrinkle')*.45+nn('e_nostril')*.5+nn('e_squint')*.35+nn('e_upperLip')*.2+nn('e_stretch')*.25))
tambah('kaget',bentuk(B0+nn('e_browRaise')+nn('e_widen')*.9+nn('e_jawOpen')*.12))
for k in ORANG:
    if k!='dasar': tambah(k,bentuk(orang(**ORANG[k])))
def dua(**k):                                        # satu geseran, nilai +1
    return bentuk(B0+sum(g(n,v) for n,v in k.items()))
tambah('rahang',dua(jawWidth=90,jawHeight=-40,chinWidth=40));tambah('dagu',dua(chinLength=80,chinDepth=45));tambah('pipi',dua(cheekVolume=95,cheekbone=20))
tambah('hidung',dua(noseWidth=95));tambah('mancung',dua(bridge=85,noseDepth=70,tipAngle=-25));tambah('bibir',dua(upperLip=85,lowerLip=85,mouthDepth=20));tambah('alis',dua(browDepth=85,browHeight=-55))
tambah('mata',dua(eyeSize=90,eyeOpen=60,eyeWidth=40));tambah('sudut',dua(eyeTilt=95));tambah('lipat',dua(eyeOpen=-70,browHeight=-50,eyeDepth=25));tambah('panjang',dua(noseLength=95));tambah('telinga',dua(earSize=95,earAngle=85))
# anak: geseran lama dipindah ke bentuk baru lewat titik terdekat yang dirata-ratakan
def pindah(D_,P,s=.010,k=24):
    o=np.zeros_like(P);
    for i in range(0,len(P),400):
        r=((P[i:i+400,None]-Xo[None])**2).sum(2);ix=np.argpartition(r,k,1)[:,:k];g_=np.exp(-np.take_along_axis(r,ix,1)/(2*s*s))+1e-12;o[i:i+400]=(D_[ix]*g_[...,None]).sum(1)/g_.sum(1,keepdims=True)
    return o
tambah('anak',pindah(LAMA['G']['anak'],np.r_[K1,P0[N:]]))
print('bentuk',len(B),time.time()-t0)
np.savez('penuh.npz',X=np.r_[K1,P0[N:]].astype(np.float32),nama=list(B),G=np.stack(list(B.values())),wl=wl,wt=wt,hidup=hidup,T=T)
