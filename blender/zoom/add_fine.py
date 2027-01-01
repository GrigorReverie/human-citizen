"""Put a few newly drawn fine pictures into a place's page without the cells of everything else (pack_fine.py makes a page whole).
  python3 blender/zoom/add_fine.py <page.png as it is now> <place> <cells dir> <out dir> [old atlas folder]
Every piece that has a <name>.npz in the cells dir is laid in again, every other tile is carried over from the page. The old
atlas folder (default: the game's own) is only needed when nothing changed there. Then tools/pack_zoom.gd as always. Keep the
page.png (in /mnt/project-files/.../library/halden-rich): the .res of the game is squeezed and can't be taken apart again."""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pack_fine as P  # noqa: E402

K, T, F, COLS = P.K, P.T, P.F, P.COLS
page_f, place, cells, out = sys.argv[1:5]
page = np.array(Image.open(page_f).convert("RGBA"))
zf = os.path.join(P.GAME, "pixel/zoom/zoom.json")
book = json.load(open(zf))
e = book["places"][place]
pieces, atlases = P.library()
tiles = {}                                   # atlas -> {(ty, tx): tile}
for at, m in e["atlases"].items():
    x0, y0, x1, y1 = m["box"]
    tiles[at] = {}
    for ty in range(y0, y1):
        for tx in range(x0, x1):
            q = page[(ty + m["map"][1]) * 4 + 1, (tx + m["map"][0]) * 4 + 1] // 17
            if q[1] == 15:
                continue
            X, Y = int(q[0]) + int(q[1]) * 16, int(q[2]) + int(q[3]) * 16
            tiles[at][ty, tx] = page[Y * F:(Y + 1) * F, X * F:(X + 1) * F]
print("carried over", {a: len(t) for a, t in tiles.items()})
new = [f[:-4] for f in sorted(os.listdir(cells)) if f.endswith(".npz") and f[:-4] in pieces]
for at in sorted({pieces[n]["atlas"] for n in new}):
    A = np.array(Image.open(os.path.join(P.GAME, atlases[at]["col"][6:])).convert("RGBA"))
    H, W = -(-A.shape[0] // T) * T, -(-A.shape[1] // T) * T
    A = np.pad(A, ((0, H - A.shape[0]), (0, W - A.shape[1]), (0, 0)))
    big = A.repeat(K, 0).repeat(K, 1)
    for (ty, tx), t in tiles.setdefault(at, {}).items():
        big[ty * F:(ty + 1) * F, tx * F:(tx + 1) * F] = t
    for n in [n for n in new if pieces[n]["atlas"] == at]:
        d = pieces[n]
        x, y, w, h = d["rect"]
        coarse = A[y:y + h, x:x + w]
        z = np.load(os.path.join(cells, n + ".npz"))
        pic, iou, by = P.lay(z["col"], z["anchor"], coarse, d["anchor"])
        pic, off = P.match(pic, coarse)
        big[y * K:(y + h) * K, x * K:(x + w) * K] = P.bleed(pic)
        on = np.zeros(A.shape[:2], bool)
        on[y:y + h, x:x + w] = (coarse[..., 3] > 127) | (pic[..., 3].reshape(h, K, w, K).max(axis=(1, 3)) > 127)
        for ty, tx in zip(*(v // T for v in np.nonzero(on))):
            tiles[at].setdefault((int(ty), int(tx)), None)
        print("%-22s outline %.2f colour off %.0f moved %s" % (n, iou, off, by))
    for ty, tx in tiles[at]:
        tiles[at][ty, tx] = big[ty * F:(ty + 1) * F, tx * F:(tx + 1) * F]
# the page again (as pack_fine.main lays it)
bx = by = high = 0
where, box = {}, {}
for at, t in tiles.items():
    k = np.array(list(t))
    box[at] = (int(k[:, 1].min()), int(k[:, 0].min()), int(k[:, 1].max()) + 1, int(k[:, 0].max()) + 1)
for at, c in sorted(box.items(), key=lambda q: q[1][1] - q[1][3]):
    w, h = c[2] - c[0], c[3] - c[1]
    if bx + w > COLS * F // 4:
        bx, by, high = 0, by + high, 0
    where[at] = (bx, by)
    bx, high = bx + w, max(high, h)
head = -(-(by + high) * 4 // F)
n_all = sum(len(t) for t in tiles.values())
rows = head + -(-n_all // COLS)
assert rows <= 170, "the page is full"
new_page = np.zeros((rows * F, COLS * F, 4), np.uint8)
e["atlases"], i = {}, 0
for at in sorted(tiles):
    c, (ox, oy) = box[at], where[at]
    m = np.full((c[3] - c[1], c[2] - c[0], 4), 255, np.uint8)
    for ty, tx in sorted(tiles[at]):
        X, Y = i % COLS, head + i // COLS
        new_page[Y * F:(Y + 1) * F, X * F:(X + 1) * F] = tiles[at][ty, tx]
        m[ty - c[1], tx - c[0]] = np.array([X % 16, X // 16, Y % 16, Y // 16]) * 17
        i += 1
    new_page[oy * 4:(oy + m.shape[0]) * 4, ox * 4:(ox + m.shape[1]) * 4] = m.repeat(4, 0).repeat(4, 1)
    e["atlases"][at] = {"box": list(c), "map": [ox - c[0], oy - c[1]]}
e["head"] = head * F
json.dump(book, open(zf, "w"), indent=1)
os.makedirs(out, exist_ok=True)
Image.fromarray(new_page).save(os.path.join(out, place + "_page.png"))
print("PAGE", new_page.shape[1], "x", new_page.shape[0], "%.1f MB held" % (new_page.shape[0] * new_page.shape[1] / 1048576))
