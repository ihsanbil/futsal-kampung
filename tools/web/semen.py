# Ubin semen untuk latar web dan topeng cat garis yang aus, dari tekstur game: python3 tools/web/semen.py
from PIL import Image; import numpy as np
A='assets/semen/'; K='web/aset/'; N=1200
h=Image.open(A+'halus_a.jpg').convert('RGB')
def ub(i,n): a=np.asarray(i.resize((N//n,N//n),Image.LANCZOS)).astype(np.float32)/255; return np.tile(a,(n,n,1))
h1=ub(h,2); h2=ub(h.transpose(Image.ROTATE_90),1)
r=np.asarray(Image.open(A+'retak.png').convert('RGBA').resize((N,N),Image.LANCZOS)).astype(np.float32)/255
lin=lambda x:np.power(x,2.2)
s=1+0.42*(lin(h1)*lin(h2)*4.67*1.0-1)
c=lin(np.array([.955,.905,.815]))*s*(0.95+0.10*r[...,2:3])
kl=r[...,1:2]*.30; c=c*(1-kl)+c*np.array([.84,.82,.79])*kl
rk=np.clip(np.power(r[...,0:1],.6)*1.1,0,1); c=c*(1-rk*.34)+np.array([.09,.08,.07])*rk*.34
c=np.clip(np.power(np.clip(c,0,1),1/2.2),0,1)
im=Image.fromarray((c*255).astype(np.uint8)); im.save(K+'semen.jpg',quality=74,optimize=True,progressive=True); print(c.mean((0,1)),c.std((0,1)))
# topeng cat: putih = cat masih ada
g=lin(h1)[...,1:2]
w=r[...,3:4]*.62+(1-g/.3)*.16+.06
a=np.clip((w-.24)/.22,0,1)*(1-kl*2.2)*(1-rk*.7)
print('cat',a.mean()); a=np.clip(.25+a*.8,0,1)
o=np.zeros((N,N,4),np.uint8); o[...,3]=(np.clip(a[...,0],0,1)*255).astype(np.uint8)
Image.fromarray(o).resize((800,800),Image.LANCZOS).save(K+'cat.webp',quality=60,alpha_quality=60,method=6)
