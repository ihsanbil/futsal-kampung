import numpy as np, json, sys
D=__import__('os').environ['HUMANOIT']+'/data_kepala/'
N=24049
def muat(n):
    j=json.load(open(D+n+'.json'))['nama'];b=np.fromfile(D+n+'.bin',np.float32).reshape(len(j),-1,3);return dict(zip(j,b))
BAG={'kulit':(0,N),'mataL':(N,N+770),'mataR':(N+770,N+1540),'gigi':(N+1540,N+1540+4246),'bulu':(N+1540+4246,N+1540+4246+2144)}
def obj(f,X,T): open(f,'w').write(''.join('v %f %f %f\n'%tuple(x) for x in X)+''.join('f %d %d %d\n'%tuple(t+1) for t in T))
