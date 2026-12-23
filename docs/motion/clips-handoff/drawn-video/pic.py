import os, sys; sys.path.insert(0,os.environ['REPO']+'/tools/live3d')
import numpy as np
from figure import Figure
W,H,TALL,MID=1080,1920,1.72,0.83
S=H/TALL
F=Figure(os.environ['STANDIN'])
def ax(x,y,z,deg):
    a=np.radians(deg)/2; return np.array([x*np.sin(a),y*np.sin(a),z*np.sin(a),np.cos(a)])
REST={'leftUpperArm':ax(0,0,1,-74),'rightUpperArm':ax(0,0,1,74),'leftLowerArm':ax(0,0,1,-8),'rightLowerArm':ax(0,0,1,8)}
def px(p): return W/2+p[0]*S, H/2-(p[1]-MID)*S
def full(): return F.draw(REST,size=(W,H),middle=(0,MID),tall=TALL,smooth=2)
# her face, the same pixels: a crop of the same canvas
BOX=(390,60,690,390)
def face(shapes,gx,gy):
    x0,y0,x1,y1=BOX; w,h=x1-x0,y1-y0
    t=dict(REST)
    yaw,pitch=9*gx,7*gy
    from motion_import import q_mul
    for e in('leftEye','rightEye'): t[e]=np.asarray(q_mul(ax(0,1,0,yaw),ax(1,0,0,pitch)))
    return F.draw(t,size=(w,h),middle=(((x0+x1)/2-W/2)/S, MID+(H/2-(y0+y1)/2)/S),tall=h/S,smooth=2,face=shapes)
if __name__=='__main__':
    p=F.pose(REST)
    for b in('head','neck','leftUpperArm','rightUpperArm','spine','hips','leftFoot'): print(b,px(p[F.bone[b]][0]))
    im=full(); im.save('out/base.png'); a=np.asarray(im).astype(int); m=np.abs(a-a[2,2]).sum(-1)>30; ys,xs=np.where(m); print(ys.min(),ys.max(),xs.min(),xs.max())
    face({'aa':1},1,0).save('out/f1.png'); face({'blink':1},0,0).save('out/f2.png')
