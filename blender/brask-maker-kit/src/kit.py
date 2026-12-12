"""Brask maker kit runner (fixed camera, tiles by origin pixel).
blender -b -P kit.py -- <names|all|list> <outdir> [res] [samples] [--paint] [--quick]
names: module (all its views) or module__VIEW, comma separated. Output: <outdir>/<module>__<view>/ (passes, info.json,
<module>__<view>_painted.png). python: /home/user/bv/bin/python kit.py ..."""
import sys, os, math, json
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path: sys.path.insert(0, HERE)
import bpy, bmesh
from mathutils import Vector, Matrix
from klib import sc, setup, proj, render_all, reset, MATS, hx, link, box, M
import parts7 as P
import parts8 as P8

TARGET = (0, 0, 1.15); ORTHO = 4.0; ASPECT = (1000, 1280)

def bake(turn, cutz=None, cutmat=None, above=None, abovemat=None):
    """Turn every visible mesh/curve about z by `turn` deg, apply modifiers, optionally cut away everything above cutz
    (capped with the cut-face material). Originals are deleted; new world-space meshes replace them."""
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    R = Matrix.Rotation(math.radians(turn), 4, 'Z')
    olds = [o for o in sc().objects if o.type in ('MESH', 'CURVE', 'FONT')]
    news = []
    for o in olds:
        if o.hide_render or o.name == 'GROUND': continue
        eo = o.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(eo, preserve_all_data_layers=True, depsgraph=dg)
        if not me.polygons: continue
        me.transform(R @ o.matrix_world)
        if above is not None:
            bm = bmesh.new(); bm.from_mesh(me)
            zmax = max(v.co.z for v in bm.verts); zmin = min(v.co.z for v in bm.verts)
            if zmax <= above + 1e-4: bm.free(); continue
            if zmin < above:
                geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
                r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, above), plane_no=(0, 0, 1), clear_inner=True)
                ce = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
                if ce:
                    fr = bmesh.ops.holes_fill(bm, edges=ce, sides=0)
                    if abovemat is not None:
                        if abovemat.name not in [mm.name for mm in me.materials if mm]: me.materials.append(abovemat)
                        mi = [mm.name if mm else '' for mm in me.materials].index(abovemat.name)
                        for f in fr['faces']: f.material_index = mi; f.smooth = False
            bm.to_mesh(me); bm.free()
            if not me.polygons: continue
        if cutz is not None:
            bm = bmesh.new(); bm.from_mesh(me)
            zmax = max(v.co.z for v in bm.verts); zmin = min(v.co.z for v in bm.verts)
            if zmin >= cutz - 1e-4: bm.free(); continue
            if zmax > cutz:
                geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
                r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, cutz), plane_no=(0, 0, 1), clear_outer=True)
                ce = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
                if ce:
                    fr = bmesh.ops.holes_fill(bm, edges=ce, sides=0)
                    if cutmat is not None:
                        if cutmat.name not in [mm.name for mm in me.materials if mm]: me.materials.append(cutmat)
                        mi = [mm.name if mm else '' for mm in me.materials].index(cutmat.name)
                        for f in fr['faces']: f.material_index = mi; f.smooth = False
            bm.to_mesh(me); bm.free()
            if not me.polygons: continue
        no = bpy.data.objects.new(o.name + '_b', me); link(no); news.append(no)
    for o in olds: bpy.data.objects.remove(o, do_unlink=True)
    return news

def lights():
    for o in list(sc().objects):
        if o.type == 'LIGHT': bpy.data.objects.remove(o, do_unlink=True)
    # cabin key: a soft 'ceiling' sun from the camera side, both far walls lit (right wall a touch brighter)
    sun = bpy.data.lights.new('key', 'SUN'); sun.angle = math.radians(25); sun.energy = 2.6; sun.color = hx('#fff1dc')[:3]
    so = bpy.data.objects.new('key', sun); link(so)
    so.rotation_euler = Vector((.42, -.62, .66)).normalized().to_track_quat('Z', 'Y').to_euler()
    # warm overhead lamp above the room side, cool bounce from below-front
    lp = bpy.data.lights.new('lamp', 'AREA'); lp.energy = 90; lp.size = 1.4; lp.color = hx('#ffc98a')[:3]
    lo = bpy.data.objects.new('lamp', lp); lo.location = (.6, -1.2, 2.9); link(lo)
    lo.rotation_euler = (Vector((0, -.2, 1.0)) - lo.location).to_track_quat('-Z', 'Y').to_euler()
    fl = bpy.data.lights.new('fill', 'AREA'); fl.energy = 40; fl.size = 3; fl.color = hx('#b9c8de')[:3]
    fo = bpy.data.objects.new('fill', fl); fo.location = (3, -3, .8); link(fo)
    fo.rotation_euler = (Vector((0, 0, 1.0)) - fo.location).to_track_quat('-Z', 'Y').to_euler()
    sc().world.node_tree.nodes['Background'].inputs[1].default_value = .45

def catcher_quads(turn, quads):
    """Rebuild GROUND as the given quads (floor: x0,x1,y0,y1 at z 0; wall: x0,x1,z0,z1 at y 0), turned with the module."""
    g = bpy.data.objects['GROUND']; me = g.data
    bm = bmesh.new()
    for q in quads:
        k, a0, a1, b0, b1 = q
        if k == 'floor': vs = [(a0, b0, 0), (a1, b0, 0), (a1, b1, 0), (a0, b1, 0)]
        else: vs = [(a0, .004, b0), (a1, .004, b0), (a1, .004, b1), (a0, .004, b1)]
        bm.faces.new([bm.verts.new(v) for v in vs])
    bm.to_mesh(me); bm.free()
    g.matrix_world = Matrix.Rotation(math.radians(turn), 4, 'Z') @ Matrix.Translation((0, 0, -.001))
    if not quads: g.is_shadow_catcher = False; g.hide_render = True

def autoframe(ppm, margin=.06):
    """Tight frame at a FIXED pixels-per-metre: every sprite keeps the same scale as kit 1."""
    bpy.context.view_layer.update()
    s = sc(); cam = s.camera; R = cam.matrix_world.to_3x3(); rt, up, bk = R.col[0], R.col[1], R.col[2]
    us, vs = [], []
    for o in s.objects:
        if o.type != 'MESH' or (o.hide_render and o.name != 'GROUND'): continue
        if o.name == 'GROUND' and not o.is_shadow_catcher: continue
        for v in o.data.vertices:
            p = o.matrix_world @ v.co; us.append(p.dot(rt)); vs.append(p.dot(up))
    u0, u1, v0, v1 = min(us) - margin, max(us) + margin, min(vs) - margin, max(vs) + margin
    rx, ry = int(math.ceil((u1 - u0) * ppm)), int(math.ceil((v1 - v0) * ppm))
    cam.data.sensor_fit = 'VERTICAL'; cam.data.ortho_scale = ry / ppm
    uc, vc = (u0 + u1) / 2, (v0 + v1) / 2
    cam.location = rt * uc + up * vc + bk * 60
    s.render.resolution_x, s.render.resolution_y = rx, ry
    bpy.context.view_layer.update()

def shadow_strip(turn, fam, view):
    """Shrink the shadow catcher to the floor strip on the room side of this module (none for floors / backs)."""
    g = bpy.data.objects['GROUND']
    if fam == 'G' or view.startswith('N'):
        g.is_shadow_catcher = False; g.hide_render = True; return
    me = g.data
    if fam == 'C': x0, x1, y0, y1 = 0, .9, -.9, 0
    else: x0, x1, y0, y1 = -.75, .75, -.8, 0
    bm = bmesh.new(); bm.from_mesh(me)
    for v in bm.verts:
        v.co.x = x0 if v.co.x < 0 else x1; v.co.y = y0 if v.co.y < 0 else y1
    bm.to_mesh(me); bm.free()
    g.matrix_world = Matrix.Rotation(math.radians(turn), 4, 'Z') @ Matrix.Translation((0, 0, -.005))

def run1(module, view, out, res, samples, flags):
    reset(); MATS.clear(); m = P.mats()
    meta = P.MODULES[module](m) or {}
    turn, cutq = P.VIEWS[view]
    if cutq == 'up': bake(turn, None, None, above=.003)
    elif view.startswith('TOP') and meta.get('up'): bake(turn, .0005, m['cutface'], above=-.3, abovemat=M('wellvoid', '#0b0c0e', .95, 0, 0))
    else: bake(turn, P.CUTZ if cutq else None, m['cutface'])
    setup(TARGET, ORTHO, res, samples)
    s = sc(); s.render.resolution_x = int(ASPECT[0] * res / ASPECT[1]); s.render.resolution_y = res
    s.camera.data.ortho_scale = ORTHO; s.camera.data.sensor_fit = 'VERTICAL'
    lights()
    if 'catch' in meta: catcher_quads(turn, meta['catch'] if not view.startswith('N') else [])
    else: shadow_strip(turn, module[0], view)
    if meta.get('auto'): autoframe(res / ORTHO)
    bpy.context.view_layer.update()
    name = module + '__' + view
    info = dict(meta); info.update(name=name, module=module, view=view, turn=turn, cut=(P.CUTZ if cutq is True else None),
                                   ortho=s.camera.data.ortho_scale, res=s.render.resolution_y, w=s.render.resolution_x, h=s.render.resolution_y,
                                   ppm=s.render.resolution_y / s.camera.data.ortho_scale, paint_res=res)
    info.pop('catch', None)
    info['origin_px'] = proj((0, 0, 0))
    R = s.camera.matrix_world.to_3x3(); info['R'] = [list(R.col[0]), list(R.col[1]), list(R.col[2])]
    d = os.path.join(out, name); os.makedirs(d, exist_ok=True)
    if '--quick' in flags:
        s.render.filepath = d + '/quick.png'; bpy.ops.render.render(write_still=True)
        json.dump(info, open(d + '/info.json', 'w')); print('QUICK', name); return
    render_all(d, info)
    print('DONE', name)
    if '--paint' in flags:
        try:
            for pl in (os.path.join(HERE, '..', 'brask-kit', 'pylib'),):
                if os.path.isdir(pl) and pl not in sys.path: sys.path.insert(0, pl)
            import paint; paint.paint(d); print('PAINTED', name)
        except Exception as e:
            import traceback; traceback.print_exc(); print('PAINTFAIL', name, e)

def expand(arg):
    out = []
    names = list(P.MODULES) if arg == 'all' else arg.split(',')
    for n in names:
        if '__' in n: out.append(tuple(n.split('__')))
        else:
            vs, _ = P.views_for(n); out += [(n, v) for v in vs]
    return out

def manifest(path):
    """kit.json: snap data for the generator (no render needed)."""
    mods = {}
    for n in P.MODULES:
        vs, al = P.views_for(n)
        fam = {'H': 'hull', 'F': 'flat', 'O': 'opening', 'C': 'corner', 'G': 'floor', 'B': 'builtin', 'M': 'machine', 'D': 'deck'}[n[0]]
        e = dict(id=n, family=fam, frames=1, size=[1.5, 1.5 if fam == 'floor' else (P.SKIN + .03 if fam == 'hull' else P.FT), 2.4],
                 views=vs, alias=al)
        if fam in ('hull', 'flat', 'opening'):
            e['sockets'] = dict(left=[-.75, 0, 0], right=[.75, 0, 0]); e['rib'] = 'left'
        if fam == 'floor': e['cell'] = [-.75, -.75, .75, .75]
        if fam == 'corner': e['sockets'] = dict(right_wall=[0, 0, 0], left_wall=[0, 0, 0])
        if fam == 'builtin':
            e['frames'] = 2 if n.startswith('B_bunk') else 1; e['mount'] = 'far wall overlay on a plain module'
        if fam in ('machine', 'deck'):
            e['cells'] = {'M_powerplant': [2, 2], 'D_liftdeck': [2, 2], 'D_stairs': [2, 1]}.get(n, [1, 1])
            e['origin'] = 'footprint centre'
        if n in ('D_ladder', 'D_stairs', 'D_rail', 'D_liftdeck') or fam in ('machine', 'builtin'): e['layer'] = 'items'
        k = n.split('_')
        if 'svc' in k: e['sys'] = k[-1]; e['insert'] = 'service'
        mods[n] = e
    j = dict(maker='Brask Heavy Works', grid=dict(frame=1.5, deck=3.0, clear=2.4, cut=P.CUTZ),
             camera=dict(el=35, az=-45, ortho=ORTHO, target=TARGET, aspect=ASPECT),
             views=dict(FR='far-right wall, room face toward camera, runs along +x', FL='far-left wall, runs along -y (module +x -> world +y)',
                        FRc='FR cut at knee height', FLc='FL cut', NRc='near wall seen from behind (room face away), cut', NLc='near-left, cut',
                        TOP='floor cell'),
             turns={k: v[0] for k, v in P.VIEWS.items()}, modules=mods)
    json.dump(j, open(path, 'w'), indent=1)

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--'):] if '--' in sys.argv else sys.argv
    if argv[1] == 'list':
        print(' '.join(f'{a}__{b}' for a, b in expand('all'))); print(len(expand('all'))); sys.exit(0)
    if argv[1] == 'manifest': manifest(argv[2]); sys.exit(0)
    out = argv[2]; pos = [a for a in argv[3:] if not a.startswith('--')]
    res = int(pos[0]) if pos else 1280; samples = int(pos[1]) if len(pos) > 1 else 32
    for mod, v in expand(argv[1]):
        try: run1(mod, v, out, res, samples, argv)
        except Exception as e:
            import traceback; traceback.print_exc(); print('FAIL', mod, v, e)
