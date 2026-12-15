"""Painted + thin lines pass: banded light (warm lit / neutral mid / cool violet shade), brushy Kuwahara,
thin warm-dark outlines from depth + normal + silhouette, soft violet contact shadow, lamp glow."""
import sys, json, numpy as np
from PIL import Image
from scipy import ndimage as nd

def load(p, bits16=False):
    import png
    r = png.Reader(filename=p); w, h, rows, meta = r.asDirect()
    a = np.vstack([np.asarray(row, np.float32) for row in rows]).reshape(h, w, meta['planes'])
    if meta['planes'] == 3: a = np.dstack([a, np.full((h, w), 2 ** meta['bitdepth'] - 1, np.float32)])
    return a / (2 ** meta['bitdepth'] - 1)

def srgb2lin(c): return np.where(c > .04045, ((c + .055) / 1.055) ** 2.4, c / 12.92)
def lin2srgb(c): c = np.clip(c, 0, 1); return np.where(c > .0031308, 1.055 * c ** (1 / 2.4) - .055, 12.92 * c)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def hexc(h): return np.array([int(h[i:i+2], 16) / 255 for i in (1, 3, 5)], np.float32)

def kuwahara(img, r):
    out = np.zeros_like(img); best = np.full(img.shape[:2], 1e9, np.float32)
    lum = img.mean(2); k = r + 1
    mean = np.stack([nd.uniform_filter(img[..., c], k) for c in range(3)], -1)
    m2 = nd.uniform_filter(lum * lum, k); m1 = nd.uniform_filter(lum, k); var = m2 - m1 * m1
    h = r // 2 + 0
    for dy in (-h, h):
        for dx in (-h, h):
            v = np.roll(var, (dy, dx), (0, 1)); mm = np.roll(mean, (dy, dx), (0, 1))
            sel = v < best; best = np.where(sel, v, best); out[sel] = mm[sel]
    return out

PAL = dict(nightred=("#1a0a10", "#5a181b", "#e04a34", .9), alert=("#2a0b10", "#8c2219", "#ff6440", 1.0),
           eng=("#1e170a", "#7a5a1c", "#ffd060", 1.0))   # engineering: steady yellow room light (2026-12-14)
def paint(d, mode, outdir=None):
    info = json.load(open(d + '/info.json'))
    B = load(d + '/beauty.png'); A = load(d + '/alb.png'); Nn = load(d + '/nrm.png'); D = load(d + '/dep.png')
    mask = A[..., 3]; res = info.get('paint_res', mask.shape[0]); ppm = info['ppm']
    alb = srgb2lin(A[..., :3]); bea = srgb2lin(B[..., :3])
    light = bea / np.maximum(alb, .02); light = np.clip(light, 0, 4)
    L = light.mean(2)
    tint = light / np.maximum(L[..., None], 1e-3); tint = 1 + (tint - 1) * .55
    m_ = mask > .5
    ex = np.percentile(L[m_], 92) if m_.any() else 1.0
    L = L / max(ex, 1e-4) * .85
    tint = np.ones_like(tint)
    t1 = ss(.2, .27, L); t2 = ss(.5, .6, L); t3 = ss(1.05, 1.25, L)
    sh_, md_, lt_, gain = PAL[mode]
    shade = hexc(sh_) ** 2.2 * 2.2; mid = hexc(md_) ** 2.2 * 1.6; lit = hexc(lt_) ** 2.2 * 1.0
    light = light / max(ex, 1e-4) * .85 * gain
    band = shade * (1 - t1[..., None]) + mid * (t1 - t2)[..., None] + lit * t2[..., None]
    band = band * tint
    col = alb * band * .82 + alb * light * .18
    col = col + t3[..., None] * .10 * hexc(lt_)
    import os
    if os.path.exists(d + '/glow.png'):
        G = srgb2lin(load(d + '/glow.png')[..., :3])
        col = np.maximum(col, G * 1.0)
        bloom = np.stack([nd.gaussian_filter(G[..., c], res / 160) for c in range(3)], -1)
    else: bloom = None
    # cavity: convex edges catch light (worn paint), creases gather grime
    if 'R' in info:
        Rm = np.array(info['R'], np.float32)  # columns: right, up, back
        n_ = Nn[..., :3] * 2 - 1
        sx = n_ @ Rm[0]; sy = n_ @ Rm[1]
        div = np.gradient(sx, axis=1) - np.gradient(sy, axis=0)
        div = nd.gaussian_filter(div, .8) * mask
        cvx = ss(.08, .35, div); ccv = ss(.08, .35, -div)
        col = col * (1 - .35 * ccv[..., None]) + (hexc(lt_) ** 2.2 * .5 - col) * (.25 * cvx[..., None])
    col = lin2srgb(col)
    # brushy paint
    r = max(2, int(res / 330))
    col = kuwahara(col, r)
    rng = np.random.default_rng(7)
    nz = nd.gaussian_filter(rng.standard_normal(mask.shape).astype(np.float32), res / 300)
    nz = nz / (np.abs(nz).max() + 1e-6)
    streak = nd.gaussian_filter(rng.standard_normal(mask.shape).astype(np.float32), (res / 70, res / 800))
    streak = streak / (np.abs(streak).max() + 1e-6)
    col = col * (1 + .05 * nz[..., None] + .07 * streak[..., None])
    # thin lines
    dep = D[..., 0] * 100.0  # metres
    gx = nd.sobel(dep, 1); gy = nd.sobel(dep, 0); dg = np.hypot(gx, gy) / 8 * ppm  # metres per metre-ish
    de = ss(.06, .2, np.hypot(gx, gy) / 8) * mask
    n = Nn[..., :3] * 2 - 1
    ne = np.zeros_like(mask)
    for ax in (0, 1):
        dn = np.abs(np.diff(n, axis=ax, prepend=np.take(n, [0], axis=ax))).sum(2)
        ne = np.maximum(ne, dn)
    ne = ss(.35, .7, ne) * mask
    sil = ss(.15, .5, np.abs(nd.sobel(mask, 0)) + np.abs(nd.sobel(mask, 1)))
    w = max(1, int(round(res / 1100)))
    outer = nd.grey_dilation(np.maximum(sil, de), size=(w + 1, w + 1))
    inner = ne if w <= 1 else nd.grey_dilation(ne, size=(w, w))
    line = np.maximum(outer * .9, inner * .62)
    line = nd.gaussian_filter(line, .55)
    ink = hexc('#2a211a')
    col = col * (1 - line[..., None]) + ink * line[..., None]
    alpha = np.clip(np.maximum(mask, outer * .9), 0, 1)
    # contact shadow (from the catcher), violet, softened
    sh = np.clip(B[..., 3] - mask, 0, 1)
    sh = nd.median_filter(sh, 5)  # kill isolated catcher speckles (GPU noise)
    sh = np.where(sh < .06, 0, sh)
    sh = nd.gaussian_filter(sh, res / 600) * .55
    if bloom is not None:
        col = 1 - (1 - col) * (1 - np.clip(lin2srgb(bloom) * .55, 0, 1))
    shc = hexc('#3a3352')
    out_a = alpha + sh * (1 - alpha)
    out_c = (col * alpha[..., None] + shc * (sh * (1 - alpha))[..., None]) / np.maximum(out_a[..., None], 1e-4)
    rgba = np.dstack([np.clip(out_c, 0, 1), np.clip(out_a, 0, 1)])
    im = Image.fromarray((rgba * 255).astype(np.uint8), 'RGBA')
    im.save((outdir or d) + f"/{info['name']}_{mode}_painted.png")
    return im, info

if __name__ == '__main__':
    paint(sys.argv[1], sys.argv[2])
