# the exported pieces -> what the game loads: thinned to what a 2 cm pixel can show, packed small
#   python pack.py outdir gamedir
import sys, os, json, zlib, numpy as np
from preview import load
src, dst = sys.argv[1:3]; os.makedirs(dst, exist_ok=True); info = {}
SKIP = ('body',)
def norm(a): return a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9)
# each piece twice: one for him near by, and a plain one (_far) for a crowd and the view zoomed out
for fn, far in [(f, k) for f in sorted(os.listdir(src)) for k in (False, True)]:
    if not fn.endswith('.json') or fn[:-5] in SKIP: continue
    n = fn[:-5]; V, N, C, A, P, BI, BW, T = load(src, n); m = json.load(open(src + '/' + fn))
    cell = np.full(len(V), .0150); cell[P[:, 0] == 1] = .0060; cell[(P[:, 0] == 8) | (P[:, 0] == 9)] = .0085
    if n == 'hair': cell[:] = .008
    if n in ('furhood', 'rainhood', 'helmet', 'goggles', 'scarf'): cell[:] = .009
    if far: cell = cell * 2.1
    sg = (np.round(N * (.62 if far else 1.1)) + 1).astype(int); k = np.c_[np.floor(V / cell[:, None]).astype(int), sg, P.astype(int), (cell * 1e5).astype(int)]
    _, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.ravel(); M = inv.max() + 1; cnt = np.bincount(inv, minlength=M)[:, None]
    avg = lambda a: np.stack([np.bincount(inv, a[:, i], M) for i in range(a.shape[1])], 1) / cnt
    nv, nn, nc, na = avg(V), norm(avg(N)), avg(C.astype(float)), avg(A.astype(float)); first = np.full(M, -1); first[inv[::-1]] = np.arange(len(V))[::-1]; np_ = P[first]
    if n == 'duster':
        # the sleeves' hollows were baked too deep, and the hem faded to the colour of the sand it walks on
        arm = (np_[:, 0] >= 4) & (np_[:, 0] <= 7); nc[arm, 3] = 110 + nc[arm, 3] * .57
        k = np.clip((1.05 - nv[:, 1]) / .45, 0, 1)[:, None] * .72 * (nc[:, :1] > nc[:, 2:3] * .72); nc[:, :3] = nc[:, :3] * (1 - k) + np.clip(np.array([51, 72.7, 85.4]) * (nc[:, :3].mean(1, keepdims=True) / 97), 0, 255) * k
    full = np.zeros((M, 110)); 
    for i in range(4): np.add.at(full, (inv, BI[:, i]), BW[:, i])
    top = np.argsort(-full, 1)[:, :4]; w = np.take_along_axis(full, top, 1); w /= w.sum(1, keepdims=True)
    t = inv[T]; t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]; t = np.unique(np.sort(t, 1) * 0 + t, axis=0)
    used = np.unique(t); re = np.full(M, -1); re[used] = np.arange(len(used)); t = re[t]; nv, nn, nc, na, np_, top, w = (x[used] for x in (nv, nn, nc, na, np_, top, w))
    # (bytes would be enough for the colours, but OpenGL in Godot 4.7.1 reads only the first of four: as numbers, rounded so they pack small)
    q = lambda a, k: (np.round(a * k) / k).astype('<f4')
    col = q(np.c_[nc / 255], 255); ab = q(np.c_[na[:, :3] / 255, (np_[:, :1] * 16 + np_[:, 1:2]) / 255], 255); w = q(w, 128); w[:, 0] += 1 - w.sum(1)
    top[w < .004] = 0
    blob = b''.join(x.T.tobytes() if 0 else x.tobytes() for x in (q(nv, 2048), q(nn, 64), col, ab, top.astype('<i4'), w.astype('<f4'), t.astype('<i4')))
    m['bytes'] = len(blob); blob = zlib.compress(blob, 9)
    open(dst + '/' + n + ('_far' if far else '') + '.bin', 'wb').write(blob)
    if far: info[n]['far'] = [len(nv), m['bytes']]
    else: m.update(verts=len(nv), tris=len(t)); info[n] = m
    print(n, far, len(V), '->', len(nv), len(t), len(blob) // 1024, 'KB')
b = json.load(open(src + '/body.json')); b['pieces'] = info; P_ = (np.round(np.fromfile(src + '/poses.bin', '<f4') * 4096) / 4096).astype('<f4').tobytes(); b['pose_bytes'] = len(P_); open(dst + '/poses.bin', 'wb').write(zlib.compress(P_, 9))

json.dump(b, open(dst + '/body.json', 'w'), separators=(',', ':'))
