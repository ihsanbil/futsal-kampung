# Langit senja dari langit_sore.jpg: python3 tools/langit_senja.py masuk.jpg keluar.jpg 0.30 7 (letak dan tinggi matahari). Belum dipakai, lihat PLAN.md.
import numpy as np, sys
from PIL import Image, ImageFilter
a=np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(float)/255
H,W,_=a.shape
mx=a.max(2); mn=a.min(2); sat=(mx-mn)/np.maximum(mx,1e-3)
ss=lambda lo,hi,x: (lambda t:t*t*(3-2*t))(np.clip((x-lo)/(hi-lo),0,1))
v=(np.arange(H)+.5)/H; el=np.radians(90-180*v)[:,None]*np.ones((1,W))          # tinggi di atas kaki langit
u=(np.arange(W)+.5)/W; az=np.radians(360*u-180)[None,:]*np.ones((H,1))
awan=(1-ss(.16,.55,sat))*ss(np.radians(1.5),np.radians(9),el)
su=float(sys.argv[3]); sel=np.radians(float(sys.argv[4])); saz=np.radians(360*su-180)
cosd=np.sin(el)*np.sin(sel)+np.cos(el)*np.cos(sel)*np.cos(az-saz)
dek=np.degrees(np.arccos(np.clip(cosd,-1,1)))
def lerp(st,x):
    out=np.zeros(x.shape+(3,))
    xs=[s[0] for s in st]
    for c in range(3): out[...,c]=np.interp(x,xs,[s[1][c]/255 for s in st])
    return out
e=np.degrees(el)
hangat=np.exp(-(dek/55)**2)[...,None]
timur=lerp([(0,(214,150,150)),(6,(196,136,160)),(18,(128,112,170)),(40,(74,86,150)),(90,(44,58,116))],e)
barat=lerp([(0,(255,170,86)),(6,(255,156,92)),(16,(240,136,120)),(34,(150,110,160)),(90,(52,62,120))],e)
s=timur*(1-hangat)+barat*hangat
s+= (np.exp(-(dek/16)**2)*.38)[...,None]*np.array([1,.72,.40])
kena=np.exp(-(dek/70)**2)[...,None]
teb=(mx*awan)[...,None]
terang=np.array([1,.70,.52])*kena+np.array([.86,.58,.66])*(1-kena)
gelap=np.array([.62,.40,.50])*kena+np.array([.46,.42,.60])*(1-kena)
det=ss(.55,1.0,mx)[...,None]
s=s*(1-awan[...,None]*.88)+(gelap*(1-det)+terang*det)*awan[...,None]*.88
s+= (np.exp(-(dek/1.6)**4)*1.0)[...,None]*np.array([1,.93,.75])
t=lerp([(-90,(40,34,40)),(-30,(48,40,44)),(-8,(96,70,64)),(0,(190,124,92))],e)
b=ss(-.4,.4,e)[...,None]
s=t*(1-b)+s*b
s+= (np.random.default_rng(3).random((H,W,1))-.5)/255
Image.fromarray((np.clip(s,0,1)*255+.5).astype('uint8')).save(sys.argv[2],quality=93)
