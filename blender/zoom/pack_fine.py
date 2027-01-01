"""A place's pictures three times finer, for the close view (godot-game/game/pixel/zoom_detail.gd, ZoomDetail).

Grigor 12-31: "when you zoomed out, it's a lower detail so you can see more and it doesn't impact performance so much, but
when you zoom in, you see more details" ... "a logic for the whole game in general".

A place uses a few dozen pictures out of atlases that hold hundreds. So the fine ones are not whole atlases again: each used
picture is cut into tiles of 8 x 8 coarse dots and the tiles that hold paint are packed into ONE page. Where each tile went is
written at the top of the page itself, one flat 4 x 4 block a tile (the drawing has no room for another picture to read: 16 is
all a phone gives it). Any place, any mix of atlases, one picture in video memory.

  1  what stands there     godot ... tools/zoom_list.gd -- at=x,z box=x0,z0,x1,z1 out=list.json
  2  draw it finer         blender/pixel_town/close.py <cells> name,name...      (the town kit's things; the Gemini sheets
                           are finer than what the game cut from them, so those are only cut again, here)
  3  pack                  python3 blender/zoom/pack_fine.py list.json <cells> <gemini sheets> <out> <place> [atlas,atlas...]
  4  for the phone         godot ... tools/pack_zoom.gd -- in=<out>              (ETC2, a quarter of the memory)

The fine picture keeps the coarse one's colours and light: whatever is broader than a hand's width is taken from the coarse
picture, only what is finer comes from the new one. So nothing changes shade as it comes in.
"""
import importlib.util
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "../../godot-game/game"))
K, T = 3, 8                  # how much finer; coarse dots in a tile's side
F = K * T
COLS = 170                   # tiles across the page (4080 dots)
BROAD = 2.0                  # coarse dots: broader than this the coarse picture's colour holds
LIBS = ["pixel/atlas/pieces.json", "pixel/town/town_pieces.json", "pixel/looks/looks.json", "pixel/caves/caves.json", "pixel/lands/lands.json", "pixel/extras/extras.json", "pixel/atlas/blender_pieces.json", "pixel/atlas/trees_pieces.json", "pixel/snow/snow_pieces.json", "pixel/camp/camp_pieces.json", "pixel/ships/brask_pieces.json", "pixel/ships/mule_pieces.json"]


def library():
    p, a = {}, {}
    for f in LIBS:
        f = os.path.join(GAME, f)
        if os.path.exists(f):
            d = json.load(open(f))
            p.update(d["pieces"])
            a.update(d["atlases"])
    return p, a


_sheets = {}


def gemini(d, folder):
    """the same cut out of the same sheet, at a third of the size a dot"""
    if "P" not in _sheets:
        s = importlib.util.spec_from_file_location("pixel_pieces", os.path.join(GAME, "tools/pixel_pieces.py"))
        P = importlib.util.module_from_spec(s)
        s.loader.exec_module(P)
        P.quantize = lambda c, am, n: c
        _sheets["P"] = P
    P = _sheets["P"]
    sheet, i = d["source"][7:].split("#")
    rows, cols, specs = P.SHEETS[sheet]
    if sheet not in _sheets:
        _sheets[sheet] = P.cut(np.asarray(Image.open(os.path.join(folder, sheet)).convert("RGB")).astype(np.float32), rows, cols)
    P._mpp[0] = d["m_per_px"] / K
    P._own[0] = sheet in P.SHEET_OWN_COLOUR
    rgb, m = _sheets[sheet][int(i)]
    col, _, meta = P.build_piece(rgb.copy(), m.copy(), specs[int(i)])
    return col, meta["anchor"]


def soft(rgb, on, s):
    w = ndimage.gaussian_filter(on.astype(np.float32), s)
    return np.dstack([ndimage.gaussian_filter(rgb[..., k] * on, s) for k in range(3)]) / np.maximum(w, 1e-3)[..., None], w


def match(fine, coarse):
    """fine on the coarse picture's grid, with the coarse picture's broad colours"""
    h, w = coarse.shape[:2]
    fo, co = fine[..., 3] > 127, coarse[..., 3] > 127
    n = fo.reshape(h, K, w, K).sum(axis=(1, 3))
    down = (fine[..., :3].astype(np.float32) * fo[..., None]).reshape(h, K, w, K, 3).sum(axis=(1, 3)) / np.maximum(n, 1)[..., None]
    both = co & (n > 4)
    a, wa = soft(coarse[..., :3].astype(np.float32), both, BROAD)
    b, _ = soft(down, both, BROAD)
    d = np.clip((a - b) * np.clip(wa * 4, 0, 1)[..., None], -70, 70)
    d = np.dstack([ndimage.zoom(d[..., k], K, order=1, grid_mode=True, mode="nearest") for k in range(3)])
    out = fine.copy()
    out[..., :3] = np.clip(fine[..., :3] + d + .5, 0, 255)
    return out, float(np.abs(a - b)[both].mean()) if both.any() else 0.0


def lay(pic, anchor, coarse, ca):
    """the fine picture on the coarse one's rectangle, three times larger: the two ground points on one another, then
    nudged by a dot or two to where the outlines agree best"""
    h, w = coarse.shape[0] * K, coarse.shape[1] * K
    co = (coarse[..., 3] > 127).repeat(K, 0).repeat(K, 1)
    ox, oy = int(round(ca[0] * K - anchor[0])), int(round(ca[1] * K - anchor[1]))

    def put(dx, dy):
        out = np.zeros((h, w, 4), np.uint8)
        x, y = ox + dx, oy + dy
        x0, y0, x1, y1 = max(0, x), max(0, y), min(w, x + pic.shape[1]), min(h, y + pic.shape[0])
        if x1 > x0 and y1 > y0:
            out[y0:y1, x0:x1] = pic[y0 - y:y1 - y, x0 - x:x1 - x]
        return out
    best = None
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            o = put(dx, dy)
            f = o[..., 3] > 127
            s = (f & co).sum() / max((f | co).sum(), 1) - 0.0005 * (abs(dx) + abs(dy))
            if best is None or s > best[0]:
                best = (s, dx, dy, o)
    return best[3], best[0], best[1:3]


def bleed(im, steps=6):
    on = im[..., 3] > 127
    rgb, full = im[..., :3].astype(np.float32), on.copy()
    for _ in range(steps):
        s, k = np.zeros_like(rgb), np.zeros(on.shape, np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            m = np.roll(full, (dy, dx), (0, 1))
            s += np.roll(rgb, (dy, dx), (0, 1)) * m[..., None]
            k += m
        new = ~full & (k > 0)
        rgb[new] = s[new] / k[new][:, None]
        full |= new
    out = im.copy()
    out[..., :3] = rgb + .5
    return out


def main():
    listed, cells, sheets, out, place = sys.argv[1:6]
    only = sys.argv[6].split(",") if len(sys.argv) > 6 else None
    want = json.load(open(listed))
    pieces, atlases = library()
    os.makedirs(out, exist_ok=True)
    tiles, maps, poor = [], {}, []
    for at in sorted(want):
        if at not in atlases or only and at not in only:
            continue
        A = np.array(Image.open(os.path.join(GAME, atlases[at]["col"][6:])).convert("RGBA"))
        big = A.repeat(K, 0).repeat(K, 1)            # (a neighbour in the same tile that is not drawn finer stays as it is)
        need = np.zeros((-(-A.shape[0] // T), -(-A.shape[1] // T)), bool)
        done = 0
        for n in sorted(want[at]):
            d = pieces[n]
            x, y, w, h = d["rect"]
            coarse = A[y:y + h, x:x + w]
            f = os.path.join(cells, n + ".npz")
            if str(d.get("source", "")).startswith("gemini:"):
                pic, anchor = gemini(d, sheets)
            elif os.path.exists(f):
                z = np.load(f)
                pic, anchor = z["col"], z["anchor"]
            else:
                poor.append(n + " (not drawn)")
                continue
            pic, iou, by = lay(pic, anchor, coarse, d["anchor"])
            pic, off = match(pic, coarse)
            if iou < .8 or off > 14:
                poor.append("%s (outline %.2f, colour off %.0f, moved %s)" % (n, iou, off, by))
            pic = bleed(pic)
            big[y * K:(y + h) * K, x * K:(x + w) * K] = pic
            on = np.zeros(A.shape[:2], bool)
            on[y:y + h, x:x + w] = (coarse[..., 3] > 127) | (pic[..., 3].reshape(h, K, w, K).max(axis=(1, 3)) > 127)
            ys, xs = np.nonzero(on)
            need[ys // T, xs // T] = True
            done += 1
        if not done:
            continue
        ys, xs = np.nonzero(need)
        pad = np.zeros((need.shape[0] * F, need.shape[1] * F, 4), np.uint8)
        pad[:big.shape[0], :big.shape[1]] = big
        at_i = {}
        for ty, tx in zip(ys, xs):
            at_i[ty, tx] = len(tiles)
            tiles.append(pad[ty * F:(ty + 1) * F, tx * F:(tx + 1) * F])
        maps[at] = (at_i, (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
        print("%-10s %3d pictures, %d tiles" % (at, done, need.sum()))
    # the maps side by side along the top, tallest first
    bx = by = high = 0
    where = {}
    for at, (_, c) in sorted(maps.items(), key=lambda q: q[1][1][1] - q[1][1][3]):
        w, h = c[2] - c[0], c[3] - c[1]
        if bx + w > COLS * F // 4:
            bx, by, high = 0, by + high, 0
        where[at] = (bx, by)
        bx, high = bx + w, max(high, h)
    head = -(-(by + high) * 4 // F)                      # rows of tiles the maps take
    rows = head + -(-len(tiles) // COLS)
    assert rows <= 170, "the page is full: split the place in two"          # (4096 dots, what every phone takes)
    page = np.zeros((rows * F, COLS * F, 4), np.uint8)
    for i, t in enumerate(tiles):
        y, x = (head + i // COLS) * F, i % COLS * F
        page[y:y + F, x:x + F] = t
    book = json.load(open(os.path.join(GAME, "pixel/zoom/zoom.json")))
    e = book["places"][place]
    e["atlases"] = {}
    for at, (at_i, c) in maps.items():
        ox, oy = where[at]
        m = np.full((c[3] - c[1], c[2] - c[0], 4), 255, np.uint8)      # 15 in every channel: nothing finer here
        for (ty, tx), i in at_i.items():
            X, Y = i % COLS, head + i // COLS
            m[ty - c[1], tx - c[0]] = np.array([X % 16, X // 16, Y % 16, Y // 16]) * 17
        page[oy * 4:(oy + m.shape[0]) * 4, ox * 4:(ox + m.shape[1]) * 4] = m.repeat(4, 0).repeat(4, 1)
        e["atlases"][at] = {"box": list(c), "map": [ox - c[0], oy - c[1]]}
    e["head"] = head * F
    json.dump(book, open(os.path.join(GAME, "pixel/zoom/zoom.json"), "w"), indent=1)
    Image.fromarray(page).save(os.path.join(out, place + "_page.png"))
    print("PAGE", page.shape[1], "x", page.shape[0], "%.1f MB held" % (page.shape[0] * page.shape[1] / 1048576))
    print("LOOK AT:", *poor, sep="\n  ")


if __name__ == "__main__":
    main()
