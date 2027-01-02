# python3 pack.py <baked dir> <out dir> <sheet>=<id>,<id> ...: baked parts -> a pair of pictures a sheet, close-up (.03 m a dot, _hd) and normal
# (.06): _col (shade or colour; alpha: 255 none, 224 / 192 / 160 first, second, third paint) and _nh (normal, height, lamp) at half the size
import json,sys,base64,os
import numpy as np
from PIL import Image
D,OUT=sys.argv[1:3]; os.makedirs(OUT,exist_ok=True)
def dec(e): return np.frombuffer(base64.b64decode(e['col']),np.uint8).reshape(e['h'],e['w'],4).copy(),np.frombuffer(base64.b64decode(e['nh']),np.uint8).reshape(e['h']//2,e['w']//2,4).copy()
for spec in sys.argv[3:]:
    NAME,ids=spec.split('='); docs={i:json.load(open(f'{D}/{i}.json')) for i in ids.split(',')}
    for key,name,mpp in (('hd',NAME+'_hd',.03),('lo',NAME,.06)):
        it=[]
        for pid,d in docs.items():
            for r in d['pics']:
                e=r[key]; c,n=dec(e); a=c[:,:,3]>0; ys,xs=np.where(a)
                if not len(xs): c[e['ay']:e['ay']+2,e['ax']:e['ax']+2]=0; ys,xs=np.array([e['ay']]),np.array([e['ax']])
                x0=max(0,(xs.min()-1)//2*2); y0=max(0,(ys.min()-1)//2*2); x1=min(e['w'],(xs.max()+3)//2*2); y1=min(e['h'],(ys.max()+3)//2*2)
                it.append(dict(part=pid,f=r['f'],i=round((r['h']-45)/11.25),c=c[y0:y1,x0:x1],n=n[y0//2:y1//2,x0//2:x1//2],ax=e['ax']-x0,ay=e['ay']-y0))
        it.sort(key=lambda q:(-q['c'].shape[0],-q['c'].shape[1])); area=sum((q['c'].shape[0]+2)*(q['c'].shape[1]+2) for q in it)
        W=256
        while W*W*1.6<area: W*=2
        sh=[]; H=0
        for q in it:
            h,w=q['c'].shape[:2]
            for s in sh:
                if s[2]+w+2<=W and h<=s[1]: q['x'],q['y']=s[2],s[0]; s[2]+=w+2; break
            else: q['x'],q['y']=0,H; sh.append([H,h,w+2]); H+=h+2
        H=(H+15)//16*16; A=np.zeros((H,W,4),np.uint8); N=np.zeros((H//2,W//2,4),np.uint8); N[:,:,3]=255; N[:,:,:2]=128; P={}
        for q in it:
            h,w=q['c'].shape[:2]; x,y=q['x'],q['y']; A[y:y+h,x:x+w]=q['c']; N[y//2:(y+h)//2,x//2:(x+w)//2]=q['n']; d=docs[q['part']]
            p=P.setdefault(q['part'],{'y0':d['y0'],'range':d['range'],'bit':d.get('bit',0),'n':d.get('n',0),'f':{}}); p['f'].setdefault(q['f'],{})[q['i']]=[int(v) for v in (x,y,w,h,q['ax'],q['ay'])]
        for p in P.values(): p['f']=[[p['f'][k][i] for i in sorted(p['f'][k])] for k in sorted(p['f'])]
        Image.fromarray(A).save(f'{OUT}/{name}_col.png',optimize=True); Image.fromarray(N).save(f'{OUT}/{name}_nh.png',optimize=True)
        json.dump({'mpp':mpp,'size':[W,H],'parts':P},open(f'{OUT}/{name}.json','w'),separators=(',',':'))
        print(name,W,H,'%.1f MB'%(W*H*5/1e6),'full %.0f%%'%(area/W/H*100),'file %.0f kB'%(sum(os.path.getsize(f'{OUT}/{name}_{k}.png') for k in('col','nh'))/1e3))
