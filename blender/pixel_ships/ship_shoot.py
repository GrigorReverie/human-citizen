"""Taking a ship's pictures for V3 (any ship model, after mule.py): colour x occlusion, view normal, height, glow; one
picture per moving part, each seen only where nothing else of her hides it (hold), so the game can lay the parts over
her body and swap them while they move.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
for p in (HERE, os.path.join(HERE, "..", "pixel_critters"), os.path.join(HERE, "..", "pixel_town")):
    if p not in sys.path:
        sys.path.insert(0, p)
import critters as C  # noqa: E402
import town as T  # noqa: E402

SS = int(os.environ.get("SHIP_SS", "3"))          # 1 = a quick look
PITCH = 35.0


def camera(px_w, px_h, mpp, lift, right=0, ss=SS):
    """the game's corner camera; her origin sits lift px under and right px left of the picture's middle"""
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_d)
    bpy.context.scene.collection.objects.link(cam)
    cam.rotation_euler = (math.radians(90.0 - PITCH), 0, math.radians(-45.0))
    bpy.context.view_layer.update()
    rot = cam.matrix_world.to_3x3()
    view = rot @ Vector((0, 0, -1))
    cam.location = rot @ Vector((0, 1, 0)) * (lift * mpp) + rot @ Vector((1, 0, 0)) * (right * mpp) - view * 120.0
    cam_d.ortho_scale = max(px_w, px_h) * mpp
    cam_d.clip_end = 300
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.resolution_x = px_w * ss
    sc.render.resolution_y = px_h * ss


def _swap(objs, fn):
    saved = [(o, [s.material for s in o.material_slots]) for o in objs]
    for o, ms in saved:
        for s, m in zip(o.material_slots, ms):
            s.material = fn(o, m)
    return saved


def _back(saved):
    for o, ms in saved:
        for s, m in zip(o.material_slots, ms):
            s.material = m


def _render(sc, tmp):
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    return C.read_exr(tmp)


def shoot(b, sc, tmp, w, h, mpp, lift, right=0, ground=True, only=None, ao=1.6, dark=0.42):
    """-> (col rgba, nh rgba, anchor px) cropped, or None if nothing shows. only = the objects to draw; all others hide
    what is behind them and nothing more"""
    camera(w, h, mpp, lift, right)
    objs = [o for o in b.root.children_recursive if o.type == "MESH" and not o.hide_render]
    draw = objs if only is None else [o for o in objs if o in only]
    for o in objs:
        o.is_holdout = o not in draw
    a, col, nv, hh = C.render_frame(sc, tmp)
    if a.max() < 0.45:
        return None
    C.set_mode(0)
    blk = bpy.data.materials.get("_black") or C.mat("_black", (0, 0, 0))
    wht = bpy.data.materials.get("_white") or C.mat("_white", (1, 1, 1))
    gl = {o for o in b.glow}
    sv = _swap(objs, lambda o, m: wht if (o in gl or (m is not None and m.get("glow"))) else blk)
    g = _render(sc, tmp)
    _back(sv)
    glow = np.clip(g[..., 0] / np.maximum(a, 1e-6), 0, 1)
    aom = T.ao_material()
    aom.node_tree.nodes[[n.name for n in aom.node_tree.nodes if n.type == "AMBIENT_OCCLUSION"][0]].inputs["Distance"].default_value = ao
    sv = _swap(objs, lambda o, m: aom)
    gp = None
    if ground:
        bpy.ops.mesh.primitive_plane_add(size=160, location=(0, 0, -0.001))
        gp = bpy.context.object
        gp.visible_camera = False
    keep = sc.cycles.samples
    sc.cycles.samples = int(os.environ.get("SHIP_AO", "24" if SS > 1 else "12"))
    r = _render(sc, tmp)
    sc.cycles.samples = keep
    if gp:
        bpy.data.objects.remove(gp, do_unlink=True)
    _back(sv)
    for o in objs:
        o.is_holdout = False
    occ = np.clip(r[..., 0] / np.maximum(a, 1e-6), 0, 1)
    lit = glow[..., None]
    col = col * (dark + (1 - dark) * occ)[..., None] * (1 - lit) + col * lit
    ac = a.reshape(h, SS, w, SS).mean(axis=(1, 3))
    cc = C.lin_to_srgb(C.box(col, a))
    nn = C.box(nv, a)
    hb = C.box(hh, a)
    gb = np.clip(C.box(glow, a), 0, 1)
    on = ac >= 0.45
    if not on.any():
        return None
    ys, xs = np.nonzero(on)
    y0, y1, x0, x1 = int(ys.min()), int(ys.max()) + 1, int(xs.min()), int(xs.max()) + 1
    if y0 == 0 or x0 == 0 or y1 == h or x1 == w:
        print("!! touches the edge", y0, y1, x0, x1, w, h, flush=True)
    rgba = np.zeros((h, w, 4), np.uint8)
    rgba[..., :3] = (np.clip(cc, 0, 1) * 255 + 0.5).astype(np.uint8)
    rgba[..., 3] = np.where(on, 255, 0)
    nl = nn[..., :2] / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True)[..., :1], 1e-6)
    nh = np.zeros((h, w, 4), np.uint8)
    nh[..., :2] = np.clip((nl * 0.5 + 0.5) * 255 + 0.5, 0, 255)
    nh[..., 2] = np.clip(hb * 255 + 0.5, 0, 255)
    nh[..., 3] = np.clip(255 - gb * 255 + 0.5, 0, 255)
    return rgba[y0:y1, x0:x1], nh[y0:y1, x0:x1], [round(w / 2.0 - right - x0, 1), round(h / 2.0 + lift - y0, 1)]


def height_card(sc, tmp, w_m, d_m, mpp):
    """straight down and straight up: top and underside heights of whatever stands there (0..1 of C.HGT) + cover"""
    n, m = int(round(w_m / mpp)), int(round(d_m / mpp))
    out = []
    for up in (False, True):
        cd = bpy.data.cameras.new("card")
        cd.type = "ORTHO"
        cam = bpy.data.objects.new("card", cd)
        sc.collection.objects.link(cam)
        cam.location = (0, 0, -80) if up else (0, 0, 80)
        cam.rotation_euler = (math.pi, 0, 0) if up else (0, 0, 0)
        cd.ortho_scale = max(n, m) * mpp
        cd.clip_end = 300
        sc.camera = cam
        sc.render.resolution_x, sc.render.resolution_y = n * 2, m * 2
        C.set_mode(2)
        t = _render(sc, tmp)
        C.set_mode(0)
        a = t[..., 3]
        z = t[..., 0] / np.maximum(a, 1e-6)
        if up:
            z = np.where(a > 0.3, z, 9.0).reshape(m, 2, n, 2).min(axis=(1, 3))[::-1]
        else:
            z = z.reshape(m, 2, n, 2).max(axis=(1, 3))
            cov = a.reshape(m, 2, n, 2).mean(axis=(1, 3))
        out.append(z)
    hb = np.zeros((m, n, 4), np.uint8)
    hb[..., 0] = np.clip(out[0] * 255 + 0.5, 0, 255)
    hb[..., 1] = np.clip(out[1] * 255 + 0.5, 0, 255)
    hb[..., 3] = np.where(cov > 0.4, 255, 0)
    hb[hb[..., 3] == 0] = 0
    return hb


def pack(cells, W):
    """tallest first, in rows; cells get "rect"; -> col, nh, W, H (edges bled out)"""
    x = y = rowh = 0
    for c in sorted(cells, key=lambda c: -c["col"].shape[0]):
        h, w = c["col"].shape[:2]
        if x + w + 2 > W:
            x, y, rowh = 0, y + rowh + 2, 0
        c["rect"] = [x, y, w, h]
        x += w + 2
        rowh = max(rowh, h)
    H = int(math.ceil((y + rowh) / 8.0) * 8)
    ci = np.zeros((H, W, 4), np.uint8)
    ni = np.zeros((H, W, 4), np.uint8)
    ni[..., 3] = 255
    for c in cells:
        px, py, w, h = c["rect"]
        ci[py:py + h, px:px + w] = c["col"]
        ni[py:py + h, px:px + w] = c["nh"]
    ci, ni = T._atlas_bleed()(ci, ni)
    return ci, ni, W, H
