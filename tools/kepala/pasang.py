# pasang.py: gambar akhir -> assets/kepala, lengkap dengan setelan impornya
import numpy as np,os,shutil,re;from PIL import Image
R=__import__('os').environ.get('GAME','../..')+'/assets/';K=R+'kepala/';os.makedirs(K,exist_ok=True);G='gambar/'
O=lambda n:Image.open(G+n+'.png')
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
