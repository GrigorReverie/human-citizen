"""Pixel pivot: Blender meadow plants rendered as library pieces (colour + real normal/height), the art backlog's
"meadow grass and reed pieces" for the forest clearing and the creek banks.

  python3 blender/pixel_plants/plants.py <out: godot-game/game/pixel/atlas>

Same camera, passes and colour rules as blender/pixel_critters/critters.py (imported). Each plant is built from
procedural blades (bmesh), rendered once through the game camera, trimmed, and packed into one atlas:
  blender_col.png, blender_nh.png, blender_pieces.json (same piece format as pieces.json; pixel_pieces.gd merges it).
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh  # noqa: E402 (after bpy)
import numpy as np
from mathutils import Vector
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pixel_critters"))
import critters as C  # noqa: E402

MPP = 0.04
SS = 3


class Cell:
    cw, ch, mpp, anchor_px = 60, 70, MPP, 8



def _atlas_bleed():
    """tools/atlas_bleed.py: copy sprite edges out into the clear area (no bright rims under linear filtering)"""
    import importlib.util
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot-game", "game", "tools", "atlas_bleed.py")
    sp = importlib.util.spec_from_file_location("atlas_bleed", p)
    m = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(m)
    return m.bleed

def blades(name, n, radius, h, w, lean, m, seed, heads=None):
    """A clump of n tapered, curving blades. heads = (material, size, share) puts seed heads on some tips."""
    rng = random.Random(seed)
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    tips = []
    for i in range(n):
        a = rng.random() * math.tau
        r = radius * math.sqrt(rng.random())
        base = Vector((math.cos(a) * r, math.sin(a) * r, 0.0))
        out = Vector((math.cos(a), math.sin(a), 0.0))
        bh = h * rng.uniform(0.55, 1.0)
        bw = w * rng.uniform(0.7, 1.2)
        bend = lean * rng.uniform(0.4, 1.2) * (0.5 + r / max(radius, 1e-3))
        side = out.cross(Vector((0, 0, 1))).normalized()
        twist = rng.uniform(-0.6, 0.6)
        side = (side * math.cos(twist) + out * math.sin(twist)).normalized()
        segs = 4
        prev = None
        for k in range(segs + 1):
            t = k / segs
            c = base + out * (bend * bh * t * t) + Vector((0, 0, bh * (t - 0.35 * bend * t * t)))
            hw = bw * 0.5 * (1.0 - t) ** 0.8
            v0 = bm.verts.new(c - side * hw)
            v1 = bm.verts.new(c + side * hw)
            if prev:
                bm.faces.new((prev[0], prev[1], v1, v0))
            prev = (v0, v1)
            if k == segs:
                tips.append(c)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(m)
    if heads:
        hm, size, share = heads
        for i, t in enumerate(tips):
            if rng.random() < share:
                bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.5, location=t)
                hd = bpy.context.object
                hd.scale = (size[0], size[0], size[1])
                hd.data.materials.append(hm)
    return ob


def clear_scene():
    for ob in list(bpy.data.objects):
        if ob.type != "CAMERA":
            bpy.data.objects.remove(ob, do_unlink=True)


# name: (builder, size_m height, sway, mechanics, biomes, footprint)
def p_meadow(seed, tall=False, flowers=False):
    def build():
        base, tip = (0.22, 0.34, 0.14), (0.58, 0.70, 0.30)
        if tall:
            tip = (0.72, 0.70, 0.36)
        m = C.mat("grass%d" % seed, base, grad=(tip, 0.9 if tall else 0.55))
        h = 0.95 if tall else 0.5
        blades("tuft", 46 if tall else 60, 0.26 if tall else 0.24, h, 0.065 if tall else 0.045, 0.55, m, seed)
        if flowers:
            rng = random.Random(seed + 9)
            cols = [(0.95, 0.93, 0.86), (0.95, 0.80, 0.30), (0.62, 0.50, 0.80)]
            fm = [C.mat("fl%d_%d" % (seed, i), c) for i, c in enumerate(cols)]
            for i in range(9):
                a = rng.random() * math.tau
                r = 0.28 * math.sqrt(rng.random())
                z = rng.uniform(0.3, 0.55)
                bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.045,
                                                     location=(math.cos(a) * r, math.sin(a) * r, z))
                bpy.context.object.data.materials.append(fm[i % 3])
        return h + (0.06 if tall else 0.0)
    return build


def p_reeds(seed):
    def build():
        m = C.mat("reed%d" % seed, (0.30, 0.36, 0.18), grad=((0.62, 0.64, 0.34), 1.6))
        h = 1.7
        blades("leaves", 22, 0.30, 1.1, 0.06, 0.45, m, seed)
        sm = C.mat("stem%d" % seed, (0.40, 0.44, 0.24), grad=((0.55, 0.55, 0.30), 1.6))
        cat = C.mat("cattail%d" % seed, (0.36, 0.23, 0.13))
        rng = random.Random(seed + 3)
        for i in range(7):
            a = rng.random() * math.tau
            r = 0.22 * math.sqrt(rng.random())
            b = Vector((math.cos(a) * r, math.sin(a) * r, 0))
            top = b + Vector((math.cos(a) * 0.12, math.sin(a) * 0.12, h * rng.uniform(0.8, 1.0)))
            C.limb("st%d" % i, b, top, 0.028, 0.018, sm, C.empty("e%d" % i, (0, 0, 0)), 5)
            d = (top - b).normalized()
            hc = top - d * 0.2
            bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.5, location=hc)
            o = bpy.context.object
            o.scale = (0.075, 0.075, 0.24)
            o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
            o.data.materials.append(cat)
        return h
    return build


def p_campfire(seed):
    def build():
        rng = random.Random(seed)
        stone = C.mat("stone", (0.50, 0.48, 0.45), back=(0.62, 0.60, 0.56))
        char = C.mat("char", (0.14, 0.11, 0.09))
        ash = C.mat("ash", (0.55, 0.53, 0.50))
        ember = C.mat("ember", (0.98, 0.52, 0.16))
        root = C.empty("fire", (0, 0, 0))
        for i in range(10):
            a = math.tau * i / 10 + rng.uniform(-0.12, 0.12)
            r = 0.52 + rng.uniform(-0.04, 0.04)
            s = rng.uniform(0.85, 1.2)
            C.blob("st%d" % i, (math.cos(a) * r, math.sin(a) * r, 0.07 * s), (0.20 * s, 0.15 * s, 0.15 * s), stone, root,
                   rot=(0, 0, a), segs=8)
        C.blob("ashbed", (0, 0, 0.01), (0.80, 0.80, 0.05), ash, root, segs=10)
        for i in range(4):
            a = math.tau * i / 4 + 0.4
            C.limb("log%d" % i, (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.05), (math.cos(a) * 0.05, math.sin(a) * 0.05, 0.22),
                   0.06, 0.045, char, root, 6)
        C.blob("embers", (0, 0, 0.06), (0.36, 0.36, 0.10), ember, root, segs=10)
        return 0.35
    return build


PLANTS = [
    ("meadow_grass_a", p_meadow(1), 0.9, ["sway", "bend", "hide_small"], ["meadow", "forest", "creek"], 0.0),
    ("meadow_grass_b", p_meadow(2), 0.9, ["sway", "bend", "hide_small"], ["meadow", "forest", "creek"], 0.0),
    ("meadow_grass_c", p_meadow(3), 0.9, ["sway", "bend", "hide_small"], ["meadow", "forest", "creek"], 0.0),
    ("tall_grass_a", p_meadow(4, tall=True), 1.0, ["sway", "bend", "hide"], ["meadow", "creek"], 0.0),
    ("tall_grass_b", p_meadow(5, tall=True), 1.0, ["sway", "bend", "hide"], ["meadow", "creek"], 0.0),
    ("meadow_flowers", p_meadow(6, flowers=True), 0.9, ["sway", "bend", "pick"], ["meadow", "forest"], 0.0),
    ("reeds_a", p_reeds(7), 0.7, ["sway", "bend", "hide", "water_edge"], ["creek", "shore"], 0.25),
    ("reeds_b", p_reeds(8), 0.7, ["sway", "bend", "hide", "water_edge"], ["creek", "shore"], 0.25),
    ("camp_fire", p_campfire(9), 0.0, ["light", "warm", "cook", "burn"], ["any"], 0.6),
]


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/plants"
    os.makedirs(out, exist_ok=True)
    C.SS = SS
    sc = C.reset()
    cell = Cell()
    cell.ch = 70 if True else 0
    fine = os.environ.get("FINE", "") == "1"      # three times finer, for the close view (blender/zoom/pack_fine.py)
    if fine:
        cell.cw, cell.ch, cell.mpp, cell.anchor_px = cell.cw * 3, cell.ch * 3, MPP / 3, cell.anchor_px * 3
    C.camera(cell)
    tmp = "/tmp/plant_frame_%d.exr" % os.getpid()
    cells = []
    for name, build, sway, mech, biomes, fr in PLANTS:
        clear_scene()
        C.MATS.clear()
        # height channel spans the plant's own height
        h_guess = 1.8 if name.startswith("reeds") else (1.1 if name.startswith("tall") else (0.4 if name == "camp_fire" else 0.7))
        C.HGT[0] = h_guess
        h = build()
        bpy.context.view_layer.update()
        a, col, nv, hh = C.render_frame(sc, tmp)
        ch, cw = cell.ch, cell.cw
        ac = a.reshape(ch, SS, cw, SS).mean(axis=(1, 3))
        cc = C.lin_to_srgb(C.box(col, a))
        nn = C.box(nv, a)
        hb = C.box(hh, a)
        on = ac >= 0.45
        ys, xs = np.nonzero(on)
        y0, y1, x0, x1 = int(ys.min()), int(ys.max()) + 1, int(xs.min()), int(xs.max()) + 1
        rgba = np.zeros((ch, cw, 4), np.uint8)
        rgba[..., :3] = (cc * 255 + 0.5).astype(np.uint8)
        rgba[..., 3] = np.where(on, 255, 0)
        if fine:
            np.savez_compressed(os.path.join(out, name + ".npz"), col=rgba, anchor=np.array([cw / 2.0, float(ch - cell.anchor_px)]))
            continue
        nl = nn[..., :2] / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True)[..., :1], 1e-6)
        nh = np.zeros((ch, cw, 4), np.uint8)
        nh[..., 0] = np.clip((nl[..., 0] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
        nh[..., 1] = np.clip((nl[..., 1] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
        nh[..., 2] = np.clip(hb * 255 + 0.5, 0, 255)
        nh[..., 3] = 255
        edge = int(on[0].sum() + on[:, 0].sum() + on[:, -1].sum())
        cells.append({"name": name, "col": rgba[y0:y1, x0:x1], "nh": nh[y0:y1, x0:x1],
                      "anchor": [cw / 2.0 - x0, ch - cell.anchor_px - y0], "h": h_guess, "real_h": h,
                      "sway": sway, "mech": mech, "biomes": biomes, "fr": fr, "edge": edge})
        print(name, "cell", x1 - x0, "x", y1 - y0, "edge", edge)
    if fine:
        return
    # pack in one row strip (small pieces), 2 px gaps
    W = sum(c["col"].shape[1] + 2 for c in cells)
    H = max(c["col"].shape[0] for c in cells)
    W2 = 1
    while W2 < W:
        W2 *= 2
    H2 = 1
    while H2 < H:
        H2 *= 2
    col_img = np.zeros((H2, W2, 4), np.uint8)
    nh_img = np.zeros((H2, W2, 4), np.uint8)
    nh_img[..., 3] = 255
    pieces = {}
    x = 0
    for c in cells:
        hh, ww = c["col"].shape[:2]
        col_img[0:hh, x:x + ww] = c["col"]
        nh_img[0:hh, x:x + ww] = c["nh"]
        pieces[c["name"]] = {
            "kind": "prop" if c["name"] == "camp_fire" else "plant", "biomes": c["biomes"], "tech": "natural", "wear": "new", "mechanics": c["mech"],
            "sway": c["sway"], "size_m": [round(ww * MPP, 2), round(hh * MPP, 2)], "height_m": c["h"],
            "footprint_r": c["fr"], "tint_slots": ["biome"], "states": {}, "m_per_px": MPP,
            "anchor": [round(float(c["anchor"][0]), 1), round(float(c["anchor"][1]), 1)],
            "source": "blender 5.3.1 (cloud bpy): blender/pixel_plants/plants.py", "atlas": "blender",
            "rect": [x, 0, ww, hh]}
        x += ww + 2
    col_img, nh_img = _atlas_bleed()(col_img, nh_img)
    Image.fromarray(col_img).save(os.path.join(out, "blender_col.png"))
    Image.fromarray(nh_img).save(os.path.join(out, "blender_nh.png"))
    lib = {"version": 1, "m_per_px": MPP,
           "atlases": {"blender": {"col": "res://pixel/atlas/blender_col.png", "nh": "res://pixel/atlas/blender_nh.png",
                                   "size": [W2, H2]}},
           "pieces": pieces}
    with open(os.path.join(out, "blender_pieces.json"), "w") as fh:
        json.dump(lib, fh, indent=1)
    print("atlas", W2, "x", H2)


if __name__ == "__main__":
    main()
