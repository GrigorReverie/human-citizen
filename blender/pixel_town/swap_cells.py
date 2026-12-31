"""Put re-made pieces back into the packed town pictures without packing everything again (the sheet keeps its size).
  python3 swap_cells.py <pixel/town folder> <cells dir>
A piece that got bigger moves to the first clear spot; its record keeps everything but rect, anchor, size and height."""
import json, os, sys
import numpy as np
from PIL import Image

out, cells = sys.argv[1:3]
MPP, PAD = 0.06, 2
lib = json.load(open(os.path.join(out, "town_pieces.json")))
img = {}


def sheet(a, k):
    f = os.path.join(out, os.path.basename(lib["atlases"][a][k]))
    if f not in img:
        img[f] = np.array(Image.open(f).convert("RGBA"))
    return img[f]


for f in sorted(x for x in os.listdir(cells) if x.endswith(".npz")):
    z = np.load(os.path.join(cells, f))
    m = json.loads(bytes(z["meta"]).decode())
    col, nh = z["col"], z["nh"]
    if nh.shape[2] == 3:
        nh = np.dstack([nh, np.full(nh.shape[:2], 255, np.uint8)])
    p = lib["pieces"][m["name"]]
    C, N = sheet(p["atlas"], "col"), sheet(p["atlas"], "nh")
    h, w = col.shape[:2]
    x, y, w0, h0 = p["rect"]
    blank = N[0, 0].copy() if C[0, 0, 3] == 0 else np.array([0, 0, 0, 255], np.uint8)
    C[y:y + h0, x:x + w0] = 0
    N[y:y + h0, x:x + w0] = blank
    if w > w0 or h > h0:
        used = np.zeros(C.shape[:2], np.int32)
        for i, q in lib["pieces"].items():
            if q["atlas"] == p["atlas"] and i != m["name"]:
                a, b, c, d = q["rect"]
                used[max(0, b - PAD):b + d + PAD, max(0, a - PAD):a + c + PAD] = 1
        s = np.pad(used.cumsum(0).cumsum(1), ((1, 0), (1, 0)))
        free = np.argwhere(s[h:, w:] - s[:-h, w:] - s[h:, :-w] + s[:-h, :-w] == 0)
        assert len(free), "no clear spot for " + m["name"]
        y, x = (int(v) for v in free[0])
    # colour runs out under the clear edge as in the packed sheets (no bright rims)
    c2, a = col.copy(), col[..., 3] > 0
    for _ in range(3):
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            r, ra = np.roll(c2, (dy, dx), (0, 1)), np.roll(a, (dy, dx), (0, 1))
            t = ra & ~a
            c2[t, :3] = r[t, :3]
            a = a | t
    c2[..., 3] = col[..., 3]
    C[y:y + h, x:x + w], N[y:y + h, x:x + w] = c2, nh
    p.update(rect=[x, y, w, h], anchor=[round(float(v), 1) for v in m["anchor"]], size_m=[round(w * MPP, 2), round(h * MPP, 2)],
             real_height_m=round(m["h"], 2), footprint_r=m["r"])
    if z["top"].size:
        Image.fromarray(z["top"]).save(os.path.join(out, "top", m["name"] + "_hb.png"))
    print(m["name"], p["rect"])
for f, a in img.items():
    Image.fromarray(a).save(f, optimize=True)
json.dump(lib, open(os.path.join(out, "town_pieces.json"), "w"), indent=1)
