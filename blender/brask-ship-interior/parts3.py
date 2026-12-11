"""Brask (spaceship) versions of the six earthly batch-2 parts: built into a curved hull bay, no legs, 0G first."""
import sys, math, bpy
sys.path.insert(0, '/home/user/kit'); sys.path.insert(0, 'C:/______CLAUDE______/brask-kit')
from parts import *
from parts import PARTS as P1
from parts2 import mug, ration

# hull profile: (d forward from the back, z). Wall stands, then curves in over the room toward the ceiling.
PROF = [(0, 0), (0, .9), (.02, 1.3), (.09, 1.7), (.22, 2.02), (.42, 2.26), (.7, 2.4), (1.0, 2.45)]
BACK = .35

def wd(z):
    for (d0, z0), (d1, z1) in zip(PROF, PROF[1:]):
        if z0 <= z <= z1: return d0 + (d1 - d0) * (z - z0) / max(z1 - z0, 1e-6)
    return PROF[-1][0]

def wy(z): return BACK - wd(z) - .03  # front face of the skin

def skin_band(m, W, i0, i1, mat, sub=4):
    import bmesh
    pts = []
    for (a, b) in zip(PROF[i0:i1], PROF[i0 + 1:i1 + 1]):
        for k in range(sub): t = k / sub; pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    pts.append(PROF[i1])
    me = bpy.data.meshes.new('sk'); o = bpy.data.objects.new('sk', me); link(o); bm = bmesh.new()
    rows = [[bm.verts.new((x, BACK - d, z)) for (d, z) in pts] for x in (-W / 2, W / 2)]
    for k in range(len(pts) - 1):
        bm.faces.new((rows[0][k], rows[1][k], rows[1][k + 1], rows[0][k + 1]))
    bm.to_mesh(me); bm.free(); me.materials.append(mat)
    s = o.modifiers.new('sol', 'SOLIDIFY'); s.thickness = .04; s.offset = 1
    b = o.modifiers.new('bv', 'BEVEL'); b.width = .006; b.segments = 2; b.limit_method = 'ANGLE'
    for p in me.polygons: p.use_smooth = True
    return o

def hull_rib(m, x):
    D, F, tw, tf = .16, .12, .02, .022
    path = []
    for (a, b) in zip(PROF, PROF[1:]):
        for k in range(5): t = k / 5; path.append(Vector((a[0] + (b[0] - a[0]) * t, 0, a[1] + (b[1] - a[1]) * t)))
    path.append(Vector((PROF[-1][0], 0, PROF[-1][1])))
    prof = [(0, -F/2), (tf, -F/2), (tf, -tw/2), (D - tf, -tw/2), (D - tf, -F/2), (D, -F/2), (D, F/2), (D - tf, F/2), (D - tf, tw/2), (tf, tw/2), (tf, F/2), (0, F/2)]
    o = sweep(path, [(-a, b) for a, b in prof], m['frame'])  # flange points into the room
    o.rotation_euler = (0, 0, math.radians(-90)); o.location = (x, BACK - .02, 0)
    return o

def hull_bay(m, W=1.5, deck=1.3, mid_rib=False):
    skin_band(m, W, 0, 1, m['olive'])         # lower band (kick + service band)
    skin_band(m, W, 1, 4, m['panel'])         # main curved band
    skin_band(m, W, 4, 7, m['panel'])         # crown
    for (d, z) in (PROF[1], PROF[4]):          # seam strips
        box(W, .03, .03, (0, BACK - d - .045, z), m['frame_dk'], bevel=.004)
    for x in ([-W / 2, W / 2] + ([0] if mid_rib else [])): hull_rib(m, x)
    # deck: grating strip with a solid walkway edge, flush with the wall foot
    box(W, deck, .05, (0, BACK - deck / 2, -.025), m['frame_dk'], bevel=.004)
    for k in range(int(W / .05)): box(.012, deck - .06, .01, (-W / 2 + .03 + k * .05, BACK - deck / 2, .003), m['frame'], bevel=0)
    # runs along the crown (cable bundle + pipe) clipped to the ribs
    z = 2.15; d = wd(z) + .12
    tube([(-W / 2 - .05, BACK - d, z), (W / 2 + .05, BACK - d, z)], .035, m['c2'], 0)
    tube([(-W / 2 - .05, BACK - d + .06, z + .08), (W / 2 + .05, BACK - d + .06, z + .08)], .025, m['copper'], 0)
    return W

def lit_strip(m, x0, x1, z, depth_off=.0, mat=None):
    y = wy(z) - .02 - depth_off
    box(x1 - x0, .03, .025, ((x0 + x1) / 2, y, z), m['frame_dk'], bevel=.006)
    box(x1 - x0 - .04, .01, .012, ((x0 + x1) / 2, y - .016, z), mat or m['lamp'], bevel=0)

def rr_panel(m, w, h, x, z, mat, depth=.03, r=.06, y=None):
    o = poly_prism(rr(w, h, r), depth, mat, (x, (wy(z) if y is None else y) - depth / 2, z), bevel=.008)
    return o

def foot_loops(m, xs, y):
    for x in xs:
        tube([(x - .1, y, .0), (x - .1, y, .06), (x + .1, y, .06), (x + .1, y, .0)], .012, m['steel'], 0)

# ---------------- 1. Brask galley: service module set into the hull
def p_b_galley(m):
    W = hull_bay(m, 1.5)
    z0, z1 = .78, 1.72; y = wy(1.2)
    # module body: rounded, flush with the skin, sits on the lower band bracket (no cabinet to the floor)
    body = poly_prism(rr(1.3, z1 - z0, .1), .34, m['bluegrey'], (0, y - .17 + .02, (z0 + z1) / 2), bevel=.012)
    box(1.36, .4, .05, (0, y - .17, z0 - .03), m['frame_dk'], bevel=.008)
    for x in (-.55, .55): poly_prism([(0, 0), (.0, .35), (.3, 0)], .05, m['frame_dk'], (x, y - .02, z0 - .05), (0, 0, -90), bevel=.004)
    fy = y - .34 + .02
    # food heater with round lit window
    cyl(.17, .04, (-.35, fy - .02, 1.38), m['frame'], (90, 0, 0), 32, .01); cyl(.13, .02, (-.35, fy - .04, 1.38), m['glass'], (90, 0, 0), 32, 0)
    torus(.15, .008, (-.35, fy - .045, 1.38), m['scr_a'], (90, 0, 0), 32, 6)
    box(.06, .02, .04, (-.12, fy - .03, 1.52), m['scr_g'], bevel=.004)
    # water nozzle in a recessed bay with glowing ring
    rr_panel(m, .26, .32, .1, 1.3, m['inside'], .02, .05, y=fy - .005)
    cyl(.015, .08, (.1, fy - .06, 1.42), m['steel'], (90, 0, 0), 10); torus(.03, .006, (.1, fy - .035, 1.42), m['hover'], (90, 0, 0), 16, 5)
    # ration cartridge magazine (clear tube, cartridges stacked, 0G spring feed)
    cyl(.07, .55, (.45, fy - .07, 1.33), m['glass'], None, 20, .004)
    for k in range(6): cyl(.055, .06, (.45, fy - .07, 1.1 + k * .08), m['ochre'], None, 16, .006)
    for zz in (1.05, 1.61): torus(.075, .012, (.45, fy - .07, zz), m['frame_dk'], None, 20, 6)
    # flush drawer fronts with recessed pulls
    for i, x in enumerate((-.4, .0)):
        rr_panel(m, .36, .14, x, .93, m['bluegrey'], .015, .03, y=fy - .005); box(.12, .01, .02, (x, fy - .02, .97), m['dark'], bevel=0)
    # fold-out counter lip with clamp rail + magnetic cup wells
    box(1.2, .22, .03, (0, fy - .11, 1.1), m['steel'], bevel=.01)
    box(1.1, .02, .03, (0, fy - .21, 1.13), m['frame_dk'], bevel=.004)
    for x in (-.25, -.08): torus(.045, .008, (x, fy - .1, 1.12), m['frame_dk'], None, 20, 6)
    mug(m, -.25, fy - .1, 1.115, m['c2'])
    lit_strip(m, -.6, .6, 1.84)
    foot_loops(m, (-.3, .3), BACK - .55)
    grab_rail((-.7, fy - .02, 1.65), (-.7, fy - .02, 1.0), m['steel'], .0)
    return dict(fig=(1.2, -.9), desc='Brask galley module (built into hull)', size='1.3 x 0.34 x 0.95 m, counter at 1.1 m')

# ---------------- 2. Brask mess: fold-down table on one arm + jump seats on rails
def p_b_messtable(m):
    W = hull_bay(m, 3.0, 1.8, mid_rib=True)
    Z = .78
    top = poly_prism(rr(1.3, .6, .28), .04, m['steel'], (0, 0, 0), bevel=.01)
    top.rotation_euler = (math.radians(90), 0, 0); top.location = (0, BACK - .62, Z)
    edge = poly_prism(rr(1.34, .64, .3), .02, m['frame_dk'], (0, 0, 0), bevel=.004); edge.rotation_euler = (math.radians(90), 0, 0); edge.location = (0, BACK - .62, Z - .03)
    for x in (-.35, .15, .4): torus(.045, .008, (x, BACK - .7, Z + .021), m['frame_dk'], None, 20, 6)
    mug(m, .15, BACK - .7, Z + .02, m['c2']); ration(m, -.1, BACK - .55, Z + .02, 10)
    # single hinged arm from the wall (no legs)
    poly_prism([(0, 0), (.0, .45), (.42, 0)], .08, m['frame'], (0, wy(.5) + .02, Z - .05), (0, 0, -90), bevel=.008)
    box(.5, .06, .06, (0, wy(Z) - .02, Z - .03), m['frame_dk'], bevel=.01)
    # jump seats fold down from the wall on rails, lap straps, foot bar
    for x in (-1.0, 1.0):
        box(.5, .05, .7, (x, wy(1.0) - .025, 1.05), m['frame_dk'], bevel=.012)   # seat back pad plate
        box(.44, .06, .55, (x, wy(1.0) - .07, 1.08), m['leather'], bevel=.025, seg=3)
        box(.44, .38, .07, (x, wy(.48) - .2, .48), m['leather'], bevel=.025, seg=3)
        for s in (-1, 1): tube([(x + s * .22, wy(.8) - .02, .8), (x + s * .24, wy(.48) - .35, .47)], .01, m['steel'], 0)
        box(.06, .36, .012, (x, wy(.48) - .2, .525), m['canvas'], bevel=.002)
        for s in (-1, 1): box(.03, .04, 1.4, (x + s * .27, wy(1.0) - .01, .95), m['steel'], bevel=.004)  # seat rails
    tube([(-1.4, BACK - 1.1, .12), (1.4, BACK - 1.1, .12)], .018, m['steel'], 0)  # foot bar
    for x in (-1.3, 1.3): box(.04, .04, .12, (x, BACK - 1.1, .06), m['frame_dk'])
    lit_strip(m, -1.3, 1.3, 1.9)
    return dict(fig=(2.0, -.9), desc='Brask mess: fold-down table + jump seats', size='table 1.3 x 0.6 m at 0.78 m on one arm')

# ---------------- 3. Brask workbench: fold-out work surface on the hull
def p_b_workbench(m):
    W = hull_bay(m, 1.5)
    Z = .9; y = wy(Z)
    top = poly_prism(rr(1.3, .55, .12), .045, m['steel'], (0, 0, 0), bevel=.01); top.rotation_euler = (math.radians(90), 0, 0); top.location = (0, y - .29, Z)
    for x in (-.5, .5): poly_prism([(0, 0), (0, .4), (.5, 0)], .05, m['frame'], (x, y, Z - .03), (0, 0, -90), bevel=.006)
    # mag-clamp vice on a T-rail along the front edge
    box(1.2, .04, .03, (0, y - .54, Z + .035), m['frame_dk'], bevel=.004)
    box(.14, .1, .09, (-.4, y - .5, Z + .07), m['red'], bevel=.012); box(.14, .03, .09, (-.4, y - .56, Z + .07), m['frame_dk'], bevel=.008)
    cyl(.008, .14, (-.4, y - .62, Z + .07), m['steel'], (90, 0, 0), 8)
    # tool retention panel above: recessed slots with tools held in foam
    rr_panel(m, 1.1, .45, 0, 1.4, m['frame_dk'], .03, .06)
    rr_panel(m, 1.02, .37, 0, 1.4, m['dark'], .01, .05, y=wy(1.4) - .03)
    for k, L in enumerate((.18, .22, .26)): box(.025, .012, L, (-.38 + k * .07, wy(1.4) - .045, 1.4), m['steel'], bevel=.003)
    box(.035, .015, .25, (-.1, wy(1.4) - .045, 1.4), m['ochre'], bevel=.005); box(.1, .02, .04, (-.1, wy(1.4) - .045, 1.52), m['steel'], bevel=.005)
    for k in range(3): cyl(.01, .17, (.1 + k * .05, wy(1.4) - .045, 1.4), [m['red'], m['c3'], m['red']][k], None, 8)
    box(.18, .03, .12, (.38, wy(1.4) - .05, 1.42), m['c3'], bevel=.012)
    # parts bins with sliding lids under the bench
    for x in (-.35, .0, .35): rr_panel(m, .3, .18, x, .62, m['bluegrey'], .2, .04); box(.1, .01, .015, (x, wy(.62) - .205, .66), m['dark'], bevel=0)
    # articulated lamp from the rib
    tube([(.72, BACK - wd(1.7) - .1, 1.7), (.6, y - .25, 1.62), (.35, y - .35, 1.35)], .012, m['frame_dk'], 0)
    cyl(.06, .07, (.33, y - .36, 1.3), m['frame'], (25, 0, 0), 16, .006); cyl(.048, .01, (.33, y - .37, 1.265), m['lamp'], (25, 0, 0), 16, 0)
    box(.36, .26, .015, (.15, y - .3, Z + .03), m['cream'], (0, 0, 6), bevel=.003)
    foot_loops(m, (-.3, .3), BACK - .7)
    lit_strip(m, -.6, .6, 1.86)
    return dict(fig=(1.25, -.9), desc='Brask workbench (fold-out, mag vice)', size='1.3 x 0.55 m surface at 0.9 m')

# ---------------- 4. Brask tool bay: recessed bay with roll shutter half up, foam tray
def p_b_toolwall(m):
    W = hull_bay(m, 1.5)
    zc = 1.3; y = wy(zc)
    frame = poly_prism(rr(1.1, .9, .12), .06, m['frame'], (0, y - .03, zc), bevel=.01)
    cut(frame, poly_prism(rr(.96, .76, .08), .3, None, (0, y, zc), bevel=0))
    box(.94, .02, .74, (0, y + .02, zc), m['dark'], bevel=0)
    # foam tray with cut-outs, tools sitting in them
    box(.92, .02, .5, (0, y + .005, zc - .1), m['c5'], bevel=.004)
    for k, L in enumerate((.2, .24, .28, .32)): box(.03, .012, L, (-.36 + k * .07, y - .01, zc - .1), m['steel'], bevel=.003)
    box(.04, .015, .28, (-.04, y - .01, zc - .1), m['ochre'], bevel=.005); box(.12, .02, .045, (-.04, y - .012, zc + .03), m['steel'], bevel=.005)
    for k in range(4): cyl(.011, .19, (.1 + k * .045, y - .012, zc - .12), [m['red'], m['c3'], m['red'], m['c3']][k], None, 8)
    box(.16, .035, .2, (.36, y - .015, zc - .1), m['c3'], bevel=.015)
    # roll shutter, half up (slats)
    for k in range(8): box(.94, .025, .028, (0, y - .02, zc + .36 - k * .03), m['bluegrey'], bevel=.006)
    box(.96, .05, .05, (0, y - .03, zc + .4), m['frame_dk'], bevel=.01)
    box(.12, .015, .02, (0, y - .045, zc + .135), m['steel'], bevel=.004)
    box(.08, .02, .05, (.48, y - .05, zc + .38), m['frame_dk'], bevel=.006); cyl(.01, .01, (.48, y - .062, zc + .38), m['scr_g'], (90, 0, 0), 8, 0)
    lit_strip(m, -.5, .5, zc + .5, .0, m['lamp'])
    return dict(fig=(1.25, -.7), desc='Brask tool bay (shutter, foam tray)', size='0.96 x 0.76 m bay at 1.3 m')

# ---------------- 5. Brask med station: sealed med module with sliding door + backlit cross
def p_b_medlocker(m):
    W = hull_bay(m, 1.5)
    zc = 1.35; y = wy(zc)
    body = poly_prism(rr(.9, 1.0, .14), .26, m['white'], (0, y - .13, zc), bevel=.012)
    cut(body, poly_prism(rr(.38, .82, .06), .3, None, (.2, y - .2, zc), bevel=0))
    box(.38, .2, .82, (.2, y - .08, zc), m['inside'], bevel=0)
    for k in range(3): box(.36, .18, .012, (.2, y - .12, zc - .3 + k * .28), m['steel'], bevel=0)
    cols = [m['white'], m['c2'], m['c4'], m['red']]
    for k in range(3):
        for j in range(2): cyl(.04, .14, (.12 + j * .15, y - .15, zc - .22 + k * .28), cols[(j + k) % 4], None, 16, .006)
    door = poly_prism(rr(.4, .84, .06), .025, m['white'], (-.2, y - .275, zc), bevel=.008)  # slid open to the left
    box(.02, .02, .3, (-.02, y - .29, zc), m['dark'], bevel=.003)
    cr = M('cross', '#e8fff0', .3, 0, 0, emit='#7cf0a0', estr=3)
    box(.18, .01, .05, (-.2, y - .29, zc + .2), cr, bevel=.002); box(.05, .01, .18, (-.2, y - .29, zc + .2), cr, bevel=.002)
    # defib/trauma pack on a quick-release bracket under the module
    poly_prism(rr(.5, .22, .06), .16, m['c4'], (0, y - .1, zc - .68), bevel=.015)
    box(.4, .01, .03, (0, y - .185, zc - .64), m['white'], bevel=0)
    box(.06, .03, .06, (.29, y - .12, zc - .68), m['red'], bevel=.008)
    grab_rail((-.6, y - .02, zc - .3), (-.6, y - .02, zc + .3), m['steel'], .0)
    lit_strip(m, -.5, .5, zc + .62)
    return dict(fig=(1.25, -.7), desc='Brask med station (sealed, sliding door)', size='0.9 x 0.26 x 1.0 m at 1.35 m')

# ---------------- 6. Brask lights: rib light bar + flush recessed lamp
def p_b_walllamp(m):
    W = hull_bay(m, 1.5)
    # light bar clipped to the rib's inner flange, following the curve
    pts = []
    for (a, b) in zip(PROF[2:6], PROF[3:7]):
        for k in range(4): t = k / 4; pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    x = -.75 + .0
    tube([(x, BACK - d - .2, z) for d, z in pts], .022, m['frame_dk'], 6)
    lampm = M('lampbar', '#fff2d8', .3, 0, 0, emit='#ffd9a0', estr=10)
    tube([(x + .0, BACK - d - .225, z) for d, z in pts[1:-1]], .012, lampm, 6)
    # flush recessed lamp in the curved panel with a lens
    z = 1.8; y = wy(z)
    rr_panel(m, .42, .2, .2, z, m['frame_dk'], .04, .08)
    rr_panel(m, .34, .12, .2, z, m['lamp'], .01, .05, y=y - .04)
    for zz in (1.73, 1.87): box(.36, .01, .01, (.2, y - .05, zz), m['frame_dk'], bevel=0)
    l = bpy.data.lights.new('fl', 'AREA'); l.size = .3; l.energy = 8; l.color = hx('#ffc27a')[:3]
    lo = bpy.data.objects.new('fl', l); lo.location = (.2, y - .12, z); lo.rotation_euler = (math.radians(70), 0, 0); link(lo)
    l2 = bpy.data.lights.new('rl', 'POINT'); l2.energy = 12; l2.color = hx('#ffc27a')[:3]
    lo2 = bpy.data.objects.new('rl', l2); lo2.location = (x + .1, BACK - wd(1.9) - .35, 1.9); link(lo2)
    return dict(fig=(1.25, -.7), desc='Brask lights: rib light bar + flush lamp', size='bar along the rib, lamp 0.42 x 0.2 m')

PARTS3 = dict(b_galley=p_b_galley, b_messtable=p_b_messtable, b_workbench=p_b_workbench, b_toolwall=p_b_toolwall,
              b_medlocker=p_b_medlocker, b_walllamp=p_b_walllamp)

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--'):] if '--' in sys.argv else sys.argv
    import parts2
    allp = dict(P1); allp.update(parts2.PARTS2); allp.update(PARTS3)
    run(argv, allp)
