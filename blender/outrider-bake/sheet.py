import json,sys,base64
import numpy as np
from PIL import Image
f=json.load(open(sys.argv[1])); key=sys.argv[3] if len(sys.argv)>3 else 'hd'
ims=[]
for r in f:
    e=r[key]; c=np.frombuffer(base64.b64decode(e['col']),np.uint8).reshape(e['h'],e['w'],4); n=np.frombuffer(base64.b64decode(e['nh']),np.uint8).reshape(e['h']//2,e['w']//2,4)
    a=Image.fromarray(c); bg=Image.new('RGBA',a.size,(120,96,72,255)); bg.alpha_composite(a)
    nn=Image.fromarray(n[:,:,:3]).resize(a.size,0).convert('RGBA'); gm=Image.fromarray(255-n[:,:,3]).resize(a.size,0).convert('RGBA')
    o=Image.new('RGBA',(a.width*3,a.height)); o.paste(bg,(0,0)); o.paste(nn,(a.width,0)); o.paste(gm,(a.width*2,0)); ims.append(o)
W=1500;x=y=h=0;S=Image.new('RGBA',(W,4000),(40,40,40,255))
z=float(sys.argv[4]) if len(sys.argv)>4 else 2
for i in ims:
    i=i.resize((int(i.width*z),int(i.height*z)),0)
    if x+i.width>W: x=0;y+=h+6;h=0
    S.paste(i,(x,y)); x+=i.width+6; h=max(h,i.height)
S.crop((0,0,W,min(4000,y+h))).convert('RGB').save(sys.argv[2])
