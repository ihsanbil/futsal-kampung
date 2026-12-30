import numpy as np
def raster(uv,U,V=None):          # uv per sudut (F,3,2) -> nomor segi dan bobot per piksel (baris 0 di atas)
    V=V or U;ix=np.full((V,U),-1,np.int32);bb=np.zeros((V,U,2),np.float32)
    P=np.c_[uv[...,0].ravel()*U,(1-uv[...,1].ravel())*V].reshape(-1,3,2)
    a,b,c=P[:,0],P[:,1],P[:,2];den=(b[:,0]-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(b[:,1]-a[:,1])
    lo=np.floor(P.min(1)-.5).astype(int);hi=np.ceil(P.max(1)+.5).astype(int)
    for i in np.where(abs(den)>1e-9)[0]:
        x0,y0=max(lo[i,0],0),max(lo[i,1],0);x1,y1=min(hi[i,0],U-1),min(hi[i,1],V-1)
        if x1<x0 or y1<y0: continue
        xs=np.arange(x0,x1+1)+.5-a[i,0];ys=(np.arange(y0,y1+1)+.5-a[i,1])[:,None]
        v=(xs*(c[i,1]-a[i,1])-(c[i,0]-a[i,0])*ys)/den[i];w=((b[i,0]-a[i,0])*ys-xs*(b[i,1]-a[i,1]))/den[i]
        m=(v>=-1e-5)&(w>=-1e-5)&(v+w<=1.00001)
        if m.any(): ix[y0:y1+1,x0:x1+1][m]=i;s=bb[y0:y1+1,x0:x1+1];s[m]=np.stack([v,w],-1)[m]
    return ix,bb
def isi(A,ix,bb,T):               # nilai per titik -> per piksel
    m=ix>=0;t=T[ix[m]];w=bb[m];o=np.zeros(ix.shape+A.shape[1:],np.float32);o[m]=A[t[:,0]]*(1-w[:,:1]-w[:,1:])+A[t[:,1]]*w[:,:1]+A[t[:,2]]*w[:,1:];return o
def isi_sudut(A,ix,bb):           # nilai per sudut (F,3,k)
    m=ix>=0;t=A[ix[m]];w=bb[m];o=np.zeros(ix.shape+(A.shape[2],),np.float32);o[m]=t[:,0]*(1-w[:,:1]-w[:,1:])+t[:,1]*w[:,:1]+t[:,2]*w[:,1:];return o
def contoh(g,uv):                 # ambil gambar g (H,W,k) di uv (…,2), dua arah lurus
    H,W=g.shape[:2];x=np.clip(uv[...,0]*W-.5,0,W-1.001);y=np.clip((1-uv[...,1])*H-.5,0,H-1.001);i,j=x.astype(int),y.astype(int);f,q=(x-i)[...,None],(y-j)[...,None]
    return (g[j,i]*(1-f)+g[j,i+1]*f)*(1-q)+(g[j+1,i]*(1-f)+g[j+1,i+1]*f)*q
def lebarkan(g,m,n=12):           # isi pinggir pulau supaya mipmap tidak bocor
    g=g.astype(np.float32).copy();m=m.copy()
    for _ in range(n):
        s=np.zeros_like(g);c=np.zeros(m.shape,np.float32)
        for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
            r=np.roll(m,(dy,dx),(0,1));s+=np.roll(g*m[...,None],(dy,dx),(0,1));c+=r
        b=(~m)&(c>0);g[b]=s[b]/c[b][:,None];m|=b
    g[~m]=g[m].mean(0);return g
