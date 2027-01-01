"""The winding rivers and creeks of a planet (01-01, Grigor: "waterfalls, volcanic places, winding rivers, canyons").
One 16 km square that repeats without a seam, 64 m a texel, read through a soft curve by pixel/planet/sights.gdshaderinc
and pixel/planet/planet.gd. R, B = how far the nearest river (R) or creek (B) runs, signed by its side; G, A = how wide it
is there (0 = none). Which land fills them with water, ice, lava or nothing is decided there, not here.
python3 blender/pixel_sights/rivers.py   ->  godot-game/game/pixel/planet/rivers.bin, and a look at it in /tmp/rivers.png"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
from PIL import Image
N, TEX = 256, 64.0
S = N * TEX
REACH = 160.0        # metres a full byte stands for, either way
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot-game/game/pixel/planet/rivers.bin")
rng = np.random.default_rng(23)


def smooth_noise(s, lam, seed, period):
    """1-D noise that repeats over `period` metres"""
    n = max(3, int(round(period / lam)))
    v = np.random.default_rng(seed).uniform(-1, 1, n)
    t = s / period * n
    i = np.floor(t).astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    return v[i % n] * (1 - f) + v[(i + 1) % n] * f


def meander(p0, p1, lam, omega, seed, closed=True, drift=0.5, lazy=0.45):
    """a river as rivers run: its heading swings like a sine (Langbein and Leopold), with lazy and tight stretches"""
    p0, p1 = np.array(p0, float), np.array(p1, float)
    d = p1 - p0
    L = np.hypot(*d)
    Ls = L * 1.6
    for it in range(30):                 # as long as it takes to get there
        s = np.arange(0, Ls, 4.0)
        am = omega * (1 - lazy + lazy * smooth_noise(s, lam * 2.7, seed, Ls))
        n = np.round(Ls / lam)
        ph = 2 * np.pi * s / Ls * n + 1.3 * smooth_noise(s, lam * 1.9, seed + 1, Ls)
        th = am * np.sin(ph) + drift * smooth_noise(s, lam * 3.5, seed + 2, Ls)
        x, y = np.cumsum(np.cos(th)) * 4.0, np.cumsum(np.sin(th)) * 4.0
        if abs(x[-1] / L - 1) < 0.01:
            break
        Ls *= (L / max(x[-1], L * 0.2)) ** 0.7
    t = np.linspace(0, 1, len(x))
    y = y - y[-1] * t
    x = x * L / x[-1]
    u = d / L
    return np.stack([p0[0] + x * u[0] - y * u[1], p0[1] + x * u[1] + y * u[0]], 1)


def field(lines, wmax, S=S, TEX=TEX, off=175.0):
    """signed distance and width of the nearest of these lines; lines: [points, widths]"""
    P, T, W = [], [], []
    for pts, w in lines:
        t = np.gradient(pts, axis=0)
        t /= np.maximum(np.hypot(t[:, 0], t[:, 1])[:, None], 1e-6)
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                P.append(pts + [a * S, b * S]); T.append(t); W.append(w)
    P, T, W = np.concatenate(P), np.concatenate(T), np.concatenate(W)
    keep = (P[:, 0] > -600) & (P[:, 0] < S + 600) & (P[:, 1] > -600) & (P[:, 1] < S + 600)
    P, T, W = P[keep], T[keep], W[keep]
    c = (np.arange(N) + 0.5) * TEX
    X, Y = np.meshgrid(c, c)
    d, i = cKDTree(P).query(np.stack([X.ravel(), Y.ravel()], 1))
    v = np.stack([X.ravel(), Y.ravel()], 1) - P[i]
    sg = np.sign(T[i, 0] * v[:, 1] - T[i, 1] * v[:, 0])
    gate = W[i] / wmax
    gate = gate * np.clip((off - d) / (off * 0.5), 0, 1)        # (between two rivers the side flips: no river there)
    return (sg * d).reshape(N, N), gate.reshape(N, N)


def byte(d, g, REACH=REACH):
    return np.clip(np.round(128 + d / REACH * 127), 1, 255).astype(np.uint8), np.clip(np.round(g * 255), 1, 255).astype(np.uint8)


def taper(n, a, b, w):
    t = np.linspace(0, 1, n)
    return w * np.clip(t / max(a, 1e-3), 0, 1) ** 0.6 * (np.clip((1 - t) / b, 0, 1) ** 0.6 if b > 0 else 1)


WMAX, CMAX = 40.0, 12.0          # metres of a full byte of width (sights.gdshaderinc, planet.gd: the same)
CTEX = 32.0                      # the creeks lie finer, and repeat every 8 km
CS = N * CTEX
CREACH = 80.0
main = []
for i, (y, lam, om, w) in enumerate([(2300, 1050, 1.95, 21), (7600, 1500, 1.85, 31), (13100, 1250, 2.0, 25)]):
    m = meander((0, y), (S, y), lam, om, 5 + i * 31, True, 0.75)
    main.append((m, w + 6 * smooth_noise(np.arange(len(m)) * 4.0, 1700, 9 + i, len(m) * 4.0)))


def near(k, x):
    """the spot of a main river nearest to east x"""
    p = main[k][0]
    return p[np.argmin(np.abs((p[:, 0] - x)))]


for a, k, x, lam, om, sd in [((3600, 5300), 0, 6000, 760, 1.8, 77), ((12300, 10300), 1, 9200, 820, 1.8, 91), ((9000, 10500), 2, 11500, 700, 1.7, 103), ((15300, 15600), 2, 13900, 640, 1.6, 111), ((11000, 300), 0, 12600, 600, 1.6, 117)]:
    t = meander(a, near(k, x), lam, om, sd, False, 0.5)
    main.append((t, taper(len(t), 0.3, 0, 16)))
creeks = []
for i, (a, b) in enumerate([((500, 900), (2900, 1500)), ((3900, 500), (3300, 2900)), ((6900, 1100), (4900, 2100)), ((7600, 3300), (5600, 4300)), ((900, 3400), (2700, 4600)), ((3700, 4100), (3900, 6100)),
                            ((6500, 5800), (4700, 6900)), ((900, 6300), (2500, 7500)), ((7700, 7600), (6100, 7700)), ((5300, 3200), (4200, 3300))]):
    c = meander(a, b, 300 + 45 * (i % 4), 1.75, 200 + i * 7, False, 0.6, 0.35)
    creeks.append((c, taper(len(c), 0.45, 0.2, 5.5 + 4.5 * rng.random())))


def pic(f1, f2=None):
    z = [np.full((N, N), 255, np.uint8)] * 2
    return Image.fromarray(np.stack([*f1, *(f2 or z)], 2), "RGBA")


if __name__ == "__main__":
    f1 = byte(*field(main, WMAX))
    f2 = byte(*field(creeks, CMAX, CS, CTEX, 95.0), CREACH)
    # one picture, the rivers on the left and the creeks on the right (RG each)
    im = Image.new("RGB", (N * 2, N))
    for i, f in enumerate((f1, f2)):
        im.paste(Image.fromarray(np.stack([f[0], f[1], np.zeros_like(f[0])], 2), "RGB"), (i * N, 0))
    im.save(OUT, "WEBP", lossless=True, exact=True, quality=100, method=6)
    print("rivers", os.path.getsize(OUT), "bytes")
    from scipy.ndimage import map_coordinates
    M = 1536
    def up(v, tex):                                      # through the same soft curve
        v = np.pad(v.astype(np.float32), 3, mode="wrap")
        c = (((np.arange(M) + 0.5) * S / M / tex) % N) - 0.5 + 3
        return map_coordinates(v, np.meshgrid(c, c, indexing="ij"), order=3, prefilter=False)
    D1, G1, D2, G2 = up(f1[0], TEX), up(f1[1], TEX), up(f2[0], CTEX), up(f2[1], CTEX)
    e1 = np.abs(D1 - 128) / 127 * REACH - G1 / 255 * WMAX / 2 + (G1 < 25) * 99
    e2 = np.abs(D2 - 128) / 127 * CREACH - G2 / 255 * CMAX / 2 + (G2 < 25) * 99
    o = np.full((M, M, 3), (150, 160, 90), np.uint8)
    o[e2 < 4] = (90, 150, 190)
    o[e1 < 4] = (40, 100, 150)
    Image.fromarray(o).save("/tmp/rivers.png")
