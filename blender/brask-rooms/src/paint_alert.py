"""Alert-light repaint of finished room / deck renders, no new render: the same passes painted with the red
emergency palette of library-night paintmode.py (alert), ceiling-lamp glow turned red.
blender -b --factory-startup -P paint_alert.py -- <root> <dir,dir|all> [alert|eng]
Writes <root>/<dir>/<mode>/<name>_<mode>_painted.png (alert = red room, eng = yellow room). 'all' = every room folder + _r3/deckU|deckM|deckR."""
import sys, os, json, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
for pl in (HERE, os.path.join(HERE, '..', 'brask-kit', 'pylib'), os.path.join(HERE, '..', 'library-night', 'src'),
           '/mnt/project-files/human-citizen/library-night/src'):
    if os.path.isdir(pl) and pl not in sys.path: sys.path.insert(0, pl)
import numpy as np
from PIL import Image
import paintmode
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
root = argv[0]
MODE = argv[2] if len(argv) > 2 else 'alert'
GLOW = dict(alert=[1., .3, .2], eng=[1., .82, .35])[MODE]
if argv[1] == 'all':
    dirs = [os.path.join(root, f) for f in sorted(os.listdir(root)) if not f.startswith(('_', 'deck')) and os.path.isfile(os.path.join(root, f, 'alb.png'))]
    dirs += [os.path.join(root, '_r3', f) for f in ('deckU', 'deckM', 'deckR')]
else:
    dirs = [os.path.join(root, f) for f in argv[1].split(',')]
n = 0
for d in dirs:
    try:
        if not os.path.isfile(os.path.join(d, 'alb.png')): print('SKIP', d); continue
        ad = os.path.join(d, MODE); os.makedirs(ad, exist_ok=True)
        for fn in ('beauty.png', 'alb.png', 'nrm.png', 'dep.png', 'info.json'): shutil.copy(os.path.join(d, fn), ad)
        g = os.path.join(d, 'glow.png')
        if os.path.exists(g):
            G = np.asarray(Image.open(g).convert('RGB'), np.float32) / 255
            L = G.max(2, keepdims=True)
            Image.fromarray((np.clip(L * np.array(GLOW), 0, 1) * 255).astype(np.uint8), 'RGB').save(os.path.join(ad, 'glow.png'))
        info = json.load(open(os.path.join(d, 'info.json')))
        paintmode.paint(ad, MODE)
        for fn in ('beauty.png', 'alb.png', 'nrm.png', 'dep.png', 'glow.png'):
            try: os.remove(os.path.join(ad, fn))
            except OSError: pass
        n += 1; print('ALERT', d, flush=True)
    except Exception as e:
        import traceback; traceback.print_exc(); print('ALERTFAIL', d, e, flush=True)
print('ALERT DONE', n)
