"""Brask props kit batch 5: machinery, workshop + fabricator + stores, grow room."""
from parts4 import *

def skid(m, L, W, h=.12, x=0, y=0):
    for yy in (y - W / 2 + .05, y + W / 2 - .05): box(L, .08, h, (x, yy, h / 2), m['frame_dk'], bevel=.008)
    for xx in (x - L / 2 + .1, x + L / 2 - .1): box(.08, W, h * .8, (xx, y, h * .4), m['frame_dk'], bevel=.006)
    for xx in (x - L / 2 + .05, x + L / 2 - .05):
        for yy in (y - W / 2 + .05, y + W / 2 - .05): box(.12, .12, .015, (xx, yy, .008), m['rubber'], bevel=0)

def lift_eyes(m, pts):
    for p in pts: torus(.03, .008, p, m['steel'], (90, 0, 0), 14, 6)

def tag(m, x, y, z, w=.16, h=.05, k=None, rz=0):
    box(w, .006, h, (x, y, z), m['cream'], (0, 0, rz), bevel=0)
    if k: box(.035, .007, h, (x - w / 2 + .02, y - .001, z), sm(k), (0, 0, rz), bevel=0)

def plants(m, x0, x1, y0, y1, z, n, seed=1, h=.18):
    import random
    r = random.Random(seed); g1 = M('leaf1', '#5f8a3e', .6, 0, .15); g2 = M('leaf2', '#7aa04a', .6, 0, .15); g3 = M('leaf3', '#4b6f36', .6, 0, .15)
    for i in range(n):
        x = x0 + (x1 - x0) * (i + .5) / n + r.uniform(-.02, .02); y = r.uniform(y0, y1)
        hh = h * r.uniform(.7, 1.2)
        cyl(.006, hh * .6, (x, y, z + hh * .3), g3, None, 6, 0)
        for j in range(3):
            sph(hh * r.uniform(.32, .45), (x + r.uniform(-.03, .03), y + r.uniform(-.03, .03), z + hh * (.55 + j * .18)), [g1, g2, g3][(i + j) % 3], 1.0, 1.0, .7, 10)

# ============================================================ MACHINERY
def p_shieldgen(m):
    skid(m, 1.6, 1.3)
    box(1.5, 1.2, .08, (0, 0, .16), m['frame'], bevel=.01)
    for x in (-.55, .55):
        poly_prism([(-.5, 0), (.5, 0), (.4, .35), (-.4, .35)], .1, m['frame_dk'], (x, 0, .2), (0, 0, 90), bevel=.008)
    cyl(.5, 1.2, (0, 0, .78), m['bluegrey'], (0, 90, 0), 40, .02)
    for k in range(9): cyl(.56, .035, (-.48 + k * .12, 0, .78), m['frame_dk'], (0, 90, 0), 40, .006)   # emitter coil rings
    for s in (-1, 1): cyl(.42, .06, (s * .63, 0, .78), m['frame'], (0, 90, 0), 36, .01); cyl(.12, .08, (s * .68, 0, .78), m['steel'], (0, 90, 0), 20, .006)
    for i, k in enumerate(('coolant', 'coolant', 'power')):
        x = -.3 + i * .3; z0 = 1.3
        tube([(x, .1, z0 - .05), (x, .1, 1.55), (x - .1, .3, 1.7)], .035, sm(k) if k == 'power' else m['steel'], 6)
        cyl(.045, .06, (x, .1, 1.3), sm(k), None, 16, .004)
    box(.36, .04, .24, (.2, -.56, .6), m['frame_dk'], bevel=.012); box(.28, .01, .14, (.2, -.585, .62), m['scr_g'], bevel=0)
    lift_eyes(m, [(-.5, 0, 1.33), (.5, 0, 1.33)])
    tag(m, -.3, -.565, .48, .22, .06, 'power')
    return dict(fig=(1.4, -1.0), desc='Shield generator (M module on skid)', size='1.6 x 1.3 x 1.4 m, swaps through a roof panel')

def p_cooler(m):
    skid(m, 1.8, 1.0)
    body = box(1.7, .9, .9, (0, 0, .58), m['frame'], bevel=.02)
    cut(body, box(1.5, .5, .7, (0, -.4, .58), None, bevel=0))      # open grille face shows the fin stack
    box(1.5, .02, .7, (0, .1, .58), m['inside'], bevel=0)
    for k in range(6): box(1.5, .015, .015, (0, -.44, .27 + k * .12), m['frame_dk'], bevel=0)
    for k in range(26): box(.012, .5, .7, (-.74 + k * .0592, -.15, .58), m['steel'], bevel=0)   # fin stack behind the grille
    for z in (.2, .96): box(1.72, .94, .06, (0, 0, z), m['frame_dk'], bevel=.008)
    for x in (-.42, .42):
        cyl(.36, .1, (x, 0, 1.06), m['frame_dk'], None, 36, .01)
        for j in range(7): box(.32, .06, .008, (x, 0, 1.12), m['steel'], (0, 18, j * 26), bevel=0)
        cyl(.06, .04, (x, 0, 1.13), m['frame'], None, 16, .004)
        torus(.34, .015, (x, 0, 1.13), m['frame'], None, 40, 6)
    for z, k in ((.4, 'coolant'), (.75, 'coolant')):
        tube([(.86, .2, z), (1.05, .2, z), (1.1, .2, z - .25)], .045, m['steel'], 6); cyl(.05, .06, (.92, .2, z), sm(k), (0, 90, 0), 16, .004)
    box(.25, .02, .14, (-.55, -.47, .7), m['frame_dk'], bevel=.008); cyl(.01, .01, (-.62, -.485, .7), m['scr_g'], (90, 0, 0), 8, 0)
    tag(m, -.2, -.465, .3, .2, .05, 'coolant')
    lift_eyes(m, [(-.8, 0, 1.0), (.8, 0, 1.0)])
    return dict(fig=(1.5, -1.0), desc='Cooler (M): fin stack + twin fans', size='1.8 x 1.0 x 1.2 m')

def p_qdrive(m):
    skid(m, 1.6, 1.2)
    for x in (-.65, .65):
        box(.1, 1.1, .1, (x, 0, .2), m['frame'], bevel=.008); box(.1, .1, 1.05, (x, -.5, .72), m['frame'], bevel=.008); box(.1, .1, 1.05, (x, .5, .72), m['frame'], bevel=.008)
        box(.1, 1.1, .1, (x, 0, 1.24), m['frame'], bevel=.008)
    for y in (-.5, .5): box(1.4, .08, .08, (0, y, 1.24), m['frame'], bevel=.008)
    torus(.38, .13, (0, 0, .72), m['bluegrey'], (0, 90, 0), 48, 16)                 # core ring
    for k in range(10):
        a = 2 * math.pi * k / 10
        cyl(.16, .14, (0, math.cos(a) * .38, .72 + math.sin(a) * .38), m['copper'], (0, 90, 0), 18, .01)   # coil packs
    cyl(.14, 1.2, (0, 0, .72), m['frame_dk'], (0, 90, 0), 24, .01)                  # spine
    for s in (-1, 1): cyl(.22, .1, (s * .58, 0, .72), m['frame'], (0, 90, 0), 24, .008)
    box(.3, .03, .2, (.4, -.56, 1.0), m['frame_dk'], bevel=.01); box(.22, .008, .1, (.4, -.578, 1.02), m['scr_a'], bevel=0)
    tube([(-.58, .1, .9), (-.45, .4, 1.3), (-.2, .45, 1.5)], .04, sm('power'), 6)
    tag(m, -.2, -.545, .35, .2, .05, 'power')
    return dict(fig=(1.4, -1.0), desc='Quantum drive (M, in its swap frame)', size='1.6 x 1.2 x 1.3 m')

def p_fueltank(m):
    L, R = 3.6, .52
    for x in (-1.1, 1.1):
        poly_prism([(-.5, 0), (.5, 0), (.5, .2), (.36, .38), (-.36, .38), (-.5, .2)], .2, m['frame_dk'], (x, 0, 0), (0, 0, 90), bevel=.01)
        torus(R + .02, .025, (x, 0, R + .2), m['steel'], (0, 90, 0), 40, 6)
    cyl(R, L - 2 * R * .6, (0, 0, R + .2), m['ochre'], (0, 90, 0), 40, .01)
    for s in (-1, 1): sph(R, (s * (L / 2 - R * .6), 0, R + .2), m['ochre'], .6, 1, 1, 32)
    cyl(.16, .1, (.0, 0, 2 * R + .2), m['frame_dk'], None, 24, .01)                 # manhole
    for k in range(8): a = 2 * math.pi * k / 8; cyl(.012, .02, (math.cos(a) * .13, math.sin(a) * .13, 2 * R + .26), m['steel'], None, 8, 0)
    tube([(-1.5, 0, 2 * R + .1), (-1.5, 0, 2 * R + .4), (-1.9, 0, 2 * R + .4)], .04, m['steel'], 6); cyl(.05, .06, (-1.5, 0, 2 * R + .3), sm('fuel'), None, 16, .004)
    tube([(1.2, -.3, .5), (1.6, -.5, .3), (1.9, -.5, .3)], .04, m['steel'], 6); cyl(.05, .06, (1.6, -.5, .3), sm('fuel'), (0, 90, 0), 16, .004)
    box(.06, .06, .7, (.6, -R - .04, R + .2), m['frame'], bevel=.006); box(.03, .01, .55, (.6, -R - .075, R + .2), m['glass'], bevel=0)   # sight gauge
    box(.02, .012, .25, (.6, -R - .08, R + .05), m['ochre'], bevel=0)
    tag(m, -.3, -R - .03, R + .35, .3, .08, 'fuel')
    return dict(fig=(2.2, -1.0), desc='Fuel tank (L) on saddles', size='3.6 m long, 1.05 m dia')

def p_scrubber(m):
    hull_bay(m, 3.0, mid_rib=True)
    y = wy(.6)
    box(2.7, .6, .12, (0, y - .3, .06), m['frame_dk'], bevel=.008)
    box(2.7, .5, .2, (0, y - .25, 1.28), m['bluegrey'], bevel=.02)                   # manifold
    tube([(-1.2, y - .25, 1.38), (-1.2, wy(1.9) - .2, 1.9), (-.8, wy(2.2) - .15, 2.2)], .09, m['frame'], 6)
    for i, x in enumerate((-.85, 0, .85)):
        cyl(.24, .98, (x, y - .3, .67), m['frame'], None, 32, .012)
        for z in (.3, .62, .94): torus(.245, .012, (x, y - .3, z), m['frame_dk'], None, 32, 6)
        box(.12, .04, .05, (x, y - .56, 1.1), m['steel'], bevel=.006)
        box(.18, .01, .06, (x, y - .545, .67), m['cream'], bevel=0)
        cyl(.012, .01, (x + .12, y - .54, .95), m['scr_a'] if i == 1 else m['scr_g'], (90, 0, 0), 8, 0)
    box(.36, .03, .22, (1.3, y - .5, 1.0), m['frame_dk'], bevel=.01); box(.28, .008, .14, (1.3, y - .518, 1.02), m['scr_g'], bevel=0)
    tag(m, -1.3, y - .505, 1.28, .2, .05, 'air')
    lit_strip(m, -1.3, 1.3, 1.95)
    return dict(fig=(2.0, -1.0), desc='CO2 scrubbers x3 (pull-out canisters)', size='2.7 x 0.6 x 1.4 m')

def p_waterrec(m):
    skid(m, 1.4, 1.2)
    cyl(.32, 1.0, (-.35, .2, .66), M('clearblue', '#9cc3d4', .08, 0, .05), None, 32, .01)
    cyl(.34, .08, (-.35, .2, 1.2), m['frame_dk'], None, 32, .01); cyl(.34, .08, (-.35, .2, .16), m['frame_dk'], None, 32, .01)
    cyl(.28, .9, (.35, .25, .61), m['steel'], None, 32, .01)
    for k in range(3): cyl(.08, .7, (.1 + k * .2, -.35, .5), m['frame'], None, 18, .008); cyl(.09, .06, (.1 + k * .2, -.35, .88), m['frame_dk'], None, 18, .006)
    box(.35, .35, .3, (-.4, -.35, .3), m['bluegrey'], bevel=.02)
    tube([(-.4, -.35, .45), (-.4, -.1, .8), (-.35, .2, 1.24)], .03, m['steel'], 8)
    tube([(.3, -.35, .9), (.35, -.1, 1.2), (.35, .25, 1.06)], .03, m['steel'], 8)
    cyl(.035, .05, (-.4, -.18, .7), sm('water'), None, 16, .004)
    box(.3, .03, .2, (.5, -.58, .9), m['frame_dk'], bevel=.01); box(.22, .008, .12, (.5, -.598, .92), m['scr_g'], bevel=0)
    tag(m, -.4, -.53, .35, .2, .05, 'water')
    return dict(fig=(1.3, -1.0), desc='Water recycler: tanks + filter columns', size='1.4 x 1.2 x 1.3 m')

def p_airhandler(m):
    skid(m, 1.4, .8)
    box(1.3, .72, .7, (0, 0, .48), m['bluegrey'], bevel=.02)
    cyl(.24, .06, (-.25, -.37, .5), m['frame_dk'], (90, 0, 0), 32, .006)
    for k in range(8): box(.44, .01, .014, (-.25, -.405, .3 + k * .055), m['dark'], bevel=0)
    box(.4, .03, .5, (.35, -.37, .48), m['frame'], bevel=.01); box(.04, .03, .15, (.5, -.39, .48), m['steel'], bevel=.006)
    tube([(0, 0, .83), (0, 0, 1.4), (0, .3, 1.8), (0, .3, 2.3)], .18, m['frame'], 6)
    torus(.19, .02, (0, 0, .9), m['frame_dk'], None, 32, 6)
    tube([(.66, 0, .5), (.9, 0, .5), (1.0, .1, .7)], .1, m['canvas'], 6)
    tag(m, .35, -.39, .82, .2, .05, 'air')
    return dict(fig=(1.2, -1.0), desc='Air handler: fan box + filter door + duct', size='1.4 x 0.8 x 0.9 m + duct')

def p_batteries(m):
    hull_bay(m, 3.0, mid_rib=True)
    y = wy(.6) - .02
    box(2.6, .7, .1, (0, y - .35, .05), m['frame_dk'], bevel=.008)
    for r in range(2):
        for i in range(5):
            x = -1.04 + i * .52; z = .12 + r * .48
            box(.48, .6, .44, (x, y - .32, z + .22), m['ochre'] if (i + r) % 4 else m['yellow'], bevel=.02)
            box(.2, .01, .05, (x, y - .625, z + .34), m['cream'], bevel=0)
            for j in range(4): cyl(.006, .01, (x - .15 + j * .03, y - .625, z + .1), m['scr_g'] if j < 3 or (i, r) != (2, 1) else m['scr_a'], (90, 0, 0), 8, 0)
            box(.04, .04, .05, (x + .18, y - .64, z + .36), m['steel'], bevel=.006)
    box(2.6, .1, .06, (0, y - .35, 1.12), m['copper'], bevel=.006)
    for i in range(5): tube([(-1.04 + i * .52, y - .3, 1.05), (-1.04 + i * .52, y - .33, 1.12)], .02, m['c1'], 0)
    for x in (-1.3, 1.3): box(.04, .7, 1.12, (x, y - .35, .56), m['frame'], bevel=.006)
    tag(m, 1.0, wy(1.3) - .03, 1.3, .2, .05, 'power')
    return dict(fig=(2.0, -1.1), desc='Battery bank (10 cells, one warning)', size='2.6 x 0.7 x 1.15 m')

def p_hydpump(m):
    skid(m, 1.0, .7)
    box(.9, .6, .05, (0, 0, .15), m['frame'], bevel=.006)
    cyl(.16, .45, (-.2, 0, .36), m['bluegrey'], (0, 90, 0), 24, .01)
    cyl(.165, .05, (-.36, 0, .36), sm('hydraulics'), (0, 90, 0), 24, .004)
    for k in range(7): cyl(.17, .01, (-.38 + k * .06, 0, .36), m['frame_dk'], (0, 90, 0), 24, 0)
    box(.22, .26, .28, (.17, 0, .33), m['frame_dk'], bevel=.02)
    sph(.13, (.32, .18, .55), sm('hydraulics')); cyl(.02, .1, (.32, .18, .7), m['steel'], None, 8)
    for zz, c in ((.38, m['steel']), (.3, m['frame'])): tube([(.28, -.05, zz), (.5, -.05, zz), (.62, -.2, zz - .1)], .022, c, 6)
    cyl(.045, .02, (.17, -.14, .42), m['steel'], (90, 0, 0), 20, .004); cyl(.037, .005, (.17, -.151, .42), m['cream'], (90, 0, 0), 20, 0)
    return dict(fig=None, desc='Hydraulic pump (S) with accumulator', size='1.0 x 0.7 x 0.7 m')

def p_comprack(m):
    for i, x in enumerate((-.72, .72)):
        body = box(1.4, .7, 1.95, (x, 0, .975 + .05), m['frame_dk'], bevel=.012)
        box(1.4, .7, .05, (x, 0, .025), m['rubber'], bevel=0)
        if i == 0:
            cut(body, box(1.3, .3, 1.8, (x, -.3, 1.0), None, bevel=0))
            for k in range(14):
                z = .2 + k * .12
                box(1.26, .5, .1, (x, -.1, z), m['c5'], bevel=.004)
                for j in range(8): cyl(.006, .01, (x - .5 + j * .07, -.355, z + .02), m['scr_g'] if (j + k) % 5 else m['scr_a'], (90, 0, 0), 8, 0)
                box(.08, .02, .05, (x + .55, -.36, z), m['steel'], bevel=.004)
            for hx_, sgn in ((x - .68, 1), (x + .68, -1)):
                def leaf(hx_=hx_, sgn=sgn):
                    box(.64, .03, 1.82, (hx_ + sgn * .33, -.37, 1.0), m['frame'], bevel=.008)
                    for kk in range(24): box(.48, .006, .02, (hx_ + sgn * .33, -.386, .25 + kk * .065), m['dark'], bevel=0)
                for o in grp(leaf): rot_about(o, (hx_, -.37), -100 * sgn)
        else:
            for dx in (-.34, .34):
                box(.66, .02, 1.82, (x + dx, -.36, 1.0), m['frame'], bevel=.008)
                for k in range(24): box(.5, .006, .02, (x + dx, -.372, .25 + k * .065), m['dark'], bevel=0)
                box(.03, .03, .2, (x + dx + (.28 if dx < 0 else -.28), -.385, 1.05), m['steel'], bevel=.005)
            status_lamp(m, x, -.36, 1.96, m['scr_g'])
    box(2.9, .4, .08, (0, 0, 2.1), m['frame'], bevel=.006)
    for i, c in enumerate((m['c2'], m['c2'], m['c4'], m['c5'])): tube([(-1.45, -.1 + i * .07, 2.16), (1.45, -.1 + i * .07, 2.16)], .02, c, 0)
    tag(m, .72, -.38, 1.75, .25, .05, 'data')
    return dict(fig=(1.9, -1.0), desc='Computer racks (one open: 14 blades)', size='2 x 1.4 x 0.7 x 2.0 m')

def p_flightcomp(m):
    for x in (-.32, .32):
        for y in (-.2, .2): cyl(.05, .08, (x, y, .04), m['rubber'], None, 16, .006)
    box(.8, .55, .42, (0, 0, .3), m['bluegrey'], bevel=.03)
    for k in range(9): box(.6, .01, .015, (-.0, -.28, .2 + k * .025), m['dark'], bevel=0)
    for s in (-1, 1): tube([(s * .4, -.15, .45), (s * .46, -.15, .5), (s * .46, .15, .5), (s * .4, .15, .45)], .014, m['steel'], 0)
    for i in range(4): cyl(.035, .05, (-.25 + i * .14, .3, .3), m['frame_dk'], (90, 0, 0), 16, .004)
    box(.2, .01, .06, (.2, -.28, .43), m['cream'], bevel=0)
    for j in range(3): cyl(.008, .01, (-.3 + j * .04, -.28, .43), m['scr_g'], (90, 0, 0), 8, 0)
    return dict(fig=None, desc='Flight computer on shock mounts', size='0.8 x 0.55 x 0.5 m')

def p_coolheader(m):
    skid(m, .9, .7, .08)
    cyl(.25, .7, (0, 0, .5), m['steel'], None, 32, .01); sph(.25, (0, 0, .85), m['steel'], 1, 1, .35)
    box(.06, .04, .55, (0, -.26, .5), m['frame'], bevel=.006); box(.03, .01, .45, (0, -.285, .5), M('coolglass', '#6fb6c8', .08, 0, 0), bevel=0)
    cyl(.06, .06, (.1, .05, .95), m['frame_dk'], None, 16, .008)
    cyl(.02, .12, (-.12, .05, .95), m['red'], None, 10)
    for y in (-.15, .15): tube([(.25, y, .3), (.5, y, .3), (.5, y, .05)], .03, m['steel'], 6); cyl(.035, .05, (.38, y, .3), sm('coolant'), (0, 90, 0), 14, .004)
    tag(m, -.1, -.24, .3, .16, .04, 'coolant', 0)
    return dict(fig=None, desc='Coolant header tank with sight glass', size='0.5 m dia x 1.0 m')

def p_console(m):
    box(.9, .5, .08, (0, 0, .04), m['frame_dk'], bevel=.008)
    box(.5, .36, .9, (0, .02, .5), m['bluegrey'], bevel=.02)
    top = box(1.3, .6, .06, (0, -.12, 1.0), m['frame'], (-14, 0, 0), bevel=.012)
    box(1.2, .3, .02, (0, -.22, 1.03), m['dark'], (-14, 0, 0), bevel=0)
    for j in range(10): box(.06, .05, .015, (-.5 + j * .1, -.24, 1.05), m['c5'], (-14, 0, 0), bevel=.004)
    for x, r in ((-.33, 8), (.33, -8)):
        s = box(.6, .05, .4, (x, .12, 1.32), m['frame_dk'], (0, 0, r), bevel=.012)
        box(.54, .01, .32, (x, .09, 1.33), m['scr_g'] if x < 0 else m['scr_a'], (0, 0, r), bevel=0)
    box(.1, .1, .42, (0, .2, 1.2), m['frame_dk'], bevel=.01)
    box(1.1, .06, .06, (0, .17, 1.32), m['frame_dk'], bevel=.008)
    tag(m, 0, -.17, .7, .24, .05, None)
    return dict(fig=(1.0, -.8), desc='Engineer console (standing)', size='1.3 x 0.6 m desk at 1.0 m, 2 screens')

def p_lift(m):
    S = 2.2
    box(S, S, .12, (0, 0, .06), m['frame_dk'], bevel=.01)
    for k in range(10): box(S - .1, .015, .01, (0, -S / 2 + .15 + k * .21, .125), m['steel'], bevel=0)
    for (x, y) in ((S / 2, S / 2), (-S / 2, S / 2)):
        box(.14, .14, 3.2, (x, y + .1, 1.6), m['frame'], bevel=.01)               # guide rails on the shaft wall
    box(S + .1, .14, .14, (0, S / 2 + .1, 3.2), m['frame'], bevel=.01)
    for x in (-S / 2 + .05, S / 2 - .05): box(.06, S - .1, 1.0, (x, 0, .62), m['frame'], bevel=.006); box(.06, S - .1, .05, (x, 0, 1.1), m['steel'], bevel=.006)
    for k in range(6): box(.03, .03, 1.0, (-S / 2 + .05 + 0, -S / 2 + .3 + k * .32, .62), m['frame'], bevel=.004)
    # folding gate on the near side (half open)
    for k in range(7):
        x = -S / 2 + .1 + k * .18
        box(.025, .02, 1.0, (x, -S / 2 + .02, .62), m['steel'], bevel=.003)
    tube([(-S / 2 + .1, -S / 2 + .02, 1.1), (.0, -S / 2 + .02, 1.1)], .015, m['steel'], 0)
    box(.18, .14, 1.1, (S / 2 - .2, -S / 2 + .15, .67), m['frame_dk'], bevel=.012)
    box(.12, .01, .18, (S / 2 - .2, -S / 2 + .075, 1.05), m['scr_g'], bevel=0)
    for j in range(3): cyl(.018, .01, (S / 2 - .2, -S / 2 + .075, .9 - j * .07), [m['cream'], m['cream'], m['red']][j], (90, 0, 0), 10, 0)
    return dict(fig=(1.7, -1.6), desc='Lift car (open platform + folding gate)', size='2.2 x 2.2 m deck, rails to the next stop')

# ============================================================ WORKSHOP + FABRICATOR + STORES
def p_fabricator(m):
    W, D, H = 2.4, 1.6, 2.0
    box(W, D, .12, (0, 0, .06), m['frame_dk'], bevel=.01)
    for x in (-W / 2 + .06, W / 2 - .06):
        for y in (-D / 2 + .06, D / 2 - .06): box(.12, .12, H, (x, y, H / 2), m['frame'], bevel=.012)
    box(W, D, .3, (0, 0, H - .1), m['bluegrey'], bevel=.02)                         # top housing (gantry drive)
    box(W - .2, .06, H - .4, (0, D / 2 - .05, H / 2), m['bluegrey'], bevel=.01)    # back panel
    box(.06, D - .2, H - .4, (-W / 2 + .05, 0, H / 2), m['bluegrey'], bevel=.01)
    box(W - .2, D - .2, .35, (0, 0, .3), m['frame'], bevel=.01)                     # base + build plate
    box(1.4, 1.0, .03, (-.1, 0, .49), m['steel'], bevel=.004)
    for k in range(5): box(1.4, .006, .005, (-.1, -.4 + k * .2, .507), m['frame_dk'], bevel=0)
    # part in progress: a bracket half printed
    poly_prism([(-.3, 0), (.3, 0), (.3, .12), (.05, .12), (.05, .32), (-.3, .32)], .25, m['copper'], (-.1, 0, .505), bevel=.006)
    # gantry + head
    for y in (-.6, .6): box(W - .3, .06, .06, (0, y, H - .32), m['steel'], bevel=.006)
    box(.08, 1.3, .08, (.1, 0, H - .32), m['frame_dk'], bevel=.006)
    box(.18, .18, .3, (.1, -.1, H - .5), m['frame_dk'], bevel=.015); cyl(.03, .12, (.1, -.1, H - .7), m['steel'], None, 12, .004, .012)
    box(.4, .03, .03, (-.1, -.62, H - .36), m['lamp'], bevel=0)                    # work lamp inside (why it glows)
    # front: big window (frame only, open view) + side control screen + output drawer
    fr = box(W - .1, .05, H - .55, (0, -D / 2 + .02, H / 2 + .12), m['frame_dk'], bevel=.008)
    cut(fr, box(W - .4, .3, H - .85, (0, -D / 2, H / 2 + .12), None, bevel=0))
    box(.4, .05, .3, (W / 2 + .03, -.3, 1.3), m['frame_dk'], (0, 0, -20), bevel=.012); box(.32, .01, .22, (W / 2 + .05, -.32, 1.3), m['scr_a'], (0, 0, -20), bevel=0)
    box(.8, .4, .14, (.6, -D / 2 - .1, .3), m['frame'], bevel=.01); box(.3, .02, .03, (.6, -D / 2 - .31, .33), m['steel'], bevel=.004)
    for i, k in enumerate(('#8d8f92', '#b9a879', '#7a6c5c')):
        tube([(-1.0 + i * .2, D / 2 - .1, H), (-1.0 + i * .2, D / 2 + .2, H + .3), (-1.0 + i * .2, D / 2 + .6, H + .3)], .045, M('feed' + str(i), k, .5, .2, .2), 6)
    tag(m, -.6, -D / 2 - .01, .3, .3, .07, 'power')
    return dict(fig=(1.9, -1.3), desc='Fabricator (builds parts from feedstock)', size='2.4 x 1.6 x 2.0 m, build plate 1.4 x 1.0 m')

def p_recycler(m):
    box(1.6, .8, .1, (0, 0, .05), m['frame_dk'], bevel=.008)
    box(1.0, .8, .9, (-.3, 0, .55), m['bluegrey'], bevel=.02)
    poly_prism([(-.5, 0), (.5, 0), (.65, .45), (-.65, .45)], .8, m['frame'], (-.3, 0, 1.0), bevel=.012)   # hopper
    lid = box(1.3, .82, .04, (0, 0, 0), m['frame_dk'], bevel=.006); lid.location = (-.3, .36, 1.62); lid.rotation_euler = (math.radians(-70), 0, 0)
    for k in range(3): cyl(.06, .7, (-.55 + k * .25, 0, .95), m['steel'], (90, 0, 0), 14, .004)   # shredder shafts
    for k in range(3):
        for j in range(5): cyl(.075, .02, (-.55 + k * .25, -.3 + j * .15, .95), m['frame_dk'], (90, 0, 0), 8, 0)
    box(.55, .6, .45, (.5, -.05, .33), m['ochre'], bevel=.02)                       # output bin pulled out
    for i in range(40):
        import random; r = random.Random(i)
        sph(.03, (.5 + r.uniform(-.2, .2), -.05 + r.uniform(-.24, .24), .57 + r.uniform(0, .03)), [m['steel'], m['copper'], m['frame_dk']][i % 3], 1, 1, .6, 6)
    box(.06, .1, .03, (.5, -.37, .5), m['steel'], bevel=.006)
    box(.3, .03, .2, (-.55, -.42, .8), m['frame_dk'], bevel=.01); box(.22, .008, .12, (-.55, -.438, .82), m['scr_g'], bevel=0)
    cyl(.035, .02, (-.15, -.42, .82), m['red'], (90, 0, 0), 14, .004)
    tag(m, -.3, -.405, .3, .25, .05, None)
    return dict(fig=(1.4, -1.0), desc='Recycler: shredder hopper + feedstock bin', size='1.6 x 0.8 x 1.5 m')

def p_hopper(m):
    box(2.2, .9, .1, (0, 0, .05), m['frame_dk'], bevel=.008)
    cols = (('Metal', '#8d8f92'), ('Polymer', '#b9a879'), ('Ceramic', '#7a6c5c'))
    for i, (n, c) in enumerate(cols):
        x = -.72 + i * .72
        for xx in (x - .3, x + .3):
            for yy in (-.3, .3): box(.05, .05, .8, (xx, yy, .5), m['frame'], bevel=.006)
        poly_prism([(-.08, 0), (.08, 0), (.32, .45), (.32, 1.0), (-.32, 1.0), (-.32, .45)], .66, m['bluegrey'], (x, 0, .35), bevel=.012)
        box(.08, .01, .5, (x + .2, -.335, 1.08), m['frame_dk'], bevel=0); box(.05, .012, .3 - i * .08, (x + .2, -.34, .98 - i * .04), M('feed' + str(i), c, .5, .2, .2), bevel=0)
        box(.5, .6, .04, (x, 0, 1.37), m['frame'], bevel=.006)
        tube([(x, 0, .38), (x, 0, .2), (x + .3, .35, .15), (1.2, .4, .15)], .04, M('feed' + str(i), c, .5, .2, .2), 8)
        box(.26, .006, .06, (x - .05, -.34, 1.25), m['cream'], bevel=0)
    return dict(fig=(1.6, -1.0), desc='Material hoppers x3 (metal, polymer, ceramic)', size='2.2 x 0.9 x 1.4 m, level windows')

def tote(m, x, y, z, w=.55, d=.4, h=.3, col='#5f6d76', lid=True, fill=None):
    box(w, d, h, (x, y, z + h / 2), M('tote' + col, col, .6, .05, .35), bevel=.02)
    if lid: box(w + .02, d + .02, .03, (x, y, z + h + .015), m['frame_dk'], bevel=.006)
    box(.16, .006, .05, (x, y - d / 2 - .003, z + h * .6), m['cream'], bevel=0)
    if fill is not None:
        import random
        r = random.Random(int(x * 100 + y * 10))
        for i in range(14): sph(.045, (x + r.uniform(-w / 2 + .06, w / 2 - .06), y + r.uniform(-d / 2 + .06, d / 2 - .06), z + h - .02 + r.uniform(0, .04)), fill, 1.2, 1, .8, 6)

def p_matbins(m):
    hull_bay(m, 3.0, mid_rib=True)
    y = wy(.8) - .02
    for x in (-1.35, 0, 1.35): box(.06, .55, 1.8, (x, y - .28, .9), m['frame'], bevel=.006)
    for z in (.05, .62, 1.19): box(2.76, .55, .04, (0, y - .28, z), m['frame_dk'], bevel=.006)
    cols = ['#6f6a5f', '#5f6d76', '#7d6a4a', '#5d7350', '#6b5e72', '#77634e']
    ore = M('ore', '#6c5a47', .9, 0, .3); ice = M('ice', '#bcd3dc', .2, 0, .05)
    k = 0
    for z in (.07, .64, 1.21):
        for x in (-1.0, -.38, .38, 1.0):
            pulled = (z == .64 and x == .38)
            tote(m, x, y - .28 - (.3 if pulled else 0), z, .56, .45, .4, cols[k % 6], lid=not pulled, fill=ore if pulled else None)
            k += 1
    for z in (.5, 1.07, 1.64): tube([(-1.35, y - .57, z), (1.35, y - .57, z)], .012, m['canvas'], 0)   # retaining straps
    return dict(fig=(2.0, -1.1), desc='Material bins (one pulled out: raw ore)', size='12 totes 0.56 x 0.45 x 0.4 m, rack 2.7 m')

def p_partsrack(m):
    W, D, H = 2.0, .5, 2.1
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2): box(.05, .05, H, (x, y, H / 2), m['frame'], bevel=.006)
    for z in (.1, .55, 1.0, 1.45, 1.9): box(W, D, .03, (0, 0, z), m['frame_dk'], bevel=.004)
    import random; r = random.Random(3)
    items = [lambda x, z: box(.3, .3, .22, (x, 0, z + .11), m['crate'], bevel=.01),
             lambda x, z: [cyl(.06, .25, (x + i * .13 - .13, 0, z + .125), m['cream'], None, 16, .006) for i in range(3)],
             lambda x, z: box(.35, .35, .15, (x, 0, z + .075), m['bluegrey'], bevel=.012),
             lambda x, z: [box(.08, .2, .12, (x - .1 + i * .1, 0, z + .06), m['c5'], bevel=.006) for i in range(3)],
             lambda x, z: cyl(.1, .3, (x, 0, z + .15), m['ochre'], None, 20, .01),
             lambda x, z: box(.3, .25, .3, (x, 0, z + .15), m['frame'], bevel=.01)]
    for zi, z in enumerate((.115, .565, 1.015, 1.465)):
        for xi in range(4):
            items[(xi + zi * 2) % 6](-.72 + xi * .48, z)
            box(.14, .006, .03, (-.72 + xi * .48, -D / 2 - .004, z - .025), m['cream'], bevel=0)
        tube([(-W / 2, -D / 2 - .01, z + .28), (W / 2, -D / 2 - .01, z + .28)], .01, m['canvas'], 0)
    for x in (-W / 2, W / 2): box(.2, .2, .015, (x, -D / 2 + .1, .008), m['frame_dk'], bevel=0)
    return dict(fig=(1.6, -.6), desc='Parts + supplies rack with retaining straps', size='2.0 x 0.5 x 2.1 m, 4 shelves')

# ============================================================ GROW ROOM
def p_growrack(m):
    W, D, H = 2.0, .6, 2.1
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2): box(.05, .05, H, (x, y, H / 2), m['frame'], bevel=.006)
    box(W, D, .35, (0, 0, .2), m['bluegrey'], bevel=.02)                            # nutrient reservoir
    box(.3, .006, .06, (.6, -D / 2 - .003, .25), m['cream'], bevel=0)
    grow = M('growlamp', '#fff4dc', .3, 0, 0, emit='#ffe6bd', estr=8)
    for zi, z in enumerate((.42, 1.0, 1.58)):
        box(W - .06, D - .06, .1, (0, 0, z + .05), m['white'], bevel=.01)          # tray
        plants(m, -W / 2 + .1, W / 2 - .1, -.15, .15, z + .1, 12, zi + 1, .22)
        box(W - .1, .12, .04, (0, 0, z + .52), m['frame_dk'], bevel=.006)          # lamp bar (light above each tier)
        box(W - .16, .08, .01, (0, 0, z + .497), grow, bevel=0)
        tube([(-W / 2 + .05, D / 2 - .05, z + .16), (W / 2 - .05, D / 2 - .05, z + .16)], .008, m['c5'], 0)   # drip line
    return dict(fig=(1.6, -.8), desc='Grow rack: 3 tiers under lamps', size='2.0 x 0.6 x 2.1 m, reservoir in the base')

def p_growbed(m):
    L, W = 2.2, 1.1
    box(L, W, .6, (0, 0, .3), m['bluegrey'], bevel=.03)
    box(L - .1, W - .1, .1, (0, 0, .62), M('soil', '#4a3a2a', .9, 0, .3), bevel=.01)
    for z in (.18, .45): box(L + .01, W + .01, .02, (0, 0, z), m['frame_dk'], bevel=0)
    plants(m, -L / 2 + .15, L / 2 - .15, -.35, .35, .67, 16, 7, .32)
    grow = M('growlamp', '#fff4dc', .3, 0, 0, emit='#ffe6bd', estr=8)
    box(L - .2, .5, .06, (0, 0, 1.75), m['frame_dk'], bevel=.01); box(L - .3, .4, .01, (0, 0, 1.718), grow, bevel=0)
    for x in (-L / 2 + .15, L / 2 - .15): cyl(.022, .7, (x, 0, 2.13), m['steel'], None, 10, 0)
    box(L + .1, .3, .08, (0, 0, 2.5), m['frame_dk'], bevel=.006)                    # top rail
    for x in (-L / 2 + .02, L / 2 - .02):                                              # end posts: bed -> top rail, nothing floats
        box(.06, .06, 1.92, (x, 0, .6 + .96), m['frame'], bevel=.008)
        box(.06, .5, .05, (x, 0, 1.75), m['frame'], bevel=.006)
    box(.2, .006, .08, (-.7, -W / 2 - .003, .35), m['cream'], bevel=0)
    tube([(L / 2 - .1, .4, .7), (L / 2 + .2, .4, .5), (L / 2 + .25, .4, .05)], .012, m['c5'], 6)
    return dict(fig=(1.8, -1.0), desc='Island grow bed with hanging lamp hood', size='2.2 x 1.1 m bed at 0.67 m')

def p_seedlings(m):
    W, D, H = 1.0, .45, 1.85
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2): box(.04, .04, H, (x, y, H / 2), m['frame'], bevel=.006)
    grow = M('growlamp', '#fff4dc', .3, 0, 0, emit='#ffe6bd', estr=8)
    for zi, z in enumerate((.3, .8, 1.3)):
        box(W, D, .03, (0, 0, z), m['frame_dk'], bevel=.004)
        for i in range(3):
            box(.28, .36, .06, (-.32 + i * .32, 0, z + .045), m['c5'], bevel=.006)
            for a in range(3):
                for b in range(4): sph(.02, (-.32 + i * .32 - .08 + a * .08, -.12 + b * .08, z + .09), M('leaf2', '#7aa04a', .6, 0, .15), 1, 1, .7, 8)
            box(.06, .006, .03, (-.32 + i * .32, -D / 2 - .004, z + .04), m['cream'], bevel=0)
        box(W - .06, .06, .02, (0, 0, z + .4), grow, bevel=0)
    return dict(fig=(.9, -.6), desc='Seedling shelf (labelled trays)', size='1.0 x 0.45 x 1.6 m')

PARTS5 = dict(shieldgen=p_shieldgen, cooler=p_cooler, qdrive=p_qdrive, fueltank=p_fueltank, scrubber=p_scrubber, waterrec=p_waterrec,
              airhandler=p_airhandler, batteries=p_batteries, hydpump=p_hydpump, comprack=p_comprack, flightcomp=p_flightcomp,
              coolheader=p_coolheader, console=p_console, lift=p_lift,
              fabricator=p_fabricator, recycler=p_recycler, hopper=p_hopper, matbins=p_matbins, partsrack=p_partsrack,
              growrack=p_growrack, growbed=p_growbed, seedlings=p_seedlings)
