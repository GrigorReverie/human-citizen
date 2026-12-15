"""Landing test cutaway data: python build_landing.py <rooms_out_dir> <landing_dir>
Writes img/deckM|deckU|deckR.webp (stacked deck cutaways), img/pd_<room>_<door>_<k>.webp (captain's-path door frames,
scaled to deck ppm) and img/cut.json (deck origins, ppm, room labels, path doors)."""
import sys, os, json
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst + '/img', exist_ok=True)
DECKS = [('main', 'deckM', 'Main deck', 3.9), ('up', 'deckU', 'Upper deck', 6.9), ('roof', 'deckR', 'Roof', 9.9)]  # floor heights above the landed ship origin (fitted to the hull picture)
PDOORS = [('hold', 'A0'), ('corrU', 'A0'), ('corrU', 'pd1'), ('corrU', 'pd2'), ('corrU', 'F6'), ('lobby', 'F2')]
out = dict(decks=[], doors=[])
ppm_of = {}
for dk, name, label, z in DECKS:
    d = os.path.join(src, name)
    if not os.path.isfile(d + '/%s_painted.png' % name): print('missing', name); continue
    info = json.load(open(d + '/info.json'))
    Image.open(d + '/%s_painted.png' % name).convert('RGBA').save(dst + '/img/%s.webp' % name, quality=82, method=5)
    rooms = [dict(id=r['id'], t=r['title'], l=[round(v, 1) for v in r['label']]) for r in info['rooms']]
    out['decks'].append(dict(id=dk, name=name, label=label, z=z, w=info['w'], h=info['h'], o=info['origin_px'], ppm=info['ppm'], R=info['R'], rooms=rooms))
    ppm_of[dk] = info['ppm']
for rid, did in PDOORS:
    d = os.path.join(src, rid)
    if not os.path.isfile(d + '/info.json'): print('missing room', rid); continue
    info = json.load(open(d + '/info.json'))
    door = [q for q in info['doors'] if q['id'] == did]
    if not door or info.get('deck') not in ppm_of: print('missing door', rid, did); continue
    door = door[0]; s = ppm_of[info['deck']] / info['ppm']
    x0, y0, x1, y1 = door['crop']
    W, H = max(1, round((x1 - x0) * s)), max(1, round((y1 - y0) * s))
    n = len(door['frames'])
    for k, fn in enumerate(door['frames']):
        fp = d + '/doors/%s/%s_%s_painted.png' % (fn, rid, fn)
        im = Image.open(fp).convert('RGBA').resize((W, H), Image.LANCZOS) if os.path.exists(fp) else Image.new('RGBA', (W, H))
        im.save(dst + '/img/pd_%s_%s_%d.webp' % (rid, did, k), quality=86, method=5)
    out['doors'].append(dict(r=rid, d=did, deck=info['deck'], n=n, so=door['seq_open'], sc=door['seq_close'],
                             at=[round((x0 - info['origin_px'][0]) * s, 1), round((y0 - info['origin_px'][1]) * s, 1)], wh=[W, H]))
json.dump(out, open(dst + '/img/cut.json', 'w'))
print('decks', [d['id'] for d in out['decks']], 'doors', [(d['r'], d['d'], d['n']) for d in out['doors']])
