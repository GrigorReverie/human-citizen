"""Paint every render folder under a root that has passes but no painted png (blender -b -P paint_all.py -- <root>)."""
import sys, os, glob
HERE = os.path.dirname(os.path.abspath(__file__))
for pl in (HERE, os.path.join(HERE, '..', 'brask-kit', 'pylib')):
    if os.path.isdir(pl) and pl not in sys.path: sys.path.insert(0, pl)
import json, paint
root = sys.argv[sys.argv.index('--') + 1]
n = 0
for dp, dn, fn in os.walk(root):
    if 'info.json' in fn and 'alb.png' in fn:
        info = json.load(open(os.path.join(dp, 'info.json')))
        if os.path.exists(os.path.join(dp, info['name'] + '_painted.png')): continue
        try: paint.paint(dp); n += 1; print('PAINTED', dp)
        except Exception as e: print('PAINTFAIL', dp, e)
print('ALL PAINTED', n)
