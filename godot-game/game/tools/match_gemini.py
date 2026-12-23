# V3 (Grigor 2026-12-23: keep the Gemini pieces, "the blender ones are too simple", but match them to the game):
# a pass over the Gemini atlases (pixel/atlas desert + forest, after tools/pixel_pieces.py and tools/repack_atlas.py)
# that keeps every painted detail and changes three things so they sit with the game's own Blender pieces:
#  1. light: the big painted light and dark (Gemini's own sun from the upper left) is taken out further, so the live
#     sun does the lighting; small painted detail (cracks, needles, bark) stays as it is
#  2. colour: each kind's mean colour moves toward the game's pieces of that kind (rock from pink-red to the game's
#     ochre sandstone, forest greens lighter and greener, desert scrub a touch lighter); the spread round the mean,
#     i.e. the detail, is kept
#  3. shadows: rocks, landmarks, props and debris get a straight-down height card built from the picture's own outline
#     (top/<id>_hb.png, the same card format the Blender pieces use), so they cast their true shape at any sun angle
#     instead of a round blob; normals are steepened so the live sun gives a clear lit side and shadow side
# The pictures keep their size and place in the atlas (no repack needed). Run it on the unmatched atlases:
#   python3 tools/match_gemini.py <dir with unmatched pieces.json + atlases> pixel/atlas
import json
import math
import os
import shutil
import sys

import numpy as np
from PIL import Image
from scipy import ndimage
from skimage.color import rgb2lab, lab2rgb

PITCH = math.radians(35.0)
TOP_MPP = 0.08
RIGHT = np.array([0.70711, 0.70711])       # camera right on the ground (x, z): the valley camera sits south-west
FWD = np.array([0.70711, -0.70711])        # away from the camera on the ground (x, z), looking north-east

# target mean LAB per group, measured on the game's Blender pieces (nat_/geo_/cny_/dsr_/fn_/for_/wd_), and how far
# (0..1) the Gemini mean moves toward it
WARM_ROCK = ((52.0, 9.8, 24.5), (0.45, 0.8, 0.5))
GREY_ROCK = ((51.0, -3.0, 5.0), (0.4, 0.3, 0.3))
DESERT_PLANT = ((58.0, -7.0, 16.0), (0.5, 0.35, 0.3))
FOREST_GREEN = ((42.0, -16.0, 18.0), (0.55, 0.45, 0.35))
WOOD = ((40.0, 5.5, 15.5), (0.4, 0.3, 0.2))
FOREST_SHEET = "sprites-forest"
DELIGHT = 0.55          # extra share of the big painted shading taken out (the look pass already took 40 %)
NORMAL_K = 1.5          # steeper normals: the live sun reads the form


def group(name, d):
    kind = d["kind"]
    src = d.get("source", "")
    forest = FOREST_SHEET in src
    lab = d["_mean"]
    if kind in ("rock", "landmark", "ground") and lab[1] > 8.0:
        return WARM_ROCK
    if kind in ("rock", "landmark", "ground"):
        return GREY_ROCK
    if kind in ("tree", "plant"):
        if forest and lab[1] < 4.0:
            return FOREST_GREEN
        if lab[1] < 4.0:
            return DESERT_PLANT
        return WOOD
    if kind in ("prop", "debris"):
        return WOOD if lab[1] > 3.0 and lab[2] > 10.0 else None
    return None


def match_colour(col, d):
    rgb = col[..., :3].astype(np.float32)
    am = col[..., 3] > 128
    if am.sum() < 16:
        return col
    lum = rgb @ np.array([0.3, 0.59, 0.11], np.float32)
    w = ndimage.gaussian_filter(am.astype(np.float32), 6)
    blur = ndimage.gaussian_filter(np.where(am, lum, 0), 6) / np.maximum(w, 1e-3)
    big = np.clip(blur / max(lum[am].mean(), 1.0), 0.6, 1.7)
    rgb = rgb / big[..., None] ** (DELIGHT * 0.5 if d["atlas"] == "market" else DELIGHT)
    lab = rgb2lab(np.clip(rgb / 255.0, 0, 1))
    d["_mean"] = lab[am].mean(0)
    g = None if d["atlas"] == "market" else group(d["_name"], d)     # market pieces keep their own colours
    if g is not None:
        tgt, k = g
        m = lab[am].mean(0)
        for c in range(3):
            lab[..., c] += (tgt[c] - m[c]) * k[c]
    out = np.clip(lab2rgb(lab) * 255.0, 0, 255)
    res = col.copy()
    res[..., :3] = out.astype(np.uint8)
    return res


def steepen(nh):
    n = nh.astype(np.float32)
    nx = (n[..., 0] / 255.0 - 0.5) * 2.0 * NORMAL_K
    ny = (n[..., 1] / 255.0 - 0.5) * 2.0 * NORMAL_K
    ln = np.sqrt(nx * nx + ny * ny)
    s = np.where(ln > 0.92, 0.92 / np.maximum(ln, 1e-6), 1.0)
    out = nh.copy()
    out[..., 0] = np.clip((nx * s * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[..., 1] = np.clip((ny * s * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    return out


def top_card(col, d):
    """straight-down heights from the picture's outline: each picture column (along the camera's right) stands as a
    ridge as tall as its skyline, as deep as its ground contact shows (at least the footprint), rounded for rocks,
    sheer for landmarks. R = top height / range, G = underside height / range (0 = solid to the ground), A = coverage, rows north at the top, columns east (game axes)."""
    am = col[..., 3] > 128
    h_px, w_px = am.shape
    mpp = float(d["m_per_px"])
    ax, ay = d["anchor"]
    rng = max(float(d["height_m"]) * 1.05, 0.5)
    kind = d["kind"]
    sp, cp = math.sin(PITCH), math.cos(PITCH)
    cols = np.where(am.any(0))[0]
    if len(cols) == 0:
        return None, 0, rng
    foot = max(float(d.get("footprint_r", 0.5)), 0.3)
    width = (cols.max() - cols.min() + 1) * mpp
    # how deep the shape runs away from the camera: what its ground contact shows, at least a share of its width
    # (rocks are about as deep as wide, an arch or a cliff band about a third)
    min_dep = max(foot * 0.55, width * (0.17 if kind == "landmark" else 0.38))
    uc = ((cols.max() + cols.min() + 1) * 0.5 - ax) * mpp
    hw = width * 0.5
    us, hs, ds, cs, lows = [], [], [], [], []
    for x in cols:
        ys = np.where(am[:, x])[0]
        u = (x + 0.5 - ax) * mpp
        top = (ay - ys.min()) * mpp                    # skyline above the ground point (m on screen)
        near = max((ys.max() - ay) * mpp / sp, 0.0)     # ground contact in front of the ground point (m)
        e = max(math.sqrt(max(1.0 - ((u - uc) / hw) ** 2, 0.0)), 0.35)    # the plan rounds off at the ends
        dep = max(near, min_dep) * e                    # half depth
        cen = -near + dep                               # the body runs back from its front contact
        far = cen + dep
        hh = (top - far * sp) / cp if kind == "landmark" else (top - max(cen, 0.0) * sp) / cp
        # the underside: if the column is see-through just above its ground contact (under an awning, a span,
        # between legs), the lowest picture part above that gap; G of the card, for a two-layer height buffer
        low = 0.0
        col_m = am[ys.min():ys.max() + 1, x]
        holes = np.where(~col_m)[0]
        if len(holes) and holes.max() > len(col_m) * 0.5:
            first_gap_top = ys.min() + holes.min()
            low = max((ay - first_gap_top) * mpp / cp, 0.0) if (ys.max() - (ys.min() + holes.max())) < 6 else 0.0
        us.append(u)
        hs.append(min(max(hh, 0.0), float(d["height_m"])))
        lows.append(min(low, hs[-1]))
        ds.append(dep)
        cs.append(cen)
    us, hs, ds, cs, lows = np.array(us), np.array(hs), np.array(ds), np.array(cs), np.array(lows)
    hs = ndimage.uniform_filter1d(hs, 3)
    ds = ndimage.uniform_filter1d(ds, 5)
    cs = ndimage.uniform_filter1d(cs, 5)
    span = max(np.abs(us).max(), (np.abs(cs) + ds).max()) + 1.0
    n = int(math.ceil(span * 2 / TOP_MPP / 4.0)) * 4
    c = (np.arange(n) + 0.5 - n / 2) * TOP_MPP
    X, Z = np.meshgrid(c, c)                           # columns east (+x), rows south (+z): row 0 = north
    U = X * RIGHT[0] + Z * RIGHT[1]
    V = X * FWD[0] + Z * FWD[1]
    order = np.argsort(us)
    H = np.interp(U, us[order], hs[order], left=0, right=0)
    D = np.interp(U, us[order], ds[order], left=0, right=0)
    Cn = np.interp(U, us[order], cs[order], left=0, right=0)
    inside = (np.abs(V - Cn) < D) & (U >= us.min()) & (U <= us.max())
    f = np.clip(1.0 - ((V - Cn) / np.maximum(D, 1e-3)) ** 2, 0, 1)
    H = H * f ** (0.08 if kind == "landmark" else 0.45)
    L = np.minimum(np.interp(U, us[order], lows[order], left=0, right=0), H)
    cov = inside & (H > 0.05)
    img = np.zeros((n, n, 4), np.uint8)
    img[..., 0] = np.clip(H / rng * 255.0, 0, 255).astype(np.uint8)
    img[..., 1] = np.clip(L / rng * 255.0, 0, 255).astype(np.uint8)
    img[..., 3] = np.where(cov, 255, 0).astype(np.uint8)
    return img, n, rng


def main():
    src, out = sys.argv[1], sys.argv[2]
    lib = json.load(open(os.path.join(src, "pieces.json")))
    os.makedirs(os.path.join(out, "top"), exist_ok=True)
    for at, a in lib["atlases"].items():
        col = np.asarray(Image.open(os.path.join(src, os.path.basename(a["col"]))).convert("RGBA")).copy()
        nh = np.asarray(Image.open(os.path.join(src, os.path.basename(a["nh"]))).convert("RGBA")).copy()
        for name, d in lib["pieces"].items():
            if d["atlas"] != at:
                continue
            x, y, w, h = d["rect"]
            d["_name"] = name
            # the border round each picture (copied by the repack for filtering) gets the same change
            bx0, by0 = max(x - 4, 0), max(y - 4, 0)
            bx1, by1 = min(x + w + 4, col.shape[1]), min(y + h + 4, col.shape[0])
            col[by0:by1, bx0:bx1] = match_colour(col[by0:by1, bx0:bx1], d)
            nh[by0:by1, bx0:bx1] = steepen(nh[by0:by1, bx0:bx1])
            if d["kind"] in ("rock", "landmark", "prop", "debris") and float(d["height_m"]) > 0.3:
                img, n, rng = top_card(col[y:y + h, x:x + w], d)
                if img is not None:
                    Image.fromarray(img).save(os.path.join(out, "top", name + "_hb.png"))
                    d["top"] = {"img": "res://pixel/atlas/top/%s_hb.png" % name, "range": round(rng, 2),
                                "size": [n * TOP_MPP, n * TOP_MPP]}
            print("%-16s %-9s mean L %.0f a %.0f b %.0f%s" % (name, d["kind"], d["_mean"][0], d["_mean"][1], d["_mean"][2],
                                                       "  + shadow card" if "top" in d else ""))
            d.pop("_name", None)
            d.pop("_mean", None)
        Image.fromarray(col).save(os.path.join(out, os.path.basename(a["col"])))
        Image.fromarray(nh).save(os.path.join(out, os.path.basename(a["nh"])))
    lib["MATCHED"] = "tools/match_gemini.py: light, colour and shadow cards matched to the game's pieces (2026-12-23)"
    json.dump(lib, open(os.path.join(out, "pieces.json"), "w"), indent=1)
    if os.path.abspath(src) != os.path.abspath(out):
        for f in os.listdir(src):
            if f.endswith(".import") and not os.path.exists(os.path.join(out, f)):
                shutil.copy(os.path.join(src, f), os.path.join(out, f))


if __name__ == "__main__":
    main()
