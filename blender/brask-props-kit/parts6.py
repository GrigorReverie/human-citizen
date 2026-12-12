"""Brask props kit batch 6: living quarters, wash, armoury, survey, prep/EVA, hold, hand-held items."""
from parts5 import *

def mattress(m, x, y, z, L, W, t=.16, col=None):
    box(L, W, t, (x, y, z + t / 2), col or M('mattress', '#9aa3a6', .85, 0, .2), bevel=.05, seg=3)

def blanket(m, x, y, z, L, W, col='#4f5d6b'):
    box(L, W, .05, (x, y, z + .025), M('blanket' + col, col, .9, 0, .25), bevel=.03, seg=3)

def chair(m, x, y, rz=0, col=None):
    o = grp(lambda: (cyl(.25, .03, (0, 0, .015), m['frame_dk'], None, 5, .004), cyl(.035, .4, (0, 0, .23), m['steel'], None, 12),
                     box(.48, .46, .08, (0, 0, .47), col or m['leather'], bevel=.03, seg=3),
                     box(.46, .08, .5, (0, .22, .78), col or m['leather'], (-8, 0, 0), bevel=.03, seg=3),
                     box(.04, .06, .3, (0, .24, .55), m['frame_dk'], bevel=.006)))
    for ob in o: rot_about(ob, (0, 0), rz)
    for ob in o: ob.location.x += x; ob.location.y += y

# ============================================================ CAPTAIN + CREW LIVING
def p_capbed(m):
    hull_bay(m, 3.0, 2.4, mid_rib=True)
    y = wy(.5); L, W = 2.1, 1.45
    box(L, W, .42, (0, y - W / 2, .21), m['bluegrey'], bevel=.02)
    for x in (-.55, .55): box(.8, .02, .26, (x, y - W - .005, .2), m['frame'], bevel=.01); box(.2, .02, .03, (x, y - W - .02, .26), m['steel'], bevel=.004)
    mattress(m, 0, y - W / 2, .42, L - .06, W - .06, .18, M('sheet', '#d8d2c2', .9, 0, .15))
    blanket(m, .25, y - W / 2 - .02, .6, L - .6, W - .02, '#56606c')
    for k in (-.25, .25): box(.32, .5, .14, (-.78, y - W / 2 + k * 1.4, .67), M('pillow', '#e4ddcc', .95, 0, .1), bevel=.05, seg=3)
    for x in (-.3, .5): box(.05, W + .04, .02, (x, y - W / 2, .66), m['canvas'], bevel=.004)   # sleep straps (0G)
    box(2.4, .28, .04, (0, wy(1.25) - .14, 1.25), m['frame_dk'], bevel=.008)              # shelf in the curve
    for i, c in enumerate(('#7d4f3a', '#3f5a6b', '#7a6a3a', '#4b4b4b')): box(.05, .18, .22, (-.9 + i * .07, wy(1.3) - .14, 1.38), M('book' + c, c, .7, 0, .2), bevel=.006)
    mug(m, -.2, wy(1.3) - .12, 1.27, m['c2'])
    box(.06, .03, .03, (.5, wy(1.6) - .1, 1.6), m['frame_dk'], bevel=.006)
    tube([(.5, wy(1.6) - .1, 1.6), (.6, wy(1.6) - .3, 1.55), (.7, wy(1.6) - .4, 1.45)], .01, m['frame_dk'], 0)
    cyl(.05, .06, (.7, wy(1.6) - .42, 1.42), m['frame'], (30, 0, 0), 14, .004); cyl(.04, .01, (.7, wy(1.6) - .43, 1.4), m['lamp'], (30, 0, 0), 14, 0)
    box(.36, .03, .24, (1.1, wy(1.4) - .02, 1.4), m['frame_dk'], bevel=.01); box(.3, .008, .18, (1.1, wy(1.4) - .036, 1.4), m['scr_a'], bevel=0)
    return dict(fig=(1.9, -1.9), desc="Captain's bed (built in, drawers, shelf)", size='2.1 x 1.45 m, mattress top 0.6 m')

def p_capdesk(m):
    hull_bay(m, 3.0, 2.0, mid_rib=True)
    y = wy(.76); Z = .76
    box(1.7, .72, .05, (0, y - .36, Z), M('deskwood', '#6b5039', .55, 0, .25), bevel=.01)
    box(.5, .66, Z - .02, (.55, y - .35, (Z - .02) / 2), m['bluegrey'], bevel=.015)
    for k in range(3): box(.42, .02, .2, (.55, y - .69, .14 + k * .23), m['frame'], bevel=.006); box(.12, .02, .02, (.55, y - .705, .2 + k * .23), m['steel'], bevel=.003)
    box(.06, .6, Z - .02, (-.82, y - .35, (Z - .02) / 2), m['frame_dk'], bevel=.006)
    box(1.0, .04, .55, (-.1, wy(1.25) - .03, 1.25), m['frame_dk'], bevel=.012); box(.92, .01, .47, (-.1, wy(1.25) - .052, 1.25), m['scr_g'], bevel=0)
    box(.42, .14, .015, (-.15, y - .45, Z + .033), m['c5'], bevel=.004)
    box(.3, .22, .008, (.25, y - .45, Z + .03), m['cream'], (0, 0, 8), bevel=0)
    mug(m, -.6, y - .25, Z + .025, m['c2'])
    box(.2, .14, .04, (-.55, y - .55, Z + .045), m['frame'], bevel=.008)   # a small model ship as a keepsake
    chair(m, -.1, y - 1.05, 180, M('capleather', '#4a3a2e', .55, 0, .15))
    box(1.4, .06, .03, (-.1, y - 1.05, .015), m['steel'], bevel=.003)       # chair floor track
    return dict(fig=(1.9, -1.6), desc="Captain's desk with wall screen + chair", size='1.7 x 0.72 m desk at 0.76 m')

def p_charttable(m):
    L, W, Z = 1.8, 1.1, .76
    box(.5, .4, Z - .05, (0, 0, (Z - .05) / 2), m['frame_dk'], bevel=.02)
    box(.9, .6, .05, (0, 0, .025), m['frame_dk'], bevel=.01)
    box(L, W, .06, (0, 0, Z), m['frame'], bevel=.015)
    chart = M('chart', '#d9cfae', .8, 0, .2)
    box(L - .14, W - .14, .01, (0, 0, Z + .035), chart, bevel=0)
    ink = M('chartink', '#5b5140', .8, 0, 0)
    import random; r = random.Random(5)
    for i in range(9):
        a = r.uniform(0, math.pi); l = r.uniform(.2, .6)
        box(l, .006, .002, (r.uniform(-.5, .5), r.uniform(-.3, .3), Z + .041), ink, (0, 0, math.degrees(a)), bevel=0)
    for (x, y) in ((-.3, .1), (.25, -.18), (.5, .2)): cyl(.03, .003, (x, y, Z + .042), m['red'], None, 12, 0)
    for (x, y, rz) in ((-.55, -.85, 0), (.55, -.85, 0), (-.55, .85, 180), (.55, .85, 180)): chair(m, x, y, rz)
    return dict(fig=(1.6, -1.4), desc='Chart table for four (paper charts under glass)', size='1.8 x 1.1 m at 0.76 m')

def p_safe(m):
    hull_bay(m, 1.5)
    z = 1.05; y = wy(z)
    rr_panel(m, .5, .5, 0, z, m['frame_dk'], .3, .03)
    box(.42, .02, .42, (0, y - .02, z), m['inside'], bevel=0)
    box(.1, .1, .02, (-.05, y - .15, z - .14), m['crate'], bevel=.004); box(.12, .08, .06, (.08, y - .15, z - .17), m['yellow'], bevel=.006)
    def door():
        box(.44, .05, .44, (0, y - .33, z), m['bluegrey'], bevel=.01)
        cyl(.05, .03, (.08, y - .37, z + .05), m['steel'], (90, 0, 0), 20, .004)
        box(.1, .01, .12, (-.1, y - .36, z + .05), m['scr_a'], bevel=0)
        box(.04, .04, .12, (.15, y - .37, z - .12), m['steel'], bevel=.006)
    for o in grp(door): rot_about(o, (-.22, y - .33), -105)
    return dict(fig=(1.25, -.8), desc='Wall safe (door ajar)', size='0.5 x 0.5 x 0.3 m at 1.05 m')

def p_head(m):
    hull_bay(m, 1.5)
    y = wy(.5)
    box(.42, .5, .42, (0, y - .25, .21), m['white'], bevel=.06, seg=3)
    box(.44, .52, .04, (0, y - .27, .44), m['frame'], bevel=.02, seg=2)
    lid = box(.44, .52, .03, (0, 0, 0), m['white'], bevel=.02, seg=2); lid.location = (0, y + .0, .72); lid.rotation_euler = (math.radians(-78), 0, 0)
    cyl(.14, .01, (0, y - .28, .463), m['dark'], None, 24, 0)
    tube([(.25, y - .1, .9), (.35, y - .2, .7), (.3, y - .3, .5)], .025, m['rubber'], 8)   # suction hose
    box(.12, .1, .2, (.25, y - .06, 1.0), m['frame_dk'], bevel=.01)
    for x in (-.15, .15): box(.08, .05, .02, (x, y - .62, .01), m['canvas'], bevel=.004)   # foot loops on the floor plate edge
    box(.06, .1, .25, (-.45, y - .06, .9), m['white'], bevel=.01); cyl(.06, .12, (-.45, y - .12, 1.0), m['cream'], (0, 90, 0), 16, .004)
    box(.08, .02, .05, (.3, wy(1.2) - .02, 1.2), m['frame_dk'], bevel=.006)
    lit_strip(m, -.5, .5, 1.9)
    return dict(fig=(1.25, -.9), desc='Head (vacuum toilet, lid up)', size='0.42 x 0.5 m, seat at 0.44 m')

def p_shower(m):
    W = .95; H = 2.15
    box(W + .1, W + .1, .08, (0, 0, .04), m['frame_dk'], bevel=.01)
    box(W - .1, W - .1, .01, (0, 0, .085), m['steel'], bevel=0)
    for k in range(8): box(.012, W - .2, .006, (-.35 + k * .1, 0, .092), m['dark'], bevel=0)
    for (x, y, lx, ly) in ((0, W / 2, W, .05), (-W / 2, 0, .05, W)): box(lx, ly, H, (x, y, H / 2), m['white'], bevel=.01)
    box(.05, W, H, (W / 2, 0, H / 2), m['white'], bevel=.01)
    box(W, W, .06, (0, 0, H + .03), m['white'], bevel=.01)
    frost = M('frost', '#c9d6d9', .3, 0, .05)
    d = box(.5, .03, H - .2, (-.22, -W / 2, H / 2 + .02), frost, bevel=.006)
    box(.5, .04, .04, (-.22, -W / 2, H - .05), m['frame'], bevel=.004)
    box(.04, .04, .3, (.0, -W / 2 - .02, 1.1), m['steel'], bevel=.004)
    cyl(.07, .03, (.2, W / 2 - .12, 1.95), m['steel'], (60, 0, 0), 20, .004)
    tube([(.2, W / 2 - .03, 2.05), (.2, W / 2 - .1, 1.97)], .015, m['steel'], 0)
    box(.18, .04, .1, (-.2, W / 2 - .04, 1.2), m['frame_dk'], bevel=.008); cyl(.02, .02, (-.25, W / 2 - .07, 1.2), m['red'], (90, 0, 0), 10, 0); cyl(.02, .02, (-.15, W / 2 - .07, 1.2), m['c2'], (90, 0, 0), 10, 0)
    box(.4, .04, .04, (.25, W / 2 - .04, .2), m['frame_dk'], bevel=.004)              # vacuum return slot
    return dict(fig=(1.0, -1.0), desc='Shower cubicle (frosted door, vacuum drain)', size='0.95 x 0.95 x 2.2 m')

def p_sink(m):
    hull_bay(m, 1.5)
    z = .85; y = wy(z)
    box(.7, .45, .14, (0, y - .225, z), m['white'], bevel=.04, seg=3)
    cyl(.17, .06, (0, y - .23, z + .05), m['frame_dk'], None, 28, .01)
    tube([(0, y - .03, z + .2), (0, y - .1, z + .26), (0, y - .18, z + .2)], .015, m['steel'], 8)
    box(.07, .05, .05, (.12, y - .03, z + .1), m['steel'], bevel=.008)
    box(.55, .02, .45, (0, wy(1.45) - .02, 1.45), M('mirror', '#b8c4c8', .05, .6, 0), bevel=.006)
    box(.6, .03, .5, (0, wy(1.45) - .005, 1.45), m['frame'], bevel=.008)
    box(.06, .03, .03, (-.4, y - .06, z + .25), m['steel'], bevel=.004); box(.04, .1, .35, (-.42, y - .1, z + .05), M('towel', '#6c8c86', .95, 0, .2), bevel=.012)
    cyl(.025, .1, (.25, y - .08, z + .12), m['c3'], None, 12, .004)
    box(.7, .3, .03, (0, y - .15, .35), m['frame'], bevel=.006)
    return dict(fig=(1.25, -.8), desc='Wash basin + mirror (closed basin, 0G safe)', size='0.7 x 0.45 m at 0.85 m')

def p_bench(m):
    hull_bay(m, 3.0, mid_rib=True)
    y = wy(.45)
    box(2.4, .5, .4, (0, y - .25, .2), m['bluegrey'], bevel=.02)
    for x in (-.8, 0, .8): box(.7, .02, .3, (x, y - .505, .2), m['frame'], bevel=.008); box(.16, .02, .03, (x, y - .52, .28), m['steel'], bevel=.004)
    for x in (-.8, 0, .8):
        box(.76, .48, .09, (x, y - .26, .45), m['leather'], bevel=.03, seg=3)
        box(.76, .08, .48, (x, wy(.85) - .05, .8), m['leather'], (-8, 0, 0), bevel=.03, seg=3)
    for x in (-.4, .4): box(.08, .2, .06, (x, wy(1.25) - .1, 1.2), m['frame_dk'], bevel=.008); cyl(.04, .05, (x, wy(1.25) - .12, 1.24), m['frame'], None, 12, .004)
    mug(m, .4, wy(1.25) - .12, 1.23, m['c2'])
    return dict(fig=(2.0, -1.0), desc='Padded bench with lockers under (crew commons, prep)', size='2.4 x 0.5 m, seat at 0.48 m')

def p_screenwall(m):
    hull_bay(m, 3.0, mid_rib=True)
    z = 1.35; y = wy(z)
    box(1.9, .05, 1.0, (0, y - .03, z), m['frame_dk'], bevel=.012)
    scr = M('screenimg', '#2a3a44', .2, 0, 0, emit='#6f97a8', estr=1.4)
    box(1.8, .01, .9, (0, y - .06, z), scr, bevel=0)
    for x in (-1.1, 1.1): box(.16, .08, .7, (x, wy(1.2) - .05, 1.2), m['c5'], bevel=.02)
    box(1.9, .3, .04, (0, wy(.7) - .15, .7), m['frame_dk'], bevel=.008)
    for i in range(3): box(.14, .1, .04, (-.4 + i * .18, wy(.7) - .15, .74), [m['red'], m['c2'], m['c3']][i], (0, 0, i * 9), bevel=.006)
    box(.3, .2, .05, (.5, wy(.7) - .15, .745), m['canvas'], bevel=.01)
    return dict(fig=(2.0, -1.0), desc='Screen wall: display, speakers, game shelf', size='1.8 x 0.9 m screen at 1.35 m')

# ============================================================ ARMOURY
def rifle(m, x, y, z, rz=0, L=.95):
    o = grp(lambda: (box(L, .05, .08, (0, 0, 0), m['c5'], bevel=.01), box(.25, .045, .16, (-L / 2 + .1, 0, -.05), m['c5'], (0, -10, 0), bevel=.012),
                     box(.05, .04, .14, (.05, 0, -.09), m['c5'], (0, 15, 0), bevel=.008), cyl(.015, .3, (L / 2 + .12, 0, .01), m['frame_dk'], (0, 90, 0), 10),
                     box(.2, .04, .05, (.1, 0, .07), m['frame_dk'], bevel=.008)))
    for ob in o: rot_about(ob, (0, 0), 0); ob.rotation_euler.y += math.radians(rz); ob.location = (ob.location.x + x, ob.location.y + y, ob.location.z + z)

def p_weaponrack(m):
    hull_bay(m, 3.0, mid_rib=True)
    y = wy(1.1) - .05
    rr_panel(m, 2.4, 1.3, 0, 1.15, m['frame_dk'], .04, .06)
    for i in range(4):
        x = -.9 + i * .4
        o = grp(lambda: (box(.05, .05, .95, (0, 0, 0), m['c5'], bevel=.01), box(.04, .16, .25, (0, -.06, -.35), m['c5'], bevel=.012),
                         box(.04, .14, .05, (0, -.08, .1), m['c5'], bevel=.008), cyl(.013, .25, (0, 0, .6), m['frame_dk'], None, 10),
                         box(.04, .05, .2, (0, .06, .05), m['frame_dk'], bevel=.008)))
        for ob in o: ob.location = (ob.location.x + x, ob.location.y + y - .08, ob.location.z + 1.05)
        box(.12, .06, .04, (x, y - .05, 1.42), m['steel'], bevel=.006); box(.12, .06, .04, (x, y - .05, .78), m['steel'], bevel=.006)
    tube([(-1.15, y - .14, 1.6), (.5, y - .14, 1.6)], .018, m['steel'], 0)          # locking bar
    box(.08, .06, .12, (-1.15, y - .12, 1.6), m['red'], bevel=.008)
    for i in range(2):
        x = .75 + i * .3
        box(.22, .04, .14, (x, y - .05, 1.25), m['c5'], bevel=.012); box(.04, .04, .1, (x - .07, y - .05, 1.15), m['c5'], bevel=.006)
    box(2.2, .45, .3, (0, wy(.4) - .23, .3), m['bluegrey'], bevel=.02)                 # ammo drawers
    for x in (-.75, 0, .75): box(.6, .02, .2, (x, wy(.4) - .46, .3), m['frame'], bevel=.008); box(.14, .02, .03, (x, wy(.4) - .475, .36), m['steel'], bevel=.004)
    status_lamp(m, 1.15, y - .05, 1.7, m['scr_a'])
    return dict(fig=(2.0, -1.0), desc='Weapon rack: 4 long guns + 2 sidearms, locking bar', size='2.4 x 1.3 m board, ammo drawers under')

def p_chargebench(m):
    hull_bay(m, 3.0, mid_rib=True)
    Z = .85; y = wy(Z)
    box(2.4, .55, .06, (0, y - .28, Z), m['steel'], bevel=.01)
    for x in (-1.0, 1.0): poly_prism([(0, 0), (0, .45), (.5, 0)], .05, m['frame'], (x, y, Z - .03), (0, 0, -90), bevel=.006)
    for i in range(5):
        x = -.9 + i * .38
        box(.3, .3, .06, (x, y - .25, Z + .06), m['frame_dk'], bevel=.008)
        box(.2, .14, .22, (x, y - .25, Z + .2), m['ochre'] if i != 4 else m['c5'], bevel=.02)
        for j in range(4): cyl(.006, .01, (x - .06 + j * .04, y - .325, Z + .1), m['scr_g'] if j <= i % 4 else m['dark'], (90, 0, 0), 8, 0)
    box(.5, .3, .45, (.95, y - .25, Z + .26), m['suit_dk'], bevel=.04)              # suit pack on its cradle
    tube([(.95, y - .1, Z + .5), (.95, y + .0, Z + .7), (.8, wy(1.3) - .05, 1.3)], .015, m['c5'], 8)
    box(2.2, .04, .25, (0, wy(1.4) - .03, 1.4), m['frame_dk'], bevel=.01)
    for i in range(10): cyl(.012, .01, (-.9 + i * .2, wy(1.4) - .055, 1.4), m['cream'], (90, 0, 0), 10, 0)
    return dict(fig=(2.0, -1.0), desc='Charging bench: 5 power packs + suit pack', size='2.4 x 0.55 m at 0.85 m')

# ============================================================ SURVEY
def p_scanstation(m):
    hull_bay(m, 3.0, mid_rib=True)
    Z = .76; y = wy(Z)
    box(1.9, .7, .06, (0, y - .35, Z), m['frame'], bevel=.012)
    box(.6, .6, Z - .03, (-.6, y - .33, (Z - .03) / 2), m['bluegrey'], bevel=.015)
    for x, scr in ((-.45, m['scr_g']), (.45, 'map')):
        box(.8, .04, .5, (x, wy(1.3) - .03, 1.3), m['frame_dk'], bevel=.012)
        if scr == 'map':
            box(.72, .01, .42, (x, wy(1.3) - .055, 1.3), M('scanmap', '#20302a', .3, 0, 0, emit='#c8a456', estr=1.2), bevel=0)
        else: box(.72, .01, .42, (x, wy(1.3) - .055, 1.3), scr, bevel=0)
    cyl(.05, .1, (.3, y - .5, Z + .08), m['frame_dk'], None, 16, .008); cyl(.015, .12, (.3, y - .5, Z + .18), m['c5'], None, 10); sph(.03, (.3, y - .5, Z + .25), m['red'])
    box(.4, .15, .02, (-.1, y - .5, Z + .04), m['c5'], bevel=.004)
    box(.25, .2, .14, (.7, y - .3, Z + .1), m['frame'], bevel=.01); sph(.08, (.7, y - .3, Z + .2), m['glass'], 1, 1, .6)   # sample analyser
    chair(m, 0, y - 1.05, 180)
    return dict(fig=(1.9, -1.6), desc='Scanner station: 2 screens, joystick, analyser', size='1.9 x 0.7 m desk at 0.76 m')

def drone(m, x=0, y=0, z=0):
    box(.22, .22, .07, (x, y, z + .06), m['white'], bevel=.025, seg=3)
    for (dx, dy) in ((-.22, -.22), (.22, -.22), (-.22, .22), (.22, .22)):
        tube([(x, y, z + .07), (x + dx, y + dy, z + .08)], .014, m['frame_dk'], 0)
        torus(.11, .012, (x + dx, y + dy, z + .09), m['frame_dk'], None, 24, 6)
        cyl(.02, .04, (x + dx, y + dy, z + .09), m['frame_dk'], None, 10)
        box(.2, .02, .004, (x + dx, y + dy, z + .11), m['c5'], (0, 0, 30), bevel=0)
    sph(.04, (x + .06, y - .08, z + .01), m['frame_dk']); cyl(.025, .01, (x + .06, y - .12, z + .01), m['glass'], (90, 0, 0), 12, 0)
    box(.06, .01, .02, (x - .05, y - .115, z + .07), m['scr_g'], bevel=0)

def p_drone(m):
    drone(m, 0, 0, .05)
    for (dx, dy) in ((-.08, -.08), (.08, -.08), (-.08, .08), (.08, .08)): cyl(.008, .05, (dx, dy, .025), m['frame_dk'], None, 8)
    return dict(fig=None, desc='Survey drone (quad, gimbal camera)', size='0.66 m across, 0.15 m tall')

def p_dronerack(m):
    hull_bay(m, 3.0, mid_rib=True)
    for i, z in enumerate((.55, 1.2)):
        y = wy(z)
        box(2.4, .6, .04, (0, y - .3, z), m['frame_dk'], bevel=.008)
        for j in range(3):
            x = -.8 + j * .8
            if (i, j) != (1, 2): drone(m, x, y - .32, z + .02)
            box(.12, .08, .03, (x, y - .05, z + .035), m['frame'], bevel=.006); cyl(.008, .01, (x + .04, y - .092, z + .04), m['scr_g'] if (i, j) != (1, 2) else m['scr_a'], (90, 0, 0), 8, 0)
    box(2.4, .5, .4, (0, wy(.2) - .25, .2), m['bluegrey'], bevel=.02)
    box(.5, .02, .2, (.7, wy(.2) - .5, .22), m['frame'], bevel=.008)
    return dict(fig=(2.0, -1.0), desc='Drone rack: docks for 6 (5 in, 1 out)', size='2.4 x 0.6 m shelves at 0.55 / 1.2 m')

def p_samplelocker(m):
    W, D, H = .7, .6, 1.85
    body = box(W, D, H, (0, 0, H / 2), m['white'], bevel=.02)
    cut(body, box(W - .1, D, H - .45, (0, -.1, H / 2 + .1), None, bevel=0))
    box(W - .1, .02, H - .45, (0, D / 2 - .06, H / 2 + .1), m['inside'], bevel=0)
    for k in range(5):
        z = .45 + k * .27
        box(W - .12, D - .12, .015, (0, -.03, z), m['steel'], bevel=0)
        for j in range(6): cyl(.018, .12, (-.22 + j * .09, -.05, z + .07), [m['c2'], m['c4'], m['ochre'], m['red']][(j + k) % 4], None, 10, .004)
    for z in (.4, H - .05): box(W, .04, .04, (0, -D / 2 - .01, z), m['frame'], bevel=.006)
    box(.2, .02, .1, (.15, -D / 2 - .01, .25), m['frame_dk'], bevel=.006); box(.14, .006, .05, (.15, -D / 2 - .022, .25), m['scr_g'], bevel=0)
    box(.04, .03, .3, (.3, -D / 2 - .02, 1.1), m['steel'], bevel=.006)
    return dict(fig=(.9, -.6), desc='Cold sample locker (door open)', size='0.7 x 0.6 x 1.85 m, 5 racks')

# ============================================================ PREP / EVA
def suit(m, x, y, z0=0):
    sx, sy = x, y
    sph(.13, (sx, sy, z0 + 1.72), m['suit'], 1, 1, 1.05); cyl(.1, .015, (sx, sy - .05, z0 + 1.72), m['glass'], (90, 0, 0), 20, 0)
    sph(.2, (sx, sy, z0 + 1.36), m['suit'], 1.0, .6, 1.25)
    for s in (-1, 1):
        cyl(.055, .5, (sx + s * .19, sy, z0 + 1.27), m['suit'], (0, s * 8, 0), 12)
        cyl(.07, .78, (sx + s * .08, sy, z0 + .62), m['suit'], None, 12)
        box(.11, .16, .1, (sx + s * .08, sy - .03, z0 + .2), m['suit_dk'], bevel=.02)
    box(.32, .14, .2, (sx, sy, z0 + 1.02), m['suit_dk'], bevel=.02)
    box(.36, .16, .46, (sx, sy + .17, z0 + 1.35), m['suit_dk'], bevel=.04)       # EVA pack

def p_suitlocker(m):
    hull_bay(m, 1.5)
    y = wy(1.0)
    box(.06, .6, 2.1, (-.55, y - .3, 1.05), m['frame'], bevel=.008); box(.06, .06, 2.1, (.55, y - .03, 1.05), m['frame'], bevel=.008)
    box(1.1, .02, 2.0, (0, y - .02, 1.05), m['inside'], bevel=0)
    box(1.16, .6, .06, (0, y - .3, 2.1), m['frame_dk'], bevel=.008)
    box(1.16, .6, .06, (0, y - .3, .03), m['frame_dk'], bevel=.008)
    suit(m, 0, y - .32, .06)
    box(.4, .06, .05, (0, y - .12, 1.66), m['steel'], bevel=.006)
    box(.4, .02, .05, (0, y - .44, .6), m['canvas'], bevel=.004)
    box(.3, .25, .04, (.0, y - .3, 1.98), m['frame'], bevel=.006)
    status_lamp(m, .62, wy(1.9) - .03, 1.9, m['scr_g'])
    return dict(fig=(1.3, -.9), desc='EVA suit bay (suit + pack, charging)', size='1.1 x 0.6 x 2.1 m')

def p_bootwash(m):
    box(1.1, .8, .12, (0, 0, .06), m['frame_dk'], bevel=.012)
    box(1.0, .7, .02, (0, 0, .125), m['steel'], bevel=0)
    for k in range(12): box(.95, .012, .01, (0, -.32 + k * .058, .14), m['dark'], bevel=0)
    for x in (-.25, .25):
        box(.3, .08, .12, (x, .3, .2), m['frame'], bevel=.01)
        for j in range(8): box(.008, .04, .06, (x - .12 + j * .035, .25, .17), M('bristle', '#3c3a33', .9, 0, .2), bevel=0)
    box(.08, .5, .9, (-.55, 0, .55), m['frame'], bevel=.01)
    tube([(-.53, .1, .9), (-.45, .0, .7), (-.4, -.2, .5), (-.5, -.3, .9)], .015, m['rubber'], 8)
    box(.04, .04, .12, (-.5, -.3, .95), m['steel'], bevel=.006)
    for y in (-.2, .1): cyl(.015, .03, (-.5, y, .3), m['steel'], (0, 90, 0), 8)
    box(.2, .02, .1, (-.55, -.26, .8), m['frame_dk'], bevel=.006); box(.14, .006, .05, (-.55, -.272, .8), m['scr_g'], bevel=0)
    return dict(fig=(1.0, -.8), desc='Boot wash: grate, brushes, spray hose', size='1.1 x 0.8 m tray, 0.14 m high')

def p_gearrack(m):
    hull_bay(m, 3.0, mid_rib=True)
    y = wy(1.0) - .04
    box(2.4, .06, .06, (0, y - .02, 1.7), m['frame'], bevel=.006)
    for i, x in enumerate((-.9, -.4)):
        box(.4, .28, .6, (x, y - .16, 1.3), [m['canvas'], m['olive']][i], bevel=.05, seg=3)
        box(.34, .06, .2, (x, y - .32, 1.2), [m['canvas'], m['olive']][i], bevel=.03)
        box(.06, .02, .3, (x - .12, y - .02, 1.55), m['c5'], bevel=.004); box(.06, .02, .3, (x + .12, y - .02, 1.55), m['c5'], bevel=.004)
    for k in range(5): torus(.17, .016, (.15, y - .1, 1.2 + k * .03), m['ochre'], (90, 0, 0), 28, 6)
    for k in range(3): cyl(.015, 1.3, (.55 + k * .08, y - .08, .9), m['steel'], None, 8)
    cyl(.05, .25, (.95, y - .1, 1.45), m['frame_dk'], (90, 0, 0), 14, .006); cyl(.045, .01, (.95, y - .23, 1.45), m['lamp'], (90, 0, 0), 14, 0)
    box(.3, .2, .15, (.95, y - .12, .9), m['red'], bevel=.015); box(.15, .006, .04, (.95, y - .22, .93), m['cream'], bevel=0)
    box(2.4, .45, .3, (0, wy(.3) - .23, .3), m['bluegrey'], bevel=.02)
    for x in (-.8, 0, .8): box(.6, .02, .2, (x, wy(.3) - .46, .3), m['frame'], bevel=.008)
    return dict(fig=(2.0, -1.0), desc='Expedition gear rack: packs, rope, poles, lamp, flares', size='2.4 m wall, hooks at 1.7 m')

# ============================================================ HOLD
def p_tiedown(m):
    box(2.4, .12, .03, (0, 0, .015), m['frame'], bevel=.006)
    box(2.4, .04, .01, (0, 0, .032), m['dark'], bevel=0)
    for k in range(3):
        x = -.8 + k * .8
        box(.12, .14, .04, (x, 0, .04), m['frame_dk'], bevel=.008)
        torus(.05, .012, (x, -.02, .1), m['steel'], (90, 0, 0), 18, 6)
    box(.6, .05, .012, (-.4 + .3, -.25, .006), m['c3'], (0, 0, 20), bevel=.002)
    tube([(.8, -.02, .1), (.85, -.2, .2), (.9, -.5, .45)], .012, m['c3'], 6)
    box(.06, .05, .03, (.9, -.5, .45), m['steel'], bevel=.006)
    box(.5, .5, .4, (.9, -.75, .2), m['crate'], bevel=.015)
    return dict(fig=(1.5, -.9), desc='Floor tie-down rail with sliding rings', size='2.4 m rail, rings every 0.8 m')

def p_cargonet(m):
    hull_bay(m, 3.0, mid_rib=True)
    y = wy(1.0) - .45
    for i in range(3): box(.6, .5, .5 + .2 * (i % 2), (-.8 + i * .8, y + .2, .25 + .1 * (i % 2)), [m['canvas'], m['crate'], m['olive']][i], bevel=.05, seg=3)
    box(.5, .45, .4, (-.4, y + .2, .7 + .2), m['canvas'], bevel=.05, seg=3)
    net = M('net', '#4b4638', .9, 0, .2)
    for k in range(9): tube([(-1.3 + k * .325, y - .07, .05), (-1.3 + k * .325, y - .1, .8), (-1.3 + k * .325, y - .05, 1.5)], .008, net, 6)
    for z in (.1, .45, .8, 1.15, 1.5): tube([(-1.3, y - .08, z), (0, y - .11, z), (1.3, y - .08, z)], .008, net, 6)
    for x in (-1.3, 1.3):
        for z in (.05, 1.5): box(.06, .06, .06, (x, y - .05, z), m['steel'], bevel=.008)
    return dict(fig=(2.0, -1.0), desc='Cargo net over soft bags', size='2.6 x 1.5 m net, hooks on the rails')

# ============================================================ HAND-HELD ITEMS (found in lockers and boxes)
def p_multitool(m):
    box(.12, .03, .02, (0, 0, .012), m['steel'], (0, 0, 10), bevel=.006)
    box(.05, .006, .014, (.07, .01, .012), m['steel'], (0, 0, 25), bevel=.002)
    box(.06, .032, .022, (-.03, 0, .013), m['red'], (0, 0, 10), bevel=.006)
    return dict(fig=None, desc='Multitool', size='0.14 m')

def p_datapad(m):
    box(.2, .28, .015, (0, 0, .008), m['frame_dk'], (0, 0, 15), bevel=.01)
    box(.17, .23, .002, (0, 0, .017), m['scr_g'], (0, 0, 15), bevel=0)
    box(.06, .01, .006, (-.03, -.13, .016), m['c5'], (0, 0, 15), bevel=0)
    return dict(fig=None, desc='Datapad', size='0.2 x 0.28 m')

def p_medkit(m):
    box(.36, .22, .14, (0, 0, .07), m['white'], bevel=.025)
    box(.12, .005, .035, (0, -.112, .08), m['c4'], bevel=0); box(.035, .005, .045, (0, -.112, .118), m['c4'], bevel=0); box(.035, .005, .045, (0, -.112, .042), m['c4'], bevel=0)
    tube([(-.1, 0, .14), (-.1, 0, .18), (.1, 0, .18), (.1, 0, .14)], .01, m['c5'], 0)
    for x in (-.16, .16): box(.03, .23, .02, (x, 0, .13), m['frame_dk'], bevel=.004)
    return dict(fig=None, desc='Portable med kit', size='0.36 x 0.22 x 0.14 m')

def p_torch(m):
    cyl(.025, .2, (0, 0, .03), m['frame_dk'], (0, 90, 15), 16, .004)
    cyl(.035, .05, (.11, .03, .03), m['frame'], (0, 90, 15), 16, .004)
    cyl(.03, .005, (.137, .037, .03), m['lamp'], (0, 90, 15), 16, 0)
    box(.04, .01, .01, (-.02, -.005, .056), m['c5'], (0, 0, 15), bevel=0)
    return dict(fig=None, desc='Torch (hand lamp)', size='0.26 m')

def p_patchkit(m):
    cyl(.07, .28, (0, 0, .14), m['red'], None, 20, .008); cyl(.03, .05, (0, 0, .3), m['dark'], None, 12)
    tube([(0, .02, .31), (.05, .05, .34), (.12, .05, .3)], .008, m['rubber'], 6)
    for i in range(3): box(.2, .2, .006, (.18, -.06 + i * .01, .003 + i * .006), m['ochre'] if i != 1 else m['frame'], (0, 0, i * 12), bevel=.002)
    box(.1, .006, .05, (0, -.071, .15), m['cream'], bevel=0)
    return dict(fig=None, desc='Hull patch kit (foam can + patches)', size='foam can 0.14 x 0.33 m, patches 0.2 m')

def p_cablespool(m):
    for z in (.02, .22): cyl(.15, .02, (0, 0, z), m['frame'], None, 28, .004)
    cyl(.05, .2, (0, 0, .12), m['frame_dk'], None, 16)
    for k in range(5): torus(.1, .02, (0, 0, .05 + k * .035), m['c2'], None, 28, 8)
    tube([(.12, 0, .05), (.25, -.08, .02), (.35, -.04, .01)], .012, m['c2'], 6); box(.04, .025, .02, (.37, -.04, .012), m['steel'], bevel=.004)
    return dict(fig=None, desc='Cable spool with connector', size='0.3 m dia')

def p_fusepack(m):
    box(.3, .2, .08, (0, 0, .04), M('clearbox', '#b7c3c4', .2, 0, .05), bevel=.012)
    for i in range(6): box(.03, .06, .05, (-.1 + i * .04, -.03, .07), [m['red'], m['c3'], m['c2']][i % 3], bevel=.004)
    box(.28, .006, .04, (0, -.101, .05), m['cream'], bevel=0)
    for i in range(2): box(.06, .1, .12, (.25 + i * .09, 0, .06), m['c5'], bevel=.008); box(.03, .02, .03, (.25 + i * .09, -.05, .13), m['cream'], bevel=.003)
    return dict(fig=None, desc='Spare fuses + breakers', size='box 0.3 x 0.2 m, breaker 0.12 m')

def p_filtercart(m):
    box(.4, .3, .1, (0, 0, .05), m['cream'], bevel=.008)
    for k in range(14): box(.012, .28, .02, (-.18 + k * .028, 0, .105), m['frame'], bevel=0)
    for x in (-.2, .2): box(.02, .32, .1, (x, 0, .05), m['frame_dk'], bevel=.004)
    box(.1, .006, .04, (0, -.151, .05), sm('air'), bevel=0)
    cyl(.07, .3, (.4, 0, .07), m['frame'], (90, 0, 0), 18, .006); box(.06, .006, .04, (.4, -.151, .07), sm('water'), bevel=0)
    return dict(fig=None, desc='Air filter + water filter cartridges', size='0.4 x 0.3 m, 0.14 x 0.3 m')

def p_coolantcan(m):
    box(.22, .14, .32, (0, 0, .16), M('coolcan', '#4f7f8c', .45, .1, .3), bevel=.02)
    cyl(.025, .04, (.06, 0, .34), m['frame_dk'], None, 12)
    tube([(-.08, 0, .32), (-.08, 0, .38), (.0, 0, .38), (.0, 0, .32)], .012, m['frame_dk'], 0)
    box(.14, .006, .1, (0, -.071, .18), m['cream'], bevel=0)
    return dict(fig=None, desc='Coolant canister', size='0.22 x 0.14 x 0.4 m')

def p_ingots(m):
    cols = [M('ing_steel', '#8d8f92', .35, .9, .2), M('ing_copper', '#b06a3c', .35, .9, .2), M('ing_ti', '#a8aeb3', .3, .8, .1), M('ing_poly', '#b9a879', .6, 0, .2)]
    k = 0
    for layer in range(3):
        for i in range(3 - layer):
            poly_prism([(-.1, 0), (.1, 0), (.085, .05), (-.085, .05)], .07, cols[k % 4], (-.1 + i * .2 + layer * .1, 0, layer * .052), (0, 0, 0), bevel=.004)
            k += 1
    box(.2, .14, .06, (.42, .05, .03), m['frame_dk'], bevel=.006)
    return dict(fig=None, desc='Material bars (steel, copper, titanium, polymer)', size='0.2 m bars')

def p_ore(m):
    import random; r = random.Random(4)
    box(.5, .36, .22, (0, 0, .11), m['olive'], bevel=.02)
    ore = M('ore', '#6c5a47', .9, 0, .3); ore2 = M('ore2', '#8a6b4a', .8, .2, .3); vein = M('vein', '#c7a24a', .4, .7, .1)
    for i in range(16):
        o = sph(r.uniform(.04, .07), (r.uniform(-.2, .2), r.uniform(-.14, .14), .22 + r.uniform(0, .05)), [ore, ore2, vein][i % 5 // 2 if i % 5 < 4 else 2], r.uniform(.8, 1.3), 1, r.uniform(.6, .9), 6)
    for i in range(3): sph(.05, (.35 + i * .08, -.15 + i * .05, .04), [ore, ore2, vein][i], 1.2, 1, .7, 6)
    return dict(fig=None, desc='Raw ore in a tote', size='tote 0.5 x 0.36 m')

def p_scrap(m):
    import random; r = random.Random(9)
    for i in range(8):
        a = i * 0.8; rr_ = .05 + .1 * (i % 3)
        box(r.uniform(.12, .3), r.uniform(.06, .18), .015, (math.cos(a) * rr_, math.sin(a) * rr_, .008 + .016 * (i // 3)), [m['frame'], m['steel'], m['bluegrey'], m['copper']][i % 4], (0, 0, r.uniform(0, 90)), bevel=.004)
    tube([(-.2, .1, .02), (-.05, .18, .06), (.12, .12, .04), (.22, -.05, .02)], .01, m['c1'], 6)
    cyl(.04, .12, (.2, -.18, .04), m['frame_dk'], (90, 0, 30), 12, .004)
    tube([(-.25, -.1, .006), (-.3, -.2, .006), (-.36, -.18, .006)], .006, m['copper'], 6)
    return dict(fig=None, desc='Scrap bundle (for the recycler)', size='about 0.5 m pile')

def p_plantpot(m):
    cyl(.1, .16, (0, 0, .08), m['bluegrey'], None, 24, .008, .08)
    cyl(.095, .02, (0, 0, .155), M('soil', '#4a3a2a', .9, 0, .3), None, 24, 0)
    plants(m, -.04, .04, -.02, .02, .16, 2, 11, .24)
    box(.1, .01, .03, (0, -.09, .1), m['cream'], (8, 0, 0), bevel=0)
    return dict(fig=None, desc='Potted plant (personal)', size='0.2 m pot')

def p_drinkpouch(m):
    for i, c in enumerate(('#5f8fb0', '#c18a3e')):
        box(.1, .03, .16, (i * .14, 0, .08), M('pouch' + c, c, .5, 0, .1), (0, 0, i * 20), bevel=.012)
        cyl(.012, .03, (i * .14, 0, .175), m['white'], None, 10)
        box(.06, .004, .04, (i * .14, -.017, .08), m['cream'], (0, 0, i * 20), bevel=0)
    return dict(fig=None, desc='Drink pouches (0G, straw cap)', size='0.1 x 0.16 m')

PARTS6 = dict(capbed=p_capbed, capdesk=p_capdesk, charttable=p_charttable, safe=p_safe, head=p_head, shower=p_shower, sink=p_sink,
              bench=p_bench, screenwall=p_screenwall, weaponrack=p_weaponrack, chargebench=p_chargebench,
              scanstation=p_scanstation, dronerack=p_dronerack, drone=p_drone, samplelocker=p_samplelocker,
              suitlocker=p_suitlocker, bootwash=p_bootwash, gearrack=p_gearrack, tiedown=p_tiedown, cargonet=p_cargonet,
              multitool=p_multitool, datapad=p_datapad, medkit=p_medkit, torch=p_torch, patchkit=p_patchkit, cablespool=p_cablespool,
              fusepack=p_fusepack, filtercart=p_filtercart, coolantcan=p_coolantcan, ingots=p_ingots, ore=p_ore, scrap=p_scrap,
              plantpot=p_plantpot, drinkpouch=p_drinkpouch)
