#!/usr/bin/env python3
"""Pixel pivot: turn picture sheets into library pieces (colour + normal/height atlases + pieces.json).

Each piece is one standard library piece (plan "Move to pixel art game"): the picture, a normal + height map for live
light and shadow, its real size and ground anchor, a footprint and height for shadows and walking, and tags (kind, biome,
tech, wear, mechanics, tint slots) so the world engine can pick it later.

Sources today: Grigor's Gemini sheets on chroma green (look-ref/gemini-desert/). The same script takes Blender renders
later (a sheet of renders on green, or one file per piece with alpha).

  python3 tools/pixel_pieces.py <sheet dir> <out dir: res pixel/atlas>

Height and normals are estimated from the picture (silhouette dome + luminance detail), like Laigter does; a Blender
piece can bring its real height/normal passes instead (see BACKLOG in pieces.json).
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

M_PER_PX = 0.08          # target art density: 8 cm per texel (closest zoom shows ~8.5 cm per art pixel)
# finer density for town pieces: market stalls like the town kit's buildings (6 cm), hand-sized clutter finer still
# so a 0.8 m crate keeps its painted detail (at 8 cm it was a 10-pixel blob)
SHEET_MPP = {"sprites-market-30.jpg": 0.035, "sprites-market-stalls-12.jpg": 0.035}
_mpp = [M_PER_PX]
# sheets that keep their own colours (Grigor 12-23 on the market: keep more of the stalls' colour): no hue pull to the
# land palette, full chroma, more colours per piece
SHEET_OWN_COLOUR = {"sprites-market-30.jpg", "sprites-market-stalls-12.jpg"}
_own = [False]
COS_P = math.cos(math.radians(35.0))   # a vertical metre shows this tall on screen (camera 35 deg down)

# name, kind, size key ("h" = real height in m, "w" = real width in m), value, biomes, mechanics, sway, footprint r (m)
SHEETS = {
    "sprites-mixed-20.png": (4, 5, [
        ("sage_bush", "plant", "w", 1.4, ["desert", "scrub"], ["sway", "search"], 0.5, 0.5),
        ("dry_grass", "plant", "w", 1.1, ["desert", "scrub"], ["sway", "bend"], 1.0, 0.0),
        ("yucca", "plant", "w", 1.2, ["desert", "scrub"], ["sway", "bend"], 0.8, 0.3),
        ("dead_shrub", "plant", "w", 1.6, ["desert"], ["sway", "burn"], 0.3, 0.4),
        ("pampas", "plant", "w", 1.6, ["desert", "shore"], ["sway", "bend"], 1.0, 0.2),
        ("barrel_cactus", "plant", "h", 0.9, ["desert"], [], 0.0, 0.4),
        ("saguaro", "plant", "h", 7.0, ["desert"], ["cover"], 0.05, 0.6),
        ("prickly_pear", "plant", "h", 1.5, ["desert"], [], 0.05, 0.6),
        ("dead_tree", "tree", "h", 6.0, ["desert", "canyon"], ["cover", "burn"], 0.08, 0.5),
        ("acacia", "tree", "h", 6.5, ["desert", "scrub"], ["cover", "shade"], 0.3, 0.5),
        ("hoodoo", "rock", "h", 8.0, ["canyon", "desert"], ["cover", "climb"], 0.0, 2.0),
        ("red_stump_rock", "rock", "w", 4.5, ["canyon", "desert"], ["cover"], 0.0, 1.8),
        ("rubble_pile", "rock", "w", 3.2, ["canyon", "desert"], ["mine"], 0.0, 1.2),
        ("flat_rock", "rock", "w", 4.0, ["desert"], ["cover_low", "sit"], 0.0, 1.8),
        ("split_rock", "rock", "w", 3.4, ["canyon", "desert"], ["cover", "hide"], 0.0, 1.4),
        ("bones", "debris", "w", 2.0, ["desert"], ["search", "trail"], 0.0, 0.0),
        ("scrap_sheet", "debris", "w", 2.6, ["desert", "any"], ["salvage", "trail"], 0.0, 0.0),
        ("rusty_pipe", "debris", "w", 3.0, ["desert", "any"], ["salvage", "trail"], 0.0, 0.3),
        ("tumbleweed", "plant", "w", 0.8, ["desert"], ["roll"], 0.4, 0.0),
        ("wood_marker", "prop", "h", 1.6, ["any"], ["trail"], 0.0, 0.1),
    ]),
    "sprites-forest-20.png": (4, 5, [
        ("fern", "plant", "w", 1.3, ["forest"], ["sway", "bend"], 0.8, 0.0),
        ("moss_mound", "plant", "w", 2.0, ["forest"], [], 0.0, 0.0),
        ("berry_bush", "plant", "w", 1.6, ["forest"], ["sway", "search", "forage"], 0.5, 0.5),
        ("pine_litter", "ground", "w", 1.7, ["forest"], ["burn"], 0.0, 0.0),
        ("clover", "plant", "w", 1.6, ["forest"], ["sway"], 0.4, 0.0),
        ("spruce", "tree", "h", 20.0, ["forest", "cold"], ["cover", "shade", "sway"], 0.12, 0.8),
        ("pine", "tree", "h", 22.0, ["forest"], ["cover", "shade", "sway"], 0.12, 0.8),
        ("birch", "tree", "h", 16.0, ["forest"], ["cover", "shade", "sway"], 0.18, 0.5),
        ("shelf_stump", "prop", "h", 1.5, ["forest"], ["sit", "search"], 0.0, 0.6),
        ("mossy_log", "prop", "w", 5.0, ["forest"], ["cover_low", "vault"], 0.0, 0.7),
        ("granite_boulder", "rock", "w", 3.2, ["forest", "cold"], ["cover"], 0.0, 1.4),
        ("mossy_boulder", "rock", "w", 4.2, ["forest"], ["cover", "climb"], 0.0, 1.8),
        ("slab_stack", "rock", "w", 4.2, ["forest", "cold"], ["cover", "climb"], 0.0, 1.8),
        ("gravel_patch", "ground", "w", 4.0, ["forest", "any"], [], 0.0, 0.0),
        ("root_patch", "ground", "w", 4.0, ["forest"], [], 0.0, 0.0),
        ("lamp_post", "prop", "h", 4.0, ["town", "any"], ["light"], 0.0, 0.15),
        ("fence", "prop", "w", 3.0, ["town", "any"], ["cover_low"], 0.0, 0.1),
        ("cairn", "prop", "h", 1.6, ["any"], ["trail"], 0.0, 0.5),
        ("ruined_arch", "landmark", "h", 5.0, ["forest", "ruins"], ["walk_under", "ruins"], 0.0, 0.6),
        ("crate", "prop", "w", 1.3, ["any"], ["cover_low", "push", "search"], 0.0, 0.65),
    ]),
    "sprites-boulders-1.png": (2, 3, [
        ("boulder_a", "rock", "w", 4.0, ["desert"], ["cover"], 0.0, 1.7),
        ("boulder_cracked", "rock", "w", 3.6, ["desert"], ["cover"], 0.0, 1.5),
        ("boulder_banded", "rock", "w", 3.6, ["desert", "canyon"], ["cover"], 0.0, 1.5),
        ("slab_low", "rock", "w", 4.4, ["desert"], ["cover_low", "sit"], 0.0, 1.9),
        ("rock_cleft", "rock", "w", 3.6, ["desert", "canyon"], ["cover", "hide"], 0.0, 1.5),
        ("rock_cluster", "rock", "w", 4.0, ["desert"], ["cover"], 0.0, 1.6),
    ]),
    "sprites-landmarks-6.png": (2, 3, [
        ("mesa_butte", "landmark", "h", 55.0, ["desert", "canyon"], ["climb", "view"], 0.0, 26.0),
        ("rock_arch", "landmark", "w", 42.0, ["desert", "canyon"], ["walk_under", "view"], 0.0, 0.0),
        ("overhang_cave", "landmark", "w", 40.0, ["desert", "canyon"], ["walk_in", "shelter"], 0.0, 0.0),
        ("balanced_rock", "landmark", "h", 18.0, ["desert"], ["view"], 0.0, 7.0),
        ("cliff_chunk", "landmark", "w", 28.0, ["desert", "canyon"], ["cover", "climb"], 0.0, 11.0),
        ("crater", "ground", "w", 60.0, ["desert", "moon"], ["dip"], 0.0, 0.0),
    ]),
    # Halden market clutter (Grigor's Gemini sheet 2026-12-23, prompt 1 of the market set): real sizes
    "sprites-market-30.jpg": (5, 6, [
        ("mkt_crate_fruit", "prop", "w", 0.8, ["town", "market"], ["search", "trade"], 0.0, 0.35),
        ("mkt_crate_greens", "prop", "w", 0.8, ["town", "market"], ["search", "trade"], 0.0, 0.35),
        ("mkt_crate_roots", "prop", "w", 0.8, ["town", "market"], ["search", "trade"], 0.0, 0.35),
        ("mkt_sack_grain", "prop", "h", 0.75, ["town", "market"], ["search", "trade"], 0.0, 0.3),
        ("mkt_sack_spice", "prop", "h", 0.7, ["town", "market"], ["search", "trade"], 0.0, 0.3),
        ("mkt_sacks_stack", "prop", "w", 1.1, ["town", "market"], ["cover_low", "trade"], 0.0, 0.5),
        ("mkt_spice_tray", "prop", "w", 0.9, ["town", "market"], ["trade"], 0.0, 0.0),
        ("mkt_bread_basket", "prop", "w", 0.65, ["town", "market"], ["trade", "food"], 0.0, 0.0),
        ("mkt_meat_rack", "prop", "h", 1.6, ["town", "market"], ["trade", "food"], 0.0, 0.3),
        ("mkt_fish_tray", "prop", "w", 0.9, ["town", "market"], ["trade", "food"], 0.0, 0.0),
        ("mkt_jars", "prop", "w", 1.0, ["town", "market"], ["trade", "break"], 0.0, 0.45),
        ("mkt_water_jug", "prop", "h", 0.9, ["town", "market"], ["trade", "water"], 0.0, 0.25),
        ("mkt_water_drum", "prop", "h", 0.9, ["town", "market"], ["water", "cover_low"], 0.0, 0.3),
        ("mkt_cloth_stack", "prop", "w", 0.7, ["town", "market"], ["trade"], 0.0, 0.0),
        ("mkt_rugs", "prop", "w", 1.5, ["town", "market"], ["trade"], 0.0, 0.0),
        ("mkt_toolbox", "prop", "w", 0.6, ["town", "market"], ["search", "trade"], 0.0, 0.0),
        ("mkt_parts_tray", "prop", "w", 0.8, ["town", "market"], ["salvage", "trade"], 0.0, 0.0),
        ("mkt_cable_coil", "prop", "w", 0.9, ["town", "market"], ["salvage", "trade"], 0.0, 0.0),
        ("mkt_batteries", "prop", "w", 0.8, ["town", "market"], ["salvage", "trade"], 0.0, 0.3),
        ("mkt_generator", "prop", "w", 0.8, ["town", "market"], ["power", "trade"], 0.0, 0.35),
        ("mkt_radio", "prop", "w", 0.55, ["town", "market"], ["trade", "listen"], 0.0, 0.0),
        ("mkt_helmets_box", "prop", "w", 0.8, ["town", "market"], ["search", "trade"], 0.0, 0.35),
        ("mkt_boots", "prop", "w", 0.8, ["town", "market"], ["trade"], 0.0, 0.0),
        ("mkt_stool", "prop", "h", 0.5, ["town", "market"], ["sit"], 0.0, 0.2),
        ("mkt_bench", "prop", "w", 1.6, ["town", "market"], ["sit"], 0.0, 0.3),
        ("mkt_table_cups", "prop", "h", 0.8, ["town", "market"], ["sit", "food"], 0.0, 0.4),
        ("mkt_pot_burner", "prop", "h", 0.75, ["town", "market"], ["cook", "food"], 0.0, 0.3),
        ("mkt_hand_cart", "prop", "w", 1.5, ["town", "market"], ["push", "cover_low"], 0.0, 0.5),
        ("mkt_potted_plant", "plant", "h", 0.8, ["town", "market"], ["sway"], 0.15, 0.25),
        ("mkt_work_lamp", "prop", "h", 1.6, ["town", "market"], ["light"], 0.0, 0.2),
    ]),
    # Halden market stalls (Grigor's Gemini sheet 2026-12-23, prompt 2): 2-4 m wide, solid where placed
    "sprites-market-stalls-12.jpg": (3, 4, [
        ("mkt_stall_fruit", "prop", "w", 3.4, ["town", "market"], ["trade", "food", "cover"], 0.0, 1.3),
        ("mkt_stall_spice", "prop", "w", 3.4, ["town", "market"], ["trade", "food", "cover"], 0.0, 1.3),
        ("mkt_stall_food", "prop", "w", 3.4, ["town", "market"], ["trade", "food", "cook", "cover"], 0.0, 1.3),
        ("mkt_stall_water", "prop", "w", 3.6, ["town", "market"], ["trade", "water", "cover"], 0.0, 1.4),
        ("mkt_stall_tools", "prop", "w", 3.2, ["town", "market"], ["trade", "salvage", "cover"], 0.0, 1.3),
        ("mkt_stall_clothes", "prop", "w", 3.2, ["town", "market"], ["trade", "cover"], 0.0, 1.3),
        ("mkt_stall_repair", "prop", "w", 3.2, ["town", "market"], ["trade", "repair", "cover"], 0.0, 1.3),
        ("mkt_stall_rugs", "prop", "w", 3.2, ["town", "market"], ["trade", "cover"], 0.0, 1.3),
        ("mkt_stall_bare", "prop", "w", 3.0, ["town", "market"], ["sit", "cover_low"], 0.0, 1.2),
        ("mkt_stall_butcher", "prop", "w", 3.0, ["town", "market"], ["trade", "food", "cover"], 0.0, 1.2),
        ("mkt_shade_seats", "prop", "w", 3.8, ["town", "market"], ["sit", "shade"], 0.0, 1.0),
        ("mkt_pallets_tarp", "prop", "w", 3.0, ["town", "market"], ["cover", "search"], 0.0, 1.3),
    ]),
}



def _atlas_bleed():
    """tools/atlas_bleed.py: copy sprite edges out into the clear area (no bright rims under linear filtering)"""
    import importlib.util
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "atlas_bleed.py")
    sp = importlib.util.spec_from_file_location("atlas_bleed", p)
    m = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(m)
    return m.bleed

def key_green(rgb: np.ndarray) -> np.ndarray:
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    green = (g > 120) & (g > r * 1.35) & (g > b * 1.35)
    return ~green


def despill(rgb: np.ndarray) -> np.ndarray:
    out = rgb.copy()
    r, g, b = out[..., 0], out[..., 1], out[..., 2]
    lim = np.maximum(r, b) * 1.05 + 4
    out[..., 1] = np.minimum(g, lim)
    return out


def cut(sheet: np.ndarray, rows: int, cols: int):
    h, w = sheet.shape[:2]
    mask = key_green(sheet)
    mask = ndimage.binary_opening(mask, iterations=1)
    lab, n = ndimage.label(ndimage.binary_dilation(mask, iterations=3))
    cells = [[] for _ in range(rows * cols)]
    for i, sl in enumerate(ndimage.find_objects(lab)):
        if sl is None:
            continue
        comp = (lab[sl] == i + 1) & mask[sl]
        area = comp.sum()
        if area < 12:
            continue
        cy = (sl[0].start + sl[0].stop) / 2
        cx = (sl[1].start + sl[1].stop) / 2
        ci = min(rows - 1, int(cy / h * rows)) * cols + min(cols - 1, int(cx / w * cols))
        cells[ci].append((sl, comp, area))
    out = []
    for ci in range(rows * cols):
        parts = cells[ci]
        if not parts:
            out.append(None)
            continue
        big = max(p[2] for p in parts)
        parts = [p for p in parts if p[2] > big * 0.002]
        y0 = min(p[0][0].start for p in parts)
        y1 = max(p[0][0].stop for p in parts)
        x0 = min(p[0][1].start for p in parts)
        x1 = max(p[0][1].stop for p in parts)
        m = np.zeros((y1 - y0, x1 - x0), bool)
        for sl, comp, _ in parts:
            m[sl[0].start - y0:sl[0].stop - y0, sl[1].start - x0:sl[1].stop - x0] |= comp
        rgb = sheet[y0:y1, x0:x1].astype(np.float32)
        out.append((rgb, m))
    return out


def resize(arr: np.ndarray, size, resample=Image.BOX) -> np.ndarray:
    if arr.dtype == bool:
        im = Image.fromarray((arr * 255).astype(np.uint8))
        return np.asarray(im.resize(size, resample)).astype(np.float32) / 255.0
    im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    return np.asarray(im.resize(size, resample)).astype(np.float32)


# ---- V3 look pass (Grigor 2026-12-20: convert the Gemini pieces to the Version 3 look) ----
# game palette hues (style guide v1): rock/sand pull toward rust + ochre, greens toward moss + meadow
GAME_HUES = {"warm": (0.66, 0.43, 0.31), "sand": (0.84, 0.62, 0.41), "green": (0.40, 0.52, 0.23), "moss": (0.30, 0.40, 0.21)}
V3_CONTRAST = 0.92      # Gemini shading is harder than the game's: less light/dark spread
V3_CHROMA = 0.88        # and a touch less saturated ("colours feel forced")
V3_INK_SOFT = 0.45      # inner ink lines: keep 55 % of their darkness (form stays, no drawn lines)


def strip_outline(rgb, mask):
    """No outlines (Grigor 2026-12-17): drop the dark contour round the silhouette, soften inner ink lines."""
    lum = rgb @ np.array([0.3, 0.59, 0.11], np.float32)
    inner = ndimage.binary_erosion(mask, iterations=4)
    ref = ndimage.median_filter(np.where(inner, lum, np.nan_to_num(np.median(lum[inner]) if inner.any() else 128)), size=9)
    band = mask & ~ndimage.binary_erosion(mask, iterations=4)
    dark = band & (lum < ref * 0.78)
    # only what touches the outside counts as outline (grow inward from the edge, up to 4 px)
    edge = mask & ~ndimage.binary_erosion(mask, iterations=1)
    out = ndimage.binary_propagation(edge & dark, mask=dark)
    # thin parts (branches, posts, stems) are all "dark edge": keep them, strip only round a solid body
    core = ndimage.binary_erosion(mask, iterations=5)
    near_core = ndimage.binary_dilation(core, iterations=5)
    thin = out & ~near_core
    if thin.any() and (mask & ~dark).any():
        # thin parts: recolour their ink with the nearest painted (non-ink) colour, a shade darker
        _, (iy, ix) = ndimage.distance_transform_edt(~(mask & ~dark), return_indices=True)
        rgb = rgb.copy()
        rgb[thin] = rgb[iy[thin], ix[thin]] * 0.82
    out &= near_core
    mask = mask & ~out
    # inner ink: thin lines darker than their surroundings (black top-hat), lifted toward the local colour
    closed = np.dstack([ndimage.grey_closing(rgb[..., k], size=(5, 5)) for k in range(3)])
    lc = closed @ np.array([0.3, 0.59, 0.11], np.float32)
    ink = np.clip((lc - lum - 10.0) / 40.0, 0, 1) * mask
    rgb = rgb + (closed - rgb) * (ink * V3_INK_SOFT)[..., None]
    return rgb, mask


def _hue(c):
    from skimage.color import rgb2lab
    lab = rgb2lab(np.array([[c]], np.float32))[0, 0]
    return math.atan2(lab[2], lab[1])


def game_grade(c, am):
    """Gemini colours to game colours in LAB: softer contrast, less chroma, hues pulled to the game palette."""
    from skimage.color import rgb2lab, lab2rgb
    lab = rgb2lab(np.clip(c / 255.0, 0, 1))
    L, A, B = lab[..., 0], lab[..., 1], lab[..., 2]
    lm = L[am].mean() if am.any() else 50.0
    L = lm + (L - lm) * V3_CONTRAST
    ch = np.hypot(A, B) * V3_CHROMA
    h = np.arctan2(B, A)
    warm = _hue(GAME_HUES["warm"])
    sand = _hue(GAME_HUES["sand"])
    green = _hue(GAME_HUES["green"])
    def pull(h, tgt, width, k):
        d = np.angle(np.exp(1j * (tgt - h)))
        w = np.clip(1 - np.abs(d) / width, 0, 1) * k
        return h + d * w
    h = pull(h, (warm + sand) / 2, 0.9, 0.5)
    hg = pull(h, green, 0.5, 0.55)
    h = np.where(ch > 14, hg, h)     # only clearly green pixels (dark brown branch edges must not turn green)
    lab = np.dstack([L, ch * np.cos(h), ch * np.sin(h)])
    return np.clip(lab2rgb(lab) * 255.0, 0, 255).astype(np.float32)


def quantize(c, am, n):
    """pixel-art clusters: n colours per piece (k-means in LAB), so the picture reads as placed pixels, not a blur"""
    from scipy.cluster.vq import kmeans2
    from skimage.color import rgb2lab, lab2rgb
    if am.sum() < n * 4:
        return c
    lab = rgb2lab(np.clip(c / 255.0, 0, 1))
    px = lab[am].astype(np.float64)
    rng = np.random.default_rng(7)
    cent, lab_i = kmeans2(px, n, minit="++", seed=rng)
    out = c.copy()
    out[am] = np.clip(lab2rgb(cent[lab_i][None])[0] * 255.0, 0, 255)
    return out


def build_piece(rgb, mask, spec):
    name, kind, key, val, biomes, mech, sway, foot = spec
    rgb = despill(rgb)
    # pixels next to the key carry its green: no more green than red/blue average there (thin branches, grass)
    near = mask & ndimage.binary_dilation(~mask, iterations=2)
    rgb[..., 1] = np.where(near, np.minimum(rgb[..., 1], (rgb[..., 0] + rgb[..., 2]) * 0.5 + 6), rgb[..., 1])
    if not _own[0]:              # market sheets: the ink IS the posts, frames and shelves; keep it
        rgb, mask = strip_outline(rgb, mask)
    # the anti-aliased rim is mixed with the key green: drop it (2 px on big pictures)
    er = 2 if min(mask.shape) > 120 else 1
    # (only round solid bodies: thin branches, posts and stems keep every pixel)
    solid = ndimage.binary_dilation(ndimage.binary_erosion(mask, iterations=4), iterations=6)
    mask = mask & ~(solid & ~ndimage.binary_erosion(mask, iterations=er))
    h0, w0 = mask.shape
    # ground anchor: centre of the lowest solid band (the main body, not stray pebbles)
    body = ndimage.binary_erosion(mask, iterations=2) if mask.sum() > 400 else mask
    rows = np.where(body.any(axis=1))[0]
    ybot = rows.max() if len(rows) else h0 - 1
    band = body[max(0, int(ybot - (ybot - rows.min()) * 0.12)):ybot + 1]
    xs = np.where(band.any(axis=0))[0]
    ax = (xs.min() + xs.max()) / 2.0 if len(xs) else w0 / 2.0
    ay = ybot - (ybot - rows.min()) * 0.04 if len(rows) else h0
    # real size: from width (things seen across) or height (upright things)
    if key == "w":
        mpp = val / w0
    else:
        mpp = val * COS_P / max(1.0, ay - rows.min())
    tgt = _mpp[0]       # V3: 8 cm for the land's pieces, finer for town pieces (SHEET_MPP)
    scale = mpp / tgt
    nw, nh = max(2, int(round(w0 * scale))), max(2, int(round(h0 * scale)))
    a = resize(mask, (nw, nh))
    c = resize(rgb * mask[..., None], (nw, nh))
    c = c / np.maximum(a[..., None], 1e-3)
    if _own[0]:                  # keep the drawing crisp after the shrink (planks, tools, fruit)
        c = c + (c - ndimage.gaussian_filter(c, (0.9, 0.9, 0))) * 0.7
    am = a > 0.3           # a little generous so 1-texel branches and posts survive
    a = am.astype(np.float32)          # crisp pixel edge, no soft fringe
    # rim pixels: no green cast left from the key
    rim = am & ~ndimage.binary_erosion(am, iterations=1)
    g_lim = np.maximum(c[..., 0], c[..., 2]) * 0.98
    c[..., 1] = np.where(rim & (c[..., 1] > g_lim) & (c[..., 1] > c[..., 0] * 1.05), g_lim, c[..., 1])
    # key green left on thin parts (branch tips) in a warm neighbourhood: back to the wood's hue
    edge2 = am & ~ndimage.binary_erosion(am, iterations=2)
    mr = ndimage.median_filter(np.where(am, c[..., 0], np.nan_to_num(0)), size=7)
    mg = ndimage.median_filter(np.where(am, c[..., 1], np.nan_to_num(0)), size=7)
    warm_nb = mr > mg * 1.1
    c[..., 1] = np.where(edge2 & warm_nb, np.minimum(c[..., 1], c[..., 0] * 0.84), c[..., 1])
    # delight: soften the baked sun so the live light can play (keep 60% of the painted shading)
    lum = c @ np.array([0.3, 0.59, 0.11], np.float32)
    blur = ndimage.gaussian_filter(np.where(am, lum, 0), 6) / np.maximum(ndimage.gaussian_filter(am.astype(np.float32), 6), 1e-3)
    mean = lum[am].mean() if am.any() else 128
    big_shade = blur / max(mean, 1)
    c = c / np.clip(big_shade, 0.55, 1.8)[..., None] ** 0.4
    if _own[0]:
        lum0 = c @ np.array([0.3, 0.59, 0.11], np.float32)
        lm0 = lum0[am].mean() if am.any() else 128.0
        c = lm0 + (c - lm0) * 0.95                   # a touch softer, its own hues and chroma
        c = quantize(c, am, int(np.clip(am.sum() / 90, 12, 32)))
    else:
        c = game_grade(c, am)
        c = quantize(c, am, int(np.clip(am.sum() / 160, 8, 24)))
    # pseudo height: dome from the silhouette + painted detail
    dist = ndimage.distance_transform_edt(am)
    dome = np.sqrt(np.clip(dist / max(dist.max(), 1), 0, 1))
    detail = (lum - ndimage.gaussian_filter(lum, 2)) / 255.0
    ph = dome * max(4.0, dist.max() * 0.6) + detail * 6.0
    ph = ndimage.gaussian_filter(ph, 0.7)
    gy, gx = np.gradient(ph)
    nx, ny = -gx, gy               # view space: x right, y up (image rows go down)
    nz = np.ones_like(nx) * 1.6
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny = nx / ln, ny / ln
    # height above ground per pixel (m): how far above the anchor row it shows, as upright stuff (capped by the dome)
    ay_s, ax_s = ay * scale, ax * scale
    yy = np.arange(nh, dtype=np.float32)[:, None].repeat(nw, 1)
    up = np.clip((ay_s - yy) * tgt / COS_P, 0, None)
    top = up[am].max() if am.any() else 1.0
    if kind in ("ground",):
        hm = np.clip(dome * 0.15, 0, 1) * 0.0
        height_m = 0.15
    elif kind in ("tree", "landmark") or key == "h":
        hm = up
        height_m = float(top)
    else:   # mounds: rocks, bushes. Lower in front, highest at the top of the dome
        hm = np.minimum(up, dome * top * 1.15)
        height_m = float(top)
    hfrac = np.clip(hm / max(height_m, 0.01), 0, 1)
    col = np.dstack([np.clip(c, 0, 255), a * 255]).astype(np.uint8)
    nrm = np.dstack([(nx * 0.5 + 0.5) * 255, (ny * 0.5 + 0.5) * 255, hfrac * 255, a * 255]).astype(np.uint8)
    meta = {
        "kind": kind, "biomes": biomes, "tech": "frontier" if kind in ("prop", "debris") else "natural", "wear": "worn" if kind in ("prop", "debris") else "new",
        "mechanics": mech, "sway": sway, "size_m": [round(nw * tgt, 2), round(nh * tgt / COS_P, 2)],
        "height_m": round(height_m, 2), "footprint_r": foot, "tint_slots": ["biome"] if kind in ("plant", "tree", "ground", "rock", "landmark") else ["faction"],
        "states": {}, "m_per_px": tgt, "anchor": [round(ax_s, 1), round(ay_s, 1)],
    }
    return col, nrm, meta


def pack(items, width=2048):
    # simple shelf packer, tallest first
    order = sorted(range(len(items)), key=lambda i: -items[i][0].shape[0])
    x = y = shelf = 0
    pos = {}
    for i in order:
        h, w = items[i][0].shape[:2]
        if w + 2 > width:
            raise SystemExit("piece too wide: %d" % w)
        if x + w + 2 > width:
            x, y, shelf = 0, y + shelf + 2, 0
        pos[i] = (x + 1, y + 1)
        x += w + 2
        shelf = max(shelf, h)
    height = y + shelf + 2
    height = 1 << (int(height - 1).bit_length())
    return pos, height


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    groups = {"desert": [], "forest": [], "market": []}
    for fname, (rows, cols, specs) in SHEETS.items():
        if not os.path.exists(os.path.join(src, fname)):
            print("no sheet", fname)
            continue
        sheet = np.asarray(Image.open(os.path.join(src, fname)).convert("RGB")).astype(np.float32)
        cells = cut(sheet, rows, cols)
        _mpp[0] = SHEET_MPP.get(fname, M_PER_PX)
        _own[0] = fname in SHEET_OWN_COLOUR
        for i, spec in enumerate(specs):
            if cells[i] is None:
                print("missing", spec[0])
                continue
            col, nrm, meta = build_piece(cells[i][0], cells[i][1], spec)
            meta["source"] = "gemini:%s#%d" % (fname, i)
            g = "forest" if fname.startswith("sprites-forest") else ("market" if fname.startswith("sprites-market") else "desert")
            groups[g].append((col, nrm, spec[0], meta))
            print("%-16s %4dx%-4d %5.1f m tall" % (spec[0], col.shape[1], col.shape[0], meta["height_m"]))
    lib = {"version": 1, "m_per_px": M_PER_PX, "atlases": {}, "pieces": {},
           "BACKLOG": "heights/normals estimated from pictures; Blender pieces bring real passes (art-backlog.md)"}
    for g, items in groups.items():
        if not items:
            continue
        pos, h = pack(items)
        A = np.zeros((h, 2048, 4), np.uint8)
        N = np.zeros((h, 2048, 4), np.uint8)
        N[..., 0:2] = 128
        for i, (col, nrm, name, meta) in enumerate(items):
            x, y = pos[i]
            ph, pw = col.shape[:2]
            A[y:y + ph, x:x + pw] = col
            N[y:y + ph, x:x + pw] = nrm
            meta["atlas"] = g
            meta["rect"] = [x, y, pw, ph]
            lib["pieces"][name] = meta
        A, N = _atlas_bleed()(A, N)
        Image.fromarray(A).save(os.path.join(out, "%s_col.png" % g), optimize=True)
        Image.fromarray(N).save(os.path.join(out, "%s_nh.png" % g), optimize=True)
        lib["atlases"][g] = {"col": "res://pixel/atlas/%s_col.png" % g, "nh": "res://pixel/atlas/%s_nh.png" % g, "size": [2048, h]}
        print(g, "atlas 2048 x", h)
    with open(os.path.join(out, "pieces.json"), "w") as f:
        json.dump(lib, f, indent=1)


if __name__ == "__main__":
    main()
