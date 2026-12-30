# Lowhollow's cutaway into its own atlas (cave round 9): one rendered cell (blender/pixel_town/cave.py <cells>
# town_cave_cut --cells) replaces the picture in pixel/town/cave_cut_*.png, its height card and the walk-in plan's lamps.
# Run in godot-game/game: python3 tools/pack_cave_cut.py <cells dir>/town_cave_cut.npz
import json, sys
import numpy as np
from PIL import Image
sys.path.insert(0, 'tools')
z = np.load(sys.argv[1])
meta = json.loads(bytes(z['meta']).decode())
B = 4
h, w = z['col'].shape[:2]
W, H = (w + 2 * B + 7) // 8 * 8, (h + 2 * B + 7) // 8 * 8


def place(a):
    o = np.zeros((H, W, 4), np.uint8)
    o[B:B + h, B:B + w] = a
    return o


import cave_glow
stones, rings = cave_glow.plan()
c0, n0 = cave_glow.paint(z['col'], z['nh'], z['kinds'], meta['anchor'], stones, rings)
col, nh = place(c0), place(n0)
sys.path.insert(0, '../../blender/pixel_town')
import atlas_bleed
col, nh = atlas_bleed.bleed(col, nh)
Image.fromarray(col).save('pixel/town/cave_cut_col.png', optimize=True)
Image.fromarray(nh).save('pixel/town/cave_cut_nh.png', optimize=True)
Image.fromarray(z['top']).save('pixel/town/top/town_cave_cut_hb.png', optimize=True)
p = 'pixel/town/town_pieces.json'
d = json.load(open(p))
d['atlases']['cave_cut']['size'] = [W, H]
c = d['pieces']['town_cave_cut']
c['rect'] = [B, B, w, h]
c['size_m'] = [round(w * c['m_per_px'], 2), round(h * c['m_per_px'], 2)]
c['anchor'] = [round(float(meta['anchor'][0]), 1), round(float(meta['anchor'][1]), 1)]
ins = d['pieces']['town_cave']['inside']
for k in ('lamps', 'cut_dy', 'sink', 'out_dy', 'out_c', 'rocks'):
    if k in meta['spec']:
        ins[k] = meta['spec'][k]
json.dump(d, open(p, 'w'), indent=1)
print('cave_cut', W, 'x', H, 'anchor', c['anchor'])
