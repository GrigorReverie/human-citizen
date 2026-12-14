"""Brask Heavy Works maker kit, batch 2: built-ins, fittings + runs, machines on skids, deck pieces, wall states.
Same local frame as parts7 (wall face y = 0 facing -y, room at y < 0, floor z = 0, frame 1.5 m).
B_ = wall overlays (drawn in front of a plain wall module, origin = that module's origin; keep x in -0.65..0.65 per frame
so hull ribs (0.2 m proud at x = +-0.75) never clip). M_ = machines on skids (origin = footprint centre).
D_ = deck pieces (origin = cell centre; no outer void sides so they can draw after the floor).
H_open_* / F_open_* / H_dmg / F_dmg / H_worn / F_worn = whole wall modules (states).
Importing this module registers everything into parts7.MODULES and wraps parts7.views_for."""
import sys, os, math, bpy
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path: sys.path.insert(0, HERE)
from mathutils import Vector, Matrix
from klib import *
import parts7 as P
from parts7 import (chamf, obround, latch, bolts_row, hull_shell, hull_rib, hull_head, hull_bolts, flat_shell, flat_bolts,
                    flat_head, yl, ylean_deg, SKIN, FT, H, HW, W, VOID, SYSC, cut)

_mats7 = P.mats
def mats():
    m = _mats7()
    m['soot'] = M('soot', '#2b2622', .9, 0, .0)
    m['stain'] = M('stain', '#6b6a55', .7, 0, .1)
    m['water'] = M('water', '#2c3d4a', .05, .1, 0)
    m['paper'] = M('paper', '#e6dcc4', .8, 0, .15)
    m['pencil'] = M('pencil', '#3b332b', .8, 0, 0)
    m['blanket'] = M('blanket', '#55603f', .9, 0, .25)
    m['pillow'] = M('pillow', '#d8d0bc', .85, 0, .15)
    m['visor'] = M('visor', '#2a3a44', .1, .5, 0)
    m['cellcap'] = M('cellcap', '#c9922e', .45, .3, .2)
    return m
P.mats = mats

def SC(m, k): return m['sys_' + k]

def strap(p0, p1, mat, w=.04, t=.006):
    """Flat canvas strap between two points."""
    a, b = Vector(p0), Vector(p1); d = b - a; L = d.length
    o = box(w, t, L, tuple((a + b) / 2), mat, bevel=0)
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = d.to_track_quat('Z', 'Y')
    return o

def rod(p0, p1, r, mat, verts=12):
    a, b = Vector(p0), Vector(p1); d = b - a
    o = cyl(r, d.length, tuple((a + b) / 2), mat, None, verts, 0)
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = d.to_track_quat('Z', 'Y')
    return o

def buckle(x, y, z, m):
    box(.05, .014, .035, (x, y, z), m['orange'], bevel=.004)

def plate(x, y, z, m, w=.14, h=.045):
    box(w, .005, h, (x, y, z), m['cream'], bevel=.001)
    box(w * .7, .004, h * .25, (x, y - .003, z), m['dark'], bevel=0)

def wall_meta(fam='builtin', frames=1, **k):
    d = dict(family=fam, frames=frames, auto=True, catch=[('floor', -HW, -HW + 1.5 * frames, -.9, 0), ('wall', -HW, -HW + 1.5 * frames, 0, H)])
    d.update(k); return d

# ================================================================ A. built into the wall
def bunk_frame(m, z, x0=-.6, x1=1.4, yb=-.22, d=.8, straps=True):
    """Steel tray bunk, chamfered ends, mattress + blanket + pillow, 0G restraint straps with orange buckles."""
    L = x1 - x0; cx = (x0 + x1) / 2; yc = yb - d / 2
    tray = poly_prism(chamf(L, .12, .03, cx, z - .06), d, m['frame'], (0, yc, 0), bevel=.004)
    box(L - .06, d - .06, .1, (cx, yc, z + .02), m['canvas'], bevel=.03)                     # mattress
    box(L * .62, d - .02, .03, (cx + L * .17, yc, z + .08), m['blanket'], bevel=.012)          # blanket
    box(.34, d - .2, .07, (x0 + .25, yc + .04, z + .1), m['pillow'], bevel=.03)
    if straps:
        for xs in (cx - .2, cx + .45):
            strap((xs, yb - .02, z + .1), (xs, yb - d - .01, z + .1), m['canvas'], .05)
            buckle(xs, yb - d + .02, z + .105, m)
    box(L, .03, .04, (cx, yb - d + .015, z - .03), m['frame_dk'], bevel=.004)                # front lip
    for xs in (x0 + .05, x1 - .05):                                                            # wall brackets
        poly_prism([(0, 0), (.18, 0), (0, .25)], .04, m['frame'], (xs, yb + .02, z - .12), (0, 0, 90), bevel=.003).rotation_euler = (0, 0, math.radians(-90))
    return yc

def B_bunk(m):
    z = .55
    box(2.0, .22, .08, (.4, -.11, z - .1), m['frame'], bevel=.004)                            # wall mount rail (bridges the rib)
    bunk_frame(m, z)
    for k, x in enumerate((-.1, .9)):                                                           # under-bunk drawers
        poly_prism(chamf(.9, .36, .03, x, .24), .66, m['frame_dk'], (0, -.22 - .33, 0), bevel=.004)
        box(.14, .03, .03, (x, -.22 - .66 - .015, .3), m['orange'], bevel=.006)
        plate(x - .25, -.22 - .665, .3, m, .1, .035)
    strap((1.38, -1.0, z + .05), (1.38, -.24, 1.55), m['frame_dk'], .02, .02)                 # fold chain
    box(.1, .05, .06, (1.38, -.24, 1.55), m['frame'], bevel=.006)
    box(.1, .03, .12, (-.55, -.24, 1.4), m['frame_dk'], bevel=.006)                            # reading lamp
    box(.08, .01, .03, (-.55, -.26, 1.345), m['lamp'], bevel=0)
    return wall_meta(frames=2, insert='bunk', desc='Crew bunk, folded down (2 frames)')

def B_bunk_up(m):
    z = .55
    box(2.0, .22, .08, (.4, -.11, z - .1), m['frame'], bevel=.004)
    poly_prism(chamf(2.0, .8, .05, .4, z + .38), .1, m['frame'], (0, -.29, 0), bevel=.006)     # bunk folded up: underside shows
    for x in (-.3, .4, 1.1): box(.04, .02, .7, (x, -.35, z + .38), m['frame_dk'], bevel=.004)
    for x in (-.5, 1.3): box(.035, .03, .1, (x, -.355, z + .74), m['orange'], bevel=.006)        # stow latches
    box(1.9, .01, .04, (.4, -.345, z + .05), m['frame_dk'], bevel=0)
    for k, x in enumerate((-.1, .9)):
        poly_prism(chamf(.9, .36, .03, x, .24), .66, m['frame_dk'], (0, -.22 - .33, 0), bevel=.004)
        box(.14, .03, .03, (x, -.22 - .66 - .015, .3), m['orange'], bevel=.006)
    return wall_meta(frames=2, insert='bunk_up', desc='Crew bunk, folded up (2 frames)')

def B_bunks2(m):
    box(2.0, .22, .08, (.4, -.11, .35), m['frame'], bevel=.004)
    box(2.0, .22, .08, (.4, -.11, 1.35), m['frame'], bevel=.004)
    bunk_frame(m, .45); bunk_frame(m, 1.45)
    for x in (1.42,):                                                                          # end post + ladder
        for yy in (-.25, -1.0): box(.05, .05, 1.95, (x, yy, .975), m['frame'], bevel=.006)
        for z in (.3, .62, .94, 1.26): rod((x + .02, -.25, z), (x + .02, -1.0, z), .016, m['steel'])
    for x in (-.62,):
        box(.05, .05, 1.95, (x, -1.0, .975), m['frame'], bevel=.006)
    for z in (.95, 1.95):
        box(.08, .03, .09, (-.45, -.24, z), m['frame_dk'], bevel=.006); box(.06, .01, .025, (-.45, -.26, z - .03), m['lamp'], bevel=0)
    return wall_meta(frames=2, insert='bunks2', desc='Stacked bunks, two high (2 frames)')

def jumpseat(m, x, down=True):
    box(.46, .06, .62, (x, -.04, .87), m['frame_dk'], bevel=.01)                               # back pad frame
    box(.4, .05, .54, (x, -.085, .88), m['leather'], bevel=.02)
    box(.1, .05, .1, (x, -.085, 1.27), m['leather'], bevel=.02)                                 # head pad
    for s in (-1, 1):
        strap((x + s * .14, -.115, 1.12), (x + s * .05, -.115 if not down else -.36, .55 if down else .6), m['canvas'], .04)
    if down:
        box(.44, .42, .07, (x, -.27, .45), m['leather'], bevel=.02)
        box(.46, .44, .03, (x, -.27, .405), m['frame'], bevel=.006)
        for s in (-1, 1): rod((x + s * .2, -.05, .42), (x + s * .2, -.46, .42), .012, m['frame'])
        buckle(x, -.36, .56, m)
    else:
        box(.44, .07, .42, (x, -.15, .62), m['frame'], bevel=.01)
        box(.4, .02, .36, (x, -.19, .62), m['leather'], bevel=.01)
        box(.06, .02, .04, (x, -.2, .82), m['orange'], bevel=.004)
    box(.5, .05, .05, (x, -.03, .4), m['frame'], bevel=.006)

def B_jumpseats(m):
    for x in (-.33, .33): jumpseat(m, x, True)
    return wall_meta(insert='jumpseats', desc='Two jump seats, down')
def B_jumpseats_up(m):
    for x in (-.33, .33): jumpseat(m, x, False)
    return wall_meta(insert='jumpseats_up', desc='Two jump seats, folded')

def B_table(m):
    box(1.24, .05, .06, (0, -.03, .72), m['frame'], bevel=.006)                                # hinge rail
    poly_prism(chamf(1.2, .62, .07, 0, .33), .035, m['frame_dk'], (0, 0, .75), (90, 0, 0), bevel=.006)
    poly_prism(chamf(1.14, .56, .06, 0, .33), .01, m['cream'], (0, 0, .773), (90, 0, 0), bevel=.003)
    rod((0, -.55, .73), (0, -.3, .02), .022, m['frame'])                                     # fold leg
    box(.2, .1, .02, (0, -.3, .01), m['frame_dk'], bevel=.004)
    for s in (-1, 1): rod((s * .5, -.04, .5), (s * .5, -.5, .73), .012, m['frame_dk'])          # stays
    cyl(.04, .1, (-.3, -.3, .83), m['bluegrey'], None, 16, .004)                               # magnetic mug + plate
    cyl(.1, .015, (.25, -.35, .785), m['steel'], None, 20, .003)
    box(.06, .02, .03, (0, -.66, .76), m['orange'], bevel=.004)
    return wall_meta(insert='table', desc='Fold-down mess table')

def B_lockers(m):
    for x in (-.31, .31):
        poly_prism(chamf(.6, 1.95, .05, x, .975), .48, m['frame'], (0, -.24, 0), bevel=.006)
        poly_prism(chamf(.55, 1.88, .04, x, 1.0), .012, m['panel'], (0, -.485, 0), bevel=.004)
        for k in range(5): poly_prism(obround(.3, .018), .006, m['gasket'], (x, -.492, 1.75 - k * .035), bevel=0)
        box(.025, .035, .3, (x + .2, -.505, 1.05), m['orange'], bevel=.006)
        latch(m, x + .2, 1.35, -.49)
        plate(x - .08, -.493, 1.45, m, .16, .05)
        for z in (.3, .4): poly_prism(obround(.3, .018), .006, m['gasket'], (x, -.492, z), bevel=0)
    box(1.24, .46, .06, (0, -.24, .03), m['olive'], bevel=.004)
    return wall_meta(insert='lockers', desc='Locker bank, two tall lockers')

def B_suitrack(m):
    for x in (-.45, .45): box(.06, .06, 2.0, (x, -.05, 1.0), m['frame'], bevel=.006)
    box(1.0, .08, .06, (0, -.06, 1.95), m['frame'], bevel=.006)
    rod((0, -.08, 1.95), (0, -.3, 1.95), .02, m['frame_dk'])                                  # hanger arm
    # EVA suit on the hanger (white = spacesuit only)
    y = -.38
    torso = poly_prism(chamf(.5, .62, .1, 0, 1.38), .3, m['suit'], (0, y, 0), bevel=.03)
    box(.42, .2, .55, (0, y + .2, 1.4), m['suit_dk'], bevel=.04)                               # life support pack
    sph(.16, (0, y - .02, 1.86), m['suit'], 1, 1, 1.05)
    sph(.12, (0, y - .1, 1.86), m['visor'], 1, .6, .8)
    torus(.13, .03, (0, y, 1.72), m['suit_dk'], None, 20, 8)
    for s in (-1, 1):
        rod((s * .29, y, 1.6), (s * .32, y - .03, 1.12), .065, m['suit'])
        rod((s * .32, y - .03, 1.12), (s * .3, y - .06, .78), .055, m['suit'])
        sph(.06, (s * .3, y - .06, .74), m['suit_dk'])
        rod((s * .12, y, 1.08), (s * .13, y, .6), .085, m['suit'])
        rod((s * .13, y, .6), (s * .13, y, .2), .07, m['suit'])
        box(.13, .24, .14, (s * .13, y - .04, .12), m['suit_dk'], bevel=.03)
        box(.12, .02, .03, (s * .13, y - .17, 1.3), m['orange'], bevel=.004)                    # tether clips
    box(.24, .01, .1, (0, y - .156, 1.5), m['orange'], bevel=.003)
    box(.2, .01, .06, (0, y - .156, 1.38), m['suit_dk'], bevel=0)
    strap((-.2, y - .16, 1.0), (.2, y - .16, 1.0), m['canvas'], .05)
    return wall_meta(insert='suitrack', desc='EVA suit rack with suit')

def B_toolboard(m):
    box(1.24, .03, .84, (0, -.015, 1.45), m['frame_dk'], bevel=.006)
    for i in range(12):
        for j in range(7):
            box(.012, .004, .012, (-.55 + i * .1, -.032, 1.15 + j * .1), m['gasket'], bevel=0)
    def shadow_tool(x, z, w, h, tool):
        box(w + .02, .003, h + .02, (x, -.032, z), m['cream'], bevel=0); tool()
    shadow_tool(-.42, 1.5, .06, .4, lambda: (box(.05, .02, .38, (-.42, -.045, 1.5), m['steel'], bevel=.006),
                                              torus(.035, .012, (-.42, -.05, 1.72), m['steel'], (90, 0, 0), 16, 6)))
    shadow_tool(-.22, 1.45, .2, .32, lambda: (box(.035, .025, .3, (-.22, -.045, 1.42), m['orange'], bevel=.006),
                                               box(.2, .03, .06, (-.22, -.045, 1.6), m['steel'], bevel=.008)))
    shadow_tool(.0, 1.5, .1, .3, lambda: (rod((-.03, -.045, 1.36), (.0, -.045, 1.6), .016, m['steel']),
                                           rod((.03, -.045, 1.36), (.0, -.045, 1.6), .016, m['steel']),
                                           box(.03, .02, .1, (-.035, -.045, 1.35), m['orange'], bevel=.004),
                                           box(.03, .02, .1, (.035, -.045, 1.35), m['orange'], bevel=.004)))
    shadow_tool(.22, 1.5, .05, .36, lambda: (cyl(.022, .22, (.22, -.045, 1.42), m['orange'], None, 12, .004),
                                              rod((.22, -.045, 1.53), (.22, -.045, 1.68), .006, m['steel'])))
    shadow_tool(.43, 1.42, .16, .16, lambda: torus(.06, .02, (.43, -.05, 1.42), m['frame_dk'], (90, 0, 0), 20, 8))
    box(1.2, .2, .03, (0, -.1, 1.02), m['frame'], bevel=.004)                                 # tray shelf
    box(1.2, .02, .06, (0, -.2, 1.05), m['frame'], bevel=.004)
    box(.3, .14, .08, (-.3, -.1, 1.075), m['canvas'], bevel=.02)                               # tool roll
    strap((-.42, -.02, 1.1), (-.42, -.18, 1.1), m['orange'], .03)
    plate(.38, -.032, 1.82, m, .16, .045)
    return wall_meta(insert='toolboard', desc='Tool board with shadow outlines + tray')

def B_shelf(m):
    for x in (-.62, .62): box(.05, .45, 1.9, (x, -.23, .95), m['frame'], bevel=.006)
    for z in (.32, 1.0, 1.68):
        box(1.24, .45, .03, (0, -.23, z), m['frame_dk'], bevel=.004)
        box(1.24, .02, .05, (0, -.45, z + .01), m['frame'], bevel=.004)
    crates = [(.32, -.3, .3, .3, .25, 'crate'), (.32, .2, .4, .32, .3, 'bluegrey'), (1.0, -.35, .35, .3, .3, 'olive'),
              (1.0, .1, .3, .3, .22, 'crate'), (1.0, .42, .18, .3, .18, 'orange'), (1.68, -.2, .5, .32, .22, 'canvas'), (1.68, .35, .3, .3, .2, 'bluegrey')]
    for z, x, w, d, h, mt in crates:
        box(w, d, h, (x, -.23, z + .015 + h / 2), m[mt], bevel=.012)
    for z in (.32, 1.0, 1.68):
        strap((-.6, -.46, z + .2), (.6, -.46, z + .2), m['canvas'], .04)
        buckle(.0, -.465, z + .2, m)
    for z in (.32, 1.0, 1.68): plate(-.45, -.47, z - .03, m, .12, .03)
    return wall_meta(insert='shelf', desc='Strap shelf (stores)')

def B_emlocker(m):
    poly_prism(chamf(.7, 1.1, .07, 0, 1.45), .28, m['orange'], (0, -.14, 0), bevel=.008)
    poly_prism(chamf(.6, .82, .05, 0, 1.5), .02, m['frame_dk'], (0, -.29, 0), bevel=.004)
    poly_prism(chamf(.54, .76, .045, 0, 1.5), .006, m['glass'], (0, -.302, 0), bevel=0)
    for x in (-.15, .0, .15): cyl(.05, .4, (x, -.18, 1.42), m['yellow'] if x else m['steel'], None, 16, .004)  # O2 bottles
    for x in (-.17, .17): sph(.07, (x, -.2, 1.76), m['frame_dk'], 1, .6, 1)                     # masks
    box(.5, .02, .05, (0, -.3, 1.0), m['frame_dk'], bevel=.004)
    box(.04, .04, .18, (.25, -.31, 1.48), m['steel'], bevel=.006)
    box(.3, .006, .08, (0, -.29, 1.94), m['cream'], bevel=0)
    box(.22, .004, .02, (0, -.294, 1.94), m['red'], bevel=0)
    box(.3, .1, .06, (0, -.05, .88), m['frame'], bevel=.006)
    return wall_meta(insert='emlocker', desc='Emergency locker (O2, masks), wall-hung')

def B_firepoint(m):
    box(.3, .1, .6, (-.25, -.05, .62), m['frame_dk'], bevel=.006)                             # bracket
    cyl(.085, .48, (-.25, -.16, .58), m['red'], None, 20, .006)
    sph(.085, (-.25, -.16, .82), m['red'], 1, 1, .5)
    box(.05, .04, .1, (-.25, -.16, .9), m['dark'], bevel=.006)
    rod((-.23, -.18, .9), (-.18, -.26, .75), .012, m['dark'])
    strap((-.34, -.25, .62), (-.16, -.25, .62), m['canvas'], .04)
    poly_prism(chamf(.36, .42, .04, .22, 1.35), .16, m['red'], (0, -.08, 0), bevel=.006)       # suppression valve box
    box(.3, .006, .3, (.22, -.162, 1.37), m['frame_dk'], bevel=0)
    cyl(.045, .03, (.22, -.18, 1.32), m['steel'], (90, 0, 0), 16, .003)
    box(.16, .03, .03, (.22, -.2, 1.32), m['red'], bevel=.006)
    box(.26, .006, .06, (.22, -.165, 1.5), m['cream'], bevel=0)
    box(.18, .12, .26, (.22, -.06, .45), m['red'], bevel=.03)                                    # fire blanket pouch
    box(.14, .01, .04, (.22, -.125, .52), m['cream'], bevel=0)
    return wall_meta(insert='firepoint', desc='Fire point: extinguisher, suppression valve, blanket')

def B_desk(m):
    box(1.04, .05, .05, (0, -.03, .72), m['frame'], bevel=.006)
    poly_prism(chamf(1.0, .5, .06, 0, .27), .035, m['frame_dk'], (0, 0, .75), (90, 0, 0), bevel=.006)
    poly_prism(chamf(.94, .44, .05, 0, .27), .01, m['cream'], (0, 0, .773), (90, 0, 0), bevel=.003)
    for s in (-1, 1): rod((s * .45, -.04, .5), (s * .45, -.42, .73), .012, m['frame_dk'])
    poly_prism(chamf(.56, .38, .04, 0, 1.25), .05, m['frame_dk'], (0, -.03, 0), bevel=.004)
    box(.5, .006, .3, (0, -.058, 1.26), m['scr_a'], bevel=0)
    box(.36, .14, .015, (0, -.3, .785), m['bluegrey'], bevel=.004)                              # keyboard slab
    box(.22, .16, .03, (-.3, -.25, .79), m['paper'], bevel=.002)
    cyl(.035, .09, (.36, -.2, .82), m['bluegrey'], None, 14, .003)
    box(.9, .2, .025, (0, -.1, 1.62), m['frame'], bevel=.004)                                    # shelf + logs
    for k, x in enumerate((-.38, -.32, -.26, -.2)): box(.05, .16, .22, (x, -.1, 1.745), m[('c1', 'c2', 'c3', 'c5')[k]], bevel=.004)
    strap((-.44, -.2, 1.7), (.4, -.2, 1.7), m['canvas'], .025)
    return wall_meta(insert='desk', desc='Fold-down desk with screen + shelf')

def B_crewboard(m):
    poly_prism(chamf(.9, .62, .04, -.1, 1.48), .03, m['frame'], (0, -.015, 0), bevel=.004)
    box(.84, .006, .56, (-.1, -.033, 1.48), m['cream'], bevel=0)
    import random; R = random.Random(4)
    for k in range(6):
        x, z = -.42 + (k % 3) * .26, 1.62 - (k // 3) * .26
        p = box(.18, .004, .2, (x + R.uniform(-.03, .03), -.038, z), m['paper'], bevel=0); p.rotation_euler = (0, math.radians(R.uniform(-6, 6)), 0)
        for j in range(3): box(.12, .003, .006, (x, -.041, z + .05 - j * .04), m['pencil'], bevel=0).rotation_euler = p.rotation_euler
        box(.02, .006, .02, (x, -.042, z + .09), m['orange'] if k % 2 else m['red'], bevel=0)
    box(.16, .1, .26, (.5, -.05, 1.45), m['frame_dk'], bevel=.01)                              # comms handset station
    box(.06, .06, .2, (.5, -.12, 1.45), m['leather'], bevel=.02)
    cyl(.018, .01, (.5, -.105, 1.62), m['orange'], (90, 0, 0), 12, .002)
    tube([(.5, -.12, 1.35), (.47, -.15, 1.15), (.55, -.16, 1.05), (.5, -.1, 1.33)], .006, m['gasket'], 6)
    return wall_meta(insert='crewboard', desc='Crew board (grease-pencil notes) + comms handset')

# ================================================================ B. fittings + runs
def pipe_drop(m, k, x=.42, leak=False):
    y = -.1; r = .045
    cyl(r, H, (x, y, H / 2), m['steel'], None, 16, .002)
    for z in (.25, 1.25, 2.15): cyl(r + .006, .08, (x, y, z), SC(m, k), None, 16, 0)
    for z in (.7, 1.75): cyl(r + .02, .03, (x, y, z), m['frame'], None, 16, .003)               # flanges
    for z in (.5, 1.55, 2.25):
        box(.06, .12, .03, (x, y / 2, z), m['frame_dk'], bevel=.004)
        torus(r + .008, .007, (x, y, z), m['frame_dk'], None, 16, 6)
    cyl(.05, .14, (x, y - .07, 1.05), m['frame_dk'], (90, 0, 0), 14, .004)                     # valve
    torus(.08, .011, (x, y - .15, 1.05), m['orange'], (90, 0, 0), 24, 8)
    for a in (0, 90): box(.16, .01, .012, (x, y - .15, 1.05), m['orange'], (0, a, 0), bevel=0)
    box(.12, .006, .05, (x - .14, -.004, 1.4), m['cream'], bevel=0)
    box(.04, .004, .05, (x - .18, -.007, 1.4), SC(m, k), bevel=0)
    cyl(r + .03, .02, (x, y, .01), m['frame'], None, 16, .003)                                  # deck gland
    if leak:
        for z in (.72, .66, .55, .4, .22): sph(.012 if z < .7 else .016, (x + .03, y - .03, z), m['water'], 1, 1, 1.4)
        box(.02, .006, .5, (x + .035, y - .04, .45), m['stain'], bevel=0)
        sph(.28, (x + .05, y - .22, .003), m['water'], 1.2, .9, .012, 24)
        sph(.12, (x - .2, y - .35, .003), m['water'], 1, .8, .012, 16)
        box(.06, .01, .02, (x + .07, y - .05, .73), m['orange'], bevel=0)                       # crew tag on the leak
    return wall_meta(fam='fitting', insert='pipe', sys=k, leak=leak, desc=f'Pipe drop ({k})' + (' leaking' if leak else ''))

def B_junction(m):
    poly_prism(chamf(.5, .62, .05, -.25, 1.45), .16, m['bluegrey'], (0, -.08, 0), bevel=.006)
    box(.46, .006, .1, (-.25, -.162, 1.66), m['dark'], bevel=0)
    for k in range(4): box(.03, .02, .06, (-.4 + k * .1, -.17, 1.66), m['cream'], bevel=.003)
    latch(m, -.05, 1.25, -.165); latch(m, -.05, 1.62, -.165)
    box(.04, .004, .04, (-.47, -.162, 1.73), SC(m, 'PWR'), bevel=0)
    for x in (-.38, -.25, -.12):                                                                # conduits up + down
        cyl(.022, H - 1.76, (x, -.06, 1.76 + (H - 1.76) / 2), m['frame_dk'], None, 10, 0)
        cyl(.02, 1.14, (x, -.06, .57), m['frame_dk'], None, 10, 0)
        cyl(.026, .05, (x, -.06, 2.1), SC(m, 'PWR'), None, 10, 0)
    poly_prism(chamf(.36, .52, .04, .3, 1.42), .1, m['frame'], (0, -.05, 0), bevel=.005)        # breaker panel
    box(.3, .006, .44, (.3, -.102, 1.42), m['frame_dk'], bevel=0)
    for i in range(2):
        for j in range(5): box(.04, .02, .025, (.24 + i * .12, -.11, 1.26 + j * .08), m['cream'] if (i + j) % 3 else m['scr_g'], bevel=.003)
    box(.05, .06, .16, (.3, -.13, 1.75), m['orange'], bevel=.008)                                 # main lever
    return wall_meta(fam='fitting', insert='junction', desc='Junction box + breaker panel')

def B_scrubwall(m):
    poly_prism(chamf(1.2, 1.1, .08, 0, 1.5), .26, m['bluegrey'], (0, -.13, 0), bevel=.008)
    for k, x in enumerate((-.38, 0, .38)):
        poly_prism(chamf(.32, .7, .04, x, 1.55), .02, m['panel'], (0, -.27, 0), bevel=.004)
        for j in range(6): poly_prism(obround(.22, .016), .006, m['gasket'], (x, -.282, 1.75 - j * .05), bevel=0)
        box(.14, .03, .03, (x, -.29, 1.28), m['orange'], bevel=.006)
        box(.06, .006, .02, (x, -.283, 1.85), m['scr_g'] if k != 1 else m['scr_a'], bevel=0)
    box(1.1, .02, .1, (0, -.27, 1.02), m['gasket'], bevel=0)
    box(.12, .004, .12, (-.52, -.272, 1.93), SC(m, 'AIR'), bevel=0)
    poly_prism(chamf(.5, .36, .04, 0, 0), .3, m['frame'], (0, -.13, 2.24), (0, 0, 0), bevel=.006)  # duct to the head band
    for j in range(3): box(.4, .006, .03, (0, -.282, 2.16 + j * .07), m['gasket'], bevel=0)
    return wall_meta(fam='fitting', insert='scrubwall', sys='AIR', desc='Air scrubber cartridge wall')

def B_tankwall(m):
    poly_prism(chamf(1.2, 1.4, .1, 0, .85), .36, m['steel'], (0, -.18, 0), bevel=.01)
    for z in (.4, .85, 1.3): box(1.24, .38, .05, (0, -.18, z), m['frame_dk'], bevel=.006)         # strap bands
    box(.06, .02, 1.1, (.45, -.37, .85), m['glass'], bevel=.004)                                     # sight glass
    box(.08, .006, .55, (.45, -.382, .6), m['sys_WTR'], bevel=0)
    box(.12, .006, .12, (-.5, -.364, 1.45), SC(m, 'WTR'), bevel=0)
    rod((-.3, -.25, .12), (-.3, -.25, -.05), .035, m['steel'])
    cyl(.05, .1, (-.3, -.32, .2), m['frame_dk'], (90, 0, 0), 14, .004)
    torus(.06, .01, (-.3, -.38, .2), m['orange'], (90, 0, 0), 20, 6)
    plate(0, -.364, 1.45, m, .24, .06)
    for x in (-.55, .55): box(.08, .38, .1, (x, -.18, .05), m['frame'], bevel=.006)
    return wall_meta(fam='fitting', insert='tankwall', sys='WTR', desc='Water tank, wall-hung')

# ================================================================ C. machines on skids (origin = footprint centre)
def skid(m, w, d, h=.12):
    for y in (-d / 2 + .04, d / 2 - .04): box(w, .08, h, (0, y, h / 2), m['frame'], bevel=.006)
    for x in (-w / 2 + .05, w / 2 - .05): box(.08, d, .06, (x, 0, h - .03), m['frame_dk'], bevel=.004)
    for x in (-w / 2 + .06, w / 2 - .06):
        for y in (-d / 2 + .04, d / 2 - .04):
            torus(.03, .009, (x, y, h + .03), m['orange'], (90, 0, 0), 14, 6)                       # lifting eyes
    box(w - .1, d - .1, .02, (0, 0, h - .01), m['frame_dk'], bevel=0)
    return h

def mach_meta(w, d, insert, desc, sysk=None, cells=(1, 1)):
    return dict(family='machine', auto=True, insert=insert, desc=desc, sys=sysk, cells=list(cells), foot=[w, d],
                catch=[('floor', -w / 2 - .5, w / 2 + .5, -d / 2 - .5, d / 2 + .5)])

def M_cellrack(m):
    z = skid(m, 1.2, .7)
    for x in (-.55, .55):
        for y in (-.28, .28): box(.05, .05, 1.15, (x, y, z + .575), m['frame'], bevel=.006)
    for zz in (z + .02, z + .58, z + 1.14): box(1.15, .6, .03, (0, 0, zz), m['frame_dk'], bevel=.004)
    for row, zz in enumerate((z + .04, z + .6)):
        for i in range(4):
            x = -.42 + i * .28
            box(.22, .44, .46, (x, 0, zz + .23), m['bluegrey'], bevel=.02)
            box(.2, .02, .06, (x, -.23, zz + .4), m['cellcap'], bevel=.004)
            box(.1, .025, .025, (x, -.235, zz + .3), m['orange'], bevel=.005)
            box(.03, .006, .015, (x - .06, -.232, zz + .1), m['scr_g'] if (i + row) % 3 else m['scr_a'], bevel=0)
    box(1.1, .06, .04, (0, .2, z + 1.2), m['cellcap'], bevel=.004)                                 # bus bar
    rod((.5, .25, z + 1.2), (.5, .25, -.02), .03, m['frame_dk']); cyl(.034, .06, (.5, .25, .9), SC(m, 'PWR'), None, 12, 0)
    plate(-.3, -.302, z + 1.08, m, .2, .05)
    return mach_meta(1.2, .7, 'cellrack', 'Power cell rack (S skid)', 'PWR')

def M_pump(m):
    z = skid(m, 1.2, .7)
    cyl(.2, .55, (-.2, 0, z + .3), m['bluegrey'], (0, 90, 0), 24, .01)
    for k in range(8): torus(.2, .012, (-.42 + k * .065, 0, z + .3), m['frame_dk'], (0, 90, 0), 24, 6)
    cyl(.24, .2, (.25, 0, z + .3), m['sys_CLN'], (0, 90, 0), 24, .01)
    cyl(.26, .05, (.14, 0, z + .3), m['frame'], (0, 90, 0), 24, .004)
    tube([(.3, -.05, z + .5), (.3, -.05, z + .75), (.45, -.05, z + .9), (.45, -.05, -.05)], .05, m['steel'], 8)
    tube([(.42, .1, z + .3), (.55, .1, z + .3), (.55, .1, -.05)], .05, m['steel'], 8)
    for p in ((.45, -.05, .5), (.55, .1, .35)): cyl(.056, .06, p, SC(m, 'CLN'), None, 14, 0)
    box(.2, .12, .28, (-.4, -.25, z + .3), m['frame_dk'], bevel=.01)
    cyl(.05, .02, (-.4, -.32, z + .36), m['cream'], (90, 0, 0), 16, .003)
    box(.04, .02, .04, (-.4, -.32, z + .22), m['orange'], bevel=.004)
    plate(-.2, -.205, z + .3, m, .14, .04)
    return mach_meta(1.2, .7, 'pump', 'Coolant pump (S skid)', 'CLN')

def M_scrubber(m):
    z = skid(m, 1.4, 1.2)
    poly_prism(chamf(1.3, 1.5, .12, 0, z + .75), 1.1, m['bluegrey'], (0, 0, 0), bevel=.01)
    poly_prism(chamf(1.0, .5, .05, 0, z + .4), .02, m['frame_dk'], (0, -.56, 0), bevel=.004)
    for j in range(5): poly_prism(obround(.86, .03), .008, m['gasket'], (0, -.572, z + .24 + j * .08), bevel=0)
    for x in (-.35, .35):
        poly_prism(chamf(.5, .75, .04, x, z + 1.08), .02, m['panel'], (0, -.56, 0), bevel=.004)
        box(.16, .03, .03, (x, -.58, z + .8), m['orange'], bevel=.006)
        latch(m, x + .18, z + 1.35, -.572)
    box(.14, .006, .14, (-.55, -.572, z + 1.4), SC(m, 'AIR'), bevel=0)
    cyl(.17, H - z - 1.5, (0, .1, (z + 1.5 + H) / 2), m['gasket'], None, 20, .004)                 # flex duct up
    for k in range(5): torus(.172, .014, (0, .1, z + 1.56 + k * .15), m['frame'], None, 20, 6)
    box(.08, .006, .03, (.5, -.572, z + 1.4), m['scr_g'], bevel=0)
    plate(.2, -.572, z + 1.4, m, .2, .05)
    return mach_meta(1.4, 1.2, 'scrubber', 'Air scrubber (M skid)', 'AIR')

def M_reclaimer(m):
    z = skid(m, 1.4, 1.2)
    cyl(.42, 1.5, (-.2, .1, z + .78), m['steel'], None, 32, .01)
    sph(.42, (-.2, .1, z + 1.53), m['steel'], 1, 1, .35, 24)
    for zz in (z + .3, z + 1.3): torus(.425, .018, (-.2, .1, zz), m['frame_dk'], None, 32, 6)
    box(.05, .02, 1.0, (-.2, -.33, z + .8), m['glass'], bevel=.004)
    box(.06, .006, .45, (-.2, -.342, z + .56), m['sys_WTR'], bevel=0)
    cyl(.13, 1.3, (.42, -.2, z + .65), m['bluegrey'], None, 20, .008)
    cyl(.14, .05, (.42, -.2, z + 1.3), m['frame'], None, 20, .004)
    tube([(.42, -.2, z + 1.35), (.42, -.2, z + 1.5), (.0, .1, z + 1.5), (-.1, .1, z + 1.65)], .035, m['steel'], 8)
    tube([(-.2, -.3, z + .15), (.3, -.45, z + .15), (.5, -.45, -.05)], .04, m['steel'], 8)
    cyl(.045, .06, (.3, -.45, z + .15), SC(m, 'WTR'), (0, 90, 0), 12, 0)
    box(.22, .14, .3, (.45, .3, z + .25), m['frame_dk'], bevel=.01)
    box(.06, .006, .025, (.45, .228, z + .35), m['scr_g'], bevel=0)
    torus(.07, .012, (.0, -.48, z + .3), m['orange'], (90, 0, 0), 20, 6)
    box(.14, .006, .14, (-.2, -.345, z + 1.35), SC(m, 'WTR'), bevel=0)
    return mach_meta(1.4, 1.2, 'reclaimer', 'Water reclaimer (M skid)', 'WTR')

def M_powerplant(m):
    z = skid(m, 2.8, 2.8, .16)
    poly_prism(chamf(2.4, 1.9, .3, 0, z + .95), 2.2, m['bluegrey'], (0, 0, 0), bevel=.015)
    for s in (-1, 1):
        poly_prism(chamf(1.6, .7, .08, 0, z + 1.05), .03, m['frame_dk'], (0, s * 1.11, 0), bevel=.004)
        for j in range(7): poly_prism(obround(1.4, .04), .008, m['gasket'], (0, s * 1.128, z + .78 + j * .09), bevel=0)
    for x in (-.75, .75):
        poly_prism(chamf(.55, .9, .05, x, z + .55), .02, m['panel'], (0, -1.115, 0), bevel=.004)
        box(.03, .03, .16, (x + .2, -1.135, z + .55), m['orange'], bevel=.006)
        box(.14, .004, .14, (x - .17, -1.127, z + .92), SC(m, 'PWR'), bevel=0)
    for k in range(3):                                                                             # cable trunks
        x = -.6 + k * .6
        tube([(x, -1.1, z + 1.75), (x, -1.32, z + 1.6), (x, -1.32, -.05)], .05, m['frame_dk'], 6)
        cyl(.056, .08, (x, -1.32, .5), SC(m, 'PWR'), None, 12, 0)
    for y in (-.5, .5):                                                                            # coolant loops
        tube([(1.2, y, z + 1.2), (1.32, y, z + 1.0), (1.32, y, -.05)], .055, m['steel'], 8)
        cyl(.062, .08, (1.32, y, .45), SC(m, 'CLN'), None, 12, 0)
    poly_prism(chamf(.8, .8, .12, 0, 0), .06, m['frame'], (0, 0, z + 1.93), (90, 0, 0), bevel=.006)  # top hatch
    torus(.08, .012, (0, -.25, z + 1.97), m['orange'], None, 16, 6)
    for k in range(6): rod((-1.205, .6, z + .3 + k * .3), (-1.205, .9, z + .3 + k * .3), .015, m['steel'])
    for y in (.6, .9): box(.04, .04, 1.9, (-1.23, y, z + .95), m['frame'], bevel=.004)
    box(.1, .06, .08, (.9, -1.13, z + 1.7), m['frame_dk'], bevel=.006); box(.06, .01, .04, (.9, -1.165, z + 1.7), m['scr_a'], bevel=0)
    plate(-.1, -1.115, z + 1.6, m, .3, .07)
    return mach_meta(2.8, 2.8, 'powerplant', 'Power plant (L skid, 2 x 2 frames)', 'PWR', (2, 2))

# ================================================================ D. deck pieces (origin = cell centre)
def deck_meta(insert, desc, cells=(1, 1), up=False, **k):
    d = dict(family='deck', auto=True, insert=insert, desc=desc, cells=list(cells), up=up, catch=[]); d.update(k); return d

def plate_with_hole(m, x0, x1, y0, y1, hole):
    o = box(x1 - x0, y1 - y0, .012, ((x0 + x1) / 2, (y0 + y1) / 2, -.006), m['frame_dk'], bevel=.002)
    xa, xb, ya, yb = hole
    cut(o, box(xb - xa, yb - ya, .2, ((xa + xb) / 2, (ya + yb) / 2, 0), None, bevel=0))
    for x in [x0 + .75 * i for i in range(1, int((x1 - x0) / .75))]:
        if not (xa < x < xb): box(.008, y1 - y0, .003, (x, (y0 + y1) / 2, .001), m['dark'], bevel=0)
    return o

def well(m, xa, xb, ya, yb, depth=1.2):
    for (sx, sy, x, y) in ((xb - xa, .02, (xa + xb) / 2, ya), (xb - xa, .02, (xa + xb) / 2, yb), (.02, yb - ya, xa, (ya + yb) / 2), (.02, yb - ya, xb, (ya + yb) / 2)):
        box(sx, sy, depth, (x, y, -depth / 2), m['inside'], bevel=0)
    box(xb - xa, yb - ya, .02, ((xa + xb) / 2, (ya + yb) / 2, -depth), m['dark'], bevel=0)
    box(xb - xa - .01, yb - ya - .01, .01, ((xa + xb) / 2, (ya + yb) / 2, -.285), M('wellvoid', '#0b0c0e', .95, 0, 0), bevel=0)  # shaft read in floor view
    poly_prism([(xa - .03, 0), (xb + .03, 0), (xb + .03, .03), (xa - .03, .03)], .03, m['frame'], (0, ya, -.03), bevel=.003)

def D_ladder(m):
    o = .42
    plate_with_hole(m, -HW, HW, -HW, HW, (-o, o, -o, o)); well(m, -o, o, -o, o)
    for x in (-.22, .22):
        box(.05, .05, 2.2, (x, o - .06, -.1), m['frame'], bevel=.006)                              # stiles to 1.0 above deck
    for k in range(5): rod((-.22, o - .06, -1.05 + k * .28), (.22, o - .06, -1.05 + k * .28), .016, m['steel'])
    tube([(-.22, o - .06, 1.0), (-.22, o - .2, 1.12), (.22, o - .2, 1.12), (.22, o - .06, 1.0)], .025, m['frame'], 0)
    lid = poly_prism(chamf(.86, .86, .1, 0, .43), .05, m['bluegrey'], (0, o + .07, .0), bevel=.006)   # lid open, upright
    box(.12, .03, .04, (0, o + .03, .7), m['orange'], bevel=.006)
    for x in (-.3, .3): box(.1, .08, .06, (x, o + .05, .03), m['frame_dk'], bevel=.006)
    for (sx, sy, x, y) in ((.98, .06, 0, -.46), (.98, .06, 0, .46), (.06, .86, -.46, 0), (.06, .86, .46, 0)):
        box(sx, sy, .03, (x, y, .003), m['frame'], bevel=.004)                                      # hatch coaming ring
    return deck_meta('ladder', 'Ladder trunk down, hatch open', up=True)

def D_stairs(m):
    """Stairwell down, 2 cells along x: steps descend from +x toward -x (first 1.2 m shown)."""
    xa, xb, ya, yb = -1.3, 1.3, -.48, .48
    plate_with_hole(m, -1.5, 1.5, -HW, HW, (xa, xb, ya, yb)); well(m, xa, xb, ya, yb)
    n = 7; rise = .2; run = .2
    for i in range(n):
        x = xb - .1 - i * run; z = -rise * (i + 1)
        box(run + .02, yb - ya - .06, .04, (x - run / 2, 0, z), m['frame'], bevel=.004)
        box(run - .02, yb - ya - .1, .006, (x - run / 2, 0, z + .023), m['gasket'], bevel=0)
    for y in (ya + .03, yb - .03):
        poly_prism([(xb, 0), (xb - n * run - .1, -n * rise - .1), (xb - n * run - .1, -n * rise - .3), (xb, -.2)], .03, m['frame_dk'], (0, y, 0), bevel=.003)
        for x in (xb - .05, xa + 1.2, xa + .05): box(.04, .04, 1.0, (x, y + (.02 if y > 0 else -.02), .5), m['frame'], bevel=.004)
        box(xb - xa, .05, .04, (0, y + (.02 if y > 0 else -.02), 1.0), m['frame'], bevel=.004)
        box(xb - xa, .03, .03, (0, y + (.02 if y > 0 else -.02), .5), m['frame'], bevel=.004)
    poly_prism([(xa - .04, 0), (xa - .04, .2), (xa + .5, .2), (xa + .5, 0)], .02, m['cream'], (0, yb + .05, -.006), bevel=0)
    return deck_meta('stairs', 'Stairwell down (2 cells)', cells=(2, 1), up=True)

def D_tiedown(m):
    P.void_tray(m, pipes=False)
    box(W, W, .012, (0, 0, -.006), m['frame_dk'], bevel=.002)
    for x in (-.375, .375): box(.008, W, .003, (x, 0, .001), m['dark'], bevel=0)
    for y in (-.45, .45):
        box(W, .07, .01, (0, y, .003), m['frame'], bevel=.002)
        for k in range(14): box(.05, .022, .004, (-.65 + k * .1, y, .009), m['gasket'], bevel=0)
    for x in (-.5, .5):
        for y in (-.15, .15):
            box(.14, .08, .01, (x, y, .004), m['steel'], bevel=.002)
            t = torus(.035, .008, (x, y, .012), m['orange'], (0, 90, 0), 14, 6)
    return deck_meta('tiedown', 'Cargo deck: tie-down track + D-rings')

def D_drain(m):
    P.void_tray(m, pipes=False)
    o = box(W, W, .012, (0, 0, -.006), m['frame_dk'], bevel=.002)
    cut(o, box(.3, .3, .2, (0, 0, 0), None, bevel=0))
    box(.008, W, .003, (-.75 + .75, 0, .001), m['dark'], bevel=0)
    box(.34, .34, .02, (0, 0, -.01), m['frame'], bevel=.003)
    for k in range(6): box(.008, .28, .015, (-.125 + k * .05, 0, -.006), m['steel'], bevel=0)
    sph(.45, (0, 0, .001), m['stain'], 1, 1, .004, 20)
    return deck_meta('drain', 'Deck drain')

def D_rail(m):
    y = -HW + .03
    for x in (-.7, 0, .7): box(.045, .045, 1.0, (x, y, .5), m['frame'], bevel=.004)
    box(1.5, .05, .045, (0, y, 1.0), m['frame'], bevel=.006)
    box(1.5, .03, .03, (0, y, .52), m['frame'], bevel=.004)
    box(1.5, .015, .1, (0, y, .05), m['frame_dk'], bevel=.003)
    for x in (-.7, 0, .7): box(.1, .1, .015, (x, y, .007), m['steel'], bevel=.002)
    return deck_meta('rail', 'Deck edge railing (near edge of a cell)', up=True)

def D_liftdeck(m):
    """Cargo lift platform, 2 x 2 cells, guide posts to the deckhead."""
    S = 2.8
    box(3.0, 3.0, .012, (0, 0, -.006), m['frame_dk'], bevel=.002)
    poly_prism(chamf(S, S, .25, 0, 0), .02, m['bluegrey'], (0, 0, .002), (90, 0, 0), bevel=.004)
    for k in range(-3, 4):
        box(S - .4, .008, .004, (0, k * .35, .014), m['frame_dk'], bevel=0)
    for x in (-1.0, 1.0):
        for y in (-1.0, 1.0): torus(.04, .009, (x, y, .02), m['orange'], (0, 90, 0), 14, 6)
    for x in (-1.45, 1.45):
        for y in (-1.45, 1.45):
            box(.12, .12, H, (x, y, H / 2), m['frame'], bevel=.008)
            box(.06, .04, H - .2, (x - .07 * (1 if x > 0 else -1), y, H / 2), m['steel'], bevel=.004)
    box(.2, .2, 1.0, (1.3, -1.7 + .25, .5), m['frame_dk'], bevel=.01)
    box(.04, .04, .18, (1.3, -1.48 + .02, .9), m['orange'], bevel=.006)
    box(.08, .006, .04, (1.3, -1.343, .8), m['scr_a'], bevel=0)
    return deck_meta('liftdeck', 'Cargo lift deck (2 x 2 cells)', cells=(2, 2), up=True)

# ================================================================ E. wall states (whole wall modules)
def open_panel_guts(m, k, yf=0., cx=0., cz=1.36):
    """What shows inside an open service box, per system."""
    s = SC(m, k); y = yf - .03
    if k == 'PWR':
        for i in range(4): box(.08, .04, .16, (cx - .18 + i * .12, y, cz + .1), m['cream'], bevel=.004); box(.05, .01, .03, (cx - .18 + i * .12, y - .02, cz + .15), s, bevel=0)
        for i in range(3): rod((cx - .2 + i * .2, y, cz - .3), (cx - .2 + i * .2, y, cz - .05), .012, s)
    elif k == 'DAT':
        for i in range(3): box(.12, .015, .4, (cx - .15 + i * .15, y, cz), m['c4'], bevel=.002); box(.1, .02, .03, (cx - .15 + i * .15, y - .01, cz + .15), s, bevel=0)
    elif k == 'AIR':
        box(.4, .05, .45, (cx, y, cz), s, bevel=.01)
        for j in range(6): box(.36, .01, .012, (cx, y - .03, cz - .18 + j * .07), m['gasket'], bevel=0)
    else:
        tube([(cx - .3, y, cz - .1), (cx - .05, y, cz - .1), (cx - .05, y, cz + .15), (cx + .3, y, cz + .15)], .03, m['steel'], 0)
        for p in ((cx - .2, y, cz - .1), (cx + .2, y, cz + .15)): cyl(.034, .05, p, s, (0, 90, 0), 12, 0)
        cyl(.04, .05, (cx - .05, y - .03, cz + .02), m['frame_dk'], (90, 0, 0), 12, .003)
        torus(.05, .008, (cx - .05, y - .06, cz + .02), m['orange'], (90, 0, 0), 16, 6)
        cyl(.05, .02, (cx + .18, y - .01, cz - .15), m['cream'], (90, 0, 0), 16, .003)               # gauge
    box(.1, .006, .04, (cx + .17, yf - .022, cz + .26), m['scr_a'], bevel=0)                       # fault lamp

def M_open(kind, k):
    def f(m):
        if kind == 'H': hull_shell(m); hull_rib(m); hull_head(m); hull_bolts(m)
        else: flat_shell(m); flat_bolts(m); flat_head(m)
        P.service_panel(m, k, open_=True)
        open_panel_guts(m, k)
        return dict(family='hull' if kind == 'H' else 'flat', insert='service_open', sys=k, auto=True,
                    desc=f'{"Hull" if kind == "H" else "Bulkhead"} service panel, OPEN ({k})')
    return f

def scorch(m, cx, cz, r, y=-.003, a=0.):
    import random; R = random.Random(int(cx * 100 + cz * 10))
    pts = []
    for i in range(14):
        t = 2 * math.pi * i / 14; rr_ = r * R.uniform(.55, 1.0)
        pts.append((cx + math.cos(t) * rr_ * 1.2, cz + math.sin(t) * rr_))
    o = poly_prism(pts, .002, m['soot'], (0, y, 0), bevel=0)
    return o

def M_dmg(kind):
    def f(m):
        if kind == 'H':
            parts = hull_shell(m); hull_rib(m); hull_head(m, lamp=False)
        else:
            parts = flat_shell(m); flat_head(m, lamp=False)
        # kick panel stoved in: a bent replacement plate proud of the left kick bay, bolts missing
        k = poly_prism([(-.7, .05), (-.05, .05), (-.05, .86), (-.7, .86)], .012, m['olive'], (0, -.02, 0), bevel=.003)
        k.rotation_euler = (math.radians(-7), 0, math.radians(4))
        box(.5, .006, .03, (-.4, -.06, .42), m['steel'], (0, 18, 0), bevel=0)                        # bare-metal crease
        box(.4, .006, .02, (-.35, -.05, .3), m['steel'], (0, -12, 0), bevel=0)
        scorch(m, .25, 1.5, .32); scorch(m, .35, 1.9, .18)
        box(.3, .006, .2, (.3, -.006, 1.55), m['dark'], (0, 25, 0), bevel=0)                         # cracked corner
        lamp = poly_prism(chamf(.5, .09, .03), .08, m['frame_dk'], (.2, -.06 if kind == 'F' else yl(2.2) - .06, 2.2), bevel=.004)
        lamp.rotation_euler = (0, math.radians(-14), 0)                                               # lamp hanging off one screw
        tube([(.42, -.06, 2.24), (.5, -.12, 1.95), (.38, -.14, 1.7), (.46, -.1, 1.55)], .012, m['gasket'], 6)   # loose cable
        tube([(.47, -.1, 1.56), (.49, -.11, 1.5)], .006, m['copper'], 2)
        for x in (-.6, -.45, -.3): cyl(.008, .004, (x, -.004, .95), m['dark'], (90, 0, 0), 8, 0)       # empty bolt holes
        bolts_row(-.15, .675, .95, 0, m)
        return dict(family='hull' if kind == 'H' else 'flat', insert='damaged', auto=True, desc=f'{"Hull" if kind == "H" else "Bulkhead"} lining, damaged')
    return f

def M_worn(kind):
    def f(m):
        if kind == 'H': hull_shell(m); hull_rib(m); hull_head(m); hull_bolts(m)
        else: flat_shell(m); flat_bolts(m); flat_head(m)
        poly_prism(chamf(.6, .62, .05, -.32, 1.38), .008, m['patch'], (0, -.006, 0), bevel=.002)   # yard patch
        for i in range(5):
            for z in (1.11, 1.65): cyl(.007, .006, (-.56 + i * .12, -.012, z), m['steel'], (90, 0, 0), 8, 0)
        for z in (1.23, 1.38, 1.53):
            for x in (-.6, -.04): cyl(.007, .006, (x, -.012, z), m['steel'], (90, 0, 0), 8, 0)
        t = bpy.data.curves.new('note', 'FONT'); t.body = 'SEAL CHKD 14/3  R.'; t.size = .05; t.extrude = .0005
        o = bpy.data.objects.new('note', t); link(o); t.materials.append(m['pencil'])
        o.location = (.05, -.004, 1.2); o.rotation_euler = (math.radians(90), math.radians(-4), 0)
        t2 = bpy.data.curves.new('note2', 'FONT'); t2.body = 'DONT FORCE  - T'; t2.size = .04; t2.extrude = .0005
        o2 = bpy.data.objects.new('note2', t2); link(o2); t2.materials.append(m['pencil'])
        o2.location = (.08, -.004, 1.12); o2.rotation_euler = (math.radians(90), math.radians(3), 0)
        for (x, z, w) in ((-.3, .18, .28), (.1, .1, .22), (.4, .25, .3), (.25, .06, .18)):             # boot scuffs
            box(w, .004, .05, (x, -.003, z), m['soot'], (0, 12, 0), bevel=0)
        box(1.3, .006, .012, (0, -.042, .925), m['steel'], bevel=0)                                    # rail worn bare on top
        return dict(family='hull' if kind == 'H' else 'flat', insert='worn', auto=True, desc=f'{"Hull" if kind == "H" else "Bulkhead"} lining, well used')
    return f

# ================================================================ registry
NEW = {}
for n, fn in dict(B_bunk=B_bunk, B_bunk_up=B_bunk_up, B_bunks2=B_bunks2, B_jumpseats=B_jumpseats, B_jumpseats_up=B_jumpseats_up,
                  B_table=B_table, B_lockers=B_lockers, B_suitrack=B_suitrack, B_toolboard=B_toolboard, B_shelf=B_shelf,
                  B_emlocker=B_emlocker, B_firepoint=B_firepoint, B_desk=B_desk, B_crewboard=B_crewboard,
                  B_junction=B_junction, B_scrubwall=B_scrubwall, B_tankwall=B_tankwall).items(): NEW[n] = fn
for k in SYSC: NEW['B_pipe_' + k] = (lambda kk: (lambda m: pipe_drop(m, kk)))(k)
NEW['B_pipe_WTR_leak'] = lambda m: pipe_drop(m, 'WTR', leak=True)
for n, fn in dict(M_cellrack=M_cellrack, M_pump=M_pump, M_scrubber=M_scrubber, M_reclaimer=M_reclaimer, M_powerplant=M_powerplant).items(): NEW[n] = fn
for n, fn in dict(D_ladder=D_ladder, D_stairs=D_stairs, D_tiedown=D_tiedown, D_drain=D_drain, D_rail=D_rail, D_liftdeck=D_liftdeck).items(): NEW[n] = fn
for k in SYSC:
    NEW['H_open_' + k] = M_open('H', k); NEW['F_open_' + k] = M_open('F', k)
for kd in ('H', 'F'):
    NEW[kd + '_dmg'] = M_dmg(kd); NEW[kd + '_worn'] = M_worn(kd)
P.MODULES.update(NEW)
P.VIEWS['TOP90'] = (90, False); P.VIEWS['UP'] = (0, 'up'); P.VIEWS['UP90'] = (90, 'up')

_vf = P.views_for
def views_for(name):
    if name.startswith('B_') or name.startswith('M_'): return ['FR', 'FL'], {}
    if name.startswith('D_'):
        if name in ('D_ladder', 'D_stairs'): return ['TOP', 'TOP90', 'UP', 'UP90'], {}
        if name == 'D_rail': return ['UP', 'UP90'], {}
        if name == 'D_liftdeck': return ['TOP', 'UP'], {}
        return ['TOP'], {}
    if name in NEW and name[0] == 'H': return ['FR', 'FL'], {'NRc': 'H_plain__NRc', 'NLc': 'H_plain__NLc'}
    if name in NEW and name[0] == 'F':
        if name == 'F_dmg' or name == 'F_worn': return ['FR', 'FL', 'FRc', 'FLc'], {}
        return ['FR', 'FL'], {'FRc': 'F_plain__FRc', 'FLc': 'F_plain__FLc'}
    return _vf(name)
P.views_for = views_for
BATCH2 = list(NEW)
