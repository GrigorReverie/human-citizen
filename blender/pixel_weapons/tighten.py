# Trims a look's holster layers (h_*): the holster is a small thing swinging about in a big empty cell, so every cell is
# cut down to the holster itself and its place in the old cell is kept in sprites.json ("at": x, y for each frame of each
# side, in sheet units). A third of the phone memory, the same picture. weapon_pack.py calls it; safe to run again.
#   python -I tighten.py <folder with the h_ sheets>
import sys, os, json, glob
import numpy as np
from PIL import Image


def tighten(d):
    book = json.load(open(d + '/sprites.json')); a0 = a1 = 0
    for mv, e in book.items():
        if not mv.startswith('h_') or 'at' in e: continue
        c = np.asarray(Image.open(f'{d}/{mv}_8_c.png').convert('RGBA')); nr = np.asarray(Image.open(f'{d}/{mv}_8_n.png').convert('RGB'))
        n = e['n']; cw, ch = c.shape[1]/n, c.shape[0]/8; k = e['cw']/cw; a0 += c.size
        yy, xx = np.nonzero(c[..., 3] > 0); own = np.floor((yy + 0.5)/ch).astype(int)*n + np.floor((xx + 0.5)/cw).astype(int)
        box = []
        for i in range(8*n):
            m = own == i
            if not m.any(): box.append(None); continue
            box.append([int(xx[m].min())//2*2, int(yy[m].min())//2*2, int(xx[m].max()) + 1, int(yy[m].max()) + 1])
        W = max(b[2] - b[0] for b in box if b) + 2; H = max(b[3] - b[1] for b in box if b) + 2; W += W % 2; H += H % 2
        C = np.zeros((H*8, W*n, 4), np.uint8); N = np.full((H*4, W*n//2, 3), 128, np.uint8); N[..., 2] = 255; at = []
        for i, b in enumerate(box):
            r, f = divmod(i, n)
            if b is None: at += [0, 0]; continue
            m = own == i; x, y = xx[m], yy[m]
            C[r*H + y - b[1], f*W + x - b[0]] = c[y, x]
            s = nr[b[1]//2:b[1]//2 + H//2, b[0]//2:b[0]//2 + W//2]; N[r*H//2:r*H//2 + s.shape[0], f*W//2:f*W//2 + s.shape[1]] = s
            at += [round((b[0] - f*cw)*k, 2), round((b[1] - r*ch)*k, 2)]
        Image.fromarray(C, 'RGBA').save(f'{d}/{mv}_8_c.png', optimize=True); Image.fromarray(N, 'RGB').save(f'{d}/{mv}_8_n.png', optimize=True)
        e['cw'], e['ch'] = round(W*k, 3), round(H*k, 3); e['at'] = [int(v) if v == int(v) else v for v in at]; a1 += C.size
    json.dump(book, open(d + '/sprites.json', 'w'), separators=(',', ':'))
    if a1: print('TIGHT', os.path.basename(d.rstrip('/')), round(a1/a0, 2), flush=True)


if __name__ == '__main__':
    for d in sys.argv[1:]: tighten(d)
