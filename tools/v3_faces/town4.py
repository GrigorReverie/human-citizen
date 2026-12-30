# town portraits, cut from Grigor's own interface sheet (the three crew faces) and changed into four Halden people
import numpy as np, colorsys
from PIL import Image, ImageDraw, ImageFilter
S=Image.open('/mnt/project-files/human-citizen/look-ref/pixel-pivot/ui-system-neutral.png').convert('RGB')
R=84
box=[(431,742),(538,742),(644,742)]
f=[np.array(S.crop((x,y,x+R,y+R))).astype(float)/255 for x,y in box]
def mask(pts,blur=.8):
    m=Image.new('L',(R*4,R*4)); ImageDraw.Draw(m).polygon([(x*4,y*4) for x,y in pts],fill=255)
    return np.array(m.resize((R,R),Image.LANCZOS).filter(ImageFilter.GaussianBlur(blur))).astype(float)[...,None]/255
def tint(a,m,col,gain=1.0,gam=1.0):
    L=(a@np.array([.3,.59,.11]))[...,None]; return a*(1-m)+np.clip((L**gam)*gain*np.array(col),0,1)*m
def orange(a,col,gain):          # the sheet's orange trim, per person
    r,g,b=a[...,0],a[...,1],a[...,2]; m=np.clip((r-b-.28)*5,0,1)[...,None]; y=np.arange(R)[:,None,None]>52
    return tint(a,m*y,col,gain)

def suit(a,pts,col,gain,trim):
    a=a*(1-mask(pts,.6))+orange(a,trim,1.0)*mask(pts,.6); return tint(a,mask(pts,.6),col,gain)
COLL=[(0,70),(9,66),(9,56),(20,58),(40,68),(54,72),(56,69),(72,67),(78,70),(83,76),(83,83),(0,83)]
bg=lambda a:a
def shift(a,dx,dy): return np.roll(np.roll(a,dx,1),dy,0)
# Juno, mechanic: the goggles stay
juno=suit(f[1],COLL,(.50,.62,.80),1.15,(.95,.62,.25))
# Rhea, Watch guard: the cap in Watch blue, black hair, strap hidden
r=f[1].copy()
r=tint(r,mask([(44,10),(50,14),(30,44),(20,46)],.8),(.42,.30,.24),.9)
gm=mask([(52,0),(74,0),(74,13),(60,13),(52,6)],.7); r=r*(1-gm)+np.array([.165,.19,.215])*gm
hair=mask([(1,18),(8,10),(20,8),(50,14),(66,16),(75,22),(78,36),(74,36),(70,22),(60,18),(54,28),(44,34),(40,42),(36,34),(28,36),(28,52),(33,64),(24,56),(14,50),(4,40)],1)
r=tint(r,hair,(.52,.44,.46),.75)
cap=f[2]; cm=mask([(11,34),(11,22),(16,12),(24,4),(36,1),(48,3),(57,11),(70,13),(77,18),(75,24),(67,24),(60,21),(48,24),(38,24),(28,28),(20,32),(13,36)],.5)
cap=tint(cap,np.ones((R,R,1)),(.62,.80,1.0),1.0)
r=r*(1-shift(cm,1,1))+shift(cap,1,1)*shift(cm,1,1)
rhea=suit(r,COLL,(.50,.56,.62),.85,(.43,.78,.73))
# Ruk, Scour: scarf up over the nose, ash hair
k=f[0].copy()
hr=mask([(10,30),(12,16),(22,5),(38,1),(58,2),(70,10),(72,19),(66,18),(60,16),(48,15),(42,16),(41,30),(37,36),(32,32),(24,32),(20,36),(22,46),(24,56),(16,44)],1)
k=tint(k,hr,(.86,.80,.72),1.5)
sc=mask([(35,45),(46,43),(56,40),(66,40),(71,43),(72,54),(70,66),(64,74),(48,74),(34,68),(24,60),(22,53),(28,49)],.5)
yy,xx=np.mgrid[0:R,0:R].astype(float)
L=(.42+.16*np.sin((yy*1.0+(xx-46)**2*.012)*.62)+.10*np.sin((yy*.7-xx*.35)*.9)+.012*(66-abs(xx-60)*1.4-(yy-40)*.55))[...,None]
cloth=np.clip(np.floor(L*9)/9*1.1,0.10,1)*np.array([.66,.20,.16])
edge_=np.clip(sc-np.roll(sc,-1,0),0,1)
k=k*(1-sc)+cloth*sc; k=np.clip(k-np.abs(edge_)*.35,0,1)
ruk=suit(k,COLL,(.62,.46,.36),.85,(.55,.18,.14))
marlo=suit(f[2],COLL,(.86,.52,.36),.95,(.85,.80,.70)); marlo=tint(marlo,cm*.8,(.80,.55,.42),1.0)
out=[juno,rhea,ruk,marlo]
P=Image.new('RGB',(R*4,R))
for i,a in enumerate(out): P.paste(Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).crop((2,2,R-2,R-2)).resize((R,R),0) if 0 else Image.fromarray((np.clip(a,0,1)*255).astype('uint8')),(i*R,0))
if __name__=='__main__': P.save(__import__('sys').argv[1])
