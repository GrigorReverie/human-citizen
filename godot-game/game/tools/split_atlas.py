# Phone memory (12-24): move some pieces out of a big atlas into a small atlas of their own, then repack the big one
# without them. For a piece that sits far from the rest (the cave butte and its cutaway, 330 m from Halden), so the
# big atlas can be let go there and the small one is only held near it. Pictures stay pixel-identical (the town
# atlases are lossless with no mipmaps; a border of the old atlas is copied round each picture).
# python3 tools/split_atlas.py <pieces.json> <atlas> <new atlas> <piece id>... ; then tools/repack_atlas.py on <atlas>
import sys, json, os, re
from PIL import Image
jf, at, new = sys.argv[1], sys.argv[2], sys.argv[3]
ids = sys.argv[4:]
B = 4
d = json.load(open(jf))
a = d['atlases'][at]
res = lambda p: p.replace('res://', '')
col, nh = Image.open(res(a['col'])).convert('RGBA'), Image.open(res(a['nh'])).convert('RGBA')
W, H = a['size']
rects = []
for i in ids:
    r = tuple(d['pieces'][i]['rect'])
    if r not in rects:
        rects.append(r)
# a single shelf: these are a few big pictures
x = 0
place = {}
for r in rects:
    place[r] = (x, 0)
    x += r[2] + 2 * B
NW = (x + 7) // 8 * 8
NH = (max(r[3] for r in rects) + 2 * B + 7) // 8 * 8
ncol = Image.new('RGBA', (NW, NH), (0, 0, 0, 0))
nnh = Image.new('RGBA', (NW, NH), (0, 0, 0, 0))
for r, (px, py) in place.items():
    box = (r[0] - B, r[1] - B, r[0] + r[2] + B, r[1] + r[3] + B)
    cb = (max(box[0], 0), max(box[1], 0), min(box[2], W), min(box[3], H))
    dx, dy = px + (cb[0] - box[0]), py + (cb[1] - box[1])
    ncol.paste(col.crop(cb), (dx, dy))
    nnh.paste(nh.crop(cb), (dx, dy))
dirn = os.path.dirname(res(a['col']))
paths = {}
for kind, im, src in (('col', ncol, a['col']), ('nh', nnh, a['nh'])):
    p = os.path.join(dirn, '%s_%s.png' % (new, kind))
    im.save(p)
    # the import settings of the old atlas (lossless, no mipmaps, no alpha-border fix), a new uid is made on import
    s = open(res(src) + '.import').read()
    s = re.sub(r'uid="[^"]*"\n', '', s)
    s = re.sub(r'res://\.godot/imported/[^"]*\.ctex', 'res://.godot/imported/%s_%s.png-split.ctex' % (new, kind), s)
    s = s.replace(src, 'res://' + p)
    open(p + '.import', 'w').write(s)
    paths[kind] = 'res://' + p
d['atlases'][new] = {'col': paths['col'], 'nh': paths['nh'], 'size': [NW, NH]}
for i in ids:
    r = tuple(d['pieces'][i]['rect'])
    px, py = place[r]
    d['pieces'][i]['atlas'] = new
    d['pieces'][i]['rect'] = [px + B, py + B, r[2], r[3]]
json.dump(d, open(jf, 'w'), indent=1)
print(at, '->', new, ids, NW, NH)
