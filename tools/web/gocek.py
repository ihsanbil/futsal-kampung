# Lembar gocekan untuk web dari potret tools/web/gocek.gd: python3 tools/web/gocek.py <map potret>
# Tiap gocekan satu berkas di web/aset/gocek/, dengan bayangan matahari sore di bawah pemain.
from PIL import Image, ImageFilter; import numpy as np, glob, os, re, json, sys
from multiprocessing import Pool
S=os.path.join(sys.argv[1],''); K='web/aset/gocek/'; os.makedirs(K,exist_ok=True)
T=open('scripts/gaya.gd').read()
D=re.findall(r'^\t"(\w+)": \{"nama": "([^"]+)", "arti": "([^"]+)"(?:.*?"lama": ([\d.]+))?',T,re.M)
KAKI=805; W,H=540,581; SK=W/800
def satu(d):
    id,nama,arti,_=d; fs=sorted(glob.glob(S+id+'-*.png')); f0=30
    if len(fs)>34: f0=20; fs=[fs[round(i*1.5)] for i in range(int((len(fs)-1)/1.5)+1)]
    im=[]
    for f in fs:
        a=Image.open(f).convert('RGBA'); al=a.split()[3]
        b=al.transform(a.size,Image.AFFINE,(1,-.38/.2,.38*KAKI/.2,0,1/.2,KAKI-KAKI/.2),Image.BILINEAR).filter(ImageFilter.GaussianBlur(5)).point(lambda v:int(v*.36))
        o=Image.new('RGBA',a.size,(24,18,12,0)); o.putalpha(b); o.alpha_composite(a); im.append(o.resize((W,round(860*SK)),Image.LANCZOS))
    k=[i.getbbox() for i in im]; x0=max(0,min(b[0] for b in k)-1); y0=max(0,min(b[1] for b in k)-1); x1=max(b[2] for b in k)+1; y1=max(b[3] for b in k)+1
    w,h=min(x1,W)-x0,min(y1,im[0].height)-y0; kol=max(1,min(len(im),4000//w)); bar=-(-len(im)//kol)
    L=Image.new('RGBA',(kol*w,bar*h))
    for n,i in enumerate(im): L.paste(i.crop((x0,y0,x0+w,y0+h)),(n%kol*w,n//kol*h))
    L.save(K+id+'.webp',quality=58,alpha_quality=60,method=6)
    return dict(fps=f0,id=id,nama=nama,arti=arti,n=len(im),kol=kol,w=w,h=h,x=x0,y=y0)
if __name__=='__main__':
    p=[d for d in D if glob.glob(S+d[0]+'-*.png')]; print(len(D),len(p))
    with Pool(3) as q: r=q.map(satu,p,chunksize=1)
    open('web/aset/gocekan.js','w').write('// dibuat dari potret pemain di game\nwindow.GOCEKAN = [\n'+''.join('  '+json.dumps(x,ensure_ascii=False)+',\n' for x in r)+'];\n')
    print(sum(os.path.getsize(f) for f in glob.glob(K+'*'))/1e6)
