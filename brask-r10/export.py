# Brask game export (round 14): one GLB the game can switch, plus a JSON that says how.
#   blender -b -P export.py -- [out_dir] [quick]      (or: python export.py with the bpy module)
# What it writes (out_dir, default ./out_export):
#   brask.glb          the landed ship (gear down, ramp shut, pods level), real metres, nose +X, made of:
#                      base_*            always shown
#                      dmg_<zone>_L<n>   n = 0 intact .. 3 wrecked: show exactly ONE level per zone (13 zones, see damage_model.py)
#                      open_<panel>      a service panel opened: show it INSTEAD of dmg_<zone>_L0 (zone undamaged only)
#                      livery_<name>     stencils + patches of a paint job: show one
#                      pivot_tilt_pod_N  engine pods: turn about the pivot's local Y (0 = flight, -90 deg = hover)
#                      pivot_break_<wing> outer wing + pod: turn about local X by the JSON angle when that wing is wrecked (L3)
#   brask_export.json  zones (hit boxes, levels, events), groups per pivot, pivots, paint-zone materials + livery colours,
#                      glow materials, damage decals per zone/level (scorch, soot, bare metal ...), panels.
# How a damage level is cut out: every skin is pre-split on the zone hit boxes (bisect planes), so the faces inside a zone's box
# form a panel that is swapped as a whole; parts that move or vanish (doors, cheeks, fins, plates) are swapped whole.
import sys, os, json, math, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
OUT = next((a for a in argv if a not in ("quick",)), os.path.join(HERE, "out_export")); os.makedirs(OUT, exist_ok=True)
QUICK = "quick" in argv
import bpy, bmesh
from mathutils import Vector, Matrix
import kit, a2, art, art_look, art_damage as AD, damage_model as dm
import moving

AD.EXPORT[0] = True
_noop = lambda *a, **k: None
art_look.apply_livery = _noop                      # keep plain materials; the game paints the zone materials itself
LIFT = a2.LIFT
MAT_NAME = {"paint": "zone_main", "olive": "zone_second", "gun": "zone_under", "orange": "zone_accent", "decal_1": "zone_decal1",
            "decal_2": "zone_decal2", "window": "glass", "nozglow": "glow_fire", "nozblue": "glow_blue", "patch_a": "zone_patch_a",
            "patch_b": "zone_patch_b"}
PIECE = ("ART_svc_", "ART_nsvc_", "ART_o2")        # runs that split into pieces at a hole: cut them to the zone box like skins
SKINS = ("A_hull", "A_nose", "A_tier", "A_bay", "A_fpod", "A_rpod", "A_fstrut", "A_rstrut", "A_win", "A_spine", "A_sidepl",
         "ART_frames", "ART_stringers", "ART_deck", "ART_nose_", "ART_nlow_")
BIG = ("A_hull", "A_nose", "A_tier", "A_bay", "A_fpod", "A_rpod", "A_fstrut", "A_rstrut", "A_win", "A_spine")
PANEL_ZONE = {"bay_L": "side_bay_L", "bay_R": "side_bay_R", "wing_FL": "wing_FL", "wing_FR": "wing_FR", "wing_RL": "wing_RL",
              "wing_RR": "wing_RR", "cowl_1": "pod_1", "cowl_2": "pod_2", "cowl_3": "pod_3", "cowl_4": "pod_4"}

def boxes(z):   # zone hit boxes in world coords (landed, gear down: model z + LIFT)
    return [(x0, x1, y0, y1, z0 + LIFT, z1 + LIFT) for x0, x1, y0, y1, z0, z1 in dm.ZONES[z]["box"]]
def inside(p, bx): return any(b[0] <= p[0] <= b[1] and b[2] <= p[1] <= b[3] and b[4] <= p[2] <= b[5] for b in bx)

def fresh():
    bpy.ops.wm.read_homefile(use_empty=True)
    kit.MATS.clear(); art.CUTMAT = None; art.ATTACH.clear(); art.HOST.clear(); art.GROUND.clear(); art.GROUND_LAY.clear()

def presplit():
    """bisect every skin on all zone-box planes, so no face straddles a box edge (identical in every build)."""
    planes = []
    for z in dm.ZONES:
        for x0, x1, y0, y1, z0, z1 in dm.ZONES[z]["box"]:
            planes += [((x0, 0, 0), (1, 0, 0)), ((x1, 0, 0), (1, 0, 0)), ((0, y0, 0), (0, 1, 0)), ((0, y1, 0), (0, 1, 0)),
                       ((0, 0, z0), (0, 0, 1)), ((0, 0, z1), (0, 0, 1))]
    planes = list({(tuple(round(c, 4) for c in p), n) for p, n in planes})
    for o in list(bpy.data.objects):
        if o.type != 'MESH' or not o.name.startswith(SKINS): continue
        art.bake(o); bm = bmesh.new(); bm.from_mesh(o.data)
        for p, n in planes:   # object local coords = model coords (the lift is in the object matrix)
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=Vector(p), plane_no=Vector(n))
        bm.to_mesh(o.data); bm.free()

def build(livery="factory", zones=None, maint=None):
    fresh()
    a2.build(0.0, 0.0, ramp_pose=1.0, kneel=0.0, tilt=0.0)
    presplit()
    art.apply(livery, 0, landed=True, glow=1.0, blue=1.0, zones=zones or {}, maint=maint or False)
    return snapshot()

def snapshot():
    """name -> dict(faces=[(world verts, material)], mw) of every mesh object (evaluated, world coords)."""
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); out = {}
    for o in bpy.data.objects:
        if o.type not in ('MESH', 'CURVE', 'FONT') or o.hide_render: continue
        oe = o.evaluated_get(dg); me = oe.to_mesh(); mw = o.matrix_world
        mats = [ms.material.name if ms.material else "none" for ms in o.material_slots] or ["none"]
        vs = [mw @ v.co for v in me.vertices]
        faces = [([tuple(round(c, 5) for c in vs[i]) for i in p.vertices], mats[min(p.material_index, len(mats) - 1)]) for p in me.polygons]
        oe.to_mesh_clear()
        out[o.name] = dict(faces=faces, host=art.HOST.get(o.name, o.name))
    out["__fields__"] = [dict(f) for f in art_look.FIELDS]
    out["__ground__"] = sorted(art.GROUND)
    out["__mats__"] = {m.name: mat_info(m) for m in bpy.data.materials}
    return out

def mat_info(m):
    p = m.node_tree.nodes.get("Principled BSDF") if m.use_nodes and m.node_tree else None
    if p is None: return dict(col=list(m.diffuse_color)[:3], rough=0.6, metal=0.0, emit=None, es=0.0)
    em = p.inputs.get("Emission Color"); es = p.inputs.get("Emission Strength")
    return dict(col=list(p.inputs["Base Color"].default_value)[:3], rough=p.inputs["Roughness"].default_value, metal=p.inputs["Metallic"].default_value,
                emit=list(em.default_value)[:3] if em else None, es=es.default_value if es else 0.0)

def key(faces): return sorted((tuple(sorted(f)), m) for f, m in faces)
def cen(f): n = len(f[0]); return tuple(sum(v[i] for v in f[0]) / n for i in range(3))
PARTS = ("ART_frames", "ART_stringers", "ART_deck", "ART_nose_", "ART_nlow_")   # many small solids: a part goes in or out as a whole
def part_cens(faces):
    """per face: centre of its loose part (faces sharing vertices)."""
    par = {}
    def fd(a):
        while par.setdefault(a, a) != a: par[a] = par[par[a]]; a = par[a]
        return a
    for f, m in faces:
        for v in f[1:]: par[fd(v)] = fd(f[0])
    acc = {}
    for f, m in faces:
        r = fd(f[0]); c = cen((f, m)); s = acc.setdefault(r, [0.0, 0.0, 0.0, 0])
        s[0] += c[0]; s[1] += c[1]; s[2] += c[2]; s[3] += 1
    return [tuple(acc[fd(f[0])][i] / acc[fd(f[0])][3] for i in range(3)) for f, m in faces]
def split(n, faces, bx):
    """faces of part n inside / outside the boxes."""
    cs = part_cens(faces) if n.startswith(PARTS) else [cen(f) for f in faces]
    i = [f for f, c in zip(faces, cs) if inside(c, bx)]; o = [f for f, c in zip(faces, cs) if not inside(c, bx)]
    return i, o

# ---------------------------------------------------------------- pivots: which part hangs on what
def pivot_of(name, host):
    """root | tilt_pod_N | break_wing_X (outer wing) | move_<piece> (legs, bay doors, ramp: keyed, see moving.py);
    pods on a wing tip are inside that wing's break pivot."""
    for nm in (name, host):
        if moving.is_mover(nm): return "move_" + moving.base_name(nm)
    for z, d in dm.ZONES.items():
        if d["kind"] != "wing": continue
        s = 1 if d["side"] == "L" else -1
        if name.startswith(AD.tip_movers(d["front"], s)) or host.startswith(AD.tip_movers(d["front"], s)):
            pp = ("A_fpod" if d["front"] else "A_rpod") + str(s); cp = pp.replace("pod", "cheek")
            if name.startswith((pp, cp, "ST_eng" + pp, "ART_podpetals" + pp)) or host.startswith((pp, cp)): return f"tilt_pod_{d['pod']}"
            return f"break_{z}"
    return "root"
PIVOT_PARENT = {f"tilt_pod_{d['pod']}": f"break_{z}" for z, d in dm.ZONES.items() if d["kind"] == "wing"}
PIVOT_PARENT.update({f"break_{z}": "root" for z, d in dm.ZONES.items() if d["kind"] == "wing"})

def pivots():
    out = {}
    for z, d in dm.ZONES.items():
        if d["kind"] != "wing": continue
        s = 1 if d["side"] == "L" else -1; st = a2.MOUNTS["A"]["f" if d["front"] else "r"]
        zl = art.wpt(st, s, AD.YB, 0.4, -0.3)[2]
        out[f"break_{z}"] = dict(origin=[0.0, s * AD.YB, round(zl + LIFT, 4)], axis=[1, 0, 0], wrecked_deg=-s * 16,
                                 note=f"turn when {z} is at level 3 (wrecked)")
        pod = a2.FPOD if d["front"] else a2.RPOD; pv = a2.pod_pivot(pod, s)
        out[f"tilt_pod_{d['pod']}"] = dict(origin=[round(pv.x, 4), round(pv.y, 4), round(pv.z + LIFT, 4)], axis=[0, 1, 0], hover_deg=-a2.TILT_MAX,
                                           note="0 = flight (nozzles aft), hover = nozzles down; speed bands hover <=60 m/s, part tilt 60-120, flight above")
    return out

# ---------------------------------------------------------------- the variants
def main():
    t0 = time.time()
    MOVING = moving.keys()
    print(f"moving pieces keyed: {len(MOVING['parts'])}, worst fit {MOVING['worst']}, {time.time() - t0:.0f} s", flush=True)
    clean = build()
    print(f"clean: {len(clean) - 2} parts, {time.time() - t0:.0f} s", flush=True)
    variants = {}   # zone -> {level or 'open:<panel>': snapshot}
    zl = list(dm.ZONES) if not QUICK else ["pod_2", "wing_FR", "side_bay_R", "cockpit"]
    for z in zl:
        for lv in (1, 2, 3):
            t = time.time(); variants.setdefault(z, {})[lv] = build(zones={z: lv}); print(f"{z} L{lv}: {time.time() - t:.0f} s", flush=True)
    for pn, z in PANEL_ZONE.items():
        if z not in zl: continue
        t = time.time(); variants[z][f"open_{pn}"] = build(maint=[pn]); print(f"open {pn}: {time.time() - t:.0f} s", flush=True)
    trader = build("trader")
    breaks = pivots()
    # touched parts per zone: whole swaps (moved / gone / new) and box-cut skins (changed inside the box)
    names = [n for n in clean if not n.startswith("__")]
    ckey = {n: key(clean[n]["faces"]) for n in names}
    plan = {}; report = {}
    for z, vs in variants.items():
        bx = boxes(z); whole, cutp, new = set(), set(), {}
        for v, snap in vs.items():
            for n in names:
                if n not in snap: whole.add(n); continue
                if key(snap[n]["faces"]) == ckey[n]: continue
                if n.startswith(SKINS + PIECE): cutp.add(n)
                else: whole.add(n)
            for n in snap:
                if n.startswith("__") or n in clean: continue
                new.setdefault(v, []).append(n)
        cutp -= whole
        # check: everything a cut part changed lies inside the zone box
        bad = 0; who = {}
        for v, snap in vs.items():
            for n in cutp:
                if n not in snap: continue
                a = {(tuple(sorted(f)), m) for f, m in split(n, snap[n]["faces"], bx)[1]}
                b = {(tuple(sorted(f)), m) for f, m in split(n, clean[n]["faces"], bx)[1]}
                if a ^ b:
                    bad += len(a ^ b); who[f"{n}@{v}"] = len(a ^ b)
                    xs = [c for f in (a ^ b) for c in f[0]]
                    who[f"{n}@{v}"] = (len(a ^ b), [round(min(c[i] for c in xs), 2) for i in range(3)], [round(max(c[i] for c in xs), 2) for i in range(3)])
        # small parts that moved or lost pieces outside the box (hanging plates, torn service runs): swap them whole instead;
        # big skins keep the cut (their few outside changes are only the exact boolean re-splitting faces, same surface)
        for k in list(who):
            n = k.split("@")[0]
            if not n.startswith(BIG): cutp.discard(n); whole.add(n); bad -= who.pop(k)[0]
        if who: print("  outside-box changes (big skins, re-split only):", who, flush=True)
        plan[z] = dict(whole=whole, cut=cutp, new=new); report[z] = dict(whole=len(whole), cut=len(cutp), outside_changes=bad)
        print(f"plan {z}: whole {len(whole)} cut {len(cutp)} new {sum(len(x) for x in new.values())} outside-box changes {bad}", flush=True)
    seen = {}
    for z, p in plan.items():
        for n in p["whole"]: seen.setdefault(n, []).append(z)
    clash = {n: zs for n, zs in seen.items() if len(zs) > 1}
    for n, zs in clash.items():   # shared runs (frames, clamps) touched by two zones: keep them cut per zone box instead
        if not n.startswith(SKINS + PIECE): continue
        for z in zs: plan[z]["whole"].discard(n); plan[z]["cut"].add(n)
    clash = {n: zs for n, zs in clash.items() if not n.startswith(SKINS + PIECE)}
    if clash: print("WARNING parts swapped whole by more than one zone:", clash, flush=True)
    report["_clashes"] = clash
    # ---------------------------------------------------------------- assemble the export scene
    fresh()
    groups = {}   # (pivot, group) -> {material: [faces]}
    def add(group, n, faces, host, ground=False):
        pv = pivot_of(n, host)
        if ground:   # loose on the pad (debris, removed service plates): ship frame, own group, the game shows it once landed
            pv = "root"; group = group + "_ground"
        for f, m in faces: groups.setdefault((pv, group), {}).setdefault(m, []).append(f)
    lv_names = {"livery": ("ST_", "ART_patch")}
    cut_zones = {}
    for z, p in plan.items():
        for n in p["cut"]: cut_zones.setdefault(n, []).append(z)
    whole_all = set().union(*[p["whole"] for p in plan.values()]) if plan else set()
    for n in names:
        if n.startswith(lv_names["livery"]): continue
        if n in whole_all: continue
        fs = clean[n]["faces"]
        if n in cut_zones:
            fs = split(n, fs, [b for z in cut_zones[n] for b in boxes(z)])[1]
        add("base", n, fs, clean[n]["host"])
    for z, p in plan.items():
        bx = boxes(z)
        for n in p["whole"]:
            if n in clean and not n.startswith(lv_names["livery"]): add(f"dmg_{z}_L0", n, clean[n]["faces"], clean[n]["host"])
        for n in p["cut"]: add(f"dmg_{z}_L0", n, split(n, clean[n]["faces"], bx)[0], clean[n]["host"])
        for v, snap in variants[z].items():
            g = f"dmg_{z}_L{v}" if isinstance(v, int) else v
            gset = set(snap.get("__ground__", []))
            for n in p["whole"]:
                if n in snap and not n.startswith(lv_names["livery"]): add(g, n, snap[n]["faces"], snap[n]["host"], n in gset)
            for n in p["cut"]:
                if n in snap: add(g, n, split(n, snap[n]["faces"], bx)[0], snap[n]["host"])
            for n in p["new"].get(v, []):
                fs = snap[n]["faces"]
                if n.startswith(PIECE + PARTS): fs = split(n, fs, bx)[0]
                add(g, n, fs, snap[n]["host"], n in gset)
    ENGN = {"A_fpod1": "1", "A_fpod-1": "2", "A_rpod1": "3", "A_rpod-1": "4"}
    for liv, snap in (("factory", clean), ("trader", trader)):
        for n, d in snap.items():
            if n.startswith(lv_names["livery"]):   # ENG n stencils sit on the armour cheek: their own group, hidden from pod level 2
                b = n.split(".")[0][6:]
                g = f"livery_{liv}" + (f"_pod{ENGN[b]}" if n.startswith("ST_eng") and b in ENGN else "")
                add(g, n, d["faces"], d["host"])
    # materials
    MI = dict(clean["__mats__"]); MI.update(trader["__mats__"])
    for v in variants.values():
        for snap in v.values(): MI.update({k: x for k, x in snap["__mats__"].items() if k not in MI})
    fac = art_look.LIVERIES["factory"]
    zone_col = {"paint": fac["main"], "olive": fac["second"], "gun": fac["under"], "orange": fac["accent"], "decal_1": fac["decal"], "decal_2": fac["decal2"]}
    emats = {}
    def emat(src):
        if src in emats: return emats[src]
        nm = MAT_NAME.get(src, src); info = MI.get(src, dict(col=(0.5, 0.5, 0.5), rough=0.6, metal=0.0, emit=None, es=0.0))
        m = bpy.data.materials.new(nm); m.use_nodes = True; p = m.node_tree.nodes["Principled BSDF"]
        p.inputs["Base Color"].default_value = (*zone_col.get(src, info["col"]), 1)
        p.inputs["Roughness"].default_value = info["rough"]; p.inputs["Metallic"].default_value = info["metal"]
        if src in ("nozglow", "nozblue"):
            p.inputs["Emission Color"].default_value = (*(info["emit"] or (1, 0.5, 0.2)), 1); p.inputs["Emission Strength"].default_value = 1.0
        elif info["emit"] and info["es"] > 0:
            p.inputs["Emission Color"].default_value = (*info["emit"], 1); p.inputs["Emission Strength"].default_value = min(info["es"], 4.0)
        if src == "window":
            p.inputs["Alpha"].default_value = 0.35; p.inputs["Base Color"].default_value = (0.62, 0.74, 0.76, 1); p.inputs["Roughness"].default_value = 0.05
        if src in ("paint", "olive", "gun", "orange", "decal_1", "decal_2"): m["paint_zone"] = MAT_NAME[src][5:]
        emats[src] = m; return m
    # nodes: pivots as empties, groups as empties under them, one mesh per material per group
    root = bpy.data.objects.new("Brask", None); bpy.context.scene.collection.objects.link(root)
    pv_obj = {"root": root}; PV = pivots()
    def pivot(pn):
        if pn in pv_obj: return pv_obj[pn]
        if pn.startswith("move_") and pn not in PV:   # keyed pieces: pivot at the ship origin, the keys are whole ship-frame transforms
            PV[pn] = dict(origin=[0.0, 0.0, 0.0], keyed=pn[5:]); PIVOT_PARENT[pn] = "root"
        par = pivot(PIVOT_PARENT[pn]); e = bpy.data.objects.new(f"pivot_{pn}", None); bpy.context.scene.collection.objects.link(e)
        e.matrix_world = Matrix.Translation(Vector(PV[pn]["origin"])); e.parent = par; e.matrix_parent_inverse = par.matrix_world.inverted()
        e["pivot"] = json.dumps(PV[pn]); pv_obj[pn] = e; return e
    gnodes = {}
    for (pv, g), bym in sorted(groups.items()):
        P = pivot(pv); ge = bpy.data.objects.new(f"{g}__{pv}" if pv != "root" else g, None); bpy.context.scene.collection.objects.link(ge)
        ge.parent = P; ge.matrix_parent_inverse = Matrix.Identity(4); ge.matrix_world = P.matrix_world.copy()
        Pi = P.matrix_world.inverted(); gnodes.setdefault(g, []).append(ge.name)
        for src, faces in bym.items():
            if not faces: continue
            bm = bmesh.new(); vmap = {}
            for f in faces:
                vs = []
                for c in f:
                    if c not in vmap: vmap[c] = bm.verts.new(Pi @ Vector(c))
                    vs.append(vmap[c])
                v2 = []   # rounding can merge neighbouring corners: drop repeats instead of losing the face
                for v in vs:
                    if not v2 or v2[-1] is not v: v2.append(v)
                while len(v2) > 1 and v2[0] is v2[-1]: v2.pop()
                if len(v2) < 3: continue
                try: bm.faces.new(v2)
                except ValueError:   # a corner still repeats (pinched face) or the face exists: fan it into triangles
                    for i in range(1, len(v2) - 1):
                        t = (v2[0], v2[i], v2[i + 1])
                        if len(set(t)) == 3:
                            try: bm.faces.new(t)
                            except ValueError: pass
            me = bpy.data.meshes.new(f"{ge.name}_{src}"); bm.to_mesh(me); bm.free(); me.materials.append(emat(src))
            for poly in me.polygons: poly.use_smooth = False
            o = bpy.data.objects.new(f"{ge.name}|{MAT_NAME.get(src, src)}", me); bpy.context.scene.collection.objects.link(o)
            o.parent = ge; o.matrix_parent_inverse = Matrix.Identity(4); o.matrix_world = P.matrix_world.copy()
    # hide everything but the default look (L0, factory livery) so a plain import shows a clean ship
    for o in bpy.data.objects:
        if o.type == 'EMPTY' and o.name.startswith(("dmg_", "open_", "livery_")):
            g = o.name.split("__")[0]
            o["default_visible"] = g.endswith("_L0") or g.startswith("livery_factory")
    bpy.context.view_layer.update()
    # the assembled scene, for bake.py (round 16: UV atlas + baked crease shadows; it writes the final brask.glb)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "brask_export_scene.blend"), check_existing=False)
    glb = os.path.join(OUT, "brask.glb")
    bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', export_yup=True, export_apply=True, export_extras=True,
                              export_materials='EXPORT', use_visible=False)
    tris = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    # ---------------------------------------------------------------- the JSON
    decals = {}
    for z, vs in variants.items():
        for v, snap in vs.items():
            if isinstance(v, int):
                decals.setdefault(z, {})[str(v)] = [{k: (list(x) if isinstance(x, tuple) else x) for k, x in f.items()} for f in snap["__fields__"]]
    info = dict(
        file="brask.glb", units="metres", up="+Z in Blender = +Y in glTF/Godot", nose="+X", ground="z = 0 with the gear down (kneel 0)",
        coords_note="all positions below are Blender world coords (x fwd, y left, z up); glTF/Godot = (x, z, -y)",
        lift=LIFT, levels=dm.LEVELS,
        zones={z: dict(label=d["label"], kind=d["kind"], side=d.get("side"), hit_boxes=boxes(z),
                       groups={str(l): gnodes.get(f"dmg_{z}_L{l}", []) for l in range(4)},
                       ground={str(l): gnodes.get(f"dmg_{z}_L{l}_ground", []) for l in range(4)},
                       events={str(l): [e["id"] for e in dm.EVENTS if e["zone"] == z and e["level"] == l] for l in (1, 2, 3)})
               for z, d in dm.ZONES.items()},
        panels={pn: dict(zone=z, groups=gnodes.get(f"open_{pn}", []), ground=gnodes.get(f"open_{pn}_ground", []),
                         rule=f"show instead of dmg_{z}_L0; only while {z} is at level 0; ground = removed plates on the pad (landed only)")
                for pn, z in PANEL_ZONE.items()},
        pivots=PV, pivot_parents=PIVOT_PARENT,
        base=gnodes.get("base", []),
        liveries={k: dict(groups=gnodes.get(f"livery_{k}", []), engine_stencils={n: gnodes.get(f"livery_{k}_pod{n}", []) for n in "1234"},
                          engine_stencil_rule="hide pod N's stencil group when pod_N is at level 2 or more (the cheek is gone)", colours=v)
                  for k, v in art_look.LIVERIES.items()},
        paint_zone_materials={MAT_NAME[k]: z for k, z in art_look.ZONES.items()} | {"zone_decal1": "decal", "zone_decal2": "decal2"},
        glow=dict(glow_fire="atmosphere burner (lower nozzles): emission 0 parked, ~3 flight, ~7 hover",
                  glow_blue="space drive (upper nozzles): emission 0 in air, ~9 in space"),
        moving=MOVING, moving_note="pivots move_<piece>: set the pivot's transform to the key (12 floats: basis x, y, z columns, origin; ship frame, glTF axes) lerped between neighbouring values of ONE channel; see moving.py",
        decals=decals, decal_kinds="scorch (c, r) | soot, scrape (c, dir, L, w) | bare, graze (c, r) | primer (c, half box): model coords, add lift for world",
        damage_model="damage_model.json (same zone ids; effects per event)", report=report, triangles=tris)
    json.dump(info, open(os.path.join(OUT, "brask_export.json"), "w"), indent=1)
    print(f"wrote {glb} ({os.path.getsize(glb) / 1e6:.1f} MB, {tris} faces) in {time.time() - t0:.0f} s", flush=True)

if __name__ == "__main__" or "--" in sys.argv: main()
