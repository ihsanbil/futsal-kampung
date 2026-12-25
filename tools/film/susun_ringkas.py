import subprocess,glob,json,sys,os
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage as nd
S='/tmp/claude-0/s/236328334200/scratchpad/'; R='/home/user/futsal-kampung/'; W,H,F=1280,720,30
raw=subprocess.run(['ffmpeg','-v','error','-i',S+'trailer-futsal27.mp4','-f','rawvideo','-pix_fmt','rgb24','-'],capture_output=True).stdout
V=np.frombuffer(raw,np.uint8).reshape(-1,H,W,3)
POT={4.3:(110,144),15.3:(432,504),6.2:(144,198),2.8:(54,108),10.6:(288,360)}
def klip(d): return POT[d]
PC=[np.asarray(Image.open(f).convert('RGB').resize((W,H),Image.LANCZOS)) for f in sorted(glob.glob(S+'pci/*.jpg'))]
print('pc',len(PC))
def font(n,b=700):
    f=ImageFont.truetype(R+'assets/font/PlusJakartaSans.ttf',n)
    try: f.set_variation_by_axes([b])
    except Exception: pass
    return f
BO=lambda n: ImageFont.truetype(R+'assets/font/BowlbyOne-Regular.ttf',n)
KN=(234,168,28)
def garis(a):
    g=nd.gaussian_filter(a.astype(np.float32)@np.array([.3,.59,.11],np.float32),.9)
    e=np.hypot(nd.sobel(g,0),nd.sobel(g,1)); e=np.clip((e-26)/120,0,1)
    e=np.clip(e+.55*nd.gaussian_filter(e,3),0,1)[...,None]
    return np.array([9,14,24],np.float32)+e*np.array([205,225,240],np.float32)
yy,xx=np.mgrid[0:H,0:W]; jr=np.hypot(xx-W/2,yy-H*.58)
vig=(1-.35*np.clip((np.hypot(xx-W/2,yy-H/2)/735)**2.4,0,1))[...,None].astype(np.float32)
def cincin(real,u):      # u 0 garis semua, 1 asli semua
    if u>=1: return real.astype(np.float32)
    g=garis(real)
    if u<=0: return g
    r=u*u*860; m=np.clip((r-jr)/5,0,1)[...,None]; c=np.exp(-((jr-r)/13)**2)[...,None]
    return g*(1-m)+real*m+c*np.array(KN,np.float32)*1.2
RUTE=['GANG SORE','GANG MALAM','GOR','ARENA','PC','HP','WEB']
def hud(im,t,tempat,ket,ke,teks,tt,kuning=False):
    d=ImageDraw.Draw(im,'RGBA')
    for x,y,a,b in((28,24,1,1),(W-28,24,-1,1),(28,H-24,1,-1),(W-28,H-24,-1,-1)): d.line([(x+22*a,y),(x,y),(x,y+22*b)],fill=(255,255,255,220),width=2)
    if ke<4: d.text((48,40),tempat,font=font(30,800),fill='white',stroke_width=2,stroke_fill=(0,0,0,120))
    if ke<4: d.text((48,78),ket,font=font(17),fill=KN,stroke_width=2,stroke_fill=(0,0,0,120))
    for i,n in enumerate(RUTE if ke<4 else []):
        s='DILACAK' if i==ke else ('LEWAT' if i<ke else ('TUJUAN' if i==6 else 'MENUNGGU')); c=KN if i==ke else (255,255,255,150)
        d.text((48,H-186+i*20),n,font=font(14),fill=c,stroke_width=1,stroke_fill=(0,0,0,140)); d.text((158,H-186+i*20),s,font=font(14),fill=c,stroke_width=1,stroke_fill=(0,0,0,140))
    if teks and tt>=0:
        n=int(tt*26); s=teks[:n]; f=font(38,800)
        if n<len(teks): s+='#/+$'[int(t*30)%4]
        w=d.textlength(s,font=f); d.rectangle([W/2-w/2-20,H-112,W/2+w/2+20,H-54],fill=(8,10,16,215)); d.text((W/2,H-83),s,font=f,fill=KN if kuning else 'white',anchor='mm')
    return im
def meja(t):
    a=np.zeros((H,W,3),np.float32)+np.array([9,14,24]); p=ImageDraw.Draw(im:=Image.fromarray(a.astype(np.uint8)))
    for i in range(-14,15): p.line([(W/2+i*50,H*.6),(W/2+i*210+((t*30)%1),H)],fill=(44,62,84))
    for k in range(9): y=H*.6+((k+(t*.6)%1)/9)**2*H*.4; p.line([(0,y),(W,y)],fill=(44,62,84))
    return im
def laptop(isi,z,t):     # z 1 layar penuh, 0 laptop utuh
    z=z*z*(3-2*z); w=int(760+(W-760)*z); h=w*9//16; x=(W-w)//2; y=int(84*(1-z)); im=meja(t); d=ImageDraw.Draw(im)
    b=int(16*(1-z)+0); d.rounded_rectangle([x-b,y-b,x+w+b,y+h+b],14,fill=(24,26,32),outline=(120,130,145),width=2)
    if z<1:
        yb=y+h+b; k=int(110*(1-z*.0)); d.polygon([(x-b,yb),(x+w+b,yb),(x+w+b+70,yb+k),(x-b-70,yb+k)],fill=(52,56,66),outline=(120,130,145))
        for r in range(4):
            for c in range(14):
                u=(r+.35)/5; kx=x+30+(w-60)*(c+.1)/14; q=(kx-W/2)*(1+u*.16)+W/2; ky=yb+8+r*17; d.rounded_rectangle([q,ky,q+w/14*.8,ky+12],3,fill=(28,30,37))
        d.rounded_rectangle([W/2-80,yb+80,W/2+80,yb+k-6],4,fill=(40,44,52))
    im.paste(Image.fromarray(isi).resize((w,h),Image.LANCZOS),(x,y)); return im
def ponsel(isi,z,t):
    z=z*z*(3-2*z); w=int(820+(W-820)*z); h=w*9//16; x=(W-w)//2; y=int((H-h)/2-26*(1-z)); b=int(20*(1-z)); im=meja(t); d=ImageDraw.Draw(im)
    d.rounded_rectangle([x-b*2,y-b,x+w+b*2,y+h+b],46 if z<1 else 0,fill=(16,18,22),outline=(130,140,155),width=3)
    m=Image.new('L',(w,h),0); ImageDraw.Draw(m).rounded_rectangle([0,0,w-1,h-1],int(26*(1-z)),fill=255); im.paste(Image.fromarray(isi).resize((w,h),Image.LANCZOS),(x,y),m); return im
wb=np.asarray(Image.open(S+'wbp.png').convert('RGB')); kt=json.load(open(S+'kt.json')); _g=wb[:1200,int(kt['x'])+6:int(kt['x'])+12].mean((1,2))<50; _l,_n=nd.label(_g); _r=[(np.where(_l==q)[0][0],(_l==q).sum()) for q in range(1,_n+1)]; print('tombol',kt['y'],_r); kt['y']=min([a for a,c in _r if 50<c<80],key=lambda a:abs(a-kt['y'])); logo=Image.open(R+'web/aset/logo.webp').convert('RGBA')
KURSOR=[(0,0),(0,30),(8,23),(13,35),(19,32),(14,21),(25,21)]
out=[]; ev=[]
def tulis(a): out.append(np.clip(a*vig if a.dtype!=np.uint8 else a.astype(np.float32)*vig,0,255).astype(np.uint8))
T=lambda: len(out)/F
def adegan(det,tempat,ket,ke,teks,kuning=False):
    a,b=klip(det); n=b-a; buka=max(18,int(n*.3)); ev.append(('sapu',T()+buka/F*.6))
    beku=22      # ditahan sebagai garis, kamera mendekat pelan
    for i in range(beku+n):
        f=V[a+max(0,i-beku)]; u=np.clip((i-12)/ (beku+buka-12),0,1)
        q=cincin(f,u)
        if i<7: q=q*(i/7)**.5+ (1-i/7)*60
        tulis(np.asarray(hud(Image.fromarray(np.clip(q,0,255).astype(np.uint8)),T(),tempat,ket,ke,teks,i/F-.15,kuning)))
adegan(4.3,'GANG SORE','MELACAK BOLA','0' and 0,'Satu bola, dari gang.')
adegan(15.3,'GANG MALAM','TENDANGAN SALTO',1,'Main sampai malam.')
adegan(6.2,'GOR','KIPER TERBANG',2,'Naik ke GOR.')
adegan(2.8,'ARENA NASIONAL','DUA WASIT, RIBUAN PENONTON',3,'Lalu arena nasional.',True)
n=len(PC); assert n>30
for i in range(n+24):
    f=PC[min(i,n-1)]; z=1-np.clip((i-22)/34,0,1)
    if i==22: ev.append(('sapu',T()))
    im=laptop(f,z,T()); tulis(np.asarray(hud(im,T(),'PC WINDOWS','REKAMAN VERSI TEST 1.0.3',4,'Ini bukan film.' if i<40 else 'Ini game. Pakai stik atau papan ketik.',(i-4)/F if i<40 else (i-40)/F,i>=40)))
a,b=klip(10.6); 
for i in range(b-a+18):
    f=V[min(a+i,b-1)]; z=1-np.clip((i-6)/22,0,1)
    if i==6: ev.append(('sapu',T()))
    tulis(np.asarray(hud(ponsel(f,z,T()),T(),'HP ANDROID','RAM 4 GB, ANDROID 7 KE ATAS',5,'Di HP, pakai jempol.',(i-4)/F,True)))
N=132; tj=kt['y']-330
for i in range(N):
    s=lambda p,q:(lambda v:v*v*(3-2*v))(np.clip((i-p)/(q-p),0,1)); g=s(14,46)*tj+s(84,122)*(1190-tj); y0=int(np.clip(g,0,wb.shape[0]-720)); im=Image.fromarray(wb[y0:y0+720].copy()); d=ImageDraw.Draw(im)
    u=s(34,62); cx=980+(kt['x']+90-980)*u; cy=600+(kt['y']+38-tj-600)*u-(g-min(g,tj))
    if 64<=i<76: r=(i-64)*7; d.ellipse([cx-r,cy-r,cx+r,cy+r],outline=KN,width=5)
    if i==64: ev.append(('klik',T()))
    if i<92: d.polygon([(cx+p,cy+q) for p,q in KURSOR],fill='white',outline=(0,0,0))
    im=laptop(np.asarray(im),1-np.clip((i-0)/26,0,1)*.55,T()); tulis(np.asarray(hud(im,T(),'HAQSTUDIO.MY.ID','UNDUH ANDROID DAN PC',6,'Ambil di web. Gratis.',(i-10)/F,True)))
g=garis(V[klip(15.3)[0]+30])
for i in range(112):
    u=min(1,i/18); im=Image.fromarray(np.clip(g*(.42-.12*u),0,255).astype(np.uint8)); w=int(660+i*.5); l=logo.resize((w,int(w*logo.height/logo.width)),Image.LANCZOS); l.putalpha(l.getchannel('A').point(lambda v:int(v*u))); im.paste(l,((W-w)//2,int(250-l.height/2)),l); d=ImageDraw.Draw(im,'RGBA'); al=int(255*np.clip((i-16)/14,0,1))
    d.text((W/2,408),'haqstudio.my.id',font=BO(44),fill=KN+(al,),anchor='mm'); d.text((W/2,470),'Android 1.0.2     PC versi test 1.0.3     Gratis',font=font(27),fill=(255,255,255,al),anchor='mm'); d.text((W/2,650),'Bilhaqtech, Haq Studio     @bilhaqtv',font=font(20),fill=(255,255,255,int(al*.75)),anchor='mm')
    a=np.asarray(im).astype(np.float32); a*=np.clip((111-i)/12,0,1); tulis(a)
D=len(out)/F; print('detik',D,ev)
sr=48000; t=np.zeros((int(D*sr),2),np.float32); rg=np.random.default_rng(2)
for j,w in ev:
    n=int(sr*(.7 if j=='sapu' else .05)); x=np.linspace(0,1,n); q=rg.normal(size=n).astype(np.float32)
    if j=='sapu': q=nd.gaussian_filter1d(q,5)*np.sin(np.pi*x**.6)**2*1.1+np.sin(2*np.pi*np.cumsum(120-85*x)/sr)*np.exp(-x*5)*.35
    else: q=q*np.exp(-x*9)*.4
    k=max(0,int(w*sr)-(n//3 if j=='sapu' else 0)); m=min(n,len(t)-k); t[k:k+m]+=q[:m,None]*.5
from scipy.io import wavfile
wavfile.write(S+'sfx.wav',sr,np.clip(t,-1,1))
mus=sorted(glob.glob(R+'assets/musik/*.ogg')+glob.glob(R+'assets/musik/*.mp3')); print(mus)
p=subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(F),'-i','-','-stream_loop','-1','-i',R+'assets/musik/menu.ogg','-i',S+'sfx.wav','-stream_loop','-1','-i',R+'assets/suara/latar_1.ogg','-filter_complex',f'[1:a]volume=.75[a];[3:a]volume=.35[c];[a][2:a][c]amix=3:normalize=0,afade=t=out:st={D-1.6}:d=1.6,alimiter=limit=.9[o]','-map','0:v','-map','[o]','-t',str(D),'-c:v','libx264','-preset','slow','-crf','24','-pix_fmt','yuv420p','-movflags','+faststart','-c:a','aac','-b:a','128k',S+'trailer-baru.mp4'],stdin=subprocess.PIPE)
for f in out: p.stdin.write(f.tobytes())
p.stdin.close(); p.wait()
ks=Image.new('RGB',(1280,900))
for k in range(20):
    ks.paste(Image.fromarray(out[int((k+.5)*len(out)/20)]).resize((320,180)),(320*(k%4),180*(k//4)))
Image.fromarray(out[int(6.7*len(out)/20)]).save(S+'poster.jpg',quality=84); b=Image.new('RGB',(1280,720)); [b.paste(Image.fromarray(out[int(k*30)]).resize((640,360)),(640*(q%2),360*(q//2))) for q,k in enumerate((12.6,16.5,19.9,8.7))]; b.save(S+'ks.jpg',quality=75); print('jadi',os.path.getsize(S+'trailer-baru.mp4'))
