import numpy as np, sys
from PIL import Image, ImageFilter
W, H = 393, 852
rs = np.random.RandomState(4)
def load(p): return np.asarray(Image.open(p).convert('RGBA')).astype(np.float32) / 255
def lerp(a, b, t): return a * (1 - t) + b * t
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)
def size(w, h):
    global W, H, YY, XX
    W, H = w, h; YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)
def grad(stops):
    ys = [s[0] * H for s in stops]; return np.stack([np.interp(YY, ys, [s[1][c] / 255 for s in stops]) for c in range(3)], -1)
def noise(cx, cy, o=4, seed=0):
    r = np.random.RandomState(seed); out = 0; t = 0
    for k in range(o):
        g = r.rand(int(cy * 2 ** k) + 3, int(cx * 2 ** k) + 3).astype(np.float32); im = Image.fromarray(g).resize((W, H), Image.BICUBIC); out = out + np.asarray(im) * .5 ** k; t += .5 ** k
    return out / t
def over(bg, im, a): return bg * (1 - a[..., None]) + im * a[..., None]
def land(name, haze, hz_col, mul=(1, 1, 1), dy=0, amb=1.0):
    a = load(f'/tmp/po/{name}.png'); im = Image.fromarray((a * 255).astype(np.uint8)).resize((W, H), Image.BOX); a = np.asarray(im).astype(np.float32) / 255
    d = np.asarray(Image.open(f'/tmp/po/{name}_d.png').resize((W, H), Image.NEAREST)).astype(np.float32); d = d[..., 0] if d.ndim == 3 else d; d = d / (65535. if d.max() > 255 else 255.)
    f = 1 - np.exp(-d * haze); hzc = np.array(hz_col, np.float32) / 255
    c = np.clip(a[..., :3] * np.array(mul) * amb, 0, 1); c = c * (1 - f[..., None]) + hzc * f[..., None]
    if dy: c = np.roll(c, dy, 0); al = np.roll(a[..., 3], dy, 0); al[:max(dy,0)] = 0; al[H + min(dy, 0):] = a[-1, :, 3]; c[H + min(dy, 0):] = c[H + min(dy, 0) - 1]; return c, al
    return c, a[..., 3]
def fig(light, name, x, foot, h, tint=None, k=0., gain=1., flip=False):
    """x = middle, foot = y of the soles, h = height in pixels of a 1.8 m person"""
    im = Image.open(f'/tmp/po/r/{light}_{name}.png'); f = h / 735.
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    im = im.resize((round(760 * f), round(1160 * f)), Image.BOX); a = np.asarray(im).astype(np.float32) / 255
    al = a[..., 3]; c = np.clip(a[..., :3] * gain, 0, 1); c = c + .22 * (c - np.asarray(Image.fromarray((c * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6))) / 255)
    if tint is not None: c = lerp(c, np.array(tint, np.float32) / 255, k)
    x0 = round(x - 380 * f); y0 = round(foot - 985 * f)
    C = np.zeros((H, W, 3), np.float32); A = np.zeros((H, W), np.float32)
    ya, yb, xa, xb = max(0, y0), min(H, y0 + a.shape[0]), max(0, x0), min(W, x0 + a.shape[1])
    if yb > ya and xb > xa: C[ya:yb, xa:xb] = c[ya - y0:yb - y0, xa - x0:xb - x0]; A[ya:yb, xa:xb] = al[ya - y0:yb - y0, xa - x0:xb - x0]
    return np.clip(C, 0, 1), (A > .5).astype(np.float32)
def pixel(img, n=72):
    """few colours, ordered dither: the game's pixel look"""
    b = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - .47
    im = np.clip(img, 0, 1)
    q = Image.fromarray((im * 255).astype(np.uint8)).quantize(n, method=Image.MEDIANCUT, kmeans=3)
    d = np.clip(im + np.tile(b, (H // 4 + 1, W // 4 + 1))[:H, :W, None] * .035, 0, 1)
    return Image.fromarray((d * 255).astype(np.uint8)).quantize(palette=q, dither=0).convert('RGB')
def glow(img, x, y, r, col, k): return img + np.exp(-((XX - x) ** 2 + (YY - y) ** 2) / (2 * r * r))[..., None] * np.array(col) / 255 * k
def shade(img, y0, y1, col, k): return lerp(img, np.array(col, np.float32) / 255, (sm(y0, y1, YY) * k)[..., None])
def disc(img, x, y, r, col, soft=1.): return over(img, np.broadcast_to(np.array(col, np.float32) / 255, img.shape), np.clip((r - np.hypot(XX - x, YY - y)) / soft, 0, 1))
def clouds(img, y0, y1, col, k, seed, sx=2.0, sy=26, th=.5):
    n = noise(sx, sy, 4, seed); m = sm(th, th + .16, n) * sm(y0 - 30, y0 + 40, YY) * sm(y1 + 30, y1 - 40, YY) * k
    return lerp(img, np.array(col, np.float32) / 255, m[..., None])

def sundown():
    im = grad([(0, (44, 30, 66)), (.2, (112, 52, 84)), (.36, (206, 94, 72)), (.5, (250, 164, 92)), (.62, (255, 214, 150)), (1, (255, 214, 150))])
    im = clouds(im, 30, 330, (240, 132, 92), .55, 3); im = clouds(im, 60, 260, (74, 40, 76), .5, 8, 1.6, 20, .54)
    im = glow(im, 197, 300, 130, (255, 170, 90), .35); im = disc(im, 197, 300, 122, (255, 226, 160), 1.5)
    im = clouds(im, 300, 420, (246, 150, 96), .7, 5, 1.2, 40, .5)
    c, a = land('poster', 5.0, (240, 142, 92), (1.25, .95, .9), -44); im = over(im, c, a)
    H1 = (236, 138, 92)
    for n, x, top, h in [('Ines', 70, 318, 410), ('Tomas', 290, 336, 400), ('Mira', 22, 390, 400), ('Sefu', 342, 342, 410)]: im = over(im, *fig('dusk', n, x, top + h, h, tint=H1, k=.20))
    im = glow(im, 197, 560, 130, H1, .10)
    for n, x, top, h in [('Kaia', 34, 470, 430), ('Odile', 372, 408, 440)]: im = over(im, *fig('dusk', n, x, top + h, h, tint=H1, k=.10))
    im = over(im, *fig('dusk', 'Rook', 312, 446 + 450, 450, tint=H1, k=.05))
    im = over(im, *fig('dusk', 'Captain', 194, 262 + 590, 590, gain=1.08))
    return shade(im, 560, 790, (34, 16, 28), .94)
def sundown_wide():
    size(852, 393)
    im = grad([(0, (44, 30, 66)), (.25, (112, 52, 84)), (.45, (206, 94, 72)), (.62, (250, 164, 92)), (.76, (255, 214, 150)), (1, (255, 214, 150))])
    im = clouds(im, 10, 200, (240, 132, 92), .55, 3, 4, 12); im = clouds(im, 20, 130, (74, 40, 76), .5, 8, 3.4, 10, .54)
    im = glow(im, 440, 160, 120, (255, 170, 90), .35); im = disc(im, 440, 160, 112, (255, 226, 160), 1.5)
    im = clouds(im, 150, 230, (246, 150, 96), .7, 5, 2.6, 18, .5)
    c, a = land('posterw', 5.0, (240, 142, 92), (1.25, .95, .9)); im = over(im, c, a)
    H1 = (236, 138, 92)
    for n, x, top, h in [('Ines', 318, 92, 330), ('Tomas', 556, 84, 340), ('Mira', 170, 108, 330), ('Sefu', 690, 84, 350)]: im = over(im, *fig('dusk', n, x, top + h, h, tint=H1, k=.18))
    im = glow(im, 440, 300, 170, H1, .10)
    for n, x, top, h in [('Kaia', 244, 132, 370), ('Odile', 624, 116, 380)]: im = over(im, *fig('dusk', n, x, top + h, h, tint=H1, k=.08))
    im = over(im, *fig('dusk', 'Rook', 536, 158 + 400, 400, tint=H1, k=.04))
    im = over(im, *fig('dusk', 'Captain', 430, 46 + 560, 560, gain=1.08))
    return shade(im, 250, 392, (34, 16, 28), .9)
def halden_wide():
    size(852, 393)
    im = grad([(0, (70, 108, 150)), (.25, (130, 168, 188)), (.5, (232, 206, 170)), (.65, (255, 222, 172)), (1, (255, 222, 172))])
    im = clouds(im, 10, 170, (250, 226, 200), .75, 13, 3.6, 12, .5); im = disc(im, 660, 70, 28, (176, 200, 208), 1.2); im = disc(im, 653, 65, 27, (112, 152, 178), 3)
    c, a = land('haldenw', 4.0, (240, 198, 158), (1.12, 1.0, .92)); im = over(im, c, a)
    return shade(im, 330, 392, (34, 24, 20), .5)
def puffs(im, y0, y1, lit, dark, k, seed, sx, sy, th):
    """clouds with a lit underside and a darker top, crisp at the edge"""
    n = noise(sx, sy, 5, seed); b = sm(y0 - 25, y0 + 45, YY) * sm(y1 + 25, y1 - 45, YY); m = sm(th, th + .05, n * (.55 + .45 * b)) * k
    up = np.roll(n, -5, 0); g = sm(-.03, .05, n - up)
    return over(im, lerp(np.array(dark, np.float32) / 255, np.array(lit, np.float32) / 255, g[..., None]), m)
def vista(w=393, h=852, name='sunset', hz=.60, sx=.47, r=30, cs=1., sy=None):
    size(w, h)
    im = grad([(0, (38, 30, 70)), (hz * .30, (92, 48, 92)), (hz * .58, (184, 80, 84)), (hz * .82, (240, 140, 84)), (hz, (255, 208, 130)), (1, (255, 208, 130))])
    X0, Y0 = sx * w, (sy or hz) * h - (0 if sy else r * .5)
    im = glow(im, X0, Y0, r * 4.6, (255, 150, 70), .34)
    st = rs.rand(h, w) > .9978; im[st & (YY < hz * h * .30)] = np.array([226, 208, 230]) / 255
    im = puffs(im, h * .02, hz * h * .55, (238, 128, 98), (112, 58, 98), .85, 23, 1.9 * cs, 13, .50)
    im = puffs(im, hz * h * .50, hz * h * .86, (255, 184, 112), (206, 98, 86), .9, 9, 1.5 * cs, 24, .50)
    im = disc(im, X0, Y0, r, (255, 240, 190), 1.2)
    c, a = land(name, 4.2, (246, 156, 96), (1.12, 1.0, 1.0)); im = over(im, c, a)
    im = glow(im, X0, hz * h, r * 3.2, (255, 150, 70), .16)
    return shade(im, h * .80, h, (30, 14, 26), .6)
def vista_wide(): return vista(852, 393, 'sunsetw', .64, .492, 30, 2., .43)
def montage():
    im = grad([(0, (10, 16, 38)), (.3, (22, 40, 78)), (.55, (44, 84, 122)), (.75, (112, 130, 140)), (1, (150, 130, 120))])
    st = rs.rand(H, W) > .9968; im[st & (YY < 460)] = (np.array([200, 220, 255]) / 255)
    im = disc(im, 196, 268, 138, (196, 214, 226), 1.2)
    n = noise(5, 11, 4, 12); on = np.hypot(XX - 196, YY - 268) < 137
    im = np.where(on[..., None], lerp(np.array([150, 176, 200]) / 255, np.array([222, 230, 230]) / 255, sm(.36, .62, n)[..., None]) * (1 - .55 * sm(20, 190, (XX - 196) * .6 + (YY - 268) * .8))[..., None], im)
    im = clouds(im, 230, 420, (40, 62, 98), .75, 21, 1.4, 24, .48)
    c, a = land('poster', 5.0, (92, 122, 150), (.42, .62, 1.05), 40); im = over(im, c, a)
    B = (70, 104, 146)
    for n, x, top, h in [('Ines', 112, 262, 440), ('Tomas', 268, 250, 440), ('Mira', 40, 284, 450), ('Sefu', 334, 262, 470)]: im = over(im, *fig('night', n, x, top + h, h, tint=B, k=.20))
    for n, x, top, h in [('Kaia', 34, 384, 520), ('Odile', 366, 348, 520)]: im = over(im, *fig('night', n, x, top + h, h, tint=B, k=.08))
    im = over(im, *fig('night', 'Rook', 318, 430 + 540, 540, tint=B, k=.03))
    im = over(im, *fig('night', 'Captain', 186, 290 + 760, 760, gain=1.15))
    im = glow(im, 196, 860, 170, (255, 120, 40), .20)
    r = np.random.RandomState(5)
    for _ in range(70):
        x, y = int(r.normal(196, 95)), int(r.uniform(330, 840))
        if 0 <= x < W - 1: im[y, x] = np.array([255, 170 + r.randint(60), 80]) / 255
    return shade(im, 640, 850, (16, 10, 18), .85)
def storm():
    im = grad([(0, (112, 88, 78)), (.3, (172, 124, 92)), (.55, (224, 168, 112)), (.75, (232, 184, 130)), (1, (180, 120, 80))])
    im = glow(im, 96, 250, 120, (255, 220, 150), .35); im = disc(im, 96, 250, 26, (255, 240, 200), 3)
    n = noise(3.2, 6, 5, 31); wall = sm(.0, .07, n * .30 + (XX / W) * .62 + (YY / H) * 1.25 - .98); w2 = noise(5, 10, 5, 33)
    im = lerp(im, lerp(np.array([92, 54, 40]) / 255, np.array([204, 132, 84]) / 255, sm(.3, .7, w2)[..., None]), (wall * .92)[..., None])
    c, a = land('poster', 9.0, (206, 148, 100), (1.15, 1.0, .95), 10); im = over(im, c, a)
    D = (206, 146, 98)
    for n, x, top, h in [('Mira', 20, 446, 232), ('Ines', 58, 424, 246), ('Tomas', 322, 372, 290), ('Sefu', 378, 388, 285)]: im = over(im, *fig('storm', n, x, top + h, h, tint=D, k=.42))
    im = clouds(im, 520, 700, (222, 164, 112), .5, 44, 1.5, 14, .42)
    for n, x, top, h in [('Kaia', 94, 440, 290), ('Odile', 356, 436, 300)]: im = over(im, *fig('storm', n, x, top + h, h, tint=D, k=.20))
    im = clouds(im, 640, 760, (222, 160, 108), .45, 45, 1.5, 14, .42)
    im = over(im, *fig('storm', 'Rook', 296, 404 + 372, 372, tint=D, k=.07))
    im = over(im, *fig('storm', 'Captain', 186, 318 + 500, 500, gain=1.1))
    im = clouds(im, 720, 860, (214, 150, 100), .75, 46, 1.6, 12, .4)
    r = np.random.RandomState(6)
    for _ in range(150):
        x, y, l = r.randint(W), r.randint(260, H), r.randint(3, 16); im[y, x:x + l] = lerp(im[y, x:x + l], np.array([255, 214, 160]) / 255, .4)
    return shade(im, 700, 850, (52, 26, 20), .8)
def halden():
    im = grad([(0, (70, 108, 150)), (.25, (130, 168, 188)), (.45, (232, 206, 170)), (.6, (255, 222, 172)), (1, (255, 222, 172))])
    im = clouds(im, 40, 330, (250, 226, 200), .75, 13, 1.7, 22, .5); im = disc(im, 300, 120, 34, (176, 200, 208), 1.2); im = disc(im, 292, 114, 33, (112, 152, 178), 3)
    c, a = land('halden', 4.0, (240, 198, 158), (1.12, 1.0, .92)); im = over(im, c, a)
    return shade(im, 700, 850, (34, 24, 20), .6)
if __name__ == '__main__':
    for n in (sys.argv[1:] or ['sundown', 'montage', 'storm', 'halden', 'sundown_wide', 'halden_wide']):
        pixel(globals()[n]()).save(f'/tmp/po/{n}_px.png', optimize=True)
