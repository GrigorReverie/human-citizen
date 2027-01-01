"""The Outrider's plain twin for her shadow and her faint outline: each part wrapped in a skin (the body in slices of half a
metre, so its steps and arches stay). python3 lite.py outrider.bin lite.bin"""
import struct, sys
import numpy as np
from scipy.spatial import ConvexHull
f = open(sys.argv[1], "rb").read(); n, m = struct.unpack("<ii", f[4:12])
p = np.frombuffer(f, np.float32, n * 3, 12).reshape(-1, 3); e = np.frombuffer(f, np.uint8, n * 4, 12 + n * 28).reshape(-1, 4)
tri = np.frombuffer(f, np.int32, m, 12 + n * 32).reshape(-1, 3)
V, E, T = [], [], []


def skin(q, part):
    q = np.unique(np.round(q, 3), axis=0)
    if len(q) < 5 or np.linalg.matrix_rank(q - q[0], tol=.02) < 3:
        return
    h = ConvexHull(q); at = sum(map(len, V))
    idx = {v: i for i, v in enumerate(h.vertices)}
    s = []
    for t, eq in zip(h.simplices, h.equations):
        a, b, c = t
        if np.dot(np.cross(q[b] - q[a], q[c] - q[a]), eq[:3]) < 0: b, c = c, b
        s.append([idx[a] + at, idx[b] + at, idx[c] + at])
    V.append(q[h.vertices]); E.extend([[part, 0, 0, 0]] * len(h.vertices)); T.extend(s)


def cut(P, x0, x1):
    """corners of the triangles P inside x0..x1, cut at the two planes"""
    out = []
    for t in P:
        poly = list(t)
        for sgn, lim in ((1, x0), (-1, -x1)):
            new = []
            for i in range(len(poly)):
                a, b = poly[i], poly[(i + 1) % len(poly)]
                da, db = sgn * a[0] - lim, sgn * b[0] - lim
                if da >= 0: new.append(a)
                if da * db < 0: new.append(a + (b - a) * da / (da - db))
            poly = new
            if not poly: break
        out += poly
    return np.array(out) if out else np.zeros((0, 3))


for part in range(33):
    P = p[tri[e[tri[:, 0], 0] == part]].astype(float)
    if part == 0:
        P = P[(P[:, :, 1].max(1) < 2.66)]                # (not the thin antennas: a skin round them would be a sail)
        up = P[:, :, 1].mean(1) > 1.45                    # the hull over the wheels, and what hangs between them
        for S in (P[up], P[~up]):
            xs = np.arange(S[:, :, 0].min(), S[:, :, 0].max() + .5, .5)
            for a, b in zip(xs[:-1], xs[1:]): skin(cut(S, a, b), 0)
    else:
        skin(P.reshape(-1, 3), part)
V = np.concatenate(V).astype(np.float32); T = np.array(T, np.int32)
with open(sys.argv[2], "wb") as o:
    o.write(struct.pack("<4sii", b"SOL1", len(V), T.size)); o.write(V.tobytes())
    o.write(np.tile(np.array([0, 1, 0], np.float32), (len(V), 1)).tobytes()); o.write(np.full((len(V), 4), 255, np.uint8).tobytes())
    o.write(np.array(E, np.uint8).tobytes()); o.write(T.tobytes())
print(len(V), "corners", len(T), "triangles")
