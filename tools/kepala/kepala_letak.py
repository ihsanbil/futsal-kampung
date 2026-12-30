from resep import *
S=.22/.2385;atas=B0[:N,1].max();dz=.1122-S*B0[N:N+1540,2].max()
letak=lambda X:np.c_[X[:,0]*S,1.76+(X[:,1]-atas)*S,X[:,2]*S+dz]
f=np.fromfile(D+'t_features.bin',np.float32).reshape(-1,4)[:,0];bb_=np.fromfile(D+'t_lipBand.bin',np.float32).reshape(-1,3)
P=letak(B0[:N]);bi=(f>.5)&(P[:,2]>P[f>.5,2].max()-.02);t=P[(abs(P[:,0])<.004)&(P[:,2]>.05)]
# batas bibir dari penanda Humanoit; hidung: titik terdalam di bawah ujung hidung
at,bw=P[bi&(abs(P[:,0])<.01)][:,1].max(),P[bi&(abs(P[:,0])<.01)][:,1].min();sx=P[bi,0].max()
uj=t[t[:,2].argmax()];q=t[(t[:,1]<uj[1])&(t[:,1]>at)];hd=q[q[:,2].argmin()][1]
np.savez('tanda.npz',bibir_atas=at,bibir_bawah=bw,sudut_x=sx,hidung=hd,dagu=1.54)
if __name__=='__main__': print('bibir',bw,at,'sudut',sx,'ujung hidung',uj,'bawah hidung',hd)
