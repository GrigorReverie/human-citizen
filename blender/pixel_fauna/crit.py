"""python crit.py out.png kind ...  one big cell of each move, three headings a kind, side by side"""
import sys
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sheet import KINDS, look
import numpy as np
S = int(next((q[2:] for q in sys.argv if q.startswith("x=")), 3))
PX = int(next((q[3:] for q in sys.argv if q.startswith("px=")), 80))
def one(k):
    a = KINDS[k]["make"](); b0 = a.build(a.moves[0][0]); L = np.ptp(b0.V, axis=0).max(); mpp = L / PX
    cells = []
    for mv, n, *_ in a.moves:
        fs = [0] if mv in ("idle", "lie", "eat", "glide", "sit", "warn") else [0, n // 2] if mv != "swim" else [2, 5, 7, 9, 12]
        for f in fs:
            for row in ((2, 1) if mv != "idle" else (2, 1, 0, 3, 4)):
                b = a.build(mv); V, N = b.posed(a.pose(mv, f, n))
                col, nrm, on, x0, y0 = look(V, N, b.C, b.F, row, mpp, cut=getattr(a, "cut", -1e9))
                nz = np.sqrt(np.clip(1 - (nrm ** 2).sum(-1), 0, 1))
                l = np.clip(nrm[..., 0] * -0.45 + nrm[..., 1] * 0.55 + nz * 0.70, 0, 1)
                im = np.zeros(on.shape + (4,), np.uint8); im[..., :3] = np.clip(col * (0.45 + 0.75 * l)[..., None] * 255, 0, 255); im[..., 3] = on * 255
                cells.append(Image.fromarray(im))
    h = max(c.size[1] for c in cells); w = sum(c.size[0] + 3 for c in cells)
    im = Image.new("RGB", (w, h + 3), (176, 150, 118)); x = 0
    for c in cells: im.paste(c, (x, h - c.size[1]), c); x += c.size[0] + 3
    return im
if __name__ == "__main__":
    ks = [q for q in sys.argv[2:] if "=" not in q]
    with ProcessPoolExecutor(3) as ex: P = list(ex.map(one, ks))
    W = max(p.size[0] for p in P); im = Image.new("RGB", (W, sum(p.size[1] for p in P)), (176, 150, 118)); y = 0
    for p in P: im.paste(p, (0, y)); y += p.size[1]
    im.resize((im.size[0] * S, im.size[1] * S), 0).save(sys.argv[1])
