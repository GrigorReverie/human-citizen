# The generated caves (blender/pixel_town/cave_gen.py) into the game: each its own pack, fetched when he comes near.
# Run in godot-game/game: python3 tools/pack_cave_gen.py <cells dir> [cave ...]   (cells: <id>.npz the ledge, <id>_cut.npz)
# Writes pixel/caves/cave_<id>_*.png, cave_<id>_cut_*.png, top/*.png and caves.json (pieces w_cave_<id>, w_cave_<id>_cut).
# Without names every cave in the folder; caves that are not named stay as they are.
import json, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, 'tools')
sys.path.insert(0, '../../blender/pixel_town')
import atlas_bleed
import cave_glow

B, MPP, RANGE, TOP_MPP, OUT = 4, 0.06, 24.0, 0.08, 'pixel/caves'
GAIN = {'salt': 0.84}                 # white rock burns out in the noon sun: the ledge is painted a shade down


def atlas(name, col, nh):
    h, w = col.shape[:2]
    W, H = (w + 2 * B + 7) // 8 * 8, (h + 2 * B + 7) // 8 * 8
    a = []
    for im in (col, nh):
        o = np.zeros((H, W, 4), np.uint8)
        o[B:B + h, B:B + w] = im
        a.append(o)
    c, n = atlas_bleed.bleed(*a)
    Image.fromarray(c).save('%s/%s_col.png' % (OUT, name), optimize=True)
    Image.fromarray(n).save('%s/%s_nh.png' % (OUT, name), optimize=True)
    return [W, H]


def main():
    cells, only = sys.argv[1], sys.argv[2:]
    os.makedirs(OUT + '/top', exist_ok=True)
    p = OUT + '/caves.json'
    d = json.load(open(p)) if os.path.exists(p) else {'atlases': {}, 'pieces': {}}
    for cid in sorted(f[:-8] for f in os.listdir(cells) if f.endswith('_cut.npz')):
        if only and cid not in only:
            continue
        spec = None
        for part in ('_cut', ''):
            z = np.load('%s/%s%s.npz' % (cells, cid, part))
            m = json.loads(bytes(z['meta']).decode())
            at, piece = 'cave_' + cid + part, 'w_cave_' + cid + part
            col, nh = z['col'], z['nh']
            if part:
                spec = m['spec']
                tone = [tuple(150.0 * v for v in t) for t in spec['glow']]
                col, nh = cave_glow.paint(col, nh, z['kinds'], m['anchor'], [], [], MPP, tone)
            elif spec['land'] in GAIN:
                col = col.copy()
                col[..., :3] = (col[..., :3] * GAIN[spec['land']]).astype(np.uint8)
            size = atlas(at, col, nh)
            Image.fromarray(z['top']).save('%s/top/%s_hb.png' % (OUT, piece), optimize=True)
            h, w = col.shape[:2]
            d['atlases'][at] = {'col': 'res://%s/%s_col.png' % (OUT, at), 'nh': 'res://%s/%s_nh.png' % (OUT, at), 'size': size, 'pack': 'cave_' + cid}
            d['pieces'][piece] = {
                'kind': 'interior' if part else 'prop', 'biomes': [spec['land']], 'tech': 'frontier', 'wear': 'worn',
                'mechanics': ['interior'] if part else ['landmark', 'cave', 'enter', 'climb'], 'sway': 0.0,
                'size_m': [round(w * MPP, 2), round(h * MPP, 2)], 'height_m': RANGE, 'real_height_m': 14.0 if part else m['h'],
                'footprint_r': 0.0 if part else m['r'], 'footprint_m': spec['cut_size'] if part and 'cut_size' in spec else [25.0, 25.0], 'tint_slots': [], 'states': {},
                'm_per_px': MPP, 'glow': True, 'anchor': [round(float(m['anchor'][0]), 1), round(float(m['anchor'][1]), 1)],
                'source': 'blender/pixel_town/cave_gen.py %s %s %s' % (spec['seed'], spec['size'], spec['land']), 'atlas': at, 'rect': [B, B, w, h],
                'top': {'img': 'res://%s/top/%s_hb.png' % (OUT, piece), 'range': RANGE, 'size': [round(m.get('top_n', z['top'].shape[0]) * TOP_MPP, 2)] * 2}}
            print(piece, size, len(col))
        spec['cut'] = 'w_cave_%s_cut' % cid
        d['pieces']['w_cave_' + cid]['inside'] = spec
    json.dump(d, open(p, 'w'), indent=1)


main()
