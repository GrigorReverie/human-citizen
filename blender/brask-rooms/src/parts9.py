"""Brask Heavy Works maker kit, batch 3: moving door leaves (open fraction t = 0 shut .. 1 open) + door frames without
leaves, crawl hatch, big side window (maker signature, 2 frames). Same local frame as kit 1: wall along x, room face y = 0
facing -y, floor z 0. A leaf builder returns its objects; the room composer tags them and renders them as overlay frames."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
for p in (HERE, os.path.join(HERE, '..', 'kit'), '/home/user/kit'):
    if os.path.isdir(p) and p not in sys.path: sys.path.insert(0, p)
import bpy
from mathutils import Vector, Matrix
from klib import *
from parts import cut
import parts7 as P
from parts7 import chamf, flat_shell, flat_head, FT, H, HW, W

def _new(before): return [o for o in bpy.data.objects if o.name not in before]

# ------------------------------------------------------------ pressure door (kit 1 O_pdoor geometry), slides into the wall
def leaf_pdoor(m, t, dirn=-1):
    OW, OH, S = 1.1, 2.05, .06; zc = S + OH / 2
    before = set(bpy.data.objects.keys())
    poly_prism(chamf(OW + .02, OH + .02, .17, 0, zc), .06, m['bluegrey'], (0, FT / 2, 0), bevel=.01)
    poly_prism(chamf(.26, .32, .05, 0, zc + .5), .02, m['frame'], (0, FT / 2 - .04, 0), bevel=.004)
    poly_prism(chamf(.2, .26, .04, 0, zc + .5), .02, m['glass'], (0, FT / 2 - .046, 0), bevel=0)
    for z in (zc - .12, zc + .12): box(.07, .03, .26, (OW / 2 - .16, FT / 2 - .05, z), m['frame_dk'], bevel=.008)
    box(OW - .25, .01, .02, (0, FT / 2 - .036, zc - .6), m['frame_dk'], bevel=.003)
    box(.24, .006, .07, (0, FT / 2 - .034, zc + .15), m['cream'], bevel=0)
    box(.16, .006, .03, (0, FT / 2 - .035, zc + .27), m['orange'], bevel=0)
    objs = _new(before)
    for o in objs: o.location.x += dirn * t * (OW + .1)
    return objs

def O_pdoor_frame(m):
    r = P.MODULES['O_pdoor_open'](m); r = dict(r); r['state'] = 'frame'; return r

# ------------------------------------------------------------ cabin door: light sliding leaf with a slot window
def leaf_cabin(m, t, dirn=-1):
    OW, OH = .9, 2.1
    before = set(bpy.data.objects.keys())
    lf = box(OW + .04, .04, OH + .02, (0, FT / 2, OH / 2), m['bluegrey'], bevel=.008)
    box(OW - .1, .006, .5, (0, FT / 2 - .022, .32), m['frame_dk'], bevel=.002)                # kick plate
    box(.1, .006, .7, (OW / 2 - .2, FT / 2 - .022, 1.45), m['frame'], bevel=.003)             # slot window frame
    box(.06, .006, .62, (OW / 2 - .2, FT / 2 - .025, 1.45), m['glass'], bevel=0)
    box(.04, .035, .3, (OW / 2 - .07, FT / 2 - .035, 1.05), m['orange'], bevel=.008)          # pull
    box(.2, .006, .06, (-.15, FT / 2 - .022, 1.62), m['cream'], bevel=0)                       # name card
    for side in (-1, 1): box(.05, .005, .05, (0, FT / 2 + side * .022, OH - .12), m['steel'], bevel=0)
    objs = _new(before)
    for o in objs: o.location.x += dirn * t * (OW + .14)
    return objs

def O_cabin_frame(m):
    return P.MODULES['O_cabin'](m)

# ------------------------------------------------------------ escape hatch: swing door, hinged left, opens into the room
HATCH = dict(OW=.9, OH=2.0, S=.2)
def O_hatch_frame(m):
    OW, OH, S = HATCH['OW'], HATCH['OH'], HATCH['S']; zc = S + OH / 2
    flat_shell(m, holes=[(-OW / 2 - .02, OW / 2 + .02, -.1, S + OH)])
    for yy in (-.045, FT + .045):
        fr = poly_prism(chamf(OW + .3, OH + .26, .22, 0, zc), .09, m['frame'], (0, yy, 0), bevel=.01)
        cut(fr, poly_prism(chamf(OW, OH, .15, 0, zc), .5, None, (0, yy, 0), bevel=0))
    box(OW + .3, FT + .2, S, (0, FT / 2, S / 2), m['frame'], bevel=.01)
    for z in (zc - .7, zc + .7): box(.06, .06, .18, (-OW / 2 - .06, -.1, z), m['frame_dk'], bevel=.008)
    box(.3, .006, .09, (.62, -.095, 1.6), m['cream'], bevel=0); box(.24, .004, .02, (.62, -.1, 1.6), m['red'], bevel=0)
    return dict(family='opening', insert='hatch_escape', clear=[OW, OH], sill=S, state='frame')

def leaf_hatch(m, t, ang=100.):
    OW, OH, S = HATCH['OW'], HATCH['OH'], HATCH['S']; zc = S + OH / 2
    before = set(bpy.data.objects.keys())
    poly_prism(chamf(OW + .06, OH + .06, .16, 0, zc), .07, m['bluegrey'], (0, -.12, 0), bevel=.01)
    poly_prism(chamf(OW - .12, OH - .12, .1, 0, zc), .01, m['frame'], (0, -.16, 0), bevel=.003)
    for (x, z) in ((OW / 2 + .02, zc + .6), (OW / 2 + .02, zc - .6), (0, zc + OH / 2 + .02), (0, zc - OH / 2 - .02)):
        box(.05, .04, .05, (x, -.17, z), m['steel'], bevel=.006)
    torus(.16, .016, (0, -.21, zc - .05), m['orange'], (90, 0, 0), 32, 8)
    for a in range(3):
        o = box(.32, .014, .018, (0, -.205, zc - .05), m['orange'], bevel=.002); o.rotation_euler = (0, math.radians(a * 60), 0)
    cyl(.035, .06, (0, -.18, zc - .05), m['frame_dk'], (90, 0, 0), 12, .003)
    box(.3, .006, .09, (0, -.166, zc + .55), m['cream'], bevel=0)
    box(.24, .004, .02, (0, -.17, zc + .55), m['red'], bevel=0)
    objs = _new(before)
    bpy.context.view_layer.update()
    piv = Vector((-OW / 2 - .06, -.1, 0))
    R = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(ang * t), 4, 'Z') @ Matrix.Translation(-piv)
    for o in objs: o.matrix_world = R @ o.matrix_world
    return objs

# ------------------------------------------------------------ crawl hatch (0.9 x 0.9, sill 0.45), swings up-left
def O_crawl_frame(m):
    OW, OH, S = .9, .9, .45; zc = S + OH / 2
    flat_shell(m, holes=[(-OW / 2, OW / 2, S, S + OH)])
    for yy in (-.045, FT + .045):
        fr = poly_prism(chamf(OW + .26, OH + .26, .2, 0, zc), .09, m['frame'], (0, yy, 0), bevel=.01)
        cut(fr, poly_prism(chamf(OW, OH, .15, 0, zc), .5, None, (0, yy, 0), bevel=0))
    for z in (zc - .3, zc + .3): box(.06, .06, .14, (-OW / 2 - .06, -.1, z), m['frame_dk'], bevel=.008)
    box(.05, .04, .05, (.55, -.07, S - .08), m['orange'], bevel=.006)
    return dict(family='opening', insert='hatch_crawl', clear=[OW, OH], sill=S, state='frame')

def leaf_crawl(m, t, ang=100.):
    OW, OH, S = .9, .9, .45; zc = S + OH / 2
    before = set(bpy.data.objects.keys())
    poly_prism(chamf(OW + .06, OH + .06, .16, 0, zc), .06, m['bluegrey'], (0, -.11, 0), bevel=.01)
    torus(.11, .014, (0, -.17, zc), m['orange'], (90, 0, 0), 28, 8)
    for a in range(2):
        o = box(.22, .012, .016, (0, -.165, zc), m['orange'], bevel=.002); o.rotation_euler = (0, math.radians(a * 90), 0)
    box(.26, .006, .06, (0, -.142, zc + .3), m['cream'], bevel=0)
    objs = _new(before)
    bpy.context.view_layer.update()
    piv = Vector((-OW / 2 - .06, -.1, 0))
    R = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(ang * t), 4, 'Z') @ Matrix.Translation(-piv)
    for o in objs: o.matrix_world = R @ o.matrix_world
    return objs

LEAF = dict(p=leaf_pdoor, d=leaf_cabin, h=leaf_hatch, c=leaf_crawl)
FRAME = dict(p=O_pdoor_frame, d=O_cabin_frame, h=O_hatch_frame, c=O_crawl_frame)
SLIDE = dict(p=True, d=True, h=False, c=False)

# ------------------------------------------------------------ survey bay outer door: 2 frames wide (3.0 m), 2.4 x 2.2 clear,
# drops outward on bottom hinges and becomes a platform for the descent line
BAY = dict(OW=2.4, OH=2.2)
def O_bay_frame(m):
    OW, OH = BAY['OW'], BAY['OH']
    for s in (-1, 1):
        x = s * (OW / 2 + .15)
        box(.3, .34, 2.4, (x, .1, 1.2), m['frame'], bevel=.01)
        for k in range(6):
            o = box(.3, .006, .08, (x, -.071, .3 + k * .32), m['orange'] if k % 2 == 0 else m['frame_dk'], bevel=0)
            o.rotation_euler = (0, math.radians(35 * s), 0)
        box(.06, .06, .3, (s * (OW / 2 + .02), -.09, .25), m['frame_dk'], bevel=.006)          # bottom hinge blocks
    box(OW + .6, .34, 2.4 - OH, (0, .1, OH + (2.4 - OH) / 2), m['frame_dk'], bevel=.01)          # head beam
    box(OW + .6, .36, .04, (0, .1, 2.42), m['frame_dk'], bevel=.003)
    box(OW, .4, .03, (0, .1, .015), m['steel'], bevel=.003)                                       # sill
    box(.12, .05, .2, (OW / 2 + .15, -.1, 1.3), m['orange'], bevel=.01)                            # release lever
    box(.36, .006, .12, (-OW / 2 - .15, -.073, 1.7), m['cream'], bevel=0)
    box(.3, .004, .03, (-OW / 2 - .15, -.077, 1.7), m['red'], bevel=0)
    return dict(family='opening', insert='bay_door', clear=[OW, OH], state='frame', frames=2)

def leaf_bay(m, t, ang=92.):
    OW, OH = BAY['OW'], BAY['OH']
    before = set(bpy.data.objects.keys())
    box(OW - .02, .08, OH - .02, (0, .1, OH / 2), m['bluegrey'], bevel=.01)
    for k in range(5): box(OW - .2, .015, .05, (0, .055, .3 + k * .4), m['frame_dk'], bevel=.003)   # stiffeners
    box(.5, .006, .14, (0, .055, 1.5), m['cream'], bevel=0)
    for s in (-1, 1): box(.04, .04, .9, (s * (OW / 2 - .2), .05, 1.1), m['orange'], bevel=.006)     # grab bars
    objs = _new(before)
    bpy.context.view_layer.update()
    piv = Vector((0, .14, 0))
    R = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(ang * t), 4, 'X') @ Matrix.Translation(-piv)
    for o in objs: o.matrix_world = R @ o.matrix_world
    return objs

LEAF['b'] = leaf_bay; FRAME['b'] = O_bay_frame; SLIDE['b'] = False
WIDTH = dict(p=1.5, d=1.5, h=1.5, c=1.5, b=3.0)
