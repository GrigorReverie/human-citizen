"""Godot interior data from the rooms pack: python build_game.py <rooms_out_dir> <godot interior_v3 dir>
Writes deckM.webp / deckU.webp (deck cutaways at SCALE of their render ppm), deckM_hgt.png / deckU_hgt.png
(deck_height.py maps, resized to the same picture), door_<room>_<door>.webp strips (one strip per walkable doorway,
frames side by side, scaled to deck ppm; the knee-cut copy of each door, as the deck cutaways are knee-cut) and
cut.json (decks: id, file, w, h, o, ppm, R, hfile, hmax; doors: id, deck, file, n, at, wh, c = Blender x,y, so, sc)."""
import sys, os, json, glob
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from PIL import Image
import rooms
src, dst = sys.argv[1], sys.argv[2]
SCALE = 0.6
os.makedirs(dst, exist_ok=True)
# the doorways people walk through in the game (interior.gd DOORS, Blender x, y)
GDOORS = [(-12.0, -2.9), (-3.3, -2.3), (-0.4, -2.3), (1.2, -2.9), (2.4, -2.3), (7.6, -2.3), (9.0, -2.9), (10.2, -2.3),
          (14.0, 0.95), (14.0, -2.9), (19.0, 0.0), (-9.0, -3.5), (-1.5, -3.5), (3.2, -3.5), (8.4, -3.5)]
out = dict(scale=SCALE, decks=[], doors=[])
ppm_of = {}
for dk, name in (('main', 'deckM'), ('up', 'deckU')):
    d = os.path.join(src, '_r3', name)
    if not os.path.isdir(d): d = os.path.join(src, name)
    info = json.load(open(d + '/info.json'))
    im = Image.open(d + '/%s_painted.png' % name).convert('RGBA')
    k = SCALE * info['w'] / im.size[0]          # painted pictures can be bigger than the render
    W, H = round(info['w'] * SCALE), round(info['h'] * SCALE)
    im.resize((W, H), Image.LANCZOS).save(dst + '/%s.webp' % name, quality=84, method=5)
    e = dict(id=dk, file=name + '.webp', w=W, h=H, o=[info['origin_px'][0] * SCALE, info['origin_px'][1] * SCALE],
             ppm=info['ppm'] * SCALE, R=info['R'])
    hp = d + '/%s_hgt.png' % name
    if os.path.exists(hp):
        import shutil; shutil.copy(hp, dst + '/%s_hgt.png' % name)        # 16 bits over r + g: never resample
        imp = dst + '/%s_hgt.png.import' % name                              # keep it lossless (no VRAM compression)
        if os.path.exists(imp):
            t = open(imp).read().replace('detect_3d/compress_to=1', 'detect_3d/compress_to=0')
            open(imp, 'w').write(t)
        e.update(hfile=name + '_hgt.png', hmax=8.0)
    else:
        print('no height map for', name)
    out['decks'].append(e); ppm_of[dk] = info['ppm'] * SCALE

def centre(R, q):
    if 'x' in q: return (q['x'], q['y'])
    s, p = q['side'], q['pos']
    return {'S': (p, R['y1']), 'P': (p, R['y0']), 'F': (R['x1'], p), 'A': (R['x0'], p)}[s]

cands = []
for rid, R in rooms.ROOMS.items():
    ip = os.path.join(src, rid, 'info.json')
    if not os.path.exists(ip): continue
    info = json.load(open(ip))
    byid = {q['id']: q for q in info.get('doors', [])}
    for q in R.get('doors', []) + R.get('pdoors', []):
        if q['id'] in byid: cands.append((rid, info, byid[q['id']], centre(R, q)))
for gx, gy in GDOORS:
    near = [c for c in cands if abs(c[3][0] - gx) < .45 and abs(c[3][1] - gy) < .45 and c[1].get('deck') in ppm_of]
    if not near: print('NO DOOR for', gx, gy); continue
    near.sort(key=lambda c: (not c[2].get('cut'), abs(c[3][0] - gx) + abs(c[3][1] - gy)))
    rid, info, door, (cx, cy) = near[0]
    s = ppm_of[info['deck']] / info['ppm']
    x0, y0, x1, y1 = door['crop']
    W, H = max(1, round((x1 - x0) * s)), max(1, round((y1 - y0) * s))
    n = len(door['frames'])
    strip = Image.new('RGBA', (W * n, H))
    for k, fn in enumerate(door['frames']):
        fp = os.path.join(src, rid, 'doors', fn, '%s_%s_painted.png' % (rid, fn))
        if os.path.exists(fp): strip.paste(Image.open(fp).convert('RGBA').resize((W, H), Image.LANCZOS), (k * W, 0))
        else: print('missing frame', fp)
    did = '%s_%s' % (rid, door['id'])
    strip.save(dst + '/door_%s.webp' % did, quality=86, method=5)
    out['doors'].append(dict(id=did, deck=info['deck'], file='door_%s.webp' % did, n=n,
                             at=[round((x0 - info['origin_px'][0]) * s, 2), round((y0 - info['origin_px'][1]) * s, 2)], wh=[W, H],
                             c=[round(cx, 3), round(cy, 3)], so=door['seq_open'], sc=door['seq_close'], cut=bool(door.get('cut'))))
json.dump(out, open(dst + '/cut.json', 'w'), indent=1)
print('decks', [(d['id'], d['w'], d['h'], 'hfile' in d) for d in out['decks']])
print('doors', len(out['doors']), [(d['id'], d['n'], d['cut']) for d in out['doors']])
