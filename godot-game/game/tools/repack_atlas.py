# Phone memory (12-23 fixes round): repack a piece atlas tight. Each picture's rect (plus a border copied from the old
# atlas, so the filtered edges and small mip levels see the same pixels) moves to a shelf-packed spot in a shorter
# atlas of the same width; the json's rects and atlas size are rewritten. Pictures stay pixel-identical.
# python3 tools/repack_atlas.py <pieces.json> <atlas name> [border px] [dir of the engine's processed pictures]
# Pass the processed pictures (Godot's import already bled colour into see-through texels: fix_alpha_border) and turn
# fix_alpha_border off for the new files, so what the GPU samples stays the same.
import sys, json
from PIL import Image
jf, at = sys.argv[1], sys.argv[2]
B = int(sys.argv[3]) if len(sys.argv) > 3 else 4
d = json.load(open(jf))
a = d['atlases'][at]
W, H = a['size']
res = lambda p: p.replace('res://', '')
import os
src = sys.argv[4] if len(sys.argv) > 4 else ''
src_of = lambda p: os.path.join(src, os.path.basename(res(p))) if src else res(p)
col, nh = Image.open(src_of(a['col'])).convert('RGBA'), Image.open(src_of(a['nh'])).convert('RGBA')
assert col.size == (W, H) and nh.size == (W, H), (col.size, nh.size, W, H)
items = [(n, p) for n, p in d['pieces'].items() if p.get('atlas') == at]
# identical rects (shared pictures) are packed once
uniq = {}
for n, p in items:
    uniq.setdefault(tuple(p['rect']), []).append(n)
rects = sorted(uniq, key=lambda r: (-(r[3] + 2 * B), -(r[2])))
x = y = sh = 0
place = {}
for r in rects:
    w, h = r[2] + 2 * B, r[3] + 2 * B
    if x + w > W:
        x, y, sh = 0, y + sh, 0
    place[r] = (x, y)
    x += w
    sh = max(sh, h)
NH = (y + sh + 7) // 8 * 8
if NH >= H:
    print(at, 'no gain', NH, H); sys.exit(0)
ncol = Image.new('RGBA', (W, NH), (0, 0, 0, 0))
nnh = Image.new('RGBA', (W, NH), (0, 0, 0, 0))
for r, (px, py) in place.items():
    box = (r[0] - B, r[1] - B, r[0] + r[2] + B, r[1] + r[3] + B)
    # clip the border to the old atlas (pictures at its edge)
    cb = (max(box[0], 0), max(box[1], 0), min(box[2], W), min(box[3], H))
    dx, dy = px + (cb[0] - box[0]), py + (cb[1] - box[1])
    ncol.paste(col.crop(cb), (dx, dy))
    nnh.paste(nh.crop(cb), (dx, dy))
    for n in uniq[r]:
        d['pieces'][n]['rect'] = [px + B, py + B, r[2], r[3]]
ncol.save(res(a['col'])); nnh.save(res(a['nh']))
if src:
    for p in (a['col'], a['nh']):
        f = res(p) + '.import'
        open(f, 'w').write(open(f).read().replace('process/fix_alpha_border=true', 'process/fix_alpha_border=false'))
a['size'] = [W, NH]
json.dump(d, open(jf, 'w'), indent=1)
print(at, W, H, '->', W, NH, 'saved %.1f MB' % ((H - NH) * W * 4 * 2 / 1048576))
