# rambut_kartu.py: 8 gaya rambut dari kartu helai yang tumbuh di kulit kepala baru -> rambut.glb + gambar/helai.png
import numpy as np,json,struct,sys;sys.path.insert(0,'.')
from PIL import Image,ImageDraw,ImageFilter;from scipy.spatial import cKDTree;from scipy import ndimage as nd;from scipy.interpolate import RegularGridInterpolator
h=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((np.asarray(x,float)-a)/(b-a),0,1));satu=lambda v:v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
C0=np.array([0,1.655,.010])
z=np.load('urai.npz');X=z['X'];T=z['T'];L=np.load('lapis.npz');P=L['P'];m=L['ix']>=0;cep=None
# ---- kulit kepala sebagai jari-jari per arah (tanpa telinga)
NA,NE=360,180;az=(np.arange(NA)+.5)/NA*2*np.pi-np.pi;el=(np.arange(NE)+.5)/NE*np.pi-np.pi/2;A,E=np.meshgrid(az,el);U=np.stack([np.sin(A)*np.cos(E),np.sin(E),np.cos(A)*np.cos(E)],-1)
q=X-C0;ok=(X[:,1]>1.50)&~((abs(X[:,0])>.0735)&(X[:,1]<1.70)&(X[:,1]>1.585)&(X[:,2]<.045)&(X[:,2]>-.04));d=satu(q[ok]);r=np.linalg.norm(q[ok],axis=1)
j,i=cKDTree(d).query(U.reshape(-1,3),k=6);w=1/(j+.004)**2;R=((r[i]*w).sum(1)/w.sum(1)).reshape(NE,NA);R=nd.gaussian_filter(R,(1.6,1.6),mode=('nearest','wrap'))
from garisrambut import garis
sd=garis(C0+U*R[...,None])[0]
def grid(F):
    F=np.c_[F[:,-1:],F,F[:,:1]];a=np.r_[az[0]-2*np.pi/NA,az,az[-1]+2*np.pi/NA];I=RegularGridInterpolator((el,a),F,bounds_error=False,fill_value=None)
    return lambda u:I(np.c_[np.clip(np.arcsin(np.clip(u[...,1].ravel(),-1,1)),el[0],el[-1]),np.arctan2(u[...,0],u[...,2]).ravel()]).reshape(u.shape[:-1])
Rf,Sf=grid(R),grid(sd)
def bising(u,s,f):      # derau halus di bola
    rg=np.random.default_rng(s);o=0
    for _ in range(5): k=rg.normal(size=3)*f;o=o+np.sin(u@k+rg.random()*7)
    return o/2.2
# ---- gambar helai: 8 petak, akar di atas (v 0) ujung di bawah
W,H_=1024,1024
def gambar():
    G=2;rg=np.random.default_rng(11);val=np.zeros((H_*G,W*G),np.float32);al=Image.new('L',(W*G,H_*G));va=Image.new('L',(W*G,H_*G),90);da,dv=ImageDraw.Draw(al),ImageDraw.Draw(va);tw=W*G//8
    for t in range(8):
        n=[52,40,33,27,22,15,8,0][t]
        for k in range(n):
            x0=(t+.06+.88*(k+rg.random())/n)*tw;tipis=t>=5;pj=(.40+.60*rg.random()**.7)*H_*G*.985;am=rg.normal()*.05*tw;fs=rg.random()*6;cv=rg.normal()*(.05 if not tipis else .10)*tw;tb=(1.9+1.9*rg.random())*G*(.8 if tipis else 1.1);c=int(np.clip(118+rg.normal()*62,16,255))
            kr,kn=[],[]
            v0=rg.random()**1.5*.13
            for s in np.linspace(0,1,26):
                x=x0+cv*s*s+am*np.sin(fs+s*4.5);x=np.clip(x,(t+.03)*tw,(t+.97)*tw);l=tb*(1-s**2.2)*.5+.35*G;y_=(v0+(1-v0)*s)*pj;kr.append((x-l,y_));kn.append((x+l,y_))
            pg=kr+kn[::-1];da.polygon(pg,fill=int(215+40*rg.random()));dv.polygon(pg,fill=c)
    # petak 7: ikal untuk kribo
    for k in range(620):
        cx,cy=(7+.14+.72*rg.random())*tw,(rg.random()*.46 if k<430 else .52+.46*rg.random())*H_*G;rr=(6+10*rg.random())*G;c=int(np.clip(112+rg.normal()*44,30,240));a0=rg.random()*360;bb=[np.clip(cx-rr,7.03*tw,None),cy-rr*1.1,np.clip(cx+rr,None,7.97*tw),cy+rr*1.1]
        da.arc(bb,a0,a0+290,fill=int(200+55*rg.random()),width=int(2.4*G));dv.arc(bb,a0,a0+290,fill=c,width=int(2.4*G))
    a=np.asarray(al.resize((W,H_),Image.LANCZOS)).astype(np.float32)/255;v=va.resize((W,H_),Image.LANCZOS);v=np.asarray(v).astype(np.float32)/255
    yy=np.arange(H_)[:,None]/H_;a=a*h(0,.012,yy);v=v*(.55+.45*h(0,.35,yy));o=np.dstack([v,np.zeros_like(v),np.full_like(v,.5),a]);o[...,1]=0
    Image.fromarray((np.clip(o,0,1)*255+.5).astype(np.uint8),'RGBA').save('gambar/helai.png')
gambar()
# ---- jalan helai di atas kulit kepala
K=7;HEMAT=False      # HEMAT: versi jauh, kartunya seperempat tapi lebih lebar
JM=lambda n:int(n*.27) if HEMAT else n
LB=lambda l:l*(1.75 if HEMAT else 1)
def tumbuh(u0,comb,Lp,Hf,sk,berat=0.,jatuh=.30):
    n=len(u0);p=C0+u0*(Rf(u0)+.0005)[:,None];jl=[p];ds=Lp/(K-1);d0=None
    for k in range(1,K):
        t=k/(K-1);u=satu(p-C0);d=comb(u,t);d=d-u*(d*u).sum(1,keepdims=True)*(1-.0);d=satu(d);d=d if d0 is None else satu(d*.62+d0*.38)
        d=satu(d+np.array([0,-1,0])*berat*t);d0=d;p=p+d*ds[:,None];u=satu(p-C0);rr=np.linalg.norm(p-C0,axis=1);tg=Hf(u)*sk*np.sin(np.pi*.5*np.clip((t/.55),0,1))*(1-jatuh*h(.6,1.0,t));lt=Rf(u)+np.maximum(tg,.0012+.0026*np.clip((.004-Sf(u))/.006,0,1));p=C0+u*np.where((berat>0)&(rr>lt),rr*.25+lt*.75,lt)[:,None];jl.append(p)
    return np.stack(jl,1)
class Isi:
    def __init__(s): s.P,s.N,s.V,s.C,s.F,s.TG=[],[],[],[],[],[];s.n=0
    def pita(s,J,lb,petak,rg,buka,miring=.35,u_pusat=None,ikal=False):      # J (n,K,3) -> pita dua titik per ruas
        n,k,_=J.shape;t=np.linspace(0,1,k);ar=np.gradient(J,axis=1);ar=satu(ar);u=satu(J-(C0 if u_pusat is None else u_pusat));sm=satu(np.cross(ar,u));pt=(rg.normal(size=(n,1,1))*miring);sm=satu(sm*np.cos(pt)+u*np.sin(pt))
        wd=(lb[:,None]*np.interp(t,[0,.25,.75,1],[.75,1,.92,.45])[None])[...,None]*.5;Pk=np.stack([J-sm*wd,J+sm*wd],2);no=satu(np.stack([u-sm*.45,u+sm*.45],2)+ar[:,:,None]*.12)
        uu=np.stack([np.broadcast_to((petak[:,None]+.03)/8,(n,k)),np.broadcast_to((petak[:,None]+.97)/8,(n,k))],2);uu=np.where((rg.random(n)<.5)[:,None,None],uu,uu[...,::-1]);vv=np.broadcast_to(t[None,:,None],(n,k,2)) if not ikal else np.broadcast_to((.54+rg.random((n,1))*.28+t[None]*.17)[...,None],(n,k,2))
        c=np.stack([np.broadcast_to(np.clip(buka[:,None]*(.42+.58*h(0,.5,t))[None],0,1)[...,None],(n,k,2)),np.zeros((n,k,2)),np.ones((n,k,2)),np.ones((n,k,2))],-1)
        a=s.n+np.arange(n*k*2).reshape(n,k,2);f=np.concatenate([np.stack([a[:,:-1,0],a[:,1:,0],a[:,:-1,1]],-1),np.stack([a[:,:-1,1],a[:,1:,0],a[:,1:,1]],-1)]).reshape(-1,3)
        s.P.append(Pk.reshape(-1,3));s.N.append(no.reshape(-1,3));s.V.append(np.stack([uu,vv],-1).reshape(-1,2));s.C.append(c.reshape(-1,4));s.F.append(f);s.n+=n*k*2
    def tudung(s,Hf,rg,nr=9,ns=42,isi_=.62,petak=(0,1,2,3),kasar=0.):      # lapis dasar: selubung dari ubun-ubun sampai garis rambut
        if HEMAT: nr,ns=(5,20) if petak[0]<7 else (7,26)
        pk=satu(np.array([0,1.,-.34]));e1=satu(np.cross([0,0,1.],pk));e2=np.cross(pk,e1)
        for a in range(ns):
            t=petak[a%len(petak)];baris=[]
            for b in range(2):
                ph=(a+b)/ns*2*np.pi;dr=np.cos(ph)*e1+np.sin(ph)*e2;th=np.linspace(.02,2.7,240);u=np.cos(th)[:,None]*pk+np.sin(th)[:,None]*dr;g=Sf(u);bt=np.argmax((g<-.0005)&(th>.35));bt=th[bt] if bt>0 else 2.4;q=np.linspace(0,1,nr)**.9*bt;q[0]=.015;baris.append(np.cos(q)[:,None]*pk+np.sin(q)[:,None]*dr)
            u=np.stack(baris,1);hh=Hf(u.reshape(-1,3)).reshape(nr,2)*isi_*h(-.001,.012,Sf(u))*(1+kasar*bising(u,5,16));Pk=C0+u*(Rf(u)+.0008+hh)[...,None];v=np.broadcast_to((np.linspace(0,1,nr)*(1 if petak[0]<7 else .46)+(0 if petak[0]<7 else .01))[:,None],(nr,2));uv=np.stack([np.broadcast_to(np.array([t+.03,t+.97])/8,(nr,2)),v],-1)
            c=np.ones((nr,2,4));c[...,0]=.50;c[...,1]=0;k=s.n+np.arange(nr*2).reshape(nr,2);f=np.r_[np.c_[k[:-1,0],k[1:,0],k[:-1,1]],np.c_[k[:-1,1],k[1:,0],k[1:,1]]];s.P.append(Pk.reshape(-1,3));s.N.append(satu(u).reshape(-1,3));s.V.append(uv.reshape(-1,2));s.C.append(c.reshape(-1,4));s.F.append(f);s.n+=nr*2
    def jadi(s): return [np.concatenate(x) for x in (s.P,s.N,s.V,s.C)]+[np.concatenate(s.F)]
def akar(n,rg,batas=.0,pad=lambda u:1.):      # titik tumbuh yang merata
    u=satu(rg.normal(size=(n*40,3)));u=u[Sf(u)>batas];u=u[rg.random(len(u))<pad(u)];pil=[];t=u[:1];jr=np.full(len(u),9.)
    k=0
    for _ in range(min(n,len(u))): pil.append(k);jr=np.minimum(jr,1-(u@u[k]));k=jr.argmax()
    return u[pil]
# ---- gaya
bagi=lambda u:(h(.30,.80,u[...,1]+.18*u[...,2]),h(.05,.65,u[...,2]))      # atas, depan
V=lambda *a:np.stack(np.broadcast_arrays(*a),-1).astype(float)
def turun(u): return V(0*u[...,0],-1.,-.30-.4*u[...,2]*0)
def campur(a,b,w): return a*(1-w[...,None])+b*w[...,None]
def gaya(nm,hemat=False):
    global K,HEMAT;HEMAT=hemat;K=4 if hemat else 7
    rg=np.random.default_rng(abs(hash(nm))%1000 if False else sum(map(ord,nm)));o=Isi();ac=lambda u,s=3,f=7:bising(u,s,f)
    def kartu(n,comb,Lf,Hf,lb,pt=(0,1,2,3,4,5,6),berat=0.,batas=.001,mir=.30,pad=lambda u:1.,buka=.95,jatuh=.30):
        n=JM(n);lb=LB(lb);u=akar(n,rg,batas,pad);n=len(u);ac_=rg.random(n);J=tumbuh(u,comb,Lf(u)*(.80+.36*rg.random(n)),Hf,.66+.44*ac_,berat,jatuh);o.pita(J,lb*(.75+.5*rg.random(n)),rg.choice(pt,n),rg,(.55+.45*ac_)*buka,mir);return J
    tep=lambda u,a=.0,b=.03:h(a,b,Sf(u))
    if nm=='short02':      # pendek bertekstur, ke depan
        Hf=lambda u:.0014+tep(u)*(.0026+.0105*bagi(u)[0]*(1+.30*ac(u,4,8)));Lf=lambda u:.015+.020*bagi(u)[0];cb=lambda u,t:campur(turun(u),V(.35*ac(u),-.1,1.+0*u[...,0]),bagi(u)[0])
        o.tudung(Hf,rg);kartu(620,cb,lambda u:Lf(u)*1.1,Hf,.0085,(1,2,3,4,5),jatuh=.05);kartu(240,cb,lambda u:Lf(u)*.9,lambda u:Hf(u)*1.22,.0062,(4,5,6),jatuh=-.05,pad=lambda u:.15+.85*bagi(u)[0])
    elif nm=='short03':      # poni
        Hf=lambda u:.0018+tep(u)*(.0035+.0115*bagi(u)[0]);Lf=lambda u:.026+.044*bagi(u)[0];cb=lambda u,t:campur(turun(u),V(.22*ac(u)+.25*u[...,0],-.15,1.+0*u[...,0]),bagi(u)[0])
        o.tudung(Hf,rg);kartu(370,cb,Lf,Hf,.0125,berat=.55);kartu(130,cb,lambda u:Lf(u)*1.02,lambda u:Hf(u)*1.2,.009,(3,4,5,6),berat=.6,pad=lambda u:bagi(u)[0])
    elif nm=='short04':      # belah samping rapi
        Hf=lambda u:.0014+tep(u)*(.0028+.0145*bagi(u)[0]*(.8+.4*bagi(u)[1]))*(1-.6*np.exp(-((u[...,0]-.36)/.05)**2)*bagi(u)[0]);Lf=lambda u:.020+.040*bagi(u)[0]
        cb=lambda u,t:campur(turun(u),V(np.where(u[...,0]>.36,1.,-1.)*(.95+.1*ac(u)),.10,.30-.55*(u[...,2]<0)+.45*bagi(u)[1]*0),bagi(u)[0])
        o.tudung(Hf,rg);kartu(390,cb,Lf,Hf,.0120,mir=.22,jatuh=.12);kartu(130,cb,Lf,lambda u:Hf(u)*1.18,.009,(3,4,5,6),mir=.2,jatuh=.12,pad=lambda u:.1+.9*bagi(u)[0])
    elif nm=='short01':      # belah tengah, agak panjang
        Hf=lambda u:.0020+tep(u)*(.0050+.0120*bagi(u)[0])*(1-.55*np.exp(-(u[...,0]/.06)**2)*bagi(u)[0]);Lf=lambda u:.040+.050*bagi(u)[0]
        cb=lambda u,t:campur(turun(u),V(np.where(u[...,0]>0,1.,-1.)*(1.+.1*ac(u)),-.25*t,.75*bagi(u)[1]*(1-t)-.25*(u[...,2]<0)),h(.12,.7,u[...,1]))
        o.tudung(Hf,rg);kartu(390,cb,Lf,Hf,.0128,berat=.75);kartu(130,cb,Lf,lambda u:Hf(u)*1.2,.009,(3,4,5,6),berat=.75,pad=lambda u:.2+.8*bagi(u)[0])
    elif nm=='sisir01':      # klimis ke belakang
        Hf=lambda u:.0014+tep(u,0,.018)*(.0028+.0120*bagi(u)[0]*(.75+.5*bagi(u)[1]));Lf=lambda u:.030+.048*bagi(u)[0];cb=lambda u,t:campur(V(0*u[...,0],-.55,-1.),V(.10*ac(u)+.12*u[...,0],.15,-1.+0*u[...,0]),bagi(u)[0])
        o.tudung(Hf,rg);kartu(390,cb,Lf,Hf,.0128,(0,1,2,3,4),mir=.14,jatuh=.1);kartu(110,cb,Lf,lambda u:Hf(u)*1.10,.010,(3,4,5,6),mir=.14)
    elif nm=='afro01':
        Hf=lambda u:.006+tep(u,-.002,.030)*(.026+.006*u[...,1]);o.tudung(Hf,rg,nr=12,ns=46,isi_=.86,petak=(7,),kasar=.07)
        for ke,(n,ti) in enumerate(((330,.86),(330,1.0))):
            cb=lambda u,t:V(ac(u,20+ke,30),ac(u,21+ke,30),ac(u,22+ke,30));u=akar(JM(n),rg,.002);n=len(u);J=tumbuh(u,cb,np.full(n,.026),Hf,ti);J=C0+satu(J-C0)*(Rf(satu(J-C0))+Hf(satu(J-C0))*(ti-.10*np.abs(np.linspace(-1,1,K))**2))[...,None];o.pita(J,np.full(n,LB(.020)),np.full(n,7),rg,np.full(n,.62+.35*ke),.5,ikal=True)
    else:      # cepol, kuncir: ditarik ke belakang
        Kn=np.array([0,1.742,-.092]) if nm=='cepol01' else np.array([0,1.722,-.098]);Hf=lambda u:.0014+tep(u,0,.012)*.0050;cb=lambda u,t:satu(Kn-(C0+u*.09))
        Lf=lambda u:np.minimum(np.linalg.norm(Kn-(C0+u*.092),axis=-1)*1.02,.085);o.tudung(Hf,rg,isi_=.7);kartu(410,cb,Lf,Hf,.0130,(0,1,2,3),mir=.08);kartu(60,cb,Lf,lambda u:Hf(u)*1.3,.008,(5,6),mir=.12)
        if nm=='cepol01':
            n=JM(170);ph=rg.random(n)*2*np.pi;tt=np.arccos(1-2*rg.random(n));pu=Kn+np.array([0,.012,-.016]);ax=satu(np.array([0,.55,-1.]));e1=np.array([1.,0,0]);e2=np.cross(ax,e1);J=[]
            for s in np.linspace(0,1,K):
                a=ph+s*1.25;rr=.0275*(.93+.10*rg.random(n)*0+.05*np.sin(tt*9));J.append(pu+((np.sin(tt)*np.cos(a))[:,None]*e1+(np.sin(tt)*np.sin(a))[:,None]*e2+(np.cos(tt)*.80)[:,None]*ax)*(rr[:,None]))
            o.pita(np.stack(J,1),np.full(n,LB(.013)),rg.choice((0,1,2,3),n),rg,.6+.4*rg.random(n),.12,pu)
        else:
            n=JM(120);a=rg.random(n)*2*np.pi;rr=np.sqrt(rg.random(n));J=[]
            for s in np.linspace(0,1,K): ps=Kn+np.array([0,.010*np.sin(s*3)-.155*s**1.35,-.012-.052*np.sin(np.clip(s*1.55,0,np.pi/2))+.018*s*s]);lb=.004+.017*np.sin(np.pi*np.clip(.12+s*.80,0,1));J.append(ps+np.c_[np.cos(a)*rr*lb,np.zeros(n),np.sin(a)*rr*lb*.8])
            o.pita(np.stack(J,1),np.full(n,LB(.013)),rg.choice((0,1,2,3,4),n),rg,.55+.45*rr,.6,Kn+np.array([0,-.06,-.03]))
    return o.jadi()
NAMA=('short01','short02','short03','short04','afro01','sisir01','cepol01','kuncir01')
if __name__=='__main__':
    buf=bytearray();acc,bv,mesh=[],[],[]
    def AA(x,jn,mm=False,norm=False):
        x=np.ascontiguousarray(x);buf.extend(b'\0'*(-len(buf)%4));bv.append(dict(buffer=0,byteOffset=len(buf),byteLength=x.nbytes));buf.extend(x.tobytes());d=dict(bufferView=len(bv)-1,componentType={'f':5126,'I':5125,'B':5121}[x.dtype.char],count=len(x),type=jn)
        if mm: d['min'],d['max']=x.min(0).tolist(),x.max(0).tolist()
        if norm: d['normalized']=True
        acc.append(d);return len(acc)-1
    simp={}
    for nm in NAMA+tuple(n+'_jauh' for n in NAMA):
        Pk,N,Vv,Cc,F=gaya(nm.replace('_jauh',''),'_jauh' in nm);simp[nm]=(Pk,N,Vv,Cc,F);print(nm,len(Pk),'titik',len(F),'segi')
        mesh.append(dict(name=nm,primitives=[dict(attributes=dict(POSITION=AA(Pk.astype('f'),'VEC3',True),NORMAL=AA(satu(N).astype('f'),'VEC3'),TEXCOORD_0=AA(Vv.astype('f'),'VEC2'),COLOR_0=AA((np.clip(Cc,0,1)*255+.5).astype('B'),'VEC4',norm=True)),indices=AA(F.ravel().astype('I'),'SCALAR'),material=0)]))
    buf.extend(b'\0'*(-len(buf)%4));J=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=list(range(len(mesh))))],nodes=[dict(name=m_['name'],mesh=i) for i,m_ in enumerate(mesh)],meshes=mesh,materials=[dict(name='Rambut',pbrMetallicRoughness=dict(metallicFactor=0))],accessors=acc,bufferViews=bv,buffers=[dict(byteLength=len(buf))])
    t=json.dumps(J,separators=(',',':')).encode();t+=b' '*(-len(t)%4);open('rambut.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(t)+len(buf))+struct.pack('<I4s',len(t),b'JSON')+t+struct.pack('<I4s',len(buf),b'BIN\0')+bytes(buf));print('rambut.glb',len(buf)//1024,'KB')
