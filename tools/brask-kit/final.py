import json, numpy as np
from PIL import Image, ImageDraw, ImageFont
L = '/mnt/project-files/human-citizen/library/items/brask-interior-kit'
import sys
BATCH = sys.argv[1] if len(sys.argv) > 1 else '1'
if BATCH == '1':
    names = ['rib','wallplate','grating','hatch','tray','catwalk','locker','pilotseat','captainchair','bunk','crewpod','fire','roompanel','cradle','sled','crate','hoist']; SRC = 'out/hi'; SHEET = 'kit-sheet.jpg'; JS = 'parts.json'
else:
    names = ['galley','messtable','galleysmalls','medbed','medlocker','powerplant','tanks','fusewall','toolwall','workbench','wallplate_dmg','tray_dmg','fire_dmg','striplight','walllamp','beacon','toolbox','sparecooler','fuelcell','scanner','rope','straps','helmethook']; SRC = 'out/hi2'; SHEET = 'kit-sheet-2.jpg'; JS = 'parts-2.json'
fig = Image.open('out/fig.png').convert('RGBA'); fj = json.load(open('out/fig.json'))
a = np.asarray(fig)[..., 3]
sil = np.zeros((*a.shape, 4), np.uint8); sil[..., :3] = (88, 104, 118); sil[..., 3] = (a * .92).astype(np.uint8)
sil = Image.fromarray(sil, 'RGBA')
try:
    F = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 26); F2 = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 19)
except Exception: F = F2 = ImageFont.load_default()
cell = 640; cols = 6; rows = (len(names) + cols - 1) // cols
paper = (238, 233, 222, 255)
S = Image.new('RGBA', (cols * cell, rows * cell + 40), paper)
meta = {}
for i, n in enumerate(names):
    info = json.load(open(f'{SRC}/{n}/info.json'))
    im = Image.open(f'{SRC}/{n}/{n}_painted.png').convert('RGBA')
    bb = im.getbbox(); crop = im.crop(bb); crop.save(f'{L}/{n}.png')
    meta[n] = dict(file=f'{n}.png', desc=info['desc'], size=info['size'], px_per_m=round(info['ppm'], 1), ortho_m=round(info['ortho'], 3))
    # cell with figure
    if not info.get('fig'):
        c = im.crop(im.getbbox()); c.thumbnail((cell - 70, cell - 120), Image.LANCZOS)
        x0, y0 = (i % cols) * cell, (i // cols) * cell
        S.alpha_composite(c, (x0 + (cell - c.width) // 2, y0 + 30 + (cell - 120 - c.height) // 2))
        d = ImageDraw.Draw(S); d.text((x0 + 24, y0 + cell - 82), info['desc'], fill=(52, 42, 34), font=F2)
        d.text((x0 + 24, y0 + cell - 56), info['size'] + '  (hand-sized, no figure)', fill=(110, 98, 86), font=F2)
        continue
    k = info['ppm'] / fj['ppm']; f2 = sil.resize((int(sil.width * k), int(sil.height * k)), Image.LANCZOS)
    om = np.asarray(Image.open(f'{SRC}/{n}/alb.png'))[..., 3] > 128
    ys, xs = np.nonzero(om); right = xs.max(); bottom = ys.max() if n not in ('tray', 'hoist', 'striplight') else int(info['fig_px'][1])
    fb = f2.getbbox(); fw = fb[2] - fb[0]
    W2 = im.width + fw + 200; c = Image.new('RGBA', (W2, im.height + 400), (0, 0, 0, 0))
    c.alpha_composite(im, (0, 200))
    fxp = right + int(.25 * info['ppm']) + fw // 2
    c.alpha_composite(f2, (int(fxp - fj['foot'][0] * k), int(200 + bottom - fj['foot'][1] * k)))
    bb = c.getbbox(); c = c.crop(bb); c.thumbnail((cell - 70, cell - 120), Image.LANCZOS)
    x0, y0 = (i % cols) * cell, (i // cols) * cell
    S.alpha_composite(c, (x0 + (cell - c.width) // 2, y0 + 30 + (cell - 120 - c.height) // 2))
    d = ImageDraw.Draw(S)
    d.text((x0 + 24, y0 + cell - 82), info['desc'], fill=(52, 42, 34), font=F2)
    d.text((x0 + 24, y0 + cell - 56), info['size'], fill=(110, 98, 86), font=F2)
ImageDraw.Draw(S).text((24, rows * cell + 4), ('Brask interior parts kit v1' if BATCH == '1' else 'Brask interior parts kit, batch 2') + ' · true scale · 1.8 m figure beside each part · 45° game view · painted + thin lines', fill=(52, 42, 34), font=F2)
S.convert('RGB').save(f'{L}/{SHEET}', quality=90)
json.dump(meta, open(f'{L}/{JS}', 'w'), indent=1)
print('ok')
