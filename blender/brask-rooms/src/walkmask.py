"""Walk mask: build every room of a deck (as deck.py does, no render) and cast rays straight down on a 10 cm grid.
python walkmask.py -- <out dir> [up,main]
Writes <out>/walk_<deck>.bin (float32 top-hit z per cell, -9 = nothing under the ray; rows = y from Y0 up, cols = x
from X0) + walk.json (grid). The game turns it into the walk map: floor where the top hit is at deck level."""
import sys, os, json, copy, array
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path: sys.path.insert(0, HERE)
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import compose as C
import rooms
from klib import sc, setup, reset, MATS

X0, X1, Y0, Y1, CELL, TOP = -29.5, 28.5, -9.0, 9.0, 0.1, 1.95

def run(out, dk):
    reset(); MATS.clear()
    setup((0, 0, 1.15), 4.0, 1000, 4)
    g = bpy.data.objects.get('GROUND')
    if g: bpy.data.objects.remove(g, do_unlink=True)
    ids = [r for r in rooms.ROOMS if rooms.ROOMS[r].get('deck', 'up') == dk]
    for rid in ids:
        R = copy.deepcopy(rooms.ROOMS[rid]); R['near'] = 'SAPF'
        C.build_room(R)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new()
    for o in sc().objects:
        if o.type not in ('MESH', 'CURVE', 'FONT') or o.hide_render: continue
        try:
            me = o.evaluated_get(dg).to_mesh()
        except Exception:
            continue
        if me is None: continue
        me.transform(o.matrix_world)
        bm.from_mesh(me)
        o.evaluated_get(dg).to_mesh_clear()
    bmesh.ops.triangulate(bm, faces=bm.faces)
    tree = BVHTree.FromBMesh(bm)
    nx, ny = int(round((X1 - X0) / CELL)), int(round((Y1 - Y0) / CELL))
    a = array.array('f')
    dn = Vector((0, 0, -1))
    for j in range(ny):
        y = Y0 + (j + .5) * CELL
        for i in range(nx):
            x = X0 + (i + .5) * CELL
            hit = tree.ray_cast(Vector((x, y, TOP)), dn, 3.0)
            a.append(hit[0].z if hit[0] is not None else -9.0)
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, 'walk_%s.bin' % dk), 'wb') as f: a.tofile(f)
    json.dump(dict(x0=X0, y0=Y0, cell=CELL, nx=nx, ny=ny, top=TOP, rooms=ids), open(os.path.join(out, 'walk_%s.json' % dk), 'w'))
    print('WALK', dk, nx, ny, len(ids))

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    for dk in (argv[1] if len(argv) > 1 else 'up,main').split(','):
        run(argv[0], dk)
