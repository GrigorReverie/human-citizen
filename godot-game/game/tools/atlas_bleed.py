"""Bleed sprite atlases into their transparent pixels (V3 fix 2026-12-20, Grigor's phone test: bright outlines on
bushes and rocks at night).

The game samples atlases with linear filtering + mipmaps, so a sprite's edge pixel is mixed with the transparent
pixel next to it. Those held black colour, a flat normal and, in the Gemini sprite atlases, a glow mask of 1 (nh alpha
0 = "lit window"), so every bush and rock got a thin lamp-coloured rim as night fell. This copies each sprite's own
edge values outwards into the clear area (colour RGB and the whole nh texel, glow off), alpha stays 0.

python3 tools/atlas_bleed.py <col.png> [<col.png> ...]     (the matching *_nh.png is done with it)
"""
import sys
import numpy as np
from PIL import Image


def bleed(col, nh, steps=10):
    """col, nh: uint8 RGBA arrays (same size). Returns bled copies; alpha of col is untouched."""
    a = col[..., 3] >= 128
    c = col[..., :3].astype(np.float32)
    n = nh.astype(np.float32).copy()
    have = a.copy()
    c[~have] = 0
    n[~have] = 0
    for _ in range(steps):
        acc_c = np.zeros_like(c)
        acc_n = np.zeros_like(n)
        cnt = np.zeros(have.shape, np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                h = np.roll(np.roll(have, dy, 0), dx, 1)
                acc_c += np.roll(np.roll(c, dy, 0), dx, 1) * h[..., None]
                acc_n += np.roll(np.roll(n, dy, 0), dx, 1) * h[..., None]
                cnt += h
        grow = (~have) & (cnt > 0)
        if not grow.any():
            break
        c[grow] = acc_c[grow] / cnt[grow][:, None]
        n[grow] = acc_n[grow] / cnt[grow][:, None]
        have |= grow
    out_c = col.copy()
    out_c[..., :3] = np.where(a[..., None], col[..., :3], np.clip(c + 0.5, 0, 255).astype(np.uint8))
    out_n = nh.copy()
    bn = np.clip(n + 0.5, 0, 255).astype(np.uint8)
    out_n = np.where(a[..., None], nh, bn)
    out_n[..., 3] = np.where(a, nh[..., 3], 255)        # the clear area never glows
    return out_c, out_n


def bleed_files(col_path, nh_path=None):
    nh_path = nh_path or col_path.replace("_col", "_nh")
    col = np.array(Image.open(col_path).convert("RGBA"))
    nh = np.array(Image.open(nh_path).convert("RGBA"))
    c2, n2 = bleed(col, nh)
    Image.fromarray(c2).save(col_path)
    Image.fromarray(n2).save(nh_path)


if __name__ == "__main__":
    for p in sys.argv[1:]:
        bleed_files(p)
        print("bled", p)
