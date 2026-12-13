# Halden water plants (pond round 1, 2026-12-13): the plants of a desert seep, built from code like the rest of
# the biome kit (kit.py), real sizes in metres, base at z = 0 (for floating pieces z = 0 is the water surface).
#   cattail  tall strap leaves + brown seed spikes, 1.6-2.4 m, stands in shallow water (0-0.5 m) and on wet banks
#   rush     dense clump of thin round stems with small brown flower tufts, 0.6-1.1 m, the bank and the shallows
#   mat      floating pondweed: flat oval leaves spread on the water, 0.6-1.6 m across, calm corners
#   algae    a slick of green algae at the waterline, flat with a ragged edge, 0.8-2.2 m long
# Every builder returns (bmesh, materials) like kit.py. Material names drive the export colours (WATER_COLS).
import bmesh, math, random
from mathutils import Vector, noise
from bklib import add_cone, add_blob, add_blade, mat_solid

# sRGB paint colours, picked to sit inside the Halden palette (leaf #8f9160, grass #b9a45e)
WATER_COLS = dict(reed='#7f8c4f', reed_dry='#b3a061', spike='#6e4b33', rush='#6d7f4a', rush_dry='#a39a62',
                  pond='#748a45', pond2='#9a7a3e', algae='#9aa548', algae2='#6f7a35')
# second colour each one mottles towards, and how much it moves in the wind (vertex alpha, 1 = leaf tip)
WATER_PAIR = dict(reed=('reed', 'reed_dry'), reed_dry=('reed_dry', 'grass_dead'), spike=('spike', 'wood'),
                  rush=('rush', 'rush_dry'), rush_dry=('rush_dry', 'grass_dead'), pond=('pond', 'pond2'),
                  pond2=('pond2', 'pond'), algae=('algae', 'algae2'), algae2=('algae2', 'algae'))
WATER_FLEX = dict(reed=1.0, reed_dry=1.0, spike=.85, rush=1.0, rush_dry=1.0, pond=0.0, pond2=0.0, algae=0.0, algae2=0.0)


def water_mats(R):
    for k, v in WATER_COLS.items():
        R.setdefault(k, v)
    return dict(
        reed=mat_solid('reed', R['reed'], R['reed_dry'], 'plant', 8, .4, (.6, 1.15)),
        reed_dry=mat_solid('reed_dry', R['reed_dry'], R['grass_dead'], 'plant', 8, .45, (.6, 1.15)),
        spike=mat_solid('spike', R['spike'], R['wood'], 'plant', 10, .25, (.85, 1.05)),
        rush=mat_solid('rush', R['rush'], R['rush_dry'], 'plant', 8, .35, (.6, 1.15)),
        rush_dry=mat_solid('rush_dry', R['rush_dry'], R['grass_dead'], 'plant', 8, .4, (.65, 1.1)),
        pond=mat_solid('pond', R['pond'], R['pond2'], 'plant', 5, .4, (1, 1)),
        pond2=mat_solid('pond2', R['pond2'], R['pond'], 'plant', 5, .4, (1, 1)),
        algae=mat_solid('algae', R['algae'], R['algae2'], 'plant', 3, .5, (1, 1)),
        algae2=mat_solid('algae2', R['algae2'], R['algae'], 'plant', 3, .5, (1, 1)),
    )


def _strap(bm, base, d, L, w, droop, mi, segs=5, twist=0.0):
    """a cattail leaf: long flat strap, keeps its width most of the way, arches over near the tip"""
    d = Vector(d).normalized(); side = d.cross(Vector((0, 0, 1)))
    if side.length < 1e-4: side = Vector((1, 0, 0))
    side.normalize(); prev = None; p = Vector(base)
    for i in range(segs + 1):
        t = i / segs; ww = w * (1.0 - t ** 3) + .003
        dd = (d + Vector((0, 0, -droop * t ** 2 * 2.2))).normalized()
        if i > 0: p = p + dd * (L / segs)
        sd = side * math.cos(twist * t) + d.cross(side) * math.sin(twist * t)
        a = bm.verts.new(p - sd * ww / 2); b = bm.verts.new(p + sd * ww / 2)
        if prev:
            f = bm.faces.new((prev[0], prev[1], b, a)); f.material_index = mi; f.smooth = True
        prev = (a, b)


def cattail(M, s, seed, state):
    """reed-mace clump: 14-26 strap leaves fanning out of the water, 3-7 stalks with a brown spike near the top"""
    rnd = random.Random(seed); bm = bmesh.new()
    H = rnd.uniform(1.6, 2.3) * s
    for i in range(rnd.randint(14, 26)):
        a = rnd.uniform(0, 6.28); up = rnd.uniform(.82, .97)
        base = Vector((math.cos(a) * rnd.uniform(0, .18), math.sin(a) * rnd.uniform(0, .18), 0)) * s
        d = Vector((math.cos(a) * (1 - up), math.sin(a) * (1 - up), up))
        L = H * rnd.uniform(.7, 1.05)
        _strap(bm, base, d, L, rnd.uniform(.018, .026) * s, rnd.uniform(.03, .14) + (.12 if state != 'live' else 0), 0, 5, rnd.uniform(-1.2, 1.2))
    if state != 'dead':
        for i in range(rnd.randint(3, 7)):
            a = rnd.uniform(0, 6.28); top = Vector((math.cos(a) * rnd.uniform(.02, .14), math.sin(a) * rnd.uniform(.02, .14), H * rnd.uniform(.9, 1.08)))
            add_cone(bm, (0, 0, 0), top, .007 * s, .004 * s, 4, 0)
            sp = top - Vector((0, 0, .1 * s))
            add_blob(bm, sp - Vector((0, 0, .12 * s)), (.024 * s, .024 * s, .11 * s), 1, 1, .08, seed + i, 2)   # the brown sausage
            add_cone(bm, sp, top + Vector((0, 0, .08 * s)), .003 * s, .002 * s, 3, 1)                        # the thin tip above it
    g = 'reed' if state == 'live' else 'reed_dry'
    return bm, [M[g], M['spike']]


def rush(M, s, seed, state):
    """soft rush: a tight clump of thin round stems, splaying a little, small brown flower tufts on the side near the top"""
    rnd = random.Random(seed); bm = bmesh.new()
    H = rnd.uniform(.6, 1.1) * s
    for i in range(rnd.randint(45, 75)):
        a = rnd.uniform(0, 6.28); r0 = rnd.uniform(0, .1) * s; lean = rnd.uniform(.04, .28)
        p0 = Vector((math.cos(a) * r0, math.sin(a) * r0, 0))
        L = H * rnd.uniform(.65, 1.05)
        mid = p0 + Vector((math.cos(a) * lean * L * .35, math.sin(a) * lean * L * .35, L * .55))
        top = p0 + Vector((math.cos(a) * lean * L, math.sin(a) * lean * L, L * rnd.uniform(.9, .98)))
        add_cone(bm, p0, mid, .0045 * s, .0038 * s, 3, 0)
        add_cone(bm, mid, top, .0038 * s, .0012 * s, 3, 0)
        if state == 'live' and rnd.random() < .22:
            fp = p0 + (top - p0) * rnd.uniform(.72, .85)
            add_blob(bm, fp + Vector((math.cos(a) * .015, math.sin(a) * .015, 0)) * s, (.018 * s, .018 * s, .03 * s), 1, 1, .3, seed + i, 3)
    g = 'rush' if state == 'live' else 'rush_dry'
    return bm, [M[g], M['spike']]


def _disc(bm, c, rx, ry, ang, z, mi, seed, n=14, rag=.18):
    """flat oval with a ragged edge, a centre fan (so it lies flat on the water)"""
    ca, sa = math.cos(ang), math.sin(ang)
    centre = bm.verts.new(Vector((c[0], c[1], z)))
    ring = []
    for k in range(n):
        t = k / n * 6.2832
        rr = 1.0 + rag * noise.noise(Vector((math.cos(t) * 1.7 + seed, math.sin(t) * 1.7, seed * .37)))
        x, y = math.cos(t) * rx * rr, math.sin(t) * ry * rr
        ring.append(bm.verts.new(Vector((c[0] + x * ca - y * sa, c[1] + x * sa + y * ca, z))))
    for k in range(n):
        f = bm.faces.new((centre, ring[k], ring[(k + 1) % n])); f.material_index = mi; f.smooth = True


def mat(M, s, seed, state=None):
    """floating pondweed: a loose raft of oval leaves (big enough to read at game zoom) over a tangle of stems,
    a few leaves tipped reddish-brown"""
    rnd = random.Random(seed); bm = bmesh.new()
    R = rnd.uniform(.4, .75) * s
    _disc(bm, (0, 0), R * .85, R * .55, rnd.uniform(-.3, .3), .002, 0, seed, 18, .38)          # the tangle under the leaves
    for i in range(rnd.randint(11, 17)):
        a = rnd.uniform(0, 6.28); r = R * math.sqrt(rnd.random()) * .95
        c = (math.cos(a) * r * 1.15, math.sin(a) * r * .75)
        L = rnd.uniform(.11, .19) * s
        _disc(bm, c, L, L * rnd.uniform(.42, .55), rnd.uniform(0, 6.28), .005 + .002 * rnd.random(), 1 if rnd.random() < .15 else 0, seed + i, 9, .05)
    return bm, [M['pond'], M['pond2']]


def algae(M, s, seed, state=None):
    """an algae slick at the waterline: one flat ragged sheet, a darker inner patch, a few loose blobs round it"""
    rnd = random.Random(seed); bm = bmesh.new()
    L = rnd.uniform(.5, 1.1) * s; W = L * rnd.uniform(.35, .55)
    _disc(bm, (0, 0), L, W, 0.0, .002, 0, seed, 22, .32)
    _disc(bm, (rnd.uniform(-.2, .2) * L, 0), L * .55, W * .5, rnd.uniform(-.3, .3), .004, 1, seed + 7, 14, .3)
    for i in range(rnd.randint(4, 8)):
        a = rnd.uniform(0, 6.28)
        c = (math.cos(a) * L * rnd.uniform(1.0, 1.3), math.sin(a) * W * rnd.uniform(1.0, 1.4))
        q = rnd.uniform(.05, .14) * s
        _disc(bm, c, q, q * rnd.uniform(.5, .9), rnd.uniform(0, 6.28), .003, 0, seed + 30 + i, 9, .3)
    return bm, [M['algae'], M['algae2']]


WATER_PLANTS = dict(cattail=cattail, rush=rush)          # states live / dry
WATER_FLOAT = dict(mat=mat, algae=algae)                 # one state


def build_water(R, variants=3):
    """returns dict key -> [objects]: plant:cattail:live|dry, plant:rush:live|dry, float:mat, float:algae"""
    import bpy
    from bklib import to_object
    M = water_mats(R)
    kc = bpy.data.collections.new("water"); bpy.context.scene.collection.children.link(kc)
    out = {}
    for t, fn in WATER_PLANTS.items():
        for st in ('live', 'dry'):
            for v in range(variants if st == 'live' else 2):
                bm, mats = fn(M, 1.0, 5000 + v * 37 + len(t), st)
                out.setdefault(f"plant:{t}:{st}", []).append(to_object(bm, f"{t}_{st}_{v}", mats, kc))
    for t, fn in WATER_FLOAT.items():
        for v in range(variants):
            bm, mats = fn(M, 1.0, 6000 + v * 13 + len(t))
            out.setdefault(f"float:{t}", []).append(to_object(bm, f"{t}_{v}", mats, kc))
    return out
