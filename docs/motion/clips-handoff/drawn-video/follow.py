import json,wave,numpy as np,sys
w=wave.open(sys.argv[1]); a=np.frombuffer(w.readframes(1<<30),'<i2')/32768
n=int(len(a)/800); rms=np.sqrt((a[:n*800].reshape(n,800)**2).mean(1))   # 30 a second
rms=np.concatenate([np.zeros(15),rms,np.zeros(60)])[:963]
env=np.convolve(rms,np.hanning(7)/np.hanning(7).sum(),'same')
pk=[i for i in range(8,955) if env[i]==env[i-7:i+8].max() and env[i]>np.percentile(env[15:918],70)]
def smooth(x,k): return np.convolve(np.pad(x,k//2,'edge'),np.ones(k)/k,'valid')
def head(fr):
    P=(540,240); out=[]
    for f in fr:
        if 'grid' in f:
            g=np.array(f['grid']).reshape(97,55,2); y,x=P[1]/20,P[0]/20; out.append(-g[int(round(y)),int(round(x))])
        else:
            r,ax,ay,dx,dy=f['place']; t=np.radians(r); x,y=P[0]-ax,P[1]-ay
            X,Y=ax+np.cos(t)*x-np.sin(t)*y+dx, ay+np.sin(t)*x+np.cos(t)*y+dy; Y+=f['bob']*10.8
            t=np.radians(f['lean']); cx,cy=f['anchor']; x,y=X-cx,Y-cy
            out.append((cx+np.cos(t)*x-np.sin(t)*y-P[0], cy+np.sin(t)*x+np.cos(t)*y-P[1]))
    return np.array(out)
def corr(x,y): return np.corrcoef(x,y)[0,1]
SHAPED=dict(closed=0,smile=0,frown=0)
print(len(pk),'loud syllables')
for v in('c3','new'):
    rows=[]
    for s in(1,7,42,1234,98765,11,12,13,14,15):
        fr=json.load(open(f'out/{v}.{s}.json')); h=head(fr)
        mo=np.array([f['mouthOpen'] for f in fr])
        m=max((corr(mo[15:918],np.roll(rms,-k)[15:918]),k) for k in range(-6,10))
        sp=np.hypot(*np.diff(h,axis=0,prepend=h[:1]).T)*30
        dip=h[:,1]-smooth(h[:,1],31)
        at=lambda x,sh:np.mean([x[np.clip(p+sh+np.arange(-2,3),0,962)].mean() for p in pk])
        real=at(dip,0); ctrl=[at(np.roll(dip,k),0) for k in range(40,920,11)]
        talk=sp[15:918].mean()
        rows.append((m[0],m[1]/30,np.ptp(h[15:918,0]),np.ptp(h[15:918,1]),talk,real,(real-np.mean(ctrl))/np.std(ctrl)))
    r=np.array(rows); print(v,'mouth~loudness r %.2f lead %.2fs | face range x %.0f y %.0f px | speed %.1f px/s | dip on loud syllables %.2f px, z mean %.1f'%tuple(r.mean(0)),' z each',np.round(r[:,6],1))
