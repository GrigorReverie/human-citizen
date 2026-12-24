"""Drop the parts of a baked ship's top-down outline (<name>_hb.png) that its corner picture never shows.

The top/bottom capture passes of tools/bake_ship_sprite.gd see some pieces the 3/4 picture does not
(torn gear legs, stray plates of the wreck). Those pieces cast shadows and block walking where the player
sees open ground (Grigor 12-24: "colliding with the shadow and not the wreck"). A low cell (underside < 2 m)
counts as shown when, looking at its body-height points from the corner camera, the picture's own baked
height there matches (the picture shows that very point). Cells whose points the picture shows as ground
or something lower are dropped; islands of the outline the picture never shows are dropped whole.

python3 tools/clean_ship_hb.py brask_wreck   (run from godot-game/game; rewrites pixel/ships/<name>_hb.png)
"""
import json, sys
import numpy as np
from PIL import Image

MPP, TOP_MPP, PITCH, YAW, TOL = 0.06, 0.08, 35.0, -45.0, 0.6


def main(name: str) -> None:
    base = "pixel/ships/"
    hb = np.array(Image.open(base + name + "_hb.png").convert("RGBA"))
    nh = np.array(Image.open(base + name + "_nh.png").convert("RGBA"))
    d = json.load(open(base + "ships.json"))[name]
    ax, ay = d["anchor"]
    th = d["height_m"]
    p, y = np.radians(PITCH), np.radians(YAW)
    back = np.array([np.sin(y) * np.cos(p), np.sin(p), np.cos(y) * np.cos(p)])
    right = np.cross([0.0, 1.0, 0.0], back)
    right /= np.linalg.norm(right)
    cu = np.cross(back, right)
    H, W = hb.shape[:2]
    cover = hb[..., 3] > 127
    jj, ii = np.nonzero(cover & (hb[..., 1].astype(float) * 24 / 255 < 2.0))
    wx = (ii + 0.5 - W / 2) * TOP_MPP
    wz = (jj + 0.5 - H / 2) * TOP_MPP
    top = hb[jj, ii, 0] / 255 * 24
    ch, cw = nh.shape[:2]
    seen = np.zeros(len(ii), bool)
    hidden = np.zeros(len(ii), bool)
    for hy in (0.3, 0.8, 1.3, 1.8):
        hh = np.minimum(hy, top)
        P = np.stack([wx, hh, wz], 1)
        xi = np.round(ax + (P @ right) / MPP).astype(int)
        yi = np.round(ay - (P @ cu) / MPP).astype(int)
        ok = (xi >= 0) & (yi >= 0) & (xi < cw) & (yi < ch)
        al = np.zeros(len(ii), bool)
        vh = np.zeros(len(ii))
        al[ok] = nh[yi[ok], xi[ok], 3] > 127
        vh[ok] = nh[yi[ok], xi[ok], 2] / 255 * th
        seen |= al & (np.abs(vh - hh) < TOL)
        hidden |= al & (vh > hh + TOL)
    cand = np.zeros((H, W), bool)
    cand[jj[~seen & ~hidden], ii[~seen & ~hidden]] = True
    seen_map = np.zeros((H, W), bool)
    seen_map[jj[seen], ii[seen]] = True
    from scipy import ndimage
    g0 = hb[..., 1] == 0
    flat = hb[..., 0].astype(float) * 24 / 255 < 0.3
    drop = np.zeros((H, W), bool)
    # unseen pieces go only when they are the stray kind: flat on the ground, or columns standing right on it
    # (underside exactly 0 all over); a hull's own slanted underside can miss the picture test by a little
    lab, n = ndimage.label(cand)
    for k in range(1, n + 1):
        m = lab == k
        if flat[m].all() or g0[m].mean() > 0.9:
            drop |= m
    # islands of the outline with no shown point at all go whole (they hide behind the hull, same pieces)
    lab, n = ndimage.label(cover & ~drop)
    sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    big = 1 + int(np.argmax(sizes))
    for k in range(1, n + 1):
        if k != big and not seen_map[lab == k].any():
            drop |= lab == k
    hb[drop] = 0
    Image.fromarray(hb).save(base + name + "_hb.png")
    print(name, "dropped", int(drop.sum()), "of", int(cover.sum()), "cells")


if __name__ == "__main__":
    main(sys.argv[1])
