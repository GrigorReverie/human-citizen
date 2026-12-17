#!/usr/bin/env python3
"""Cut the painted interior-kit pieces (library/items/brask-interior-kit) down for the game: crop to the picture, shrink to PPM px per metre,
write props/<id>.png + props/props.json {id: {w, h (px), ox, oy (px of the object's floor centre in the cropped picture), ppm, low (px below the origin of the lowest solid pixel)}}.
The kit renders put the object's floor centre at pixel (800, 800) of a 1600 px wide frame, at the game's own camera (45 deg corner, 35 deg down).
usage: make_props.py <kit dir> <out dir> id id id ...
"""
import json, sys
import numpy as np
from PIL import Image

PPM = 90.0
kit, out, ids = sys.argv[1], sys.argv[2], sys.argv[3:]
meta = {}
for f in ("parts.json", "parts-2.json"):
    try:
        meta.update(json.load(open(f"{kit}/{f}")))
    except Exception:
        pass
res = {}
for i in ids:
    m = meta[i]
    ppm = m["px_per_m"]
    im = Image.open(f"{kit}/{m['file']}").convert("RGBA")
    a = np.array(im)[..., 3]
    ys, xs = np.nonzero(a > 6)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    solid = np.nonzero(a > 150)
    low = (solid[0].max() - 800) / ppm
    im = im.crop((x0, y0, x1, y1))
    k = PPM / ppm
    w, h = max(1, round((x1 - x0) * k)), max(1, round((y1 - y0) * k))
    im = im.resize((w, h), Image.LANCZOS)
    im.save(f"{out}/{i}.png", optimize=True)
    res[i] = {"w": w, "h": h, "ox": round((800 - x0) * k, 2), "oy": round((800 - y0) * k, 2), "ppm": PPM, "low": round(float(low), 3)}
    print(i, res[i])
json.dump(res, open(f"{out}/props.json", "w"), indent=1)
