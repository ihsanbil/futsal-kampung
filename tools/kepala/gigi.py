# gigi.py: warna gigi, gusi, dan lidah per titik jaring penuh (dipanggil ringan.py), dan gelapnya dalam mulut (dipanggil tulis.py)
import numpy as np;from scipy.spatial import cKDTree
def warna(P,NN,D):
    import kepala_letak as KL
    Tp=np.fromfile(D+'m_Teeth.pos.bin',np.float32).reshape(-1,3).astype(float);Tc=np.fromfile(D+'m_Teeth.color.bin',np.float32).reshape(-1,3)
    q=KL.letak(Tp@KL.MA[:3,:3]+KL.MA[3,:3]).reshape(-1,3,3);qn=np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]);qn/=np.maximum(np.linalg.norm(qn,axis=1),1e-12)[:,None];pus=q.mean(1);qc=Tc.reshape(-1,3,3).mean(1);k=cKDTree(pus)
    if np.einsum('ij,ij->i',qn[k.query(P)[1]],NN).mean()<0: qn=-qn
    d,ii=k.query(P,k=40,workers=4);w=np.exp(-(d/.0006)**2)*np.clip(np.einsum('ikj,ij->ik',qn[ii],NN),0.02,1)**4+1e-9;c=(qc[ii]*w[...,None]).sum(1)/w.sum(1)[:,None]
    # lidah dan langit-langit: lebih dari setebal gigi di sebelah dalam lengkungnya, pasti bukan gigi
    from scipy.spatial import ConvexHull;h=ConvexHull(P[:,[0,2]]);e=h.equations;e=e[e[:,1]>-.6];j=(-(P[:,[0,2]]@e[:,:2].T+e[:,2])).min(1);t=np.clip((j-(.0062+.0043*np.clip(np.abs(P[:,0])/.020,0,1)))/.002,0,1)[:,None]
    a=np.array([.42,.115,.11])*np.clip(c.mean(1)/.30,.6,1.15)[:,None];putih=np.clip(1.9-c[:,0]/np.maximum(c[:,1],1e-3),0,1)[:,None];return c*(1-t*putih)+a*t*putih
def dalam(P,X,XN):                # makin ke belakang lengkung gigi makin gelap; sisi luar gigi depan tetap terang
    b=np.abs(P[:,0]);ti=np.linspace(0,b.max(),14);zl=np.array([P[(b>=ti[max(i-1,0)])&(b<=ti[min(i+1,13)]),2].max() for i in range(14)])
    j=np.interp(np.abs(X[:,0]),ti,zl)-X[:,2];return np.clip(1/(1+(np.clip(j-.004,0,1)/.010)**2)*(.58+.45*np.clip(XN[:,2],0,1)),.03,1)
