"""Brask hull change (Grigor 12-31): no raised airlock/collar on the roof; docking port flush in the starboard side beside the cargo hold; flat roof hatch over the lift for spacewalks.
import a2, hull15; hull15.patch(a2)   (model: starboard = -y; ship frame, before the 2.4 m lift)"""
import math
DX=-5.8; DY=8.6; DZ=3.65            # centre of the port on the skin
def patch(a2,extend=0.0):
    import bpy
    orig=a2.body
    def body(P):
        objs=orig(P); out=[]
        for o in objs:
            if o.name.startswith(('A_lockhump','collar')): bpy.data.objects.remove(o,do_unlink=True)
            else: out.append(o)
        before=set(bpy.data.objects)
        # the fuel bay's line runs on forward: same outer face, same chamfers
        a2.chamfer_box("A_fuelbayD",-7.45,-4.15,-6.0,-DY,2.25,5.05,P['paint'],0.3)
        n=20; e=DY+.03
        for i in range(n):
            a,b=2*math.pi*i/n,2*math.pi*(i+1)/n
            a2.beam(f"DOCK_ring{i}",(DX+1.12*math.cos(a),-e,DZ+1.12*math.sin(a)),(DX+1.12*math.cos(b),-e,DZ+1.12*math.sin(b)),.12,.2,P['steel'],.02)
        for i in range(4):
            a=math.pi/4+i*math.pi/2; a2.box(f"DOCK_latch{i}",(DX+1.12*math.cos(a),-e-.04,DZ+1.12*math.sin(a)),(.26,.1,.26),P['orange'],.02)
        a2._cyl("DOCK_door",(DX,-DY-.0,DZ),(0,1,0),1.0,.06,P['dark'],28)
        a2.box("DOCK_leaf",(DX,-DY-.04,DZ),(1.1,.06,1.75),P['orange'],.05)
        a2.box("DOCK_glass",(DX,-DY-.08,DZ+.45),(.4,.04,.4),P['dark'],.02)
        # telescoping docking tunnel: five sections, 2.4 m long, 0.4 m overlap, nested in the docking room when stowed. reach 0..10 m
        k=0; y=DY-.35; left=extend
        while left>.05:
            a=min(2.0,left); r=1.06-.045*k
            a2._cyl(f"DOCK_seg{k}",(DX,-(y+a/2+.2),DZ),(0,1,0),r,a+.4,P['paint' if k%2 else 'steel'],24)
            a2._cyl(f"DOCK_lip{k}",(DX,-(y+a+.36),DZ),(0,1,0),r+.07,.16,P['dark'],24)
            if a>1.2:
                for q in(-1,1): a2.box(f"DOCK_win{k}{q}",(DX+q*r*.72,-(y+a/2+.35),DZ+r*.72),(.24,.75,.24),P['dark'],.03)
            y+=a; left-=a; k+=1
        if extend>.05:
            y=DY+extend
            for i in range(n):
                a,b=2*math.pi*i/n,2*math.pi*(i+1)/n
                a2.beam(f"DOCK_tip{i}",(DX+1.08*math.cos(a),-y,DZ+1.08*math.sin(a)),(DX+1.08*math.cos(b),-y,DZ+1.08*math.sin(b)),.22,.3,P['orange'],.03)
            a2._cyl("DOCK_seal",(DX,-(y+.12),DZ),(0,1,0),1.02,.12,P['dark'],24)
        # flat roof hatch over the lift (the roof falls .1 per metre here)
        a2.beam("DOCK_roofhatch",(15.7,0,9.36),(17.3,0,9.2),1.6,.1,P['steel'],.03); a2.beam("DOCK_rooflatch",(15.95,0,9.42),(16.1,0,9.405),.5,.08,P['orange'],.02)
        bpy.context.view_layer.update()
        return out+[o for o in bpy.data.objects if o not in before]
    a2.body=body
