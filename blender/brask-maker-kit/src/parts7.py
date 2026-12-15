"""Brask Heavy Works maker kit, batch 1: modular wall lining, openings, corners, floors.
Every module is built in one local frame, then turned and (for near walls) cut, and rendered with ONE fixed camera,
so sprites tile on the 1.5 m frame grid by their origin pixel alone.

Local frame (before the view turn): the wall runs along x from -0.75 to +0.75 (one frame), the room face is at y = 0
and faces -y (room at y < 0), floor at z = 0, clear height 2.4 m. Rib / pilaster sits on the left seam (x = -0.75).
Spec: brask-maker/STYLE.md."""
import sys, os, math, bpy, bmesh
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path: sys.path.insert(0, HERE)
from mathutils import Vector, Matrix
from klib import *
from parts import mats as base_mats, rr, cut

W = 1.5; HW = .75; H = 2.4; CUTZ = .95
SYSC = dict(PWR='#c9922e', CLN='#4fa6b8', FUE='#b5473a', HYD='#5d9a64', AIR='#d8d4c6', DAT='#7d6aa8', WTR='#3f6fa8')
SYSN = dict(PWR='Power', CLN='Coolant', FUE='Fuel', HYD='Hydraulics', AIR='Air', DAT='Data', WTR='Water')

def mats():
    m = base_mats()
    m['orange'] = M('orange', '#b8582a', .5, .05, .3)
    m['skin'] = M('skin', '#7d817c', .5, .45, .35)
    m['cutface'] = M('cutface', '#34373a', .8, 0, .05)
    m['patch'] = M('patch', '#cfc9b6', .55, .1, .3)      # yard patch: a slightly different cream
    m['gasket'] = M('gasket', '#242427', .8, 0, .05)
    for k, c in SYSC.items(): m['sys_' + k] = M('sys_' + k, c, .5, .05, .15)
    return m

# ------------------------------------------------------------ shapes
def chamf(w, h, c, cx=0., cz=0.):
    """Rectangle with 45 degree chamfered corners, outline in (x, z)."""
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - h / 2, cz + h / 2
    return [(x0 + c, z0), (x1 - c, z0), (x1, z0 + c), (x1, z1 - c), (x1 - c, z1), (x0 + c, z1), (x0, z1 - c), (x0, z0 + c)]

def obround(w, h): return rr(w, h, min(w, h) / 2 - .001, 6)

def bolts_row(x0, x1, z, y, m, pitch=.15, r=.008):
    n = int(round((x1 - x0) / pitch))
    for i in range(n + 1):
        cyl(r, .008, (x0 + i * pitch, y - .004, z), m['steel'], (90, 0, 0), 8, 0, r2=r * .6)

def latch(m, x, z, y, open_=False):
    """Quarter-turn latch: steel disc, slot flat = shut; slot upright + orange ring = open."""
    if open_: cyl(.03, .006, (x, y - .003, z), m['orange'], (90, 0, 0), 20, 0)
    cyl(.022, .01, (x, y - .008, z), m['steel'], (90, 0, 0), 20, .002)
    s = box(.032, .004, .006, (x, y - .014, z), m['gasket'], bevel=0)
    if open_: s.rotation_euler = (0, math.radians(90), 0)

# ------------------------------------------------------------ hull wall profile
def yl(z):
    """Hull lining: vertical to 1.4 m, then leans out (away from the room) to 0.3 m at the ceiling."""
    return 0. if z <= 1.4 else .3 * ((z - 1.4) / 1.0) ** 1.5

def ylean_deg(z):
    if z <= 1.4: return 0.
    d = .3 * 1.5 * ((z - 1.4) / 1.0) ** .5
    return math.degrees(math.atan(d))

def strip_yz(prof_in, prof_out, mat, x0=-HW, x1=HW, bevel=.003):
    """Solid strip between two (y, z) polylines (same length), swept along x."""
    pts = [(y, z) for y, z in prof_in] + [(y, z) for y, z in reversed(prof_out)]
    o = poly_prism(pts, x1 - x0, mat, ((x0 + x1) / 2, 0, 0), (0, 0, 90), bevel=bevel)
    return o

def zs(z0, z1, n=None):
    if n is None: n = 1 if z1 <= 1.4 else max(2, int((z1 - max(z0, 1.4)) / .1) + 1)
    return [z0 + (z1 - z0) * i / n for i in range(n + 1)]

def hull_band(z0, z1, mat, t=.04, off=0., x0=-HW, x1=HW):
    Z = zs(z0, z1)
    return strip_yz([(yl(z) + off, z) for z in Z], [(yl(z) + off + t, z) for z in Z], mat, x0, x1)

SKIN = .34          # lining face to hull skin

def hull_shell(m, holes=()):
    """Lining bands + skin + ribs + caps. holes: list of cutter objects (already hidden)."""
    parts = [hull_band(0, .9, m['olive']), hull_band(.9, 2.02, m['panel']), hull_band(2.02, H, m['frame_dk'])]
    skin = hull_band(0, H, m['skin'], t=.03, off=SKIN)
    inner = hull_band(0, H, m['inside'], t=.02, off=SKIN - .02)     # insulation face behind the lining
    cap = strip_yz([(yl(H), H), (yl(H) + SKIN + .03, H)], [(yl(H), H + .04), (yl(H) + SKIN + .03, H + .04)], m['frame_dk'])
    foot = box(W, SKIN + .03, .04, (0, (SKIN + .03) / 2, -.02), m['frame_dk'], bevel=0)
    for c in holes:
        for o in parts + [skin, inner]: cut(o, c)
    # rail at 0.9 + trim at 2.02 + seams
    box(W, .04, .05, (0, -.02, .9), m['frame'], bevel=.006)
    t = box(W, .025, .03, (0, yl(2.02) - .012, 2.02), m['frame_dk'], bevel=.004); t.rotation_euler = (math.radians(-ylean_deg(2.02)), 0, 0)
    return parts

def hull_rib(m, x=-HW):
    """Bare I-beam frame following the hull: web from 0.2 m proud of the lining back to the skin, obround slots."""
    Z = zs(0, H, 14)
    web = strip_yz([(yl(z) - .2, z) for z in Z], [(yl(z) + SKIN, z) for z in Z], m['frame'], x - .01, x + .01, .002)
    for zc in (.5, 1.15):
        c = poly_prism(obround(.1, .36), .1, None, (x, -.1, zc), (0, 0, 90), bevel=0); cut(web, c)
    strip_yz([(yl(z) - .2, z) for z in Z], [(yl(z) - .18, z) for z in Z], m['frame'], x - .07, x + .07, .003)
    # frame number plate at 1.7 on the flange
    p = box(.1, .006, .07, (x, yl(1.7) - .204, 1.7), m['steel'], bevel=.002); p.rotation_euler = (math.radians(-ylean_deg(1.7)), 0, 0)
    box(.07, .004, .012, (x, yl(1.7) - .208, 1.715), m['dark'], bevel=0).rotation_euler = p.rotation_euler
    # weld beads + flange bolts
    for z in (.15, .45, .75, 1.05, 1.35): cyl(.008, .006, (x, -.205, z), m['steel'], (90, 0, 0), 8, 0)

def hull_head(m, lamp=True):
    """Head band fittings: lamp housing (a fixture, not a strip) + location code plate."""
    z = 2.2; y = yl(z) - .045; a = math.radians(-ylean_deg(z))
    if lamp:
        h = poly_prism(chamf(.5, .09, .03), .08, m['frame_dk'], (.2, y, z), bevel=.004); h.rotation_euler = (a, 0, 0)
        l = box(.44, .012, .04, (.2, y - .044, z - .005), m['lamp'], bevel=0); l.rotation_euler = (a, 0, 0)
    p = box(.2, .006, .06, (-.4, yl(2.24) - .005, 2.24), m['cream'], bevel=.002); p.rotation_euler = (a, 0, 0)
    box(.14, .004, .014, (-.4, yl(2.24) - .009, 2.245), m['dark'], bevel=0).rotation_euler = (a, 0, 0)

def hull_bolts(m):
    bolts_row(-.675, .675, .95, 0, m)
    bolts_row(-.675, .675, .86, 0, m)
    box(.008, .004, 1.1, (0, -.001, 1.46), m['frame_dk'], bevel=0)      # centre seam (work band, vertical part)
    box(.008, .004, .86, (0, -.001, .44), m['frame_dk'], bevel=0)       # kick panel seam

# ------------------------------------------------------------ flat wall
FT = .1             # flat wall thickness, room face y = 0, back face y = FT

def flat_shell(m, holes=(), pil=True):
    """Bulkhead / partition: lining on both faces, rail + trim both faces, pilaster on the left seam both faces."""
    ps = [box(W, FT, .9, (0, FT / 2, .45), m['olive'], bevel=.003),
          box(W, FT, 1.12, (0, FT / 2, 1.46), m['panel'], bevel=.003),
          box(W, FT, .38, (0, FT / 2, 2.21), m['frame_dk'], bevel=.003)]
    box(W, FT + .02, .03, (0, FT / 2, H + .015), m['frame_dk'], bevel=.003)          # top cap
    for (xa, xb, za, zb) in holes:
        for o in ps:
            c = box(xb - xa, FT + .3, zb - za, ((xa + xb) / 2, FT / 2, (za + zb) / 2), None, bevel=0); cut(o, c)
    for yy, sgn in ((0, -1), (FT, 1)):
        for z, hgt, th, mat in ((.9, .05, .04, m['frame']), (2.02, .03, .025, m['frame_dk'])):
            segs = [(-HW, HW)]
            for (xa, xb, za, zb) in holes:
                if za < z < zb: segs = [s for a, b in segs for s in ((a, min(b, xa)), (max(a, xb), b)) if s[1] - s[0] > .02]
            for a, b in segs: box(b - a, th, hgt, ((a + b) / 2, yy + sgn * th / 2, z), mat, bevel=.004)
        if pil and not any(xa < -HW + .08 for (xa, xb, za, zb) in holes):
            poly_prism(chamf(.12, H, .02, -HW, H / 2), .05, m['frame'], (0, yy + sgn * .025, 0), bevel=.003)
    if pil:
        box(.08, .006, .06, (-HW, -.053, 1.7), m['steel'], bevel=.002)
        box(.055, .004, .012, (-HW, -.057, 1.715), m['dark'], bevel=0)
    return ps

def flat_bolts(m, holes=()):
    for z in (.95, 1.97):
        xs = [-.6 + i * .15 for i in range(9)]
        for x in xs:
            if any(xa - .03 < x < xb + .03 and za - .03 < z < zb + .03 for (xa, xb, za, zb) in holes): continue
            cyl(.008, .008, (x, -.004, z), m['steel'], (90, 0, 0), 8, 0, r2=.005)
    if not any(xa < 0 < xb for (xa, xb, za, zb) in holes):
        box(.008, .004, 1.1, (0, -.001, 1.46), m['frame_dk'], bevel=0)
        box(.008, .004, .86, (0, -.001, .44), m['frame_dk'], bevel=0)

def flat_head(m, lamp=True, x=.2):
    if lamp:
        poly_prism(chamf(.5, .09, .03), .08, m['frame_dk'], (x, -.04, 2.2), bevel=.004)
        box(.44, .012, .04, (x, -.084, 2.195), m['lamp'], bevel=0)
    box(.2, .006, .06, (-.4, -.003, 2.26), m['cream'], bevel=.002)
    box(.14, .004, .014, (-.4, -.007, 2.265), m['dark'], bevel=0)

# ------------------------------------------------------------ inserts (room face at y = yf)
def service_panel(m, sysk, yf=0., cx=0., cz=1.36, open_=False):
    """Proud service box: chamfered housing, cream door, system corner tab + code plate, 3 latches, orange pull."""
    w, h, d = .6, .72, .07
    poly_prism(chamf(w, h, .08, cx, cz), d, m['frame'], (0, yf - d / 2, 0), bevel=.006)
    sc_ = m['sys_' + sysk]
    if not open_:
        poly_prism(chamf(w - .04, h - .04, .065, cx, cz), .012, m['panel'], (0, yf - d - .006, 0), bevel=.004)
        x0, z1 = cx - (w - .04) / 2, cz + (h - .04) / 2
        poly_prism([(x0 + .02, z1 - .2), (x0 + .02, z1 - .065), (x0 + .065, z1 - .02), (x0 + .2, z1 - .02)], .006,
                   sc_, (0, yf - d - .014, 0), bevel=0)
        box(.16, .005, .05, (cx + .06, yf - d - .015, cz + .24), m['dark'], bevel=.001)
        box(.04, .005, .05, (cx - .04, yf - d - .016, cz + .24), sc_, bevel=0)
        for zz in (cz + .24, cz - .24): latch(m, cx + .22, zz, yf - d - .012, False)
        latch(m, cx - .22, cz - .24, yf - d - .012, False)
        box(.03, .03, .1, (cx + .262, yf - d - .02, cz), m['orange'], bevel=.006)      # finger pull
        for k in range(4): box(.24, .004, .012, (cx - .05, yf - d - .014, cz - .06 - k * .035), m['frame_dk'], bevel=0)
    else:
        box(w - .08, .02, h - .08, (cx, yf - .012, cz), m['inside'], bevel=0)
        door = poly_prism(chamf(w - .04, h - .04, .065, 0, 0), .012, m['panel'], (0, 0, 0), bevel=.004)
        door.location = (cx - (w - .04) / 2, yf - d - .006, cz)
        door.data.transform(Matrix.Translation(((w - .04) / 2, 0, 0)))
        door.rotation_euler = (0, 0, math.radians(-112))
        for zz in (cz + .2, cz - .2): latch(m, cx + .2, zz, yf - .03, True)
    return dict(sys=sysk)

def room_panel(m, yf=0., cx=0., cz=1.45):
    poly_prism(chamf(.44, .32, .04, cx, cz), .04, m['frame_dk'], (0, yf - .02, 0), bevel=.004)
    box(.36, .006, .22, (cx, yf - .043, cz + .02), m['scr_a'], bevel=0)
    for k, mt in enumerate(('scr_g', 'scr_g', 'scr_a')): box(.02, .006, .012, (cx - .15 + k * .035, yf - .043, cz - .125), m[mt], bevel=0)
    cyl(.016, .012, (cx + .15, yf - .046, cz - .125), m['orange'], (90, 0, 0), 12, .002)

def kick_vent(m, yf=0., cx=0., cz=.36):
    poly_prism(chamf(.62, .3, .04, cx, cz), .03, m['frame'], (0, yf - .015, 0), bevel=.004)
    for k in range(5):
        c = poly_prism(obround(.5, .028), .01, m['gasket'], (cx, yf - .031, cz - .1 + k * .05), bevel=0)
    for x in (cx - .27, cx + .27):
        for z in (cz - .11, cz + .11): cyl(.007, .006, (x, yf - .034, z), m['steel'], (90, 0, 0), 8, 0)

def head_vent(m, yf=0., cx=-.35, cz=2.2, a=0.):
    g = poly_prism(chamf(.42, .12, .03, 0, 0), .03, m['frame'], (cx, yf - .015, cz), bevel=.004); g.rotation_euler = (math.radians(a), 0, 0)
    for k in range(3):
        s = poly_prism(obround(.34, .018), .01, m['gasket'], (cx, yf - .031, cz - .03 + k * .03), bevel=0); s.rotation_euler = (math.radians(a), 0, 0)

def porthole(m, cz=1.36, R=.2):
    yf = 0.
    ring = cyl(R + .09, .08, (0, yf - .02, cz), m['frame'], (90, 0, 0), 40, .008)
    cut(ring, cyl(R, .3, (0, yf, cz), None, (90, 0, 0), 40, 0))
    cyl(R + .02, .02, (0, yf + .17, cz), m['glass'], (90, 0, 0), 40, 0)
    tun = cyl(R + .02, SKIN, (0, SKIN / 2, cz), m['frame_dk'], (90, 0, 0), 40, 0)
    cut(tun, cyl(R, SKIN + .1, (0, SKIN / 2, cz), None, (90, 0, 0), 40, 0))
    for i in range(12):
        a = 2 * math.pi * i / 12
        cyl(.011, .01, (math.cos(a) * (R + .055), yf - .064, cz + math.sin(a) * (R + .055)), m['steel'], (90, 0, 0), 8, 0)
    # storm shutter lever (orange: made for hands)
    box(.03, .03, .14, (R + .14, yf - .04, cz + .05), m['orange'], bevel=.006)
    return cyl(R + .005, 1.2, (0, .3, cz), None, (90, 0, 0), 40, 0)

def locker(m, cz=1.4):
    """Built-in crew locker on the hull lining: proud cabinet, vent slots, orange pull, label."""
    w, h, d = .62, .9, .14
    poly_prism(chamf(w, h, .05, 0, cz), d, m['frame'], (0, -d / 2 + .02, 0), bevel=.006)
    poly_prism(chamf(w - .05, h - .05, .04, 0, cz), .012, m['panel'], (0, -d + .014, 0), bevel=.004)
    for k in range(4): poly_prism(obround(.3, .018), .006, m['gasket'], (-.05, -d + .006, cz + .3 - k * .04), bevel=0)
    box(.025, .03, .22, (.23, -d - .005, cz - .05), m['orange'], bevel=.006)
    box(.16, .005, .05, (-.05, -d + .006, cz - .2), m['cream'], bevel=0)
    box(.12, .004, .012, (-.05, -d + .003, cz - .2), m['dark'], bevel=0)
    latch(m, .23, cz + .3, -d + .008)

# ------------------------------------------------------------ modules
def M_hull(kind, sysk=None):
    def f(m):
        holes = []
        if kind == 'porthole': holes.append(porthole(m))
        hull_shell(m, holes); hull_rib(m)
        hull_head(m, lamp=kind not in ('vent',))
        hull_bolts(m)
        if kind == 'vent': kick_vent(m); head_vent(m, yl(2.2) - .01, 0, 2.2, -ylean_deg(2.2))
        if kind == 'screen': room_panel(m)
        if kind == 'locker': locker(m)
        if kind == 'service': service_panel(m, sysk)
        return dict(family='hull', insert=kind, sys=sysk)
    return f

def M_flat(kind, sysk=None):
    def f(m):
        flat_shell(m); flat_bolts(m); flat_head(m, lamp=kind != 'vent')
        if kind == 'vent': kick_vent(m); head_vent(m, 0, .25)
        if kind == 'screen': room_panel(m)
        if kind == 'service': service_panel(m, sysk)
        return dict(family='flat', insert=kind, sys=sysk)
    return f

def M_cabin(m):
    OW, OH = .9, 2.1
    flat_shell(m, holes=[(-OW / 2, OW / 2, -.1, OH)]); flat_head(m, lamp=False)
    for yy, s in ((-.035, -1), (FT + .035, 1)):
        fr = poly_prism(chamf(OW + .14, OH + .07, .05, 0, OH / 2 + .0), .07, m['frame'], (0, yy, 0), bevel=.006)
        cut(fr, box(OW, .4, OH, (0, yy, OH / 2 - .01), None, bevel=0))
    box(OW, FT + .08, .012, (0, FT / 2, .006), m['steel'], bevel=.002)           # threshold, flush
    box(.1, .03, .14, (.6, -.02, 1.35), m['frame_dk'], bevel=.006)               # call plate + lamp
    box(.05, .006, .02, (.6, -.037, 1.39), m['scr_g'], bevel=0)
    cyl(.014, .01, (.6, -.04, 1.32), m['orange'], (90, 0, 0), 12, .002)
    return dict(family='opening', insert='door_cabin', clear=[OW, OH], state='open')

def M_pdoor(open_):
    def f(m):
        OW, OH, S = 1.1, 2.05, .06
        zc = S + OH / 2
        flat_shell(m, holes=[(-OW / 2, OW / 2, -.1, S + OH)], pil=True)
        for yy in (-.04, FT + .04):
            fr = poly_prism(chamf(OW + .26, OH + .2, .2, 0, zc), .08, m['frame'], (0, yy, 0), bevel=.01)
            cut(fr, poly_prism(chamf(OW, OH, .16, 0, zc), .5, None, (0, yy, 0), bevel=0))
        sl = poly_prism(chamf(OW + .06, OH + .06, .18, 0, zc), .04, m['gasket'], (0, -.085, 0), bevel=.004)
        cut(sl, poly_prism(chamf(OW - .01, OH - .01, .155, 0, zc), .5, None, (0, -.085, 0), bevel=0))
        box(OW + .1, FT + .24, S, (0, FT / 2, S / 2), m['frame'], bevel=.006)       # low sill
        for k in range(7): box(.012, FT + .2, .004, (-OW / 2 + .1 + k * .15, FT / 2, S + .002), m['steel'], bevel=0)
        bolts = 18
        for i in range(bolts):
            t = i / bolts; per = 2 * (OW + OH + .16)
            d = t * per
            if d < OW + .16: x, z = -OW / 2 - .08 + d, S - .07
            elif d < OW + OH + .32: x, z = OW / 2 + .08, S - .07 + (d - OW - .16)
            elif d < 2 * OW + OH + .48: x, z = OW / 2 + .08 - (d - OW - OH - .32), S + OH + .08
            else: x, z = -OW / 2 - .08, S + OH + .08 - (d - 2 * OW - OH - .48)
            if z < S: continue
            cyl(.011, .01, (x, -.085, z), m['steel'], (90, 0, 0), 8, 0)
        # actuator housing in the head band + status lamp + manual release (orange)
        poly_prism(chamf(1.24, .14, .04, 0, 2.31), .14, m['bluegrey'], (0, -.07, 0), bevel=.006)
        for k in range(5): box(.12, .006, .08, (-.4 + k * .2, -.142, 2.31), m['frame_dk'], bevel=.002)
        box(.07, .03, .045, (-.62, -.1, 2.0), m['frame_dk'], bevel=.004)
        box(.045, .006, .022, (-.62, -.117, 2.0), m['scr_g'] if open_ else m['scr_a'], bevel=0)
        box(.035, .04, .16, (.63, -.1, 1.15), m['orange'], bevel=.008)
        if not open_:
            leaf = poly_prism(chamf(OW + .02, OH + .02, .17, 0, zc), .06, m['bluegrey'], (0, FT / 2, 0), bevel=.01)
            poly_prism(chamf(.26, .32, .05, 0, zc + .5), .02, m['frame'], (0, -.0, 0), bevel=.004)
            poly_prism(chamf(.2, .26, .04, 0, zc + .5), .02, m['glass'], (0, -.006, 0), bevel=0)
            for z in (zc - .12, zc + .12): box(.07, .03, .26, (-OW / 2 + .16, -.01, z), m['frame_dk'], bevel=.008)
            box(OW - .25, .01, .02, (0, -.006, zc - .6), m['frame_dk'], bevel=.003)
            box(.24, .006, .07, (0, -.006, zc + .15), m['cream'], bevel=0)
        return dict(family='opening', insert='door_pressure', clear=[OW, OH], sill=S, state='open' if open_ else 'shut')
    return f

def M_hatch(m):
    """Escape hatch through a bulkhead: 0.9 x 2.0 opening, 0.2 m sill, swing door shut with orange wheel."""
    OW, OH, S = .9, 2.0, .2
    zc = S + OH / 2
    flat_shell(m, holes=[(-OW / 2 - .02, OW / 2 + .02, -.1, S + OH)])
    for yy in (-.045, FT + .045):
        fr = poly_prism(chamf(OW + .3, OH + .26, .22, 0, zc), .09, m['frame'], (0, yy, 0), bevel=.01)
        cut(fr, poly_prism(chamf(OW, OH, .15, 0, zc), .5, None, (0, yy, 0), bevel=0))
    box(OW + .3, FT + .2, S, (0, FT / 2, S / 2), m['frame'], bevel=.01)
    door = poly_prism(chamf(OW + .06, OH + .06, .16, 0, zc), .07, m['bluegrey'], (0, -.12, 0), bevel=.01)
    poly_prism(chamf(OW - .12, OH - .12, .1, 0, zc), .01, m['frame'], (0, -.16, 0), bevel=.003)
    for z in (zc - .7, zc + .7): box(.06, .06, .18, (-OW / 2 - .06, -.1, z), m['frame_dk'], bevel=.008)   # hinges left
    for (x, z) in ((OW / 2 + .02, zc + .6), (OW / 2 + .02, zc - .6), (0, zc + OH / 2 + .02), (0, zc - OH / 2 - .02)):
        box(.05, .04, .05, (x, -.17, z), m['steel'], bevel=.006)
    torus(.16, .016, (0, -.21, zc - .05), m['orange'], (90, 0, 0), 32, 8)
    for a in range(3):
        o = box(.32, .014, .018, (0, -.205, zc - .05), m['orange'], bevel=.002)
        o.rotation_euler = (0, math.radians(a * 60), 0)
    cyl(.035, .06, (0, -.18, zc - .05), m['frame_dk'], (90, 0, 0), 12, .003)
    box(.3, .006, .09, (0, -.166, zc + .55), m['cream'], bevel=0)
    box(.24, .004, .02, (0, -.17, zc + .55), m['red'], bevel=0)
    return dict(family='opening', insert='hatch_escape', clear=[OW, OH], sill=S, state='shut')

def M_corner(m):
    """Inside corner where a far-right wall (face y = 0) meets a far-left wall (face x = 0); room at x > 0, y < 0.
    45 degree chamfer plate + corner post, same bands."""
    c = .22
    for z0, z1, mat in ((0, .9, m['olive']), (.9, 2.02, m['panel']), (2.02, H, m['frame_dk'])):
        poly_prism([(-c / 2 * 1.414, z0), (c / 2 * 1.414, z0), (c / 2 * 1.414, z1), (-c / 2 * 1.414, z1)], .04, mat,
                   (c / 2, -c / 2, 0), (0, 0, 45), bevel=.003)
    for z, th, hh, mat in ((.9, .04, .05, m['frame']), (2.02, .025, .03, m['frame_dk'])):
        o = box(c * 1.414, th, hh, (c / 2 + .021, -c / 2 - .021, z), mat, bevel=.004); o.rotation_euler = (0, 0, math.radians(45))
    # fill behind the chamfer (so no gap shows above)
    poly_prism([(0, 0), (c, 0), (0, c)], H, m['frame_dk'], (0, 0, H / 2), (90, 0, 0), bevel=0)
    return dict(family='corner', insert='corner_in')

# ------------------------------------------------------------ floors (cell 1.5 x 1.5 centred on the origin, top z = 0)
VOID = .3

def void_tray(m, pipes=True):
    box(W, W, .02, (0, 0, -VOID + .01), m['dark'], bevel=0)
    for (sx, sy, x, y) in ((W, .02, 0, -HW + .01), (W, .02, 0, HW - .01), (.02, W, -HW + .01, 0), (.02, W, HW - .01, 0)):
        box(sx, sy, VOID, (x, y, -VOID / 2), m['frame_dk'], bevel=0)
    if pipes:
        for y, k, r in ((-.42, 'PWR', .035), (-.12, 'CLN', .05), (.2, 'WTR', .045), (.48, 'DAT', .03)):
            cyl(r, W - .04, (0, y, -VOID + .03 + r + .02), m['steel'] if k != 'PWR' and k != 'DAT' else m['frame_dk'], (0, 90, 0), 14, .002)
            for x in (-.45, .45): cyl(r + .006, .06, (x, y, -VOID + .03 + r + .02), m['sys_' + k], (0, 90, 0), 14, 0)
        for x in (-.6, 0, .6): box(.04, W - .06, .03, (x, 0, -VOID + .04), m['frame'], bevel=.002)

def F_plate(m):
    void_tray(m, pipes=False)
    for x in (-.375, .375):
        box(.742, 1.49, .012, (x, 0, -.006), m['frame_dk'], bevel=.002)
        for yy in (-.69, .69):
            for k in range(5): cyl(.007, .004, (x - .3 + k * .15, yy, .001), m['steel'], None, 8, 0)
    # tread: raised obround pads
    for i in range(8):
        for j in range(9):
            x = -.66 + i * .19 + (.095 if j % 2 else 0)
            if abs(x) > .7: continue
            o = poly_prism(obround(.07, .018), .004, m['frame'], (x, -.6 + j * .15, .002), (90, 0, 0), bevel=0)
    return dict(family='floor', insert='plate')

def F_grate(m):
    void_tray(m, pipes=True)
    for (sx, sy, x, y) in ((W, .05, 0, -HW + .025), (W, .05, 0, HW - .025), (.05, W, -HW + .025, 0), (.05, W, HW - .025, 0), (.05, W, 0, 0)):
        box(sx, sy, .04, (x, y, -.02), m['frame'], bevel=.003)
    for k in range(1, 30):
        y = -HW + k * .05
        box(W - .06, .008, .03, (0, y, -.015), m['frame_dk'], bevel=0)
    for k in range(1, 6):
        box(.006, W - .06, .012, (-HW + k * .25, 0, -.006), m['frame_dk'], bevel=0)
    return dict(family='floor', insert='grate')

def F_liftout(m):
    """Plate floor with one lift-out panel up and set aside: runs visible (if it leaks you should see it)."""
    void_tray(m, pipes=True)
    o = box(W, W, .012, (0, 0, -.006), m['frame_dk'], bevel=.002)
    cut(o, box(.74, .74, .2, (-.375, .375, 0), None, bevel=0))
    for x in (-.75, 0, .75): box(.008, W, .003, (x, 0, .001), m['dark'], bevel=0)
    box(.04, .74, .03, (-.375, .0, -.025), m['frame'], bevel=.003)
    p = box(.72, .72, .012, (.36, -.36, .06), m['frame_dk'], bevel=.002); p.rotation_euler = (math.radians(-6), math.radians(4), math.radians(12))
    for c in ((.2, -.2), (.5, -.5)): cyl(.03, .01, (c[0], c[1], .075), m['orange'], None, 12, .002)
    return dict(family='floor', insert='liftout')

def F_hatch(m):
    void_tray(m, pipes=False)
    o = box(W, W, .012, (0, 0, -.006), m['frame_dk'], bevel=.002)
    poly_prism(chamf(1.0, 1.0, .12), .02, m['frame'], (0, 0, -.004), (90, 0, 0), bevel=.004)
    poly_prism(chamf(.9, .9, .1), .02, m['bluegrey'], (0, 0, .004), (90, 0, 0), bevel=.004)
    for x in (-.25, .25): box(.12, .05, .03, (x, .47, .01), m['frame_dk'], bevel=.006)
    torus(.06, .01, (0, -.34, .016), m['orange'], None, 20, 6)
    box(.24, .07, .004, (0, .25, .016), m['cream'], bevel=0)
    for (x, y) in ((-.38, -.38), (.38, -.38), (-.38, .38), (.38, .38)): cyl(.02, .01, (x, y, .016), m['steel'], None, 16, .002)
    return dict(family='floor', insert='deck_hatch', clear=[.8, .8])

# ------------------------------------------------------------ registry
MODULES = {}
for k in ('plain', 'porthole', 'vent', 'locker', 'screen'): MODULES['H_' + k] = M_hull(k)
for s in SYSC: MODULES['H_svc_' + s] = M_hull('service', s)
for k in ('plain', 'vent', 'screen'): MODULES['F_' + k] = M_flat(k)
for s in SYSC: MODULES['F_svc_' + s] = M_flat('service', s)
def M_hrib(m):
    hull_rib(m, 0.); return dict(family='hull', insert='end_rib', note='origin on the seam: closes the open end of a hull run')
def M_fpost(m):
    for yy, sgn in ((0, -1), (FT, 1)):
        poly_prism(chamf(.12, H, .02, 0, H / 2), .05, m['frame'], (0, yy + sgn * .025, 0), bevel=.003)
    box(.12, FT, H, (0, FT / 2, H / 2), m['frame_dk'], bevel=.003)
    return dict(family='flat', insert='end_post', note='origin on the seam: closes the open end of a flat run')
MODULES['H_rib'] = M_hrib
MODULES['F_post'] = M_fpost
MODULES['O_cabin'] = M_cabin
MODULES['O_pdoor'] = M_pdoor(False)
MODULES['O_pdoor_open'] = M_pdoor(True)
MODULES['O_hatch'] = M_hatch
MODULES['C_corner'] = M_corner
MODULES['G_plate'] = F_plate
MODULES['G_grate'] = F_grate
MODULES['G_liftout'] = F_liftout
MODULES['G_hatch'] = F_hatch

# view: (turn degrees, cut, shadow strip on the room side)
VIEWS = dict(FR=(0, False), FL=(90, False), FRc=(0, True), FLc=(90, True), NRc=(180, True), NLc=(-90, True), TOP=(0, False))

def views_for(name):
    """Which views each module renders, plus aliases (views identical to another module's render)."""
    fam = name[0]
    if fam == 'G': return ['TOP'], {}
    if fam == 'C': return ['FR', 'FRc'], {}
    if fam == 'O': return ['FR', 'FL', 'FRc', 'FLc'], {}
    if name == 'H_rib': return ['FR', 'FL'], {}
    if name == 'F_post': return ['FR', 'FL', 'FRc', 'FLc'], {}
    if fam == 'H':
        if name == 'H_plain': return ['FR', 'FL', 'NRc', 'NLc'], {}
        return ['FR', 'FL'], {'NRc': 'H_plain__NRc', 'NLc': 'H_plain__NLc'}
    if fam == 'F':
        if name in ('F_plain', 'F_vent'): return ['FR', 'FL', 'FRc', 'FLc'], {}
        return ['FR', 'FL'], {'FRc': 'F_plain__FRc', 'FLc': 'F_plain__FLc'}
    return ['FR'], {}
