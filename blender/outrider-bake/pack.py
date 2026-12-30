# python3 pack.py frames.json <out dir>: the Outrider's pictures -> two atlases (close-up .03 m a pixel, normal .06), colours
# at full size, normal + height + lamp at half (the shader reads both with the same 0..1 rectangle)
import json,sys,base64,os
import numpy as np
from PIL import Image
f=json.load(open(sys.argv[1])); out=sys.argv[2]
Y={'body':(.4,3.4),'wheel':(0,1.8),'arm':(-1.1,2.4),'ramp':(-1.0,2.8),'tur_gun':(-.1,1.2),'tur_scan':(-.1,1.2),'tur_light':(-.1,1.2),'drill':(.4,2.2),'dome':(-.4,.9),'mast_a':(0,2.4),'mast_b':(0,2.4)}
def dec(e): return np.frombuffer(base64.b64decode(e['col']),np.uint8).reshape(e['h'],e['w'],4).copy(),np.frombuffer(base64.b64decode(e['nh']),np.uint8).reshape(e['h']//2,e['w']//2,4).copy()
for key,name,mpp,W in (('hd','outrider_hd',.03,1024),('lo','outrider',.06,512)):
    it=[]
    for r in f:
        e=r[key]; c,n=dec(e); a=c[:,:,3]>0; ys,xs=np.where(a)
        if r['part']=='ramp': # yellow treads read as sand showing through: dark treads on a dark plate, light rim kept
            v=c.astype(int); yel=a&(v[:,:,0]>v[:,:,2]+40)&(v[:,:,1]<v[:,:,0]-15)&(v[:,:,0]<235)&(v[:,:,1]>90); pl=a&(abs(v[:,:,0]-v[:,:,2])<14)&(v[:,:,1]<150); c[pl,:3]=(v[pl,:3]*.66).astype(np.uint8); c[yel,:3]=(48,50,54)
        if not len(xs): print('EMPTY',r['part'],r['f'],r['h']); continue
        x0=max(0,(xs.min()-1)//2*2); y0=max(0,(ys.min()-1)//2*2); x1=min(e['w'],(xs.max()+3)//2*2); y1=min(e['h'],(ys.max()+3)//2*2)
        it.append(dict(part=r['part'],f=r['f'],i=round((r['h']-45)/11.25),c=c[y0:y1,x0:x1],n=n[y0//2:y1//2,x0//2:x1//2],ax=e['ax']-x0,ay=e['ay']-y0))
    it.sort(key=lambda q:(-q['c'].shape[0],-q['c'].shape[1]))
    # shelves, each new piece on the first shelf it fits
    sh=[]; H=0
    for q in it:
        h,w=q['c'].shape[:2]
        for s in sh:
            if s[2]+w+2<=W and h<=s[1]: q['x'],q['y']=s[2],s[0]; s[2]+=w+2; break
        else: q['x'],q['y']=0,H; sh.append([H,h,w+2]); H+=h+2
    H=(H+15)//16*16; A=np.zeros((H,W,4),np.uint8); N=np.zeros((H//2,W//2,4),np.uint8); N[:,:,3]=255; N[:,:,:2]=128
    P={}
    for q in it:
        h,w=q['c'].shape[:2]; x,y=q['x'],q['y']; A[y:y+h,x:x+w]=q['c']; N[y//2:(y+h)//2,x//2:(x+w)//2]=q['n']
        p=P.setdefault(q['part'],{'y0':Y[q['part']][0],'range':Y[q['part']][1],'f':{}}); p['f'].setdefault(q['f'],{})[q['i']]=[int(v) for v in (x,y,w,h,q['ax'],q['ay'])]
    for p in P.values(): p['f']=[[p['f'][k][i] for i in sorted(p['f'][k])] for k in sorted(p['f'])]
    Image.fromarray(A).save(f'{out}/{name}_col.png'); Image.fromarray(N).save(f'{out}/{name}_nh.png')
    json.dump({'mpp':mpp,'pitch':35.0,'yaw':-45.0,'size':[W,H],'parts':P},open(f'{out}/{name}.json','w'),separators=(',',':'))
    used=sum(q['c'].shape[0]*q['c'].shape[1] for q in it); print(name,W,H,'%.2f MB'%(W*H*5/1e6),'full %.0f%%'%(used/W/H*100),{k:[len(a) for a in v['f']] for k,v in P.items()},{k:round(sum(q['c'].shape[0]*q['c'].shape[1] for q in it if q['part']==k)/used,2) for k in P})
