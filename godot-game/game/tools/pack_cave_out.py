# Lowhollow's ledge (what shows of the cave from outside) into its own atlas, pixel/town/cave_*.png (12-30: it was a
# butte the size of the cave). One rendered cell: blender/pixel_town/cave.py <cells> town_cave --cells
# Run in godot-game/game: python3 tools/pack_cave_out.py <cells dir>/town_cave.npz
import json, sys
import numpy as np
from PIL import Image
sys.path.insert(0, '../../blender/pixel_town')
import atlas_bleed
z = np.load(sys.argv[1])
meta = json.loads(bytes(z['meta']).decode())
B = 4
h, w = z['col'].shape[:2]
W, H = (w + 2 * B + 7) // 8 * 8, (h + 2 * B + 7) // 8 * 8


def place(a):
    o = np.zeros((H, W, 4), np.uint8)
    o[B:B + h, B:B + w] = a
    return o


col, nh = atlas_bleed.bleed(place(z['col']), place(z['nh']))
Image.fromarray(col).save('pixel/town/cave_col.png', optimize=True)
Image.fromarray(nh).save('pixel/town/cave_nh.png', optimize=True)
Image.fromarray(z['top']).save('pixel/town/top/town_cave_hb.png', optimize=True)
p = 'pixel/town/town_pieces.json'
d = json.load(open(p))
d['atlases']['cave']['size'] = [W, H]
c = d['pieces']['town_cave']
m = c['m_per_px']
c['rect'] = [B, B, w, h]
c['size_m'] = [round(w * m, 2), round(h * m, 2)]
c['anchor'] = [round(float(meta['anchor'][0]), 1), round(float(meta['anchor'][1]), 1)]
c['footprint_m'] = [meta['fw'], meta['fd']]
c['footprint_r'] = 5.0
c['real_height_m'] = float(meta['h'])
t = meta['top_n'] * 0.08
c['top']['size'] = [t, t]
json.dump(d, open(p, 'w'), indent=1)
print('cave', W, 'x', H, 'anchor', c['anchor'], 'top', t)
