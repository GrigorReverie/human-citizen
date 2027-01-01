"""python make.py [kind ...]   draws every picture of every animal: <game>/pixel/fauna/<kind>.bin (from afar), <kind>_fine.bin
(close by) and <kind>.json. A picture is two bytes a pixel, packed with zlib: R = number in the palette (0 = nothing there),
G = which way the surface looks (4 bits across, 4 bits up). The palette is a row of 64 RGBA in the json; alpha under 1 = glows."""
import json
import os
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

from body import look
from kinds import KINDS, hexc

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot-game/game/pixel/fauna")
ROWS = 5           # 0 at you, 1, 2 to the left, 3, 4 away; the other three are these turned over


def shelf(sizes):
    """places boxes on shelves; returns (width, height, [(x, y)])"""
    best = None
    for W in (128, 192, 256, 384, 512, 768, 1024, 1536, 2048):
        if max(s[0] for s in sizes) + 2 > W:
            continue
        order = sorted(range(len(sizes)), key=lambda i: (-sizes[i][1], -sizes[i][0]))
        x = y = h = 0
        at = [None] * len(sizes)
        for i in order:
            w, hh = sizes[i][0] + 1, sizes[i][1] + 1
            if x + w > W:
                x, y, h = 0, y + h, 0
            at[i] = (x, y)
            x += w
            h = max(h, hh)
        H = y + h
        if H > 2048:
            continue
        score = W * H * (1.0 + 0.02 * abs(np.log2(W / H)))
        if best is None or score < best[0]:
            best = (score, W, H, at)
    return best[1:]


def draw(kind):
    spec = KINDS[kind]
    a = spec["make"]()
    b0 = a.build(a.moves[0][0])
    L = float(np.ptp(b0.V, axis=0).max())
    base = float(np.clip(L / 46.0, 0.022, 0.060 if kind != "deepback" else 0.12))
    fine = float(np.clip(L / 112.0, 0.007, 0.034 if kind != "deepback" else 0.07))
    out = {"kind": kind, "len": round(L, 3), "tall": round(float(b0.V[:, 2].max()), 3), "wide": round(float(np.ptp(b0.V[:, 1])), 3), "cycle": {k: round(float(v), 3) for k, v in a.cycle.items()},
           "moves": {mv: {"n": n, "fps": fps, "how": how} for mv, n, fps, how in a.moves}}
    pal = None
    for name, mpp in (("fine", fine), ("base", base)):
        cells = []
        for mv, n, *_ in a.moves:
            b = a.build(mv)
            for row in range(ROWS):
                for f in range(n):
                    V, N = b.posed(a.pose(mv, f, n))
                    col, nrm, on, x0, y0 = look(V, N, b.C, b.F, row, mpp, cut=getattr(a, "cut", -1e9))
                    if not on.any():
                        on = on.copy()
                        on[:1, :1] = True
                    ys, xs = np.where(on)
                    t, d, l, r = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
                    h = on.shape[0]
                    cells.append((col[t:d, l:r], nrm[t:d, l:r], on[t:d, l:r], float(x0 - l), float(y0 - (h - d))))
        if pal is None:
            px = np.concatenate([c[0][c[2]] for c in cells[:: max(1, len(cells) // 60)]])
            g = px.mean(1, keepdims=True)
            px = np.clip(g + (px - g) * 0.86, 0, 1)
            im = Image.fromarray((px.reshape(-1, 1, 3) * 255).astype(np.uint8))
            q = im.quantize(63, method=Image.Quantize.MEDIANCUT, kmeans=3)
            pal = np.array(q.getpalette()[:63 * 3], np.float32).reshape(-1, 3) / 255
            alpha = np.ones(len(pal))
            if "glow" in spec:
                gc = hexc(spec["glow"])
                alpha = np.clip(np.linalg.norm(pal - gc, axis=1) / 0.45, 0, 1)
            out["pal"] = [[round(float(v), 4) for v in (*p, al)] for p, al in zip(pal, alpha)]
        W, H, at = shelf([(c[2].shape[1], c[2].shape[0]) for c in cells])
        sheet = np.zeros((H, W, 2), np.uint8)
        fr = []
        for (col, nrm, on, ax, ay), (x, y) in zip(cells, at):
            h, w = on.shape
            g = col.mean(-1, keepdims=True)
            c = np.clip(g + (col - g) * 0.86, 0, 1)[on]
            ix = np.argmin(((c[:, None, :] - pal[None]) ** 2).sum(-1), axis=1) + 1
            cell = np.zeros((h, w, 2), np.uint8)
            cell[on, 0] = ix
            e = np.clip(np.round((nrm * 0.5 + 0.5) * 15), 0, 15).astype(np.uint8)
            cell[on, 1] = (e[..., 0] * 16 + e[..., 1])[on]
            sheet[y:y + h, x:x + w] = cell
            fr += [x, y, w, h, round(ax, 1), round(ay, 1)]
        raw = sheet.tobytes()
        z = zlib.compress(raw, 9)
        open(os.path.join(OUT, kind + ("_fine" if name == "fine" else "") + ".bin"), "wb").write(z)
        out[name] = {"mpp": round(mpp, 5), "w": W, "h": H, "cells": fr}
        out[name + "_kb"] = (len(raw) // 1024, len(z) // 1024)
    line = "%-12s %.2f m  afar %s KB %s  close %s KB %s" % (kind, L, out["base_kb"], (out["base"]["w"], out["base"]["h"]), out["fine_kb"], (out["fine"]["w"], out["fine"]["h"]))
    del out["base_kb"], out["fine_kb"]
    json.dump(out, open(os.path.join(OUT, kind + ".json"), "w"), separators=(",", ":"))
    return line


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    ks = sys.argv[1:] or list(KINDS)
    with ProcessPoolExecutor(os.cpu_count()) as ex:
        for l in ex.map(draw, ks):
            print(l, flush=True)
