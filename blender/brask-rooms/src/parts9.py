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
    R = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(-ang * t), 4, 'X') @ Matrix.Translation(-piv)   # outward (+y)
    for o in objs: o.matrix_world = R @ o.matrix_world
    return objs

LEAF['b'] = leaf_bay; FRAME['b'] = O_bay_frame; SLIDE['b'] = False
WIDTH = dict(p=1.5, d=1.5, h=1.5, c=1.5, b=3.0)

# ------------------------------------------------------------ wide pressure hatch (2 frames, 2.6 m clear): two leaves part
# to each side. Used where a component has to come out on the hoist (power room <-> hold).
WIDE = dict(OW=2.6, OH=2.15)
def O_wide_frame(m):
    OW, OH = WIDE['OW'], WIDE['OH']
    for s in (-1, 1):
        x = s * (OW / 2 + .1)
        box(.2, .34, 2.4, (x, .1, 1.2), m['frame'], bevel=.01)
        for k in range(5):
            o = box(.2, .006, .08, (x, -.071, .35 + k * .36), m['orange'] if k % 2 == 0 else m['frame_dk'], bevel=0)
            o.rotation_euler = (0, math.radians(35 * s), 0)
    box(OW + .4, .34, 2.4 - OH, (0, .1, OH + (2.4 - OH) / 2), m['frame_dk'], bevel=.01)
    box(OW, .4, .03, (0, .1, .015), m['steel'], bevel=.003)
    box(.3, .006, .1, (OW / 2 - .3, -.073, 2.28), m['cream'], bevel=0)
    return dict(family='opening', insert='wide_hatch', clear=[OW, OH], state='frame', frames=2)

def leaf_wide(m, t, dirn=1):
    OW, OH = WIDE['OW'], WIDE['OH']; hw = OW / 2
    before = set(bpy.data.objects.keys())
    for s in (-1, 1):
        cx = s * hw / 2
        box(hw + .01, .07, OH, (cx, .1, OH / 2), m['bluegrey'], bevel=.008)
        for k in range(4): box(hw - .16, .012, .04, (cx, .062, .35 + k * .5), m['frame_dk'], bevel=.003)
        box(.05, .035, .5, (s * .1, .05, 1.1), m['orange'], bevel=.006)                       # pull at the meeting edge
    box(.4, .006, .12, (-hw / 2, .062, 1.6), m['cream'], bevel=0)
    objs = _new(before)
    for o in objs:
        s = 1 if o.location.x > 0 or (o.location.x == 0 and False) else -1
        o.location.x += s * t * (hw + .05)
    return objs

# ------------------------------------------------------------ cargo ramp (stern): 6.4 m wide, 2.6 m tall frame; the ramp
# plate is hinged at the sill and drops outward to the ground
RAMP = dict(OW=6.4, OH=2.6)
def O_ramp_frame(m):
    OW, OH = RAMP['OW'], RAMP['OH']
    for s in (-1, 1):
        x = s * (OW / 2 + .125)
        box(.25, .4, 3.0, (x, .12, 1.5), m['frame'], bevel=.012)
        for k in range(7):
            o = box(.25, .006, .09, (x, -.081, .3 + k * .36), m['orange'] if k % 2 == 0 else m['frame_dk'], bevel=0)
            o.rotation_euler = (0, math.radians(35 * s), 0)
        cyl(.07, .5, (s * (OW / 2 - .3), .2, .12), m['steel'], (0, 90, 0), 16, .004)           # hinge barrels
    box(OW + .5, .4, 3.0 - OH, (0, .12, OH + (3.0 - OH) / 2), m['frame_dk'], bevel=.012)
    box(OW, .45, .04, (0, .12, .02), m['steel'], bevel=.003)
    for s in (-1, 1): box(.5, .006, .14, (s * 2.2, -.081, 2.8), m['cream'], bevel=0)
    return dict(family='opening', insert='ramp', clear=[OW, OH], state='frame', frames=4)

def leaf_ramp(m, t, ang=104.):
    OW, OH = RAMP['OW'], RAMP['OH']
    before = set(bpy.data.objects.keys())
    box(OW - .04, .12, OH - .02, (0, .16, OH / 2), m['bluegrey'], bevel=.01)
    for k in range(7): box(OW - .3, .02, .05, (0, .09, .25 + k * .34), m['frame_dk'], bevel=.003)   # traction ribs
    for s in (-1, 1): box(.12, .03, OH - .3, (s * (OW / 2 - .2), .09, OH / 2), m['orange'], bevel=.006)
    box(.8, .006, .18, (0, .088, OH - .35), m['cream'], bevel=0)
    objs = _new(before)
    bpy.context.view_layer.update()
    piv = Vector((0, .2, .12))
    R = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(-ang * t), 4, 'X') @ Matrix.Translation(-piv)   # outward (+y)
    for o in objs: o.matrix_world = R @ o.matrix_world
    return objs

LEAF['w'] = leaf_wide; FRAME['w'] = O_wide_frame; SLIDE['w'] = False; WIDTH['w'] = 3.0
LEAF['r'] = leaf_ramp; FRAME['r'] = O_ramp_frame; SLIDE['r'] = False; WIDTH['r'] = 6.9

# ------------------------------------------------------------ flight deck glazing: hull lining module whose work band is
# glass (wraparound windows), deep sill, centre mullion. Same frame/lean as H_plain.
from parts7 import hull_shell, hull_rib, hull_head, hull_bolts, yl, ylean_deg, strip_yz, zs, SKIN
def H_window(m):
    z0, z1 = .95, 2.12
    c = box(W - .22, 2.0, z1 - z0, (0, .3, (z0 + z1) / 2), None, bevel=0)
    hull_shell(m, [c]); hull_rib(m); hull_head(m, lamp=True)
    Z = zs(z0, z1, 10)
    strip_yz([(yl(z) + .16, z) for z in Z], [(yl(z) + .175, z) for z in Z], m['glass'], -HW + .11, HW - .11, 0)
    for x in (-HW + .1, 0., HW - .1):
        strip_yz([(yl(z) - .02, z) for z in Z], [(yl(z) + .2, z) for z in Z], m['frame'], x - .035, x + .035, .003)
    box(W - .2, .26, .05, (0, .07, z0 - .02), m['frame_dk'], bevel=.006)                 # deep sill
    t = box(W - .2, .2, .04, (0, yl(z1) + .08, z1 + .01), m['frame_dk'], bevel=.004); t.rotation_euler = (math.radians(-ylean_deg(z1)), 0, 0)
    box(.2, .006, .05, (-.45, -.06, z0 - .1), m['cream'], bevel=0)
    return dict(family='hull', insert='window')
P.MODULES['H_window'] = H_window

# ------------------------------------------------------------ flight deck dash: chamfered console, 4 screens, throttle
# quadrants, glare shield. Free item, front faces -x (the pilots sit at lower x).
def dash(m, L=4.2):
    box(.55, L, .72, (.275, 0, .36), m['frame'], bevel=.01)
    top = box(.62, L, .08, (.27, 0, .86), m['frame_dk'], bevel=.008); top.rotation_euler = (0, math.radians(-28), 0)
    box(.25, L, .2, (.45, 0, .98), m['frame'], bevel=.008)
    for k, yy in enumerate((-1.45, -.5, .5, 1.45)):
        s = box(.36, .7, .012, (.25, yy, .915), m['scr_g'] if k % 3 == 0 else m['glass'], bevel=0); s.rotation_euler = (0, math.radians(-28), 0)
    box(.3, L - .2, .04, (.5, 0, 1.1), m['frame_dk'], bevel=.008)                         # glare shield
    for yy in (-.85, .85):
        box(.3, .18, .08, (-.1, yy, .72), m['frame_dk'], bevel=.008)
        box(.04, .04, .14, (-.12, yy, .82), m['orange'], bevel=.006)                       # throttle levers
    box(.006, .5, .06, (-.03, 0, .6), m['cream'], bevel=0)
    return dict(desc='Flight deck dash')
P.MODULES['K_dash'] = dash

# ------------------------------------------------------------ door life (round D): unlock motion, lock lamp, frame set
# Timing follows library-night night.py door_frames(): unlock (6 steps), open (9 eased), settle (.985, 1.004, 1),
# shut bounce (.014, 0, .004). Rooms render a reduced set of (s, t) frames; the page plays the night.py steps by
# snapping each step to the nearest rendered frame (seq_open / seq_close in info.doors).
EASE = lambda u: u * u * (3 - 2 * u)
def door_steps():
    sec = [i / 5 for i in range(6)]
    pri = [EASE(i / 9) for i in range(1, 10)]
    return ([('unlock', s, 0.0) for s in sec] + [('open', 1.0, t) for t in pri] +
            [('settle', 1.0, t) for t in (.985, 1.004, 1.0)] + [('shut', 1.0, t) for t in (.014, -.0, .004)])
FR_FAR = [(0., 0.), (.5, 0.), (1., 0.), (1., .03), (1., .1), (1., .25), (1., .5), (1., .75), (1., .9), (1., .97), (1., 1.)]
FR_CUT = [(0., 0.), (0., .03), (0., .1), (0., .25), (0., .5), (0., .75), (0., .9), (0., .97), (0., 1.)]

def _near(fr, s, t, cut):
    if cut: s = 0.
    if t > 1: t = 2 - t                       # 1.004 overshoot -> the settle frame below 1
    if t < 0: t = -t
    if .975 < t < 1: t = .97                  # settle step reads as the bounce frame
    return min(range(len(fr)), key=lambda i: abs(fr[i][1] - t) * 4 + abs(fr[i][0] - s))

def door_seqs(cut):
    fr = FR_CUT if cut else FR_FAR
    st = door_steps()
    op = [_near(fr, s, t, cut) for (ph, s, t) in st[:18]]
    # close: run the open steps back (t 1 -> 0, still unlocked), shut bounce, then relock (s 1 -> 0)
    back = [_near(fr, 1., t, cut) for (ph, s, t) in reversed(st[6:15])][1:] + [_near(fr, 1., 0., cut)]
    shut = [_near(fr, 1., .03, cut), _near(fr, 1., 0., cut), _near(fr, 1., 0., cut)]    # night.py .014/0/.004, shown on the .03 frame
    lock = [_near(fr, s, 0., cut) for (ph, s, t) in reversed(st[:6])]
    return fr, op, back + shut + lock

# lock lamp beside each far-wall door: same spots as night.py LAMP, plus the wide hatch and the ramp
LAMP = dict(p=(.82, -.17, 2.3), d=(.7, -.15, 2.25), h=(.72, -.17, 2.3), c=(.6, -.15, 1.5), b=(1.62, -.12, 2.0),
            w=(-.95, -.1, 2.28), r=(-1.5, -.11, 2.8))
def build_lamp(m, kind):
    x, y, z = LAMP[kind]
    box(.09, .1, .09, (x, y + .06, z), m['frame_dk'], bevel=.006)
    box(.055, .012, .055, (x, y, z), M('lock_lens', '#3d4441', .25, 0, 0), bevel=0)
    return dict()

def unlock(kind, objs, s):
    """Secondary motion on a leaf built at t = 0 (night.py rules): pressure-door dogs retract, cabin pull pressed,
    hatch wheel spins + dogs pull in, wide-hatch pulls pressed."""
    if s <= 0: return
    bpy.context.view_layer.update()
    zc = {'h': .2 + 1.0, 'c': .45 + .45}.get(kind)
    for o in objs:
        mat = o.data.materials[0].name if (o.type == 'MESH' and o.data.materials) else ''
        if kind == 'p' and mat.startswith('frame_dk') and abs(o.location.x - .39) < .02: o.location.x -= .06 * s
        if kind in 'dw' and mat.startswith('orange'): o.location.y += .012 * math.sin(math.pi * s) * (1 if kind == 'd' else -1)
        if kind in 'hc' and mat.startswith('orange'): o.rotation_euler.y += math.radians(270 * s)
        if kind in 'hc' and mat.startswith('steel'):
            v = Vector((o.location.x, 0, o.location.z - zc))
            if v.length > .1: o.location -= v.normalized() * .035 * s
    bpy.context.view_layer.update()

def motion(kind, objs, t, dirn=-1):
    """Main motion of a leaf built at t = 0 (same moves as the leaf builders)."""
    if t == 0: return
    bpy.context.view_layer.update()
    if kind == 'p':
        for o in objs: o.location.x += dirn * t * (1.1 + .1)
    elif kind == 'd':
        for o in objs: o.location.x += dirn * t * (.9 + .14)
    elif kind == 'w':
        hw = WIDE['OW'] / 2
        for o in objs: o.location.x += (1 if o.location.x > 0 else -1) * t * (hw + .05)
    else:
        if kind in 'hc': piv, ax, ang = Vector((-.45 - .06, -.1, 0)), 'Z', -100. * t     # swings INTO the room (round D: away showed the leaf above the wall)
        elif kind == 'b': piv, ax, ang = Vector((0, .14, 0)), 'X', -92. * t
        else: piv, ax, ang = Vector((0, .2, .12)), 'X', -104. * t
        R = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(ang), 4, ax) @ Matrix.Translation(-piv)
        for o in objs: o.matrix_world = R @ o.matrix_world
    bpy.context.view_layer.update()

def leaf_state(kind, m, s, t, dirn=-1):
    objs = LEAF[kind](m, 0., dirn) if SLIDE[kind] else LEAF[kind](m, 0.)
    unlock(kind, objs, s); motion(kind, objs, t, dirn)
    return objs

# ------------------------------------------------------------ polish parts
def K_shower(m):
    """Open shower stall against a wall (back at y 0, open toward -y): tray + drain, tiled back and dividers,
    head + valve, curtain on a rail pulled to one side. Reads from the camera instead of a white box."""
    W, D, H = .95, .95, 2.1
    tile = M('tile', '#dfe3df', .35, 0, .05)
    box(W, D, .08, (0, -D / 2, .04), m['frame_dk'], bevel=.01)
    box(W - .1, D - .1, .01, (0, -D / 2, .085), m['steel'], bevel=0)
    for k in range(6): box(.012, D - .3, .006, (-.25 + k * .1, -D / 2, .092), m['dark'], bevel=0)
    box(W, .04, H, (0, -.02, H / 2), tile, bevel=.006)
    for z in (.6, 1.2, 1.8): box(W - .04, .005, .006, (0, -.043, z), m['frame'], bevel=0)
    box(.04, D, H, (W / 2 - .02, -D / 2, H / 2), tile, bevel=.006)       # one divider (+x): the camera-side end stays open
    box(W, .03, .03, (0, -D + .02, H - .05), m['steel'], bevel=.004)                      # curtain rail
    cur = M('curtain', '#6c8c86', .95, 0, .2)
    for k in range(4): box(.06, .05, H - .35, (W / 2 - .1 - k * .07, -D + .03 + (k % 2) * .02, H / 2 + .1), cur, bevel=.02)
    cyl(.07, .03, (.2, -.12, 1.95), m['steel'], (60, 0, 0), 20, .004)
    tube([(.2, -.03, 2.05), (.2, -.1, 1.97)], .015, m['steel'], 0)
    box(.18, .04, .1, (-.2, -.06, 1.2), m['frame_dk'], bevel=.008)
    cyl(.02, .02, (-.25, -.085, 1.2), m['red'], (90, 0, 0), 10, 0); cyl(.02, .02, (-.15, -.085, 1.2), m['c2'], (90, 0, 0), 10, 0)
    box(.4, .04, .04, (.2, -.06, .2), m['frame_dk'], bevel=.004)
    return dict(desc='Open shower stall', size='0.95 x 0.95 x 2.1 m')
P.MODULES['K_shower'] = K_shower

def K_airhandler(m):
    """Props air handler with its duct carried up into the ceiling (clipped at the ceiling by the composer)."""
    import parts5 as P5
    r = P5.p_airhandler(m)
    tube([(0, .3, 2.2), (0, .3, 2.8)], .18, m['frame'], 0)
    torus(.21, .025, (0, .3, 2.36), m['frame_dk'], None, 32, 6)
    return r
P.MODULES['K_airhandler'] = K_airhandler

# ---------------------------------------------------------------- status beacon (wall strobe), reusable kit part (Grigor 2026-12-14):
# housing unlit in the render; the game / page lights its lens: red flash = evacuate or engineering emergency.
BEACON_Z = 2.25
def K_beacon(m):
    z = BEACON_Z
    box(.07, .32, .05, (0, .14, z), m['frame'], bevel=.004)                     # bracket arm back to the wall (reaches a leaning hull lining)
    box(.26, .03, .2, (0, .3, z), m['frame_dk'], bevel=.004)                    # wall plate (hidden in flat walls)
    box(.22, .1, .13, (0, -.02, z), m['frame_dk'], bevel=.008)                  # housing
    lens = M('beacon_lens', '#7c2b25', .2, 0, 0)
    cyl(.062, .08, (0, -.1, z), lens, (90, 0, 0), verts=20)   # lens (unlit)
    for zz in (z - .035, z + .035): box(.15, .012, .012, (0, -.15, zz), m['steel'], bevel=0)   # guard bars
    box(.22, .012, .03, (0, -.075, z - .09), m['orange'], bevel=.002)           # hazard strip
    return dict(family='beacon')
P.MODULES['K_beacon'] = K_beacon
