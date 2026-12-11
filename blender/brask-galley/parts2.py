"""Brask interior parts kit batch 2: galley, engineering, medical, small props, damage states, lights."""
import sys, math, bpy
sys.path.insert(0, '/home/user/kit')
from parts import *
from parts import PARTS as P1

def wall(m, W=1.4, H=2.3, y=.2):
    box(W, .06, H, (0, y, H / 2), m['panel'], bevel=.006); box(W, .065, .3, (0, y, .15), m['olive'], bevel=.006)
    for x in (-W / 2, W / 2): box(.04, .07, H, (x, y - .005, H / 2), m['frame'], bevel=.004)

def mug(m, x, y, z, mat=None):
    cyl(.04, .1, (x, y, z + .05), mat or m['cream'], None, 16, .004)
    torus(.025, .007, (x + .045, y, z + .055), mat or m['cream'], (90, 0, 0), 12, 6)

def ration(m, x, y, z, rz=0):
    box(.16, .1, .04, (x, y, z + .02), m['ochre'], (0, 0, rz), bevel=.01)

# ---------------- galley + mess
def p_messtable(m):
    wall(m, 2.0)
    Z = .76
    box(1.4, .7, .04, (0, .17 - .35, Z), m['steel'], bevel=.008)
    box(1.44, .74, .02, (0, .17 - .35, Z - .03), m['frame_dk'], bevel=.004)
    for x in (-.6, .6):
        tube([(x, .17, Z - .35), (x, -.4, Z - .04)], .012, m['steel'], 0)   # fold-down struts
        box(.08, .05, .1, (x, .15, Z - .35), m['frame_dk'])
    for x in (-.45, .45):  # fold-down seats from the wall
        box(.42, .4, .06, (x * 1.0, -.15 + .0 - .55 + .35 + -.05, .46), m['leather'], bevel=.02)
    for x in (-.45, .45):
        box(.04, .04, .44, (x, -.35, .22), m['frame_dk'])
    # magnetic cup rails and food on the table (0G: everything sits in clips)
    box(1.2, .04, .015, (0, -.48, Z + .028), m['frame_dk'], bevel=.003)
    mug(m, -.4, -.3, Z + .02); mug(m, .3, -.25, Z + .02, m['c2'])
    ration(m, -.05, -.2, Z + .02, 15); ration(m, .1, -.42, Z + .02, -10)
    grab_rail((-.7, .165, 1.35), (.7, .165, 1.35), m['steel'], .05)
    box(.3, .04, .08, (0, .17, 1.75), m['frame_dk'], bevel=.01); box(.24, .01, .04, (0, .148, 1.73), m['lamp'], bevel=0)
    return dict(fig=(1.4, -.6), desc='Mess table + fold-down seats', size='table 1.4 x 0.7 m at 0.76 m')

def p_galley(m):
    wall(m, 2.0, y=.36)
    D = .62; H = .9
    box(1.9, D, H - .1, (0, .3 - D / 2, .1 + (H - .1) / 2), m['bluegrey'], bevel=.01)
    box(1.9, D - .06, .1, (0, .3 - D / 2 + .03, .05), m['dark'], bevel=0)
    box(1.94, D + .04, .04, (0, .3 - D / 2, H + .02), m['steel'], bevel=.006)
    for i, x in enumerate((-.7, -.24, .24, .7)):  # latched lower doors
        box(.44, .02, .66, (x, .3 - D - .01, .5), m['bluegrey'], bevel=.006)
        box(.1, .02, .025, (x, .3 - D - .03, .76), m['steel'], bevel=.004)
    # sink + water tap, heater oven
    box(.45, .35, .03, (-.5, .1 - .1, H + .035), m['dark'], bevel=.004)
    tube([(-.5, .25, H + .04), (-.5, .25, H + .3), (-.5, .12, H + .3), (-.5, .1, H + .22)], .012, m['steel'], 0)
    box(.5, .4, .38, (.5, .12, H + .23), m['frame'], bevel=.02); box(.36, .01, .22, (.45, -.085, H + .24), m['glass'], bevel=0)
    box(.08, .01, .06, (.68, -.085, H + .3), m['scr_a'], bevel=0)
    # upper cabinets with latches, ration rack with net
    box(1.9, .36, .55, (0, .15, 1.75), m['bluegrey'], bevel=.01)
    for x in (-.71, -.24, .24):
        box(.44, .02, .5, (x, -.04, 1.75), m['bluegrey'], bevel=.006); box(.08, .02, .02, (x, -.055, 1.55), m['steel'], bevel=.003)
    box(.44, .3, .5, (.71, .16, 1.75), m['inside'], bevel=0)
    for k in range(3):
        for j in range(2): ration(m, .62 + j * .18, .1, 1.52 + k * .15)
    for k in range(4): box(.44, .005, .005, (.71, -.0, 1.53 + k * .14), m['canvas'], bevel=0)
    for k in range(5): box(.005, .005, .5, (.51 + k * .1, -.0, 1.75), m['canvas'], bevel=0)
    grab_rail((-.95, -.36, .95), (.95, -.36, .95), m['steel'], .0)
    mug(m, -.1, .1, H + .04); mug(m, .05, .05, H + .04, m['c2'])
    return dict(fig=(1.5, -.9), desc='Galley unit (water, heater, rations)', size='1.9 x 0.62 x 0.9 m + upper cabinets')

# ---------------- engineering
def p_powerplant(m):
    for x in (-.55, .55):
        box(.1, 2.4, .08, (x, 0, .04), m['frame_dk'], bevel=.006)
    for y in (-.7, .7):
        poly_prism([(-.75, 0), (.75, 0), (.6, .35), (-.6, .35)], .14, m['frame'], (0, y, .08), (0, 0, 0), bevel=.01)
    cyl(.72, 2.0, (0, 0, .95), m['bluegrey'], (90, 0, 0), 40, .03)
    for y in (-.95, .95): cyl(.76, .08, (0, y, .95), m['frame'], (90, 0, 0), 40, .01)
    for y in (-.5, 0, .5): torus(.73, .025, (0, y, .95), m['frame_dk'], (90, 0, 0), 48, 8)
    for y in (-.95, .95):
        for a in range(0, 360, 30): cyl(.018, .1, (.7 * math.cos(math.radians(a)), y - math.copysign(.05, y), .95 + .7 * math.sin(math.radians(a))), m['steel'], (90, 0, 0), 6, 0)
    # front service end (faces -y): hatch, gauges, handles
    cyl(.38, .06, (0, -1.02, .95), m['frame'], (90, 0, 0), 32, .01)
    for k, c in enumerate((m['scr_g'], m['scr_g'], m['scr_a'])): cyl(.04, .02, (-.15 + k * .15, -1.06, 1.15), c, (90, 0, 0), 16, 0)
    box(.3, .02, .1, (0, -1.06, .8), m['cream'], bevel=0)
    for x in (-.25, .25): tube([(x, -1.05, .65), (x, -1.12, .67), (x, -1.12, .78), (x, -1.05, .8)], .015, m['steel'], 0)
    # pipes and power trunk out the top/back
    tube([(.3, .4, 1.6), (.3, .4, 2.1), (.3, 1.3, 2.3)], .07, m['copper'], 8)
    tube([(-.3, .6, 1.6), (-.3, .6, 2.0), (-.5, 1.3, 2.3)], .05, m['c2'], 8)
    tube([(.0, 1.0, .9), (.0, 1.4, .9), (.0, 1.5, .4)], .09, m['frame_dk'], 8)
    box(.4, .3, .25, (.75, -.3, 1.2), m['frame_dk'], bevel=.02); box(.3, .01, .14, (.75, -.455, 1.22), m['scr_a'], bevel=0)
    return dict(fig=(1.7, -1.3), desc='Power plant (L bay)', size='1.45 m dia x 2.0 m on rails')

def p_tanks(m):
    box(1.5, .8, .08, (0, 0, .04), m['frame_dk'], bevel=.006)
    for x in (-.38, .38):
        cyl(.3, 1.5, (x, 0, .9), m['c2'], None, 32, .02); sph(.3, (x, 0, 1.65), m['c2'], 1, 1, .45); sph(.3, (x, 0, .15), m['c2'], 1, 1, .4)
        for z in (.5, 1.3): torus(.305, .02, (x, 0, z), m['canvas'], None, 32, 6)
        cyl(.04, .14, (x, 0, 1.85), m['steel'], None, 12); torus(.05, .012, (x, 0, 1.93), m['red'], None, 16, 6)
        cyl(.06, .02, (x - .08, -.3, 1.1), m['cream'], (90, 0, 0), 16, 0); box(.004, .002, .05, (x - .08, -.312, 1.11), m['dark'], (0, 30, 0), bevel=0)
    for x in (-.72, .72):
        for y in (-.36, .36): box(.05, .05, 1.9, (x, y, 1.0), m['frame'])
    box(1.5, .05, .05, (0, -.36, 1.9), m['frame']); box(1.5, .05, .05, (0, .36, 1.9), m['frame'])
    tube([(-.38, 0, 1.92), (-.38, .25, 2.05), (.38, .25, 2.05), (.38, 0, 1.92)], .025, m['steel'], 8)
    tube([(0, .25, 2.05), (0, .6, 2.05), (0, .9, 1.4)], .03, m['steel'], 8)
    return dict(fig=(1.3, -.6), desc='Coolant tanks in frame', size='2 x 0.6 m dia x 1.9 m')

def p_fusewall(m):
    wall(m, 1.4)
    box(.9, .18, 1.1, (0, .08, 1.25), m['frame_dk'], bevel=.01)
    box(.84, .02, 1.04, (0, -.01, 1.25), m['inside'], bevel=0)
    for r in range(5):
        for c in range(8):
            on = (r * 8 + c) % 7 != 3
            box(.06, .05, .1, (-.33 + c * .095, -.03, .85 + r * .19), m['frame'] if on else m['red'], bevel=.005)
            cyl(.008, .01, (-.33 + c * .095, -.058, .88 + r * .19), m['scr_g'] if on else m['scr_a'], (90, 0, 0), 6, 0)
    th = math.radians(-100)
    d = box(.86, .02, 1.06, (0, 0, 1.25), m['frame_dk'], bevel=.006)
    d.location = (-.45 + math.cos(th) * .43, -.02 + math.sin(th) * .43, 1.25); d.rotation_euler = (0, 0, th)
    for x in (-.3, -.1, .1, .3): tube([(x, .1, .7), (x, .1, .4), (x + .05, .14, .1)], .02, [m['c1'], m['c5'], m['c3'], m['c5']][int((x + .3) / .2 + .01)], 6)
    box(.14, .05, .08, (-.6, .15, 1.9), m['frame_dk'], bevel=.008); sph(.03, (-.6, .12, 1.9), m['scr_a'])
    return dict(fig=(1.2, -.6), desc='Fuse wall (breakers, one tripped)', size='0.9 x 1.1 m cabinet, door open')

def tool_wrench(m, x, z, L=.3, rot=20):
    box(.03, .012, L, (x, .155, z), m['steel'], (0, rot, 0), bevel=.003)
    torus(.03, .01, (x - math.sin(math.radians(rot)) * L / 2, .155, z + math.cos(math.radians(rot)) * L / 2), m['steel'], (90, 0, 0), 12, 6)

def p_toolwall(m):
    wall(m, 1.4)
    box(1.2, .03, .9, (0, .16, 1.45), m['frame_dk'], bevel=.006)
    for r in range(8):
        for c in range(11): cyl(.006, .005, (-.55 + c * .11, .143, 1.05 + r * .11), m['dark'], (90, 0, 0), 6, 0)
    for k, L in enumerate((.22, .26, .3, .34)): tool_wrench(m, -.48 + k * .08, 1.6, L, 0)
    box(.04, .03, .3, (-.05, .15, 1.6), m['ochre'], bevel=.006); box(.14, .04, .05, (-.05, .15, 1.77), m['steel'], bevel=.006)  # hammer
    for k in range(4): cyl(.012, .2, (.12 + k * .05, .15, 1.62), m['red'] if k % 2 else m['c3'], None, 8);
    box(.3, .08, .18, (.38, .12, 1.25), m['red'], bevel=.015)  # drill case
    box(.16, .05, .2, (.38, .12, 1.65), m['c3'], bevel=.02); cyl(.02, .12, (.38, .06, 1.62), m['dark'], (90, 0, 0), 10)  # drill
    for z in (1.42, 1.78): box(1.1, .01, .02, (0, .135, z), m['c5'], bevel=0)  # elastic 0G retainers
    return dict(fig=(1.2, -.6), desc='Tool wall with 0G retainers', size='1.2 x 0.9 m board')

def p_workbench(m):
    L, D, H = 1.8, .75, .9
    box(L, D, .05, (0, 0, H - .025), m['steel'], bevel=.008)
    for x in (-L / 2 + .05, L / 2 - .05):
        for y in (-D / 2 + .05, D / 2 - .05): box(.05, .05, H - .05, (x, y, (H - .05) / 2), m['frame_dk'])
    box(.55, D - .1, .5, (L / 2 - .33, 0, .55), m['bluegrey'], bevel=.01)
    for k in range(3):
        box(.5, .02, .14, (L / 2 - .33, -D / 2 + .04, .37 + k * .16), m['bluegrey'], bevel=.004); box(.12, .02, .02, (L / 2 - .33, -D / 2 + .02, .4 + k * .16), m['steel'], bevel=.003)
    box(L - .1, D - .1, .03, (0, 0, .15), m['frame'], bevel=.004)
    box(.2, .14, .1, (-L / 2 + .25, -D / 2 + .08, H + .05), m['frame_dk'], bevel=.01)  # vice
    box(.2, .04, .12, (-L / 2 + .25, -D / 2 + .0, H + .06), m['frame_dk'], bevel=.008); cyl(.01, .2, (-L / 2 + .25, -D / 2 - .1, H + .05), m['steel'], (90, 0, 0), 8)
    tube([(.5, D / 2 - .05, H), (.5, D / 2 - .05, H + .5), (.35, .1, H + .7)], .015, m['frame_dk'], 0)
    cyl(.07, .08, (.33, .08, H + .66), m['frame_dk'], (20, 0, 0), 16, .006); cyl(.055, .01, (.33, .07, H + .62), m['lamp'], (20, 0, 0), 16, 0)
    box(.4, .3, .08, (-.1, .05, H + .04), m['cream'], (0, 0, 8), bevel=.004)  # tablet/drawings
    for x in (-.8, .8): torus(.025, .006, (x, -D / 2 - .01, H - .03), m['steel'], (90, 0, 0), 10, 5)
    return dict(fig=(1.4, -.9), desc='Workbench with vice + lamp', size='1.8 x 0.75 x 0.9 m')

# ---------------- medical
def p_medbed(m):
    wall(m, 2.4)
    Z = .78
    box(2.0, .8, .08, (0, .17 - .4, Z), m['frame'], bevel=.015)
    box(1.95, .74, .1, (0, .17 - .4, Z + .09), m['white'], bevel=.04, seg=3)
    box(.45, .6, .1, (-.7, .17 - .4, Z + .18), m['white'], (0, -12, 0), bevel=.04)
    box(.2, .74, .04, (-.75, .17 - .4, Z + .05), m['frame_dk'])
    for x in (-.2, .4): box(.07, .78, .015, (x, .17 - .4, Z + .145), m['c5'], bevel=.002)  # straps
    box(.12, .12, .7, (-.85, -.55, Z / 2), m['frame_dk']); box(.12, .12, .7, (.85, -.55, Z / 2), m['frame_dk'])
    box(.5, .4, .04, (0, -.2, .1), m['frame_dk'])
    # scanner arm + screen
    tube([(.6, .17, 2.05), (.6, -.1, 2.05), (.2, -.25, 1.75)], .03, m['frame_dk'], 6)
    box(.5, .2, .06, (.1, -.25, 1.72), m['frame'], bevel=.015); box(.44, .14, .01, (.1, -.25, 1.685), m['hover'], bevel=0)
    box(.4, .05, .3, (-.6, .16, 1.55), m['frame_dk'], bevel=.01); box(.34, .01, .22, (-.6, .132, 1.56), m['scr_g'], bevel=0)
    tube([(.9, .17, 1.4), (.95, -.1, 1.3), (.6, -.3, Z + .2)], .006, m['cream'], 8)  # IV line
    box(.1, .04, .18, (.9, .14, 1.5), m['glass'], bevel=.01)
    return dict(fig=(1.7, -.9), desc='Med bed with scanner arm', size='2.0 x 0.8 m at 0.78 m')

def p_medlocker(m):
    wall(m, 1.2)
    box(.8, .3, 1.0, (0, .02, 1.35), m['white'], bevel=.012)
    box(.74, .02, .94, (0, -.13, 1.35), m['glass'], bevel=.006)
    box(.72, .01, .92, (0, .16 - .02, 1.35), m['inside'], bevel=0)
    for k in range(3): box(.72, .24, .015, (0, .02, 1.0 + k * .3), m['steel'], bevel=0)
    cols = [m['white'], m['c2'], m['c4'], m['cream'], m['red']]
    for k in range(3):
        for j in range(5): box(.08, .1, .12 - (j % 2) * .03, (-.28 + j * .14, .05, 1.07 + k * .3), cols[(j + k) % 5], bevel=.01)
    box(.18, .015, .05, (0, -.145, 1.82), m['c4'], bevel=0); box(.05, .015, .18, (0, -.145, 1.82), m['c4'], bevel=0)  # green cross
    box(.03, .03, .16, (.33, -.15, 1.3), m['steel'], bevel=.005)
    box(.5, .25, .3, (0, .02, .55), m['c4'], bevel=.02)  # trauma kit below on a bracket
    box(.4, .01, .04, (0, -.11, .62), m['white'], bevel=0); box(.55, .2, .02, (0, .03, .39), m['frame_dk'])
    return dict(fig=(1.1, -.6), desc='Med locker + trauma kit', size='0.8 x 0.3 x 1.0 m')

# ---------------- small props (no figure; sizes on the label)
def p_toolbox(m):
    box(.5, .24, .22, (0, 0, .11), m['red'], bevel=.015)
    box(.5, .24, .06, (0, 0, .25), m['red'], bevel=.015)
    tube([(-.12, 0, .28), (-.12, 0, .34), (.12, 0, .34), (.12, 0, .28)], .012, m['dark'], 0)
    for x in (-.2, .2): box(.05, .02, .04, (x, -.125, .22), m['steel'], bevel=.004)
    return dict(fig=None, desc='Toolbox', size='0.5 x 0.24 x 0.3 m')

def p_sparecooler(m):
    box(.45, .32, .3, (0, 0, .15), m['bluegrey'], bevel=.02)
    for k in range(8): box(.008, .28, .05, (-.18 + k * .052, 0, .325), m['steel'], bevel=0)
    for x in (-.25, .25): tube([(x, -.1, .1), (x + math.copysign(.04, x), -.1, .12), (x + math.copysign(.04, x), .1, .12), (x, .1, .1)], .012, m['dark'], 0)
    box(.15, .01, .06, (-.08, -.165, .18), m['cream'], bevel=0); cyl(.012, .01, (.12, -.165, .2), m['scr_g'], (90, 0, 0), 8, 0)
    for x in (-.1, .1): cyl(.03, .06, (x, .18, .15), m['c2'], (90, 0, 0), 12)
    return dict(fig=None, desc='Spare cooler (S component)', size='0.45 x 0.32 x 0.35 m')

def p_fuelcell(m):
    cyl(.1, .5, (0, 0, .27), m['ochre'], None, 24, .01)
    for z in (.06, .48): cyl(.11, .04, (0, 0, z), m['frame_dk'], None, 24, .006)
    cyl(.04, .06, (0, 0, .55), m['steel'], None, 12)
    tube([(-.06, 0, .5), (-.06, 0, .6), (.06, 0, .6), (.06, 0, .5)], .01, m['dark'], 0)
    box(.08, .005, .12, (0, -.1, .3), m['cream'], bevel=0)
    return dict(fig=None, desc='Fuel cell', size='0.22 m dia x 0.62 m')

def p_scanner(m):
    box(.12, .2, .04, (0, 0, .02), m['frame_dk'], (0, 0, 20), bevel=.01)
    box(.09, .1, .005, (.012, -.03, .042), m['scr_g'], (0, 0, 20), bevel=0)
    cyl(.025, .1, (-.03, .1, .02), m['rubber'], (90, 0, 20), 12)
    sph(.03, (.04, -.1, .025), m['glass'], 1, 1, .8)
    return dict(fig=None, desc='Handheld scanner', size='0.12 x 0.3 m')

def p_rope(m):
    for k in range(6):
        torus(.17 - k * .006, .014, (0, 0, .016 + k * .026), m['ochre'] if k % 2 else m['canvas'], None, 32, 8)
    tube([(.16, 0, .16), (.25, -.1, .1), (.3, -.2, .015), (.4, -.15, .015)], .014, m['ochre'], 8)
    box(.05, .03, .04, (.42, -.15, .02), m['steel'], bevel=.006)
    return dict(fig=None, desc='Rope coil + clip', size='0.35 m coil')

def p_straps(m):
    for k in range(3):
        box(.4, .05, .012, (0, -.08 + k * .07, .006 + k * .012), [m['c3'], m['c2'], m['c4']][k], (0, 0, k * 6 - 6), bevel=.002)
        box(.06, .05, .03, (.2, -.08 + k * .07, .02 + k * .012), m['steel'], (0, 0, k * 6 - 6), bevel=.005)
    tube([(-.2, -.1, .01), (-.3, -.15, .01), (-.32, .0, .01), (-.22, .05, .01)], .006, m['c3'], 8)
    return dict(fig=None, desc='Cargo straps with ratchets', size='0.4 m bundle')

def p_helmethook(m):
    wall(m, .8, y=.09)
    box(.3, .02, .5, (0, .05, 1.5), m['panel'], bevel=.004)
    tube([(0, .04, 1.62), (0, -.05, 1.62), (0, -.08, 1.68)], .01, m['steel'], 6)
    sph(.15, (0, -.13, 1.5), m['white'], 1, 1.05, 1.05)
    box(.2, .02, .1, (0, -.27, 1.5), m['glass'], (8, 0, 0), bevel=.03)
    box(.04, .03, .04, (.12, -.2, 1.62), m['frame_dk'], bevel=.006); sph(.012, (.12, -.22, 1.62), m['lamp'])
    tube([(-.1, -.1, 1.4), (-.12, -.15, 1.3), (-.05, -.18, 1.26)], .008, m['c5'], 6)
    return dict(fig=(.8, -.5), desc='Helmet on a wall hook', size='helmet 0.3 m, hook at 1.6 m')

def p_galleysmalls(m):
    mug(m, 0, 0, 0); mug(m, .14, .05, 0, m['c2'])
    ration(m, -.1, -.15, 0, 10); ration(m, .1, -.18, 0, -20); ration(m, 0, -.16, .04, 4)
    box(.16, .1, .2, (-.2, .1, .1), m['steel'], bevel=.02); cyl(.02, .04, (-.2, .1, .22), m['dark'], None, 10)  # water flask
    return dict(fig=None, desc='Mugs, ration packs, flask', size='mug 0.1 m, pack 0.16 m')

# ---------------- damage states (reuse the batch 1 parts, then break them)
def burnt(m):
    return M('panel_burnt', '#bdb6a3', .6, .1, 1.0, gcol='#17120d'), M('olive_burnt', '#6d6c50', .6, .1, 1.0, gcol='#17120d')

def dent(objs, strength=.05, seed=1):
    tex = bpy.data.textures.new('dn%d' % seed, 'CLOUDS'); tex.noise_scale = .35
    for o in objs:
        sub = o.modifiers.new('sub', 'SUBSURF'); sub.subdivision_type = 'SIMPLE'; sub.levels = sub.render_levels = 4
        d = o.modifiers.new('dsp', 'DISPLACE'); d.texture = tex; d.strength = strength; d.direction = 'Y'; d.mid_level = .5
        d.texture_coords = 'GLOBAL'

def p_wallplate_dmg(m):
    meta = P1['wallplate'](m)
    pb, ob = burnt(m)
    pan = []
    for o in list(sc().objects):
        if o.type == 'MESH' and o.data.materials:
            mn = o.data.materials[0].name
            if mn == 'panel':
                o.data.materials[0] = pb
                if o.dimensions.z > 1.5: pan.append(o)
            elif mn == 'olive': o.data.materials[0] = ob
    dent(pan, .14)
    # access panel torn off: delete it and show the runs behind
    for o in list(sc().objects):
        if o.type == 'MESH' and abs(o.location.x - .375) < .01 and abs(o.location.z - .85) < .01:
            bpy.data.objects.remove(o)
    for o in list(sc().objects):
        if o.type == 'MESH' and abs(o.location.z - .85 - .2) < .25 and abs(o.location.x - .375) < .26 and o.location.y < -.04:
            bpy.data.objects.remove(o)
    box(.46, .02, .46, (.375, .0, .85), m['dark'], bevel=0)
    tube([(.15, -.03, .7), (.6, -.03, .72)], .03, m['copper'], 0); tube([(.2, -.04, .95), (.55, -.05, .9)], .02, m['c1'], 0)
    box(.5, .02, .5, (.9, -.5, .012), m['panel'], (0, 0, 30), bevel=.01)  # the fallen panel on the floor
    meta.update(desc='Wall plate, damaged (dented, scorched, panel off)', fig=(1.6, -.2)); return meta

def p_tray_dmg(m):
    meta = P1['tray'](m)
    root = bpy.data.objects.new('r', None); link(root)
    for o in list(sc().objects):
        if o.type in ('MESH', 'CURVE') and o.location.z < 2.5 and o.location.z > 1.6: o.parent = root
    root.rotation_euler = (0, math.radians(-6), 0)
    for o in list(sc().objects):  # one hanger snapped
        if o.type == 'MESH' and abs(o.location.x - .8) < .01 and o.location.z > 2.2 and o.location.z < 2.4: o.scale = (1, 1, .3)
    spark = M('spark', '#fff2c0', .3, 0, 0, emit='#ffd27a', estr=30)
    tube([(.9, .05, 2.0), (1.0, -.1, 1.6), (.95, -.2, 1.25)], .016, m['c1'], 8); tube([(.85, .1, 2.0), (.9, 0, 1.7), (1.05, -.05, 1.35)], .013, m['c3'], 8)
    for k, (dx, dy, dz) in enumerate(((.0, 0, 0), (.06, -.04, .05), (-.05, .03, -.04), (.08, .05, -.06), (-.07, -.05, .07))):
        sph(.01 + .006 * (k == 0), (.95 + dx, -.2 + dy, 1.23 + dz), spark)
    light = bpy.data.lights.new('sp', 'POINT'); light.energy = 25; light.color = hx('#ffc070')[:3]
    lo = bpy.data.objects.new('sp', light); lo.location = (.95, -.25, 1.2); link(lo)
    meta.update(desc='Cable tray, damaged (sagging, sparking)'); return meta

def p_fire_dmg(m):
    meta = P1['fire'](m)
    pb, ob = burnt(m); rb = M('red_burnt', '#a4271e', .5, .1, 1.0, gcol='#140e0b')
    for o in list(sc().objects):
        if o.type == 'MESH' and o.data.materials:
            mn = o.data.materials[0].name
            if mn == 'panel': o.data.materials[0] = pb
            elif mn == 'olive': o.data.materials[0] = ob
            elif mn == 'red': o.data.materials[0] = rb
    # extinguisher used and gone: remove the bottle + hose, leave clamps
    for o in list(sc().objects):
        if o.type in ('MESH', 'CURVE') and abs(o.location.x + .22) < .05 and o.location.y < .05 and .6 < o.location.z < 1.2 and o.data.materials and o.data.materials[0].name in ('red_burnt', 'rubber', 'frame_dk', 'steel'):
            if o.type == 'CURVE' or o.dimensions.z > .1 or o.data.materials[0].name != 'steel': bpy.data.objects.remove(o)
    for o in list(sc().objects):
        if o.type == 'CURVE': bpy.data.objects.remove(o)
    grab_rail((-.45, .165, 1.85), (.3, .165, 1.85), m['steel'], .05)
    cyl(.085, .52, (.5, -.45, .085), m['red'], (0, 90, 30), 24, .01)  # empty bottle on the floor
    meta.update(desc='Fire station, after a fire (scorched, used)', fig=(1.2, -.2)); return meta

# ---------------- lights
def p_striplight(m):
    box(1.4, .25, .06, (0, 0, 2.62), m['frame_dk'])
    for x in (-.5, .5): cyl(.008, .3, (x, 0, 2.45), m['steel'], None, 8, 0)
    box(1.2, .14, .07, (0, 0, 2.28), m['frame'], bevel=.012)
    box(1.12, .1, .07, (0, 0, 2.21), m['lamp'], bevel=.02)
    for k in range(9): box(.012, .115, .08, (-.52 + k * .13, 0, 2.21), m['frame_dk'], bevel=0)
    l = bpy.data.lights.new('st', 'AREA'); l.shape = 'RECTANGLE'; l.size = 1.1; l.size_y = .08; l.energy = 120; l.color = hx('#ffcf90')[:3]
    lo = bpy.data.objects.new('st', l); lo.location = (0, 0, 2.16); link(lo)
    return dict(fig=(1.0, .6), desc='Ceiling strip light (warm)', size='1.2 m at 2.3 m ceiling')

def p_walllamp(m):
    wall(m, .8, y=.09)
    box(.3, .03, .4, (0, .02, 1.9), m['frame_dk'], bevel=.008)
    cyl(.1, .1, (0, -.04, 1.9), m['frame'], (90, 0, 0), 24, .01)
    sph(.075, (0, -.1, 1.9), m['lamp'], 1, .7, 1)
    for a in (0, 60, 120): box(.17, .012, .012, (0, -.13, 1.9), m['frame_dk'], (0, a, 0), bevel=.002)
    torus(.085, .008, (0, -.12, 1.9), m['frame_dk'], (90, 0, 0), 24, 6)
    tube([(0, .02, 2.1), (0, .03, 2.4)], .012, m['frame'], 0)
    l = bpy.data.lights.new('wl', 'POINT'); l.energy = 40; l.color = hx('#ffc27a')[:3]; l.shadow_soft_size = .08
    lo = bpy.data.objects.new('wl', l); lo.location = (0, -.22, 1.9); link(lo)
    return dict(fig=(.8, -.5), desc='Caged wall lamp', size='0.3 x 0.4 m plate, at 1.9 m')

def p_beacon(m):
    wall(m, .8, y=.09)
    rb = M('beacon', '#7a1510', .2, 0, 0, emit='#ff3a22', estr=8)
    box(.22, .05, .22, (0, .02, 2.0), m['frame_dk'], bevel=.008)
    cyl(.08, .06, (0, -.06, 2.0), m['frame'], (90, 0, 0), 20, .006)
    sph(.075, (0, -.12, 2.0), rb, 1, .9, 1)
    for a in range(0, 180, 45): box(.16, .008, .008, (0, -.14, 2.0), m['frame_dk'], (0, a, 0), bevel=0)
    l = bpy.data.lights.new('rb', 'SPOT'); l.energy = 30; l.color = hx('#ff4028')[:3]; l.spot_size = math.radians(50)
    lo = bpy.data.objects.new('rb', l); lo.location = (0, -.2, 2.0); lo.rotation_euler = (math.radians(70), 0, math.radians(20)); link(lo)
    return dict(fig=(.8, -.5), desc='Emergency beacon (red)', size='0.22 m, at 2.0 m')

PARTS2 = dict(messtable=p_messtable, galley=p_galley, powerplant=p_powerplant, tanks=p_tanks, fusewall=p_fusewall,
              toolwall=p_toolwall, workbench=p_workbench, medbed=p_medbed, medlocker=p_medlocker,
              toolbox=p_toolbox, sparecooler=p_sparecooler, fuelcell=p_fuelcell, scanner=p_scanner, rope=p_rope,
              straps=p_straps, helmethook=p_helmethook, galleysmalls=p_galleysmalls,
              wallplate_dmg=p_wallplate_dmg, tray_dmg=p_tray_dmg, fire_dmg=p_fire_dmg,
              striplight=p_striplight, walllamp=p_walllamp, beacon=p_beacon)

if __name__ == '__main__':
    allp = dict(P1); allp.update(PARTS2)
    run(sys.argv, allp)
