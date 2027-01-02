# quick look at exported pieces without the game:  python preview.py outdir file.png a,b,c   (front, back; rest pose)
import sys, json, numpy as np
from PIL import Image
def load(d, n):
    m = json.load(open('%s/%s.json' % (d, n))); v, t = m['verts'], m['tris']; f = open('%s/%s.bin' % (d, n), 'rb').read(); o = 0; R = []
    for c, ty in ((3, '<f4'), (3, '<f4'), (4, 'u1'), (4, 'u1'), (2, '<f4'), (4, '<i4'), (4, '<f4')):
        k = v * c * np.dtype(ty).itemsize; R.append(np.frombuffer(f, ty, v * c, o).reshape(v, c)); o += k
    return R + [np.frombuffer(f, '<i4', t * 3, o).reshape(t, 3)]
def shot(d, names, yaw, S=420, H=640):
    zb = np.full((H, S), -9.); im = np.zeros((H, S, 3)) + .7; c, s = np.cos(yaw), np.sin(yaw); e = np.radians(35)
    for n in names:
        V, N, C, A, P, BI, BW, T = load(d, n); R = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]]); E = np.array([[1, 0, 0], [0, np.cos(e), -np.sin(e)], [0, np.sin(e), np.cos(e)]]); M = E @ R; p = V @ M.T; q = N @ M.T
        q = q * np.sign(q[:, 2:3] + 1e-9); l = np.clip(q @ np.array([-.45, .7, .55]), 0, 1) * .75 + .35 * (C[:, 3] / 255.)
        col = C[:, :3] / 255. * l[:, None]; x = S / 2 + p[:, 0] * 330; y = H * .86 - p[:, 1] * 330; tri = T
        for w in ((1/3,1/3,1/3),(.8,.1,.1),(.1,.8,.1),(.1,.1,.8),(.5,.5,0),(0,.5,.5),(.5,0,.5)):
            X = (x[tri] * w).sum(1).astype(int); Y = (y[tri] * w).sum(1).astype(int); Z = (p[:, 2][tri] * w).sum(1); K = (col[tri] * np.array(w)[None, :, None]).sum(1); ok = (X >= 0) & (X < S) & (Y >= 0) & (Y < H); o = np.argsort(Z[ok]); X, Y, Z, K = X[ok][o], Y[ok][o], Z[ok][o], K[ok][o]; g = Z > zb[Y, X]; im[Y[g], X[g]] = K[g]; np.maximum.at(zb, (Y, X), Z)
    return (np.clip(im, 0, 1) * 255).astype('u1')
if __name__ == '__main__':
    d, out = sys.argv[1:3]; rows = [np.concatenate([shot(d, l.split(','), y) for y in (.5, 2.6)], 1) for l in sys.argv[3:]]; Image.fromarray(np.concatenate(rows, 1)).save(out)
