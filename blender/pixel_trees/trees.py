"""Pixel pivot: forest trees rendered in Blender (Grigor 12-24: the Gemini trees are "hard to read ... maybe because
the trees are images and not renders"). Each crown is a few big masses with a clean outline, so the game's own light
(real normals + heights) gives it one lit side and one shaded side instead of a scatter of pixel specks.

  python3 blender/pixel_trees/trees.py <out: godot-game/game/pixel/atlas>

Same camera, passes and colour rules as blender/pixel_critters/critters.py. Writes trees_col.png, trees_nh.png,
trees_pieces.json (pieces spruce / pine / birch, same ids and play data as the Gemini ones they stand in for;
pixel_pieces.gd puts them over the Gemini pieces unless the link says trees=gem) and top/<id>_r_hb.png
(straight-down top + underside heights for the shadow buffer, rendered, not guessed).
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh  # noqa: E402
import numpy as np
from mathutils import Vector, noise
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pixel_critters"))
import critters as C  # noqa: E402

MPP = 0.08
TOP_MPP = 0.08
SS = 2
RIGHT = np.array([0.70711, 0.70711])     # game camera right on the ground (x, z) (tools/match_gemini.py)
FWD = np.array([0.70711, -0.70711])      # away from the game camera on the ground (x, z)


class Cell:
    cw, ch, mpp, anchor_px = 200, 330, MPP, 14


def clear_scene():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)


def link(name, bm, mats, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for m in mats:
        ob.data.materials.append(m)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    return ob


def lathe(bm, rings, segs, mat_of=None):
    """rings = [(z, [radius per segment], centre xy)], bottom to top; closes the top with a point."""
    prev = None
    first = None
    for z, rad, cxy in rings:
        row = []
        for i in range(segs):
            a = math.tau * i / segs
            row.append(bm.verts.new((cxy[0] + math.cos(a) * rad[i], cxy[1] + math.sin(a) * rad[i], z)))
        if prev:
            for i in range(segs):
                f = bm.faces.new((prev[i], prev[(i + 1) % segs], row[(i + 1) % segs], row[i]))
                if mat_of:
                    f.material_index = mat_of(z)
        else:
            first = row
        prev = row
    tip = bm.verts.new((rings[-1][2][0], rings[-1][2][1], rings[-1][0] + 0.15))
    for i in range(segs):
        f = bm.faces.new((prev[i], prev[(i + 1) % segs], tip))
        if mat_of:
            f.material_index = mat_of(rings[-1][0])
    bm.faces.new(list(reversed(first)))


def trunk(name, h, r0, r1, m, lean=(0.0, 0.0), segs=10, z0=-0.2):
    bm = bmesh.new()
    rings = []
    n = 12
    for k in range(n + 1):
        t = k / n
        r = r0 + (r1 - r0) * t
        rings.append((z0 + (h - z0) * t, [r * (1.0 + 0.06 * math.sin(i * 2.3 + k)) for i in range(segs)],
                      (lean[0] * t * t * h, lean[1] * t * t * h)))
    lathe(bm, rings, segs)
    return link(name, bm, [m])


def lumpy(name, centre, size, m, seed, rough=0.28, freq=1.1, sub=3, fine=0.07):
    """A crown mass: an ellipsoid pushed in and out by smooth noise, so its outline breaks into a few big lobes
    (not specks) and its light falls in big shapes."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=0.5)
    off = Vector((seed * 7.31, seed * 3.17, seed * 5.53))
    for v in bm.verts:
        d = v.co.normalized()
        n = noise.noise(d * freq * 2.0 + off) * 0.7 + noise.noise(d * freq * 4.4 + off * 1.7) * 0.3
        k = 1.0 + rough * n + fine * noise.noise(d * 9.0 + off * 2.3)
        v.co = Vector((d.x * size[0] * k, d.y * size[1] * k, d.z * size[2] * k)) * 0.5 + Vector(centre)
    return link(name, bm, [m])


# ------------------------------------------------------------------ species
def spruce(seed):
    rng = random.Random(seed)
    H = 19.5
    bark = C.mat("bark", (0.30, 0.22, 0.17))
    trunk("trunk", H * 0.92, 0.34, 0.08, bark)
    greens = [C.mat("nd%d" % i, c, belly=b) for i, (c, b) in enumerate((
        ((0.20, 0.29, 0.22), (0.11, 0.16, 0.13)),
        ((0.23, 0.32, 0.23), (0.12, 0.18, 0.14)),
        ((0.18, 0.26, 0.20), (0.10, 0.15, 0.12))))]
    core = C.mat("core", (0.10, 0.15, 0.12))
    z0, R0 = 2.2, 3.3
    # the dark core: a narrow cone that fills the gaps between the sprays
    bm = bmesh.new()
    rings = []
    for k in range(25):
        z = z0 + (H - z0) * k / 24
        r = R0 * 0.5 * (1.0 - (z - z0) / (H - z0)) + 0.1
        rings.append((z, [r] * 16, (0.0, 0.0)))
    lathe(bm, rings, 16)
    link("core", bm, [core])
    z = z0
    gap = 1.55
    w = 0
    while z < H - 0.8:
        t = (z - z0) / (H - z0)
        R = R0 * (1.0 - t) ** 0.95 + 0.35
        n = max(4, int(round(8 * (1.0 - t) + 4)))
        ph = rng.uniform(0, math.tau)
        for i in range(n):
            a = ph + math.tau * i / n + rng.uniform(-0.25, 0.25)
            L = R * rng.uniform(0.85, 1.1)
            # a spray: long, flat, its tip drooping below its root
            c = (math.cos(a) * L * 0.6, math.sin(a) * L * 0.6, z - 0.25 * L * 0.6)
            ob = lumpy("sp%d_%d" % (w, i), (0, 0, 0), (L * 1.25, L * 0.5, max(0.7, L * 0.26)), greens[rng.randrange(3)],
                       seed * 100 + w * 10 + i, rough=0.30, freq=1.5, sub=2, fine=0.10)
            ob.location = c
            ob.rotation_mode = "ZYX"
            ob.rotation_euler = (0.0, 0.42, a)
        z += gap * (0.75 + 0.25 * (1.0 - t))
        w += 1
    lumpy("top", (0, 0, H - 0.6), (0.7, 0.7, 1.8), greens[1], seed + 77, rough=0.2, sub=2)
    return H


def pine(seed):
    rng = random.Random(seed)
    H = 21.5
    bark = C.mat("bark", (0.36, 0.25, 0.18), grad=((0.56, 0.34, 0.20), H * 0.8))
    lean = (rng.uniform(-0.03, 0.03), rng.uniform(-0.02, 0.02))
    trunk("trunk", H * 0.88, 0.36, 0.12, bark, lean=lean)
    root = C.empty("root", (0, 0, 0))
    greens = [C.mat("pn%d" % i, c, belly=b) for i, (c, b) in enumerate((
        ((0.25, 0.32, 0.20), (0.15, 0.20, 0.14)),
        ((0.28, 0.35, 0.21), (0.16, 0.21, 0.14)),
        ((0.23, 0.30, 0.19), (0.14, 0.19, 0.13))))]
    # crown: a few flat cloud pads near the top (Scots pine), the top one biggest
    pads = [(0.0, H * 0.93, 5.6, 2.6)]
    n = rng.choice((4, 5))
    for i in range(n):
        a = math.tau * i / n + rng.uniform(-0.4, 0.4)
        z = H * rng.uniform(0.62, 0.84)
        rr = rng.uniform(1.6, 2.8)
        pads.append((a, z, rng.uniform(3.4, 4.6), rng.uniform(1.6, 2.2), rr))
    for i, p in enumerate(pads):
        if i == 0:
            c = (lean[0] * H * 0.9, lean[1] * H * 0.9, p[1])
            size = (p[2], p[2] * 0.9, p[3])
        else:
            a, z, w, hh, rr = p
            t = z / H
            c = (math.cos(a) * rr + lean[0] * t * t * H, math.sin(a) * rr + lean[1] * t * t * H, z)
            size = (w, w * 0.85, hh)
            # the branch out to the pad
            C.limb("br%d" % i, (lean[0] * t * t * H, lean[1] * t * t * H, z - 1.2), (c[0] * 0.8, c[1] * 0.8, z - 0.3),
                   0.12, 0.06, bark, root, 6)
        for j in range(5):
            a2 = math.tau * j / 5 + rng.uniform(-0.5, 0.5)
            rr2 = rng.uniform(0.15, 0.32)
            cc = (c[0] + math.cos(a2) * size[0] * rr2, c[1] + math.sin(a2) * size[1] * rr2, c[2] + rng.uniform(-0.1, 0.3) * size[2])
            sz = (size[0] * rng.uniform(0.5, 0.66), size[1] * rng.uniform(0.5, 0.66), size[2] * rng.uniform(0.75, 0.95))
            lumpy("pad%d_%d" % (i, j), cc, sz, greens[(i + j) % 3], seed * 100 + i * 10 + j, rough=0.28, freq=1.4, fine=0.09)
    return H


def birch(seed):
    rng = random.Random(seed)
    H = 15.5
    # muted bark, not paper white: in the game's light a white trunk reads as a bright line up the screen
    bark = C.mat("bark", (0.42, 0.39, 0.34), grad=((0.36, 0.33, 0.29), H))
    lean = (rng.uniform(-0.04, 0.04), rng.uniform(-0.03, 0.03))
    trunk("trunk", H * 0.85, 0.2, 0.07, bark, lean=lean)
    greens = [C.mat("bl%d" % i, c, belly=b) for i, (c, b) in enumerate((
        ((0.36, 0.42, 0.22), (0.22, 0.27, 0.15)),
        ((0.40, 0.45, 0.23), (0.24, 0.28, 0.15)),
        ((0.33, 0.40, 0.21), (0.20, 0.25, 0.14))))]
    masses = [(0.0, 0.0, H * 0.78, 4.6, 5.8)]
    for i in range(3):
        a = math.tau * i / 3 + rng.uniform(-0.5, 0.5)
        masses.append((math.cos(a) * 1.4, math.sin(a) * 1.4, H * rng.uniform(0.55, 0.68), rng.uniform(3.0, 3.8), rng.uniform(3.4, 4.4)))
    for i, (x, y, z, w, hh) in enumerate(masses):
        t = z / H
        for j in range(4):
            a2 = math.tau * j / 4 + rng.uniform(-0.5, 0.5)
            cc = (x + lean[0] * t * t * H + math.cos(a2) * w * 0.22, y + lean[1] * t * t * H + math.sin(a2) * w * 0.22,
                  z + rng.uniform(-0.25, 0.25) * hh)
            lumpy("crown%d_%d" % (i, j), cc, (w * 0.62, w * 0.58, hh * 0.6), greens[(i + j) % 3], seed * 100 + i * 10 + j,
                  rough=0.28, freq=1.4, fine=0.09)
    return H


TREES = [
    # id, build, seed, Gemini piece it stands in for (play data kept), sway, footprint
    ("spruce", spruce, 3, 0.10, 0.8),
    ("pine", pine, 5, 0.12, 0.8),
    ("birch", birch, 7, 0.18, 0.5),
]


def top_cam(n, up):
    cam = bpy.context.scene.camera
    cam.rotation_euler = (0.0, 0.0, 0.0) if up else (math.pi, 0.0, 0.0)
    cam.location = (0.0, 0.0, 60.0 if up else -60.0)
    cam.data.ortho_scale = n * TOP_MPP
    sc = bpy.context.scene
    sc.render.resolution_x = n * SS
    sc.render.resolution_y = n * SS


def main():
    out = C.script_args()[0] if C.script_args() else "/tmp/trees"
    os.makedirs(os.path.join(out, "top"), exist_ok=True)
    C.SS = SS
    sc = C.reset()
    cell = Cell()
    tmp = "/tmp/tree_frame.exr"
    cells = []
    for name, build, seed, sway, fr in TREES:
        clear_scene()
        C.MATS.clear()
        C.HGT[0] = 1.0
        cam = C.camera(cell)
        h = build(seed)
        C.HGT[0] = h
        for m in C.MATS:      # the height pass spans this tree's own height
            for nd in m.node_tree.nodes:
                if nd.type == "MATH" and nd.operation == "DIVIDE":
                    nd.inputs[1].default_value = h
        bpy.context.view_layer.update()
        a, col, nv, hh = C.render_frame(sc, tmp)
        ch, cw = cell.ch, cell.cw
        ac = a.reshape(ch, SS, cw, SS).mean(axis=(1, 3))
        cc = C.lin_to_srgb(C.box(col, a))
        nn = C.box(nv, a)
        hb = C.box(hh, a)
        on = ac >= 0.5
        ys, xs = np.nonzero(on)
        y0, y1, x0, x1 = int(ys.min()), int(ys.max()) + 1, int(xs.min()), int(xs.max()) + 1
        rgba = np.zeros((ch, cw, 4), np.uint8)
        rgba[..., :3] = (cc * 255 + 0.5).astype(np.uint8)
        rgba[..., 3] = np.where(on, 255, 0)
        nl = nn[..., :2] / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True)[..., :1], 1e-6)
        nh = np.zeros((ch, cw, 4), np.uint8)
        nh[..., 0] = np.clip((nl[..., 0] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
        nh[..., 1] = np.clip((nl[..., 1] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
        nh[..., 2] = np.clip(hb * 255 + 0.5, 0, 255)
        nh[..., 3] = 255
        edge = int(on[0].sum() + on[:, 0].sum() + on[:, -1].sum())
        # straight-down card: top heights from above, underside from below (mirrored back), in game axes
        rng_h = h * 1.05
        C.HGT[0] = rng_h
        for m in C.MATS:
            for nd in m.node_tree.nodes:
                if nd.type == "MATH" and nd.operation == "DIVIDE":
                    nd.inputs[1].default_value = rng_h
        n = 208
        planes = []
        for up in (True, False):
            top_cam(n, up)
            C.set_mode(2)
            sc.render.filepath = tmp
            bpy.ops.render.render(write_still=True)
            px = C.read_exr(tmp)
            al = px[..., 3]
            hv = px[..., 0] / np.maximum(al, 1e-6)
            al = al.reshape(n, SS, n, SS).mean(axis=(1, 3))
            hv = hv.reshape(n, SS, n, SS).max(axis=(1, 3)) if up else np.where(px[..., 3] > 0.5, hv, 9.0).reshape(n, SS, n, SS).min(axis=(1, 3))
            if not up:
                hv = hv[:, ::-1]      # the camera from below sees x mirrored
                al = al[:, ::-1]
            planes.append((hv, al))
        (ht, at), (hl, alow) = planes
        # Blender image: column = +x (camera right U), row 0 = +y (away V). Resample into game axes (row = +z, col = +x)
        c = (np.arange(n) + 0.5 - n / 2) * TOP_MPP
        X, Z = np.meshgrid(c, c)
        U = X * RIGHT[0] + Z * RIGHT[1]
        V = X * FWD[0] + Z * FWD[1]
        bi = np.clip(np.round(U / TOP_MPP + n / 2 - 0.5).astype(int), 0, n - 1)
        bj = np.clip(np.round(n / 2 - 0.5 - V / TOP_MPP).astype(int), 0, n - 1)
        cov = at[bj, bi] > 0.4
        H = np.where(cov, ht[bj, bi], 0.0)
        L = np.where(cov & (alow[bj, bi] > 0.4), np.minimum(hl[bj, bi], H), 0.0)
        card = np.zeros((n, n, 4), np.uint8)
        card[..., 0] = np.clip(H * 255.0, 0, 255).astype(np.uint8)
        card[..., 1] = np.clip(L * 255.0, 0, 255).astype(np.uint8)
        card[..., 3] = np.where(cov & (H * rng_h > 0.05), 255, 0).astype(np.uint8)
        Image.fromarray(card).save(os.path.join(out, "top", name + "_r_hb.png"))
        cells.append({"name": name, "col": rgba[y0:y1, x0:x1], "nh": nh[y0:y1, x0:x1],
                      "anchor": [cw / 2.0 - x0, ch - cell.anchor_px - y0], "h": h, "sway": sway, "fr": fr, "edge": edge,
                      "top": {"img": "res://pixel/atlas/top/%s_r_hb.png" % name, "range": round(rng_h, 2), "size": [n * TOP_MPP, n * TOP_MPP]}})
        print(name, "cell", x1 - x0, "x", y1 - y0, "edge", edge)
    W = sum(c["col"].shape[1] + 4 for c in cells)
    Hh = max(c["col"].shape[0] for c in cells) + 4
    W2 = 1
    while W2 < W:
        W2 *= 2
    H2 = 1
    while H2 < Hh:
        H2 *= 2
    col_img = np.zeros((H2, W2, 4), np.uint8)
    nh_img = np.zeros((H2, W2, 4), np.uint8)
    nh_img[..., 3] = 255
    pieces = {}
    x = 2
    for c in cells:
        hh, ww = c["col"].shape[:2]
        col_img[2:2 + hh, x:x + ww] = c["col"]
        nh_img[2:2 + hh, x:x + ww] = c["nh"]
        pieces[c["name"]] = {
            "kind": "tree", "biomes": ["forest"], "tech": "natural", "wear": "new", "mechanics": ["cover", "shade", "sway"],
            "sway": c["sway"], "size_m": [round(ww * MPP, 2), round(hh * MPP, 2)], "height_m": round(c["h"], 2),
            "footprint_r": c["fr"], "tint_slots": ["biome"], "states": {}, "m_per_px": MPP,
            "anchor": [round(float(c["anchor"][0]), 1), round(float(c["anchor"][1]), 1)],
            "source": "blender 5.3.1 (cloud bpy): blender/pixel_trees/trees.py", "atlas": "trees",
            "rect": [x, 2, ww, hh], "top": c["top"]}
        x += ww + 4
    col_img, nh_img = C._atlas_bleed()(col_img, nh_img)
    Image.fromarray(col_img).save(os.path.join(out, "trees_col.png"))
    Image.fromarray(nh_img).save(os.path.join(out, "trees_nh.png"))
    lib = {"version": 1, "m_per_px": MPP,
           "atlases": {"trees": {"col": "res://pixel/atlas/trees_col.png", "nh": "res://pixel/atlas/trees_nh.png", "size": [W2, H2]}},
           "pieces": pieces}
    with open(os.path.join(out, "trees_pieces.json"), "w") as fh:
        json.dump(lib, fh, indent=1)
    print("atlas", W2, "x", H2)


if __name__ == "__main__":
    main()
