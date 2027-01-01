"""Animals for the whole planet (2027-01-01, Grigor: "There's not much of animals for the rest of the planet").
The modelling half: a body is a handful of soft shapes on bones, melted into one skin, painted by rules, posed in code.

No Blender here: the skin is a distance field turned into a mesh (marching cubes), every point of it follows the bones
near it, and a tiny C rasteriser looks at it through the game's camera (orthographic, 35 degrees down). One animal with
all its moves and headings takes about ten seconds, so a new kind is a few lines in kinds.py and a look.

Axes: x ahead, y to its left, z up, metres, the ground at z 0.
"""
import ctypes
import os
import subprocess
import tempfile

import numpy as np
from scipy.ndimage import map_coordinates
from skimage.measure import marching_cubes

PITCH = np.radians(35.0)

# ------------------------------------------------------------------ noise
_lat = {}


def noise(p, freq=1.0, seed=1):
    """smooth noise 0..1 at points p (N, 3); freq a number or one per axis"""
    if seed not in _lat:
        _lat[seed] = np.random.default_rng(seed).random((32, 32, 32), dtype=np.float32)
    q = p * np.asarray(freq, np.float32) + 100.0
    return map_coordinates(_lat[seed], (q % 32.0).T, order=1, mode="grid-wrap")


def fbm(p, freq=1.0, seed=1):
    f = np.asarray(freq, np.float32)
    return noise(p, f, seed) * 0.6 + noise(p, f * 2.1, seed + 1) * 0.28 + noise(p, f * 4.3, seed + 2) * 0.12


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, k):
    return a + (np.asarray(b, np.float32) - a) * np.asarray(k, np.float32)[..., None]


# ------------------------------------------------------------------ turning
def rot(pitch=0.0, yaw=0.0, roll=0.0):
    """pitch lifts the nose, yaw turns it to its left, roll leans it to its left"""
    cp, sp, cy, sy, cr, sr = np.cos(pitch), np.sin(pitch), np.cos(yaw), np.sin(yaw), np.cos(roll), np.sin(roll)
    P = np.array([[cp, 0, -sp], [0, 1, 0], [sp, 0, cp]])
    Y = np.array([[cy, -sy, 0], [sy, cy, 0], [0, 0, 1]])
    R = np.array([[1, 0, 0], [0, cr, -sr], [0, sr, cr]])
    return Y @ P @ R


def mat(R=None, pivot=(0, 0, 0), to=None):
    """turn by R round pivot, then bring the pivot to `to`"""
    M = np.eye(4)
    pv = np.asarray(pivot, float)
    R = np.eye(3) if R is None else R
    M[:3, :3] = R
    M[:3, 3] = (pv if to is None else np.asarray(to, float)) - R @ pv
    return M


def at(M, p):
    return M[:3, :3] @ np.asarray(p, float) + M[:3, 3]


# ------------------------------------------------------------------ the body
class Body:
    """bones: bone(name, pivot, parent). Shapes: ball / limb (soft, melt into each other by `k`) or hard=True (horn, hoof,
    eye: they keep their edge). sheet: a thin surface with two sides (a wing, a fin). part = what the paint calls it."""

    def __init__(self, res=130):
        self.bones = {}
        self.order = []
        self.shapes = []
        self.sheets = []
        self.res = res
        self.fur = []                # (amount m, frequency, seed, parts or None): the skin pushed in and out

    def bone(self, name, pivot, parent=None):
        self.bones[name] = (np.asarray(pivot, float), parent)
        self.order.append(name)
        return name

    def ball(self, c, r, bone, part="hide", R=None, k=0.05, hard=False):
        self.shapes.append(("ball", np.asarray(c, np.float32), np.asarray(r if np.ndim(r) else (r, r, r), np.float32), None if R is None else R.astype(np.float32), bone, part, k, hard))

    def limb(self, a, b, r0, r1, bone, part="hide", k=0.05, hard=False, flat=1.0):
        """flat < 1: thinner across (its y)"""
        self.shapes.append(("limb", np.asarray(a, np.float32), np.asarray(b, np.float32), (r0, r1, flat), bone, part, k, hard))

    def chain(self, pts, rs, bone, part="horn", k=0.01, hard=True):
        for i in range(len(pts) - 1):
            self.limb(pts[i], pts[i + 1], rs[i], rs[i + 1], bone, part, k, hard)

    def sheet(self, rows, bones, part="wing"):
        """rows: [[points...], ...] a grid of points; bones: one bone per row, or a list of (bone, weight) per row"""
        self.sheets.append((np.asarray(rows, np.float32), bones, part))

    # -------------------------------------------------- shapes -> distance
    @staticmethod
    def _dist(s, p):
        if s[0] == "ball":
            _, c, r, R = s[:4]
            q = p - c
            if R is not None:
                q = q @ R                          # (into the ball's own axes)
            k0 = np.linalg.norm(q / r, axis=-1)
            k1 = np.linalg.norm(q / (r * r), axis=-1)
            return np.where(k0 < 1e-4, -r.min(), k0 * (k0 - 1.0) / np.maximum(k1, 1e-6))
        _, a, b, (r0, r1, flat) = s[:4]
        q = p - a
        ab = b - a
        t = np.clip((q @ ab) / max(float(ab @ ab), 1e-9), 0.0, 1.0)
        d = q - t[..., None] * ab
        if flat != 1.0:
            d = d / np.array([1.0, flat, 1.0], np.float32)
        return (np.linalg.norm(d, axis=-1) - (r0 + (r1 - r0) * t)) * min(flat, 1.0)

    def _field(self, p):
        """soft shapes melted, then the hard ones simply there"""
        soft = None
        hard = np.full(p.shape[:-1], 1e3, np.float32)
        for s in self.shapes:
            d = self._dist(s, p)
            if s[7]:
                hard = np.minimum(hard, d)
            elif soft is None:
                soft = d
            else:
                k = s[6]
                h = np.clip(0.5 + 0.5 * (soft - d) / k, 0.0, 1.0)
                soft = soft + (d - soft) * h - k * h * (1.0 - h)
        return soft if soft is not None else hard, hard

    def mesh(self):
        lo = np.full(3, 1e9)
        hi = np.full(3, -1e9)
        for s in self.shapes:
            pts = [s[1]] if s[0] == "ball" else [s[1], s[2]]
            m = float(s[2].max()) if s[0] == "ball" else max(s[3][0], s[3][1])
            for q in pts:
                lo = np.minimum(lo, q - m)
                hi = np.maximum(hi, q + m)
        pad = (hi - lo).max() * 0.03 + sum(f[0] for f in self.fur)
        lo -= pad
        hi += pad
        v = float((hi - lo).max()) / self.res
        n = np.ceil((hi - lo) / v).astype(int) + 1
        g = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * v for i in range(3)], indexing="ij"), -1).astype(np.float32)
        vs, fs, part, W = [], [], [], []
        flat = g.reshape(-1, 3)
        soft, hard = self._field(flat)
        for amt, freq, seed, zone in self.fur:
            k = 1.0 if zone is None else zone(flat)
            soft = soft + amt * (fbm(flat, freq, seed) - 0.5) * 2.0 * k
        f = np.minimum(soft, hard).reshape(n)
        V, F, _, _ = marching_cubes(f, 0.0)
        V = (lo + V * v).astype(np.float32)
        # smooth normals from the field itself
        e = v * 0.8
        N = np.stack([self._one(V + np.eye(3, dtype=np.float32)[i] * e) - self._one(V - np.eye(3, dtype=np.float32)[i] * e) for i in range(3)], -1)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        # the light that reaches a fold: how far away the rest of the body is, a little way out
        size = float((hi - lo).max())
        ao = np.ones(len(V), np.float32)
        for d in (0.02, 0.045, 0.09):
            ao -= np.clip((d * size - self._one(V + N * d * size)) / (d * size), 0.0, 1.0) * 0.30
        names = self.order
        D = np.stack([self._dist(s, V) for s in self.shapes], 1)
        near = D.argmin(1)
        # (a hard piece owns what it is made of)
        sft = 0.028 * size
        w = np.exp(-np.maximum(D, 0.0) / sft) ** 2
        hardcol = np.array([s[7] for s in self.shapes])
        w[:, hardcol] = 0.0
        own = hardcol[near] & (D[np.arange(len(V)), near] < v)
        w[own] = 0.0
        w[own, near[own]] = 1.0
        B = np.zeros((len(V), len(names)), np.float32)
        for i, s in enumerate(self.shapes):
            B[:, names.index(s[4])] += w[:, i]
        B /= np.maximum(B.sum(1, keepdims=True), 1e-9)
        P = np.array([s[5] for s in self.shapes])[near]
        vs, ns, fs, ps, ws, aos = [V], [N], [F], [P], [B], [np.clip(ao, 0.25, 1.0)]
        off = len(V)
        for rows, bones, prt in self.sheets:
            a, b = rows.shape[:2]
            du = np.gradient(rows, axis=0) if a > 1 else np.zeros_like(rows)
            dv = np.gradient(rows, axis=1)
            nn = np.cross(du, dv)
            nn /= np.maximum(np.linalg.norm(nn, axis=-1, keepdims=True), 1e-9)
            nn[nn[..., 2] < 0] *= -1
            tri = []
            for i in range(a - 1):
                for j in range(b - 1):
                    q = off + i * b + j
                    tri += [[q, q + 1, q + b], [q + 1, q + b + 1, q + b]]
            bw = np.zeros((a * b, len(names)), np.float32)
            for i in range(a):
                row = bones[i] if isinstance(bones, list) else bones
                for nm, k in ([(row, 1.0)] if isinstance(row, str) else row):
                    bw[i * b:(i + 1) * b, names.index(nm)] += k
            vs.append(rows.reshape(-1, 3))
            ns.append(nn.reshape(-1, 3))
            fs.append(np.array(tri))
            ps.append(np.array([prt] * (a * b)))
            ws.append(bw)
            aos.append(np.ones(a * b, np.float32))
            off += a * b
        self.V = np.concatenate(vs)
        self.N = np.concatenate(ns)
        self.F = np.concatenate(fs).astype(np.int32)
        self.P = np.concatenate(ps)
        self.W = np.concatenate(ws)
        self.ao = np.concatenate(aos)
        self.size = size
        return self

    def _one(self, p):
        a, b = self._field(p)
        return np.minimum(a, b)

    def paint(self, fn):
        """fn(points, normals, part -> mask) -> colour 0..1 as the eye sees it"""
        m = lambda *names: np.isin(self.P, names)
        C = fn(self.V, self.N, m).astype(np.float32)
        ao = (0.62 + 0.38 * self.ao)[:, None]
        self.C = np.clip(C * np.concatenate([ao * 0.985 + 0.015, ao, ao * 0.95 + 0.05], 1), 0.0, 1.0)
        return self

    def posed(self, pose):
        """pose: bone -> (R, move) turned round its own pivot within its parent, or a whole 4 x 4 (rest -> there)"""
        M = {}
        for n in self.order:
            pv, par = self.bones[n]
            up = M[par] if par else np.eye(4)
            q = pose.get(n)
            if q is None:
                M[n] = up
            elif isinstance(q, np.ndarray) and q.shape == (4, 4):
                M[n] = q
            else:
                R, mv = q if isinstance(q, tuple) else (q, (0, 0, 0))
                M[n] = up @ mat(R, pv, pv + np.asarray(mv, float))
        A = np.stack([M[n] for n in self.order]).astype(np.float32)          # bones x 4 x 4
        T = np.tensordot(self.W, A, (1, 0))                                     # points x 4 x 4
        V = np.einsum("nij,nj->ni", T[:, :3, :3], self.V) + T[:, :3, 3]
        N = np.einsum("nij,nj->ni", T[:, :3, :3], self.N)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        return V, N


def reach(h, k, f, h2, f2, bend):
    """a leg of two bones: rest hip h, knee k, foot f; the hip is at h2 now and the foot should stand at f2. bend +1: the
    joint points ahead (a front leg), -1: back (a hind leg's hock). Gives the two matrices (rest -> there)"""
    h, k, f, h2, f2 = (np.asarray(q, float) for q in (h, k, f, h2, f2))
    a = np.hypot(*(k - h)[[0, 2]])
    b = np.hypot(*(f - k)[[0, 2]])
    d = (f2 - h2)[[0, 2]]
    L = np.clip(np.hypot(*d), abs(a - b) + 1e-3, (a + b) * 0.9995)
    base = np.arctan2(d[1], d[0])
    ca = np.clip((a * a + L * L - b * b) / (2 * a * L), -1, 1)
    u = base + bend * np.arccos(ca)
    k2 = h2 + np.array([np.cos(u) * a, (k - h)[1], np.sin(u) * a])
    f3 = h2 + np.array([np.cos(base) * L, (f - h)[1], np.sin(base) * L])
    def turn(p, q, p2, q2):
        t = np.arctan2(*(q2 - p2)[[2, 0]]) - np.arctan2(*(q - p)[[2, 0]])
        return mat(rot(t), p, p2)
    return turn(h, k, h2, k2), turn(k, f, k2, f3), k2, f3


# ------------------------------------------------------------------ the picture
_C = r"""
#include <math.h>
void draw(const float *v, const float *a, const int *f, int nf, int w, int h, float cut, float *z, float *out) {
  for (int t = 0; t < nf; t++) {
    const float *p = v + 3 * f[3*t], *q = v + 3 * f[3*t+1], *r = v + 3 * f[3*t+2];
    float ar = (q[0]-p[0])*(r[1]-p[1]) - (q[1]-p[1])*(r[0]-p[0]);
    if (fabsf(ar) < 1e-12f) continue;
    float x0 = fminf(p[0], fminf(q[0], r[0])), x1 = fmaxf(p[0], fmaxf(q[0], r[0]));
    float y0 = fminf(p[1], fminf(q[1], r[1])), y1 = fmaxf(p[1], fmaxf(q[1], r[1]));
    int ix0 = (int)fmaxf(0, ceilf(x0 - 0.5f)), ix1 = (int)fminf(w - 1, floorf(x1 - 0.5f));
    int iy0 = (int)fmaxf(0, ceilf(y0 - 0.5f)), iy1 = (int)fminf(h - 1, floorf(y1 - 0.5f));
    const float *A = a + 7 * f[3*t], *B = a + 7 * f[3*t+1], *D = a + 7 * f[3*t+2];
    for (int y = iy0; y <= iy1; y++) for (int x = ix0; x <= ix1; x++) {
      float px = x + 0.5f, py = y + 0.5f;
      float k1 = ((px-p[0])*(r[1]-p[1]) - (py-p[1])*(r[0]-p[0])) / ar;
      float k2 = ((q[0]-p[0])*(py-p[1]) - (q[1]-p[1])*(px-p[0])) / ar;
      float k0 = 1 - k1 - k2;
      if (k0 < -1e-5f || k1 < -1e-5f || k2 < -1e-5f) continue;
      float d = k0*p[2] + k1*q[2] + k2*r[2];
      int i = y * w + x;
      if (d <= z[i]) continue;
      if (k0*A[6] + k1*B[6] + k2*D[6] < cut) continue;
      z[i] = d;
      for (int c = 0; c < 7; c++) out[7*i+c] = k0*A[c] + k1*B[c] + k2*D[c];
    }
  }
}
"""
_lib = None


def _raster():
    global _lib
    if _lib is None:
        d = tempfile.mkdtemp()
        open(d + "/r.c", "w").write(_C)
        subprocess.check_call(["gcc", "-O3", "-march=native", "-shared", "-fPIC", "-o", d + "/r.so", d + "/r.c", "-lm"])
        _lib = ctypes.CDLL(d + "/r.so")
    return _lib


def look(V, N, C, F, row, mpp, ss=3, cut=-1e9):
    """The picture of a posed animal heading the way of `row` (CaptainSprite's rows: 0 towards the viewer, 2 to the left, 4
    away). Returns (colour h w 3, normal x y h w 2, solid h w, x0, y0): x0, y0 = where its ground point lies, in pixels
    from the left and from the bottom edge."""
    a = row * np.pi / 4.0
    hx, hy = -np.sin(a), -np.cos(a)                       # ahead, as right and away
    def turn(q):
        rgt = q[:, 0] * hx - q[:, 1] * hy
        fwd = q[:, 0] * hy + q[:, 1] * hx
        return rgt, fwd, q[:, 2]
    s, c = np.sin(PITCH), np.cos(PITCH)
    r, f, u = turn(V)
    X, Y, Z = r, f * s + u * c, -f * c + u * s
    nr, nf, nu = turn(N)
    nx, ny, nz = nr, nf * s + nu * c, -nf * c + nu * s
    fl = np.where(nz < -0.05, -1.0, 1.0)                  # (a sheet seen from below)
    nx, ny = nx * fl, ny * fl
    px = mpp / ss
    vis = V[:, 2] > cut
    x0 = np.floor(X[vis].min() / mpp) - 1
    x1 = np.ceil(X[vis].max() / mpp) + 1
    y0 = np.floor(Y[vis].min() / mpp) - 1
    y1 = np.ceil(Y[vis].max() / mpp) + 1
    w, h = int(x1 - x0), int(y1 - y0)
    v = np.stack([(X / mpp - x0) * ss, (y1 - Y / mpp) * ss, Z], 1).astype(np.float32)
    at = np.concatenate([C, nx[:, None], ny[:, None], np.zeros_like(nx)[:, None], V[:, 2:3]], 1).astype(np.float32)
    zb = np.full(w * h * ss * ss, -1e9, np.float32)
    out = np.zeros((w * h * ss * ss, 7), np.float32)
    fp = ctypes.POINTER(ctypes.c_float)
    v, at, ff = (np.ascontiguousarray(q) for q in (v, at, F.astype(np.int32)))
    _raster().draw(v.ctypes.data_as(fp), at.ctypes.data_as(fp), ff.ctypes.data_as(ctypes.POINTER(ctypes.c_int)), len(ff), w * ss, h * ss, ctypes.c_float(cut), zb.ctypes.data_as(fp), out.ctypes.data_as(fp))
    hit = (zb > -1e8).reshape(h, ss, w, ss).astype(np.float32)
    cnt = hit.sum((1, 3))
    o = (out.reshape(h, ss, w, ss, 7) * hit[..., None]).sum((1, 3)) / np.maximum(cnt, 1)[..., None]
    solid = cnt >= ss * ss * 0.42
    return o[..., :3], o[..., 3:5], solid, -x0, -y0
