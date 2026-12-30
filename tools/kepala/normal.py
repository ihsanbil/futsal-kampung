# normal.py: pori, garis bibir, dan selisih jaring penuh-ringan -> gambar/muka_n.png ; mata.png, bulu_mata.png
import sys, numpy as np; sys.path.insert(0,'.')
from rasterku import *; from PIL import Image, ImageDraw
L=np.load('lapis.npz');ix,bb,P,lip=L['ix'],L['bb'],L['P'],L['lip'];U=ix.shape[0];m=ix>=0;z=np.load('urai.npz');X,T,nr=z['X'],z['T'],z['nr'];k=np.load('kepala_dekat.npz')
nh=isi(nr.astype(np.float32),ix,bb,T);nh/=np.linalg.norm(nh,axis=-1,keepdims=True)+1e-9
li,lb=raster(k['dekatU'][k['dekatT']].astype(float),U);nl=isi(k['dekatN'].astype(np.float32),li,lb,k['dekatT']);tl=isi(k['dekatTG'].astype(np.float32),li,lb,k['dekatT'])
ok=m&(li>=0);nl/=np.linalg.norm(nl,axis=-1,keepdims=True)+1e-9;t=tl[...,:3]-nl*(tl[...,:3]*nl).sum(-1,keepdims=True);t/=np.linalg.norm(t,axis=-1,keepdims=True)+1e-9;b=np.cross(nl,t)*np.sign(tl[...,3:]+1e-9)
nt=np.stack([(nh*t).sum(-1),(nh*b).sum(-1),(nh*nl).sum(-1)],-1);nt[~ok]=[0,0,1];nt[...,:2]=np.clip(nt[...,:2],-.5,.5)
# piksel per meter supaya pori seukuran sungguhan (0.35 mm)
dx=np.linalg.norm(np.roll(P,-1,1)-P,axis=-1);dx[(dx>.002)|~m]=np.nan;skala=np.nanmedian(dx[(P[...,2]>.09)&m]);print('mm per piksel di muka',skala*1000)
R=np.random.default_rng(5)
def halus(a,s):
    f=np.fft.rfft2(a);fy=np.fft.fftfreq(U)[:,None];fx=np.fft.rfftfreq(U)[None];f*=np.exp(-2*(np.pi*s)**2*(fx**2+fy**2));return np.fft.irfft2(f,s=(U,U))
nb=lambda s:(lambda a:a/a.std())(halus(R.normal(size=(U,U)),s))
r=.00030/skala;pori=-np.clip(nb(max(r*.55,.7))-.55,0,2.2);halus1=nb(max(r*1.6,1.5));lebar=nb(r*6)
x,y,s=abs(P[...,0]),P[...,1],P[...,2];h=lambda v:np.clip(v,0,1)**2*(3-2*np.clip(v,0,1))
hid=h((s-.10)/.02)*h((y-1.60)/.01)*(1-h((y-1.67)/.02));pip=h((s-.055)/.03)*h((y-1.585)/.02)*(1-h((y-1.665)/.015));kuat=.45+.75*hid+.45*pip;lp=np.clip(lip,0,1)
garis=nb(1.0);g=np.fft.rfft2(R.normal(size=(U,U)));fy=np.fft.fftfreq(U)[:,None];fx=np.fft.rfftfreq(U)[None];gb=np.fft.irfft2(g*np.exp(-2*np.pi**2*((fx*1.3)**2+(fy*14)**2)),s=(U,U));gb/=gb.std()
H=(pori*.36*kuat+halus1*.10+lebar*.10)*(1-lp)+gb*.30*lp;H*=np.clip(P[...,1]*0+1,0,1)
gx=(np.roll(H,-1,1)-np.roll(H,1,1))*.5;gy=(np.roll(H,1,0)-np.roll(H,-1,0))*.5;K=.42
n=nt+np.stack([-gx*K,-gy*K,0*gx],-1);n/=np.linalg.norm(n,axis=-1,keepdims=True);n[~m]=[0,0,1]
Image.fromarray(((lebarkan(n,m)*.5+.5)*255).round().astype(np.uint8)).save('gambar/muka_n.png');print('normal beda rata',np.abs(nt[ok][:,:2]).mean())
# mata: kiri dan kanan bersebelahan, iris cokelat tua
o=np.zeros((512,1024,3),np.float32)
for i,f in enumerate((8,7)):
    a=np.asarray(Image.open(f'../gbr/{f}_.png').convert('RGB').resize((512,512),Image.LANCZOS)).astype(np.float32)/255;yy,xx=np.mgrid[:512,:512]/512.
    gl=a.max(-1);iris=(a.max(-1)-a.min(-1)>.10)&(a[...,0]>a[...,2]);c=np.array([.5137,.452]) if False else None
    d=(a.sum(-1)<.21);cy,cx=np.argwhere(d).mean(0)/512;ds=np.hypot(xx-cx,yy-cy);w=(1-h((ds-.238)/.012))[...,None];print('pupil',cx,cy)
    lum=(a@np.array([.5,.4,.1],np.float32))[...,None];ir=np.clip(lum*1.0,0,1)*np.array([1.0,.60,.36])*1.05;ir=ir*(1-.62*h((ds-.185)/.045))[...,None]
    sk=a*np.array([.98,.97,.94]);sk=sk+(sk.mean(-1,keepdims=True)-sk)*.45;sk=np.clip(sk*1.02,0,1)
    o[:,i*512:(i+1)*512]=sk*(1-w)+ir*w
Image.fromarray((np.clip(o,0,1)*255).astype(np.uint8)).save('gambar/mata.png')
