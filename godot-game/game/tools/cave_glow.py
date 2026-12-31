# What glows in Lowhollow, worked into the drawn rock (12-30, Grigor: "it just sits like glowing lights"). Runs inside
# tools/pack_cave_cut.py on the rendered cell, before it goes into its atlas:
#   crystals  light comes from their feet, out of the rock, and thins to the tips; facet edges catch it
#   fungus    dark caps, lit from under their rims, fine threads feeling out along the cracks, a few loose spores
#   carvings  the two rings on the walls and the marks on the standing stones: worn cuts with a dark groove above and a
#             pale crumbled edge below, filled unevenly, bleeding into the cracks round them
# Per pixel the nh alpha says how much of its own colour it gives off (255 none, 0 all): piece_body adds that to the lit
# rock, so the torch still shows the stone underneath.
import math
import numpy as np

LIFT = 2.0
CX, CY = 3.5, 24.0                     # the piece's middle in the cave's own metres
S35, C35 = math.sin(math.radians(35)), math.cos(math.radians(35))
VIOLET, GREEN, BLUE = (122, 100, 206), (72, 158, 122), (96, 134, 196)


def _blur(a, r):
    for ax in (0, 1):
        p = np.pad(a, [(r + 1, r) if i == ax else (0, 0) for i in range(2)], mode='edge')
        c = np.cumsum(p, axis=ax, dtype=np.float64)
        n = a.shape[ax]
        a = (np.take(c, range(2 * r + 1, 2 * r + 1 + n), axis=ax) - np.take(c, range(0, n), axis=ax)) / (2 * r + 1)
    return a


def _noise(h, w, size, seed):
    rng = np.random.RandomState(seed)
    g = rng.uniform(0, 1, (h // size + 3, w // size + 3))
    y, x = np.mgrid[0:h, 0:w] / float(size)
    i, j = y.astype(int), x.astype(int)
    fy, fx = y - i, x - j
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    return (g[i, j] * (1 - fx) + g[i, j + 1] * fx) * (1 - fy) + (g[i + 1, j] * (1 - fx) + g[i + 1, j + 1] * fx) * fy


def _near(mask, r):
    """1 at the mask falling to 0 r pixels out"""
    k = mask.astype(float)
    out = k.copy()
    for s in range(1, r + 1):
        n = k.copy()
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            n = np.maximum(n, np.roll(np.roll(k, dy, 0), dx, 1))
        k = n
        out = np.maximum(out, k * (1.0 - s / (r + 1.0)))
    return out


def _foot(z, mask, r):
    """how high each crystal's foot stands: the lowest of its own pixels near by (caves whose floors rise and fall)"""
    a = np.where(mask, z, 99.0)
    for ax in (0, 1):
        a = np.min([np.roll(a, s, ax) for s in range(-r, r + 1, 2)], axis=0)
    return np.where(mask, a, 0.0)


def paint(col, nh, kinds, anchor, stones, rings, mpp=0.06, tone=None):
    """tone (12-31): (what grows, what is crystal) in another land's colours; None is Lowhollow"""
    GREEN, BLUE = tone if tone else (globals()['GREEN'], globals()['BLUE'])
    G = np.array(GREEN, float) / np.array(globals()['GREEN'], float)
    h, w = col.shape[:2]
    rgb = col[..., :3].astype(float)
    on = col[..., 3] > 0
    lum = rgb.mean(2)
    glow = 1.0 - nh[..., 3] / 255.0
    n1, n2, n3 = _noise(h, w, 5, 1), _noise(h, w, 13, 2), _noise(h, w, 3, 3)
    rng = np.random.RandomState(5)
    grain = rng.uniform(0, 1, (h, w))
    crack = np.clip((_blur(lum, 4) - lum) / 14.0, 0, 1) * on
    # hairlines that wander over the stone, for the threads and veins to follow where it has no crack
    v = np.minimum(np.abs(_noise(h, w, 11, 7) - 0.5), np.abs(_noise(h, w, 9, 8) - 0.5))
    hair = np.clip(1.0 - v / 0.035, 0, 1) * on
    line = np.maximum(crack * 0.8, hair)
    green, blue = (kinds[..., 1] > 110) & on, (kinds[..., 2] > 110) & on

    def lay(mask, c, k):
        """stain the stone with a colour (k 0..1) and give it that much light"""
        nonlocal rgb, glow
        k = np.clip(k, 0, 1) * mask * on
        kk = np.clip(k * 1.5, 0, 0.92)[..., None]
        rgb = rgb * (1 - kk) + np.array(c, float) * kk
        glow = np.maximum(glow, k)

    # crystals
    z = nh[..., 2] / 255.0 * 24.0 - LIFT
    z = z - (1.2 if tone is None else _foot(z, blue, 26))
    up = np.clip(z / 1.25, 0, 1)
    nx, ny = nh[..., 0].astype(float), nh[..., 1].astype(float)
    turn = np.maximum(np.abs(nx - np.roll(nx, 1, 1)), np.abs(ny - np.roll(ny, 1, 1)))
    facet = (np.clip(turn / 40.0, 0, 1)) * blue
    rgb = np.where(blue[..., None], rgb * (0.80 + 0.35 * n1[..., None]) + facet[..., None] * (np.array([46, 58, 70]) if tone is None else np.array(BLUE) * 0.32), rgb)
    glow = np.where(blue, 0.05 + 0.34 * (1 - up) ** 1.8 * (0.4 + 1.0 * n2) + 0.14 * facet, glow)
    lay(~blue & ~green, BLUE, _near(blue, 12) ** 2.2 * line * (0.18 + 0.34 * n2))
    # fungus
    under = green & ~np.roll(green, -1, 0)
    lip = green & ~under & ~np.roll(green, -2, 0)
    rgb = np.where(green[..., None], rgb * (0.85 + 0.55 * n3[..., None]) + np.array([4, 16, 12]) * G, rgb)
    rgb = np.where(lip[..., None], rgb * 0.7 + np.array(GREEN) * 0.3, rgb)
    rgb = np.where(under[..., None], rgb * 0.35 + np.array([92, 184, 138]) * G * (0.45 + 0.4 * n1[..., None]), rgb)
    glow = np.where(green, 0.10 + 0.16 * n2, glow)
    glow = np.where(lip, 0.18 + 0.20 * n1, glow)
    glow = np.where(under, 0.22 + 0.45 * n2 * n1 + 0.10 * grain, glow)
    lay(~green & ~blue, GREEN, _near(green, 13) ** 1.5 * line * (0.30 + 0.45 * n1))
    lay((grain > 0.985) & ~green, GREEN, _near(green, 22) * 0.45)

    # carvings: strokes in metres on an upright face turned to the camera (u right, v up)
    def screen(x, y, zz):
        dx, dy = x - CX, y - CY
        return anchor[0] + (dx - dy) * 0.70711 / mpp, anchor[1] - ((zz + LIFT) * C35 + (dx + dy) * 0.70711 * S35) / mpp

    cut = np.zeros((h, w))

    def stroke(at, a, b, wide, k):
        px, py = screen(*at)
        x0, y0 = px + a[0] / mpp, py - a[1] * C35 / mpp
        x1, y1 = px + b[0] / mpp, py - b[1] * C35 / mpp
        n = max(2, int(math.hypot(x1 - x0, y1 - y0) * 2))
        for s in range(n + 1):
            t = s / n
            i, j = y0 + (y1 - y0) * t, x0 + (x1 - x0) * t
            j += (n1[int(i) % h, int(j) % w] - 0.5) * 1.3
            i += (n3[int(i) % h, int(j) % w] - 0.5) * 1.1
            ww = wide * (0.6 + 0.4 * math.sin(math.pi * min(1.0, t + 0.15)))
            for q in ((0, 0), (1, 0), (0, 1)) if ww > 1.0 else ((0, 0),):
                ii, jj = int(round(i)) + q[0], int(round(j)) + q[1]
                if 0 <= ii < h and 0 <= jj < w and on[ii, jj]:
                    cut[ii, jj] = max(cut[ii, jj], k)

    for (at, radii, aim) in rings:
        for r, n, ln, wide in radii:
            for i in range(n):
                a = aim + math.tau * i / n
                d = (math.cos(a), math.sin(a))
                far = r + (ln * 4.2 if i == 0 and r == radii[0][0] else ln)
                if i and rng.uniform() < 0.10:
                    continue                          # this one has flaked off
                stroke(at, (d[0] * r, d[1] * r), (d[0] * far, d[1] * far), wide, rng.uniform(0.55, 1.0))
        # the shallow circle that ties them, worn through in places
        r = radii[0][0] - 0.07
        for i in range(48):
            a, b_ = math.tau * i / 48, math.tau * (i + 1) / 48
            if math.sin(a * 3 + 1.1) + math.sin(a * 5 + 0.4) > 0.1:
                stroke(at, (math.cos(a) * r, math.sin(a) * r), (math.cos(b_) * r, math.sin(b_) * r), 0.5, 0.42)
    for (x, y, zz, i) in stones:
        at = (x, y, zz)
        stroke(at, (0.0, -0.16), (0.02, 0.17), 0.8, 0.85)
        stroke(at, (-0.09, 0.03 * (i % 3 - 1)), (0.09, 0.05), 0.5, 0.6)
    m = cut > 0
    wear = 0.10 + 0.80 * n2 * (0.5 + n1)
    groove = np.roll(m, -1, 0) & ~m & on
    crumb = np.roll(m, 1, 0) & ~m & on
    rgb = np.where(groove[..., None], rgb * 0.42, rgb)
    rgb = np.where(crumb[..., None], rgb * 1.16 + 8, rgb)
    lay(~m, VIOLET, _near(m, 13) ** 2.0 * line * (0.16 + 0.34 * n1))
    rgb = np.where(m[..., None], rgb * 0.25 + np.array(VIOLET) * (0.50 + 0.45 * n3[..., None]), rgb)
    glow = np.where(m, np.clip(cut * wear, 0.10, 0.9), glow)
    # light seen through the stone's own grain, never a clean edge
    glow = np.where(glow > 0.0, np.clip(glow * (0.86 + 0.28 * grain), 0, 1), 0)
    col, nh = col.copy(), nh.copy()
    col[..., :3] = np.where(on[..., None], np.clip(rgb, 0, 255), col[..., :3]).astype(np.uint8)
    nh[..., 3] = np.where(on, np.clip(255 - glow * 255, 0, 255), nh[..., 3]).astype(np.uint8)
    return col, nh


def plan():
    """where the carvings are: the back chamber's ring, the big double ring in the hidden chamber, the eight stones"""
    rings = [((-11.0 + 4.40 * 0.70711, 29.0 + 4.40 * 0.70711, 3.22), [(0.52, 11, 0.20, 0.8)], 0.6),
             ((-8.5 + 3.05 * 0.70711, 43.6 + 3.05 * 0.70711, 1.40), [(0.98, 15, 0.24, 0.8), (0.52, 8, 0.05, 0.6)], 1.9)]
    stones = []
    for k in range(8):
        a = k * 0.7854 + 0.3
        ht = 0.9 + (k % 3) * 0.25
        stones.append((-8.5 + 1.9 * math.cos(a) - 0.10, 43.6 + 1.9 * math.sin(a) - 0.10, -0.4 + ht * 0.62, k))
    return stones, rings
