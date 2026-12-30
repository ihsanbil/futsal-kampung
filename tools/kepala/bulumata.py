import numpy as np;from PIL import Image,ImageDraw
z=np.load('kepala_dekat.npz');X,u,f=z['buluX'],z['buluU'],z['buluT'];E=z['mataX'];U=1024;G=3
ind=list(range(len(X)))
def ak(a):
    while ind[a]!=a: ind[a]=ind[ind[a]];a=ind[a]
    return a
for t in f: ind[ak(t[1])]=ak(t[0]);ind[ak(t[2])]=ak(t[0])
gr={}
for i in np.unique(f): gr.setdefault(ak(i),[]).append(i)
im=Image.new('L',(U*G,U*G));d=ImageDraw.Draw(im);R=np.random.default_rng(2)
c={s:E[(E[:,0]>0)==s].mean(0) for s in (True,False)}
for g in gr.values():
    g=np.array(g);a,b=u[g].min(0),u[g].max(0);atas=g[u[g,1]<(a[1]+b[1])/2];bwh=g[u[g,1]>=(a[1]+b[1])/2];p=c[X[g,0].mean()>0]
    j=lambda k:np.linalg.norm(X[k]-p,axis=1).mean() if len(k) else 9
    akar,ujung=(b[1],a[1]) if j(bwh)<j(atas) else (a[1],b[1]);w=b[0]-a[0];n=max(2,int(round(w/.013)))
    for q in range(n):
        x0=a[0]+w*(q+.5+R.normal()*.18)/n;l=.72+.26*R.random();cv=R.normal()*.22*w;x1=np.clip(x0+cv,a[0]+.001,b[0]-.001);tb=.0030*(.8+.4*R.random());N_=14
        L_,Rr=[],[]
        for k in range(N_+1):
            t=k/N_;xx=x0+(x1-x0)*t*t;yy=akar+(ujung-akar)*t*l;r=tb*(1-t)**.8*.5+.0003;L_.append(((xx-r)*U*G,yy*U*G));Rr.append(((xx+r)*U*G,yy*U*G))
        d.polygon(L_+Rr[::-1],fill=255)
a=np.asarray(im.resize((U,U),Image.LANCZOS));Image.fromarray(np.dstack([np.full_like(a,255)]*3+[a]),'RGBA').save('gambar/bulu_mata.png');print(len(gr))
