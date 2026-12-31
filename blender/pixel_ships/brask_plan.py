"""The Brask's rooms, planned from the hull inward (Grigor 12-30/31: the cockpit matches the outside, service passages behind
panels, med bay by the hold, lift from the ground to the roof, docking port in the right side). Ship metres: x stern -> nose,
y left(-) -> right(+), her two floors at 2.4 and 5.4. Everything about her inside is made from this: pictures, walls, doors,
what can be walked on (brask_decks.py). python3 brask_plan.py checks it: rooms inside the hull, doors on walls, no dead ends.
"""
import json,os
from shapely.geometry import Polygon,Point,box
from shapely.ops import unary_union
HERE=os.path.dirname(os.path.abspath(__file__))
H=json.load(open(HERE+'/brask_hull_slices.json'));XS=H['x']
def hw(z,x,k='core'):
    i=min(max(int((x-XS[0])/.25),0),len(XS)-2);t=(x-XS[i])/.25;a=H[z][k];return max(a[i]*(1-t)+a[i+1]*t,.02)
def fr(a,b,s=.25):
    n=max(1,round((b-a)/s));return [a+(b-a)*i/n for i in range(n+1)]
def band(x0,x1,lo,hi): return Polygon([(x,lo(x)) for x in fr(x0,x1)]+[(x,hi(x)) for x in reversed(fr(x0,x1))])
# big parts: the power plant comes apart into sections that go along the corridor on a sled, like the fabricator
C=lambda v:(lambda x:v)
IU=lambda x:hw('5.4',x)-.30        # inside of the hull at the upper floor
IM=lambda x:hw('2.4',x)-.25        # ... at the main floor (narrow: the hull leans in below)
IA=lambda x:hw('3.0',x)-.30        # avionics floor is 0.6 m higher
W=.9                               # service passage
neg=lambda f:(lambda x:-f(x))
sub=lambda f,d:(lambda x:f(x)-d)
R={}
def r(id,deck,name,kind,poly): R[id]=dict(deck=deck,name=name,kind=kind,p=poly)
# ---- upper deck
r('cat','up','Catwalks over the hold','corr',box(-23,-6.7,-12,6.7).difference(box(-21.6,-4.4,-13.2,4.4)))
r('galley','up','Galley + mess','room',box(-12,-2.3,-2,6.4))
r('grow','up','Grow room','room',box(-2,-2.3,1.2,5.75))
r('crew','up','Crew quarters','room',band(1.2,9,C(-2.3),sub(IU,W+.1)))
r('cap','up',"Captain's quarters",'room',band(9,14,C(-2.3),sub(IU,W+.1)))
r('corrU','up','','corr',box(-12,-3.5,14,-2.3))
r('survey','up','Drone + survey bay','room',box(-12,-8.3,1.2,-3.5))
r('wash','up','Washroom','room',band(1.2,5,neg(sub(IU,W+.1)),C(-3.5)))
r('trunkU','up','','corr',band(5,6.4,neg(sub(IU,W+.1)),C(-3.5)))
r('arms','up','Armoury','room',band(6.4,10.4,neg(sub(IU,W+.1)),C(-3.5)))
r('alcove','up','Lockers','corr',band(10.4,14,neg(sub(IU,W+.1)),C(-3.5)))
r('lobby','up','Lift lobby','room',band(14,19,neg(sub(IU,W+.1)),sub(IU,W+.1)))
r('svcS','up','','svc',unary_union([box(-12.9,6.9,1.2,8.3),box(0,5.85,1.2,6.95),band(1.2,19,sub(IU,W),IU)]))
r('svcP','up','','svc',band(1.2,19,neg(IU),neg(sub(IU,W))))
CX=24.2                            # consoles' service crawl ends where the glass begins
r('fd','up','Flight deck','room',unary_union([band(19,CX,neg(sub(IU,.75)),sub(IU,.75)),band(CX,27.4,neg(sub(IU,.1)),sub(IU,.1))]))
r('fdS','up','','svc',band(19,CX,sub(IU,.7),IU)); r('fdP','up','','svc',band(19,CX,neg(IU),neg(sub(IU,.7))))
# ---- main deck
r('ramp','main','Ramp','corr',box(-28.7,-4.2,-22,4.2))
r('hold','main','Cargo hold','room',box(-22,-5.3,-4.5,5.3))
r('fuelP','main','Fuel','svc',box(-14.4,-8.2,-7.8,-6.4)); r('fuelS','main','Fuel','svc',box(-14.4,6.4,-7.8,8.2))
r('dock','main','Docking','room',box(-7.2,5.4,-4.45,8.35))
r('corrM','main','','corr',box(-4.5,-2.9,14.2,-1.7))
r('store','main','General stores','room',band(-4.5,5,neg(IM),C(-2.9)))
r('trunkM','main','','corr',band(5,6.4,neg(IM),C(-2.9)))
r('svcMP','main','','svc',band(6.4,14.2,neg(IM),lambda x:min(-2.95,-IM(x)+W)))
r('svcMC','main','','svc',band(-4.5,7.6,lambda x:-(hw('3.5',x)-.3),neg(sub(IM,-.05))))  # crawl, 0.8 m up, where the hull leans out
r('svcMS','main','','svc',band(-4.5,14.2,sub(IM,W),IM))
for id,n,a,b in (('med','Med bay',-4.5,2.3),('shop','Workshop + fabricator',2.3,7),('power','Power room',7,11.2),('life','Life support',11.2,14.2)):
    r(id,'main',n,'room',band(a,b,C(-1.7),sub(IM,W+.1)))
r('prep','main','Prep room','room',band(14.2,19.8,neg(IM),IM))
r('av','main','Avionics','room',band(19.8,24.4,neg(IA),IA))
r('nose','main','','svc',band(24.4,25.1,neg(IA),IA))
# ways through: a, b, (x, y), kind  d door / h service hatch / l ladder or lift
D=[('cat','corrU',(-12,-2.9),'d'),('corrU','galley',(-3.3,-2.3),'d'),('corrU','grow',(-.4,-2.3),'d'),('corrU','crew',(7.6,-2.3),'d'),('corrU','cap',(10.2,-2.3),'d'),
 ('corrU','survey',(-9,-3.5),'d'),('corrU','wash',(3.2,-3.5),'d'),('corrU','trunkU',(5.7,-3.5),'d'),('corrU','arms',(8.4,-3.5),'d'),('corrU','alcove',(12.2,-3.5),'d'),
 ('corrU','lobby',(14,-2.9),'d'),('cap','lobby',(14,.95),'d'),('lobby','fd',(19,0),'d'),('galley','grow',(-2,.95),'h'),('grow','crew',(1.2,.95),'h'),('crew','cap',(9,.95),'h'),
 ('cat','svcS',(-12.45,6.8),'h'),('galley','svcS',(-9,6.65),'h'),('grow','svcS',(.6,5.8),'h'),('crew','svcS',(8.4,5.3),'h'),('lobby','svcS',(16.6,4.25),'h'),
 ('survey','svcP',(1.2,-6.3),'h'),('wash','svcP',(3.4,-5.83),'h'),('trunkU','svcP',(5.7,-5.7),'h'),('arms','svcP',(9.6,-5.2),'h'),('lobby','svcP',(16.6,-4.25),'h'),('svcS','fdS',(19,4.4),'h'),('svcP','fdP',(19,-4.4),'h'),
 ('fd','fdS',(20.4,4.0),'h'),('fd','fdP',(20.4,-4.0),'h'),
 ('ramp','hold',(-22,0),'d'),('hold','corrM',(-4.5,-2.3),'d'),('hold','store',(-4.5,-4.2),'d'),('hold','med',(-4.5,1.4),'d'),('hold','svcMS',(-4.5,4.85),'h'),
 ('store','svcMC',(0,-5.28),'h'),('svcMC','svcMP',(7,-4.85),'h'),('hold','dock',(-5.8,5.35),'d'),('dock','svcMS',(-4.45,5.25),'h'),('hold','fuelP',(-11,-5.9),'h'),('hold','fuelS',(-11,5.9),'h'),('corrM','store',(2.5,-2.9),'d'),('corrM','trunkM',(5.7,-2.9),'d'),
 ('corrM','med',(-.4,-1.7),'d'),('corrM','shop',(4.6,-1.7),'d'),('corrM','power',(9,-1.7),'d'),('corrM','life',(12.7,-1.7),'d'),('corrM','prep',(14.2,-2.3),'d'),
 ('med','svcMS',(1.4,4.35),'h'),('shop','svcMS',(4.8,4.15),'h'),('power','svcMS',(8.4,3.7),'h'),('life','svcMS',(12.4,3.2),'h'),('svcMS','prep',(14.2,3.4),'h'),('svcMP','prep',(14.2,-3.4),'h'),
 ('trunkM','svcMP',(6.4,-4.4),'h'),('prep','av',(19.8,0),'d'),('av','nose',(24.4,0),'h')]
V=[('cat','hold',(-15,-4.9),'stairs'),('trunkM','trunkU',(5.7,-4.1),'ladder'),('prep','lobby',(16.5,0),'lift'),('av','fd',(21.2,-1.8),'ladder'),('svcMS','svcS',(3.0,5.0),'ladder')]
F=[]
def check():
    bad=0
    hullU=unary_union([band(-23.4,28.6,neg(lambda x:hw('5.4',x)),lambda x:hw('5.4',x)),band(-13,1.3,neg(lambda x:hw('6.5',x,'all')),lambda x:hw('6.5',x,'all'))])
    hullM=unary_union([band(-22,19.9,neg(lambda x:hw('2.4',x)),lambda x:hw('2.4',x)),band(-14.5,-7.7,neg(lambda x:hw('3.0',x,'all')),lambda x:hw('3.0',x,'all')),band(19.7,26.6,neg(lambda x:hw('3.0',x)),lambda x:hw('3.0',x)),box(-29,-4.3,-21.9,4.3),box(-7.45,5,-4.15,8.6)])
    for k,v in R.items():
        h=hullU if v['deck']=='up' else hullM
        if k=='svcMC': h=band(-5,8,lambda x:-hw('3.5',x),C(0))
        o=v['p'].difference(h.buffer(.02)).area
        if o>.05: bad+=1;print('OUTSIDE THE HULL',k,round(o,2),[round(c,1) for c in v['p'].difference(h).bounds])
    ks=list(R)
    for i,a in enumerate(ks):
        for b in ks[i+1:]:
            if R[a]['deck']==R[b]['deck'] and R[a]['p'].intersection(R[b]['p']).area>.06 and {a,b}!={'ramp','hold'}: bad+=1;print('OVERLAP',a,b,round(R[a]['p'].intersection(R[b]['p']).area,2))
    for a,b,p,t in D:
        for q in (a,b):
            d=R[q]['p'].distance(Point(p))
            if d>.62 if 'fuel' in a+b else d>.27: bad+=1;print('DOOR OFF ITS WALL',a,b,q,round(d,2))
    G={k:set() for k in R}
    for e in D+V: G[e[0]].add(e[1]);G[e[1]].add(e[0])
    def reach(skip=None):
        s={'ramp'};st=['ramp']
        while st:
            for n in G[st.pop()]:
                if n not in s and n!=skip: s.add(n);st.append(n)
        return s
    for k in R:
        if k not in reach(): bad+=1;print('NO WAY IN',k)
    one=[R[k]['name'] or k for k in R if len(G[k])<2 and R[k]['kind']=='room']
    svc={k for k in R if R[k]['kind']=='svc'}
    back=[k for k in R if R[k]['kind']=='room' and not any(R[k]['p'].distance(R[s]['p'])<.65 and R[s]['deck']==R[k]['deck'] for s in svc)]
    for k in('svcS','svcP','svcMS','svcMP','svcMC','fdS','fdP'):
        q=R[k]['p'];
        w=.6
        if q.buffer(-w/2+.01).is_empty or q.buffer(-w/2+.01).geom_type!='Polygon': bad+=1;print('PINCHED under .6 m',k)
    print('problems',bad,'| rooms with one way out:',one,'| rooms with no passage behind:',back)
    print('service passage length m',round(sum(R[k]['p'].area/(.7 if 'fd' in k else .9) for k in('svcP','svcMS','svcMP','svcMC','fdS','fdP'))+ (R['svcS']['p'].area-19.7)/.9+14.1,0))
if __name__=='__main__': check()
