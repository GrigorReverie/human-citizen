"""Force a fresh paint of given render folders (blender -b -P repaint.py -- <dir> [<dir> ...])."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
for pl in (HERE, os.path.join(HERE, '..', 'brask-kit', 'pylib')):
    if os.path.isdir(pl) and pl not in sys.path: sys.path.insert(0, pl)
import paint
for d in sys.argv[sys.argv.index('--') + 1:]:
    paint.paint(d); print('REPAINTED', d, flush=True)
