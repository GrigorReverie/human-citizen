"""Brask props kit batch 4: structure, emergency, repair panels (one per ship system).
Run: blender -b -P props.py -- <part> <outdir> [res] [samples]"""
import sys, os, math, bpy
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path: sys.path.insert(0, HERE)
from parts3 import *          # hull_bay, wy, wd, BACK, PROF, lit_strip, rr_panel, + parts/klib helpers
from parts2 import mug, ration

# system colours (muted in-world versions of the layout page colours)
SYSC = dict(power='#c9922e', coolant='#4fa6b8', fuel='#b5473a', hydraulics='#5d9a64', air='#d8d4c6', data='#7d6aa8', water='#3f6fa8')
SYSN = dict(power='Power', coolant='Coolant', fuel='Fuel', hydraulics='Hydraulics', air='Air', data='Data', water='Water')

def sm(k): return M('sys_' + k, SYSC[k], .5, .05, .15)

def rot_about(o, pivot, rz):
    """Rotate an object about a vertical axis through pivot (x, y)."""
    bpy.context.view_layer.update()
    R = Matrix.Rotation(math.radians(rz), 4, 'Z')
    p = Vector((pivot[0], pivot[1], 0))
    o.matrix_world = Matrix.Translation(p) @ R @ Matrix.Translation(-p) @ o.matrix_world
    return o

def grp(fn):
    """Run fn() and return the new objects it made."""
    before = set(bpy.data.objects); fn(); return [o for o in bpy.data.objects if o not in before]

def lined_wall(m, x0, x1, H=2.5, y=0., t=.1, holes=(), frames=True):
    """Flat ship lining wall (same language as the galley): olive band to 0.9, cream panels, trims at 0.9 / 2.02,
    I-beam frames every 1.5 m. The wall face is at y - t/2 (room side = -y). holes: (xa, xb, za, zb) cut out."""
    W = x1 - x0; cx = (x0 + x1) / 2
    def piece(mat, z0, z1):
        o = box(W, t, z1 - z0, (cx, y, (z0 + z1) / 2), mat, bevel=.004)
        for (xa, xb, za, zb) in holes:
            if zb > z0 and za < z1:
                c = box(xb - xa, t + .2, zb - za, ((xa + xb) / 2, y, (za + zb) / 2), None, bevel=0); cut(o, c)
        return o
    piece(m['olive'], 0, .9); piece(m['panel'], .9, 2.02); piece(m['panel'], 2.02, H)
    for z in (.9, 2.02):
        segs = [(x0, x1)]
        for (xa, xb, za, zb) in holes:
            if za < z < zb:
                segs = [s for a, b in segs for s in ((a, min(b, xa)), (max(a, xb), b)) if s[1] - s[0] > .02]
        for a, b in segs: box(b - a, .03, .03, ((a + b) / 2, y - t / 2 - .015, z), m['frame_dk'], bevel=.004)
    if frames:
        xs = [x0 + .02]; k = 1
        while x0 + 1.5 * k < x1 - .2: xs.append(x0 + 1.5 * k); k += 1
        xs.append(x1 - .02)
        for x in xs:
            if any(xa - .05 < x < xb + .05 for (xa, xb, za, zb) in holes): continue
            box(.08, .06, H, (x, y - t / 2 - .03, H / 2), m['frame'], bevel=.004)
    box(W, t + .06, .05, (cx, y - .03, H - .025), m['frame'], bevel=.004)
    return W

def deck(m, x0, x1, y0, y1, z=0., th=.06, hole=None):
    """Deck plate slab with optional rectangular hole (xa, xb, ya, yb)."""
    o = box(x1 - x0, y1 - y0, th, ((x0 + x1) / 2, (y0 + y1) / 2, z - th / 2), m['frame_dk'], bevel=.004)
    if hole:
        xa, xb, ya, yb = hole
        c = box(xb - xa, yb - ya, th + .2, ((xa + xb) / 2, (ya + yb) / 2, z), None, bevel=0); cut(o, c)
    # plate seams
    x = x0 + .75
    while x < x1 - .1:
        if not (hole and hole[0] - .02 < x < hole[1] + .02): box(.012, y1 - y0, .004, (x, (y0 + y1) / 2, z + .001), m['dark'], bevel=0)
        x += .75
    return o

def status_lamp(m, x, y, z, mat=None, axis='y'):
    box(.08, .03, .05, (x, y, z), m['frame_dk'], bevel=.006)
    box(.05, .01, .025, (x, y - .016, z), mat or m['scr_g'], bevel=0)

def wheel(m, c, r=.12, mat=None, rot=(90, 0, 0), spokes=3):
    torus(r, .014, c, mat or m['steel'], rot, 28, 8)
    for a in range(spokes):
        o = box(2 * r, .012, .016, c, mat or m['steel'], bevel=.002)
        o.rotation_euler = (math.radians(rot[0]), math.radians(a * 180 / spokes), math.radians(rot[2]))
    cyl(.03, .05, c, m['frame_dk'], rot, 12)

def noground(meta):
    meta['noground'] = True; return meta

# ============================================================ STRUCTURE
def pdoor(m, open_=False):
    W, H = 3.2, 2.6
    OW, OH, SILL = 1.1, 2.05, .12
    zc = SILL + OH / 2
    lined_wall(m, -W / 2, W / 2, H, 0, .16, holes=[(-OW / 2 - .02, OW / 2 + .02, SILL - .01, SILL + OH)])
    # heavy collar around the opening, both faces
    for yy in (-.1, .1):
        fr = poly_prism(rr(OW + .34, OH + .3, .34), .08, m['frame'], (0, yy, zc), bevel=.012)
        cut(fr, poly_prism(rr(OW, OH, .26), .4, None, (0, yy, zc), bevel=0))
    seal = poly_prism(rr(OW + .06, OH + .06, .28), .05, m['rubber'], (0, -.15, zc), bevel=.006)
    cut(seal, poly_prism(rr(OW - .02, OH - .02, .25), .4, None, (0, -.15, zc), bevel=0))
    # bolt ring
    for i in range(22):
        a = 2 * math.pi * i / 22; px = math.cos(a) * (OW / 2 + .1); pz = zc + math.sin(a) * (OH / 2 + .09)
        px = max(-OW / 2 - .1, min(OW / 2 + .1, px)); pz = max(zc - OH / 2 - .08, min(zc + OH / 2 + .08, pz))
        cyl(.014, .012, (px, -.145, pz), m['steel'], (90, 0, 0), 8, 0)
    # sill plate (low, it is a corridor)
    box(OW + .4, .5, .05, (0, 0, SILL - .025), m['frame'], bevel=.006)
    # actuator housing above + manual crank box beside
    box(OW + 1.0, .2, .22, (.4, -.22, SILL + OH + .32), m['bluegrey'], bevel=.02)
    for k in range(5): box(.12, .01, .1, (-.05 + k * .2, -.325, SILL + OH + .32), m['frame_dk'], bevel=.003)
    status_lamp(m, -OW / 2 - .3, -.17, SILL + OH + .15, m['scr_g'] if open_ else m['scr_a'])
    box(.26, .08, .36, (OW / 2 + .42, -.16, 1.2), m['frame_dk'], bevel=.01)
    box(.2, .01, .12, (OW / 2 + .42, -.205, 1.28), m['scr_g'] if open_ else m['scr_a'], bevel=0)
    wheel(m, (OW / 2 + .42, -.24, 1.08), .07)
    lx = 0 if not open_ else OW - .08     # leaf slides into the wall pocket toward +x
    leaf = poly_prism(rr(OW + .02, OH + .02, .25), .07, m['bluegrey'], (lx, -.03, zc), bevel=.012)
    if open_:
        cut(leaf, box(1.2, .3, OH + .2, (lx + .6 - OW / 2 + .03 + .02, -.03, zc), None, bevel=0))  # only the lip shows
    else:
        cyl(.13, .02, (0, -.075, zc + .45), m['frame'], (90, 0, 0), 28, .004)
        cyl(.1, .01, (0, -.088, zc + .45), m['glass'], (90, 0, 0), 28, 0)
        for z in (zc - .1, zc + .1): box(.08, .02, .3, (-OW / 2 + .14, -.075, z), m['frame_dk'], bevel=.008)
        box(OW - .2, .012, .02, (0, -.07, zc - .55), m['frame_dk'], bevel=.003)
        box(.22, .006, .06, (0, -.07, zc + .2), m['cream'], bevel=0)
    return dict(fig=(2.2, -.8), desc='Pressure door, ' + ('open' if open_ else 'shut'),
                size='opening 1.1 x 2.05 m, top 2.17 m, slides into the wall')

def p_pdoor(m): return pdoor(m, False)
def p_pdoor_open(m): return pdoor(m, True)

def p_cabindoor(m):
    W, H = 2.6, 2.5; OW, OH = .9, 2.1
    lined_wall(m, -W / 2, W / 2, H, 0, .1, holes=[(-OW / 2, OW / 2, .02, OH + .02)])
    fr = poly_prism(rr(OW + .14, OH + .1, .08), .14, m['frame'], (0, -.01, OH / 2 + .03), bevel=.008)
    cut(fr, poly_prism(rr(OW, OH, .06), .4, None, (0, 0, OH / 2 + .03), bevel=0))
    box(OW, .5, .3, (0, .3, OH / 2), m['dark'], bevel=0)            # dark cabin behind
    box(OW + .2, 1.0, .02, (0, .55, .0), m['frame_dk'], bevel=0)
    leaf = poly_prism(rr(OW, OH - .02, .05), .045, m['panel'], (.45, .0, OH / 2 + .03), bevel=.008)   # half open
    box(.03, .03, .4, (.45 - OW / 2 + .06, -.04, 1.05), m['frame_dk'], bevel=.006)
    box(.2, .006, .07, (.45, -.025, 1.62), m['cream'], bevel=0)
    status_lamp(m, -OW / 2 - .16, -.08, 1.45, m['scr_g'])
    box(.12, .03, .1, (-OW / 2 - .16, -.07, 1.25), m['frame_dk'], bevel=.008)
    return dict(fig=(1.7, -.7), desc='Cabin door, sliding (half open)', size='0.9 x 2.1 m, no sill')

def p_porthole(m):
    hull_bay(m, 1.5)
    z = 1.45; y = wy(z); R = .24
    ring = cyl(R + .09, .1, (0, y - .02, z), m['frame'], (90, 0, 0), 40, .01)
    cut(ring, cyl(R, .4, (0, y, z), None, (90, 0, 0), 40, 0))
    torus(R + .02, .02, (0, y - .075, z), m['rubber'], (90, 0, 0), 40, 8)
    sky = M('sky', '#a9c3d6', .1, 0, 0)
    cyl(R, .01, (0, y - .045, z), sky, (90, 0, 0), 40, 0)
    box(.12, .004, .3, (-.07, y - .052, z + .02), M('glint', '#e6eef2', .05, 0, 0), (0, 35, 0), bevel=0)
    for i in range(12):
        a = 2 * math.pi * i / 12
        cyl(.013, .014, (math.cos(a) * (R + .055), y - .075, z + math.sin(a) * (R + .055)), m['steel'], (90, 0, 0), 8, 0)
    # armoured shutter swung up on its hinge
    sh = cyl(R + .06, .03, (0, 0, 0), m['bluegrey'], (90, 0, 0), 40, .006)
    sh.location = (0, y - .12 - R, z + R + .1); sh.rotation_euler = (math.radians(-12), 0, 0)
    box(.3, .06, .05, (0, y - .09, z + R + .1), m['frame_dk'], bevel=.008)
    box(.06, .1, .03, (R + .18, y - .08, z - .1), m['steel'], bevel=.006)   # shutter lever
    lit_strip(m, -.6, .6, 1.95)
    return dict(fig=(1.25, -.8), desc='Porthole with armoured shutter (open)', size='0.48 m glass, centre at 1.45 m')

def p_deckhatch(m):
    S = 2.4; HX = (-.45, .45, -.45, .45)
    deck(m, -S / 2, S / 2, -S / 2, S / 2, 0, .08, HX)
    blk = box(S, S, 1.0, (0, 0, -.58), m['inside'], bevel=.004); cut(blk, box(.9, .9, 1.4, (0, 0, -.3), None, bevel=0))
    box(.9, .9, .02, (0, 0, -1.07), m['dark'], bevel=0)
    for k in range(4):
        box(.44, .03, .03, (0, .38, -.25 - k * .26), m['steel'], bevel=.004)
    for x in (-.24, .24): box(.04, .06, 1.0, (x, .4, -.55), m['frame'], bevel=.004)
    # raised coaming + lid standing open on its hinge
    co = box(1.02, 1.02, .1, (0, 0, .05), m['frame'], bevel=.01); cut(co, box(.9, .9, .4, (0, 0, .05), None, bevel=0))
    lid = poly_prism(rr(.96, .96, .12), .06, m['bluegrey'], (0, 0, 0), bevel=.01)
    lid.rotation_euler = (math.radians(-12), 0, 0); lid.location = (0, .56, .56)
    wheel(m, (0, .49, .56), .13, None, (78, 0, 0))
    for x in (-.4, .4): box(.1, .1, .08, (x, .52, .1), m['frame_dk'], bevel=.01)
    status_lamp(m, .62, .58, .08, m['scr_g'])
    return noground(dict(fig=(1.3, -1.0), desc='Deck hatch with ladder below (open)', size='0.9 m opening, lid 0.96 m'))

def p_laddertrunk(m):
    """Ladder trunk cut open on the room side: two lined walls, ladder from this deck through the hatch in the deck above."""
    H = 3.0
    deck(m, -.8, .9, -.9, .7, 0, .06)
    lined_wall(m, -.8, .9, H, .75, .1, frames=False)
    side = grp(lambda: lined_wall(m, -.85, .75, H, 0, .1, frames=False))
    for o in side: rot_about(o, (0, 0), 90)
    for o in side: o.location.x -= .85
    # upper deck stub resting on both walls, hatch hole over the ladder
    up = box(1.7, 1.6, .1, (.05, -.1, H + .05), m['frame_dk'], bevel=.006)
    cut(up, box(.8, .8, .4, (.05, .25, H), None, bevel=0))
    co = box(.92, .92, .08, (.05, .25, H + .14), m['frame'], bevel=.01); cut(co, box(.8, .8, .4, (.05, .25, H + .1), None, bevel=0))
    lid = poly_prism(rr(.86, .86, .1), .06, m['bluegrey'], (.05, .72, H + .62), (-6, 0, 0), bevel=.01)
    wheel(m, (.05, .67, H + .62), .11, None, (84, 0, 0))
    # ladder on stand-offs from the back wall, up through the hatch
    yl = .42
    for x in (-.19, .29):
        box(.05, .05, H + .9, (x, yl, (H + .9) / 2), m['frame'], bevel=.006)
        for z in (.5, 1.6, 2.6): box(.04, .26, .04, (x, yl + .15, z), m['frame_dk'])
    for k in range(13): cyl(.017, .46, (.05, yl, .3 + k * .28), m['steel'], (0, 90, 0), 12, .002)
    status_lamp(m, .55, .66, 2.4, m['scr_g'])
    box(.3, .006, .08, (.05, .69, 1.95), m['cream'], bevel=0)
    return dict(fig=(1.4, -1.1), desc='Ladder trunk (cut open): ladder + deck hatch above', size='0.5 m ladder, 0.8 m hatch, deck to deck 3.0 m')

def p_floorplate(m):
    X0, X1, Y0, Y1 = -1.2, 1.2, -.9, .9; hole = (-.3, .4, -.5, .5)
    deck(m, X0, X1, Y0, Y1, 0, .05, hole)
    blk = box(X1 - X0, Y1 - Y0, .55, ((X0 + X1) / 2, 0, -.325), m['inside'], bevel=.004)
    cut(blk, box(hole[1] - hole[0], hole[3] - hole[2], .9, ((hole[0] + hole[1]) / 2, 0, -.2), None, bevel=0))
    box(.7, 1.0, .02, (.05, 0, -.57), m['dark'], bevel=0)
    # runs in the void
    tube([(-.3, -.35, -.38), (.4, -.35, -.38)], .05, m['copper'], 0)
    tube([(-.3, -.15, -.42), (.4, -.15, -.42)], .04, sm('coolant'), 0)
    for i, c in enumerate((m['c1'], m['c2'], m['c3'], m['c5'])): tube([(-.3, .1 + i * .07, -.47), (.4, .12 + i * .07, -.46)], .022, c, 0)
    box(.16, .12, .1, (.05, .38, -.45), m['frame_dk'], bevel=.008); box(.06, .01, .03, (.05, .315, -.43), m['scr_a'], bevel=0)
    # the lifted plate leaning on its neighbour, with its lift handles
    p = box(.7, 1.0, .04, (0, 0, 0), m['frame_dk'], bevel=.004); p.rotation_euler = (0, math.radians(-62), 0); p.location = (.72, 0, .32)
    for yy in (-.3, .3): box(.1, .03, .02, (.72 + .02, yy, .34), m['steel'], (0, -62, 0), bevel=.004)
    box(.1, .02, .006, (-.6, .4, .001), m['cream'], bevel=0)
    return noground(dict(fig=(1.5, -.5), desc='Lift-out floor plate (open, void below)', size='0.7 x 1.0 m plate, 0.5 m void'))

def p_stairs(m):
    objs = grp(lambda: _stairs(m))
    for o in objs: rot_about(o, (0, 0), 180)
    return dict(fig=(2.3, -.9), desc='Ship stairs, 52° (one deck)', size='0.8 m wide, rise 2.95 m over 2.3 m')

def _stairs(m):
    H, Wd = 2.95, .8; ang = math.radians(52); run = H / math.tan(ang); n = 11
    for s in (-1, 1):
        o = box(math.hypot(run, H) + .1, .05, .22, (0, 0, 0), m['frame'], bevel=.006)
        o.rotation_euler = (0, -ang, 0); o.location = (run / 2 - run / 2, s * (Wd / 2 + .025), H / 2)
        rail = tube([(-run / 2 - .1, s * (Wd / 2 + .06), .95), (run / 2 + .05, s * (Wd / 2 + .06), H + .95), (run / 2 + .45, s * (Wd / 2 + .06), H + .95)], .02, m['steel'], 0)
        for k in range(4):
            t = (k + .5) / 4; x = -run / 2 + run * t; z = H * t
            box(.03, .03, .95, (x, s * (Wd / 2 + .06), z + .5), m['steel'], bevel=.004)
    for k in range(n):
        t = (k + 1) / (n + 1); x = -run / 2 + run * t; z = H * t
        tr = box(.24, Wd, .035, (x, 0, z), m['frame_dk'], bevel=.004)
        for j in range(6): box(.01, Wd - .04, .01, (x - .1 + j * .04, 0, z + .02), m['steel'], bevel=0)
        box(.03, Wd, .02, (x + .11, 0, z + .02), m['ochre'], bevel=.002)   # worn nosing
    box(1.2, Wd + .6, .1, (run / 2 + .6, 0, H - .05), m['frame_dk'], bevel=.006)   # deck edge above
    box(1.2, .08, .25, (run / 2 + .6, Wd / 2 + .3, H - .2), m['frame'], bevel=.006)
    for yy in (-Wd / 2 - .25, Wd / 2 + .25): box(.14, .14, H - .1, (run / 2 + 1.1, yy, (H - .1) / 2), m['frame'], bevel=.01)   # deck pillars
    box(.25, Wd + .1, .02, (-run / 2 - .05, 0, .01), m['frame_dk'], bevel=.004)

def p_vent(m):
    hull_bay(m, 1.5)
    z = 2.05; y = wy(z)
    rr_panel(m, .6, .3, 0, z, m['frame'], .05, .06)
    for k in range(6): box(.5, .012, .03, (0, y - .055, z - .1 + k * .04), m['frame_dk'], (-25, 0, 0), bevel=.003)
    box(.06, .03, .03, (.33, y - .06, z), m['steel'], bevel=.006)
    z2 = .22; y2 = wy(z2)
    rr_panel(m, .7, .22, -.2, z2, m['frame_dk'], .03, .04)
    for k in range(10): box(.012, .01, .16, (-.5 + .06 + k * .06, y2 - .035, z2), m['dark'], bevel=0)
    box(.08, .006, .04, (.25, y2 - .03, z2 + .05), m['cream'], bevel=0)
    return dict(fig=(1.25, -.7), desc='Air vents: supply louvre + floor return', size='supply 0.6 x 0.3 m, return 0.7 x 0.22 m')

def p_piperun(m):
    hull_bay(m, 3.0, mid_rib=True)
    specs = [(.35, .06, 'coolant'), (.55, .05, 'water'), (.72, .035, 'hydraulics')]
    for z, r, k in specs:
        y = wy(z) - r - .06
        tube([(-1.55, y, z), (1.55, y, z)], r, m['frame'] if k != 'coolant' else m['steel'], 0)
        for x in (-1.1, .35, 1.3): cyl(r + .008, .06, (x, y, z), sm(k), (0, 90, 0), 16, .002)   # system bands
        for x in (-1.5, 0, 1.5): box(.04, .1, 2 * r + .04, (x, y + .04, z), m['frame_dk'], bevel=.004)   # clamps at the ribs
    y = wy(.35) - .12
    cyl(.09, .12, (-.5, y, .35), m['frame_dk'], (0, 90, 0), 20, .01)                       # valve body
    cyl(.025, .18, (-.5, y - .02, .48), m['steel'], None, 10)
    wheel(m, (-.5, y - .02, .58), .1, m['red'], (0, 0, 0))
    cyl(.06, .03, (.7, y - .07, .43), m['steel'], (90, 0, 0), 20, .004); cyl(.05, .005, (.7, y - .087, .43), m['cream'], (90, 0, 0), 20, 0)
    box(.004, .002, .04, (.7, y - .092, .44), m['dark'], (0, 25, 0), bevel=0)
    cyl(.015, .08, (.7, y - .03, .4), m['steel'], (90, 0, 0), 8)
    cyl(.02, .1, (1.0, wy(.55) - .1, .47), m['frame'], None, 10); box(.06, .02, .015, (1.0, wy(.55) - .12, .42), m['red'], bevel=.003)  # drain tap
    for x, k in ((-1.0, 'coolant'), (.1, 'water'), (1.2, 'hydraulics')):
        z = [s[0] for s in specs if s[2] == k][0]
        box(.14, .006, .035, (x, wy(z) - [s[1] for s in specs if s[2] == k][0] * 2 - .065, z + .0), m['cream'], bevel=0)
    return dict(fig=(2.0, -.8), desc='Low pipe run with valve, gauge, drain', size='3 m bay, pipes 0.07-0.12 m')

def p_datanode(m):
    hull_bay(m, 1.5)
    z = 1.15; y = wy(z)
    rr_panel(m, .42, .5, 0, z, m['frame_dk'], .14, .04)
    box(.36, .02, .44, (0, y - .13, z), m['inside'], bevel=0)
    for k in range(4):
        box(.3, .03, .06, (0, y - .14, z + .16 - k * .1), m['c5'], bevel=.004)
        for j in range(6): box(.02, .01, .015, (-.11 + j * .045, y - .16, z + .17 - k * .1), m['steel'], bevel=0)
        cyl(.007, .01, (.13, y - .16, z + .16 - k * .1), m['scr_g'] if k != 2 else m['scr_a'], (90, 0, 0), 8, 0)
    lid = poly_prism(rr(.42, .5, .04), .02, m['frame_dk'], (0, 0, 0), bevel=.004)
    lid.location = (.21 + .0, y - .14 - .25 + .0, z); lid.rotation_euler = (0, 0, math.radians(-75)); lid.location = (.21 + .06, y - .14 - .24, z)
    for i, c in enumerate((m['c2'], m['c4'], m['c3'], m['c1'])):
        tube([(-.12 + i * .08, y - .1, z - .25), (-.12 + i * .08, y - .08, z - .5), (-.3 + i * .05, wy(.4) - .04, .4), (-.75, wy(.35) - .05, .35)], .012, c, 8)
    for i in range(4): cyl(.02, .04, (-.12 + i * .08, y - .1, z - .26), m['steel'], None, 10)
    box(.1, .006, .04, (-.1, y - .145, z + .27), sm('data'), bevel=0)
    return dict(fig=(1.25, -.7), desc='Data junction box (lid open)', size='0.42 x 0.5 x 0.14 m at 1.15 m')

# ============================================================ EMERGENCY
EMO = '#b8582a'
def emlocker(m, open_):
    hull_bay(m, 1.5)
    z0, z1 = .3, 1.85; zc = (z0 + z1) / 2; Hh = z1 - z0; y = wy(1.0)
    em = M('emorange', EMO, .5, .05, .25)
    body = box(.74, .32, Hh, (0, y - .16, zc), m['frame_dk'], bevel=.01)
    cut(body, box(.66, .3, Hh - .08, (0, y - .2, zc), None, bevel=0))
    box(.66, .02, Hh - .08, (0, y - .02, zc), m['inside'], bevel=0)
    for z in (.75, 1.2, 1.55): box(.64, .26, .015, (0, y - .15, z), m['steel'], bevel=0)
    # contents
    sph(.11, (-.15, y - .14, 1.66), m['ochre'], 1, 1, 1.1); cyl(.08, .01, (-.15, y - .245, 1.66), m['glass'], (90, 0, 0), 20, 0)   # rescue hood
    sph(.11, (.15, y - .14, 1.66), m['ochre'], 1, 1, 1.1); cyl(.08, .01, (.15, y - .245, 1.66), m['glass'], (90, 0, 0), 20, 0)
    cyl(.07, .4, (-.2, y - .15, 1.42), m['yellow'], None, 20, .01); cyl(.03, .06, (-.2, y - .15, 1.64), m['steel'], None, 10)  # O2 bottle (top shelf back)
    box(.26, .16, .2, (.12, y - .16, 1.31), m['c4'], bevel=.02); box(.1, .01, .03, (.12, y - .245, 1.34), m['white'], bevel=0)  # first aid
    cyl(.06, .3, (-.18, y - .15, .92), m['red'], None, 20, .008); cyl(.02, .05, (-.18, y - .15, 1.09), m['dark'], None, 10)  # foam patch
    cyl(.035, .2, (.04, y - .16, .87), m['frame_dk'], (0, 90, 0), 14, .006); cyl(.03, .01, (.145, y - .16, .87), m['lamp'], (0, 90, 0), 14, 0)   # torch
    for k in range(4): torus(.1, .012, (.2, y - .16, .78 + k * .022), m['ochre'], None, 24, 6)   # rescue line
    box(.5, .2, .3, (0, y - .16, .48), m['canvas'], bevel=.03); box(.3, .01, .05, (0, y - .265, .52), m['cream'], bevel=0)  # fire blanket bag
    # door
    hng = (-.37, y - .33)
    def door():
        d = box(.74, .04, Hh, (0, y - .34, zc), em, bevel=.01)
        cut(d, box(.4, .2, .5, (-.05, y - .34, 1.45), None, bevel=0))
        box(.42, .01, .52, (-.05, y - .34, 1.45), m['glass'], bevel=0)
        box(.04, .05, .3, (.3, y - .37, 1.05), m['frame_dk'], bevel=.006)
        box(.18, .006, .12, (-.05, y - .362, .7), m['cream'], bevel=0)
        box(.08, .006, .1, (-.05, y - .365, .72), em, bevel=0)
        box(.03, .02, .04, (.3, y - .39, .92), m['red'], bevel=.004)   # seal tag
    objs = grp(door)
    if open_:
        for o in objs: rot_about(o, hng, -105)
    status_lamp(m, .5, wy(1.95) - .03, 1.95, m['scr_g'])
    lit_strip(m, -.6, .6, 2.05)
    return dict(fig=(1.25, -.8), desc='Emergency locker, ' + ('open' if open_ else 'shut'),
                size='0.74 x 0.32 x 1.55 m: 2 rescue hoods, O2, first aid, foam patch, torch, line, fire blanket')

def p_emlocker(m): return emlocker(m, False)
def p_emlocker_open(m): return emlocker(m, True)

def p_suppress(m):
    hull_bay(m, 1.5)
    y = wy(.8) - .16
    cyl(.13, .95, (-.3, y, .62), m['red'], None, 28, .012)
    sph(.13, (-.3, y, 1.1), m['red'], 1, 1, .6)
    cyl(.04, .1, (-.3, y, 1.22), m['steel'], None, 12); box(.08, .05, .05, (-.3, y, 1.28), m['frame_dk'], bevel=.008)
    cyl(.012, .015, (-.3, y - .045, 1.28), m['cream'], (90, 0, 0), 10, 0)
    for z in (.35, .95): box(.34, .05, .04, (-.3, y + .12, z), m['frame_dk'], bevel=.006)
    tube([(-.3, y, 1.31), (-.3, y + .02, 1.7), (-.1, wy(2.0) - .12, 2.0), (.3, wy(2.25) - .12, 2.25)], .016, m['steel'], 8)
    cyl(.04, .06, (.3, wy(2.25) - .14, 2.2), m['frame'], None, 14); sph(.025, (.3, wy(2.25) - .14, 2.16), m['steel'])
    cyl(.05, .03, (.0, wy(2.3) - .1, 2.3), m['cream'], None, 16, .004)   # heat sensor
    box(.12, .006, .08, (-.3, y - .13, .8), m['cream'], bevel=0)
    return dict(fig=(1.25, -.8), desc='Auto fire suppression: bottle + nozzle + heat sensor', size='bottle 0.26 m x 1.1 m')

def p_firstaid(m):
    hull_bay(m, 1.5)
    z = 1.35; y = wy(z)
    rr_panel(m, .4, .32, -.15, z, m['white'], .12, .05)
    box(.1, .01, .03, (-.15, y - .126, z + .02), m['c4'], bevel=0); box(.03, .01, .1, (-.15, y - .126, z + .02), m['c4'], bevel=0)
    box(.08, .02, .03, (-.15, y - .13, z - .12), m['frame_dk'], bevel=.004)
    cyl(.035, .18, (.2, wy(1.3) - .05, 1.3), M('eyewash', '#7fb2c4', .2, 0, .05), None, 16, .006)
    cyl(.02, .04, (.2, wy(1.3) - .05, 1.41), m['white'], None, 10)
    box(.12, .05, .04, (.2, wy(1.2) - .03, 1.2), m['frame_dk'], bevel=.006)
    return dict(fig=(1.25, -.8), desc='First-aid wall kit + eye wash', size='0.4 x 0.32 x 0.12 m at 1.35 m')

def p_rescuesuit(m):
    hull_bay(m, 1.5)
    z0, z1 = .2, 2.0; zc = (z0 + z1) / 2; y = wy(1.0)
    body = box(.62, .3, z1 - z0, (0, y - .15, zc), m['frame_dk'], bevel=.01)
    cut(body, box(.54, .3, z1 - z0 - .08, (0, y - .2, zc), None, bevel=0))
    box(.54, .02, z1 - z0 - .08, (0, y - .02, zc), m['inside'], bevel=0)
    em = M('emorange', EMO, .5, .05, .25)
    sph(.15, (0, y - .12, 1.74), em, 1, .8, 1.0); cyl(.1, .01, (0, y - .24, 1.74), m['glass'], (90, 0, 0), 20, 0)
    sph(.18, (0, y - .12, 1.3), em, 1.1, .55, 1.4)
    for s in (-1, 1): cyl(.05, .6, (s * .17, y - .12, 1.2), em, (0, s * 6, 0), 12); cyl(.06, .75, (s * .08, y - .12, .62), em, None, 12)
    box(.28, .1, .2, (0, y - .17, .99), m['frame_dk'], bevel=.02)
    for zz in (1.5, .9): box(.56, .015, .05, (0, y - .29, zz), m['canvas'], bevel=.004); box(.05, .025, .06, (.2, y - .3, zz), m['steel'], bevel=.005)
    box(.3, .006, .08, (0, y - .32, 1.95), m['cream'], bevel=0)
    box(.04, .03, .2, (.25, y - .33, 1.1), m['red'], bevel=.004)
    return dict(fig=(1.25, -.8), desc='Rescue suit case (pull to open)', size='0.62 x 0.3 x 1.8 m, one-size soft suit')

# ============================================================ REPAIR PANELS (one per system)
def repair_panel(m, k):
    hull_bay(m, 1.5)
    z = .95; y = wy(z); S = .62
    hs = poly_prism(rr(S + .1, S + .1, .06), .26, m['frame_dk'], (0, y - .13, z), bevel=.01)   # service box on the lining
    cut(hs, poly_prism(rr(S - .02, S - .02, .05), .26, None, (0, y - .17, z), bevel=0))
    box(S - .04, .02, S - .04, (0, y - .03, z), m['inside'], bevel=0)
    fr = poly_prism(rr(S + .1, S + .1, .06), .03, m['frame'], (0, y - .265, z), bevel=.006)
    cut(fr, poly_prism(rr(S - .02, S - .02, .05), .2, None, (0, y - .265, z), bevel=0))
    D = y - .13   # insert depth line: contents sit between the back plate and the open front
    if k == 'power':
        box(.5, .02, .05, (0, D + .08, z + .2), m['copper'], bevel=.003)
        for j in range(6):
            box(.06, .1, .12, (-.2 + j * .08, D + .05, z + .05), m['c5'], bevel=.008)
            box(.02, .03, .04, (-.2 + j * .08, D - .02, z + .07 + (.03 if j == 3 else 0)), m['red'] if j == 3 else m['cream'], bevel=.003)
        for i, c in enumerate((m['c1'], m['c5'], m['c3'])): tube([(-.2 + i * .1, D + .06, z - .01), (-.2 + i * .1, D + .02, z - .2), (-.2 + i * .1, D + .1, z - .3)], .012, c, 6)
        for j in range(3): cyl(.012, .02, (.15 + j * .05, D + .0, z - .15), m['red'] if j == 0 else m['dark'], (90, 0, 0), 10, 0)
    elif k == 'coolant':
        for zz in (z + .14, z - .14): tube([(-.32, D + .1, zz), (.32, D + .1, zz)], .035, m['steel'], 0); cyl(.04, .05, (-.15, D + .1, zz), sm(k), (0, 90, 0), 16, .002)
        cyl(.06, .12, (.12, D + .08, z + .14), m['frame_dk'], (0, 90, 0), 16, .008); box(.14, .02, .025, (.12, D + .0, z + .2), m['c3'], (0, 30, 0), bevel=.004)
        cyl(.05, .02, (.05, D + .0, z), m['steel'], (90, 0, 0), 20, .004); cyl(.04, .005, (.05, D - .012, z), m['cream'], (90, 0, 0), 20, 0)
        cyl(.05, .2, (-.18, D + .08, z - .02), m['bluegrey'], None, 18, .008)
        box(.3, .12, .02, (.1, D + .1, z - .27), m['frame'], bevel=.003)
    elif k == 'fuel':
        tube([(-.32, D + .1, z + .05), (-.05, D + .1, z + .05), (.05, D + .05, z - .05), (.32, D + .1, z - .05)], .03, m['steel'], 8)
        cyl(.034, .05, (-.2, D + .1, z + .05), sm(k), (0, 90, 0), 16, .002)
        box(.09, .09, .09, (-.05, D + .1, z + .05), m['c3'], bevel=.01); box(.16, .02, .025, (-.05, D + .03, z + .1), m['red'], bevel=.004)
        box(.08, .06, .07, (.15, D + .08, z - .05), m['frame_dk'], bevel=.008); cyl(.01, .01, (.15, D + .045, z - .03), m['scr_g'], (90, 0, 0), 8, 0)
        tube([(.24, D + .08, z - .05), (.26, D + .0, z - .18), (.15, D + .05, z - .26)], .02, m['rubber'], 8)
        box(.06, .04, .05, (.15, D + .05, z - .26), m['steel'], bevel=.006)
    elif k == 'hydraulics':
        for zz, c in ((z + .18, m['steel']), (z + .06, m['frame'])):
            tube([(-.32, D + .1, zz), (.32, D + .1, zz)], .022, c, 0); cyl(.026, .04, (-.22, D + .1, zz), sm(k), (0, 90, 0), 16, .002)
        sph(.11, (.12, D + .09, z - .14), sm(k)); cyl(.03, .05, (.12, D + .09, z - .02), m['steel'], None, 10)
        cyl(.045, .02, (-.15, D + .02, z - .08), m['steel'], (90, 0, 0), 20, .004); cyl(.037, .005, (-.15, D + .009, z - .08), m['cream'], (90, 0, 0), 20, 0)
        cyl(.012, .1, (-.15, D + .07, z - .2), m['red'], (90, 0, 0), 8)
    elif k == 'air':
        cyl(.18, .1, (-.05, D + .12, z + .04), m['frame_dk'], (90, 0, 0), 32, .006)
        for j in range(5): box(.16, .01, .04, (-.05, D + .07, z + .04), m['steel'], (0, j * 36, 0), bevel=.002)
        cyl(.03, .03, (-.05, D + .06, z + .04), m['frame'], (90, 0, 0), 12)
        f = box(.12, .2, .44, (.2, D + .02, z), m['cream'], bevel=.008)
        for j in range(9): box(.13, .005, .01, (.2, D - .08, z - .18 + j * .045), m['frame'], bevel=0)
        box(.05, .03, .02, (.2, D - .09, z + .23), m['frame_dk'], bevel=.004)
        box(.2, .02, .03, (-.1, D + .0, z - .24), m['steel'], (0, -20, 0), bevel=.004)
    elif k == 'data':
        box(.44, .2, .34, (0, D + .1, z + .05), m['frame_dk'], bevel=.004)
        for j in range(5):
            box(.02, .18, .3, (-.16 + j * .08, D + .07, z + .05), m['c4'] if j != 2 else m['c5'], bevel=.002)
            box(.03, .02, .03, (-.16 + j * .08, D - .03, z + .17), m['steel'], bevel=.003)
            cyl(.006, .01, (-.16 + j * .08, D - .035, z - .05), m['scr_a'] if j == 2 else m['scr_g'], (90, 0, 0), 8, 0)
        for i, c in enumerate((m['c2'], m['c2'], m['c3'], m['c1'])):
            tube([(-.12 + i * .08, D - .02, z - .14), (-.1 + i * .07, D - .04, z - .22), (-.2 + i * .1, D + .1, z - .28)], .008, c, 6)
    elif k == 'water':
        tube([(-.32, D + .1, z + .15), (.32, D + .1, z + .15)], .03, m['steel'], 0); cyl(.034, .05, (-.22, D + .1, z + .15), sm(k), (0, 90, 0), 16, .002)
        cyl(.07, .26, (.05, D + .08, z - .02), M('clearblue', '#9cc3d4', .08, 0, .05), None, 24, .008); cyl(.075, .05, (.05, D + .08, z + .12), m['frame_dk'], None, 24, .006)
        tube([(.05, D + .08, z + .14), (.05, D + .1, z + .15)], .02, m['steel'], 0)
        box(.12, .02, .025, (-.15, D + .02, z + .15), m['c3'], (0, 0, 0), bevel=.004)
        box(.08, .06, .02, (.2, D + .08, z - .26), m['frame_dk'], bevel=.004); cyl(.008, .01, (.2, D + .045, z - .25), m['scr_g'], (90, 0, 0), 8, 0)
    # door, hinged on the left, swung open
    def door():
        yd = y - .3
        d = poly_prism(rr(S, S, .05), .03, m['panel'], (0, yd, z), bevel=.008)
        for dx in (-.25, .25):
            for dz in (-.25, .25): cyl(.016, .012, (dx, yd - .02, z + dz), m['steel'], (90, 0, 0), 10, .002)
        box(.22, .006, .07, (0, yd - .018, z + .14), m['cream'], bevel=0)
        box(.06, .007, .07, (-.08, yd - .02, z + .14), sm(k), bevel=0)
        box(.12, .012, .03, (.2, yd - .02, z), m['dark'], bevel=.003)
    for o in grp(door): rot_about(o, (-S / 2 - .04, y - .29), -112)
    status_lamp(m, .45, wy(1.35) - .02, 1.35, m['scr_a'])
    box(.06, .006, .03, (.45, wy(1.27) - .03, 1.27), sm(k), bevel=0)
    return dict(fig=(1.25, -.8), desc=f'Repair panel, {SYSN[k]} (open)', size='0.62 m square at 0.95 m, quarter-turn latches')

def _rp(k): return lambda m: repair_panel(m, k)

PARTS4 = dict(pdoor=p_pdoor, pdoor_open=p_pdoor_open, cabindoor=p_cabindoor, porthole=p_porthole, deckhatch=p_deckhatch,
              laddertrunk=p_laddertrunk, floorplate=p_floorplate, stairs=p_stairs, vent=p_vent, piperun=p_piperun, datanode=p_datanode,
              emlocker=p_emlocker, emlocker_open=p_emlocker_open, suppress=p_suppress, firstaid=p_firstaid, rescuesuit=p_rescuesuit,
              **{'panel_' + k: _rp(k) for k in SYSC})
