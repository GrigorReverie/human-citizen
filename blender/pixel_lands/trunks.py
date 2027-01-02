"""The top-down height card of a tree: what stands under its crown is its trunk, and the trunk alone.

A card holds two heights a square: how high it goes (R) and where that begins (G). Everything between is solid to the sun. The
roots that fan out at a big tree's foot are low, but with the crown over them their squares read solid from the ground to the
crown: a star of walls, and the sun drew it as long bars of light across the shade. Here those squares take the crown's own
underside, and the heart of the trunk (hollow in the card, its underside being the crown's) is filled.

  python3 trunks.py <lands.json or *_pieces.json> ...     puts the cards of a library right where they lie
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

GAME = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot-game/game"))


FRONDS = ("palm", "treefern")      # single leaves from the top of a stem: their undersides are what the card lacks


def fronds(t, rng, size):
    """a palm: every leaf is a thin thing up there, and the stem alone comes down"""
    top, on = t[..., 0] / 255.0 * rng, t[..., 3] > 127
    m = size / t.shape[1]
    g = np.mgrid[0:t.shape[0], 0:t.shape[1]].astype(float)
    i, j = ndimage.center_of_mass(on)
    i, j = ndimage.center_of_mass(np.where(on & (np.hypot(g[0] - i, g[1] - j) * m < 1.0), top, 0))      # (where the leaves meet)
    trunk = on & (np.hypot(g[0] - i, g[1] - j) * m < 0.22)
    low = on & (top < 0.35 * rng)                       # (the stem's foot, a fallen leaf: neither hangs)
    out = t.copy()
    out[..., 1] = np.where(on & ~trunk, np.clip((top - 0.9) / rng * 255, 0, 255), 0)
    for c in (0, 1, 3):
        out[..., c][low & ~trunk] = 0
    return out, 0.22, int((on & ~trunk).sum())


def one_trunk(t, rng, size, name=""):
    """t: the card (h, w, 4) uint8. rng: metres at 255, size: metres across. Returns (card, trunk radius in m, squares put right),
    or None when it is no crown on a trunk (a bush, a fir down to the ground, a palm's loose leaves)"""
    if rng < 2.5:
        return None
    if any(k in name for k in FRONDS):
        return fronds(t, rng, size)
    if rng < 3.5:
        return None
    top, und = t[..., 0] / 255.0 * rng, t[..., 1] / 255.0 * rng
    on = t[..., 3] > 127
    m = size / t.shape[1]
    hang = on & (und > 1.2)
    if not hang.any():
        return None
    und_c = float(np.median(und[hang]))
    foot = on & (und < max(0.6, 0.6 * und_c)) & (top > 0.45 * rng)
    lab, n = ndimage.label(foot, np.ones((3, 3)))
    if n == 0:
        return None
    g = np.mgrid[0:t.shape[0], 0:t.shape[1]].astype(float)
    d = np.hypot(g[0] - t.shape[0] / 2, g[1] - t.shape[1] / 2)
    near = lab == lab[foot & (d == d[foot].min())][0]
    full = ndimage.binary_fill_holes(ndimage.binary_closing(np.pad(near, 9), iterations=2))[9:-9, 9:-9]
    if d[foot].min() * m > 1.5 or near.sum() * m * m > 30.0 or (hang & ~full).sum() < 0.3 * on.sum():
        return None
    c = ndimage.center_of_mass(full)
    d = np.hypot(g[0] - c[0], g[1] - c[1])
    r = 1.0
    while r < 40 and full[(d >= r - 1) & (d < r + 1)].mean() > 0.85:
        r += 0.5
    r = max(r, 0.14 / m, 0.75 * float(np.sqrt(full.sum() / np.pi)) if near.sum() * m * m > 4.0 else 0.0)
    # the crown: its ragged rim closed by two squares; its underside where a picture saw one (the squares of the rim that none saw
    # read nought: walls from the leaves to the ground), smooth, and no thinner than a leafy bough is deep
    crown = hang & ~ndimage.binary_dilation(full, iterations=2) & (und > 0.6 * und_c)
    whole = ndimage.binary_closing(np.pad(on, 6), iterations=3)[6:-6, 6:-6] | on
    i = ndimage.distance_transform_edt(~crown, return_distances=False, return_indices=True)
    u = ndimage.uniform_filter(ndimage.median_filter(und[i[0], i[1]], 7), 3)
    j = ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True)
    h = np.maximum(top[j[0], j[1]], u + 1.0)
    u = np.maximum(np.minimum(u, h - 1.8), 0.55 * und_c)
    trunk = (d <= r) & whole
    u[trunk] = 0.0
    out = t.copy()
    out[..., 0] = np.where(whole, np.clip(h / rng * 255, 0, 255), 0)
    out[..., 1] = np.where(whole, np.clip(u / rng * 255, 0, 255), 0)
    out[..., 3] = np.where(whole, 255, t[..., 3])
    return out, round(r * m, 2), int((on & (und < 0.6) & ~trunk).sum())


def main():
    for f in (a for a in sys.argv[1:] if a != "--look"):
        lib, sheets = json.load(open(f))["pieces"], {}
        for n, e in lib.items():
            if e.get("kind") != "tree" or "top" not in e or not isinstance(e["top"], dict):
                continue
            p = os.path.join(GAME, e["top"]["img"][6:])
            if p not in sheets:
                sheets[p] = [np.array(Image.open(p).convert("RGBA")), False]
            x, y, w, h = e["top"].get("rect", [0, 0, sheets[p][0].shape[1], sheets[p][0].shape[0]])
            r = one_trunk(sheets[p][0][y:y + h, x:x + w], e["top"]["range"], e["top"]["size"][0], n)
            if r is not None:
                sheets[p][0][y:y + h, x:x + w] = r[0]
                sheets[p][1] = sheets[p][1] or r[2] > 0
                print(n, "trunk %.2f m, %d squares of root and hollow put right" % r[1:])
        if "--look" not in sys.argv:
            for p, (a, new) in sheets.items():
                if new:
                    Image.fromarray(a).save(p)


if __name__ == "__main__":
    main()
