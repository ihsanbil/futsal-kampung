# masker.py: alis helai, kumis, jenggot, cambang, cepak, pori -> gambar/{alis,bulu,muka_n}.png
import sys, numpy as np, time; sys.path.insert(0,'.')
from rasterku import *; from PIL import Image, ImageDraw, ImageFilter
import bpy; from mathutils.bvhtree import BVHTree; from mathutils import Vector
from resep import MA; t0=time.time()
Dt=__import__('os').environ['HUMANOIT']+'/data_kepala/'
z=np.load('urai.npz');X,T,nr=z['X'],z['T'],z['nr'];uv=np.load('uvjadi.npz')['uv'].astype(float);L=np.load('lapis.npz');ix,bb,P,lip=L['ix'],L['bb'],L['P'],L['lip'];U=ix.shape[0];m=ix>=0
pn=np.load('penuh.npz')
# ---- alis: helai Humanoit ditempel ke kulit
import kepala_letak as KL
ha=np.fromfile(Dt+'m_Individual_brow_hairs.pos.bin',np.float32).reshape(-1,3).astype(float);hi=np.fromfile(Dt+'m_Individual_brow_hairs.idx.bin',np.uint32).reshape(-1,3).astype(int)
ha=KL.letak(ha@MA[:3,:3]+MA[3,:3])
muka=np.where((X[T].mean(1)[:,1]>1.60))[0];tr=BVHTree.FromPolygons([Vector(x) for x in X],[tuple(t) for t in T[muka].tolist()])
def ke_uv(Q):
    o=np.zeros((len(Q),2))
    for k,q in enumerate(Q):
        p,_,i,_=tr.find_nearest(Vector(q));f=muka[i];A,B,C=X[T[f]];p=np.array(p);v0,v1,v2=B-A,C-A,p-A;d=[v0@v0,v0@v1,v1@v1,v2@v0,v2@v1];q_=d[0]*d[2]-d[1]**2+1e-20;b=(d[2]*d[3]-d[1]*d[4])/q_;c=(d[0]*d[4]-d[1]*d[3])/q_;o[k]=uv[f,0]*(1-b-c)+uv[f,1]*b+uv[f,2]*c
    return o
hu=ke_uv(ha);G=2;im=Image.new('L',(U*G,U*G));d=ImageDraw.Draw(im);q=np.c_[hu[:,0]*U*G,(1-hu[:,1])*U*G]
for t in hi:
    p=q[t]
    if np.ptp(p,0).max()<60*G*U/2048: d.polygon([tuple(x) for x in p],fill=255);d.line([tuple(p[0]),tuple(p[1])],fill=235,width=1)
alis=np.asarray(im.resize((U,U),Image.BOX)).astype(np.float32)/255
dasar=np.asarray(Image.fromarray((alis*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7*U/2048))).astype(np.float32)/255
tebal=np.asarray(Image.fromarray((np.clip(alis,0,1)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(11*U/2048))).astype(np.float32)/255
alis=np.clip(alis*.70+dasar*.28,0,.88);print('alis',time.time()-t0,alis.max())
# ---- bulu: daerahnya dari letak di muka (satuan meter), helainya digores satu per satu
x,y,s=abs(P[...,0]),P[...,1],P[...,2];h=lambda v:np.clip(v,0,1)**2*(3-2*np.clip(v,0,1))
LB=np.load('tanda.npz');bw,ba,ht,dg,sd=[float(LB[k]) for k in ('bibir_bawah','bibir_atas','hidung','dagu','sudut_x')];print('tanda',bw,ba,ht,dg,sd)
ln=1-np.clip(lip*1.6,0,1)
lk=np.clip(x/(sd+.0075),0,1.2)
atasnya=ht-.0010-(ht-ba+.0040)*lk**1.9-.0014*np.exp(-(x/.003)**2);bawahnya=ba-.0035-.0075*np.clip((x-.010)/.016,0,1)**1.4
kumis=h((s-.080)/.012)*h((atasnya-y)/.0045)*h((y-bawahnya)/.0028)*(1-h((x-sd-.0045)/.0045))*(.50+.50*h((x-.0010)/.0045))
jenggot=h((bw-.004-y)/.006)*h((y-(dg-.016))/.012)*h((s-.055)/.02)*(1-h((x-.021)/.011))*(.75+.25*h((bw-.012-y)/.006))
pinggir=h((1.615-y)/.012+np.clip((.02-s)/.02,0,1)*2.2)      # cambang naik di depan telinga
rahang_y=1.532+np.clip((.085-s)/.10,0,1)*.05
cambang=pinggir*h((y-(rahang_y-.016))/.012)*h((s-.005)/.014)*(1-h((s-.092)/.02)*h((y-bw+.002)/.01))*h((x-.020)/.012)*(1-h((y-(1.588+np.clip((.055-s)/.05,0,1)*.075))/.012))
cambang*=(1-h((y-1.668)/.01))
from garisrambut import garis
sg,az_=garis(P);tg=np.clip(R0:=np.random.default_rng(8).normal(size=(U,U)),-3,3);tg=np.asarray(Image.fromarray(((tg/6+.5)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9*U/2048))).astype(np.float32)/255;tg=(tg-tg.mean())/tg.std()
smp=h((az_-1.25)/.25);cep=h((sg+.0015+tg*.0018)/(.0065*(1-smp)+.026*smp))**(1-.35*smp)*m
cep*=1-h((x-.0772)/.003)*h((1.6835-y)/.004)*(y>1.598)*(s<.040)*(s>-.030)
Image.fromarray((np.clip(cep,0,1)*255).astype(np.uint8)).save('gambar/cepak_halus.png')
R=np.random.default_rng(3)
def gores(den,n,pj,arah,tb=1,acak=.35):      # n helai menurut kepekatan; arah di ruang gambar
    im=Image.new('L',(U*G,U*G));d=ImageDraw.Draw(im);w=np.where(m,np.clip(den,0,1),0);c=np.cumsum(w.ravel());k=np.searchsorted(c,R.random(n)*c[-1]);yy,xx=np.unravel_index(np.clip(k,0,U*U-1),(U,U))
    f=U*G/2048.
    for a,b in zip(xx,yy):
        ax,ay=arah(a/U,b/U);t=np.arctan2(ay,ax)+R.normal()*acak;l=pj*f*(.6+.8*R.random());X0,Y0=(a+R.random())*G,(b+R.random())*G;t2=t+R.normal()*.35
        p=[(X0,Y0),(X0+np.cos(t)*l*.5,Y0+np.sin(t)*l*.5),(X0+np.cos(t)*l*.5+np.cos(t2)*l*.5,Y0+np.sin(t)*l*.5+np.sin(t2)*l*.5)];d.line(p,fill=int(150+105*R.random()),width=tb)
    a=np.asarray(im.resize((U,U),Image.BOX)).astype(np.float32)/255;return a
bawah=lambda a,b:((a-.5)*.9,1.)
sam=lambda a,b:(np.sign(a-.5)*1.1,.8)
def lapis(den,n,pj,ar,dasar_=.30): g=gores(den,n,pj,ar,2);return np.clip(g*1.5+dasar_*den,0,1)*np.clip(den*3,0,1)
K=lapis(kumis*ln,5200,17,sam,.50);J=lapis(jenggot*ln,5200,19,bawah,.50);C=lapis(cambang*ln,14000,15,bawah,.40)
atas=lambda a,b:((a-.5)*1.4,(b-.02)*1.2+.05)
CP=np.clip(lapis(cep,60000,13,atas,.86)*np.clip(.45+cep,0,1),0,1)
TB=np.clip(gores(np.clip(tebal*2.2,0,1)*(1-alis*.4),3000,15,lambda a,b:(np.sign(a-.5)*1.,-.55),2,.3)*1.2+tebal*.5,0,1)
print('goresan',time.time()-t0)
def simpan(a,n,mode): Image.fromarray((np.clip(a,0,1)*255).round().astype(np.uint8),mode).save('gambar/'+n+'.png')
for g in (K,J,C): g[1700:]=0      # daun telinga tidak berbulu
from scipy.ndimage import distance_transform_edt, binary_erosion
_m=binary_erosion(m,iterations=2);_d,_i=distance_transform_edt(~_m,return_indices=True);_s=(~_m)&(_d<=40)      # dilebarkan melewati tepi sambungan, supaya tidak ada garis kulit di belakang kepala cepak
for g in (K,J,C,CP): g[_s]=g[_i[0][_s],_i[1][_s]]
simpan(np.stack([K,J,C,CP],-1),'bulu_muka','RGBA');np.save('alis.npy',alis.astype(np.float32))
simpan(np.stack([alis,np.clip(lip,0,1),TB],-1),'alis_muka','RGB')
