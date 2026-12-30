# ringan.py: jaring kepala ringan (dekat), mata, gigi, bulu mata -> kepala_dekat.npz
import sys, numpy as np, time; sys.path.insert(0,'.')
import meshoptimizer as mo, bpy
from mathutils.bvhtree import BVHTree; from mathutils import Vector
from resep import *; import kepala_letak as KL
import ctypes, meshoptimizer.simplifier as _ms;_ms.lib.meshopt_simplifyWithAttributes.argtypes=[ctypes.c_void_p,ctypes.c_void_p,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_size_t,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_size_t,ctypes.c_float,ctypes.c_uint,ctypes.c_void_p];_ms.lib.meshopt_simplifyWithAttributes.restype=ctypes.c_size_t
t0=time.time();z=np.load('urai.npz');X,T,buka=z['X'],z['T'],z['buka'];uj=np.load('uvjadi.npz');uv,dal=uj['uv'],uj['dalam'];pn=np.load('penuh.npz');nama=[str(x) for x in pn['nama']];G=pn['G'].astype(np.float64)
XX=pn['X'].astype(np.float64);TA=pn['T']
def normal(X,T):
    f=np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]);n=np.zeros_like(X);[np.add.at(n,T[:,k],f) for k in range(3)];return n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-15)
def tangen(X,T,U,Nr):
    e1,e2=X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]];d1,d2=U[T[:,1]]-U[T[:,0]],U[T[:,2]]-U[T[:,0]];r=1/(d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]+1e-20)
    s=(e1*d2[:,1:]-e2*d1[:,1:])*r[:,None];b=(e2*d1[:,:1]-e1*d2[:,:1])*r[:,None];w=np.linalg.norm(np.cross(e1,e2),axis=1,keepdims=True);s=np.clip(s,-10,10)*w;b=np.clip(b,-10,10)*w
    S,B_=np.zeros_like(X),np.zeros_like(X)
    for k in range(3): np.add.at(S,T[:,k],s);np.add.at(B_,T[:,k],b)
    S-=Nr*(S*Nr).sum(1,keepdims=True);S/=np.linalg.norm(S,axis=1,keepdims=True)+1e-15;return np.c_[S,np.where((np.cross(Nr,S)*B_).sum(1)<0,-1,1)]
NB=normal(X,T);NG=np.stack([normal(X+G[k,:N],T)-NB for k in range(len(nama))])
# titik unik (titik, uv)
kun=np.c_[T.reshape(-1,1),np.round(uv.reshape(-1,2)*65536)].astype(np.int64);u,iv=np.unique(kun,axis=0,return_inverse=True);F=iv.reshape(-1,3).astype(np.uint32);vi=u[:,0].astype(int);UV=(u[:,1:]/65536).astype(np.float32)
print('titik penuh',len(u),'segi',len(F))
penting=np.zeros(N);y,x,s=X[:,1],abs(X[:,0]),X[:,2]
gr=np.stack([G[nama.index(k),:N] for k in ('mulut','senyum','garang','kedip','wajah2','wajah4','tua')],1).reshape(N,-1)/.01
atr=np.c_[NB[vi]*1.0,NG[nama.index('tua')][vi]*.6,NG[nama.index('senyum')][vi]*.5,NG[nama.index('garang')][vi]*.4,UV*4].astype(np.float32)
def sederhana(sasaran,F0=F):
    o=np.zeros(len(F0)*3,np.uint32)
    n=mo.simplify_with_attributes(o,F0.ravel().astype(np.uint32),X[vi].astype(np.float32),atr,np.full(atr.shape[1],.35 if sasaran>4000 else .15,np.float32),target_index_count=sasaran*3,target_error=1.0)
    n=n[0] if isinstance(n,tuple) else n;return o[:n].reshape(-1,3)
muka_dal=(dal)
Fl,Fd=F[~dal],F[dal]
def kompak(F): k,i=np.unique(F.ravel(),return_inverse=True);return k,i.reshape(-1,3)
hasil={}
for nm_,a_,b_ in (('dekat',8200,520),('tinggi',4600,120),('rapi',2300,0),('jauh',950,0)):
    q=sederhana(a_,Fl);q=np.r_[q,sederhana(b_,Fd)] if b_ else q
    k,t=kompak(q);hasil[nm_]=(k,t);print(nm_,len(k),'titik',len(t),'segi',time.time()-t0)
# bobot tulang dari kepala lama
import kepala as K
def isi_lama(P,kecuali=None):
    q,i,_=K.terdekat(K.tl,P);b=K.bary(Xo,To,i,q);return i,b
Xo,To,L=K.Xo,K.To,K.LAMA
def tulang(P):
    i,b=isi_lama(P);J=L['J'][To[i]].astype(int);W=L['W'][To[i]].astype(float);W=W/W.sum(-1,keepdims=True)*b[...,None];o=np.zeros((len(P),71))
    for a in range(3):
        for c in range(4): np.add.at(o,(np.arange(len(P)),J[:,a,c]),W[:,a,c])
    ix=np.argsort(-o,1)[:,:4];w=np.take_along_axis(o,ix,1);w/=w.sum(1,keepdims=True);return ix.astype(np.uint8),w.astype(np.float32),(L['C'][To[i]]*b[...,None]).sum(1)
ao=np.clip(.35+.65*np.clip(buka/.62,0,1),0,1)
simpan={'nama':np.array(nama)}
for n,(k,t) in hasil.items():
    v=vi[k];J,W,C=tulang(X[v]);P=X[v];minyak=np.exp(-((P[:,0]/.018)**2+((P[:,1]-1.635)/.045)**2))*(P[:,2]>.08)*.8+np.clip((P[:,1]-1.665)/.02,0,1)*(P[:,2]>.075)*.35
    tel=np.clip((abs(P[:,0])-.070)/.006,0,1)*(P[:,1]>1.60)*(P[:,1]<1.68);hid=np.clip((P[:,2]-.122)/.012,0,1)
    sat=np.clip(np.c_[ao[v],np.maximum(tel*.85,hid*.45),minyak,np.ones(len(v))],0,1)
    tg=tangen(P,t,UV[k].astype(float),NB[v])
    for a,b in (('X',P),('N',NB[v]),('U',UV[k]),('T',t),('J',J),('W',W),('C',sat),('TG',tg),('G',G[:,v]),('NG',NG[:,v])): simpan[n+a]=b
# ---- mata: bagian depan bola mata saja
E=np.fromfile(D+'l_eyeLeft.bin',np.uint32).reshape(-1,3).astype(int);EU=np.fromfile(D+'m_Left_eye.uv.bin',np.float32).reshape(-1,2)
ms=[]
for sisi,(aw,ak) in enumerate((BAG['mataL'],BAG['mataR'])):
    f=np.fromfile(D+('l_eyeLeft' if sisi==0 else 'l_eyeRight')+'.bin',np.uint32).reshape(-1,3).astype(int);f=f-f.min();P=XX[aw:ak];c=P.mean(0);d_=(P-c)[:,2]/np.abs(P-c).max()
    f=f[(d_[f]>-.05).all(1)];nn=normal(P,f);U_=np.fromfile(D+('m_Left_eye' if sisi==0 else 'm_Right_eye')+'.uv.bin',np.float32).reshape(-1,2)
    o=np.zeros(f.size,np.uint32);at=np.c_[nn,U_*3].astype(np.float32);r=mo.simplify_with_attributes(o,f.ravel().astype(np.uint32),P.astype(np.float32).copy(),at,np.full(5,.3,np.float32),target_index_count=260*3,target_error=1.0);r=r[0] if isinstance(r,tuple) else r
    k,t=kompak(o[:r].reshape(-1,3));ms.append((P[k],nn[k],U_[k],t,G[:,aw:ak][:,k]));print('mata',len(k),len(t),U_[k].min(0),U_[k].max(0))
nL=len(ms[0][0]);P=np.r_[ms[0][0],ms[1][0]];kep=[i for i in range(71)]
simpan.update(mataX=P,mataN=np.r_[ms[0][1],ms[1][1]],mataU=np.r_[ms[0][2],ms[1][2]],mataT=np.r_[ms[0][3],ms[1][3]+nL],mataG=np.concatenate([ms[0][4],ms[1][4]],1),mataS=np.r_[np.zeros(nL),np.ones(len(ms[1][0]))])
# ---- gigi dan gusi
g0,g1=BAG['gigi'];f=np.fromfile(D+'l_teeth.bin',np.uint32).reshape(-1,3).astype(int);f=f-f.min();P=XX[g0:g1];nn=normal(P,f);U_=np.fromfile(D+'l_toothUV.bin',np.float32).reshape(-1,2)
print('gigi',f.max(),P.min(0).round(3),P.max(0).round(3),U_.min(0),U_.max(0));import gigi as GG;gc_=GG.warna(P,nn,D);gm=np.clip((gc_[:,0]/np.maximum(gc_[:,1],1e-3)-1.2)/1.2,0,1);o=np.zeros(f.size,np.uint32);r=mo.simplify_with_attributes(o,f.ravel().astype(np.uint32),P.astype(np.float32).copy(),np.c_[nn,gm,gc_[:,0]].astype(np.float32),np.array([.3,.3,.3,3,1.5],np.float32),target_index_count=2600*3,target_error=1.0);r=r[0] if isinstance(r,tuple) else r
k,t=kompak(o[:r].reshape(-1,3));simpan.update(gigiP=P,gigiC=gc_[k]);simpan.update(gigiX=P[k],gigiN=nn[k],gigiU=U_[k],gigiT=t,gigiG=G[:,g0:g1][:,k]);print('gigi',len(k),len(t))
# ---- bulu mata: kartu
b0,b1=BAG['bulu'];P=XX[b0:b1];f=np.fromfile(D+'m_Eyelash_cards.idx.bin',np.uint32).reshape(-1,3).astype(int);U_=np.fromfile(D+'m_Eyelash_cards.uv.bin',np.float32).reshape(-1,2);nn=normal(P,f)
print('bulu',f.max(),len(f),U_.min(0),U_.max(0));simpan.update(buluX=P,buluN=nn,buluU=U_,buluT=f,buluG=G[:,b0:b1])
np.savez('kepala_dekat.npz',**simpan);print('selesai',time.time()-t0)
