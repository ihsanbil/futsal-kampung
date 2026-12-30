# pasang.py: gambar akhir -> assets/kepala, lengkap dengan setelan impornya
import numpy as np,os,shutil,re;from PIL import Image
R=__import__('os').environ.get('GAME','../..')+'/assets/';K=R+'kepala/';os.makedirs(K,exist_ok=True);G='gambar/'
O=lambda n:Image.open(G+n+'.png')
# bayangan di layar tidak sampai ke dalam lubang hidung dan telinga, jadi gelapnya dilukis di gambar kulit
from rasterku import *
z=np.load('urai.npz');lp=np.load('lapis.npz');bk=isi(z['buka'][:,None].astype(np.float32),lp['ix'],lp['bb'],z['T'])[...,0];P=lp['P'];h=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
Y_,X_=np.mgrid[:bk.shape[0],:bk.shape[1]]/2048.;hd=h(.412,.422,X_)*h(.590,.580,X_)*h(.460,.466,Y_)*h(.530,.520,Y_);tl=h(.066,.070,np.abs(P[...,0]))*h(1.590,1.600,P[...,1])*h(1.690,1.680,P[...,1])*h(.045,.035,P[...,2])
redup=1-hd*(1-(.03+.97*h(.36,.62,bk)))-tl*.75*(1-h(.02,.34,bk));redup=np.where(lp['ix']>=0,redup,1.);print('redup',redup.min().round(2),(redup<.5).mean().round(4))
warna_=lambda n:Image.fromarray((np.asarray(O(n).convert('RGB'))*np.clip(redup,.03,1)[...,None]**(1/2.2)+.5).astype(np.uint8));B_={n:warna_(n) for n in ('muka_a','muka_b')};O_=O;O=lambda n:B_[n] if n in B_ else O_(n)
for n in ('muka_a','muka_b','muka_n'): O(n).convert('RGB').save(K+n+'.png',compress_level=3)
for n in ('bulu_muka','alis_muka','mata'): O(n).save(K+n+'.png',compress_level=3)
O('bulu_mata').resize((512,512),Image.LANCZOS).save(K+'bulu_mata.png')
L=1024;s=lambda x:np.where(x<=.0031308,12.92*x,1.055*np.clip(x,0,1)**(1/2.4)-.055)
kec=lambda n,m:np.dstack([np.asarray(x.resize((L,L),Image.LANCZOS)) for x in O(n).convert(m).split()]).astype(np.float32)/255      # per saluran: RGBA sekaligus menghapus warna di bagian yang alfanya nol
b=kec('bulu_muka','RGBA');a=kec('alis_muka','RGB');o=np.zeros((2*L,2*L,3),np.float32)
o[:L,:L]=kec('muka_a','RGB');o[:L,L:]=kec('muka_b','RGB');o[L:,:L]=s(b[...,:3]);o[L:,L:]=s(np.dstack([a[...,0],b[...,3],a[...,2]]))
Image.fromarray((np.clip(o,0,1)*255+.5).astype(np.uint8)).save(K+'jauh.png',compress_level=3)
shutil.copy('kepala.glb',K+'kepala.glb');shutil.copy('rambut.glb',K+'rambut.glb');shutil.copy('gambar/helai.png',K+'helai.png')
for n,c in (('muka_a','kulit_a.jpg'),('muka_b','kulit_a.jpg'),('muka_n','kulit_n.png'),('bulu_muka','kulit_a.jpg'),('alis_muka','kulit_a.jpg'),('mata','mata.jpg'),('bulu_mata','bulu.png'),('jauh','kulit_a.jpg'),('helai','bulu.png')):
    if os.path.exists(K+n+'.png.import'): continue
    t=open(R+'pemain/'+c+'.import').read();p=t[t.index('[params]'):];p=p.replace('normal_map=0','normal_map=2') if n!='muka_n' else p
    open(K+n+'.png.import','w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/kepala/%s.png"\n\n%s'%(n,p))
print({f:os.path.getsize(K+f)//1024 for f in sorted(os.listdir(K))})
