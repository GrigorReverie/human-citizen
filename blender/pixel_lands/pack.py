"""Packs the drawn cells of lands.py into one atlas per land.
  python3 blender/pixel_lands/pack.py <cells dir> [out: godot-game/game/pixel/lands]"""
import json
import os
import sys

import numpy as np
import trunks
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "pixel_critters"))
sys.argv, ARGS = [sys.argv[0]], sys.argv[1:]
import critters as C  # noqa: E402
from lands import PIECES, LAYS  # noqa: E402

src = ARGS[0]
out = ARGS[1] if len(ARGS) > 1 else os.path.join(HERE, "..", "..", "godot-game", "game", "pixel", "lands")
os.makedirs(os.path.join(out, "top"), exist_ok=True)


def shelves(sizes, W):
    pos, x, y, h = {}, 2, 2, 0
    for n, w, hh in sorted(sizes, key=lambda q: -q[2]):
        if x + w + 2 > W:
            x, y, h = 2, y + h + 4, 0
        pos[n] = (x, y)
        x += w + 4
        h = max(h, hh)
    return pos, y + h + 2


lib = {"version": 1, "atlases": {}, "pieces": {}}
total = 0
for land in dict.fromkeys(p[0] for p in PIECES.values()):
    cells = {n: np.load(os.path.join(src, n + ".npz")) for n, p in PIECES.items() if p[0] == land}
    sizes = [(n, c["col"].shape[1], c["col"].shape[0]) for n, c in cells.items()]
    best = None
    for W in (128, 192, 256, 320, 384, 512, 640, 768):
        if W < max(s[1] for s in sizes) + 4:
            continue
        pos, H = shelves(sizes, W)
        H = (H + 3) // 4 * 4
        if best is None or W * H < best[0] * best[1]:
            best = (W, H, pos)
    W, H, pos = best
    col = np.zeros((H, W, 4), np.uint8)
    nh = np.zeros((H, W, 4), np.uint8)
    nh[..., 3] = 255
    atlas = "land_" + land
    # the pictures seen from straight above share one page: a square of woods is then one draw in the height buffer, not one a kind
    tops = {n: c["card"] for n, c in cells.items() if c["card"].shape[0]}
    best = None
    for tw in (128, 192, 256, 320, 384, 448, 512):
        if tw < max(t.shape[1] for t in tops.values()) + 4:
            continue
        tpos, th = shelves([(n, t.shape[1], t.shape[0]) for n, t in tops.items()], tw)
        th = (th + 3) // 4 * 4
        if best is None or tw * th < best[0] * best[1]:
            best = (tw, th, tpos)
    tw, th, tpos = best
    page = np.zeros((th, tw, 4), np.uint8)
    for n, c in cells.items():
        _, mpp, kind, sway, body, fr, top = PIECES[n]
        hh, ww = c["col"].shape[:2]
        x, y = pos[n]
        col[y:y + hh, x:x + ww] = c["col"]
        nh[y:y + hh, x:x + ww] = c["nh"]
        h = float(c["h"])
        e = {"kind": kind, "biomes": [land], "tech": "natural", "wear": "new",
             "mechanics": (["cover"] if body and body[2] > 0 else []) + (["sway"] if sway else []),
             "sway": sway, "size_m": [round(ww * mpp, 2), round(hh * mpp, 2)], "height_m": round(h, 2),
             "footprint_r": 0.0 if n in LAYS else fr, "tint_slots": [], "states": {}, "m_per_px": mpp,
             "anchor": [round(float(c["anchor"][0]), 1), round(float(c["anchor"][1]), 1)],
             "source": "blender/pixel_lands/lands.py", "atlas": atlas, "rect": [x, y, ww, hh]}
        e["body"] = list(body) if body else []          # what V3Props makes of it (rock, trunk, cactus, brush; [] = walked over)
        if body and body[0] == "brush" and h > 0.6:
            e["hide"] = round(min(0.65, 0.5 * h), 2)   # brush a crouched man can hide in
        if c["card"].shape[0]:
            tx, ty = tpos[n]
            t = c["card"]
            page[ty:ty + t.shape[0], tx:tx + t.shape[1]] = t
            s = round(float(c["card_m"]), 3)
            fixed = trunks.one_trunk(t, round(h, 2), s, n) if kind == "tree" else None      # (the trunk alone stands under its crown)
            page[ty:ty + t.shape[0], tx:tx + t.shape[1]] = t if fixed is None else fixed[0]
            e["top"] = {"img": "res://pixel/lands/top/%s_tops.png" % atlas, "rect": [tx, ty, t.shape[1], t.shape[0]], "range": round(h, 2), "size": [s, s]}
        lib["pieces"][n] = e
    col, nh = C._atlas_bleed()(col, nh)
    Image.fromarray(page).save(os.path.join(out, "top", atlas + "_tops.png"))
    total += page.size
    Image.fromarray(col).save(os.path.join(out, atlas + "_col.png"))
    Image.fromarray(nh).save(os.path.join(out, atlas + "_nh.png"))
    lib["atlases"][atlas] = {"col": "res://pixel/lands/%s_col.png" % atlas, "nh": "res://pixel/lands/%s_nh.png" % atlas, "size": [W, H], "pack": atlas}
    total += W * H * 8
    print(atlas, W, "x", H, "%.2f MB" % (W * H * 8 / 1e6))
with open(os.path.join(out, "lands.json"), "w") as fh:
    json.dump(lib, fh, indent=1)
print("all lands at once %.1f MB" % (total / 1e6))
