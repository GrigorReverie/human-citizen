"""Side process for compose.py: paint the given render folders (python paint_dirs.py <dir> <dir> ...)."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
for pl in (HERE, os.path.join(HERE, '..', 'brask-kit', 'pylib')):
    if os.path.isdir(pl) and pl not in sys.path: sys.path.insert(0, pl)
import paint
for d in sys.argv[1:]:
    try: paint.paint(d); print('PAINTED', d, flush=True)
    except Exception as e: print('PAINTFAIL', d, e, flush=True)
