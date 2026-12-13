# Brask damage per zone (round 14, 2026-12-11).
# Every zone in damage_model.ZONES (engines 1-4, the four wings with their gear, side bays L/R, roof/engineering,
# cockpit/nose, hold) has its own light / heavy / wrecked look, so any mix can happen. What each level shows is the
# event list in damage_model.EVENTS, and the art here follows it 1:1 (same ids in the comments).
# Geometry is authored for the right (-y) side and mirrored with s (+1 = left, -1 = right).
import bpy, bmesh, math, random
from mathutils import Vector, Matrix
import a2, art, art_look, damage_model as dm
from art import fld, attach, box, beam, cut, star_cutter, petals, flap, wpt, wing_inner, place_all, pipe, _obj, bake

EXPORT = [False]   # export mode: broken wings are split but not turned (the game turns the pivot); hinges go to BREAKS
BREAKS = {}        # zone -> dict(hinge, axis, deg, movers)
HOLES = []         # dict(zone, c, n, r, targets, dep, comp, inward)
CRACKS = []        # (pane centre, r) for the glass material
SHATTERED = []     # pane centres that are gone (cockpit breach)

def mrot(o, p, axis, deg, s, own=False):
    """turn o about a hinge (point p in model coords, axis), authored for the right side; mirrored for s = +1."""
    if s > 0: axis = (axis[0], -axis[1], axis[2]); deg = -deg
    art.rot_about(o, Vector(p), axis, deg, o.matrix_world.copy() if own else None)

def mhinge(o, p, axis, deg, s):
    """same for a freshly built part (model coords, not yet placed)."""
    if s > 0: axis = (axis[0], -axis[1], axis[2]); deg = -deg
    return art.hinge_local(o, Vector(p), axis, deg)

def rm(prefixes):
    for o in list(bpy.data.objects):
        if o.name.startswith(tuple(prefixes)): bpy.data.objects.remove(o, do_unlink=True)

def surf(objname, x, z, s, ang=0.0):
    """point + outward normal on a skin, found by a ray from outside the ship (model coords). ang tilts the ray up (deg)."""
    o = bpy.data.objects[objname]; bpy.context.view_layer.update()
    d = Vector((0, -s * math.cos(math.radians(ang)), -math.sin(math.radians(ang))))
    org = Vector((x, 0, z)) - d * 40
    ok, loc, nrm, idx = o.ray_cast(org, d, depsgraph=bpy.context.evaluated_depsgraph_get())
    if not ok: return Vector((x, s * 7.0, z)), Vector((0, s, 0))
    return loc, nrm.normalized()

def surf_top(objname, x, y, z0=11.9):
    """point + normal on a skin seen from straight above (model coords)."""
    o = bpy.data.objects[objname]; bpy.context.view_layer.update()
    ok, loc, nrm, idx = o.ray_cast(Vector((x, y, 40.0)), Vector((0, 0, -1)), depsgraph=bpy.context.evaluated_depsgraph_get())
    return (loc, nrm.normalized()) if ok else (Vector((x, y, z0)), Vector((0, 0, 1)))

def hole(zone, c, n, r, targets, dep=(0.7, 0.4), comp=None, inward=True):
    HOLES.append(dict(zone=zone, c=tuple(c), n=tuple(n), r=r, targets=tuple(targets), dep=dep, comp=comp, inward=inward))

# ---------------------------------------------------------------- engines (pod_1 .. pod_4)
def pod_zone(P, z, lvl, landed):
    d = dm.ZONES[z]; s = 1 if d["side"] == "L" else -1; front = d["front"]
    pre = "A_fpod" if front else "A_rpod"; POD = a2.FPOD if front else a2.RPOD; host = f"{pre}{s}"
    cpre = pre.replace("pod", "cheek")
    xb_, xf_, yc, zc, w, h = POD; cx = (xb_ + xf_) / 2
    # pod{n}_rich: running rich, soot round the nozzles; grazed cheek
    fld(kind="soot", c=(xb_ + 0.1, s * yc, zc), dir=(1, 0, 0), L=2.2, w=2.8, a=0.7)
    fld(kind="graze", c=(cx + 1.5, s * (yc + w + 0.4), zc + 0.8), r=0.9, dir=(-1, 0, 0))
    if lvl >= 2:   # pod{n}_cheek: armour cheek blown off, bare scorched pod side; rear pods: fin bent
        rm([f"{cpre}{s}", f"{host}_vent", f"{host}_seamv", f"{host}_latch", f"ST_eng{host}"])
        fld(kind="bare", c=(cx + 1.0, s * (yc + w), zc + 0.4), r=2.2)
        fld(kind="soot", c=(cx + 2.5, s * (yc + w), zc + 0.6), dir=(-1, 0, 0), L=6.0, w=1.4, a=0.6)
        fin = bpy.data.objects.get(f"{host}_fin")
        if fin and lvl == 2:
            mrot(fin, (xb_ + 2.8, s * (yc + w * 0.55), zc + h), (1, 0, 0), 24, s, own=True)
    if lvl >= 3:   # pod{n}_burst: burst from inside, core visible through the petals; fin gone
        rm([f"{host}_seam", f"{host}_tab"])
        pod = bpy.data.objects[host]
        hc = (cx - 1.0, s * (yc + w), zc + 0.2); hr = 1.3
        bm = bmesh.new(); ring, u, v = star_cutter(bm, hc, (0, s, 0), hr, depth=(0.7, 0.4), pts=13, seed=21)
        cut(pod, bm, rim=0.05, holes=[(hc, (0, s, 0))])
        attach(petals(f"ART_podpetals{host}", ring, hc, (0, s, 0), inward=False, m=pod.data.materials[0], seed=4, ang=(50, 100)), host)
        fld(kind="scorch", c=hc, r=hr * 2.4); fld(kind="soot", c=hc, dir=(-1, 0, 0), L=9.0, w=2.2)
        if not front:
            rm([f"{host}_fin"])
            fld(kind="bare", c=(xb_ + 2.8, s * (yc + w * 0.55), zc + h), r=1.4)

# ---------------------------------------------------------------- wings + gear (wing_FL .. wing_RR)
Y0, Y1, YB = 8.35, 9.75, 9.05      # peeled panel span, break line (same on all four wings)
def wing_zone(P, z, lvl, landed):
    d = dm.ZONES[z]; s = 1 if d["side"] == "L" else -1; front = d["front"]
    nm = "A_fstrut" if front else "A_rstrut"; st = a2.MOUNTS["A"]["f" if front else "r"]; host = f"{nm}{s}"
    # wing{w}_graze
    fld(kind="graze", c=wpt(st, s, 10.4, 0.35, 0.55), r=0.85, dir=(-1, 0, 0))
    fld(kind="scorch", c=wpt(st, s, 7.2, 0.55, 0.55), r=0.6)
    if lvl < 2: return
    # wing{w}_peel: top panel next to the engine peeled open (spars, ribs and lines show)
    wing = bpy.data.objects[host]; f0, f1 = 0.22, 0.62
    pa_, pb_ = wpt(st, s, (Y0 + Y1) / 2, f0, 0), wpt(st, s, (Y0 + Y1) / 2, f1, 0)
    zt = max(wpt(st, s, y, f, 0.6)[2] for y in (Y0, Y1) for f in (f0, f1))
    zm = wpt(st, s, (Y0 + Y1) / 2, 0.4, 0.0)[2]
    for o in [wing] + [t for t in [bpy.data.objects.get(f"{host}_tip")] if t]:   # export: the wing is split at the break line
        bm = bmesh.new(); r_ = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(pa_[0] - pb_[0], Y1 - Y0, 1.2), verts=r_['verts'])
        bmesh.ops.translate(bm, vec=((pa_[0] + pb_[0]) / 2, s * (Y0 + Y1) / 2, zm + 0.62), verts=r_['verts'])
        cut(o, bm, rim=0.03, holes=[((pa_[0], s * Y0, zm + 0.5), (0, 0, 1))])
    if lvl == 2:
        a = (pb_[0], s * Y0, wpt(st, s, Y0, f1, 0.42)[2]); b = (pb_[0], s * Y1, wpt(st, s, Y1, f1, 0.42)[2])
        attach(flap(f"ART_wingflap{host}", a, b, (1, 0, 0), (0, 0, 1), (pa_[0] - pb_[0]) * 0.95, n=5, total=150, m=wing.data.materials[0]), host)
    fld(kind="scorch", c=((pa_[0] + pb_[0]) / 2, s * (Y1 + 0.3), zt), r=1.6)
    # gear{w}_door: outer gear door torn off on touchdown (lies beside the leg when landed)
    door = [o for o in bpy.data.objects if o.name.startswith(f"A_{'f' if front else 'r'}bay{s}_doorout")]
    if door:
        if landed:
            xy, yaw = ((12.0, s * 12.9), 14) if front else ((-16.6, s * 13.4), 8)
            art.debris_door(door, xy, yaw * (-s))
        else:
            for o in door: bpy.data.objects.remove(o, do_unlink=True)
    if front: fld(kind="scrape", c=(13.4, s * 8.8, 1.3), dir=(-1, 0, 0), L=6.5, w=1.6)
    if lvl >= 3: break_wing(P, z, st, s, front, landed)

def tip_movers(front, s):
    nm = "A_fstrut" if front else "A_rstrut"; pp = "A_fpod" if front else "A_rpod"; cp = pp.replace("pod", "cheek")
    return (f"{pp}{s}", f"{cp}{s}", f"{nm}{s}_hub", f"{nm}{s}_collar", f"{nm}{s}_band", f"{nm}{s}_tip", f"ART_wtip{nm}{s}",
            f"ST_eng{pp}{s}", f"ART_podpetals{pp}{s}", f"ST_ns{nm}{s}")

def break_wing(P, z, st, s, front, landed):
    """wing{w}_break: the weakened bay gave way; outer wing + engine hang 16 deg, held by the lower skin and the lines."""
    nm = "A_fstrut" if front else "A_rstrut"; host = f"{nm}{s}"
    wing = bpy.data.objects[host]; bake(wing)
    rr = random.Random(17 + (0 if front else 5) + (1 if s > 0 else 0))
    if EXPORT[0]:   # already split at YB (both builds): only tear the edges
        tip = bpy.data.objects[f"{host}_tip"]; bake(tip)
        for o, sg in ((wing, 1), (tip, -1)):
            rr2 = random.Random(17)
            for v in o.data.vertices:
                if abs(abs(v.co.y) - YB) < 0.02: v.co.y += s * rr2.uniform(-0.3, 0.3) * sg
    else:
        tip = wing.copy(); tip.data = wing.data.copy(); tip.name = f"{host}_tip"; bpy.context.scene.collection.objects.link(tip)
        for o, clear_outer in ((wing, True), (tip, False)):
            bm = bmesh.new(); bm.from_mesh(o.data)
            r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, s * YB, 0), plane_no=(0, s, 0),
                                       clear_outer=clear_outer, clear_inner=not clear_outer)
            for v in [g for g in r['geom_cut'] if isinstance(g, bmesh.types.BMVert)]:
                v.co.y += s * rr.uniform(-0.3, 0.3) * (1 if clear_outer else -1)
            bm.to_mesh(o.data); bm.free()
        wing_inner(P, st, s, st[0][0] + 0.1, YB - 0.15, f"ART_wroot{host}", host)
        wing_inner(P, st, s, YB + 0.15, st[-1][0] - 0.1, f"ART_wtip{host}", host)
    zl = wpt(st, s, YB, 0.4, -0.3)[2]
    hinge = Vector((0, s * YB, zl))
    H = bpy.data.objects["A_hull"].matrix_world
    place_all()
    mv = tip_movers(front, s)
    movers = [o for o in bpy.data.objects if o.name.startswith(mv)]
    Rm = Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(-s * 16), 4, 'X') @ Matrix.Translation(-hinge)
    if EXPORT[0]:
        BREAKS[z] = dict(hinge=tuple(hinge), axis=(1, 0, 0), deg=-s * 16, movers=list(mv))   # model coords (before the lift)
        Rm_ = Matrix.Identity(4)
    else:
        Rm_ = Rm
        W = H @ Rm @ H.inverted()
        for o in movers: o.matrix_world = W @ o.matrix_world
    # lines still bridging the gap, sagging
    for f, g, r, m in ((0.27, -0.1, 0.07, 'fuel'), (0.31, 0.12, 0.04, 'hyd'), (0.58, 0.0, 0.08, 'cable')):
        a = Vector(wpt(st, s, YB - 0.2, f, g)); b = Rm_ @ Vector(wpt(st, s, YB + 0.2, f, g))
        mid = (a + b) / 2 + Vector((0, 0, -0.35))
        attach(pipe(f"ART_bridge{host}{f}", [tuple(a), tuple(mid), tuple(b)], r, P[m]), "A_hull")
    fld(kind="scorch", c=(wpt(st, s, YB, 0.4, 0.0)), r=2.0)
    if landed:   # the export keeps them too (round 15): the game drops them once the ship has landed
        pod = a2.FPOD if front else a2.RPOD; cx = (pod[0] + pod[1]) / 2
        for i, (dx, y, sx, sy, yaw) in enumerate(((-0.4, 16.8, 1.4, 0.9, 30), (-2.3, 18.2, 0.8, 0.6, -20), (1.1, 19.0, 1.0, 0.5, 70))):
            o = box(f"ART_debris{host}{i}", (0, 0, 0), (sx, sy, 0.05), bpy.data.materials["paint"], 0.01)
            o.matrix_world = Matrix.Translation((cx + dx, s * y, 0.03 + 0.5 * sy * math.sin(math.radians(8)))) @ Matrix.Rotation(math.radians(-s * yaw), 4, 'Z') @ Matrix.Rotation(math.radians(8), 4, 'X')   # resting on its low edge, not in the pad
            art.GROUND.add(o.name)

# ---------------------------------------------------------------- side bays (side_bay_L, side_bay_R)
def bay_zone(P, z, lvl, landed):
    s = 1 if dm.ZONES[z]["side"] == "L" else -1
    # bay{s}_graze
    fld(kind="graze", c=(-9.0, s * 8.65, 7.4), r=0.78, dir=(-1, 0, 0))
    fld(kind="graze", c=(-4.6, s * 8.65, 6.0), r=0.585, dir=(-1, 0, 0))
    if lvl < 2: return
    # bay{s}_door: hanging by one hinge (heavy), gone with its hinge studs left (wrecked)
    door = bpy.data.objects.get(f"A_baydoor{s}")
    if door and lvl == 2:
        mrot(door, (-7.0, s * 8.66, 7.8), (0, 1, 0), 34, s)
        mrot(door, (-7.0, s * 8.66, 7.8), (1, 0, 0), 8, s)
    elif door:
        bpy.data.objects.remove(door, do_unlink=True)
        for i in range(4):
            for j in range(3):
                attach(box(f"ART_stud{s}{i}{j}", (-6.75 + i * 0.83, s * 8.64, 5.6 + j * 1.0), (0.08, 0.05, 0.08), P['steel'], 0.0), "A_hull")
    fld(kind="primer", c=(-5.5, s * 8.6, 6.6), half=(1.5, 0.3, 1.2))
    fld(kind="soot", c=(-1.8, s * 8.6, 7.0), dir=(-1, 0, 0.35), L=5.0, w=1.2, a=0.6)
    if lvl == 2:   # bay{s}_rounds: two rounds through the blister, O2 bottles behind
        hole(z, (-2.6, s * 8.6, 7.1), (0, s, 0), 0.38, (f"A_bay{s}",), (0.7, 0.4))
        hole(z, (-1.0, s * 8.6, 6.0), (0, s, 0), 0.3, (f"A_bay{s}",), (0.7, 0.4))
    else:          # bay{s}_breach + bay{s}_plate
        hole(z, (-1.8, s * 8.6, 6.6), (0, s, 0), 1.5, (f"A_bay{s}", "A_hull"), (2.3, 0.4), comp="crew_deck")
        hp = bpy.data.objects.get(f"A_sidepl{s}1")
        if hp:
            mrot(hp, (4.6, s * 7.1, 7.2), (0, 1, 0), -28, s)
            mrot(hp, (4.6, s * 7.1, 7.2), (1, 0, 0), -9, s)
        fld(kind="primer", c=(3.2, s * 7.0, 6.0), half=(1.6, 0.3, 1.3))

# ---------------------------------------------------------------- roof spine / engineering
def roof_zone(P, z, lvl, landed):
    c = (3.6, -1.4, 10.93)
    fld(kind="scorch", c=c, r=1.0)                                       # roof_scorch
    fld(kind="soot", c=c, dir=(-1, 0, 0), L=4.0, w=1.0, a=0.5)
    if lvl < 2: return
    r = 0.6 if lvl == 2 else 1.1                                         # roof_fire / roof_burn
    hole(z, c, (0, 0, 1), r, ("A_hull", "A_tier"), (1.7, 0.6), comp="engineering", inward=False)
    fld(kind="soot", c=(3.6, -1.4, 10.9), dir=(-1, 0, 0), L=12.0 if lvl == 2 else 18.0, w=2.0 if lvl == 2 else 3.0)
    if lvl >= 3:   # antenna mast shot away: stub + the mast lying on the roof
        rm(["A_antenna"])
        tz = a2.tier_top(2.0)
        attach(beam("ART_antstub", (1.4, 2.4, tz + 0.85), (1.1, 2.4, tz + 1.25), 0.12, 0.12, P['frame']), "A_hull")
        attach(beam("ART_antfall", (0.2, 2.9, tz + 0.12), (-1.6, 3.4, tz + 0.08), 0.12, 0.12, P['frame']), "A_hull")

# ---------------------------------------------------------------- cockpit + nose
def cockpit_zone(P, z, lvl, landed):
    s = -1
    CRACKS.append((art.pane_centre(s), 0.55))                            # pane_crack
    if lvl < 2: return
    CRACKS.append((art.pane_centre(s, rank=1), 0.5))                     # pane_crack2
    fld(kind="scorch", c=(23.2, s * 3.0, 6.3), r=0.9)
    if lvl == 2:   # nose_rounds: two rounds into the avionics bay under the cockpit floor
        for x, zz, r in ((21.8, 4.5, 0.3), (23.0, 3.9, 0.24)):
            p, n = surf("A_nose", x, zz, s); hole(z, p, n, r, ("A_nose",), (0.6, 0.35))
    else:          # pane_gone + nose_breach
        CRACKS.pop(0); shatter(P, s)
        p, n = surf("A_nose", 22.4, 4.2, s); hole(z, p, n, 1.0, ("A_nose",), (1.6, 0.4))

def shatter(P, s):
    """the cracked side pane gives way: glass gone, a few shards stay in the frame."""
    w = bpy.data.objects["A_win"]; c = Vector(art.pane_centre(s)); SHATTERED.append(tuple(c))
    bm = bmesh.new(); bm.from_mesh(w.data)
    f = min(bm.faces, key=lambda f: (f.calc_center_median() - c).length)
    vs = [v.co.copy() for v in f.verts]
    bmesh.ops.delete(bm, geom=[f], context='FACES_ONLY'); bm.to_mesh(w.data); bm.free()
    bm = bmesh.new(); rr = random.Random(9)
    for i in range(len(vs)):
        a, b = vs[i], vs[(i + 1) % len(vs)]; cen = sum(vs, Vector()) / len(vs)
        t = rr.uniform(0.2, 0.6); p = a + (b - a) * t
        q = p + (cen - p) * rr.uniform(0.25, 0.5) + (b - a).normalized() * rr.uniform(-0.1, 0.1)
        bm.faces.new((bm.verts.new(a + (b - a) * max(0, t - 0.25)), bm.verts.new(a + (b - a) * min(1, t + 0.2)), bm.verts.new(q)))
    attach(_obj(f"ART_shards{s}", bm, art_look.glass_mat(), 0.0), "A_nose")
    fld(kind="scorch", c=tuple(c + Vector((0, 0.3 * s, -0.4))), r=1.0)

# ---------------------------------------------------------------- hold + belly
def hold_zone(P, z, lvl, landed):
    # art to camera: the hold flank hides behind the rear wing and engine 4 from the game camera, so hits land on the hold ROOF
    # (a strafing pass from above), which the camera sees; the belly scrape stays underneath for the landed view's edge.
    fld(kind="scrape", c=(14.5, 0, 1.4), dir=(-1, 0, 0), L=26, w=3.0)    # belly_scrape
    fld(kind="graze", c=(-19.6, -4.6, 11.2), r=0.9, dir=(-1, 0, 0))
    fld(kind="graze", c=(-15.2, -2.2, 11.2), r=0.7, dir=(-1, 0, 0))
    if lvl < 2: return
    if lvl == 2:   # hold_rounds
        for x, y, r in ((-16.0, -4.6, 0.34), (-18.6, -4.2, 0.28)):
            p, n = surf_top("A_tier", x, y); hole(z, p, n, r, ("A_hull", "A_tier"), (1.4, 0.4), comp="hold")
    else:          # hold_breach
        p, n = surf_top("A_tier", -17.2, -4.4); hole(z, p, n, 1.4, ("A_hull", "A_tier", "A_spine0"), (2.0, 0.6), comp="hold")
        fld(kind="soot", c=(-17.2, -4.4, HOLD_TOP), dir=(-1, 0, 0), L=6.0, w=2.0, a=0.5)

HOLD_TOP = 11.2   # hull top over the hold (model coords, flat from x -22 to -14.5)

ZONE_FN = dict(pod=pod_zone, wing=wing_zone, side_bay=bay_zone, roof=roof_zone, cockpit=cockpit_zone, hold=hold_zone)

# ---------------------------------------------------------------- holes through the skins
def hull_holes(P):
    """cut every hole in one boolean per skin (petals bent in for hits from outside, out for a burst from inside)."""
    by = {}; rings = []
    for i, h in enumerate(HOLES):
        bm = bmesh.new()
        ring, u, v = star_cutter(bm, h["c"], h["n"], h["r"], depth=h["dep"], pts=13 if h["r"] > 1 else 11, jag=0.35, seed=31 + i)
        rings.append((ring, h))
        for t in h["targets"]: by.setdefault(t, []).append(bm.copy())
        bm.free()
    for t, bms in by.items():
        big = bmesh.new()
        for b in bms:
            me = bpy.data.meshes.new("tmp"); b.to_mesh(me); big.from_mesh(me); bpy.data.meshes.remove(me); b.free()
        cut(bpy.data.objects[t], big, rim=0.06, holes=[(h["c"], h["n"]) for h in HOLES if t in h["targets"]], self_=True)
    for i, (ring, h) in enumerate(rings):
        host = "A_nose" if "A_nose" in h["targets"] else "A_hull"
        attach(petals(f"ART_petals{h['zone']}{i}", ring, h["c"], h["n"], inward=h["inward"], m=bpy.data.materials["paint"], seed=40 + i,
                      frac=0.75 if h["r"] < 1 else 0.55, ang=(50, 85) if h["inward"] else (35, 75)), host)
        fld(kind="scorch", c=h["c"], r=h["r"] * 3.0)

def skip_list():
    """inside structure that the holes took away: [(centre, r)] for skeleton / services / stores."""
    out = []
    for h in HOLES:
        c = Vector(h["c"])
        if h["r"] > 1.0 and h["n"][2] < 0.5: out.append((Vector((c.x, math.copysign(min(abs(c.y), 7.0), c.y), c.z)), h["r"] * 0.85))
        elif h["r"] > 0.5: out.append((c, h["r"] * 0.7))
    return out

def stores_skip():
    return [(Vector(h["c"]), max(0.5, h["r"] * 1.1)) for h in HOLES if any(t.startswith("A_bay") for t in h["targets"])]

# ---------------------------------------------------------------- venting + emergency light
def vent_sources(breaches):
    """where each breached room vents: its biggest hole (or the shattered pane)."""
    out = {}
    for room in breaches:
        hs = [h for h in HOLES if h["comp"] == room]
        if hs:
            h = max(hs, key=lambda h: h["r"]); out[room] = (Vector(h["c"]), Vector(h["n"]).normalized(), h["r"])
        elif room == "cockpit" and SHATTERED:
            out[room] = (Vector(SHATTERED[0]), Vector((0.2, -1, 0.35)).normalized(), 0.45)
    return out

def emergency_lights(Z):
    spots = []
    if Z.get("roof", 0) >= 2: spots.append(((3.6, -2.4, 8.7), 45))
    for sd, s in (("L", 1), ("R", -1)):
        if Z.get(f"side_bay_{sd}", 0) >= 3: spots.append(((-1.8, s * 5.2, 7.2), 70))
    if Z.get("hold", 0) >= 2: spots.append(((-15.8, -4.2, 4.6), 70 if Z["hold"] >= 3 else 35))
    if Z.get("cockpit", 0) >= 2: spots.append(((22.4, -1.0, 4.1), 30))
    for i, (p, e) in enumerate(spots):
        ld = bpy.data.lights.new(f"ART_emerg{i}", 'POINT'); ld.energy = e; ld.color = (1.0, 0.22, 0.1); ld.shadow_soft_size = 0.5
        lo = bpy.data.objects.new(f"ART_emerg{i}", ld); bpy.context.scene.collection.objects.link(lo); lo.location = p; attach(lo, "A_hull")

# ---------------------------------------------------------------- whole damage pass
def apply_zones(P, Z, landed=True):
    """Z = {zone: level}. Pods first (a broken wing then carries its damaged pod), then wings, then the rest."""
    HOLES.clear(); CRACKS.clear(); SHATTERED.clear(); BREAKS.clear(); art_look.FIELDS.clear()
    Z = dm.norm(Z)
    order = sorted(Z, key=lambda z: ("pod", "side_bay", "roof", "cockpit", "hold", "wing").index(dm.ZONES[z]["kind"]))
    for z in order:
        ZONE_FN[dm.ZONES[z]["kind"]](P, z, Z[z], landed)
        place_all()
    if HOLES: hull_holes(P); place_all()
    return Z

def split_wings():
    """export mode: every wing is split at the break line into root + tip objects (the tip hangs on the break pivot)."""
    for nm in ("A_fstrut", "A_rstrut"):
        for s in (-1, 1):
            wing = bpy.data.objects[f"{nm}{s}"]; bake(wing)
            tip = wing.copy(); tip.data = wing.data.copy(); tip.name = f"{nm}{s}_tip"; bpy.context.scene.collection.objects.link(tip)
            for o, clear_outer in ((wing, True), (tip, False)):
                bm = bmesh.new(); bm.from_mesh(o.data)
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, s * YB, 0), plane_no=(0, s, 0),
                                       clear_outer=clear_outer, clear_inner=not clear_outer)
                bm.to_mesh(o.data); bm.free()
