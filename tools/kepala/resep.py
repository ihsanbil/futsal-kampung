# Resep muka: dasar = pria Asia 26 th dengan ciri umum Indonesia. Nilai penggeser Humanoit (-100..100, boleh lewat sedikit).
from dasar import *
ev={**muat('muka1'),**muat('muka2'),**muat('ekspresi')};as1=muat('asia');as2=muat('asia2')
ME=np.array([1.06406,0,0,0,0,1.06406,-0.00046,0,0,0.00046,1.06406,0,0,-0.02015,0.00422,1]).reshape(4,4)
MA=np.array([1.03802,0,0,0,0,1.03766,0.02736,0,0,-0.02736,1.03766,0,0,0.18166,-0.00288,1]).reshape(4,4)
def dunia(X,M): X=X.astype(np.float64).copy();X[N:]=X[N:]@M[:3,:3]+M[3,:3];return X
ev={k:dunia(v,ME) for k,v in ev.items()};as1={k:dunia(v,MA) for k,v in as1.items()};as2={k:dunia(v,MA) for k,v in as2.items()}
E0=ev['dasar'];A0=as1['asli'];B0=as2['dasar']
leher=A0[:N,1]>A0[:N,1].max()-.20
def procrustes(X,Y,i): 
    a,b=X[i].mean(0),Y[i].mean(0);U,s,V=np.linalg.svd((X[i]-a).T@(Y[i]-b));R=U@V;return lambda Z:(Z-a)@R+b
bawa=procrustes(E0,A0,np.where(leher)[0]);E1=bawa(E0)
EROPA=E1-A0
R=lambda D_:bawa(D_+E0)-E1       # geseran evan diputar ke arah kepala Asia
g=lambda n,v:R(ev[n+('+' if v>0 else '-')]-E0)*abs(v)/80.
def geser_asia(n):               # umur/jenis: badannya ikut berubah tinggi, disamakan dulu lewat tengkorak
    X=as2[n].copy();i=np.where(leher)[0];a,b=X[i].mean(0),B0[i].mean(0);p,q=X[i]-a,B0[i]-b;U,s,V=np.linalg.svd(p.T@q);r=s.sum()/(p*p).sum();X[:N]=((X[:N]-a)@(U@V))*r+b;return X-B0
def orang(eropa=0.,**k):
    X=B0+EROPA*eropa
    for n,v in k.items(): X=X+(geser_asia(n)*v if n in as2 else g(n,v))
    return X
ORANG={
 'dasar':{},
 'wajah1':dict(faceWidth=-85,jawWidth=-85,chinLength=70,cheekVolume=-95,cheekbone=25,noseLength=50,bridge=80,noseWidth=-60,noseDepth=35,browDepth=30,eyeDepth=-30,upperLip=-25,lowerLip=-15),
 'wajah2':dict(faceWidth=85,jawWidth=85,cheekVolume=120,chinLength=-55,chinWidth=40,noseLength=-45,noseWidth=45,bridge=-25,eyeSize=-10,gemuk=.8,browHeight=20),
 'wajah3':dict(jawWidth=125,jawHeight=-75,chinWidth=100,chinLength=45,browDepth=95,browHeight=-70,eyeOpen=-45,cheekbone=60,mouthWidth=40,noseDepth=25,bridge=35,eropa=.35,upperLip=-20),
 'wajah4':dict(noseWidth=85,upperLip=85,lowerLip=85,mouthDepth=55,mouthWidth=35,cheekbone=60,eyeSpace=35,browDepth=55,chinDepth=-30,noseLength=-30,bridge=-20,forehead=20),
 'wajah5':dict(eyeTilt=85,eyeOpen=-45,cheekbone=85,cheekHeight=60,noseLength=-20,faceWidth=30,chinWidth=-75,jawWidth=-45,upperLip=-35,browHeight=40,browDepth=-55,bridge=-25,noseWidth=-10),
 'wajah6':dict(eropa=.75,bridge=110,noseDepth=85,noseLength=50,noseWidth=-45,browDepth=60,eyeDepth=-55,browArch=45,chinDepth=45,upperLip=-40,lowerLip=-20,faceWidth=-25),
 'wajah7':dict(faceWidth=-35,forehead=70,chinLength=-75,chinDepth=-75,noseDepth=60,tipAngle=-70,noseLength=20,earSize=95,earAngle=90,eyeSize=45,jawWidth=-45,mouthWidth=45,cheekVolume=-30),
 'perempuan':dict(perempuan=1.,noseWidth=-35,bridge=15,eyeSize=45,eyeOpen=30,upperLip=20,lowerLip=20,jawWidth=-50,browHeight=35,browArch=35,browDepth=-45,cheekVolume=20,chinWidth=-35),
 'tua':dict(usia75=1.,cheekVolume=-30,upperLip=-35,lowerLip=-45,earSize=45),
}
