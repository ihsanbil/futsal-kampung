# panggang.py [ukuran]: semua gambar kepala -> gambar/*.png
import sys, numpy as np, time; sys.path.insert(0,'.')
from rasterku import *; from PIL import Image, ImageDraw, ImageFilter
import os
U=int(sys.argv[1]) if len(sys.argv)>1 else 2048;t0=time.time();os.makedirs('gambar',exist_ok=True)
Dt=__import__('os').environ['HUMANOIT']+'/data_kepala/';Z=__import__('os').environ['HUMANOIT']+'/zip/'
z=np.load('urai.npz');X,T,nr=z['X'],z['T'],z['nr'];uj=np.load('uvjadi.npz');uv,dal=uj['uv'],uj['dalam'];N=24049
Tp=np.fromfile(Dt+'t_segi.bin',np.uint32).reshape(-1,3);Ti=np.fromfile(Dt+'t_indeks.bin',np.uint32).reshape(-1,3);UA=np.fromfile(Dt+'KK_tile.bin',np.float32).reshape(-1,2)*np.float32([2,1])
cari={tuple(t):i for i,t in enumerate(Tp.tolist())};asal=np.array([cari[tuple(t)] for t in T.tolist()]);Us=UA[Ti[asal]]
ix,bb=raster(uv.astype(float),U);m=ix>=0;print('raster',time.time()-t0,'terisi',m.mean().round(3))
P=isi(X,ix,bb,T);uvs=isi_sudut(Us,ix,bb)
lin=lambda c:np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4);srgb=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,1e-9,None)**(1/2.4)-.055)
y,zz,x=P[...,1],P[...,2],P[...,0]
leher=m&(y>1.46)&(y<1.52)&(abs(x)<.07);dahi=m&(y>1.68)&(y<1.70)&(zz>.09);pipi=m&(y>1.59)&(y<1.62)&(zz>.07)&(abs(x)>.03)
acu={'aterang':((207,167,139),(213,166,136),(213,163,136)),'agelap':((84,53,39),(90,58,42),(91,58,41))}
derau=np.random.default_rng(7)
def bintik(s):                    # derau halus berulang mulus pada skala s piksel
    a=derau.normal(size=(U,U)).astype(np.float32);k=np.fft.rfft2(a);fy=np.fft.fftfreq(U)[:,None];fx=np.fft.rfftfreq(U)[None];k*=np.exp(-2*(np.pi*s)**2*(fx**2+fy**2));a=np.fft.irfft2(k,s=(U,U));return (a/a.std()).astype(np.float32)
n1,n2,n3=bintik(1.2*U/2048),bintik(5*U/2048),bintik(28*U/2048)
lip=isi(np.fromfile(Dt+'t_features.bin',np.float32).reshape(-1,4)[:,0:1],ix,bb,T)[...,0]
warna={}
for n in acu:
    g=lin(np.asarray(Image.open(Z+n+'/Face/BaseColor.1001.png').convert('RGB')).astype(np.float32)/255);c=contoh(g,uvs)
    kini=np.array([np.median(c[q],0) for q in (leher,dahi,pipi)]);mau=lin(np.array(acu[n])/255.);k=(mau/kini);print(n,(srgb(kini)*255).round(),k.round(2))
    kk=np.exp(np.log(k).mean(0));c=c*(kk*.75+k[0]*.25)
    c*=np.exp(.030*n1+.022*n2+.014*n3)[...,None]*np.exp(np.stack([.008*n3,-.004*n3,-.006*n3],-1))     # belang halus kulit sungguhan
    kul=np.median(c[dahi|pipi],0);gb=(np.clip(lip,0,1)*.55)[...,None];c=c*(1-gb)+(kul*np.array([.66,.52,.47],np.float32))*(c.mean(-1,keepdims=True)/max(float(np.median(c[lip>.8].mean(-1))),1e-4))*gb
    kul=np.median(c[dahi|pipi],0);lm=c@np.array([.3,.6,.1],np.float32);kr=c/np.maximum(lm,1e-4)[...,None];k0=kul/float(kul@np.array([.3,.6,.1],np.float32));wl_=(.60-.28*np.clip(lip,0,1))[...,None]*(P[...,1:2]>0);c=lm[...,None]*(kr*(1-wl_)+k0*wl_)
    warna[n]=np.clip(c,0,1)
    Image.fromarray((srgb(lebarkan(warna[n],m))*255).round().astype(np.uint8)).save('gambar/muka_'+('a' if 'terang' in n else 'b')+'.png')
print('warna',time.time()-t0)
np.savez('lapis.npz',ix=ix,bb=bb,P=P,lip=lip)
Image.fromarray((np.clip(lip,0,1)*255).astype(np.uint8)).save('gambar/bibir.png')
