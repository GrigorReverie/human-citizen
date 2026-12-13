# Exports the Halden WATER plants (water_plants.py: cattail, rush, floating pondweed mats, algae slicks) in the same
# binary format as export_halden_kit.py, to halden_water.bin + .json. Godot's tools/add_kit.gd then appends them to
# halden_kit.res, halden_kit_lite.res and halden_kit.json (the dry kit is not rebuilt, so nothing else changes).
#   python3 -I export_halden_water.py <biome-kit src dir> <out dir>      (cloud: pip bpy 5.3.1)
import sys, os, json, math, random, zlib
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), sys.argv[-2]]
import bpy, bmesh
import numpy as np
from mathutils import Vector, noise
import bklib, water_plants as wp
out_dir = sys.argv[-1]
bklib.reset()
R = dict(bklib.REG['halden'])
objs = wp.build_water(R)
FLEX = dict(wp.WATER_FLEX)
PAIR = dict(wp.WATER_PAIR)
def col(name): return np.array(bklib.hx(R.get(name, '#140f10')))
def keep(key, i): return True
meta = {}; blob = bytearray()
for key, lst in objs.items():
    for i, o in enumerate(lst):
        if not keep(key, i): continue
        me = o.data
        if key.startswith('cliff:') and not key.endswith('cap') or key == 'rock:outcrop':
            bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces[:])
            bmesh.ops.dissolve_limit(bm, angle_limit=0.16, verts=bm.verts[:], edges=bm.edges[:])
            bmesh.ops.triangulate(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
        me.calc_loop_triangles()
        nl = len(me.loops)
        cn = np.zeros(nl * 3, np.float32); me.corner_normals.foreach_get('vector', cn); cn = cn.reshape(-1, 3)
        lv = np.zeros(nl, np.int32); me.loops.foreach_get('vertex_index', lv)
        co = np.zeros(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
        nt = len(me.loop_triangles)
        tl = np.zeros(nt * 3, np.int32); me.loop_triangles.foreach_get('loops', tl)
        tm = np.zeros(nt, np.int32); me.loop_triangles.foreach_get('material_index', tm)
        mnames = [m.name.split('.')[0] for m in me.materials]
        P = co[lv[tl]]; N = cn[tl]; mi = np.repeat(tm, 3)
        zmax = max(1e-3, float(P[:, 2].max())); hf = np.clip(P[:, 2] / zmax, 0, 1)
        C = np.zeros((len(P), 4), np.float32)
        seed = zlib.crc32(o.name.encode()) % 997
        nz = np.array([noise.noise(Vector((p[0] * 2.3 + seed, p[1] * 2.3, p[2] * 2.3))) for p in P], np.float32) * .5 + .5
        for j, mn in enumerate(mnames):
            s = mi == j
            if not s.any(): continue
            if mn == 'rock':
                # strata: three rock tones in horizontal bands, dark varnish under lips, pale top dusting
                z = P[s, 2]; band = np.floor(z / .55 + nz[s] * .8 + seed)
                r1, r2, r3 = col('rock'), col('rock2'), col('rock3')
                k = (np.sin(band * 12.9898) * 43758.5453) % 1.0
                c = np.where(k[:, None] < .45, r1, np.where(k[:, None] < .8, r2, r3))
                c = c * (0.9 + .2 * nz[s][:, None])
                dn = np.clip(-N[s, 2], 0, 1)[:, None]; c = c * (1 - .35 * dn) + col('varn') * .35 * dn
                up = np.clip(N[s, 2], 0, 1)[:, None] ** 3; c = c * (1 - .25 * up) + col('bleach') * .25 * up
                C[s, :3] = c; C[s, 3] = 0
            else:
                a, b = PAIR.get(mn, (mn, mn)); m = np.clip((nz[s] - .35) * 1.6, 0, 1)[:, None] * .45
                c = col(a) * (1 - m) + col(b) * m
                c = c * (.74 + .36 * hf[s])[:, None]
                C[s, :3] = c
                fx = FLEX.get(mn, 0)
                C[s, 3] = fx * (hf[s] ** 1.3 if fx < .5 else (.25 + .75 * hf[s]))
        # Blender (x, y, z) -> Godot (x, z, -y); triangle winding flips with the axis swap handled by reversing order
        Pg = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1).astype('<f4'); Ng = np.stack([N[:, 0], N[:, 2], -N[:, 1]], 1).astype('<f4')
        Cb = (np.clip(C, 0, 1) * 255 + .5).astype(np.uint8)
        idx = np.arange(len(P), dtype='<u4').reshape(-1, 3)[:, ::-1].copy()   # Godot front faces are clockwise
        name = o.name
        ext = [float(np.abs(P[:, 0]).max()), float(P[:, 2].max()), float(np.abs(P[:, 1]).max())]
        rad = float(np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2).max())
        meta.setdefault(key, []).append(dict(name=name, off=len(blob), nv=len(P), ext=ext, rad=rad))
        blob += Pg.tobytes() + Ng.tobytes() + Cb.tobytes() + idx.tobytes()
        print(key, name, len(P) // 3, 'tris', 'h %.2f r %.2f' % (ext[1], rad))
open(out_dir + '/halden_water.bin', 'wb').write(blob)
json.dump(meta, open(out_dir + '/halden_water.json', 'w'))
print('BYTES', len(blob), 'MESHES', sum(len(v) for v in meta.values()))
