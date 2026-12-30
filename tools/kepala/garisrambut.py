import numpy as np
AZ=np.radians([0,14,26,36,44,51,57,62,68,76,82,88,98,107,115,125,145,180]);Y=np.array([1.7315,1.7325,1.7350,1.7340,1.7230,1.7030,1.6780,1.6560,1.6440,1.6440,1.6620,1.6780,1.6780,1.6640,1.6400,1.6130,1.6010,1.5975])
def _hitung(q):
    aa=np.linspace(0,np.pi,260);yy=np.interp(aa,AZ,Y);G=np.c_[aa*.082,yy];A,B=G[:-1],G[1:];d=np.full(len(q),9.)
    for i in range(len(A)):
        v=B[i]-A[i];t=np.clip(((q-A[i])@v)/(v@v),0,1);d=np.minimum(d,np.linalg.norm(q-A[i]-t[:,None]*v,axis=1))
    return np.where(q[:,1]>np.interp(q[:,0]/.082,aa,yy),d,-d)
_a=np.linspace(0,np.pi*.082,200);_y=np.linspace(1.5,1.8,300);_t=None
def garis(p):      # jarak bertanda ke garis rambut (meter), positif di dalam rambut; juga arah keliling 0 dahi .. pi tengkuk
    global _t
    from scipy.ndimage import map_coordinates
    if _t is None: g=np.meshgrid(_a,_y,indexing='ij');_t=_hitung(np.stack(g,-1).reshape(-1,2)).reshape(200,300)
    a=np.arctan2(np.abs(p[...,0]),p[...,2]-.010);s=map_coordinates(_t,[(a*.082/_a[-1]*199).ravel(),((p[...,1]-1.5)/.3*299).ravel()],order=1,mode='nearest').reshape(p.shape[:-1]);return s,a
