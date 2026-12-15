"""Build the props catalog page: python3 build.py -> page/index.html + page/img/*.webp"""
import json, os, sys, numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import cat
KIT = '/mnt/project-files/human-citizen/library/items/brask-interior-kit'
NEW = '/mnt/project-files/human-citizen/props-kit/renders'      # <id>_painted.png + <id>.json from the PC
FIG = '/home/user/kit/out'
OUT = os.path.join(HERE, 'page'); os.makedirs(OUT + '/img', exist_ok=True)
fig = Image.open(FIG + '/fig.png').convert('RGBA'); fj = json.load(open(FIG + '/fig.json'))
fa = np.asarray(fig)[..., 3]; sil = np.zeros((*fa.shape, 4), np.uint8); sil[..., :3] = (88, 104, 118); sil[..., 3] = (fa * .9).astype(np.uint8)
sil = Image.fromarray(sil, 'RGBA')
meta_old = {}
for f in ('parts.json', 'parts-2.json'): meta_old.update(json.load(open(f'{KIT}/{f}')))
B_DESC = dict(b_galley=('Brask galley module (built into hull)', '1.3 x 0.34 x 0.95 m, counter at 1.1 m'),
              b_messtable=('Brask mess: fold-down table + jump seats', 'table 1.3 x 0.6 m at 0.78 m'),
              b_workbench=('Brask workbench (fold-out, mag vice)', '1.3 x 0.55 m at 0.9 m'),
              b_toolwall=('Brask tool bay (shutter, foam tray)', '0.96 x 0.76 m bay at 1.3 m'),
              b_medlocker=('Brask med station (sealed, sliding door)', '0.9 x 0.26 x 1.0 m'),
              b_walllamp=('Brask lights: rib light bar + flush lamp', 'bar on the rib, lamp 0.42 x 0.2 m'))
new_ids = open('/tmp/all.txt').read().split()
def with_fig(im, ppm, has_fig):
    if not has_fig: return im
    a = np.asarray(im)[..., 3] > 230
    ys, xs = np.nonzero(a)
    if not len(xs): return im
    right, bottom = xs.max(), ys.max()
    k = ppm / fj['ppm']; f2 = sil.resize((max(1, int(sil.width * k)), max(1, int(sil.height * k))), Image.LANCZOS)
    fb = f2.getbbox(); fw = fb[2] - fb[0]
    W = im.width + fw + int(.6 * ppm); H = max(im.height, bottom + 10) + 20
    top_pad = max(0, int(fj['foot'][1] * k) - bottom) + 10
    c = Image.new('RGBA', (W, H + top_pad), (0, 0, 0, 0)); c.alpha_composite(im, (0, top_pad))
    fx = right + int(.3 * ppm) + fw // 2
    c.alpha_composite(f2, (int(fx - fj['foot'][0] * k), int(top_pad + bottom - fj['foot'][1] * k)))
    return c.crop(c.getbbox())
items = []
for pid, (catn, owner, uses) in cat.C.items():
    isnew = pid in new_ids
    if isnew:
        p = f'{NEW}/{pid}_painted.png'
        if not os.path.exists(p): continue
        info = json.load(open(f'{NEW}/{pid}.json')); im = Image.open(p).convert('RGBA'); im = im.crop(im.getbbox())
        desc, size, ppm, hasf = info['desc'], info['size'], info['ppm'], bool(info.get('fig'))
    else:
        im = Image.open(f'{KIT}/{pid}.png').convert('RGBA')
        if pid in meta_old: desc, size, ppm = meta_old[pid]['desc'], meta_old[pid]['size'], meta_old[pid]['px_per_m']; hasf = 'hand-sized' not in size and pid not in ('galleysmalls', 'toolbox', 'scanner', 'fuelcell', 'sparecooler', 'rope', 'straps')
        else: desc, size = B_DESC[pid]; ppm = 1600 / 4.2; hasf = True
    im2 = with_fig(im, ppm, hasf)
    big = im2.copy(); big.thumbnail((1100, 1100), Image.LANCZOS); big.save(f'{OUT}/img/{pid}.webp', quality=86)
    sm = im2.copy(); sm.thumbnail((420, 420), Image.LANCZOS); sm.save(f'{OUT}/img/{pid}_s.webp', quality=82)
    items.append(dict(id=pid, n=desc, size=size, cat=catn, owner=owner, uses=uses, new=isnew, fig=hasf))
order = {c: i for i, c in enumerate(cat.CATS)}
items.sort(key=lambda d: (order[d['cat']], not d['new'], d['id']))
html = open(os.path.join(HERE, 'page.html')).read().replace('__DATA__', json.dumps(dict(items=items, cats=cat.CATS)))
open(f'{OUT}/index.html', 'w').write(html)
print('items', len(items), 'new', sum(i['new'] for i in items))
# library copy: painted PNGs of the new parts + parts.json read by library/items/build_items.py
import shutil
LIB = '/mnt/project-files/human-citizen/library/items/brask-props-kit'; os.makedirs(LIB, exist_ok=True)
lib = [d for d in items if d['new']]
for d in lib: shutil.copyfile(f'{NEW}/{d["id"]}_painted.png', f'{LIB}/{d["id"]}.png')
json.dump(lib, open(f'{LIB}/parts.json', 'w'), indent=1)
print('library', len(lib))
