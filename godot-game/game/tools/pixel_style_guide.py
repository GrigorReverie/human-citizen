from PIL import Image, ImageDraw, ImageFont
import json, os
os.chdir('/home/user/human-citizen/godot-game/game')
B='/usr/share/fonts/truetype/dejavu/'
fT=ImageFont.truetype(B+'DejaVuSans-Bold.ttf',34); fH=ImageFont.truetype(B+'DejaVuSans-Bold.ttf',22); fS=ImageFont.truetype(B+'DejaVuSans.ttf',16)
W=1800; bg=(26,26,30); ink=(238,232,220); dim=(170,165,155)
S=Image.new('RGB',(W,2600),bg); d=ImageDraw.Draw(S)
y=30
d.text((40,y),'Human Citizen: world style guide v1 (pixel valley)',font=fT,fill=ink); y+=48
d.text((40,y),'Flat pixel pictures lit live from height + normal maps. 3/4 corner view, game colours, no outlines. True scale.',font=fS,fill=dim); y+=50
pal=[('ochre','sand',(0.84,0.62,0.41)),('ochre light','dune crest',(0.89,0.69,0.47)),('rust','cliff rock',(0.66,0.43,0.31)),('rust light','rock band',(0.78,0.56,0.39)),
('moss','forest floor',(0.30,0.40,0.21)),('meadow','clearing grass',(0.40,0.52,0.23)),('alloy','pad concrete',(0.67,0.66,0.63)),('amber','hazard paint',(0.88,0.62,0.20)),
('slate','creek water',(0.18,0.26,0.30)),('lamp','warm lamp',(1.0,0.72,0.42)),('red','nav light',(1.0,0.12,0.08)),('night','moonlit sky',(0.20,0.24,0.38))]
d.text((40,y),'Palette (names follow the Copilot sheet)',font=fH,fill=ink); y+=36
sw=130
for i,(n,u,c) in enumerate(pal):
    x=40+i*(sw+12)
    d.rectangle((x,y,x+sw,y+80),fill=tuple(int(v*255) for v in c))
    d.text((x,y+86),n,font=fS,fill=ink); d.text((x,y+106),u,font=fS,fill=dim)
y+=150
d.text((40,y),'Time of day (same spot by the pad)',font=fH,fill=ink); y+=36
tods=[('tod_06','06:20 dawn'),('tod_09','09:00'),('tod_13','13:00'),('tod_17','17:30'),('tod_19','19:20 golden'),('tod_20','20:25 blue hour'),('tod_23','23:00 night')]
tw=(W-80-6*12)//7
for i,(f,t) in enumerate(tods):
    im=Image.open(f'/tmp/pvs/{f}.png').convert('RGB').crop((0,200,393,650)).resize((tw,int(450*tw/393)),Image.NEAREST)
    x=40+i*(tw+12); S.paste(im,(x,y)); d.text((x,y+im.height+6),t,font=fS,fill=ink)
y+=int(450*tw/393)+50
d.text((40,y),'Places in the valley',font=fH,fill=ink); y+=36
pl=[('pad_center','pad, afternoon'),('creek_day','creek, morning'),('wreck_wide','crash site + smoke'),('cave_night','cave trail, flashlight'),('clearing_dusk','forest clearing, dusk')]
pw=(W-80-4*12)//5
for i,(f,t) in enumerate(pl):
    im=Image.open(f'/tmp/pvs/{f}.png').convert('RGB').crop((0,150,393,700)).resize((pw,int(550*pw/393)),Image.NEAREST)
    x=40+i*(pw+12); S.paste(im,(x,y)); d.text((x,y+im.height+6),t,font=fS,fill=ink)
y+=int(550*pw/393)+50
d.text((40,y),'Wear states (library standard: new, worn, dirty, damaged, wrecked). Two baked so far:',font=fH,fill=ink); y+=36
a=Image.open('pixel/ships/brask_landed_col.png').convert('RGBA'); b=Image.open('pixel/ships/brask_wreck_col.png').convert('RGBA')
for i,(im,t) in enumerate([(a,'Brask, worn (landed, ramp down)'),(b,'Brask, wrecked (crash site)')]):
    im2=im.resize((im.width*2//3,im.height*2//3),Image.NEAREST)
    x=40+i*620; S.paste(im2,(x,y),im2); d.text((x,y+410),t,font=fS,fill=ink)
y+=450
PPM=14.0
d.text((40,y),'True scale (14 px per metre): captain 1.8 m beside the props; the Brask (58 m) at the same scale',font=fH,fill=ink); y+=40
lib=json.load(open('pixel/atlas/pieces.json')); ships=json.load(open('pixel/ships/ships.json'))
atl={}
def piece(id):
    p=lib['pieces'].get(id) or ships.get(id)
    a=p['atlas']
    src=lib['atlases'][a]['col'].replace('res://','') if a in lib['atlases'] else f'pixel/ships/{a}_col.png'
    if src not in atl: atl[src]=Image.open(src).convert('RGBA')
    r=p['rect']; im=atl[src].crop((r[0],r[1],r[0]+r[2],r[1]+r[3]))
    k=p['m_per_px']*PPM
    return im.resize((max(1,int(im.width*k)),max(1,int(im.height*k))),Image.NEAREST), p
items=[]
cap=Image.open('people/captain/idle_8_c.png').convert('RGBA').crop((0,0,62,145)); k=PPM/80.0
items.append((cap.resize((max(1,int(62*k)),int(145*k)),Image.NEAREST),132*k,'captain'))
for id in ['lamp_post','crate','saguaro','acacia','spruce','boulder_a']:
    im,p=piece(id); items.append((im,p['anchor'][1]*p['m_per_px']*PPM,id.replace('_',' ')))
top=max(ay for _,ay,_ in items)
base=y+int(top)+10
x=60
for im,ay,t in items:
    S.paste(im,(x,int(base-ay)),im); d.text((x,base+12),t,font=fS,fill=dim); x+=max(im.width,70)+30
d.line((40,base,x,base),fill=(90,88,84),width=1)
im,p=piece('brask_landed')
bx=x+40; by=y
S.paste(im,(bx,by),im); d.text((bx,by+im.height+6),'Brask 58 m (landed picture)',font=fS,fill=dim)
y=max(base+40,by+im.height+30)
d.text((40,y),'Rules: game colours only; no outlines; pixel size 2 px close, 3 normal, 4 high; shadows from height maps (sun, lamps, flashlight);',font=fS,fill=dim); y+=24
d.text((40,y),'everything at true scale (door 2.2 m, storey 3 m, Brask 58 m); every new piece joins the library with height + normal + tags.',font=fS,fill=dim); y+=40
S=S.crop((0,0,W,y)); S.save('/mnt/project-files/human-citizen/pixel-pivot/style-guide-v1.png'); print(S.size)
