"""Where light passes UNDER a thing: the lowest free-hanging surface over every spot, written into the G of its top-down height
picture (pixel/town/top/<id>_hb.png; R = top, A = there at all). G = 0 stays "solid down to the ground". The game's height buffer
keeps both (pixel_pieces.gd), so an awning, a solar table, a tower on legs or a dish on a mast throws the shadow of its own shape
instead of a block's (Grigor 01-01: "better more accurate and dynamic shadows").
  python3 undersides.py <game/pixel/town> [id,id,...] [part/of]
Nothing is drawn: each piece's model is built again and looked at with rays from below, so 270 pieces take a few minutes."""
import importlib
import json
import os
import random
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from PIL import Image  # noqa: E402

import town as T  # noqa: E402

ALL, ROOMS = dict(T.KINDS), dict(T.INSIDE)      # (each kit script empties the list for itself)
for f in ("camp", "campkit", "canyon", "caveprops", "creek", "creek2", "farm", "flora", "forest", "forest2", "ground", "infra", "life", "market",
          "nature", "padkit", "padkit2", "pens", "relics", "rocks2", "ruins", "saltflat", "security", "street", "trailkit", "vehicles",
          "wildsigns", "woods", "wreck", "wreck2", "yards", "rich"):
    if f == "rich":
        T.KINDS.update(ALL)
    importlib.import_module(f)
    ALL.update(T.KINDS)
    ROOMS.update(T.INSIDE)
T.KINDS.update(ALL)
T.INSIDE.update(ROOMS)
import extras as X  # noqa: E402

X.register()
C = T.C
LOW = .45          # what hangs lower than this lets no light through worth showing


def model(name):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    C.MATS.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    C.HGT[0], C.WEAR[0] = T.RANGE, None
    b = T.B()
    T.KINDS[name][0](b)
    s = T.INSIDE.get(name, {})
    sh = s.get("out_centre") or s.get("centre")
    if sh:
        b.root.location = (-sh[0], -sh[1], -s.get("out_dy", 0.0))
    bpy.context.view_layer.update()
    return b


def tree(b):
    vs, fs, sheet = [], [], []
    rnd = random.Random(7)
    dg = bpy.context.evaluated_depsgraph_get()
    for ob in b.root.children_recursive:
        if ob.type != "MESH" or ob.hide_render or ob.is_holdout:
            continue
        me = ob.evaluated_get(dg).to_mesh()
        mw = Matrix.Translation((0, 0, rnd.uniform(-.03, .03))) @ ob.matrix_world      # (faces that lie in one another are told apart)
        n = len(vs)
        pts = [mw @ v.co for v in me.vertices]
        if not pts:
            continue
        use = {}
        for p in me.polygons:
            for e in p.edge_keys:
                use[e] = use.get(e, 0) + 1
        shut = all(k > 1 for k in use.values())
        flat = not shut and min(p.z for p in pts) > LOW        # cloth, a lone panel: both its faces are the same sheet
        turn = mw.determinant() < 0
        vs += pts
        for p in me.polygons:
            q = [n + i for i in p.vertices]
            fs.append(q[::-1] if turn else q)
            sheet.append(flat)
    return BVHTree.FromPolygons(vs, fs), sheet


UP = Vector((0, 0, 1))


def look(bv, sheet, x, y):
    """the lowest free-hanging surface over this spot, 0 = solid from the ground, None = nothing there"""
    z, wind, hang, n = LOW, 0, 0.0, 0
    for _ in range(80):
        h, nrm, i, _d = bv.ray_cast(Vector((x, y, z)), UP, 60.0)
        if h is None:
            break
        n += 1
        if hang == 0.0 and (sheet[i] or nrm.z < 0):
            hang = h.z
        if not sheet[i]:
            wind += 1 if nrm.z > 0 else -1          # more ways out than in = we began inside something that stands on the ground
        z = h.z + .00002          # (a lamp head .3 mm over its glass: a longer step jumps a face and the count is off)
    if n == 0:
        return 0.0 if bv.ray_cast(Vector((x, y, -4.0)), UP, 60.0)[0] else None
    return 0.0 if wind > 0 else hang


def grey(a, k, f, back=False):
    """the lowest (or highest) of each k x k block of cells"""
    o = range(-k + 1, 1) if back else range(k)
    p = np.pad(a, k)
    return f([np.roll(p, (-i, -j), (0, 1)) for i in o for j in o], axis=0)[k:-k, k:-k]


def main():
    out = sys.argv[1]
    lib = json.load(open([os.path.join(out, f) for f in ("town_pieces.json", "extras.json") if os.path.exists(os.path.join(out, f))][0]))["pieces"]
    want = sys.argv[2].split(",") if len(sys.argv) > 2 and sys.argv[2] != "all" else [k for k in sorted(lib) if "top" in lib[k] and k in T.KINDS and ("." not in k or k.split(".")[1] in X.GROUND)]
    if len(sys.argv) > 3:
        a, n = (int(v) for v in sys.argv[3].split("/"))
        want = want[a::n]
    C.reset()
    for name in want:
        f = os.path.join(out, "top", name.replace(".", "_") + "_hb.png")
        im = np.array(Image.open(f).convert("RGBA"))
        n = im.shape[0]
        if name == "town_cave" or n > 420:
            continue
        try:
            bv, sheet = tree(model(name))
        except Exception as e:      # noqa: BLE001
            print("SKIP", name, e, flush=True)
            continue
        g = np.zeros((n, n), np.uint8)
        mpp, rng = lib[name]["top"]["size"][0] / n, lib[name]["top"]["range"]      # (the kits do not all draw at one scale)
        seen, edge = 0, []
        for j, i in np.argwhere(im[..., 3] > 127):
            x, y = (i + .5 - n / 2) * mpp, (n / 2 - j - .5) * mpp
            got = [v for v in (look(bv, sheet, x + dx, y + dy) for dx in (-.03, 0, .03) for dy in (-.03, 0, .03)) if v is not None]
            if not got:
                edge.append((j, i))
            else:
                seen += 1
                solid = sum(v == 0.0 for v in got)
                if solid < 2 and solid < len(got):
                    lo = min(v for v in got if v > 0)
                    g[j, i] = int(min(255, max(1, lo / rng * 255)))
        for j, i in edge:                        # a rim cell the model only brushes: as its neighbours
            g[j, i] = g[max(0, j - 1):j + 2, max(0, i - 1):i + 2].max()
        # thin walls and legs are two cells wide, so the game's own grid (10 cm and up) never steps through them
        sol = (g == 0) & (im[..., 3] > 127)
        g[sol | np.roll(sol, 1, 0) | np.roll(sol, 1, 1)] = 0
        tot = int((im[..., 3] > 127).sum())
        part = int((g > 3).sum())
        if seen < tot * .9:
            print("OTHER SHAPE", name, seen, tot, flush=True)      # (drawn by something newer than its script: left as it is)
            continue
        # a railing round a roof would count as a wall standing on it: what is narrower than .4 m up there goes
        r = im[..., 0].astype(np.int32)
        k = max(2, int(round(.4 / mpp)))
        low = grey(grey(r, k, np.min), k, np.max, back=True)
        rail = (r - low > .5 / rng * 255) & (low > .8 / rng * 255) & (g == 0)
        im[..., 0] = np.where(rail, low, r)
        im[..., 1] = np.minimum(g, im[..., 0])
        Image.fromarray(im).save(f)
        print(name, "%d%%" % (100 * part / max(1, tot)), flush=True)


if __name__ == "__main__":
    main()
