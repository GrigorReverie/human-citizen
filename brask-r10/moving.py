# Moving parts for the game (round 16): landing legs, gear-bay doors and the stern ramp, keyed as affine transforms.
#   python moving.py [out.json]   (bpy module)  -> keys only, for checks;  export.py calls keys() and puts them in brask_export.json
# Every leg / door / ramp piece is rebuilt by a2.build at a series of poses. For each piece the transform that carries its
# rest shape (landed, gear down, ramp shut, kneel 0 = the glb) onto the posed shape is fitted (least squares, affine, so the
# telescoping rams stretch). Keys are in the ship's own frame (the hover height and the kneel drop are taken out), already in
# glTF / Godot axes (x, z, -y), as 12 floats: basis columns x, y, z then origin. The game lerps neighbouring keys.
# Channels (the game uses exactly one per frame, they meet end to end):
#   hang   ship height above the ground 0 .. 3 m, gear down: legs stretch from landed (0) to hanging free (3)
#   fold   0 .. 1 at hang 3: bay doors open -> legs fold into the sponsons -> doors close (1 = gear up)
#   kneel  0 .. 1 on the ground: hips drop 2.6 m, legs bend (the game lowers the ship itself)
#   ramp   1 .. 0 while kneeling: upper door lifts first, then the leaf + toe lower to the pad (0 = open)
import sys, os, json, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy
import numpy as np
from mathutils import Matrix, Vector
import kit, a2

MOVERS = ("LEG_", "RAMP_")
def is_mover(n): return n.startswith(MOVERS) or ("bay" in n and "_door" in n and n.startswith(("A_fbay", "A_rbay")))
def base_name(n): return n.split(".")[0]

CHANNELS = {
    "hang":  dict(vals=[0.0, 0.1, 0.25, 0.4, 0.6, 0.8, 1.0, 1.3, 1.7, 2.2, 3.0], arg=lambda v: dict(pose=0.0, z0=v, ramp_pose=1.0, kneel=0.0)),
    "fold":  dict(vals=[i / 20 for i in range(21)], arg=lambda v: dict(pose=v, z0=3.0, ramp_pose=1.0, kneel=0.0)),
    "kneel": dict(vals=[i / 10 for i in range(11)], arg=lambda v: dict(pose=0.0, z0=0.0, ramp_pose=1.0, kneel=v)),
    "ramp":  dict(vals=[i / 20 for i in range(21)], arg=lambda v: dict(pose=0.0, z0=0.0, ramp_pose=v, kneel=1.0)),
}

def fresh():
    bpy.ops.wm.read_homefile(use_empty=True); kit.MATS.clear()

def shapes(**kw):
    """name -> (N,3) world vertices of every moving piece, in the ship frame (hover lift and kneel taken out)."""
    fresh(); a2.build(kw["pose"], kw["z0"], ramp_pose=kw["ramp_pose"], kneel=kw["kneel"], tilt=0.0)
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    back = Matrix.Translation((0, 0, -kw["z0"]))
    if kw["kneel"] > 0: back = a2.kneel_matrix(kw["kneel"]).inverted() @ back
    out = {}
    for o in bpy.data.objects:
        if o.type != 'MESH' or o.hide_render or not is_mover(o.name): continue
        me = o.evaluated_get(dg).to_mesh(); mw = back @ o.matrix_world
        out[base_name(o.name)] = np.array([tuple(mw @ v.co) for v in me.vertices])
        o.evaluated_get(dg).to_mesh_clear()
    return out

C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)      # Blender (x, y, z) -> glTF (x, z, -y)

def fit(a, b):
    """affine A (3x4) with b ~ A [a; 1]; returns it in glTF axes + the worst error (m)."""
    X = np.hstack([a, np.ones((len(a), 1))])
    M, *_ = np.linalg.lstsq(X, b, rcond=None)            # (4,3): b = X M
    A = M.T                                               # 3x4
    err = float(np.abs(X @ M - b).max()) if len(a) else 0.0
    L = C @ A[:, :3] @ C.T; t = C @ A[:, 3]
    return [round(float(x), 5) for x in (list(L[:, 0]) + list(L[:, 1]) + list(L[:, 2]) + list(t))], err

def keys():
    rest = shapes(pose=0.0, z0=0.0, ramp_pose=1.0, kneel=0.0)
    out = dict(parts={n: dict(centre=[round(float(x), 4) for x in (C @ v.mean(0))]) for n, v in rest.items()},
               channels={c: d["vals"] for c, d in CHANNELS.items()}, worst={})
    for c, d in CHANNELS.items():
        for v in d["vals"]:
            sh = shapes(**d["arg"](v))
            for n, r in rest.items():
                if n not in sh or len(sh[n]) != len(r):
                    raise RuntimeError(f"{n} changed topology at {c}={v}")
                k, e = fit(r, sh[n])
                out["parts"][n].setdefault(c, []).append(k)
                out["worst"][c] = max(out["worst"].get(c, 0.0), e)
    out["worst"] = {c: round(e, 4) for c, e in out["worst"].items()}
    return out

if __name__ == "__main__":
    k = keys()
    p = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "out_export", "moving.json")
    os.makedirs(os.path.dirname(p), exist_ok=True); json.dump(k, open(p, "w"))
    print("parts", len(k["parts"]), "worst fit error (m):", k["worst"])
