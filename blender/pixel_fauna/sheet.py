"""python sheet.py out.png kind [kind ...]  a quick look: every move, three headings, big pixels (mpp=, rows=)"""
import sys
import time

import numpy as np
from PIL import Image

from body import look
from kinds import KINDS


def strip(kind, mpp, rows, moves=None):
    a = KINDS[kind]["make"]()
    lines = []
    for row in rows:
        cells = []
        for mv, n, *_ in a.moves:
            if moves and mv not in moves:
                continue
            b = a.build(mv)
            for f in range(0, n, max(1, n // 4) if mv != "swim" else 2):
                V, N = b.posed(a.pose(mv, f, n))
                col, nrm, on, x0, y0 = look(V, N, b.C, b.F, row, mpp, cut=getattr(a, "cut", -1e9))
                nz = np.sqrt(np.clip(1 - (nrm ** 2).sum(-1), 0, 1))
                l = np.clip(nrm[..., 0] * -0.45 + nrm[..., 1] * 0.55 + nz * 0.70, 0, 1)
                c = col * (0.45 + 0.75 * l)[..., None]
                im = np.zeros(on.shape + (4,), np.uint8)
                im[..., :3] = np.clip(c * 255, 0, 255)
                im[..., 3] = on * 255
                cells.append((im, x0, y0))
        lines.append(cells)
    return a, lines


if __name__ == "__main__":
    out = sys.argv[1]
    o = dict(q.split("=") for q in sys.argv[2:] if "=" in q)
    ks = [q for q in sys.argv[2:] if "=" not in q]
    pics = []
    for k in ks:
        t = time.time()
        rows = [int(r) for r in o.get("rows", "2,1,7,4").split(",")]
        mpp = float(o.get("mpp", "0.025"))
        a, lines = strip(k, mpp, rows, o["moves"].split(",") if "moves" in o else None)
        w = max(max(c[0].shape[1] for c in l) for l in lines) + 2
        up = [max(c[0].shape[0] - c[2] for c in l) for l in lines]
        dn = [max(c[2] for c in l) for l in lines]
        H = int(sum(up) + sum(dn) + 4 * len(lines))
        im = Image.new("RGB", (w * len(lines[0]), H), (176, 150, 118))
        y = 0
        for l, u, d in zip(lines, up, dn):
            for i, (c, x0, y0) in enumerate(l):
                q = Image.fromarray(c)
                im.paste(q, (i * w + (w - c.shape[1]) // 2, int(y + u - (c.shape[0] - y0))), q)
            y += u + d + 4
        pics.append(im)
        print(k, "%.1fs" % (time.time() - t), im.size, len(a.build(a.moves[0][0]).V))
    s = int(o.get("x", "2"))
    W = max(p.size[0] for p in pics)
    im = Image.new("RGB", (W, sum(p.size[1] for p in pics)), (176, 150, 118))
    y = 0
    for p in pics:
        im.paste(p, (0, y))
        y += p.size[1]
    im.resize((im.size[0] * s, im.size[1] * s), 0).save(out)
