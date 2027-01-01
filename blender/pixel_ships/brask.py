"""The Brask for V3: 58 m, the pattern for ships with several decks (Grigor 12-31 "Ok. Go": the redrawn Brask, walkable
from the ramp to the pilot's seat, with service passages and a working lift).

  python3 blender/pixel_ships/brask.py <out dir> body|ramp|pods|card|pack_parked|fly:<set>|lean:<set>|pack_fly|pack_lean

Each picture job writes its cells to <out>/cells/*.npz, so jobs can run side by side; the pack_ jobs put them into the
atlases the game loads (godot-game/game/pixel/ships/brask_*). Her inside: brask_decks.py.
"""
import json
import os
import sys

import bpy
import math
import numpy as np
from mathutils import Matrix
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import brask_hull as H  # noqa: E402
import ship_shoot as S  # noqa: E402
import critters as C  # noqa: E402
import town as T  # noqa: E402

MPP = 0.06
RANGE = 16.0                 # parked: what the height channel spans (m)
RAMPS = [0.0, 0.14, 0.28, 0.42, 0.56, 0.68, 0.75, 0.88, 1.0]      # drawn steps of the ramp and its upper door, 0 down .. 1 shut
PODS = [0.0, 0.34, 0.67, 1.0]                                    # pods level .. pointing down
FLY_MPP, LEAN_MPP = 0.26, 0.36
FLY_Y0, FLY_RANGE = -8.0, 32.0
CG = 7.0
SETS = {"hover": (0.0, 1.0), "swing": (1.0, 0.5), "cruise": (1.0, 0.0), "lift": (1.0, 1.0)}      # gear folded, pods down
LEANS = {"hover": (12.0, 15.0), "cruise": (15.0, 20.0)}


def scene(rng, base=0.0, **pose):
    H.clear()
    C.HGT[0] = rng
    H.BASE[0] = base
    parts = H.join(H.bake(H.build(**pose)))
    b = T.B()
    H.ready(b, parts.values())
    return b, parts


def fit(objs, mpp, pad=5):
    """the smallest picture round these objects -> w, h, lift, right (as ship_shoot.camera)"""
    s, c = math.sin(math.radians(S.PITCH)), math.cos(math.radians(S.PITCH))
    lo, hi = np.full(2, 1e9), np.full(2, -1e9)
    for o in objs:
        v = np.empty(len(o.data.vertices) * 3, np.float32)
        o.data.vertices.foreach_get("co", v)
        m = np.array(o.matrix_world)
        p = v.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
        q = np.stack([(p[:, 0] - p[:, 1]) * 0.70710678, (p[:, 0] + p[:, 1]) * 0.70710678 * s + p[:, 2] * c], 1) / mpp
        lo, hi = np.minimum(lo, q.min(0)), np.maximum(hi, q.max(0))
    w, h = [int(math.ceil((hi[i] - lo[i]) / 2.0)) * 2 + pad * 2 for i in (0, 1)]
    mid = np.round((lo + hi) / 2.0)
    return w, h, int(mid[1]), int(mid[0])


def keep(out, name, r, **more):
    d = os.path.join(out, "cells")
    os.makedirs(d, exist_ok=True)
    np.savez_compressed(os.path.join(d, name + ".npz"), col=r[0], nh=r[1], anchor=np.array(r[2]), **more)
    print("cell", name, r[0].shape, r[2], flush=True)


def cells(out, pre):
    d = os.path.join(out, "cells")
    res = []
    for f in sorted(os.listdir(d)):
        if f.startswith(pre) and f.endswith(".npz"):
            z = np.load(os.path.join(d, f))
            res.append({"name": f[:-4], "col": z["col"], "nh": z["nh"], "anchor": [float(v) for v in z["anchor"]], **{k: float(z[k]) for k in z.files if k in ("h", "i")}})
    return res


def do_body(sc, tmp, out):
    b, p = scene(RANGE, ramp=0.0)
    for k, o in p.items():
        o.hide_render = k != "body"
    w, h, up, rt = fit([p["body"]], MPP)
    keep(out, "p_body", S.shoot(b, sc, tmp, w, h, MPP, up, rt))


def do_ramp(sc, tmp, out, steps):
    for i in steps:
        b, p = scene(RANGE, ramp=RAMPS[i], detail=False)
        for k, o in p.items():
            o.hide_render = k.startswith("pod")
        w, h, up, rt = fit([p["ramp"]], MPP)
        r = S.shoot(b, sc, tmp, w, h, MPP, up, rt, only=[p["ramp"]])
        if r:
            keep(out, "p_ramp%d" % i, r)


def do_pods(sc, tmp, out, steps):
    for i in steps:
        b, p = scene(RANGE, tilt=PODS[i], hot=PODS[i] > 0)
        for n in ("fs", "fp", "rs", "rp"):
            o = p["pod_" + n]
            for k, q in p.items():
                q.hide_render = not (k == "body" or q is o)
            w, h, up, rt = fit([o], MPP)
            r = S.shoot(b, sc, tmp, w, h, MPP, up, rt, only=[o])
            if r:
                keep(out, "p_pod%s%d" % (n, i), r)


def do_card(sc, tmp, out):
    b, p = scene(24.0, ramp=0.0, detail=False)
    hb = S.height_card(sc, tmp, 66.0, 42.0, 0.08)
    Image.fromarray(hb).save(os.path.join(out, "brask_landed_hb.png"), optimize=True)
    print("card", hb.shape)


def do_fly(sc, tmp, out, what, lean):
    gear, pods = SETS[what]
    b, p = scene(FLY_RANGE, FLY_Y0, ramp=1.0, gear=gear, tilt=pods, hot=True)
    mpp = LEAN_MPP if lean else FLY_MPP
    jobs = [("", 0.0, 0.0, 17)]
    if lean:
        nd, bk = LEANS[what]
        jobs = [("_nd", -nd, 0.0, 9), ("_nu", nd, 0.0, 9), ("_bank", 0.0, bk, 16)]
    step = 22.5 if lean else 11.25
    for n, pitch, roll, cnt in jobs:
        for i in range(cnt):
            h = 45.0 + i * step
            r = Matrix.Rotation(math.radians(h), 4, "Z") @ Matrix.Rotation(math.radians(-pitch), 4, "Y") @ Matrix.Rotation(math.radians(roll), 4, "X")
            b.root.matrix_world = Matrix.Translation((0, 0, CG)) @ r @ Matrix.Translation((0, 0, -CG))
            bpy.context.view_layer.update()
            w, hh, up, rt = fit(p.values(), mpp)
            keep(out, "%s_%s%s_%02d" % ("l" if lean else "f", what, n, i), S.shoot(b, sc, tmp, w, hh, mpp, up, rt, ground=False), h=h, i=i)


def grade(ci):
    """her paint for the valley's light: the ochre a touch greyer and lower, so noon sun does not burn it to lemon"""
    a = ci[..., :3].astype(np.float32) / 255.0
    l = (a * np.array([0.3, 0.59, 0.11], np.float32)).sum(-1, keepdims=True)
    a = l + (a - l) * 0.86
    ci = ci.copy()
    ci[..., :3] = np.clip(a * 0.93 * 255.0 + 0.5, 0, 255)
    return ci


def save(out, stem, cs, W):
    ci, ni, W, HH = S.pack(cs, W)
    Image.fromarray(grade(ci)).save(os.path.join(out, stem + "_col.png"), optimize=True)
    Image.fromarray(ni).save(os.path.join(out, stem + "_nh.png"), optimize=True)
    print(stem, W, HH, flush=True)
    return [W, HH]


def book(out):
    p = os.path.join(out, "brask_pieces.json")
    return json.load(open(p)) if os.path.exists(p) else {"version": 1, "atlases": {}, "pieces": {}}


def write_book(out, js):
    json.dump(js, open(os.path.join(out, "brask_pieces.json"), "w"), indent=1)


def entry(c, atlas, kind, top=None, rng=RANGE):
    d = {"kind": kind, "biomes": ["any"], "tech": "industrial", "wear": "worn", "mechanics": ["board", "cover"] if kind == "ship" else [], "sway": 0.0,
         "height_m": rng, "footprint_r": 0.0, "tint_slots": ["faction"], "states": {}, "m_per_px": MPP, "glow": True,
         "anchor": c["anchor"], "rect": c["rect"], "atlas": atlas, "source": "blender/pixel_ships/brask.py"}
    if top:
        d["top"] = top
    return d


def do_pack_parked(out):
    # two sheets (phone memory, 2027-01-01): what stands still, and what only shows while her ramp or pods move
    still = lambda n: n in ("p_body", "p_ramp0", "p_ramp8") or n.startswith("p_pod") and n.endswith("0")
    js = book(out)
    al = cells(out, "p_")
    for stem, cs, wide in (("brask_landed", [c for c in al if still(c["name"])], 984), ("brask_move", [c for c in al if not still(c["name"])], 584)):
        size = save(out, stem, cs, wide)
        js["atlases"][stem] = {"col": "res://pixel/ships/%s_col.png" % stem, "nh": "res://pixel/ships/%s_nh.png" % stem, "size": size}
        for c in cs:
            n = "brask_landed" if c["name"] == "p_body" else "brask_" + c["name"][2:]
            top = {"img": "res://pixel/ships/brask_landed_hb.png", "range": 24.0, "size": [66.0, 42.0]} if c["name"] == "p_body" else None
            js["pieces"][n] = entry(c, stem, "ship" if top else "layer", top)
            if not top:         # (PixelPieces.add: what it sorts with; the ramp when it is down is ground to walk on)
                js["pieces"][n].update(lay="ground" if n in ("brask_ramp0", "brask_ramp1") else "hull", lay_on="brask_landed")
    write_book(out, js)


def do_pack_fly(out, lean):
    cs = cells(out, "l_" if lean else "f_")
    stem = "brask_lean" if lean else "brask_fly"
    size = save(out, stem, cs, 1024)
    js = {"mpp": LEAN_MPP if lean else FLY_MPP, "top_m": FLY_RANGE, "y0_m": FLY_Y0, "pitch": S.PITCH, "yaw": -45.0, "step": 22.5 if lean else 11.25, "size": size, "sets": {}}
    if lean:
        js["lean"] = {}
        for k, (a, r) in LEANS.items():
            js["lean"].update({k + "_nd": [-a, 0.0], k + "_nu": [a, 0.0], k + "_bank": [0.0, r]})
    for c in sorted(cs, key=lambda c: c["name"]):
        js["sets"].setdefault(c["name"][2:-3], []).append({"h": c["h"], "rect": c["rect"], "anchor": c["anchor"]})
    json.dump(js, open(os.path.join(out, stem + ".json"), "w"), indent=1)


def main():
    out, what = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    if what.startswith("pack_"):
        return do_pack_parked(out) if what == "pack_parked" else do_pack_fly(out, what == "pack_lean")
    C.SS = T.SS = S.SS
    sc = C.reset()
    sc.cycles.transparent_max_bounces = 8
    tmp = "/tmp/brask_%d.exr" % os.getpid()
    k, _, arg = what.partition(":")
    if k == "body":
        do_body(sc, tmp, out)
    elif k == "ramp":
        do_ramp(sc, tmp, out, [int(v) for v in arg.split(",")] if arg else range(len(RAMPS)))
    elif k == "pods":
        do_pods(sc, tmp, out, [int(v) for v in arg.split(",")] if arg else range(len(PODS)))
    elif k == "card":
        do_card(sc, tmp, out)
    elif k in ("fly", "lean"):
        do_fly(sc, tmp, out, arg, k == "lean")


if __name__ == "__main__":
    main()
