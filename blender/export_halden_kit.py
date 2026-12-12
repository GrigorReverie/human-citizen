# Exports the Halden desert biome kit (kit.py, the same builders the painted stills use) to one binary
# the Godot game loads: places/halden/kit/halden_kit.bin + halden_kit.json
# per mesh: float32 pos (Godot axes, base at y=0), float32 normal (foliage normals kept), uint8 rgba
# (rgb = paint colour sRGB, a = flex: 255 leaf/grass tip .. 0 rigid), uint32 indices.
import bpy, bmesh, sys, json, struct, math, random, zlib
import numpy as np
from mathutils import Vector, noise
import bklib, kit
out_dir = sys.argv[-1]
bklib.reset()
R = bklib.REG['halden']
objs, kc = kit.build_kit(R, plant_sizes=(1.0,), variants=3)
FLEX = dict(leaf=1.0, leaf_dry=1.0, leaf_dead=.9, grass=1.0, grass_dry=1.0, grass_dead=1.0, flower=1.0, pod=.9, fruit=.8,
            yucca=.45, yucca_dry=.45, cactus=.04, cactus_dry=.04, wood=.35, wood_dead=.3, rock=0, cave=0)
PAIR = dict(wood=('wood','wood_dead'), wood_dead=('wood_dead','wood_dead'), leaf=('leaf','leaf_dry'), leaf_dry=('leaf_dry','leaf_dead'),
            leaf_dead=('leaf_dead','wood_dead'), pod=('pod','wood_dead'), fruit=('fruit','flower'), grass=('grass','grass_dry'),
            grass_dry=('grass_dry','grass_dead'), grass_dead=('grass_dead','wood_dead'), cactus=('cactus','cactus_dry'),
            cactus_dry=('cactus_dry','wood_dead'), yucca=('yucca','yucca_dry'), yucca_dry=('yucca_dry','leaf_dead'), flower=('flower','grass_dry'))
def col(name): return np.array(bklib.hx(R.get(name, '#140f10')))
def keep(key, i):
    k = key.split(':')
    if k[0] == 'plant':
        t, st = k[1], k[2]
        if t == 'tree': return (st == 'live' and i < 2) or (st == 'dead' and i < 2) or (st == 'dry' and i == 0)
        if st == 'dead': return i == 0
        return i < (3 if st == 'live' else 2)
    if k[0] == 'cliff': return i < {'face': 4, 'cap': 2}.get(k[1], 1)
    if key == 'rock:outcrop' or key == 'clutter:litter': return i == 0
    return True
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
open(out_dir + '/halden_kit.bin', 'wb').write(blob)
json.dump(meta, open(out_dir + '/halden_kit.json', 'w'))
print('BYTES', len(blob), 'MESHES', sum(len(v) for v in meta.values()))
