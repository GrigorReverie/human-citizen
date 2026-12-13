"""Clip check: build rooms, report overlapping groups (item vs item, item vs wall). python clipcheck.py -- room,room"""
import sys, os
sys.argv = [sys.argv[0]] + (sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy, bmesh
from mathutils.bvhtree import BVHTree
import compose as C, rooms
grp = [0]; GI = {}
_orig = C.place
def place(fn, m, T, tag, extra=None):
    grp[0] += 1
    new, r = _orig(fn, m, T, tag, extra)
    for o in new: o['grp'] = grp[0]
    GI[grp[0]] = (tag, getattr(fn, '__name__', '?'), tuple(round(v, 2) for v in T.translation))
    return new, r
C.place = place
for rid in sys.argv[1].split(','):
    C.reset() if hasattr(C, 'reset') else None
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    grp[0] = 0; GI.clear()
    R = rooms.ROOMS[rid]
    info = C.build_room(R)
    names = {}
    for it in R.get('items', []): pass
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    trees = {}
    for o in bpy.data.objects:
        if o.type != 'MESH' or 'grp' not in o: continue
        g = o['grp']
        if GI[g][0] == 'floor': continue
        bm = bmesh.new(); bm.from_object(o.evaluated_get(dg), dg); bm.transform(o.matrix_world)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        if not bm.faces: continue
        trees.setdefault(g, []).append(BVHTree.FromBMesh(bm, epsilon=-0.005))
    gs = sorted(trees)
    print('ROOM', rid)
    for i, a in enumerate(gs):
        for b in gs[i + 1:]:
            ta, tb = GI[a][0], GI[b][0]
            if ta != 'item' and tb != 'item': continue
            n = sum(len(x.overlap(y)) for x in trees[a] for y in trees[b])
            if n > 3:
                print(f'  {n:5d}  {GI[a]}  x  {GI[b]}')
                if os.environ.get('CCZ'):
                    import mathutils
                    pts=[]
                    for x in trees[a]:
                        for y in trees[b]:
                            for (i,j) in x.overlap(y)[:400]:
                                pass
                    zs=[]
                    for o in bpy.data.objects:
                        if o.get('grp')==a and o.type=='MESH':
                            for c in o.bound_box: zs.append(tuple(round(v,2) for v in (o.matrix_world @ mathutils.Vector(c))))
                    def bb(o):
                        ws=[o.matrix_world @ mathutils.Vector(c) for c in o.bound_box]
                        return [min(w[k] for w in ws) for k in range(3)],[max(w[k] for w in ws) for k in range(3)]
                    B=[bb(o) for o in bpy.data.objects if o.get('grp')==b and o.type=='MESH']
                    blo=[min(q[0][k] for q in B) for k in range(3)]; bhi=[max(q[1][k] for q in B) for k in range(3)]
                    for o in bpy.data.objects:
                        if o.get('grp')==a and o.type=='MESH':
                            lo,hi=bb(o)
                            if all(lo[k]<bhi[k] and hi[k]>blo[k] for k in range(3)): print('      ',o.name,[round(v,2) for v in lo],[round(v,2) for v in hi])
    import mathutils
    for g in gs:
        if GI[g][0] != 'item': continue
        lo = [1e9]*3; hi = [-1e9]*3
        for o in bpy.data.objects:
            if o.get('grp') != g or o.type != 'MESH': continue
            for c in o.bound_box:
                w = o.matrix_world @ mathutils.Vector(c)
                for k in range(3): lo[k] = min(lo[k], w[k]); hi[k] = max(hi[k], w[k])
        print('   bbox', GI[g][1], [round(v,2) for v in lo], [round(v,2) for v in hi])
        if GI[g][1] not in ('D_ladder',) and (lo[0] < R['x0'] - .03 or hi[0] > R['x1'] + .03 or lo[1] < R['y0'] - .03 or hi[1] > R['y1'] + .03):
            print('   OUTSIDE', GI[g][1], [round(v,2) for v in lo], [round(v,2) for v in hi])
    for o in []: pass
