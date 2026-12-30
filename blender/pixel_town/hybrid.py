"""Hybrid pieces (Grigor 2026-12-23: "Let's mix for what we can"): a Gemini picture keeps its painted colour and
detail; a Blender proxy shape under it gives the true light direction (normals), height and the straight-down
shadow card with its underside (R top, G underside, A coverage).

  python3 blender/pixel_town/hybrid.py <unmatched gemini dir (pieces.json + atlases)> <out dir> id[,id...]

The proxy is seen by the game's corner camera at the picture's own texel size and anchor, so it lines up with
the painting pixel for pixel. Proxies: "auto" (landmarks, rocks: the picture's columns extruded as slabs at the
depth the outline shows, voxel-remeshed and smoothed into one rock) or a hand-built one (stalls: poles, awning,
counter, crates, so poles cast thin shadows and light passes under the awning).
Writes <out>/<id>_nh.png (normal + height, same layout as the atlas), <out>/<id>_hb.png (top card) and
<out>/<id>_proxy.png (preview of the proxy's shading).
"""
import json
import math
import os
import sys

import bpy
import bmesh  # noqa: F401
import numpy as np
from mathutils import Vector
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pixel_critters"))
import critters as C  # noqa: E402

PITCH = 35.0
SS = 2
TOP_MPP = 0.08
YAW = -45.0


class P:
    """Proxy parts under one root turned to the camera: local X = screen right, local Y = away from the camera."""
    def __init__(self):
        self.root = C.empty("root", (0, 0, 0))
        self.m = C.mat("proxy", (0.6, 0.6, 0.6))
        self.parts = []
        self.low = []           # goods and counters under a roof: left out of the underside pass (two layers only)

    def box(self, c, s, rx=0.0, ry=0.0, rz=0.0):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=c)
        ob = bpy.context.object
        ob.scale = s
        ob.rotation_euler = (rx, ry, rz)
        ob.data.materials.append(self.m)
        self.parts.append(ob)
        return ob

    def cyl(self, c, r, h, segs=10):
        bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=c)
        ob = bpy.context.object
        ob.data.materials.append(self.m)
        bpy.ops.object.shade_smooth()
        self.parts.append(ob)
        return ob

    def finish(self, remesh=0.0, smooth=0, yaw=YAW):
        if remesh > 0:
            bpy.ops.object.select_all(action="DESELECT")
            for ob in self.parts:
                ob.select_set(True)
            bpy.context.view_layer.objects.active = self.parts[0]
            bpy.ops.object.join()
            ob = bpy.context.object
            mod = ob.modifiers.new("vox", "REMESH")
            mod.mode = "VOXEL"
            mod.voxel_size = remesh
            bpy.ops.object.modifier_apply(modifier="vox")
            if smooth:
                sm = ob.modifiers.new("sm", "SMOOTH")
                sm.iterations = smooth
                sm.factor = 0.8
                bpy.ops.object.modifier_apply(modifier="sm")
            bpy.ops.object.shade_smooth()
            self.parts = [ob]
        for ob in self.parts:
            C.attach(ob, self.root)
        self.root.rotation_euler = (0, 0, math.radians(yaw))
        bpy.context.view_layer.update()


def auto_proxy(p, am, d):
    """The picture's columns as slabs: each see-through-separated run of a column is a block from its lower to its
    upper edge, as thick as the outline's depth, so spans hang and legs stand. Remeshed into one smooth rock."""
    mpp = float(d["m_per_px"])
    ax, ay = d["anchor"]
    sp, cp = math.sin(math.radians(PITCH)), math.cos(math.radians(PITCH))
    lab, nl = ndimage.label(am)
    if nl > 1:
        sizes = ndimage.sum(am, lab, range(1, nl + 1))
        am = np.isin(lab, 1 + np.where(sizes >= sizes.max() * 0.03)[0])
    cols = np.where(am.any(0))[0]
    width = (cols.max() - cols.min() + 1) * mpp
    T = max(width * (0.17 if d["kind"] == "landmark" else 0.38) * 2.0, 0.6)
    step = max(2, int(round(0.6 / mpp)))
    for x0 in range(cols.min(), cols.max() + 1, step):
        sub = am[:, x0:x0 + step].any(1)
        rows = np.where(sub)[0]
        if len(rows) == 0:
            continue
        # runs of solid rows, top to bottom
        br = np.split(rows, np.where(np.diff(rows) > 2)[0] + 1)
        u = (x0 + step * 0.5 - ax) * mpp
        for r in br:
            yt = (ay - r.min()) * mpp                # screen height of the run's top above the anchor
            yb = (ay - r.max()) * mpp
            grounded = yb < T * 0.5 * sp + 0.8
            # a hanging run (a span) is thinner than the body: its depth can't show more than half its picture
            t = T if grounded else min(T, (yt - yb) / sp * 0.5)
            if grounded:
                # its front foot where the picture's lowest pixel is, the body running back from there
                vf = min(-yb / sp, 0.0) if yb < 0 else 0.0
                vc = vf + t * 0.5
                z1 = (yt - (vc + t * 0.5) * sp) / cp + 0.4
                z0 = -0.3
            else:
                vc = 0.0
                z1 = (yt - t * 0.5 * sp) / cp + 0.3
                z0 = (yb + t * 0.5 * sp) / cp - 0.3
            if z1 - z0 < 0.4:
                continue
            p.box((u, vc, (z0 + z1) * 0.5), (step * mpp * 1.15, t, z1 - z0))
    p.finish(remesh=max(0.25, width / 90.0), smooth=8)


def stall_proxy(p, d, w, dp, roof, front_h, counter_h, goods=()):
    """A market stall in game axes (X east, Y north), its front to the west (the lower-left face in the corner view,
    where the pictures put the awning's low edge and the goods): four poles, an awning sloping down to the front,
    a counter along the back, goods in front."""
    x0, x1, y0, y1 = -dp * 0.5, dp * 0.5, -w * 0.5, w * 0.5
    for x, hh in ((x0, front_h), (x1, roof)):
        for y in (y0, y1):
            p.cyl((x, y, hh * 0.5), 0.05, hh)
    slope = math.atan2(roof - front_h, dp)
    p.box((0.0, 0.0, (roof + front_h) * 0.5 + 0.04), (dp / math.cos(slope) + 0.15, w + 0.1, 0.05), ry=slope)
    p.low.append(p.box((x1 - 0.35, 0.0, counter_h * 0.5), (0.6, w - 0.2, counter_h)))
    for g in goods:
        p.low.append(p.box((g[0], g[1], g[4] * 0.5), (g[2], g[3], g[4])))
    p.finish(yaw=0.0)


PROXIES = {
    "rock_arch": lambda p, am, d: auto_proxy(p, am, d),
    "ruined_arch": lambda p, am, d: auto_proxy(p, am, d),
    "mesa_butte": lambda p, am, d: auto_proxy(p, am, d),
    "balanced_rock": lambda p, am, d: auto_proxy(p, am, d),
    # fruit stall, read off the picture: poles 2.9 m apart across, 1.6 m deep, roof 2.3 m, a counter at the back
    # and crates stacked in front
    "mkt_stall_fruit": lambda p, am, d: stall_proxy(
        p, d, w=2.9, dp=1.7, roof=2.1, front_h=1.7, counter_h=0.9,
        goods=((-0.5, -0.6, 0.7, 1.2, 0.75), (-0.55, 0.7, 0.7, 1.0, 0.6), (-1.1, 0.0, 0.5, 2.0, 0.4))),
}


def camera(w, h, ax, ay, mpp):
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_d)
    bpy.context.scene.collection.objects.link(cam)
    cam.rotation_euler = (math.radians(90.0 - PITCH), 0, math.radians(YAW))
    bpy.context.view_layer.update()
    rot = cam.matrix_world.to_3x3()
    right, up, view = rot @ Vector((1, 0, 0)), rot @ Vector((0, 1, 0)), rot @ Vector((0, 0, -1))
    # the world origin (the piece's ground point) lands on the picture's anchor pixel
    target = right * ((w / 2.0 - ax) * mpp) + up * ((ay - h / 2.0) * mpp)
    cam.location = target - view * 150.0
    cam_d.ortho_scale = max(w, h) * mpp
    cam_d.clip_end = 400
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.resolution_x = w * SS
    sc.render.resolution_y = h * SS
    return cam


def straight(n, below):
    cam_d = bpy.data.cameras.new("top")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("top", cam_d)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = (0, 0, -150 if below else 150)
    cam.rotation_euler = (math.pi, 0, 0) if below else (0, 0, 0)
    cam_d.ortho_scale = n * TOP_MPP
    cam_d.clip_end = 400
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.resolution_x = n * 2
    sc.render.resolution_y = n * 2
    return cam


def render(sc, tmp, mode):
    C.set_mode(mode)
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    return C.read_exr(tmp)


def build(pid, d, col, nh0, out, sc, tmp):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    C.MATS.clear()
    rng = max(float(d["height_m"]) * 1.05, 0.5)
    C.HGT[0] = rng
    am = col[..., 3] > 128
    h, w = am.shape
    p = P()
    PROXIES[pid](p, am, d)
    mpp = float(d["m_per_px"])
    camera(w, h, d["anchor"][0], d["anchor"][1], mpp)
    if not pid.startswith(("rock", "ruined", "mesa", "balanced")):
        # a hand-built proxy: turn and size it to fit the picture best (overlap of the two outlines)
        base = p.root.rotation_euler.z
        best = None
        for k in range(4):
            for sc_ in (0.85, 0.92, 1.0):
                p.root.rotation_euler.z = base + k * math.pi / 2
                p.root.scale = (sc_, sc_, sc_)
                bpy.context.view_layer.update()
                aa = render(sc, tmp, 1)[..., 3].reshape(h, SS, w, SS).mean(axis=(1, 3)) > 0.3
                iou = (aa & am).sum() / max((aa | am).sum(), 1)
                if best is None or iou > best[0]:
                    best = (iou, k, sc_)
        print(pid, "fit: turn", best[1] * 90, "scale", best[2], "overlap %.2f" % best[0], flush=True)
        p.root.rotation_euler.z = base + best[1] * math.pi / 2
        p.root.scale = (best[2],) * 3
        bpy.context.view_layer.update()
    rn = render(sc, tmp, 1)
    rh = render(sc, tmp, 2)
    a = rn[..., 3]
    un = np.maximum(a[..., None], 1e-6)
    nv = rn[..., :3] / un * 2.0 - 1.0
    hv = rh[..., 0] / np.maximum(a, 1e-6)
    C.SS = SS
    pa = a.reshape(h, SS, w, SS).mean(axis=(1, 3))
    pn = C.box(nv, a)
    ph = C.box(hv, a)
    # fuse: the proxy's big shape, the painting's own small detail (its normal minus its blur)
    g_n = nh0[..., :2].astype(np.float32) / 255.0 * 2.0 - 1.0
    detail = g_n - ndimage.gaussian_filter(g_n, (2.5, 2.5, 0))
    on = (pa > 0.3) & am
    # soft weight: full inside the proxy, fading over a few texels at its edge (no seams where it misses the paint)
    wgt = np.clip(ndimage.gaussian_filter(ndimage.binary_erosion(on, iterations=2).astype(np.float32), 2.0) * 1.6, 0, 1)
    # the proxy's big shape only: blurred (inside its outline) so the slab seams and remesh creases don't show
    cw_ = ndimage.gaussian_filter(on.astype(np.float32), 3.0)
    pnx = ndimage.gaussian_filter(np.where(on, pn[..., 0], 0.0), 3.0) / np.maximum(cw_, 1e-3)
    pny = ndimage.gaussian_filter(np.where(on, pn[..., 1], 0.0), 3.0) / np.maximum(cw_, 1e-3)
    nx = wgt * (pnx + detail[..., 0] * 0.8) + (1 - wgt) * g_n[..., 0]
    ny = wgt * (pny + detail[..., 1] * 0.8) + (1 - wgt) * g_n[..., 1]
    ln = np.maximum(np.sqrt(nx * nx + ny * ny), 1.0)
    nh = nh0.copy()
    nh[..., 0] = np.clip((nx / ln * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)
    nh[..., 1] = np.clip((ny / ln * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)
    # height: the proxy's where it covers (same range as the atlas: height_m), else the painting's
    hr = float(d["height_m"])
    ph = ndimage.gaussian_filter(np.where(on, ph, 0.0), 2.0) / np.maximum(ndimage.gaussian_filter(on.astype(np.float32), 2.0), 1e-3)
    phv = np.where(on, np.clip(ph * rng / hr * 255, 0, 255), nh0[..., 2].astype(np.float32))
    nh[..., 2] = np.clip(wgt * phv + (1 - wgt) * nh0[..., 2], 0, 255).astype(np.uint8)
    Image.fromarray(nh).save(os.path.join(out, pid + "_nh.png"))
    # preview: the proxy lit from the upper left, and the painting's coverage it misses in red
    lit = np.clip(0.35 + 0.65 * (pn[..., 0] * -0.5 + pn[..., 1] * 0.6 + pn[..., 2] * 0.62), 0, 1)
    pv = np.zeros((h, w, 3), np.uint8)
    pv[..., :] = (np.where(pa > 0.3, lit, 0.0)[..., None] * 230).astype(np.uint8)
    miss = am & (pa <= 0.3)
    pv[miss] = (200, 40, 40)
    extra = (pa > 0.3) & ~am
    pv[extra] = (40, 90, 200)
    Image.fromarray(pv).save(os.path.join(out, pid + "_proxy.png"))
    # straight-down card: top heights from above, undersides from below
    span = max(w, h) * mpp
    n = int(math.ceil((span + 2.0) / TOP_MPP / 4.0)) * 4
    straight(n, False)
    t = render(sc, tmp, 2)
    straight(n, True)
    for ob in p.low:
        ob.hide_render = True
    bt = render(sc, tmp, 2)
    for ob in p.low:
        ob.hide_render = False
    ta = t[..., 3].reshape(n, 2, n, 2).mean(axis=(1, 3))
    th = (t[..., 0] / np.maximum(t[..., 3], 1e-6)).reshape(n, 2, n, 2).max(axis=(1, 3))
    bh = (bt[..., 0] / np.maximum(bt[..., 3], 1e-6)).reshape(n, 2, n, 2).min(axis=(1, 3))
    bh = bh[:, ::-1]           # seen from below the picture is mirrored east-west
    bh = np.where(bh * rng < 0.25, 0.0, bh)          # touching the ground: solid
    card = np.zeros((n, n, 4), np.uint8)
    card[..., 0] = np.clip(th * 255 + 0.5, 0, 255)
    card[..., 1] = np.clip(np.minimum(bh, th) * 255 + 0.5, 0, 255)
    card[..., 3] = np.where(ta > 0.4, 255, 0)
    card = card[::-1]          # north (+Y) at the top, as the town cards
    Image.fromarray(card).save(os.path.join(out, pid + "_hb.png"))
    cov = card[..., 3] > 0
    print(pid, "proxy covers %.0f%% of the picture, %.0f%% extra" % (100 * (on.sum() / max(am.sum(), 1)),
          100 * (extra.sum() / max(am.sum(), 1))), "card", n, "underside %.0f%%" % (100 * (card[..., 1][cov] > 0).mean()),
          "range", round(rng, 2), flush=True)
    return {"img": pid + "_hb.png", "range": round(rng, 2), "size": [n * TOP_MPP, n * TOP_MPP]}


def main():
    args = C.script_args()
    src, out, ids = args[0], args[1], args[2].split(",")
    os.makedirs(out, exist_ok=True)
    lib = json.load(open(os.path.join(src, "pieces.json")))
    C.SS = SS
    sc = C.reset()
    sc.cycles.samples = 4
    tmp = "/tmp/hybrid_frame.exr"
    cards = {}
    for pid in ids:
        d = lib["pieces"][pid]
        a = lib["atlases"][d["atlas"]]
        x, y, w, h = d["rect"]
        col = np.asarray(Image.open(os.path.join(src, os.path.basename(a["col"]))).convert("RGBA"))[y:y + h, x:x + w]
        nh0 = np.asarray(Image.open(os.path.join(src, os.path.basename(a["nh"]))).convert("RGBA"))[y:y + h, x:x + w]
        cards[pid] = build(pid, d, col, nh0, out, sc, tmp)
    json.dump(cards, open(os.path.join(out, "cards.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
