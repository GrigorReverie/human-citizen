"""Brask interior parts kit, true scale (metres). Usage: python3 parts.py <part> <outdir>"""
import sys, math, bpy
from mathutils import Vector, Matrix
sys.path.insert(0, '/home/user/kit')
from klib import *

def mats():
    return dict(
        frame=M('frame', '#6c7375', .45, .55, .3),
        frame_dk=M('frame_dk', '#474c50', .5, .5, .25),
        panel=M('panel', '#c6c0ae', .55, .1, .45),
        olive=M('olive', '#727253', .6, .1, .4),
        steel=M('steel', '#a3a7a9', .32, .9, .2),
        rubber=M('rubber', '#242427', .8, 0, .1),
        leather=M('leather', '#33353a', .55, 0, .15),
        canvas=M('canvas', '#5f5b3d', .85, 0, .45),
        crate=M('crate', '#6f5d3e', .7, .05, .5),
        pallet=M('pallet', '#5a5650', .8, 0, .5),
        red=M('red', '#a4271e', .4, .1, .2),
        copper=M('copper', '#b26e3e', .35, .85, .3),
        yellow=M('yellow', '#c4962c', .45, .2, .35),
        ochre=M('ochre', '#a8823a', .55, .1, .4),
        suit=M('suit', '#d9d5c9', .6, 0, .25),
        suit_dk=M('suit_dk', '#5b6066', .6, 0, .2),
        glass=M('glass', '#1f2d36', .08, .2, 0),
        dark=M('dark', '#1c1d20', .8, 0, 0),
        inside=M('inside', '#3a3d40', .7, 0, .2),
        bluegrey=M('bluegrey', '#5f6d76', .45, .35, .35),
        cream=M('cream', '#e3dccb', .6, 0, .1),
        c1=M('c1', '#a9432b', .5, 0, .1), c2=M('c2', '#3a6886', .5, 0, .1), c3=M('c3', '#c4a03c', .5, 0, .1),
        c4=M('c4', '#3e7448', .5, 0, .1), c5=M('c5', '#2a2a2c', .5, 0, .1),
        scr_g=M('scr_g', '#0f1a14', .2, 0, 0, emit='#6fe08f', estr=3),
        scr_a=M('scr_a', '#1a140c', .2, 0, 0, emit='#ffb24a', estr=3),
        lamp=M('lamp', '#fff2d8', .3, 0, 0, emit='#ffd9a0', estr=12),
        hover=M('hover', '#203038', .3, .3, 0, emit='#7fd7e8', estr=2),
        white=M('white', '#e8e4da', .6, 0, .05),
    )

def rr(w, h, r, n=6, cx=0, cz=0):
    pts = []
    for (sx, sz, a0) in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        ccx, ccz = cx + sx * (w / 2 - r), cz + sz * (h / 2 - r)
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n); pts.append((ccx + r * math.cos(a), ccz + r * math.sin(a)))
    return pts

def cut(obj, cutter):
    m = obj.modifiers.new('cut', 'BOOLEAN'); m.object = cutter; m.operation = 'DIFFERENCE'; m.solver = 'EXACT'
    cutter.hide_render = True; cutter.display_type = 'WIRE'
    # boolean before bevel
    if 'bv' in obj.modifiers:
        bpy.context.view_layer.objects.active = obj
        with bpy.context.temp_override(object=obj):
            bpy.ops.object.modifier_move_to_index(modifier='cut', index=0)

def sweep(path, prof, mat, smooth=False):
    """path: list of Vector in XZ (y=0 plane). prof: list of (n, y) offsets."""
    import bmesh
    me = bpy.data.meshes.new('sw'); o = bpy.data.objects.new('sw', me); link(o); bm = bmesh.new(); rings = []
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        n = Vector((-t.z, 0, t.x))
        rings.append([bm.verts.new(p + n * a + Vector((0, b, 0))) for a, b in prof])
    k = len(prof)
    for i in range(len(rings) - 1):
        for j in range(k):
            bm.faces.new((rings[i][j], rings[i][(j + 1) % k], rings[i + 1][(j + 1) % k], rings[i + 1][j]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free(); me.materials.append(mat)
    return o

# ------------------------------------------------------------------ parts
def p_rib(m):
    """Ring frame segment: floor to crown, I-beam 0.22 deep, ~2.6 m tall (frames every 1.5 m)."""
    path = [Vector((0, 0, z)) for z in [0.06 + i * 0.1 for i in range(15)]]
    R = 1.05; cx, cz = R, 1.46
    for i in range(1, 25):
        a = math.radians(180 - 90 * i / 24); path.append(Vector((cx + R * math.cos(a), 0, cz + R * math.sin(a))))
    path.append(Vector((cx + 0.35, 0, cz + R)))
    D, F, tw, tf = .22, .15, .022, .026
    prof = [(0, -F/2), (tf, -F/2), (tf, -tw/2), (D - tf, -tw/2), (D - tf, -F/2), (D, -F/2), (D, F/2), (D - tf, F/2), (D - tf, tw/2), (tf, tw/2), (tf, F/2), (0, F/2)]
    sweep(path, [(-a + D / 2 - D / 2, b) for a, b in prof], m['frame'])
    # gussets along the web (lightening plates) and rivets on the flange
    for i in range(1, len(path) - 1, 3):
        p = path[i]; t = (path[i + 1] - path[i - 1]).normalized(); n = Vector((-t.z, 0, t.x))
        g = box(.012, .1, .16, tuple(p - n * .11), m['frame_dk'], bevel=.002)
        g.rotation_euler = (0, -math.atan2(t.z, t.x) + math.pi / 2, 0)
        for s in (-1, 1):
            q = p + Vector((0, s * .052, 0)) + n * .0
            cyl(.01, .008, tuple(q + Vector((0, -.0, 0)) - n * .0), m['steel'], (0, 0, 0), 8, 0)
    # foot plate + bolts
    box(.42, .3, .02, (-.11, 0, .01), m['frame_dk'])
    for x in (-.27, .05):
        for y in (-.1, .1): cyl(.016, .025, (x, y, .03), m['steel'], None, 6, 0)
    # cable clips + a bundle running up the inside face (runs live on ribs)
    pts = [(.03, -.05, z) for z in (.06, .6, 1.2)] + [(.2, -.05, 2.15), (.75, -.05, 2.42), (1.4, -.05, 2.42)]
    tube(pts, .018, m['c2'], 8); tube([(x + .03, y - .03, z) for x, y, z in pts], .013, m['c1'], 8)
    return dict(fig=(.9, -1.2), desc='Hull rib (ring frame)', size='2.6 m tall, 0.22 m I-beam, every 1.5 m')

def p_wallplate(m):
    W, H, T = 1.5, 2.3, .04
    for i, x in enumerate((-.375, .375)):
        box(.74, T, H - .32, (x, 0, .32 + (H - .32) / 2), m['panel'], bevel=.006)
    box(W, T + .01, .3, (0, -.003, .16), m['olive'], bevel=.006)  # kick plate
    box(W + .04, T + .04, .04, (0, 0, .02), m['frame_dk'])          # floor channel
    for x in (-.76, 0, .76): box(.04, T + .03, H, (x, -.006, H / 2), m['frame'], bevel=.004)
    box(W + .04, T + .03, .05, (0, -.006, H - .025), m['frame'], bevel=.004)
    for x in (-.735, -.015, .015, .735): rivets((x, -.038, .4), (x, -.038, 2.22), 14, m['steel'])
    rivets((-.7, -.038, .29), (.7, -.038, .29), 12, m['steel'])
    # removable maintenance panel (quarter-turn latches) with pipes visible on the edge
    box(.5, .025, .5, (.375, -.03, .85), m['panel'], bevel=.01)
    box(.46, .01, .46, (.375, -.044, .85), m['olive'], bevel=.004)
    for dx in (-.2, .2):
        for dz in (-.2, .2): cyl(.018, .012, (.375 + dx, -.047, .85 + dz), m['steel'], (90, 0, 0), 10, .002)
    box(.12, .012, .03, (.375, -.05, 1.06), m['dark'], bevel=.003)  # pull handle slot
    # 0G grab rail
    grab_rail((-.6, -.04, 1.15), (.1, -.04, 1.15), m['steel'])
    # small status light
    box(.06, .02, .04, (-.55, -.045, 1.7), m['scr_a'], bevel=.004)
    return dict(fig=(1.3, -.4), desc='Wall plate with access panel', size='1.5 x 2.3 m, access panel 0.5 m')

def p_grating(m):
    S, Z = 1.5, .32
    for x in (-S/2 + .02, S/2 - .02):
        box(.04, S, .06, (x, 0, Z - .03), m['frame'])
    for y in (-S/2 + .02, S/2 - .02):
        box(S, .04, .06, (0, y, Z - .03), m['frame'])
    box(.04, S, .06, (0, 0, Z - .03), m['frame']); box(S, .04, .06, (0, 0, Z - .03), m['frame'])
    for qx in (-1, 1):
        for qy in (-1, 1):
            cx, cy = qx * S / 4, qy * S / 4; w = S / 2 - .06
            for k in range(14):
                y = cy - w / 2 + (k + .5) * w / 14
                box(w, .012, .035, (cx, y, Z - .018), m['frame_dk'], bevel=0)
            for k in range(4):
                x = cx - w / 2 + (k + .5) * w / 4
                box(.01, w, .025, (x, cy, Z - .022), m['frame_dk'], bevel=0)
            cyl(.012, .006, (cx + w / 2 - .04, cy - w / 2 + .04, Z + .002), m['steel'], None, 8, 0)
    for x in (-S/2 + .05, S/2 - .05):
        for y in (-S/2 + .05, S/2 - .05):
            box(.05, .05, Z - .06, (x, y, (Z - .06) / 2), m['frame_dk']); box(.12, .12, .01, (x, y, .005), m['frame_dk'])
    # underfloor runs: pipes + cables
    tube([(-.95, -.35, .12), (.95, -.35, .12)], .045, m['copper'], 0)
    tube([(-.95, -.18, .1), (.95, -.18, .1)], .035, m['frame'], 0)
    for i, (c, y) in enumerate(((m['c1'], .1), (m['c2'], .16), (m['c3'], .22), (m['c4'], .28))):
        tube([(-1.0, y, .06), (-.4, y + .02, .05), (.4, y - .02, .06), (1.0, y + .05, .07)], .02, c, 8)
    for x in (-.45, .45): box(.03, .8, .02, (x, -.1, .17), m['steel'])
    return dict(fig=(1.25, .2), desc='Deck grating tile over underfloor runs', size='1.5 x 1.5 m, deck 0.32 m over runs')

def p_hatch(m):
    BW, BH, BT = 1.9, 2.7, .14
    bulk = box(BW, BT, BH, (0, 0, BH / 2), m['panel'], bevel=.01)
    OW, OH, SILL = .9, 2.0, .2
    c = poly_prism(rr(OW, OH, .3), .6, None, (0, 0, SILL + OH / 2), bevel=0); cut(bulk, c)
    fr = poly_prism(rr(OW + .22, OH + .22, .4), .2, m['frame'], (0, -.02, SILL + OH / 2), bevel=.012)
    c2 = poly_prism(rr(OW, OH, .3), .6, None, (0, 0, SILL + OH / 2), bevel=0); cut(fr, c2)
    # door leaf (closed), dogs, porthole, wheel
    leaf = poly_prism(rr(OW + .06, OH + .06, .32), .08, m['bluegrey'], (0, -.12, SILL + OH / 2), bevel=.012)
    zc = SILL + OH / 2
    torus(.11, .02, (0, -.17, zc + .52), m['frame'], (90, 0, 0)); cyl(.1, .02, (0, -.162, zc + .52), m['glass'], (90, 0, 0), 24, 0)
    torus(.16, .016, (0, -.21, zc - .05), m['steel'], (90, 0, 0))
    for a in (0, 120, 240):
        r = math.radians(a); box(.32, .014, .02, (0, -.205, zc - .05), m['steel'], (0, a, 0), bevel=.002)
    cyl(.04, .07, (0, -.18, zc - .05), m['steel'], (90, 0, 0), 12)
    for (x, z) in ((-.5, zc + .65), (-.5, zc - .65), (.5, zc + .65), (.5, zc - .65)):
        box(.12, .05, .05, (x, -.16, z), m['frame_dk'], bevel=.006)
    for z in (zc + .7, zc - .7): box(.08, .14, .2, (-.53, -.14, z), m['frame_dk'], bevel=.01)  # hinges
    box(OW + .3, .3, .06, (0, -.05, SILL - .03), m['frame'], bevel=.006)  # raised sill
    # feet / braces
    for x in (-BW / 2 + .1, BW / 2 - .1):
        poly_prism([(0, 0), (.0, .5), (-.4, 0)], .06, m['frame_dk'], (x, -.07, 0), (0, 0, 90), bevel=.004)
    # room panel + grab handles both sides
    box(.22, .05, .3, (.78, -.09, 1.45), m['frame_dk'], bevel=.008); box(.17, .01, .14, (.78, -.117, 1.5), m['scr_g'], bevel=0)
    for k in range(3): cyl(.012, .01, (.73 + k * .05, -.118, 1.36), m['scr_a'] if k == 0 else m['steel'], (90, 0, 0), 8, 0)
    for x in (-.72, .62): grab_rail((x, -.07, .95), (x, -.07, 1.75), m['steel'])
    rivets((-.9, -.072, 2.62), (.9, -.072, 2.62), 16, m['steel'])
    return dict(fig=(1.55, -.6), desc='Pressure hatch in bulkhead', size='opening 0.9 x 2.0 m, 0.2 m sill, top 2.2 m')

def p_tray(m):
    L, W, Z = 2.4, .45, 2.15
    for y in (-W / 2, W / 2):
        box(L, .02, .1, (0, y, Z), m['frame'], bevel=.003); box(L, .05, .015, (0, y - math.copysign(.015, y) * -1 * 0, Z - .05), m['frame'], bevel=.002)
    for k in range(9): box(.03, W, .02, (-L / 2 + .1 + k * (L - .2) / 8, 0, Z - .04), m['frame_dk'], bevel=.002)
    for x in (-.8, .8):
        box(.04, W + .1, .04, (x, 0, Z - .07), m['frame_dk'])
        for y in (-W / 2 - .03, W / 2 + .03): cyl(.009, .5, (x, y, Z + .18), m['steel'], None, 8, 0)
    box(L + .3, .25, .1, (0, 0, Z + .45), m['frame_dk'])  # ceiling channel stub
    cols = [m['c1'], m['c2'], m['c3'], m['c4'], m['c5'], m['c2'], m['c1'], m['c5']]
    for i, c in enumerate(cols):
        y = -W / 2 + .05 + i * (W - .1) / 7; r = .018 + (i % 3) * .006
        tube([(-L / 2 - .35, y, Z - .25 - (i % 3) * .05), (-L / 2 - .05, y, Z - .02 + r), (0, y + .01 * (i % 2), Z - .02 + r), (L / 2 + .05, y, Z - .02 + r), (L / 2 + .3, y + .05, Z - .2)], r, c, 10)
    tube([(-L / 2 - .2, .0, Z + .2), (L / 2 + .2, .0, Z + .2)], .05, m['bluegrey'], 0)  # duct above
    return dict(fig=(1.2, 1.0), desc='Overhead cable tray', size='2.4 m run, 0.45 m wide, at 2.15 m')

def p_locker(m):
    W, D, H = 1.0, .6, 2.0; base = .08
    box(W, D, base, (0, 0, base / 2), m['frame_dk'])
    body = box(W, D, H - base, (0, 0, base + (H - base) / 2), m['bluegrey'], bevel=.01)
    c = box(W / 2 - .05, D, H - base - .1, (W / 4, -.06, base + (H - base) / 2), None, bevel=0); cut(body, c)
    box(.02, D - .04, H - base - .1, (0, -.01, base + (H - base) / 2), m['bluegrey'])
    box(W / 2 - .06, .02, H - base - .12, (W / 4, D / 2 - .05, base + (H - base) / 2), m['inside'], bevel=0)
    # left door closed: vents, latch, name plate
    box(W / 2 - .03, .025, H - base - .06, (-W / 4, -D / 2 - .012, base + (H - base) / 2), m['bluegrey'], bevel=.006)
    for k in range(6): box(.3, .01, .012, (-W / 4, -D / 2 - .027, 1.65 + k * .035), m['dark'], bevel=0)
    box(.03, .03, .18, (-.06, -D / 2 - .035, 1.05), m['steel'], bevel=.006)
    box(.12, .008, .05, (-W / 4, -D / 2 - .028, 1.85 - .0), m['cream'], bevel=0)
    # right door open ~105 deg, hinged on the right edge
    dw = W / 2 - .03; ang = math.radians(105); hx_, hy = W / 2, -D / 2
    cx, cy = hx_ - math.cos(ang) * dw / 2 * -1 * -1, hy - math.sin(ang) * dw / 2
    th = math.radians(-105); dirv = Vector((math.cos(th), math.sin(th), 0))
    hng = Vector((.03, -D / 2 - .012, 0))
    cen = hng + dirv * dw / 2
    d = box(dw, .025, H - base - .06, (cen.x, cen.y, base + (H - base) / 2), m['bluegrey'], bevel=.006)
    d.rotation_euler = (0, 0, th)
    tip = hng + dirv * (dw - .05)
    box(.03, .03, .18, (tip.x - .02, tip.y - .02, 1.05), m['steel'], bevel=.006)
    for k in range(6):
        q = hng + dirv * dw / 2; o = box(.3, .01, .012, (q.x, q.y, 1.65 + k * .035), m['dark'], bevel=0); o.rotation_euler = (0, 0, th)
        o.location = (q.x + math.sin(th) * .015, q.y - math.cos(th) * .015, 1.65 + k * .035)
    # suit hanging (0G: shoulder clamp + leg strap)
    sx = W / 4; sy = .02
    sph(.13, (sx, sy, 1.72), m['suit'], 1, 1, 1.05); cyl(.1, .015, (sx, sy - .05, 1.72), m['glass'], (90, 0, 0), 20, 0)
    sph(.2, (sx, sy, 1.36), m['suit'], 1.0, .6, 1.25)
    for s in (-1, 1):
        cyl(.055, .5, (sx + s * .19, sy, 1.27), m['suit'], (0, s * 8, 0), 12)
        cyl(.07, .78, (sx + s * .08, sy, .62), m['suit'], None, 12)
        box(.11, .16, .1, (sx + s * .08, sy - .03, .2), m['suit_dk'], bevel=.02)
    box(.32, .14, .2, (sx, sy, 1.02), m['suit_dk'], bevel=.02)
    box(.36, .04, .04, (sx, sy + .05, 1.62), m['steel'])  # shoulder clamp bar
    box(.36, .02, .04, (sx, sy - .1, .55), m['canvas'], bevel=.004)  # leg strap
    return dict(fig=(1.0, .3), desc='Suit locker (one open)', size='1.0 x 0.6 x 2.0 m')

def seat(m, cap=False):
    O = []
    def add(o): O.append(o); return o
    z0 = .5 if not cap else .72
    add(cyl(.09, z0 - .12 - (.2 if cap else 0), (0, 0, (z0 - .12 + (.2 if cap else 0)) / 2 + (.0)), m['frame'], None, 16))
    add(box(.56, .52, .1, (0, 0, z0), m['leather'], bevel=.03, seg=3))
    add(box(.62, .5, .06, (0, 0, z0 - .07), m['frame_dk']))
    back = add(box(.56, .12, .85, (0, .3, z0 + .45), m['leather'], (-10, 0, 0), bevel=.035, seg=3))
    add(box(.6, .06, .8, (0, .36, z0 + .44), m['frame_dk'], (-10, 0, 0)))
    add(box(.32, .12, .22, (0, .41, z0 + .98), m['leather'], (-10, 0, 0), bevel=.04, seg=3))
    for s in (-1, 1):
        add(box(.09, .55, .22, (s * .29, .02, z0 + .1), m['leather'], bevel=.03, seg=3))
        add(box(.05, .16, .35, (s * .28, .32, z0 + .55), m['leather'], (-10, 0, 0), bevel=.02))
        add(box(.11, .48, .06, (s * .4, -.02, z0 + .26), m['frame_dk'], bevel=.01))
        add(box(.04, .04, .25, (s * .4, .2, z0 + .12), m['frame_dk']))
        add(box(.06, .02, .62, (s * .13, .235, z0 + .5), m['canvas'], (-10, 0, s * 6), bevel=.003))  # harness
        add(box(.06, .3, .02, (s * .13, .1, z0 + .065), m['canvas'], bevel=.003))
    add(box(.36, .02, .06, (0, -.06, z0 + .08), m['canvas'], bevel=.003))
    add(cyl(.04, .02, (0, .22, z0 + .2), m['steel'], (80, 0, 0), 12, 0))
    if not cap:
        add(cyl(.016, .2, (.4, -.12, z0 + .38), m['rubber'], None, 8)); add(sph(.035, (.4, -.12, z0 + .5), m['rubber'], 1, 1, 1.6))
        add(box(.07, .1, .08, (-.4, -.1, z0 + .32), m['rubber'], bevel=.015))
        add(box(.5, .06, .04, (0, -.38, .12), m['frame'], bevel=.01))  # foot bar
        add(box(.06, .34, .04, (0, -.2, .12), m['frame'], bevel=.01))
        add(cyl(.28, .04, (0, 0, .02), m['frame_dk'], None, 24))
    else:
        for sx_ in (-1, 1):
            add(box(.13, .2, .03, (sx_ * .4, -.1, z0 + .305), m['frame_dk'], bevel=.006))
            for k in range(3): add(cyl(.012, .01, (sx_ * .4 - .03 + k * .03, -.15, z0 + .322), [m['scr_g'], m['scr_a'], m['steel']][k], None, 8, 0))
        add(cyl(.014, .35, (.47, .1, z0 + .45), m['frame_dk'], None, 8))
        add(box(.3, .02, .2, (.47, -.05, z0 + .72), m['frame_dk'], (0, 0, -30), bevel=.006))
        add(box(.27, .01, .17, (.47, -.06, z0 + .72), m['scr_g'], (0, 0, -30), bevel=0))
    return O

def parent_rot(objs, rz):
    e = bpy.data.objects.new('root', None); link(e); e.rotation_euler = (0, 0, math.radians(rz))
    for o in objs: o.parent = e

def p_pilotseat(m):
    parent_rot(seat(m, False), -25)
    return dict(fig=(1.0, .3), desc='Pilot seat (swivel, sticks, harness)', size='seat 0.5 m, back to 1.45 m')

def p_captainchair(m):
    O = seat(m, True)
    O.append(cyl(.4, .2, (0, 0, .1), m['frame'], None, 40, .012))   # small plinth, 0.8 m
    O.append(cyl(.37, .02, (0, 0, .21), m['frame_dk'], None, 40))
    O.append(box(.4, .24, .1, (0, -.5, .05), m['frame'], bevel=.01))   # one step
    for a in range(0, 360, 45):
        r = math.radians(a); O.append(cyl(.018, .015, (.35 * math.cos(r), .35 * math.sin(r), .205), m['steel'], None, 8, 0))
    parent_rot(O, -25)
    return dict(fig=(1.1, .4), desc="Captain's command seat (small plinth)", size='plinth 0.8 m x 0.2 m, seat 0.72 m')

def p_bunk(m):
    W, H = 2.2, 2.3
    box(W, .06, H, (0, .25, H / 2), m['panel'], bevel=.006)
    box(W, .065, .3, (0, .25, .15), m['olive'], bevel=.006)
    for x in (-1.1, 1.1): box(.05, .08, H, (x, .24, H / 2), m['frame'])
    Z = .55; BW, BD = 2.0, .8
    box(BW, BD, .05, (0, .22 - BD / 2, Z), m['frame'], bevel=.008)
    box(BW - .06, BD - .06, .12, (0, .22 - BD / 2, Z + .08), m['canvas'], bevel=.04, seg=3)
    box(.4, .5, .08, (-.75, .22 - BD / 2 + .05, Z + .17), m['cream'], bevel=.03, seg=3)
    box(1.3, .72, .09, (.25, .22 - BD / 2, Z + .17), m['olive'], bevel=.035, seg=3)  # sleeping bag
    for x in (-.2, .55): box(.06, .8, .015, (x, .22 - BD / 2, Z + .225), m['dark'], bevel=.002)  # 0G restraint straps
    for x in (-.95, .95):
        tube([(x, .2, Z + .75), (x, -.55, Z + .02)], .012, m['steel'], 0)  # support struts
        box(.06, .06, .06, (x, -.55, Z + .01), m['frame_dk'])
    box(.3, .04, .08, (-.6, .2, Z + 1.1), m['frame_dk'], bevel=.01); box(.24, .01, .04, (-.6, .175, Z + 1.08), m['lamp'], bevel=0)
    box(.4, .05, .3, (.55, .2, Z + .95), m['canvas'], bevel=.02)  # pouch
    grab_rail((-.3, .21, Z + 1.35), (.3, .21, Z + 1.35), m['steel'], .06)
    return dict(fig=(1.5, -.8), desc='Fold-down bunk', size='2.0 x 0.8 m at 0.55 m')

def p_crewpod(m):
    L, W, H = 6.0, 2.3, 2.4
    shell = box(L, W, H, (0, 0, H / 2 + .12), m['panel'], bevel=.35, seg=6)
    inner = box(L - .2, W - .2, H - .2, (0, 0, H / 2 + .12), None, bevel=0); cut(shell, inner)
    box(L - .22, W - .22, H - .22, (0, 0, H / 2 + .12), m['inside'], bevel=0).scale = (1, 1, 1)
    door = poly_prism(rr(.9, 1.95, .28), .6, None, (1.5, -W / 2, 1.2), (0, 0, 0), bevel=0); cut(shell, door)
    win = poly_prism(rr(1.0, .55, .2), .6, None, (-1.3, -W / 2, 1.55), bevel=0); cut(shell, win)
    endw = poly_prism(rr(.9, .5, .2), .6, None, (L / 2, 0, 1.6), (0, 0, 90), bevel=0); cut(shell, endw)
    cyl(.001, .001, (0, 0, 0))
    box(1.0, .02, .55, (-1.3, -W / 2 + .08, 1.55), m['glass'], bevel=0)
    box(.02, .9, .5, (L / 2 - .08, 0, 1.6), m['glass'], bevel=0)
    fr = poly_prism(rr(1.05, 2.1, .33), .06, m['frame'], (1.5, -W / 2 - .01, 1.2), bevel=.01)
    c2 = poly_prism(rr(.9, 1.95, .28), .6, None, (1.5, -W / 2, 1.2), bevel=0); cut(fr, c2)
    # interior seen through the door: bunk + warm lamp
    box(1.9, .7, .06, (1.6, .55, .7), m['frame'], bevel=.005); box(1.85, .65, .1, (1.6, .55, .78), m['canvas'], bevel=.03)
    box(1.9, .7, .06, (1.6, .55, 1.6), m['frame'], bevel=.005); box(1.85, .65, .1, (1.6, .55, 1.68), m['olive'], bevel=.03)
    box(.5, .05, .05, (1.6, .9, 2.25), m['lamp'], bevel=0)
    light = bpy.data.lights.new('podlamp', 'POINT'); light.energy = 60; light.color = hx('#ffc27a')[:3]; light.shadow_soft_size = .3
    lo = bpy.data.objects.new('podlamp', light); lo.location = (1.6, .3, 2.0); link(lo)
    # seams, skids, latches, step, panel, grab rails
    for x in (-1.6, .2, 2.4): box(.02, W + .02, H - .6, (x, 0, H / 2 + .12), m['frame_dk'], bevel=0).scale = (1, 1, 1)
    for y in (-.8, .8): box(L - .4, .14, .12, (0, y, .06), m['frame_dk'], bevel=.01)
    for x in (-2.5, -.6, 1.0, 2.6):
        for y in (-.8, .8): box(.2, .22, .1, (x, y, .14), m['steel'], bevel=.01)
    box(.8, .4, .12, (1.5, -W / 2 - .25, .06), m['frame'], bevel=.01)
    box(.22, .05, .3, (2.25, -W / 2 - .02, 1.45), m['frame_dk'], bevel=.01); box(.17, .01, .14, (2.25, -W / 2 - .05, 1.5), m['scr_g'], bevel=0)
    grab_rail((.85, -W / 2 + .02, .8), (.85, -W / 2 + .02, 1.8), m['steel'])
    box(1.6, .02, .1, (-1.3, -W / 2 - .0, .5), m['olive'], bevel=.004)
    return dict(fig=(3.6, -2.2), desc='Expedition crew pod (4 bunks)', size='6.0 x 2.3 x 2.5 m')

def p_crate(m):
    box(1.0, 1.0, .12, (0, 0, .06), m['pallet'], bevel=.01)
    for x in (-.35, .35): box(.15, 1.0, .02, (x, 0, .121), m['dark'], bevel=0)
    box(.96, .96, .82, (0, 0, .12 + .41), m['crate'], bevel=.04, seg=3)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (.16, .9): box(.12, .12, .1, (sx * .44, sy * .44, sz), m['frame_dk'], bevel=.015)
    box(.98, .99, .05, (0, 0, .6), m['canvas'], bevel=.006)  # strap around
    box(.06, .99, .845, (.18, 0, .53), m['canvas'], bevel=.004); box(.06, .99 + .0, .845, (-.18, 0, .53), m['canvas'], bevel=.004)
    box(.08, .02, .06, (0, -.495, .6), m['steel'], bevel=.004)
    box(.3, .012, .18, (0, -.485, .78), m['cream'], bevel=.002)
    for y in (-.2, .2): box(.06, .03, .03, (.49, y, .75), m['steel'], bevel=.004)
    for x in (-.4, .4): torus(.03, .007, (x, -.505, .1), m['steel'], (90, 0, 0), 12, 6)
    return dict(fig=(1.0, -.3), desc='Cargo crate on pallet (1 m cell)', size='1.0 x 1.0 x 0.95 m')

def p_hoist(m):
    Z = 3.0; L = 3.0
    D, F = .2, .1
    box(L, F, .014, (0, 0, Z - D / 2), m['frame'], bevel=.002); box(L, F, .014, (0, 0, Z + D / 2), m['frame'], bevel=.002)
    box(L, .012, D, (0, 0, Z), m['frame'], bevel=0)
    for x in (-1.2, 1.2):
        box(.12, .2, .3, (x, 0, Z + .25), m['frame_dk'], bevel=.008); box(.4, .3, .04, (x, 0, Z + .42), m['frame_dk'])
    box(L + .3, .5, .08, (0, 0, Z + .48), m['frame_dk'])
    # trolley + hoist
    for s in (-1, 1): box(.3, .03, .22, (.2, s * .075, Z - .03), m['yellow'], bevel=.01)
    for s in (-1, 1):
        for x in (.1, .3): cyl(.035, .02, (x, s * .06, Z - D / 2 + .02 + .0), m['steel'], (90, 0, 0), 12)
    cyl(.14, .4, (.2, 0, Z - .34), m['yellow'], (90, 0, 0), 24, .02)
    box(.22, .22, .22, (.2, .26, Z - .34), m['yellow'], bevel=.02)
    for s in (-1, 1): cyl(.15, .03, (.2, s * .2, Z - .34), m['frame_dk'], (90, 0, 0), 24)
    chain = [(.2, 0, Z - .5), (.2, 0, 1.55)]
    for k in range(32):
        z = Z - .5 - k * (Z - .5 - 1.55) / 32
        torus(.022, .006, (.2, 0, z), m['steel'], (90 if k % 2 else 0, 0, 90 if k % 2 else 0), 8, 5)
    box(.16, .1, .2, (.2, 0, 1.45), m['yellow'], bevel=.02)
    cyl(.02, .1, (.2, 0, 1.3), m['steel'], None, 8)
    t = tube([(.2, 0, 1.25), (.24, 0, 1.12), (.2, 0, 1.04), (.13, 0, 1.08), (.14, 0, 1.14)], .022, m['steel'], 8)
    tube([(.35, .2, Z - .45), (.4, .25, 2.0), (.38, .25, 1.6)], .006, m['c5'], 6)
    box(.06, .04, .14, (.38, .25, 1.55), m['yellow'], bevel=.01)  # pendant control
    return dict(fig=(1.4, .9), desc='Hold gantry hoist', size='3.0 m beam at 3.0 m, hook to 1.0 m')

def p_catwalk(m):
    L, W, Z = 3.0, 1.0, 1.2
    for y in (-W / 2, W / 2): box(L, .05, .14, (0, y, Z - .07), m['frame'], bevel=.004)
    for x in (-L / 2, L / 2): box(.05, W, .14, (x, 0, Z - .07), m['frame'], bevel=.004)
    for k in range(int(L / .035)):
        box(.008, W - .04, .03, (-L / 2 + .02 + k * .035, 0, Z - .018), m['frame_dk'], bevel=0)
    for k in range(6): box(L - .04, .008, .025, (0, -W / 2 + .1 + k * .16, Z - .024), m['frame_dk'], bevel=0)
    for x in (-L / 2 + .05, L / 2 - .05):
        for y in (-W / 2 + .05, W / 2 - .05):
            box(.06, .06, Z - .14, (x, y, (Z - .14) / 2), m['frame_dk']); box(.16, .16, .015, (x, y, .008), m['frame_dk'])
    box(.06, .06, Z - .14, (0, W / 2 - .05, (Z - .14) / 2), m['frame_dk'])
    poly_prism([(0, 0), (.5, 0), (0, -.5)], .05, m['frame_dk'], (-L / 2 + .06, W / 2 - .05, Z - .14), bevel=.003)
    # rails on the back side and far end (open front faces the camera, ladder at the right)
    def rail(p0, p1, n):
        a, b = Vector(p0), Vector(p1)
        for i in range(n + 1):
            q = a + (b - a) * i / n; cyl(.02, 1.05, (q.x, q.y, Z + .525), m['steel'], None, 10)
        tube([(a.x, a.y, Z + 1.05), (b.x, b.y, Z + 1.05)], .022, m['steel'], 0)
        tube([(a.x, a.y, Z + .55), (b.x, b.y, Z + .55)], .016, m['steel'], 0)
        d = (b - a).normalized(); nrm = Vector((-d.y, d.x, 0))
        box((b - a).length, .01, .12, tuple((a + b) / 2 + Vector((0, 0, .06 + Z))), m['ochre'], (0, 0, math.degrees(math.atan2(d.y, d.x))), bevel=.002)
    rail((-L / 2 + .03, W / 2 - .03, 0), (L / 2 - .03, W / 2 - .03, 0), 3)
    rail((-L / 2 + .03, -W / 2 + .03, 0), (-L / 2 + .03, W / 2 - .03, 0), 1)
    rail((-L / 2 + .03, -W / 2 + .03, 0), (.6, -W / 2 + .03, 0), 2)
    # ladder off the front edge
    lx = 1.05
    for s in (-1, 1): cyl(.022, Z + 1.0, (lx + s * .22, -W / 2 - .06, (Z + 1.0) / 2), m['steel'], None, 10)
    for k in range(4): cyl(.016, .44, (lx, -W / 2 - .06, .3 + k * .3), m['steel'], (0, 90, 0), 8)
    for s in (-1, 1): box(.08, .1, .02, (lx + s * .22, -W / 2 - .06, .01), m['frame_dk'])
    return dict(fig=(2.0, -1.1), desc='Catwalk with rail + ladder', size='3.0 x 1.0 m deck at 1.2 m, rail 1.05 m')

def p_fire(m):
    box(1.2, .06, 2.3, (0, .2, 1.15), m['panel'], bevel=.006); box(1.2, .065, .3, (0, .2, .15), m['olive'], bevel=.006)
    box(.62, .12, 1.0, (-.1, .13, .95), m['red'], bevel=.01)
    box(.54, .02, .92, (-.1, .07, .95), m['inside'], bevel=0)
    # extinguisher in clamps
    cyl(.085, .52, (-.22, .02, .76), m['red'], None, 24, .01); sph(.085, (-.22, .02, 1.02), m['red'], 1, 1, .6)
    box(.06, .04, .08, (-.22, .02, 1.11), m['frame_dk'], bevel=.01); box(.1, .02, .02, (-.2, .0, 1.16), m['steel'], bevel=.004)
    tube([(-.18, .0, 1.1), (-.12, -.04, 1.0), (-.12, -.05, .7), (-.16, -.04, .62)], .012, m['rubber'], 8)
    for z in (.62, .9): torus(.09, .01, (-.22, .02, z), m['steel'], None, 24, 6)
    # fire blanket pouch + axe
    box(.18, .06, .24, (.06, .04, 1.25), m['red'], bevel=.02); box(.12, .005, .03, (.06, .008, 1.3), m['white'], bevel=0)
    cyl(.016, .62, (.06, .05, .72), m['ochre'], None, 8); box(.16, .02, .07, (.1, .05, 1.0), m['steel'], bevel=.005)
    # sign plate (red with white flame shape, no text) + alarm box + section fire-door button
    box(.24, .015, .24, (-.1, .145, 1.66), m['red'], bevel=.004)
    poly_prism([(0, -.07), (.05, -.02), (.02, .0), (.03, .07), (-.02, .02), (-.05, -.02)], .004, m['white'], (-.1, .136, 1.66), bevel=0)
    box(.12, .05, .14, (.38, .15, 1.35), m['red'], bevel=.01); cyl(.025, .02, (.38, .12, 1.35), m['white'], (90, 0, 0), 12, 0)
    sph(.04, (.38, .15, 1.75), m['scr_a'], 1, 1, 1)
    grab_rail((-.45, .165, 1.85), (.3, .165, 1.85), m['steel'], .05)
    return dict(fig=(1.0, -.6), desc='Fire station (extinguisher, blanket, alarm)', size='cabinet 0.6 x 1.0 m, extinguisher 0.6 m')

def p_roompanel(m):
    box(1.0, .06, 2.3, (0, .2, 1.15), m['panel'], bevel=.006); box(1.0, .065, .3, (0, .2, .15), m['olive'], bevel=.006)
    box(.46, .08, .34, (0, .13, 1.42), m['frame_dk'], bevel=.012)
    box(.38, .01, .2, (0, .088, 1.45), m['scr_g'], bevel=0)
    for i, (mat, w) in enumerate(((m['scr_a'], .22), (m['scr_g'], .3), (m['scr_g'], .15))):
        box(w, .004, .022, (-.17 + w / 2, .081, 1.51 - i * .05), mat, bevel=0)
    for k in range(5): box(.045, .03, .03, (-.16 + k * .08, .085, 1.3), m['steel'] if k else m['red'], bevel=.006)
    tube([(.18, .14, 1.6), (.18, .15, 2.4)], .02, m['frame'], 0)
    box(.08, .05, .05, (.18, .15, 1.58), m['frame_dk'])
    sph(.035, (-.18, .14, 1.68), m['scr_a'])
    box(.2, .02, .06, (0, .15, 1.95), m['cream'], bevel=.002)  # room label plate (blank)
    grab_rail((-.38, .165, 1.0), (.38, .165, 1.0), m['steel'], .05)
    return dict(fig=(.9, -.5), desc='Room panel (status, lights, doors)', size='0.46 x 0.34 m at 1.45 m')

def p_cradle(m):
    # M-size bay: rails + cradle + cooler module, service face to the front
    for x in (-.35, .35):
        box(.08, 1.8, .06, (x, .2, .03), m['frame_dk'], bevel=.006); box(.03, 1.8, .03, (x, .2, .075), m['steel'], bevel=.004)
    for y in (-.6, .2, 1.0): box(.86, .08, .04, (0, y, .02), m['frame_dk'])
    box(.9, .9, .08, (0, .2, .16), m['frame'], bevel=.01)
    for x in (-.35, .35):
        for y in (-.2, .6): box(.12, .1, .1, (x, y, .11), m['steel'], bevel=.01)  # rail shoes / latches
    box(.86, .86, .7, (0, .2, .55), m['bluegrey'], bevel=.03, seg=3)
    for k in range(14): box(.008, .78, .1, (-.36 + k * .055, .2, .95), m['steel'], bevel=0)  # fins
    box(.8, .02, .6, (0, -.24, .55), m['frame'], bevel=.01)
    for x in (-.28, .28):
        tube([(x, -.25, .4), (x, -.33, .42), (x, -.33, .68), (x, -.25, .7)], .014, m['steel'], 0)
    for k in range(3): cyl(.014, .01, (-.1 + k * .05, -.252, .78), [m['scr_g'], m['scr_g'], m['scr_a']][k], (90, 0, 0), 8, 0)
    box(.24, .01, .1, (.1, -.252, .78), m['cream'], bevel=0)
    for x, c in ((-.25, m['c2']), (.0, m['c2']), (.25, m['c1'])):
        tube([(x, .63, .5), (x, .8, .45), (x, 1.0, .2), (x, 1.2, .12)], .03, c, 8)
    for s in (-1, 1): cyl(.045, .04, (s * .43, .2, .55), m['steel'], (0, 90, 0), 16)
    return dict(fig=(1.1, -.5), desc='Component cradle, M bay (cooler)', size='0.86 m module on 1.8 m rails')

def p_sled(m):
    L, W = 1.6, .9; Z = .26
    box(L, W, .1, (0, 0, Z), m['frame'], bevel=.02)
    box(L - .08, W - .08, .01, (0, 0, Z + .053), m['rubber'], bevel=0)
    for k in range(7): box(L - .12, .01, .006, (0, -W / 2 + .1 + k * .117, Z + .06), m['frame_dk'], bevel=0)
    for x in (-.55, .55):
        for y in (-.3, .3):
            cyl(.13, .06, (x, y, Z - .08), m['frame_dk'], None, 24, .01); cyl(.1, .01, (x, y, Z - .114), m['hover'], None, 24, 0)
            box(.06, .06, Z - .14, (x + .14 * (1 if x > 0 else -1) * 0, y + .17 * (1 if y > 0 else -1), (Z - .14) / 2 + .0), m['frame_dk'])
            box(.1, .1, .015, (x, y + .17 * (1 if y > 0 else -1), .008), m['rubber'])
    for y in (-W / 2 - .02, W / 2 + .02): tube([(-L / 2 + .1, y, Z + .02), (L / 2 - .1, y, Z + .02)], .015, m['steel'], 0)
    for y in (-.33, .33): tube([(-L / 2 + .03, y, Z + .05), (-L / 2 - .02, y, Z + .3), (-L / 2 - .12, y, .98)], .02, m['steel'], 0)
    tube([(-L / 2 - .12, -.36, .98), (-L / 2 - .12, .36, .98)], .022, m['rubber'], 0)
    box(.14, .1, .08, (-L / 2 - .1, 0, .93), m['frame_dk'], bevel=.01); cyl(.012, .01, (-L / 2 - .1, -.051, .94), m['scr_g'], (90, 0, 0), 8, 0)
    return dict(fig=(1.4, -.6), desc='Hover sled (parked on feet)', size='1.6 x 0.9 m deck at 0.3 m')

PARTS = dict(rib=p_rib, wallplate=p_wallplate, grating=p_grating, hatch=p_hatch, tray=p_tray, locker=p_locker,
             pilotseat=p_pilotseat, captainchair=p_captainchair, bunk=p_bunk, crewpod=p_crewpod, crate=p_crate,
             hoist=p_hoist, catwalk=p_catwalk, fire=p_fire, roompanel=p_roompanel, cradle=p_cradle, sled=p_sled)

def frame_camera(meta, res):
    bpy.context.view_layer.update()
    pts = []
    for o in sc().objects:
        if o.type in ('MESH', 'CURVE') and not o.hide_render and o.name != 'GROUND':
            for c in o.bound_box: pts.append(o.matrix_world @ Vector(c))
    if meta.get('fig'):
        fx, fy = meta['fig']; pts += [Vector((fx, fy, 0)), Vector((fx, fy, 1.8))]
    cam = sc().camera; R = cam.matrix_world.to_3x3(); rx, uy = R.col[0], R.col[1]
    xs = [p.dot(rx) for p in pts]; ys = [p.dot(uy) for p in pts]
    w, h = max(xs) - min(xs), max(ys) - min(ys)
    cxv, cyv = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    fwd = -R.col[2]; cur = cam.location
    cam.location = rx * cxv + uy * cyv + fwd * cur.dot(fwd) - fwd * 0 + (cur - rx * cur.dot(rx) - uy * cur.dot(uy) - fwd * cur.dot(fwd))
    cam.location = rx * cxv + uy * cyv + fwd * cur.dot(fwd)
    cam.data.ortho_scale = max(w, h) * (1.3 if meta.get('fig') else 1.6)
    bpy.context.view_layer.update()

def run(argv, parts):
    name, out = argv[1], argv[2]
    res = int(argv[3]) if len(argv) > 3 else 1600
    samples = int(argv[4]) if len(argv) > 4 else 28
    reset(); MATS.clear(); m = mats()
    meta = parts[name](m)
    setup((0, 0, 1), 6, res, samples)
    frame_camera(meta, res)
    info = dict(meta); info['ortho'] = sc().camera.data.ortho_scale; info['res'] = res
    info['ppm'] = res / info['ortho']
    if meta.get('fig'): info['fig_px'] = proj((meta['fig'][0], meta['fig'][1], 0))
    info['name'] = name
    R = sc().camera.matrix_world.to_3x3(); info['R'] = [list(R.col[0]), list(R.col[1]), list(R.col[2])]
    if '--blend' in argv:
        import os; os.makedirs(out, exist_ok=True); bpy.ops.wm.save_as_mainfile(filepath=out + f'/{name}.blend', compress=True); print('SAVED'); sys.exit(0)
    render_all(out, info)
    print('DONE', name, info['ortho'])

if __name__ == '__main__':
    run(sys.argv, PARTS)
