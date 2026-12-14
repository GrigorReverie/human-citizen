"""Whole-deck cutaway: every room of a deck in one scene, ALL walls knee-cut (overview, no door frames).
python deck.py -- <deckname> <room,room|all> <outdir> [ppm] [samples] [--paint] [--quick]
info.rooms gives each room's floor polygon in image pixels (tap targets for the page)."""
import sys, os, json, copy
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path: sys.path.insert(0, HERE)
import bpy
import compose as C
import rooms
from klib import sc, setup, proj, render_all, reset, MATS

def run(name, ids, out, ppm, samples, flags):
    reset(); MATS.clear()
    setup((0, 0, 1.15), 4.0, 1000, samples)
    g = bpy.data.objects['GROUND']; g.hide_render = True; g.is_shadow_catcher = False
    lamps = []; X0 = Y0 = 1e9; X1 = Y1 = -1e9; mk = None
    for rid in ids:
        R = copy.deepcopy(rooms.ROOMS[rid]); R['near'] = 'SAPF'
        B = C.build_room(R); mk = B['mk']
        if R.get('lamps'): lamps += R['lamps']
        else:
            nx = max(1, int(round((R['x1'] - R['x0']) / 3.2))); ny = max(1, int(round((R['y1'] - R['y0']) / 3.2)))
            lamps += [(R['x0'] + (i + .5) * (R['x1'] - R['x0']) / nx, R['y0'] + (j + .5) * (R['y1'] - R['y0']) / ny) for i in range(nx) for j in range(ny)]
        X0, X1, Y0, Y1 = min(X0, R['x0']), max(X1, R['x1']), min(Y0, R['y0']), max(Y1, R['y1'])
    base = C.bake_objs([o for o in sc().objects if o.type in ('MESH', 'CURVE', 'FONT') and o.name != 'GROUND'], mk['cutface'])
    for o in list(sc().objects):
        if o.type == 'MESH' and o.hide_render and o.name != 'GROUND': bpy.data.objects.remove(o, do_unlink=True)
    C.room_lights(dict(x0=X0, x1=X1, y0=Y0, y1=Y1, lamps=lamps, lampW=70))
    s = sc(); s.cycles.samples = samples
    C.autoframe(ppm, base)
    d = os.path.join(out, name); os.makedirs(d, exist_ok=True)
    R3 = s.camera.matrix_world.to_3x3()
    info = dict(name=name, ppm=ppm, paint_res=int(ppm * 4), w=s.render.resolution_x, h=s.render.resolution_y, origin_px=proj((0, 0, 0)),
                R=[list(R3.col[0]), list(R3.col[1]), list(R3.col[2])], rooms=[])
    for rid in ids:
        R = rooms.ROOMS[rid]
        poly = [proj((x, y, 0)) for (x, y) in ((R['x0'], R['y0']), (R['x1'], R['y0']), (R['x1'], R['y1']), (R['x0'], R['y1']))]
        info['rooms'].append(dict(id=rid, title=R.get('title', rid), poly=poly, label=proj(((R['x0'] + R['x1']) / 2, (R['y0'] + R['y1']) / 2, 0))))
    json.dump(info, open(d + '/info.json', 'w'), indent=1)
    if '--quick' in flags:
        s.cycles.samples = min(samples, 16); s.render.filepath = d + '/quick.png'; bpy.ops.render.render(write_still=True); print('QUICK', name); return
    render_all(d, info)
    if '--paint' in flags: C.do_paint(d)
    print('DONE', name)

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    pos = [a for a in argv if not a.startswith('--')]
    dk = {'deckU': 'up', 'deckM': 'main', 'deckR': 'roof'}.get(pos[0], 'up')
    ids = [r for r in rooms.ROOMS if rooms.ROOMS[r].get('deck', 'up') == dk] if pos[1] == 'all' else pos[1].split(',')
    run(pos[0], ids, pos[2], float(pos[3]) if len(pos) > 3 else 100, int(pos[4]) if len(pos) > 4 else 48, argv)
