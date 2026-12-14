"""Runner for the props kit (batches 4-6). blender -b -P props.py -- <part> <outdir> [res] [samples]
python: /home/user/bv/bin/python props.py <part> <outdir> [res] [samples]"""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path: sys.path.insert(0, HERE)
import bpy
from parts import run, PARTS as P1, frame_camera
import parts as _p
from klib import sc, setup, proj, render_all, reset, MATS
import parts4
ALL = dict(parts4.PARTS4)
for mod in ('parts5', 'parts6'):
    try:
        mm = __import__(mod); ALL.update(getattr(mm, 'PARTS' + mod[-1]))
    except ImportError as e:
        if 'No module named' not in str(e): raise

def run2(argv):
    name, out = argv[1], argv[2]
    res = int(argv[3]) if len(argv) > 3 else 1600
    samples = int(argv[4]) if len(argv) > 4 else 28
    reset(); MATS.clear(); m = _p.mats()
    meta = ALL[name](m)
    setup((0, 0, 1), 6, res, samples)
    if meta.get('noground'):
        g = bpy.data.objects['GROUND']; g.is_shadow_catcher = False; g.hide_render = True
    frame_camera(meta, res)
    info = dict(meta); info['ortho'] = sc().camera.data.ortho_scale; info['res'] = res
    info['ppm'] = res / info['ortho']
    if meta.get('fig'): info['fig_px'] = proj((meta['fig'][0], meta['fig'][1], 0))
    info['name'] = name
    R = sc().camera.matrix_world.to_3x3(); info['R'] = [list(R.col[0]), list(R.col[1]), list(R.col[2])]
    if '--quick' in argv:
        os.makedirs(out, exist_ok=True)
        sc().render.filepath = out + '/quick.png'; bpy.ops.render.render(write_still=True)
        import json; json.dump(info, open(out + '/info.json', 'w')); print('QUICK', name); return
    os.makedirs(out, exist_ok=True)
    if '--saveblend' in argv:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, name + '.blend'), copy=True, compress=True)
    render_all(out, info)
    print('DONE', name, info['ortho'])
    if '--paint' in argv:
        try:
            for pl in (os.path.join(HERE, '..', 'brask-kit', 'pylib'),):
                if os.path.isdir(pl) and pl not in sys.path: sys.path.insert(0, pl)
            import paint; paint.paint(out); print('PAINTED', name)
        except Exception as e:
            import traceback; traceback.print_exc(); print('PAINTFAIL', name, e)

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--'):] if '--' in sys.argv else sys.argv
    if argv[1] == 'list': print(' '.join(ALL)); sys.exit(0)
    names = ALL if argv[1] == 'all' else argv[1].split(',')
    if len(names) == 1: run2(argv)
    else:
        for n in names:
            a = list(argv); a[1] = n; a[2] = os.path.join(argv[2], n)
            try: run2(a)
            except Exception as e:
                import traceback; traceback.print_exc(); print('FAIL', n, e)
