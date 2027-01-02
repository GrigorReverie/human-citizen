"""The tufts of the standing long grass (pixel/plants/grass.gdshader), blade by blade (01-01, Grigor: everything as fine as
the sand). Only light and dark is in them: the land gives the colour. Each tuft is drawn at three sizes of dot, its blades
never thinner than a dot, so grass seen from afar neither blinks nor turns into mush.

  python3 blender/pixel_ground/tufts.py        -> godot-game/game/pixel/plants/tufts.png + tufts.json   (about 20 s)

A new kind of grass = a line in TUFTS. rects: [x, y, w, h (dots), metres wide, metres high, foot from the bottom (0..1)]
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "pixel_critters"))
import critters  # noqa: E402
import sheets  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "../../godot-game/game/pixel/plants"))
DOT = [0.02, 0.04, 0.08]
#        wide, high, blades, how far they lean, thick
TUFTS = [(0.66, 0.40, 130, 0.95, 0.018), (0.56, 0.48, 115, 0.75, 0.018), (0.76, 0.36, 150, 1.05, 0.018), (0.60, 0.44, 110, 0.85, 0.020),
         (1.05, 1.05, 300, 0.50, 0.020), (0.95, 1.20, 260, 0.42, 0.020), (1.20, 0.95, 330, 0.65, 0.020), (1.00, 1.12, 270, 0.50, 0.018)]
SS = 4


def draw(i, t):
    wide, high, n, lean, thick = TUFTS[i]
    q = sheets.Patch(500 + i, t)
    q.W, q.D = 1000.0, 1000.0
    q.lift = lambda p: np.zeros(len(p))
    th = max(thick, t * 0.92)
    n = int(max(n * (thick / th) ** 0.9, 16))
    r = q.r
    a = r.random(n) * math.tau
    d = np.sqrt(r.random(n))
    at = np.stack([np.cos(a) * d * wide * 0.33, np.sin(a) * d * wide * 0.20], 1) + 500.0
    L = high * r.uniform(0.55, 1.12, n) * (1.08 - 0.25 * d)
    tone = np.repeat(r.uniform(0.34, 0.62, n)[:, None], 3, 1) * np.where(at[:, 1:2] > 500.0, 0.78, 1.0)      # the ones behind lie darker
    # each leans the way it stands from the middle
    for k in range(n):
        q.blades(at[k:k + 1], np.array([L[k]]), th * 1.15, tone[k:k + 1], lean * (0.35 + 0.9 * d[k]), 0.42, 1.30, 0.0, a[k])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    V, F, C = np.concatenate(q.V) - [500.0, 500.0, 0.0], np.concatenate(q.F), np.concatenate(q.C)
    me = bpy.data.meshes.new("g")
    fs = [tuple(f[:3]) if f[2] == f[3] else tuple(f) for f in F.tolist()]
    me.from_pydata(V.tolist(), [], fs)
    at_ = me.color_attributes.new("c", "FLOAT_COLOR", "POINT")
    at_.data.foreach_set("color", np.concatenate([C, np.ones((len(C), 1))], 1).astype(np.float32).ravel())
    ob = bpy.data.objects.new("g", me)
    sc.collection.objects.link(ob)
    m = bpy.data.materials.new("g")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    o_, em, ca = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeVertexColor")
    ca.layer_name = "c"
    nt.links.new(ca.outputs[0], em.inputs[0])
    nt.links.new(em.outputs[0], o_.inputs[0])
    me.materials.append(m)
    u = V[:, 1] * sheets.SIN + V[:, 2] * math.cos(math.radians(35))
    x0, x1 = math.floor(V[:, 0].min() / t) - 1, math.ceil(V[:, 0].max() / t) + 1
    y0, y1 = math.floor(u.min() / t) - 1, math.ceil(u.max() / t) + 1
    w, h = x1 - x0, y1 - y0
    cd = bpy.data.cameras.new("c")
    cd.type = "ORTHO"
    cd.ortho_scale = max(w, h) * t
    cam = bpy.data.objects.new("c", cd)
    sc.collection.objects.link(cam)
    cam.rotation_euler = (math.radians(55), 0, 0)
    uc = (y0 + y1) / 2 * t
    P, K = math.sin(math.radians(35)), math.cos(math.radians(35))
    cam.location = ((x0 + x1) / 2 * t, P * uc - K * 40, K * uc + P * 40)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 8
    sc.cycles.max_bounces = 0
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = w * SS, h * SS
    sc.view_settings.view_transform = "Raw"
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.filepath = "/tmp/_tuft.exr"
    bpy.ops.render.render(write_still=True)
    px = critters.read_exr(sc.render.filepath).reshape(h, SS, w, SS, 4)
    al = px[..., 3].mean((1, 3))
    c = px[..., 0].mean((1, 3)) / np.maximum(al, 1e-4)
    im = np.zeros((h, w, 4), np.uint8)
    im[..., :3] = np.clip(c * 255 + 0.5, 0, 255).astype(np.uint8)[..., None]
    im[..., 3] = np.where(al > 0.33, 255, 0)
    ys, xs = np.nonzero(im[..., 3])
    #                             # (cut close, but even to both sides: its foot stays in the middle)
    k = int(min(xs.min(), w - 1 - xs.max()))
    top, low = int(ys.min()), int(ys.max()) + 1
    im = im[top:low, k:w - k]
    return im, [im.shape[1] * t, im.shape[0] * t, (low - (h + y0)) / im.shape[0]]


def main():
    ims, met = [], []
    for t in DOT:
        for i in range(len(TUFTS)):
            a, b = draw(i, t)
            ims.append(a)
            met.append(b)
    W, x, y, row = 256, 0, 0, 0
    at = []
    order = sorted(range(len(ims)), key=lambda k: -ims[k].shape[0])
    for k in order:
        h, w = ims[k].shape[:2]
        if x + w + 2 > W:
            x, y, row = 0, y + row, 0
        at.append((k, x + 1, y + 1))
        x, row = x + w + 2, max(row, h + 2)
    H = 2 ** math.ceil(math.log2(y + row))
    page = np.zeros((H, W, 4), np.uint8)
    page[..., :3] = 110
    rects = [None] * len(ims)
    for k, x, y in at:
        h, w = ims[k].shape[:2]
        page[y:y + h, x:x + w] = ims[k]
        rects[k] = [x, y, w, h] + [round(float(v), 4) for v in met[k]]
    Image.fromarray(page).save(os.path.join(OUT, "tufts.png"))
    json.dump({"size": [W, H], "kinds": len(TUFTS), "dot": DOT, "tall_from": 4, "rects": rects}, open(os.path.join(OUT, "tufts.json"), "w"))
    print("PAGE", W, H)


if __name__ == "__main__":
    main()
