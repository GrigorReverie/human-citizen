"""look.py <out> name... -> /tmp/look.png: the pieces side by side on street colour"""
import sys, numpy as np
from PIL import Image
o=[]
for n in sys.argv[2:]:
    z=np.load(sys.argv[1]+"/cells/"+n+".npz"); c=z["col"].astype(float); a=c[...,3:]/255; o.append((c[...,:3]*a+np.array([150,120,92])*(1-a)).astype(np.uint8))
H=max(q.shape[0] for q in o); im=np.concatenate([np.pad(q,((H-q.shape[0],0),(0,6),(0,0)),constant_values=110) for q in o],1)
im=Image.fromarray(im); k=2 if im.width<900 else 1; im.resize((im.width*k,im.height*k),0).save("/tmp/look.png")
