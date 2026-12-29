# Melukis bungkus foil kartu (assets/kartu/bungkus.webp): python3 tools/bungkus_kartu.py assets/kartu/dipo-wira.webp assets/kartu/bungkus.webp
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import gaussian_filter as gf
import sys, os, tempfile
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/'; W,H=600,840; k=2; w,h=W*k,H*k
rng=np.random.default_rng(27)
y,x=np.mgrid[0:h,0:w].astype(np.float32); u=x/w; v=y/h
def c(s): return np.array([int(s[i:i+2],16) for i in (0,2,4)],np.float32)
t=np.clip(v+0.22*(u-.5),0,1)[...,None]
a=np.where(t<.5, c('0f4f7d')+(c('0a2440')-c('0f4f7d'))*t*2, c('0a2440')+(c('050d18')-c('0a2440'))*(t*2-1))
d=(u*1.0-(v-.5)*.55)
for lo,hi,col,al in [(.12,.20,'2fd6ff',.55),(.215,.235,'2fd6ff',.35),(.80,.90,'ff6a2b',.75),(.92,.945,'ff6a2b',.45)]:
    m=((d>lo)&(d<hi)).astype(np.float32); m=gf(m,1.2)[...,None]*al; a=a*(1-m)+c(col)*m
r=np.hypot((u-.5)*w,(v-.47)*h)/w; a+= (np.exp(-(r/.33)**2)*95)[...,None]*c('7fd6ff')/255
im=Image.fromarray(np.clip(a,0,255).astype(np.uint8)).convert('RGBA')
dr=ImageDraw.Draw(im); 
for q in (.30,.305): dr.ellipse([w*(.5-q),h*.47-w*q,w*(.5+q),h*.47+w*q],outline=(255,255,255,70),width=3)
f=Image.open(sys.argv[1]).convert('RGBA'); L=int(w*.98); f=f.resize((L,int(L*f.height/f.width)),Image.LANCZOS)
fa=np.array(f).astype(np.float32); yy=np.linspace(0,1,f.height)[:,None]; fa[...,3]*=np.clip((.93-yy)/.16,0,1); f=Image.fromarray(fa.astype(np.uint8))
sh=Image.new('RGBA',f.size,(0,8,18,255)); sh.putalpha(f.getchannel('A').filter(ImageFilter.GaussianBlur(26)).point(lambda q:int(q*.6)))
im.alpha_composite(sh,(int(w*.01)+14,int(h*.20)+20)); im.alpha_composite(f,(int(w*.01),int(h*.20)))
g=np.zeros((h,w,4),np.uint8); g[...,:3]=(4,12,24); g[...,3]=np.clip((v-.66)/.16,0,1)*235; im.alpha_composite(Image.fromarray(g))
lg=Image.open(R+'assets/menu/logo.png').convert('RGBA'); lw=int(w*.74); lg=lg.resize((lw,int(lw*lg.height/lg.width)),Image.LANCZOS); im.alpha_composite(lg,((w-lw)//2,int(h*.095)))
from fontTools.ttLib import TTFont
def font(n,s):
    p=tempfile.gettempdir()+'/'+n+'.ttf'; q=TTFont(R+'assets/font/'+n+'.woff2'); q.flavor=None; q.save(p); return ImageFont.truetype(p,s)
dr=ImageDraw.Draw(im); F=font('barlow-semi-condensed-latin-700-normal',150); G=font('barlow-latin-600-normal',50)
dr.text((w/2,h*.795),'Kartu Pahlawan',font=F,fill=(255,255,255),anchor='mm'); dr.text((w/2,h*.862),'1 pemain di dalam',font=G,fill=(150,214,240),anchor='mm')
# --- kerut foil
crimp=int(h*.052)
hgt=gf(rng.normal(size=(h//8,w//8)),(5,3)); hgt=np.array(Image.fromarray((hgt/hgt.std()).astype(np.float32)).resize((w,h),Image.BICUBIC))*7
edge=np.minimum(y-crimp,h-crimp-y)
for i in range(26):   # lipatan tajam merambat dari ujung yang dipres
    atas=i%2==0; x0=rng.uniform(0,w); ang=rng.uniform(-.35,.35); pj=rng.uniform(.06,.22)*h; dd=(y-crimp) if atas else (h-crimp-y)
    j=np.abs(x-x0-ang*dd); hgt+=np.exp(-(j/rng.uniform(5,11)))*np.clip(1-dd/pj,0,1)*np.where(dd>0,1,0)*rng.uniform(5,12)*rng.choice([-1,1])
bul=np.clip(edge/(h*.05),0,1)**.5*np.clip(np.minimum(x,w-x)/(w*.05),0,1)**.5*42
hgt=hgt*np.clip(edge/20,0,1)+bul
rid=np.sin(x*2*np.pi/15)*4.2; pres=edge<0; hgt=np.where(pres,rid,hgt); hgt=gf(hgt,1.4)
gy,gx=np.gradient(hgt); n=np.dstack([-gx*1.05,-gy*1.05,np.ones_like(gx)]); n/=np.linalg.norm(n,axis=2,keepdims=True)
l=np.array([-.45,-.55,.72]); l/=np.linalg.norm(l); hv=l+np.array([0,0,1]); hv/=np.linalg.norm(hv)
dif=np.clip((n@l)/l[2],0,1.8); sp=np.clip(n@hv,0,1)**38
A=np.array(im)[...,:3].astype(np.float32); A=A*(.42+.58*dif[...,None])+ (sp*118)[...,None]*np.array([.86,.95,1.0])*np.where(pres,.8,1)[...,None]
A=np.where(pres[...,None],A*.86+14,A)
# tepi bergerigi
gig=np.abs((x/ (w/40))%1-.5)*2*9
al=((y>gig)&(y<h-gig)&(x>2)&(x<w-3)).astype(np.float32)*255
o=np.dstack([np.clip(A,0,255),al]).astype(np.uint8)
Image.fromarray(o).resize((W,H),Image.LANCZOS).save(sys.argv[2],quality=90)
