"""Brask room composer: builds a whole room in 3D from the maker kit (kits 1-3) + the props library, in SHIP coordinates
(deck floor = z 0), renders it with the one fixed camera at a fixed scale, and renders every door leaf as overlay frames
(the rest of the room held out), so a page or the game can open and close each door.

python compose.py -- <room,room|all|list> <outdir> [ppm] [samples] [--quick] [--paint] [--nodoors]
Rooms are in rooms.py. Output: <outdir>/<room>/ (base passes + <room>_painted.png + info.json) and
<outdir>/<room>/doors/<door>_<k>/ (crop passes + painted, info with the crop offset)."""
import sys, os, math, json, random, shutil, subprocess, time
HERE = os.path.dirname(os.path.abspath(__file__))
for p in (HERE, os.path.join(HERE, '..', 'props-kit'), '/home/user/kit'):
    if os.path.isdir(p) and p not in sys.path: sys.path.insert(0, p)
import bpy, bmesh
import klib
# HEADING 0 (Grigor 2026-12-14): nose up-right, stern + ramp toward the camera. Camera from aft-port (AZ -135):
# near walls P (port) + A (aft) are knee-cut, far walls S (starboard) + F (forward) stand full.
HDG0 = True
if HDG0: klib.AZ = -135.0
NEAR = 'PA' if HDG0 else 'PF'
FAR = 'SF' if HDG0 else 'SA'
from mathutils import Vector, Matrix
from klib import sc, setup, proj, render_all, reset, MATS, hx, link, box, M
import parts7 as P
import parts8 as P8
import parts9 as K3
import parts as Pa, parts2 as P2, parts3 as P3, parts4 as P4, parts5 as P5, parts6 as P6

# ---- props parts: furniture only (their sample walls / bays / deck slabs are switched off)
def _nb(m, W=1.5, deck=1.3, mid_rib=False): return W
def _nl(m, x0, x1, H=2.5, y=0., t=.1, holes=(), frames=True): return x1 - x0
def _nd(m, *a, **k): return None
def _nw(m, W=1.4, H=2.3, y=.2): return None
for mod in (P3, P4, P5, P6):
    for k, f in (('hull_bay', _nb), ('lined_wall', _nl), ('deck', _nd)):
        if hasattr(mod, k): setattr(mod, k, f)
P2.wall = _nw
PROPS = {}
for d in (Pa.PARTS, P2.PARTS2, P3.PARTS3, P4.PARTS4, P5.PARTS5, P6.PARTS6): PROPS.update(d)
# wall face of each props part in its own frame (room at -y)
WALL2 = {'messtable', 'galley', 'fusewall', 'toolwall', 'medbed', 'medlocker', 'helmethook', 'walllamp', 'beacon'}
BAY = {'b_galley', 'b_messtable', 'b_workbench', 'b_toolwall', 'b_medlocker', 'b_walllamp', 'porthole', 'vent', 'piperun',
       'datanode', 'emlocker', 'emlocker_open', 'suppress', 'firstaid', 'rescuesuit', 'scrubber', 'batteries', 'matbins',
       'capbed', 'capdesk', 'safe', 'head', 'sink', 'bench', 'screenwall', 'weaponrack', 'chargebench', 'scanstation',
       'dronerack', 'suitlocker', 'gearrack', 'cargonet'} | {'panel_' + s for s in ('power', 'coolant', 'fuel', 'hydraulics', 'air', 'data', 'water')}
def wall_face(name):
    if name in P.MODULES: return 0.
    if name in BAY: return .32
    if name in WALL2: return .17
    return None

CUTZ = P.CUTZ
TOPZ = None
TS = (0., .25, .5, .75, 1.)          # round A-C frame set (old dirs <id>_<k>, reused where unchanged)
CEILZ = 2.42

def objs_new(before): return [o for o in bpy.data.objects if o.name not in before]

def place(fn, m, T, tag, extra=None):
    before = set(bpy.data.objects.keys())
    r = fn(m) if extra is None else fn(m, *extra)
    new = objs_new(before)
    for o in new:
        if o.parent is None: o.matrix_basis = T @ o.matrix_basis   # no depsgraph update per piece (big scenes)
        o['tag'] = tag
    return new, r

def TT(x, y, rot, sx=1., z=0., sz=1.):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rot), 4, 'Z') @ Matrix.Diagonal((sx, 1, sz, 1))

ROT = dict(S=0, A=90, P=180, F=-90)
def side_pos(R, side, along, inset=0.):
    """World point on a room side at `along` (x for S/P, y for A/F), `inset` metres into the room."""
    if side == 'S': return along, R['y1'] - inset
    if side == 'P': return along, R['y0'] + inset
    if side == 'A': return R['x0'] + inset, along
    return R['x1'] - inset, along

def side_span(R, side):
    return (R['x0'], R['x1']) if side in 'SP' else (R['y0'], R['y1'])

# ------------------------------------------------------------ wall runs
def fill(a, b, slots):
    gap = b - a
    if gap <= .05: return
    n = max(1, int(round(gap / 1.5)))
    for i in range(n): slots.append((a + (i + .5) * gap / n, gap / (1.5 * n), None))

def plan_run(a0, a1, fixed):
    """fixed: list of (centre, width, tag). Returns [(centre, scale, tag or None)] covering a0..a1 (fixed keep scale 1)."""
    adj = []
    for c, w, tg in sorted(fixed, key=lambda f: f[0]):
        c = min(max(c, a0 + w / 2), a1 - w / 2)
        if adj and c - w / 2 < adj[-1][0] + adj[-1][1] / 2: c = adj[-1][0] + adj[-1][1] / 2 + w / 2
        # don't leave slivers: snap to the wall end or the previous fixed piece
        prev = adj[-1][0] + adj[-1][1] / 2 if adj else a0
        if 0 < (c - w / 2) - prev < .4: c = prev + w / 2
        adj.append((c, w, tg))
    slots = []; cur = a0
    for i, (c, w, tg) in enumerate(adj):
        nxt = adj[i + 1][0] - adj[i + 1][1] / 2 if i + 1 < len(adj) else a1
        if 0 < nxt - (c + w / 2) < .4: c = nxt - w / 2 if i + 1 < len(adj) else a1 - w / 2
        fill(cur, c - w / 2, slots); slots.append((c, 1., tg)); cur = c + w / 2
    fill(cur, a1, slots)
    return slots

BEACONS = []
def build_room(R, quick=False):
    BEACONS.clear()
    """Returns dict(doors=[...]) after building every object of room R in the scene."""
    mk = P.mats(); mp = mk
    rng = random.Random(R['id'])
    doors = []
    near = set(R.get('near', NEAR)); WZ = R.get('wall_sz', 1.)
    global TOPZ; TOPZ = 2.4 * WZ + .05 if WZ < 1 else None
    for side in 'SAPF':
        kind = R['sides'].get(side)
        if not kind: continue
        a0, a1 = side_span(R, side)
        a0 += R.get('trim', {}).get(side, (0, 0))[0]; a1 -= R.get('trim', {}).get(side, (0, 0))[1]
        spans = [(a0, a1)]
        for (gs, ga, gb) in R.get('gaps', []):
            if gs == side: spans = [q for (u, v) in spans for q in ((u, min(v, ga)), (max(u, gb), v)) if q[1] - q[0] > .05]
        slots = []
        for (u, v) in spans:
            fixed = [(dd['pos'], K3.WIDTH[dd['type']], ('door', dd)) for dd in R.get('doors', []) if dd['side'] == side and u <= dd['pos'] <= v]
            ss = plan_run(u, v, fixed)
            for (c, sc_, tg) in ss:
                if tg and K3.SLIDE[tg[1]['type']] and 'dir' not in tg[1]:
                    wd = 1 if (v - c) > (c - u) else -1               # pocket toward the longer wall
                    tg[1]['dir'] = wd * (1 if side in 'SA' else -1)
            slots += ss
        # inserts on plain slots: service panels, then requested inserts, then one worn panel
        ins = {}
        for (sd, pos, mod) in R.get('inserts', []):
            if sd != side: continue
            cands = [i for i, s in enumerate(slots) if s[2] is None and i not in ins]
            if cands:
                i = min(cands, key=lambda i: abs(slots[i][0] - pos)); ins[i] = mod
        tag = 'cut' if side in near else 'far'
        for i, (c, s, tg) in enumerate(slots):
            x, y = side_pos(R, side, c)
            T = TT(x, y, ROT[side], s)
            if tg and tg[0] == 'door':
                dd = tg[1]; dd['c'] = c
                place(lambda m: K3.FRAME[dd['type']](m), mk, T, tag)
                if tag != 'cut' and dd['type'] in K3.LAMP: place(lambda m: K3.build_lamp(m, dd['type']), mk, T, tag)
                doors.append(dict(dd, T=T, cut=(tag == 'cut'), side=side))
            else:
                mod = ins.get(i) or (kind + '_plain')
                place(P.MODULES[mod], mk, TT(x, y, ROT[side], s, 0., WZ), tag)
        if side not in near:
            # close the run at its far end (pilaster / rib on the seam)
            xe, ye = side_pos(R, side, a1)
            place(P.MODULES['H_rib' if kind == 'H' else 'F_post'], mk, TT(xe, ye, ROT[side], 1., 0., WZ), tag)
    for (side, u, v, kind, uz) in R.get('upper', []):
        if side in near: continue
        n = max(1, int(round((v - u) / 1.5))); sc_ = (v - u) / (1.5 * n)
        for i in range(n):
            c = u + (i + .5) * (v - u) / n; x, y = side_pos(R, side, c)
            place(P.MODULES[kind + '_plain'], mk, TT(x, y, ROT[side], sc_, uz), 'far')
        xe, ye = side_pos(R, side, v)
        place(P.MODULES['H_rib' if kind == 'H' else 'F_post'], mk, TT(xe, ye, ROT[side], 1., uz), 'far')
    for (cx, cy, cz) in R.get('upper_corners', []):
        place(P.MODULES['C_corner'], mk, TT(cx, cy, 0, 1., cz), 'far')
    fa = FAR[1]
    if R['sides'].get('S') and R['sides'].get(fa) and 'S' not in near and fa not in near:
        if fa == 'A': place(P.MODULES['C_corner'], mk, TT(R['x0'], R['y1'], 0, 1., 0., WZ), 'far')
        else: place(P.MODULES['C_corner'], mk, TT(R['x1'], R['y1'], -90, 1., 0., WZ), 'far')
    # partitions inside the room (always knee-cut): (x0,y0,x1,y1) segments, doors given separately
    for seg in R.get('parts', []):
        (xa, ya, xb, yb) = seg[:4]; face = seg[4] if len(seg) > 4 else None; pz = seg[5] if len(seg) > 5 else 0.
        L = math.hypot(xb - xa, yb - ya)
        if L < .05: continue
        rot = 0 if abs(yb - ya) < 1e-6 else 90
        if face == '+': rot += 180   # room face toward +y / -x
        n = max(1, int(round(L / 1.5))); s = L / (1.5 * n)
        for i in range(n):
            t = (i + .5) / n
            place(P.MODULES[seg[6] if len(seg) > 6 else 'F_plain'], mk, TT(xa + (xb - xa) * t, ya + (yb - ya) * t, rot, s, pz), 'cut' if pz < .5 else 'far')
    for dd in R.get('pdoors', []):
        rot = dd['rot']
        T = TT(dd['x'], dd['y'], rot); place(lambda m: K3.FRAME[dd['type']](m), mk, T, 'cut')
        doors.append(dict(dd, T=T, cut=True, side='part'))
    # floor tiles
    fl = R.get('floor', 'G_plate')
    for fspec in R.get('floors', [(R['x0'], R['y0'], R['x1'], R['y1'])]):
        (fx0, fy0, fx1, fy1) = fspec[:4]; fz = fspec[4] if len(fspec) > 4 else 0.; fm = fspec[5] if len(fspec) > 5 else fl
        nx = max(1, int(round((fx1 - fx0) / 1.5))); ny = max(1, int(round((fy1 - fy0) / 1.5)))
        sx, sy = (fx1 - fx0) / (1.5 * nx), (fy1 - fy0) / (1.5 * ny)
        for i in range(nx):
            for j in range(ny):
                T = Matrix.Translation((fx0 + (i + .5) * 1.5 * sx, fy0 + (j + .5) * 1.5 * sy, fz)) @ Matrix.Diagonal((sx, sy, 1, 1))
                place(P.MODULES[fm], mk, T, 'floor' if fz < .5 else 'item')
    # items
    for it in R.get('items', []):
        name = it['n']; fn = P.MODULES.get(name) or PROPS[name]
        if 'side' in it:
            wf = wall_face(name); wf = 0. if wf is None else wf
            off = it.get('off', 0.)
            x, y = side_pos(R, it['side'], it['at'], off)
            # local origin sits wf behind the face: move it back toward the wall
            rot = ROT[it['side']] + it.get('rot', 0)
            T = TT(x, y, ROT[it['side']]) @ Matrix.Translation((0, -wf if False else 0, 0))
            T = TT(x, y, ROT[it['side']]) @ Matrix.Translation((0, -wf, 0)) @ Matrix.Rotation(math.radians(it.get('rot', 0)), 4, 'Z')
            T = Matrix.Translation((0, 0, it.get('z', 0.))) @ T
        else:
            T = TT(it['x'], it['y'], it.get('rot', 0), 1., it.get('z', 0.))
        if it.get('sx'): T = T @ Matrix.Diagonal((it['sx'], 1, 1, 1))     # stretch/shrink along the wall to fit
        if it.get('mirror'): T = T @ Matrix.Diagonal((-1, 1, 1, 1))
        dtag = 'cut' if it.get('side') in near else 'item'          # items on a near wall are knee-cut with it
        place(fn, mk if name in P.MODULES else mp, T, it.get('tag', dtag))
        if name == 'K_beacon': BEACONS.append(T @ Vector((0, -.14, K3.BEACON_Z)))   # lens centre, lit by the page / game
    # dark space beyond far-wall doorways (the next room in shadow)
    for dd in doors:
        if dd['cut']: continue
        bm = M('beyond', '#23252a', .9, 0, 0)
        bw = K3.WIDTH[dd['type']] - .2
        o = box(bw, .02, 2.1, (0, .2, 1.05), bm, bevel=0); o['tag'] = 'far'
        o.matrix_basis = dd['T'] @ o.matrix_basis
        o2 = box(bw, .3, .02, (0, .1, -.01), bm, bevel=0); o2['tag'] = 'far'
        o2.matrix_basis = dd['T'] @ o2.matrix_basis
    return dict(doors=doors, mk=mk)

# ------------------------------------------------------------ bake: evaluated meshes in world space, cut tagged objects
def bake_objs(objs, cutmat):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    news = []
    for o in objs:
        if o.type not in ('MESH', 'CURVE', 'FONT'): continue
        if o.hide_render or o.name == 'GROUND': continue
        tag = o.get('tag', 'item')
        eo = o.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(eo, preserve_all_data_layers=True, depsgraph=dg)
        if not me.polygons: continue
        me.transform(o.matrix_world)
        if tag == 'cut' or tag.startswith('leafcut'):
            bm = bmesh.new(); bm.from_mesh(me)
            zmin = min(v.co.z for v in bm.verts); zmax = max(v.co.z for v in bm.verts)
            if zmin >= CUTZ - 1e-4: bm.free(); continue
            if zmax > CUTZ:
                geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
                r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, CUTZ), plane_no=(0, 0, 1), clear_outer=True)
                ce = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
                if ce:
                    fr = bmesh.ops.holes_fill(bm, edges=ce, sides=0)
                    if cutmat.name not in [mm.name for mm in me.materials if mm]: me.materials.append(cutmat)
                    mi = [mm.name if mm else '' for mm in me.materials].index(cutmat.name)
                    for f in fr['faces']: f.material_index = mi; f.smooth = False
            bm.to_mesh(me); bm.free()
            if not me.polygons: continue
        if tag == 'itemc':                       # tall items (lift rails, ducts) end in the ceiling: clip with a dark cap
            bm = bmesh.new(); bm.from_mesh(me)
            if max(v.co.z for v in bm.verts) > CEILZ:
                geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
                r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, CEILZ), plane_no=(0, 0, 1), clear_outer=True)
                ce = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
                if ce:
                    fr = bmesh.ops.holes_fill(bm, edges=ce, sides=0)
                    if cutmat.name not in [mm.name for mm in me.materials if mm]: me.materials.append(cutmat)
                    mi = [mm.name if mm else '' for mm in me.materials].index(cutmat.name)
                    for f in fr['faces']: f.material_index = mi; f.smooth = False
            bm.to_mesh(me); bm.free()
            if not me.polygons: continue
        if TOPZ and tag == 'far' and o.name.find('xx')<0:   # crawl-height rooms: nothing on the far walls rises above the scaled wall top
            bm = bmesh.new(); bm.from_mesh(me)
            zmax = max(v.co.z for v in bm.verts)
            if os.environ.get('DBGTOP'): print('TOP', o.name, round(zmax, 2), TOPZ)
            if zmax > TOPZ:
                geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
                r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, TOPZ), plane_no=(0, 0, 1), clear_outer=True)
                ce = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
                if ce:
                    fr = bmesh.ops.holes_fill(bm, edges=ce, sides=0)
                    if cutmat.name not in [mm.name for mm in me.materials if mm]: me.materials.append(cutmat)
                    mi = [mm.name if mm else '' for mm in me.materials].index(cutmat.name)
                    for f in fr['faces']: f.material_index = mi; f.smooth = False
            bm.to_mesh(me); bm.free()
            if not me.polygons: continue
        if tag == 'well':
            bm = bmesh.new(); bm.from_mesh(me)
            zmax = max(v.co.z for v in bm.verts); zmin = min(v.co.z for v in bm.verts)
            if zmax <= -.3: bm.free(); continue
            if zmin < -.3:
                geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
                r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, -.3), plane_no=(0, 0, 1), clear_inner=True)
                ce = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
                if ce:
                    fr = bmesh.ops.holes_fill(bm, edges=ce, sides=0); wv = M('wellvoid', '#0b0c0e', .95, 0, 0)
                    if wv.name not in [mm.name for mm in me.materials if mm]: me.materials.append(wv)
                    mi = [mm.name if mm else '' for mm in me.materials].index(wv.name)
                    for f in fr['faces']: f.material_index = mi
            bm.to_mesh(me); bm.free()
            if not me.polygons: continue
        no = bpy.data.objects.new(o.name + '_b', me); link(no); no['tag'] = tag; news.append(no)
    for o in list(objs):
        try: bpy.data.objects.remove(o, do_unlink=True)
        except ReferenceError: pass
    return news

def room_lights(R):
    for o in list(sc().objects):
        if o.type == 'LIGHT': bpy.data.objects.remove(o, do_unlink=True)
    sun = bpy.data.lights.new('key', 'SUN'); sun.angle = math.radians(25); sun.energy = 2.2; sun.color = hx('#fff1dc')[:3]
    so = bpy.data.objects.new('key', sun); link(so)
    so.rotation_euler = Vector(((-.62, -.42, .66) if HDG0 else (.42, -.62, .66))).normalized().to_track_quat('Z', 'Y').to_euler()
    lamps = R.get('lamps')
    if lamps is None:
        lamps = []
        nx = max(1, int(round((R['x1'] - R['x0']) / 3.2))); ny = max(1, int(round((R['y1'] - R['y0']) / 3.2)))
        for i in range(nx):
            for j in range(ny):
                lamps.append((R['x0'] + (i + .5) * (R['x1'] - R['x0']) / nx, R['y0'] + (j + .5) * (R['y1'] - R['y0']) / ny))
    for k, lpos in enumerate(lamps):
        x, y = lpos[:2]; lz = lpos[2] if len(lpos) > 2 else 2.75
        lp = bpy.data.lights.new('lamp%d' % k, 'AREA'); lp.energy = R.get('lampW', 75) * (1.6 if lz > 3.5 else 1.); lp.size = 1.2; lp.color = hx('#ffc98a')[:3]
        lo = bpy.data.objects.new('lamp%d' % k, lp); lo.location = (x, y, lz); link(lo)
    fl = bpy.data.lights.new('fill', 'AREA'); fl.energy = 60; fl.size = 6; fl.color = hx('#b9c8de')[:3]
    fo = bpy.data.objects.new('fill', fl); link(fo)
    cx, cy = (R['x0'] + R['x1']) / 2, (R['y0'] + R['y1']) / 2
    fo.location = ((cx - 5, cy - 5, 1.5) if HDG0 else (cx + 5, cy - 5, 1.5))
    fo.rotation_euler = (Vector((cx, cy, 1.0)) - fo.location).to_track_quat('-Z', 'Y').to_euler()
    sc().world.node_tree.nodes['Background'].inputs[1].default_value = .4

def autoframe(ppm, objs, margin=.12):
    bpy.context.view_layer.update()
    s = sc(); cam = s.camera; Rm = cam.matrix_world.to_3x3(); rt, up, bk = Rm.col[0], Rm.col[1], Rm.col[2]
    us, vs = [], []
    for o in objs:
        if o.type != 'MESH': continue
        for v in o.data.vertices:
            p = o.matrix_world @ v.co; us.append(p.dot(rt)); vs.append(p.dot(up))
    u0, u1, v0, v1 = min(us) - margin, max(us) + margin, min(vs) - margin, max(vs) + margin
    rx, ry = int(math.ceil((u1 - u0) * ppm)), int(math.ceil((v1 - v0) * ppm))
    cam.data.sensor_fit = 'VERTICAL'; cam.data.ortho_scale = ry / ppm
    uc, vc = (u0 + u1) / 2, (v0 + v1) / 2
    cam.location = rt * uc + up * vc + bk * 60
    s.render.resolution_x, s.render.resolution_y = rx, ry
    bpy.context.view_layer.update()

def do_paint(d):
    pl = os.path.join(HERE, '..', 'brask-kit', 'pylib')
    if os.path.isdir(pl) and pl not in sys.path: sys.path.insert(0, pl)
    try:
        import paint; paint.paint(d); return True
    except Exception as e:
        import traceback; traceback.print_exc(); print('PAINTFAIL', d, e); return False

def run_room(R, out, ppm, samples, flags):
    reset(); MATS.clear()
    setup((0, 0, 1.15), 4.0, 1000, samples)
    g = bpy.data.objects['GROUND']; g.hide_render = True; g.is_shadow_catcher = False
    B = build_room(R)
    mk = B['mk']
    base = bake_objs([o for o in sc().objects if o.type in ('MESH', 'CURVE', 'FONT') and o.name != 'GROUND'], mk['cutface'])
    # cutters left hidden: drop
    for o in list(sc().objects):
        if o.type == 'MESH' and o.hide_render and o.name != 'GROUND': bpy.data.objects.remove(o, do_unlink=True)
    room_lights(R)
    s = sc(); s.cycles.samples = samples
    autoframe(ppm, base)
    d = os.path.join(out, R['id']); os.makedirs(d, exist_ok=True)
    R3 = s.camera.matrix_world.to_3x3()
    info = dict(name=R['id'], room=R['id'], title=R.get('title', R['id']), ppm=ppm, paint_res=int(ppm * 4), w=s.render.resolution_x,
                h=s.render.resolution_y, origin_px=proj((0, 0, 0)), deck=R.get('deck', 'up'), R=[list(R3.col[0]), list(R3.col[1]), list(R3.col[2])],
                box=[R['x0'], R['x1'], R['y0'], R['y1']], doors=[], beacons=[proj(tuple(p)) for p in BEACONS])
    # door frame crops (same camera)
    for dd in B['doors']:
        hw = K3.WIDTH[dd['type']] / 2 + .25; bo = dict(b=2.5, r=2.9).get(dd['type'], .45); zl = -.9 if dd['type'] == 'r' else -.05
        corners = [dd['T'] @ Vector((a, b, c)) for a in (-hw, hw) for b in (-1.25, bo) for c in (zl, 3.0)]
        ps = [proj(c) for c in corners]
        x0 = max(0, int(min(p[0] for p in ps)) - 6); x1 = min(s.render.resolution_x, int(max(p[0] for p in ps)) + 6)
        y0 = max(0, int(min(p[1] for p in ps)) - 6); y1 = min(s.render.resolution_y, int(max(p[1] for p in ps)) + 6)
        fr, sop, scl = K3.door_seqs(dd['cut'])
        lamp = proj(dd['T'] @ Vector(K3.LAMP[dd['type']])) if (not dd['cut'] and dd['type'] in K3.LAMP) else None
        cz = dict(c=.9, r=1.3).get(dd['type'], 1.1)
        info['doors'].append(dict(id=dd['id'], type=dd['type'], side=dd['side'], cut=dd['cut'], crop=[x0, y0, x1, y1],
                                  frames=['%s_f%02d' % (dd['id'], k) for k in range(len(fr))], fr=[list(q) for q in fr],
                                  seq_open=sop, seq_close=scl, lamp=lamp, c=proj(dd['T'] @ Vector((0, -.15, cz))), to=dd.get('to', '')))
    json.dump(info, open(d + '/info.json', 'w'), indent=1)
    if '--quick' in flags:
        s.cycles.samples = min(samples, 16)
        s.render.filepath = d + '/quick.png'; bpy.ops.render.render(write_still=True)
        print('QUICK', R['id'], s.render.resolution_x, s.render.resolution_y)
    elif '--doorsonly' in flags:
        print('DOORSONLY', R['id'])                       # base render kept from the last run
    else:
        render_all(d, info)
        if '--paint' in flags: do_paint(d)
        print('DONE', R['id'])
    if '--nodoors' in flags: return
    # ---- door frames: the room is held out, only the leaf renders. Frame set + timing from parts9 (night.py steps).
    restore(s, R)
    for o in base: o.is_holdout = True
    W_, H_ = s.render.resolution_x, s.render.resolution_y
    only = [a.split('=')[1] for a in flags if a.startswith('--door=')]
    fresh = '--fresh' in flags
    for dd, di in zip(B['doors'], info['doors']):
        if only and dd['id'] not in only[0].split(','): continue
        types = [a.split('=')[1] for a in flags if a.startswith('--types=')]
        if types and dd['type'] not in types[0]: continue
        x0, y0, x1, y1 = di['crop']
        todo = []
        for k, (sv, t) in enumerate(di['fr']):
            fd = os.path.join(d, 'doors', di['frames'][k]); os.makedirs(fd, exist_ok=True)
            fi = dict(info); fi.pop('doors'); fi.update(name='%s_%s' % (R['id'], di['frames'][k]), crop=[x0, y0, x1, y1], s=sv, t=t)
            # reuse a round A-C frame when the leaf state is the same (s 0 at an old t) and the room did not change
            if not fresh and sv == 0 and t in TS and dd['type'] not in 'hc':     # hatches swing the other way now
                od = os.path.join(d, 'doors', '%s_%d' % (dd['id'], TS.index(t)))
                op = os.path.join(od, '%s_%s_%d_painted.png' % (R['id'], dd['id'], TS.index(t)))
                if os.path.exists(op):
                    shutil.copy(op, os.path.join(fd, fi['name'] + '_painted.png'))
                    json.dump(dict(fi, reused=True), open(fd + '/info.json', 'w')); continue
                if os.path.exists(os.path.join(od, 'info.json')) and json.load(open(os.path.join(od, 'info.json'))).get('empty'):
                    json.dump(dict(fi, empty=True), open(fd + '/info.json', 'w')); continue
            before = set(bpy.data.objects.keys())
            leaf = K3.leaf_state(dd['type'], mk, sv, t, dd.get('dir', -1))
            bpy.context.view_layer.update()
            for o in leaf:
                if o.parent is None: o.matrix_world = dd['T'] @ o.matrix_world
                o['tag'] = 'leafcut' if dd['cut'] else 'leaf'
            lb = bake_objs(leaf, mk['cutface'])
            for o in objs_new(before):
                if o.type == 'MESH' and o.hide_render: bpy.data.objects.remove(o, do_unlink=True)
            s.render.use_border = True; s.render.use_crop_to_border = True
            s.render.border_min_x = x0 / W_; s.render.border_max_x = x1 / W_
            s.render.border_min_y = 1 - y1 / H_; s.render.border_max_y = 1 - y0 / H_
            s.cycles.samples = samples
            if lb:
                if '--quick' in flags:
                    s.cycles.samples = min(samples, 16); s.render.filepath = fd + '/quick.png'; bpy.ops.render.render(write_still=True)
                    json.dump(fi, open(fd + '/info.json', 'w'))
                else:
                    render_all(fd, fi); todo.append(fd)
            else:
                json.dump(dict(fi, empty=True), open(fd + '/info.json', 'w'))
            for o in lb: bpy.data.objects.remove(o, do_unlink=True)
            s.render.use_border = False
            restore(s, R)
        if todo and '--paint' in flags: paint_async(todo)
        print('DOOR', R['id'], dd['id'], len(todo), flush=True)

# ---- painting door frames in a side process while the GPU renders the next door
PAINTQ = []
def paint_async(dirs):
    exe = sys.executable or ''
    script = os.path.join(HERE, 'paint_dirs.py')
    if 'python' not in os.path.basename(exe).lower() or not os.path.exists(script):
        for fd in dirs: do_paint(fd)
        return
    while len([q for q in PAINTQ if q.poll() is None]) >= 3: time.sleep(.3)
    try:
        log = open(os.path.join(dirs[0], '..', 'paint_%d.log' % len(PAINTQ)), 'w')
        PAINTQ.append(subprocess.Popen([exe, script] + dirs, stdout=log, stderr=subprocess.STDOUT))
    except Exception as e:
        print('ASYNC PAINT FAIL', e)
        for fd in dirs: do_paint(fd)

def paint_wait(root, names):
    for q in PAINTQ: q.wait()
    n = 0
    for rid in names:                           # anything the side process missed is painted here
        dd = os.path.join(root, rid, 'doors')
        if not os.path.isdir(dd): continue
        for f in os.listdir(dd):
            fd = os.path.join(dd, f)
            if not os.path.isfile(fd + '/info.json') or not os.path.isfile(fd + '/alb.png'): continue
            nm = json.load(open(fd + '/info.json'))['name']
            if not os.path.exists(os.path.join(fd, nm + '_painted.png')): do_paint(fd); n += 1
    print('PAINT WAIT DONE, inline repaint', n, flush=True)

def restore(s, R):
    s.view_settings.view_transform = 'Standard'; s.render.image_settings.color_depth = '8'
    s.cycles.use_denoising = True; s.cycles.max_bounces = 4; s.cycles.filter_width = 1.5
    for o in s.objects:
        if o.type == 'LIGHT': o.hide_render = False
    s.world.node_tree.nodes['Background'].inputs[1].default_value = .4
    from klib import matmode
    matmode('beauty')

if __name__ == '__main__':
    import rooms
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    pos = [a for a in argv if not a.startswith('--')]
    names = list(rooms.ROOMS) if pos[0] == 'all' else pos[0].split(',')
    out = pos[1]; ppm = float(pos[2]) if len(pos) > 2 else 160; samples = int(pos[3]) if len(pos) > 3 else 48
    for n in names:
        try: run_room(rooms.ROOMS[n], out, ppm, samples, argv)
        except Exception as e:
            import traceback; traceback.print_exc(); print('FAIL', n, e)
    if '--paint' in argv: paint_wait(out, names)
