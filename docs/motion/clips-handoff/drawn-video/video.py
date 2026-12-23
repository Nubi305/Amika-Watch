"""video.py LEFT.json RIGHT.json WAV OUT.mp4: the stand-in as one flat drawing, moved as each version of the app moves it."""
import sys, json, subprocess, os
from functools import lru_cache
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
import pic
W,H=1080,1920; OUT=(540,960)
SHAPE={'closed':{},'a':{'aa':1},'i':{'ih':1},'u':{'ou':1},'e':{'ee':1},'o':{'oh':1},'smile':{'relaxed':.6},'frown':{'sad':.5}}
EYES={'open':0,'half':.5,'closed':1,'happyClosed':1,'surprised':0,'lookUp':0}
BASE=None
@lru_cache(4096)
def face(mouth,shut): 
    s=dict(SHAPE[mouth]); s['blink']=shut
    return np.asarray(pic.face(s,0,0),np.float32)
def flat(f):
    global BASE
    if BASE is None: BASE=np.asarray(Image.open('out/base.png').convert('RGB'),np.float32)
    shut=EYES[f['eyes']]
    im=face(f['mouth'],shut)
    if f.get('from') and f['mix']<1: im=im*f['mix']+face(f['from'],shut)*(1-f['mix'])
    x0,y0,x1,y1=pic.BOX; a=BASE.copy(); a[y0:y1,x0:x1]=im
    return a
def sample(a,sx,sy):
    sx=np.clip(sx,0,W-1.001); sy=np.clip(sy,0,H-1.001); i,j=sx.astype(int),sy.astype(int); u,v=(sx-i)[...,None],(sy-j)[...,None]
    return (a[j,i]*(1-u)+a[j,i+1]*u)*(1-v)+(a[j+1,i]*(1-u)+a[j+1,i+1]*u)*v
YY,XX=np.mgrid[0:H:1.0,0:W:1.0]
def rot(x,y,deg,cx,cy):
    r=np.radians(deg); c,s=np.cos(r),np.sin(r); dx,dy=x-cx,y-cy
    return cx+c*dx-s*dy, cy+s*dx+c*dy
def field(f):
    """where each drawn pixel is read from the flat drawing"""
    if 'grid' in f:
        g=np.array(f['grid'],np.float32).reshape(H//20+1,W//20+1,2)
        gx,gy=XX/20,YY/20; i,j=np.minimum(gx.astype(int),W//20-1),np.minimum(gy.astype(int),H//20-1); u,v=(gx-i)[...,None],(gy-j)[...,None]
        d=(g[j,i]*(1-u)+g[j,i+1]*u)*(1-v)+(g[j+1,i]*(1-u)+g[j+1,i+1]*u)*v
        return XX+d[...,0],YY+d[...,1]
    x,y=rot(XX,YY,-f['lean'],*f['anchor']); y=y-f['bob']*W/100
    roll,ax,ay,dx,dy=f['place']
    hx,hy=rot(x-dx,y-dy,-roll,ax,ay)
    by=np.where(y<800,800+(y-800)/f['stretch'],y)
    k=np.clip((470-y)/125,0,1); k=k*k*(3-2*k)   # her head and hair turn, her shoulders do not
    return x+(hx-x)*k, by+(hy-by)*k
NEAR=os.environ.get('NEAR')   # waist up at full size, 540 x 960 of the canvas
def frame(f):
    a=sample(flat(f),*field(f))
    if NEAR: return a[40:1000,270:810].clip(0,255).astype(np.uint8)
    a=a.reshape(H//2,2,W//2,2,3).mean((1,3))
    return a.clip(0,255).astype(np.uint8)
if __name__=='__main__':
    L,R=(json.load(open(p)) for p in sys.argv[1:3]); n=min(len(L),len(R))
    if len(sys.argv)>5:
        for k in map(int,sys.argv[5].split(',')): Image.fromarray(np.concatenate([frame(L[k]),frame(R[k])],1)).save(f'out/p{k}.png')
        sys.exit()
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        p=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s','1080x960','-r','30','-i','-','-itsoffset','0.5','-i',sys.argv[3],
          '-c:v','libx264','-pix_fmt','yuv420p','-crf','23','-preset','slow','-c:a','aac','-b:a','96k','-movflags','+faststart',sys.argv[4]],stdin=subprocess.PIPE)
        for a,b in zip(pool.map(frame,L[:n],chunksize=8),pool.map(frame,R[:n],chunksize=8)): p.stdin.write(np.concatenate([a,b],1).tobytes())
    p.stdin.close(); print('ffmpeg',p.wait())   # after the pool: its workers hold the pipe open too
