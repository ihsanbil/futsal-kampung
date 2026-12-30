# susun_uv.py: pulau muka ditegakkan dan memenuhi gambar; tengah muka dirapatkan pikselnya -> uvjadi.npz
import numpy as np
z=np.load('urai.npz');X,T,uv,dal=z['X'],z['T'],z['uv'].astype(float).copy(),z['dalam']
import collections
ind={}
def ak(a):
    while ind.setdefault(a,a)!=a: ind[a]=ind[ind[a]];a=ind[a]
    return a
key=lambda f,k:(int(T[f,k]),round(uv[f,k,0],5),round(uv[f,k,1],5))
for f in range(len(T)): r=ak(key(f,0));ind[ak(key(f,1))]=r;ind[ak(key(f,2))]=r
ku=[ak(key(f,0)) for f in range(len(T))];c=collections.Counter(ku);print('pulau',[(n,X[k[0]].round(3)) for k,n in c.most_common(6)]);besar=c.most_common(1)[0][0]
dal=np.array([k!=besar for k in ku])
out=np.zeros_like(uv);m=~dal
u=uv[m];p=np.stack([u[...,1],u[...,0]],-1);                       # tegak: naik = x lama
p0=p.min((0,1));p1=p.max((0,1));q=(p-p0)/(p1-p0)
Xm=X[T[m]];
if np.corrcoef(q[...,0].ravel(),Xm[...,0].ravel())[0,1]<0: q[...,0]=1-q[...,0]
if np.corrcoef(q[...,1].ravel(),Xm[...,1].ravel())[0,1]<0: q[...,1]=1-q[...,1]
def rapat(t,tengah,lebar,kuat):
    s=np.linspace(0,1,2001);r=1+kuat*np.exp(-((s-tengah)/lebar)**2);c=np.cumsum(r);c=(c-c[0])/(c[-1]-c[0]);return np.interp(t,s,c)
def di(q3): return q[(np.abs(Xm-np.array(q3)).sum(-1)).ravel().argmin()//3,(np.abs(Xm-np.array(q3)).sum(-1)).ravel().argmin()%3]
hd=di([0,1.63,.125]);print('hidung di',hd)
q[...,0]=rapat(q[...,0],hd[0],.24,1.3);q[...,1]=rapat(q[...,1],hd[1]+.02,.26,1.3)
A=.004;TG=.86
out[m]=np.stack([A+q[...,0]*(1-2*A),1-TG+q[...,1]*(TG-A)],-1)
# bagian dalam mulut: kecil di pita bawah
idx=np.where(dal)[0]
gr=collections.defaultdict(list)
for f in idx: gr[ak(key(f,0))].append(f)
x=.01
for g in sorted(gr.values(),key=len,reverse=True):
    w=uv[g];a,b=w.min((0,1)),w.max((0,1));s=min(.12/max(b-a),1.2) if len(g)>50 else 0
    out[g]=(w-a)*s+[x,.006];x+=(b-a)[0]*s+.008
print('pulau mulut',len(gr),'x',x,'muka v',out[m][...,1].min(),out[m][...,1].max())
np.savez('uvjadi.npz',uv=out.astype(np.float32),dalam=dal)
