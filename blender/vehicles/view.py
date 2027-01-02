# python3 view.py <baked dir> out.png <zoom> "part,part,...|wheel part|frame|p1,p2,p3" ...: whole vehicles put together from baked parts in
# a plain light, to look at before anything goes into the game. One row a vehicle, one column a heading
import json,sys,base64,math
import numpy as np
from PIL import Image
D,OUT,Z=sys.argv[1],sys.argv[2],int(sys.argv[3])
FR={'car':([1.28,-1.28],.76,.33),'pick':([1.5,-1.5],.78,.42),'truck':([2.55,-1.2,-3.0],1.42,.86)}
p=math.radians(35); yw=math.radians(-45); CD=np.array([math.sin(yw)*math.cos(p),math.sin(p),math.cos(yw)*math.cos(p)]); RT=np.cross([0,1,0],CD); RT/=np.linalg.norm(RT); UP=np.cross(CD,RT); SUN=np.array([.55,.75,.35]); SUN/=np.linalg.norm(SUN)
cache={}
def load(i):
    if i not in cache:
        d=json.load(open(f'{D}/{i}.json')); cache[i]=(d,{(q['f'],round(q['h']%360,2)):q['hd'] for q in d['pics']})
    return cache[i]
hx=lambda h:np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])
def draw(spec,h,S=(260,200)):
    parts,wheel,fr,paint=spec.split('|'); P=[hx(c) for c in paint.split(',')]; W,H=S; img=np.zeros((H,W,4)); dep=np.full((H,W),-1e9); ox,oy=W//2,int(H*.62); mpp=.03
    def put(i,key,at,flip=False,bias=0):
        d,pics=load(i); q=pics.get((key[0],round(key[1]%360,2)))
        if q is None: return
        c=np.frombuffer(base64.b64decode(q['col']),np.uint8).reshape(q['h'],q['w'],4)/255.; n=np.frombuffer(base64.b64decode(q['nh']),np.uint8).reshape(q['h']//2,q['w']//2,4).repeat(2,0).repeat(2,1)/255.
        ax=q['ax']
        if flip: c=c[:,::-1]; n=n[:,::-1].copy(); n[:,:,0]=1-n[:,:,0]; ax=q['w']-ax
        sx=int(round(np.dot(at,RT)/mpp)); sy=int(round(np.dot(at,UP)/mpp)); x0=ox+sx-ax; y0=oy-sy-q['ay']
        for j in range(q['h']):
            for i2 in range(q['w']):
                x,y=x0+i2,y0+j
                if c[j,i2,3]<.3 or not(0<=x<W and 0<=y<H): continue
                z=(d['y0']+d['range']*n[j,i2,2]+at[1])+bias
                if z<dep[y,x]: continue
                dep[y,x]=z; cls=int(round((1-c[j,i2,3])*255/32)); rgb=c[j,i2,:3]
                if cls: rgb=P[cls-1]*rgb[0]/.8
                nx,ny=n[j,i2,0]*2-1,n[j,i2,1]*2-1; nz=math.sqrt(max(0,1-nx*nx-ny*ny)); nn=RT*nx+UP*ny+CD*nz; l=max(0,float(np.dot(nn,SUN))); g=1-n[j,i2,3]
                img[y,x,:3]=np.clip(rgb*(.62+.62*l)+rgb*g*.3,0,1); img[y,x,3]=1
    for i in parts.split(','): put(i,(0,h),np.zeros(3),bias=.03 if load(i)[0].get('bit') else 0)
    AX,T,_=FR[fr]; a=math.radians(h)
    for k,x in enumerate(AX):
        for s in (-1,1):
            z=s*T; at=np.array([x*math.cos(a)+z*math.sin(a),0,-x*math.sin(a)+z*math.cos(a)])
            # a left wheel = the right one seen mirrored: 90 - h
            put(wheel,(0,h if s>0 else 90-h),at,flip=s<0)
    return img
HS=[45,90,135,180,225,270,315,0] if len(sys.argv)<6 or True else []
rows=[]
for spec in sys.argv[4:]:
    spec,_,hs=spec.partition('@'); hs=[float(v) for v in hs.split(',')] if hs else HS; S={'car':(190,140),'pick':(220,180),'truck':(380,300)}[spec.split('|')[2]]
    rows.append(np.concatenate([draw(spec,h,S) for h in hs],1))
W=max(r.shape[1] for r in rows); out=np.concatenate([np.pad(r,((0,0),(0,W-r.shape[1]),(0,0))) for r in rows],0)
bg=np.array([.72,.56,.40]); o=out[:,:,:3]*out[:,:,3:]+bg*(1-out[:,:,3:]); Image.fromarray((o*255).astype(np.uint8)).resize((W*Z,out.shape[0]*Z),0).save(OUT)
