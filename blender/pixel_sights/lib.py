"""Shapes for the sights of a land: heights in metres on a square of texels, drawn as one sees them in the game (x to the
right of the picture, y up it, away from the camera). See sights.py"""
import os, json
import numpy as np
from scipy.ndimage import gaussian_filter, distance_transform_edt, map_coordinates
from scipy.spatial import cKDTree
from PIL import Image
import numba as nb

H0, HQ, DEEP, DRY = -128.0, 64.0, 12.0, 24.0


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a * (1 - t) + b * t


class Noise:
    """smooth noise by gradients, any place, any scale"""
    def __init__(self, seed):
        r = np.random.default_rng(seed)
        a = r.uniform(0, 2 * np.pi, 256 * 256)
        self.g = np.stack([np.cos(a), np.sin(a)], 1).reshape(256, 256, 2)

    def n(self, x, y):
        i, j = np.floor(x).astype(int), np.floor(y).astype(int)
        u, v = x - i, y - j
        fu, fv = u * u * u * (u * (u * 6 - 15) + 10), v * v * v * (v * (v * 6 - 15) + 10)
        o = 0
        for a in (0, 1):
            for b in (0, 1):
                g = self.g[(j + b) & 255, (i + a) & 255]
                w = (fu if a else 1 - fu) * (fv if b else 1 - fv)
                o = o + w * (g[..., 0] * (u - a) + g[..., 1] * (v - b))
        return o * 1.5

    def fbm(self, x, y, lam, oct=4, gain=0.5):
        o, a, t = 0, 1.0, 0
        for k in range(oct):
            o = o + a * self.n(x / lam + k * 17.3, y / lam + k * 9.1)
            t += a
            a *= gain
            lam /= 2.03
        return o / t

    def ridge(self, x, y, lam, oct=4, gain=0.5):
        o, a, t = 0, 1.0, 0
        for k in range(oct):
            o = o + a * (1 - np.abs(self.n(x / lam + k * 11.7, y / lam + k * 5.9)) * 2)
            t += a
            a *= gain
            lam /= 2.03
        return o / t


def curve(pts, step=1.0):
    """a soft line through points"""
    p = np.array(pts, float)
    p = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
    out = []
    for i in range(1, len(p) - 2):
        n = max(2, int(np.hypot(*(p[i + 1, :2] - p[i, :2])) / step))
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2 + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    out.append(p[-2:-1])
    return np.concatenate(out)


class Tile:
    def __init__(self, size, n=256, seed=1):
        self.size, self.n, self.tex = size, n, size / n
        c = ((np.arange(n) + 0.5) / n - 0.5) * size
        wx, wz = np.meshgrid(c, c)
        q = np.sqrt(0.5)
        self.x, self.y = (wx + wz) * q, (wx - wz) * q
        self.r = np.hypot(self.x, self.y)
        self.R = size * 0.5
        self.nz = Noise(seed)
        self.rng = np.random.default_rng(seed)
        self.h = np.zeros((n, n))              # the ground
        self.wet = np.full((n, n), -99.0)      # depth of liquid, under 0 metres to its shore
        self.mat = np.zeros((n, n))
        self.surf = None                       # the liquid's surface where there is some
        self.spots = []                        # pieces: [id, x, y, scale, flip]
        self.fx = []                           # [kind, x, y, height, size]

    def fbm(self, lam, oct=4, gain=0.5, dx=0.0, dy=0.0):
        return self.nz.fbm(self.x + dx, self.y + dy, lam, oct, gain)

    def ridge(self, lam, oct=4, gain=0.5, dx=0.0):
        return self.nz.ridge(self.x + dx, self.y, lam, oct, gain)

    def line(self, pts):
        """distance to a curve, how far along it (0..1), its other columns there, and the side"""
        p = np.asarray(pts, float)
        d, i = cKDTree(p[:, :2]).query(np.stack([self.x.ravel(), self.y.ravel()], 1))
        t = np.gradient(p[:, :2], axis=0)
        v0, v1 = self.x.ravel() - p[i, 0], self.y.ravel() - p[i, 1]
        s = np.sign(t[i, 0] * v1 - t[i, 1] * v0)
        f = lambda a: a.reshape(self.x.shape)
        return f(d), f(i / (len(p) - 1)), [f(p[i, k]) for k in range(2, p.shape[1])], f(s)

    def pool(self, depth, surf):
        """liquid where depth > 0, lying at surf"""
        self.wet = np.maximum(self.wet, depth)
        self.surf = surf if self.surf is None else np.where(depth > 0, surf, self.surf)

    def fade(self, a=0.70, b=0.97):
        """0 in the middle, 1 at the rim: everything a sight does to the land ends there"""
        return sm(a, b, self.r / self.R)

    def done(self, fine=64.0):
        w = self.wet > 0
        h = np.where(w, self.surf if self.surf is not None else self.h, self.h)
        dry = distance_transform_edt(~w) * self.tex if w.any() else np.full_like(h, 99.0)
        b = np.where(w, 128 + np.clip(self.wet / DEEP, 0, 1) * 127, 128 - np.clip((dry - self.tex * 0.5) / DRY, 0, 1) * 127)
        # (depth is a hard step at the shore in texels: soften the first one so that the line runs between them)
        v = np.clip(np.round((h - H0) * fine) * (HQ / fine), 0, 65535).astype(np.uint16)
        return np.stack([(v >> 8).astype(np.uint8), (v & 255).astype(np.uint8), np.clip(np.round(b), 1, 255).astype(np.uint8), np.clip(np.round(self.mat * 254 + 1), 1, 255).astype(np.uint8)], 2)

    def height(self, x, y):
        q = np.sqrt(0.5)
        wx, wz = (x + y) * q, (x - y) * q
        i = int(np.clip((wx / self.size + 0.5) * self.n, 0, self.n - 1))
        j = int(np.clip((wz / self.size + 0.5) * self.n, 0, self.n - 1))
        return self.h[j, i]


@nb.njit(cache=True)
def rain(h, drops, seed, tex, hard, inertia=0.05, cap=4.0, erode=0.3, settle=0.3, evap=0.02, grav=4.0, life=64):
    """wears gullies into a slope the way water does: drops run down, take ground along and leave it where they slow"""
    np.random.seed(seed)
    n = h.shape[0]
    for k in range(drops):
        x, y = np.random.random() * (n - 3) + 1, np.random.random() * (n - 3) + 1
        dx = dy = 0.0
        v, w, sed = 1.0, 1.0, 0.0
        for t in range(life):
            i, j = int(x), int(y)
            u, q = x - i, y - j
            a, b, c, d = h[j, i], h[j, i + 1], h[j + 1, i], h[j + 1, i + 1]
            gx = ((b - a) * (1 - q) + (d - c) * q) / tex
            gy = ((c - a) * (1 - u) + (d - b) * u) / tex
            z = a * (1 - u) * (1 - q) + b * u * (1 - q) + c * (1 - u) * q + d * u * q
            dx = dx * inertia - gx * (1 - inertia)
            dy = dy * inertia - gy * (1 - inertia)
            l = np.sqrt(dx * dx + dy * dy)
            if l < 1e-5:
                break
            dx, dy = dx / l, dy / l
            x2, y2 = x + dx, y + dy
            if x2 < 1 or y2 < 1 or x2 > n - 3 or y2 > n - 3:
                break
            i2, j2 = int(x2), int(y2)
            u2, q2 = x2 - i2, y2 - j2
            z2 = h[j2, i2] * (1 - u2) * (1 - q2) + h[j2, i2 + 1] * u2 * (1 - q2) + h[j2 + 1, i2] * (1 - u2) * q2 + h[j2 + 1, i2 + 1] * u2 * q2
            dz = z2 - z
            c_ = max(-dz / tex, 0.01) * v * w * cap * tex * 0.1
            if sed > c_ or dz > 0:
                m = min(dz, sed) if dz > 0 else (sed - c_) * settle
                sed -= m
            else:
                m = -min((c_ - sed) * erode, -dz) * hard[j, i]
                sed -= m
            h[j, i] += m * (1 - u) * (1 - q); h[j, i + 1] += m * u * (1 - q)
            h[j + 1, i] += m * (1 - u) * q; h[j + 1, i + 1] += m * u * q
            v = np.sqrt(max(v * v - dz / tex * grav, 0.01))
            v = min(v, 6.0)
            w *= 1 - evap
            x, y = x2, y2
    return h
