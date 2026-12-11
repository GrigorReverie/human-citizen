# clipping test: leg parts vs gear bays / doors / hull, over the whole gear + kneel range.
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_homefile(use_empty=True)
import kit, a2
VAR = [a for a in sys.argv[1:] if a in ("A", "B", "C", "D", "r10")]
if VAR: a2.set_mount(VAR[0])
FAST = "fast" in sys.argv
INSIDE_OK = ("_hipj",)   # pivots live inside the bay

def world_bm(o, dg):
    bm = bmesh.new(); bm.from_object(o, dg); bm.transform(o.matrix_world); return bm

def clear():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0: bpy.data.meshes.remove(m)

def edges_hits(bm, tree):
    hits = []
    for e in bm.edges:
        a, b = e.verts[0].co, e.verts[1].co; d = b - a; L = d.length
        if L < 1e-4: continue
        loc, nrm, idx, dist = tree.ray_cast(a, d / L, L)
        if loc is not None: hits.append(loc.copy())
    return hits

# (gear, z0, kneel, tilt): gear moves in hover (pods down), touchdown in hover, pods swing level, then kneel
states = [(g, 3.0, 0.0, 1.0) for g in [1.0, 0.97, 0.93, 0.9, 0.86, 0.82, 0.75, 0.68, 0.6, 0.52, 0.45, 0.38, 0.3, 0.22, 0.15, 0.08, 0.0]] + \
         [(0.0, z, 0.0, 1.0) for z in (1.5, 0.0, -0.2)] + [(0.0, 0.0, 0.0, t) for t in (0.75, 0.5, 0.25, 0.0)] + \
         [(1.0, 3.0, 0.0, t) for t in (0.75, 0.5, 0.25, 0.0)] + [(0.0, 0.0, k, 0.0) for k in (0.25, 0.5, 0.75, 1.0)]
if FAST:
    states = [(g, 3.0, 0.0, 1.0) for g in (1.0, 0.6, 0.3, 0.0)] + [(0.0, z, 0.0, 1.0) for z in (0.0, -0.2)] + \
             [(0.0, 0.0, 0.0, t) for t in (0.75, 0.5, 0.25)] + [(1.0, 3.0, 0.0, t) for t in (0.75, 0.5, 0.25, 0.0)] + [(0.0, 0.0, k, 0.0) for k in (0.5, 1.0)]
MOVERS = ("LEG_", "A_fpod", "A_rpod", "A_fcheek", "A_rcheek", "A_fstrut", "A_rstrut")
def grp(n):
    for pre, g in (("A_fpod", "f"), ("A_fcheek", "f"), ("A_fstrut", "f"), ("A_fmount", "f"), ("A_rpod", "r"), ("A_rcheek", "r"), ("A_rstrut", "r"), ("A_rmount", "r")):
        if n.startswith(pre): return g + ("-" if n[len(pre):].startswith("-1") else "+")
    return None
LOWZ = []
total = 0
REPORT = {}
for g, z, k, tl in states:
    clear(); kit.MATS.clear()
    a2.build(g, z, ramp_pose=1.0, kneel=k, tilt=tl)
    dg = bpy.context.evaluated_depsgraph_get(); bpy.context.view_layer.update()
    legs = [o for o in bpy.data.objects if o.name.startswith(MOVERS) and o.type == 'MESH']
    others = [o for o in bpy.data.objects if not o.name.startswith(("LEG_", "RAMP")) and o.type == 'MESH'
              and not o.name.endswith("_cut") and not any(t in o.name for t in ("_well", "_rib", "A_glass", "A_pilot", "A_seat", "A_console", "Sphere"))]
    obm = {o.name: world_bm(o, dg) for o in others}
    otree = {n: BVHTree.FromBMesh(b) for n, b in obm.items()}
    openings = a2.bay_openings(z, k) if hasattr(a2, "bay_openings") else []
    rep = {}
    for L in legs:
        if any(t in L.name for t in INSIDE_OK): continue
        if L.name.startswith(("A_fstrut", "A_rstrut")) and a2.pod_matrix(L.name, 1.0) is None: continue   # fixed wing parts
        pod = L.name.startswith(MOVERS[1:])
        if pod and z >= 0 and k == 0:
            LOWZ.append((round(min(v.co.z for v in L.data.vertices) if False else 0, 2)))
        lb = world_bm(L, dg); ltree = BVHTree.FromBMesh(lb)
        lmin = min(v.co.z for v in lb.verts); lmax = max(v.co.z for v in lb.verts)
        if pod and lmin < 0.3: rep[(L.name.split("_", 1)[1], "GROUND")] = round(lmin, 2)
        for n, t in otree.items():
            if pod and grp(n) is not None and grp(n) == grp(L.name): continue   # same mount assembly (pod, wing, hub, axle)
            if pod and n.startswith(("A_fpod", "A_rpod", "A_fcheek", "A_rcheek")) and grp(n) != grp(L.name) and False: pass
            hs = edges_hits(lb, t) + edges_hits(obm[n], ltree)
            REPORT.setdefault((L.name, n), []).extend(hs)
            # crossings through an open bay mouth are allowed
            hs = [h for h in hs if not any(op(h) for op in openings)]
            if hs: rep[(L.name.split("_", 1)[1], n)] = len(hs)
        lb.free()
    for b in obm.values(): b.free()
    total += len(rep)
    print(f"g={g:.2f} z={z:.1f} k={k:.2f} t={tl:.2f}: " + (", ".join(f"{a}x{b}:{c}" for (a, b), c in sorted(rep.items())) if rep else "clean"), flush=True)
print("TOTAL", total)
