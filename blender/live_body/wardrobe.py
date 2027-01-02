# The captain's clothes as loose pieces (2027-01-02, Grigor: "easier and faster to be able to change clothes on the go",
# "no need redraw characters anytime something changes"). Each piece is draped once with real cloth on the same body,
# hung on the same skeleton, and from then on works with every move. See README.md.
#
# WARDROBE[name] = (slot, function(p), cloth kind or None). What a piece is draped OVER comes from UNDER.
RUSTL = (.45, .252, .155); SHEAR = (.86, .78, .62); DENIM = (.23, .33, .46); CHAR = (.235, .245, .26); BOOTC = (.33, .21, .12)
OLIVE = (.36, .37, .24); STRAPC = (.33, .31, .19); BRASS = (.72, .56, .28); GLOVE = (.36, .31, .19)
DUSTER = (.17, .29, .36); SCARF = (.80, .71, .55); EMBER = (.74, .24, .10); EMBERD = (.50, .14, .07); SNOWW = (.88, .87, .83)
WHITE = (.90, .89, .85); GREY = (.60, .60, .58); DARK = (.14, .145, .16); OIL = (.60, .50, .13); SIGNAL = (.90, .42, .12)


def pad(col, k): return tuple(min(1, x * k) for x in col)


def folds(p, o, amp=.010, tight=()):
    """pulled creases where cloth really creases: inside of the elbow, armpit, behind the knee, over the boot"""
    spots = []
    for sd in 'LR':
        spots += [(J(p, 'lowerarm01.' + sd), .11, 46, 1.0), (J(p, 'upperarm01.' + sd, .1), .13, 34, .8), (J(p, 'lowerleg01.' + sd), .15, 38, 1.0),
                  (J(p, 'lowerleg02.' + sd, .55), .13, 52, 1.1), (J(p, 'upperleg01.' + sd, .05), .15, 30, .8)]
    o.data.update(); nor = [v.normal.copy() for v in o.data.vertices]
    at_ = o.data.attributes.get('crease') or o.data.attributes.new('crease', 'FLOAT', 'POINT')
    for v, n in zip(o.data.vertices, nor):
        k = 0; f = 0
        for c, r, fr, a in spots:
            d = (v.co - c).length
            if d < r: w = (1 - d / r) ** 1.2 * a; k += w * (1 - abs(math.sin(v.co.z * fr + 2.4 * noise.noise(v.co * 9)))) ** 1.6
        q = .55 * noise.noise(Vector((v.co.x * 7, v.co.y * 7, v.co.z * 15))); at_.data[v.index].value = max(-1, min(1, k * 1.5 - .55 * min(1, k * 1.6) + q * .7))
        v.co += n * amp * (k * 1.9 - .45 * min(1, k) + q)
    return o


def loosen(o, it=2):
    m = o.modifiers.new('sm', 'SMOOTH'); m.factor = .5; m.iterations = it; bpy.context.view_layer.update(); n = freeze(o, o.name); nm = o.name; bpy.data.objects.remove(o); n.name = nm; n.data.materials.clear(); return n


def surf(p, hands=True):
    from mathutils.bvhtree import BVHTree
    c = solid(p, hands=hands); b = BVHTree.FromObject(c, DG()); bpy.data.objects.remove(c); return b


def loop_strap(p, name, mid, ax, up, rx, ry, col, w=.040, lift=.008, arc=None):
    """webbing lying on whatever is worn: a flat loop round mid in the plane (ax, up), shrunk onto the surface"""
    bv = surf(p, hands=False); ax = Vector(ax).normalized(); up = Vector(up).normalized(); sidev = ax.cross(up).normalized(); n = 96; pts = []
    for j in range(n):
        a = 2 * math.pi * j / n; d = ax * math.cos(a) * rx + up * math.sin(a) * ry; e = d.normalized(); h = bv.ray_cast(mid + d, -e, d.length)
        pts.append((h[0] + e * lift) if h[0] is not None else mid + d * .6)
    for _ in range(5): pts = [max((pts[j], (pts[j - 1] + pts[(j + 1) % n]) / 2), key=lambda q: (q - mid).length) * .5 + pts[j] * .25 + (pts[j - 1] + pts[(j + 1) % n]) * .125 for j in range(n)]
    vv = []
    for q in pts: e = (q - mid).normalized(); vv += [tuple(q - sidev * w / 2), tuple(q - sidev * w * .3 + e * .006), tuple(q + sidev * w * .3 + e * .006), tuple(q + sidev * w / 2)]
    ok = lambda j: arc is None or arc(pts[j])
    ff = [(4 * j + k, 4 * j + k + 1, 4 * ((j + 1) % n) + k + 1, 4 * ((j + 1) % n) + k) for j in range(n) if ok(j) for k in range(3)]
    me = bpy.data.meshes.new(name); me.from_pydata(vv, [], ff); o = bpy.data.objects.new(name, me); stat.objects.link(o)
    return wear(p, o, mat(name, col, .8), .004, 0, layer=False)


def stick(p, name, bone, t, side, size, col, off=(0, 0, 0), tilt=0, flap=None, metal=0.0, out=None):
    """a pocket or pouch sitting flat on the outer cloth beside a bone. side = direction it faces"""
    bv = surf(p, hands=False); c = J(p, bone, t) + Vector(off); d = Vector(side).normalized(); h = bv.ray_cast(c + d * .45, -d, .5); q = (h[0] if h[0] is not None else c + d * .1)
    nn = h[1] if h[0] is not None else d
    nn = (Vector((nn.x, nn.y, 0)).normalized() + d).normalized()
    R = Matrix.Rotation(math.atan2(nn.y, nn.x) + math.pi / 2, 4, 'Z') @ Matrix.Rotation(tilt, 4, 'Y')
    o = box(name, size, mat(name, col, .8, metal), min(size) * .28); o.matrix_world = Matrix.Translation(q + nn * (size[1] * .32)) @ R; add(p, o, bone=bone)
    if flap:
        f = box(name + 'f', (size[0] * 1.08, size[1] * 1.25, size[2] * .36), mat(name + 'f', flap, .8), .006); f.matrix_world = Matrix.Translation(q + nn * (size[1] * .36) + Vector((0, 0, size[2] * .36))) @ R; add(p, f, bone=bone)
        b = box(name + 'b', (.014, size[1] * .5, .014), mat('snap', BRASS, .4, .6), .003); b.matrix_world = Matrix.Translation(q + nn * (size[1] * .85) + Vector((0, 0, size[2] * .26))) @ R; add(p, b, bone=bone)
    return o


def noarms(p):
    """what is worn round the body alone: a belt must not go round the hanging arms too"""
    from mathutils.bvhtree import BVHTree
    c = solid(p, hands=False); vs = [v.co.copy() for v in c.data.vertices]; near = [armd(p, v) < .085 for v in vs]; ff = [tuple(f.vertices) for f in c.data.polygons if not any(near[i] for i in f.vertices)]
    bpy.data.objects.remove(c); return BVHTree.FromPolygons(vs, ff)


def ringband(p, name, c, rz, col, h=.05, lift=.010, rows=4, ribs=0, n=72, zfun=None, reach=.26, hands=False):
    """a band of knit or webbing round the waist (rays from the middle out)"""
    bv = noarms(p); V = []
    R = []
    for i in range(rows):
        row = []
        for j in range(n):
            a = 2 * math.pi * j / n; d = Vector((math.cos(a), math.sin(a), 0)); z = c.z + h * (i / (rows - 1) - .5) + (zfun(a) if zfun else 0); org = Vector((c.x, c.y, z)); hh = bv.ray_cast(org + d * reach, -d, reach)
            row.append((hh[0] - org).xy.length if hh[0] is not None else .13)
        for _ in range(4): row = [max(row[j], (row[j - 1] + row[(j + 1) % n]) / 2) for j in range(n)]
        R.append(row)
    vs = []
    for i in range(rows):
        for j in range(n):
            a = 2 * math.pi * j / n; z = c.z + h * (i / (rows - 1) - .5) + (zfun(a) if zfun else 0); r = R[i][j] + lift * (1 if 0 < i < rows - 1 else .3) + (.0035 * math.sin(a * ribs) if ribs else 0); vs.append((c.x + r * math.cos(a), c.y + r * math.sin(a), z))
    ff = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(rows - 1) for j in range(n)]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], ff); o = bpy.data.objects.new(name, me); stat.objects.link(o)
    return wear(p, o, mat(name, col, .85), .004, 0, layer=True)


def blouse(p, name, col, hem=.985, push=.030, slack=-.085, zc=1.515, openw=None, cuffc=None, hemc=None, sleeve=True, stiff=9, bend=.5, frames=34, amp=.008, mcol=None):
    """a short jacket or shirt with room in it: held at hem, cuffs and shoulders, the rest sags and creases by itself"""
    o = shell(p, name, lambda b, c: b.startswith(TORSO + ((UARM + LARM) if sleeve else ()) + ('upperleg01',)) and not (not sleeve and b.startswith('shoulder01') and abs(c.x) > .20), push, hem, zc)
    cx = J(p, 'spine03').x; cy = J(p, 'spine03').y
    if openw: cut(o, lambda c: c.y < cy and abs(c.x - cx) < openw(c.z))
    wr = [J(p, 'lowerarm02.' + k, .80) for k in 'LR']; sh = J(p, 'spine01', .5).z
    for v in o.data.vertices:
        if armd(p, v.co) < .12: v.co += v.normal * (.010 * noise.noise(Vector((v.co.x * 9, v.co.y * 9, v.co.z * 22))))
    def pin(c):
        if c.z < hem + .045 and armd(p, c) > .09: return 1
        if c.z > sh + .03: return 1
        if sleeve and armd(p, c) < .12:
            for w in wr:
                if (c - w).length < .075: return 1
        if sleeve and min((c - J(p, 'upperarm01.' + k, .0)).length for k in 'LR') < .05: return .5
        if openw and c.y < cy and abs(c.x - cx) < openw(c.z) + .02: return .6
        return 0
    o = drape(p, o, pin, frames, bend=bend, shrink=slack, hands=True, stiff=stiff); o.name = name
    folds(p, o, amp); m = mcol or cloth(name, col, hemc, hem + .05 if hemc else None, dust=.04, dtop=.9, weave=.5, fade=.10)
    return wear(p, o, m, .008)


def pants(p, name, col, r=.098, bind=.24, amp=.011, bag=.018, dust=.16):
    """work trousers: full in the thigh, creased behind the knee, stacked over the boot"""
    m = cloth(name, col, dust=dust, dtop=.55, weave=.6, fade=.10); made_ = []
    for sd in 'LR':
        a = J(p, 'upperleg01.' + sd); k = J(p, 'lowerleg01.' + sd); e = J(p, 'lowerleg02.' + sd, 1.0); a.z += .03
        e = k.lerp(e, 1 - max(0, bind - .10) / max(k.z - .08, .1))
        def rad(t):
            b = r * (1.06 - .30 * t) + bag * math.exp(-((t - .86) / .09) ** 2)
            return b if t < .94 else b + (.060 - b) * (t - .94) / .06
        o = tube('trs' + sd, [a, k, e], rad, 48, .017); zt, zb = a.z, e.z
        o = drape(p, o, lambda c: 1 if c.z > zt - .07 or c.z < zb + .025 else 0, 24, bend=.35, gap=.007, clear=False, hands=False, shrink=-.05); o.name = 'trs' + sd
        folds(p, o, amp); wear(p, o, m); made_.append(o)
    h = shell(p, 'trh', lambda b, c: b.startswith(('pelvis', 'spine05', 'spine04', 'root', 'upperleg01')), .024, .83, 1.07)
    wear(p, h, m); return made_


# ------------------------------------------------------------------ under everything: skin, hair, boots
def skin(p): pass


def shirt(p):
    o = blouse(p, 'shirt', DENIM, .99, .020, -.05, 1.53, lambda z: .004 + .16 * max(0, z - 1.43), amp=.006, frames=22)
    col = ringcollar(p, 'shcol', pad(DENIM, .82), .078, .055, .03)
    for i in range(3): stick(p, 'shbt%d' % i, 'spine03', .5, (0, -1, 0), (.012, .006, .012), SHEAR, (0, 0, .02 + .07 * i - .05))


def ringcollar(p, name, col, r, h, flare, gap=.035, fold=True, thick=.008, back=.02, fuzzy=0.0, dz=0.0, lean=-.01):
    """a collar: stands up round the neck and folds over, open in front"""
    c = J(p, 'neck01', .35); n = 60; rows = 7; vv = []; ff = []
    for i in range(rows + 1):
        t = i / rows
        for j in range(n):
            a = 2 * math.pi * j / n; bk = (math.sin(a) + 1) / 2
            if fold: up = math.sin(t * math.pi * .78); R = r + flare * t * t * 1.5; z = h * up * (.8 + .4 * bk)
            else: R = r + flare * t; z = h * t * (.8 + .5 * bk)
            f = fuzzy * noise.noise(Vector((math.cos(a) * 9, math.sin(a) * 9, t * 5)))
            vv.append((c.x + (R + f) * 1.10 * math.cos(a), c.y + back * (1 - bk) * -1 + lean + (R + f) * 1.14 * math.sin(a), c.z + dz - .03 + z + .02 * bk + f * .5))
    for i in range(rows):
        for j in range(n): ff.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    me = bpy.data.meshes.new(name); me.from_pydata(vv, [], ff); o = bpy.data.objects.new(name, me); stat.objects.link(o)
    if gap: cut(o, lambda q: abs(q.x - c.x) < gap and q.y < c.y)
    return wear(p, o, cloth(name, col, dust=0, weave=1.5 if fuzzy else .5, fade=.06), thick, 1, layer=False)


def lapel(p, name, col, w0=.055, z0=1.16, z1=1.50, fuzzy=.006):
    """fleece facing down both edges of an open jacket"""
    bv = surf(p); cx = J(p, 'spine03').x; cy = J(p, 'spine03').y; m = cloth(name, col, dust=0, weave=1.5, fade=.05)
    for sd in (-1, 1):
        rows = 26; k = 7; vv = []; ff = []
        for i in range(rows + 1):
            t = i / rows; z = z0 + (z1 - z0) * t; edge = .012 + .17 * max(0, z - 1.20); w = w0 * (.35 + .65 * math.sin(min(1, t * 1.25) * math.pi / 2))
            for j in range(k):
                x = cx + sd * (edge - .006 + w * j / (k - 1)); h = bv.ray_cast(Vector((x, cy - .6, z)), Vector((0, 1, 0)), .8); y = h[0].y if h[0] is not None else cy - .1
                vv.append((x, y - .012 - .012 * math.sin(math.pi * j / (k - 1)) + fuzzy * noise.noise(Vector((x * 60, z * 60, sd))), z))
        for i in range(rows):
            for j in range(k - 1): ff.append((i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j))
        me = bpy.data.meshes.new(name); me.from_pydata(vv, [], ff); o = bpy.data.objects.new(name + ('L' if sd > 0 else 'R'), me); stat.objects.link(o); wear(p, o, m, .01, 1, layer=False)


def bomber(p):
    """his jacket: rust leather with room in it, fleece collar and facings, knit hem and cuffs"""
    o = blouse(p, 'jacket', RUSTL, .965, .025, -.12, 1.52, lambda z: .010 + .17 * max(0, z - 1.20), amp=.012, frames=34)
    c = J(p, 'spine05'); ringband(p, 'jkhem', Vector((c.x, c.y, .975)), 0, pad(RUSTL, .55), .060, .004, 5, 46)
    for sd in 'LR':
        q = J(p, 'lowerarm02.' + sd, .86); t = torus('jkcf' + sd, .043, .014, mat('jkcf', pad(RUSTL, .55), .9)); ax = (J(p, 'lowerarm02.' + sd, 1) - J(p, 'lowerarm02.' + sd)).normalized()
        t.matrix_world = Matrix.Translation(q) @ Vector((0, 0, 1)).rotation_difference(ax).to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, 1.9, 1)); add(p, t, bone='lowerarm02.' + sd)
        k = 1 if sd == 'L' else -1
        stick(p, 'jkpk' + sd, 'spine04', .5, (.45 * k, -1, 0), (.10, .018, .11), pad(RUSTL, .88), (.10 * k, 0, .03), 0, pad(RUSTL, .68))
        stick(p, 'jkep' + sd, 'shoulder01.' + sd, .55, (0, 0, 1), (.05, .012, .10), pad(RUSTL, .7), (0, .01, 0)) if False else None
    lapel(p, 'jklap', SHEAR); ringcollar(p, 'jkcol', SHEAR, .092, .070, .045, .050, fuzzy=.008)


def cargo(p):
    pants(p, 'trs', CHAR)
    for sd in 'LR':
        k = 1 if sd == 'L' else -1
        stick(p, 'cgpk' + sd, 'upperleg02.' + sd, .30, (k, -.15, 0), (.14, .035, .17), pad(CHAR, 1.12), (0, 0, 0), 0, pad(CHAR, .80))
        kn = J(p, 'lowerleg01.' + sd); bv = surf(p, hands=False); d = Vector((.12 * k, -1, 0)).normalized(); h = bv.ray_cast(kn + d * .4, -d, .5); q = h[0] if h[0] is not None else kn + d * .07
        for i, (dz, sz) in enumerate(((.040, (.125, .030, .085)), (-.045, (.115, .030, .085)))):
            b = box('knp%s%d' % (sd, i), sz, mat('knp', (.13, .13, .135), .6), .012); b.matrix_world = Matrix.Translation(q + Vector((0, .002, dz))) @ Matrix.Rotation(.12 * k, 4, 'Z') @ Matrix.Rotation(-.12 if i else .12, 4, 'X'); add(p, b, bone='lowerleg01.' + sd if i else 'upperleg02.' + sd)


def harness(p):
    """webbing, belt, pouches: lies on whatever he wears"""
    c = J(p, 'spine02'); bz = J(p, 'spine05'); ringband(p, 'hbelt', Vector((bz.x, bz.y, 1.005)), 0, pad(STRAPC, .62), .046, .006, 4)
    for k in (-1, 1): loop_strap(p, 'hst%d' % k, c + Vector((.095 * k, .0, .0)), (.05 * k, 0, 1), (0, 1, 0), .42, .32, STRAPC, .036)
    ringband(p, 'hchest', c + Vector((0, 0, -.045)), 0, STRAPC, .034, .010, 4)
    stick(p, 'hbuck', 'spine02', .5, (0, -1, 0), (.045, .012, .035), (.62, .62, .60), (0, 0, -.06), 0, None, .7)
    stick(p, 'hbuck2', 'spine05', .5, (0, -1, 0), (.055, .014, .045), (.62, .62, .60), (0, 0, 1.005 - J(p, 'spine05', .5).z), 0, None, .7)
    for i, a in enumerate((-62, -118, -20, 200)):
        d = (math.cos(math.radians(a)), math.sin(math.radians(a)), 0); stick(p, 'hpch%d' % i, 'spine05', .5, d, ((.085, .05, .10) if i < 2 else (.10, .06, .13)), pad(STRAPC, .85), (0, 0, .955 - J(p, 'spine05', .5).z), 0, pad(STRAPC, .62))


def duster(p):
    """long coat for sand and sun: split behind and in front, a shoulder cape, tails that fly in the wind"""
    tunic(p, DUSTER, .40, 1.42, belt=True, hemc=pad(DUSTER, .62), open_=True, folds=7, name='coat', bend=.25, thick=.009, slack=-.07); folds(p, p.vis[-1], .008)
    cape(p, pad(DUSTER, 1.12), .30, name='yoke', r0=.10, bend=.6, drop=.50, frames=46)
    sash(p, (.30, .20, .12), .05, 0)
    for k, sd in ((1, 'L'), (-1, 'R')):
        q = J(p, 'lowerarm02.' + sd, .70); t = torus('dcf' + sd, .050, .016, mat('dcf', pad(DUSTER, .62), .9)); ax = (J(p, 'lowerarm02.' + sd, 1) - J(p, 'lowerarm02.' + sd)).normalized()
        t.matrix_world = Matrix.Translation(q) @ Vector((0, 0, 1)).rotation_difference(ax).to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, 2.4, 1)); add(p, t, bone='lowerarm02.' + sd)


def scarf(p):
    cowl(p, SCARF, .195, .082, .035, 40)


def goggles(p): kerchief(p, (.52, .20, .15)); slits(p, True)


def parka(p):
    """padded coat for the cold: puffed rows, storm hem, fur round the hood"""
    o = quilt(p, EMBER, EMBERD, .80, False, 'qlt', 'full', 1.10); c = J(p, 'spine05')
    ringband(p, 'pkb', Vector((c.x, c.y, 1.00)), 0, DARK, .045, .004, 4)
    stick(p, 'pkzip', 'spine03', .5, (0, -1, 0), (.020, .012, .34), DARK, (0, 0, -.02))
    for sd in 'LR':
        k = 1 if sd == 'L' else -1; stick(p, 'pkpk' + sd, 'spine05', .5, (.55 * k, -1, 0), (.13, .03, .13), pad(EMBER, .9), (0, 0, .90 - J(p, 'spine05', .5).z), 0, EMBERD)
        q = J(p, 'lowerarm02.' + sd, .86); t = torus('pkcf' + sd, .050, .018, mat('pkcf', DARK, .9)); ax = (J(p, 'lowerarm02.' + sd, 1) - J(p, 'lowerarm02.' + sd)).normalized()
        t.matrix_world = Matrix.Translation(q) @ Vector((0, 0, 1)).rotation_difference(ax).to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, 1.8, 1)); add(p, t, bone='lowerarm02.' + sd)


def furhood(p):
    hood(p, EMBER, push=.050); m = cloth('fur', (.74, .66, .54), dust=0, weave=3, fade=.25)
    b = p.rig.matrix_world @ p.rig.pose.bones['head'].matrix; n = 48; k = 10; vv = []; ff = []
    for i in range(n):
        a = 2 * math.pi * i / n; cen = Vector((.108 * math.sin(a), .035 + .125 * math.cos(a), .088 + .018 * math.cos(a) - .012 * abs(math.sin(a))))
        out = Vector((math.sin(a), math.cos(a), 0)).normalized()
        for j in range(k):
            t = 2 * math.pi * j / k; r = .026 + .011 * noise.noise(Vector((i * .9, j * 1.3, 2)))
            vv.append(tuple(b @ (cen + out * math.cos(t) * r + Vector((0, 0, 1)) * math.sin(t) * r)))
    for i in range(n):
        for j in range(k): ff.append((i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j))
    me = bpy.data.meshes.new('fur'); me.from_pydata(vv, [], ff); o = bpy.data.objects.new('fur', me); stat.objects.link(o)
    for f in me.polygons: f.use_smooth = True
    me.materials.append(m); add(p, o, bone='head')
    ringcollar(p, 'pkcol', EMBERD, .100, .085, .030, 0, fold=False, thick=.016)


def winterpants(p): pants(p, 'trs', (.20, .21, .24), .112, .22, .013, .026)


def poncho(p):
    """oilskin for rain: one round of cloth, catches every gust"""
    cape(p, OIL, .68, None, None, .10, name='capl', bend=.45, drop=.62, frames=80, thick=.008)


def rainhood(p): hood(p, OIL, push=.045)


def spacesuit(p):
    """pressure suit: white cloth over bellows at the joints, a hard ring at the neck"""
    o = shell(p, 'suit', lambda b, c: b.startswith(TORSO + UARM + LARM + THIGH + SHIN), .036, .20, 1.50, 4); cx = J(p, 'spine03').x
    joints = [(J(p, 'lowerarm01.' + s_), .085, UARM + LARM) for s_ in 'LR'] + [(J(p, 'lowerleg01.' + s_), .105, ()) for s_ in 'LR'] + [(J(p, 'upperarm01.' + s_, .1), .09, ()) for s_ in 'LR']
    o.data.update(); nor = [v.normal.copy() for v in o.data.vertices]
    for v, nn in zip(o.data.vertices, nor):
        for c, r, _ in joints:
            d = (v.co - c).length
            if d < r: v.co += nn * .012 * math.cos(v.co.z * 2 * math.pi / .036) * min(1, (1 - d / r) * 3)
        v.co += nn * .006 * noise.noise(Vector((v.co.x * 8, v.co.y * 8, v.co.z * 11)))
    m = cloth('suit', WHITE, dust=.35, dtop=.5, weave=.4, fade=.04); wear(p, o, m, .01)
    c = J(p, 'spine05'); ringband(p, 'suwst', Vector((c.x, c.y, 1.02)), 0, GREY, .05, .008, 4); ringband(p, 'suwst2', Vector((c.x, c.y, .975)), 0, pad(WHITE, .78), .03, .004, 4, 40)
    t = torus('suring', .128, .026, mat('suring', GREY, .35, .6)); n = J(p, 'neck01', .45); t.matrix_world = Matrix.Translation(n + Vector((0, -.012, -.012))) @ Matrix.Rotation(.14, 4, 'X'); add(p, t, bone='spine01')
    stick(p, 'supan', 'spine02', .5, (0, -1, 0), (.20, .060, .13), pad(WHITE, .86), (0, 0, -.06), 0)
    for i, cc in enumerate(((.92, .42, .12), (.25, .55, .75), (.30, .31, .33))): stick(p, 'sulm%d' % i, 'spine02', .5, (0, -1, 0), (.028, .012, .022), cc, (-.055 + .055 * i, 0, -.035), 0)
    for sd in 'LR':
        k = 1 if sd == 'L' else -1
        for bn, t_, r, cc in (('upperarm02.' + sd, .2, .078, SIGNAL), ('lowerarm02.' + sd, .85, .056, GREY), ('lowerleg02.' + sd, .55, .078, GREY), ('upperleg01.' + sd, .55, .118, None)):
            if cc is None: continue
            q = J(p, bn, t_); ax = (J(p, bn, 1) - J(p, bn)).normalized(); t = torus('sub' + bn, r, .010, mat('sub' + bn[:8], cc, .5)); t.matrix_world = Matrix.Translation(q) @ Vector((0, 0, 1)).rotation_difference(ax).to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, 1.8, 1)); add(p, t, bone=bn)
        stick(p, 'suth' + sd, 'upperleg02.' + sd, .2, (k, -.3, 0), (.12, .035, .15), pad(WHITE, .84), (0, 0, 0), 0, GREY)
        for i, (dz, bn) in enumerate(((.045, 'upperleg02.'), (-.05, 'lowerleg01.'))): stick(p, 'sukn%s%d' % (sd, i), bn + sd, 1 if i == 0 else 0, (.1 * k, -1, 0), (.12, .03, .08), GREY, (0, 0, dz), 0)


def lifepack(p):
    """slim life support that comes with the suit"""
    m = mat('lsp', pad(WHITE, .90), .5); d = mat('lsd', GREY, .5, .2)
    at(p, box('lspack', (.32, .13, .44), m, .035), 'spine03', (0, .235, .02)); at(p, box('lstop', (.26, .11, .07), d, .02), 'spine03', (0, .23, .25))
    for k in (-1, 1): at(p, cyl('lsbt%d' % k, .035, .30, d, 20), 'spine03', (.10 * k, .31, -.02))
    at(p, box('lsl', (.05, .02, .03), mat('lslight', SIGNAL, .4), .005), 'spine03', (0, .305, .17))


def helmet(p):
    """framed helmet, clear front (his face always shows), lamp on the side"""
    m = mat('hmt', WHITE, .35); g = mat('hmg', GREY, .4, .3); R = .172
    o = dome('helm', R, m, -.30, (1, 1, 1)); o.data.materials[0] = m
    fz = lambda c: c.y < -R * .35 and abs(c.x) < .115 and -.095 < c.z < .085
    cut(o, lambda c: (c.y < -.045 and abs(c.x) < .118 and -.10 < c.z < .088))
    b = p.rig.matrix_world @ p.rig.pose.bones['head'].matrix; cen = b @ Vector((0, .060, .012)); o.matrix_world = Matrix.Translation(cen) @ Matrix.Diagonal((.96, 1.0, 1.02, 1)); add(p, o, bone='head')
    n = 56; vv = []; ff = []; k = 8
    for i in range(n):
        a = 2 * math.pi * i / n; sx = math.copysign(abs(math.cos(a)) ** .6, math.cos(a)); sz = math.copysign(abs(math.sin(a)) ** .6, math.sin(a)); q = Vector((.122 * sx, 0, -.006 + .094 * sz)); q.y = -math.sqrt(max(.0005, (R * 1.0) ** 2 - q.x ** 2 - q.z ** 2))
        e = Vector((sx, 0, sz)).normalized(); f = q.normalized()
        for j in range(k): t = 2 * math.pi * j / k; vv.append(tuple(cen + q + e * .012 * math.cos(t) + f * .012 * math.sin(t)))
    for i in range(n):
        for j in range(k): ff.append((i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j))
    me = bpy.data.meshes.new('hmframe'); me.from_pydata(vv, [], ff); fo = bpy.data.objects.new('hmframe', me); stat.objects.link(fo); me.materials.append(g)
    for f in me.polygons: f.use_smooth = True
    add(p, fo, bone='head')
    gl = mat('glint', (.92, .97, 1.0), .2)           # two strokes of light on the clear front: says "glass" without hiding him
    for i, (x0, w) in enumerate(((.072, .016), (.048, .007))):
        vv = []; ff = []
        for q in range(7):
            z = .055 - q * .014
            for dx in (0, w): x = x0 + dx - (.055 - z) * .25; vv.append(tuple(cen + Vector((x, -math.sqrt(R * R * 1.01 - x * x - z * z), z))))
        for q in range(6): ff.append((2 * q, 2 * q + 1, 2 * q + 3, 2 * q + 2))
        me = bpy.data.meshes.new('glint'); me.from_pydata(vv, [], ff); go = bpy.data.objects.new('glint%d' % i, me); stat.objects.link(go); me.materials.append(gl); add(p, go, bone='head')
    for k_ in (-1, 1): at_h = cyl('hmear%d' % k_, .045, .035, g, 24); at_h.matrix_world = Matrix.Translation(cen + Vector((.168 * k_, .01, -.01))) @ Matrix.Rotation(math.pi / 2, 4, 'Y'); add(p, at_h, bone='head')
    l = box('hmlamp', (.03, .05, .03), mat('hml', (1, .93, .72), .3), .006); l.matrix_world = Matrix.Translation(cen + Vector((.165, -.06, .055))); add(p, l, bone='head')


def rucksack(p):
    m = cloth('ruck', OLIVE, dust=.1); d = mat('rkd', pad(OLIVE, .62), .9); r = mat('rkr', (.62, .33, .17), .9)
    at(p, box('ruck', (.31, .18, .42), mat('rk', OLIVE, .9), .05), 'spine03', (0, .25, -.01)); at(p, box('rkf', (.33, .21, .13), d, .04), 'spine03', (0, .25, .19))
    at(p, cyl('rkroll', .065, .40, r, 20), 'spine03', (0, .25, .31), (0, math.pi / 2, 0))
    for k in (-1, 1): at(p, box('rkp%d' % k, (.07, .13, .20), d, .025), 'spine03', (.18 * k, .24, -.09)); at(p, box('rks%d' % k, (.03, .02, .30), mat('rks', STRAPC, .8), .006), 'spine03', (.085 * k, .345, .03))


def gloves_(p): pass


WARDROBE = {
    'shirt': ('under', shirt), 'bomber': ('top', bomber), 'duster': ('top', duster), 'parka': ('top', parka), 'suit': ('full', spacesuit),
    'cargo': ('legs', cargo), 'winter': ('legs', winterpants), 'harness': ('gear', harness), 'poncho': ('over', poncho),
    'scarf': ('neck', scarf), 'goggles': ('head', goggles), 'furhood': ('head', furhood), 'rainhood': ('head', rainhood), 'helmet': ('head', helmet),
    'rucksack': ('pack', rucksack), 'lifepack': ('pack', lifepack)}
# what is already worn when a piece is draped
UNDER = {'shirt': ('cargo',), 'bomber': ('cargo', 'shirt'), 'duster': ('cargo', 'shirt'), 'parka': ('winter', 'shirt'), 'harness': ('cargo', 'shirt', 'bomber'),
         'poncho': ('cargo', 'shirt', 'bomber'), 'scarf': ('cargo', 'shirt', 'duster'), 'rucksack': (), 'suit': (), 'helmet': (), 'lifepack': ()}
LOOKS = {'own': ('cargo', 'shirt', 'bomber', 'harness'), 'sand': ('cargo', 'shirt', 'duster', 'scarf', 'goggles'), 'cold': ('winter', 'shirt', 'parka', 'furhood'),
         'rain': ('cargo', 'shirt', 'bomber', 'poncho', 'rainhood'), 'space': ('suit', 'lifepack', 'helmet'), 'light': ('cargo', 'shirt')}
