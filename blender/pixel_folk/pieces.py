import os
# ---- the pieces. each takes a person + colours, drapes itself over what is already worn
LEG = THIGH + SHIN
def ARMS(b): return b.startswith(UARM + LARM)
def beltz(p): return J(p, 'spine05', 0.0).z + 0.0
def trousers(p, col, r=0.115, bind=0.30, dust=.7):
    """wide trousers gathered at the shin"""
    for o in p.vis:                         # no bare legs under them
        if o.name.startswith(('man_st', 'woman_st')): cut(o, lambda c: .30 < c.z < .97 and armd(p, c) > .11)
    m = cloth('trs', col, dust=dust, dtop=.7)
    for sd in 'LR':
        a = J(p, 'upperleg01.' + sd); k = J(p, 'lowerleg01.' + sd); e = J(p, 'lowerleg02.' + sd, 1.0); a.z += .02
        e = k.lerp(e, 1 - (bind - 0.10) / max(k.z - .08, .1)) if bind > .1 else e
        o = tube('trs' + sd, [a, k, e], lambda t: (r + .012 * math.sin(t * 3)) if t < .86 else r + (0.062 - r) * (t - .86) / .14, 44)
        zt, zb = a.z, e.z
        o = drape(p, o, lambda c: 1 if c.z > zt - .06 or c.z < zb + .03 else 0, 26, bend=.15, gap=.006, clear=False, hands=False)
        wear(p, o, m)
    h = shell(p, 'trh', lambda b, c: b.startswith(('pelvis', 'spine05', 'root', 'upperleg01')), .022, .84, 1.06)
    wear(p, h, m)
def shins(p, col, top=0.36):
    """wound cloth from ankle to calf: visible turns"""
    m = cloth('shn', col, dust=.8, dtop=.5)
    for sd in 'LR':
        k = J(p, 'lowerleg01.' + sd); e = J(p, 'lowerleg02.' + sd, 1.0); n = 7
        for i in range(n):
            f = i / (n - 1); z = .12 + (top - .12) * f; q = e.lerp(k, (z - e.z) / (k.z - e.z)); r = .048 + .016 * f + (.004 if i % 2 else 0)
            o = torus('shn%s%d' % (sd, i), r, .017, m); o.scale = (1, 1.08, 1.5)
            o.matrix_world = Matrix.Translation(q) @ Matrix.Rotation(.16 * (1 if i % 2 else -1), 4, 'Y') @ Matrix.Diagonal((1, 1.1, 1.5, 1)); add(p, o)
def tunic(p, col, hem=0.62, flare=1.35, sleeve='full', push=.026, belt=True, hemc=None, open_=False, folds=9, name='tun', neck=None, bend=.12, thick=.008, slack=-.05):
    """body + sleeves + skirt in one cloth. open_ = a coat split down the front"""
    zc = neck or (1.50 if p.sex == 'm' else 1.45); hipz = .90
    bones = TORSO + {'full': UARM + LARM, 'half': UARM, 'none': ()}[sleeve]
    o = shell(p, name, lambda b, c: b.startswith(bones + ('upperleg01',)) and not (sleeve == 'none' and b.startswith('shoulder01') and abs(c.x) > .19), push, hipz, zc)
    extend(o, hem, flare, folds=folds, amp=.05)
    cx = J(p, 'spine03').x
    if open_: cut(o, lambda c: abs(c.x - cx) < (.018 + .05 * max(0, .9 - c.z)) and c.y < J(p, 'spine03').y)
    bz = beltz(p); cy = J(p, 'spine04').y
    if belt:
        for v in o.data.vertices:
            d = abs(v.co.z - bz)
            if d < .07 and abs(v.co.x - cx) < .24: k = 1 - .10 * (1 - d / .07); v.co.x = cx + (v.co.x - cx) * k; v.co.y = cy + (v.co.y - cy) * k
    wr = [J(p, 'lowerarm02.' + k, .9) for k in 'LR']; sh = J(p, 'spine01', .5).z
    def pin(c):
        if belt and abs(c.z - bz) < .02 and abs(c.x - cx) < .24: return 1
        if c.z > sh + .015: return 1
        if sleeve != 'none' and armd(p, c) < .105 and c.z > min(w.z for w in wr) - .05: return 1
        return 0
    if sleeve != 'none':                # sleeves are held; give them slack folds of their own
        for v in o.data.vertices:
            if armd(p, v.co) < .105: v.co += v.normal * (.016 * noise.noise(Vector((v.co.x * 9, v.co.y * 9, v.co.z * 24))))
    o = drape(p, o, pin, 34, bend=bend, shrink=slack, hands=False, stiff=12)
    return wear(p, o, cloth(name, col, hemc, hem + .05 if hemc else None), thick)
def sash(p, col, w=.10, tail=.34, side=1, z=None):
    """wide waist cloth with a hanging end"""
    bz = z or beltz(p); m = cloth('ssh', col, dust=.3)
    o = shell(p, 'ssh', lambda b, c: b.startswith(TORSO), .040, 0, 9, 2)
    o2 = cut(o, lambda c: abs(c.z - bz) > w / 2 + .01 + .02 * math.sin(c.x * 9))
    for v in o2.data.vertices: v.co.y += 0; 
    # drawn over everything worn: push out to the layers under it
    from mathutils.bvhtree import BVHTree
    c0 = J(p, 'spine04'); sol = solid(p, hands=False); bv = BVHTree.FromObject(sol, DG())
    bm = bmesh.new(); bm.from_mesh(o2.data); bmesh.ops.delete(bm, geom=bm.verts[:], context='VERTS'); n = 72; rows = 5; vs = []
    for i in range(rows):
        for j in range(n):
            a = 2 * math.pi * j / n; d = Vector((math.cos(a), math.sin(a), 0)); org = Vector((c0.x, c0.y, bz + w * (i / (rows - 1) - .5) + .018 * math.sin(a + 1)))
            best = .12
            hit = bv.ray_cast(org + d * .30, -d, .3)       # outer cloth surface, arms are further out than .30 or skipped
            if hit[0] is not None: best = (hit[0] - org).xy.length
            vs.append([org, d, best])
    for i in range(rows):
        row = [vs[i * n + j][2] for j in range(n)]
        for _ in range(6): row = [min(row[j], (row[j - 1] + row[(j + 1) % n]) / 2 + .004) * .5 + .5 * (row[j - 1] + row[j] + row[(j + 1) % n]) / 3 for j in range(n)]
        for j in range(n): vs[i * n + j][2] = min(row[j], .30)
    V = [bm.verts.new(org + d * (b + .012 + (.006 if (k // n) % 2 else 0))) for k, (org, d, b) in enumerate(vs)]
    for i in range(rows - 1):
        for j in range(n): bm.faces.new((V[i * n + j], V[i * n + (j + 1) % n], V[(i + 1) * n + (j + 1) % n], V[(i + 1) * n + j]))
    bm.to_mesh(o2.data); bm.free(); bpy.data.objects.remove(sol); wear(p, o2, m, .012)
    if tail:
        a = math.radians(-90 + 42 * side); j = int((a % (2 * math.pi)) / (2 * math.pi) * n); org, d, b = vs[j]
        top = org + d * (b + .03); sidev = Vector((-d.y, d.x, 0)); vv = []; ff = []; nr = int(tail / .02)
        for i in range(nr + 1):
            for k in range(8): vv.append(tuple(top + sidev * (k / 7 - .5) * (.07 + .05 * i / nr) + d * (.012 * math.sin(k * 1.8) + .03 * i / nr) - Vector((0, 0, tail * i / nr - .02))))
        for i in range(nr):
            for k in range(7): ff.append((i * 8 + k, i * 8 + k + 1, (i + 1) * 8 + k + 1, (i + 1) * 8 + k))
        me = bpy.data.meshes.new('tail'); me.from_pydata(vv, [], ff); t = bpy.data.objects.new('tail', me); stat.objects.link(t)
        zt = top.z; t = drape(p, t, lambda c: 1 if c.z > zt - .01 else 0, 25, bend=.1); wear(p, t, m, layer=False)
        kn = ball('knot', .032, m, (1.2, .8, 1)); kn.matrix_world = Matrix.Translation(top + d * .01); add(p, kn)
def cowl(p, col, r=.235, r0=.085, up=.03, frames=45):
    """scarf heaped round the neck"""
    n = J(p, 'neck01', .8); m = cloth('cwl', col, dust=.15)
    for i, (R, dz) in enumerate(((r, up), (r * .82, up + .045))):
        o = ring_sheet(p, 'cwl%d' % i, n + Vector((0, 0, dz)), r0, R, .15 + .1 * i, 84, lambda a: 1 + .14 * math.sin(a * 3 + i * 2), step=.016)
        wear(p, drape(p, o, None, frames, stiff=5, bend=.08, gap=.007), m, .009)
def cape(p, col, r=.50, shape=None, hemc=None, r0=.095, off=(0, 0, 0), name='cap', frames=70, bend=.25, oval=(1, 1), drop=.55, thick=.008, split=None):
    n = J(p, 'neck01', .55) + Vector(off)
    o = ring_sheet(p, name, n, r0, r, drop, 128, shape, oval)
    idx = lambda c: 0
    top = n.z
    o = drape(p, o, lambda c: .6 if (c - n).xy.length < r0 + .012 else 0, frames, bend=bend, stiff=10)
    return wear(p, o, cloth(name, col, hemc, None, dust=.35, split=split) if not hemc else cloth(name, col, dust=.35, split=split), thick)
def headshell(p, name, zlo, push, face=None, back=None):
    """cap of cloth on the skull above zlo (head space y, metres up from the head bone); face(co) cuts a face opening"""
    b = p.rig.pose.bones['head']; M = (p.rig.matrix_world @ b.matrix).inverted()
    o = shell(p, name, lambda bn, c: c.z > (1.50 if p.sex == 'm' else 1.44), push, 0, 9, 8)
    return cut(o, lambda c: not (M @ c).y > zlo if face is None else face(M @ c))
def headwrap(p, col, tail=True, col2=None, big=1.0):
    """wound cloth: a cap plus three crossing turns, end hanging behind"""
    m = cloth('hwr', col, dust=.05, fade=.12); m2 = cloth('hwr2', col2 or tuple(x * .86 for x in col), dust=.05)
    wear(p, headshell(p, 'hwr', .075, .018), m, .008, 3)
    for i, (y, tilt, R, z, r) in enumerate(((.082, .20, .101, -.012, .024), (.100, -.16, .098, -.014, .026), (.122, .10, .086, -.018, .026), (.098, .02, .104, -.010, .020))):
        o = torus('hwt%d' % i, R * big, r * big, m2 if i % 2 else m); headat(p, o, (0, y, z), Matrix.Rotation(tilt, 4, 'Z') @ Matrix.Rotation(-.22, 4, 'X') @ UP @ Matrix.Diagonal((.92, 1.12, 1.15, 1)))
    if tail:
        b = p.rig.matrix_world @ p.rig.pose.bones['head'].matrix; q = b @ Vector((.03, .08, -.13)); vv = []; ff = []; nr = 20
        for i in range(nr + 1):
            for k in range(8): vv.append((q.x + (k / 7 - .5) * (.06 + .07 * i / nr), q.y + .02 + .012 * math.sin(k * 2) + .02 * i / nr, q.z - i * .018))
        for i in range(nr):
            for k in range(7): ff.append((i * 8 + k, i * 8 + k + 1, (i + 1) * 8 + k + 1, (i + 1) * 8 + k))
        me = bpy.data.meshes.new('hwtail'); me.from_pydata(vv, [], ff); t = bpy.data.objects.new('hwtail', me); stat.objects.link(t)
        t = drape(p, t, lambda c: 1 if c.z > q.z - .01 else 0, 30, bend=.1); wear(p, t, m, layer=False)
def veil(p, col):
    """dust cloth over nose and mouth"""
    f = lambda c: not (-.035 < c.y < .035 + .3 * max(0, -c.z) and c.z > -.06)
    wear(p, headshell(p, 'veil', 0, .016, f), cloth('veil', col, dust=.05), .006, 3)
def hood(p, col, up=True, push=.04):
    """hood with an open face; sits on a cape of the same cloth"""
    f = lambda c: c.y < -.10 or (c.z > .035 and c.y < .125 and abs(c.x) < .085)
    o = headshell(p, 'hood', 0, push, f)
    b = p.rig.matrix_world @ p.rig.pose.bones['head'].matrix; M = b.inverted()
    for v in o.data.vertices:
        c = M @ v.co
        if c.z < -.02: c.z -= .045 * max(0, min(1, (c.y + .05) / .15)); 
        if c.y > .11: c.y += .015
        if c.z > .03: c.z += .03
        v.co = b @ c
    wear(p, o, cloth('hood', col, dust=.1), .012, 4)
def widehat(p, col, band, r=.225, crown=.075, cone=.055):
    """broad stiff hat, low crown, brim dips at the edge"""
    m = cloth('hat', col, dust=.12, weave=2.5); prof = [(0, crown + .012), (.05, crown + .010), (.085, crown), (.105, crown * .45), (.112, 0.0), (.16, -cone * .25), (.21, -cone * .65), (r, -cone), (r - .004, -cone - .012), (.20, -cone * .65 - .012), (.112, -.012)]
    n = 48; vv = []; ff = []
    for i, (R, z) in enumerate(prof):
        for j in range(n): a = 2 * math.pi * j / n; vv.append((max(R, .001) * math.cos(a), max(R, .001) * math.sin(a) * 1.04, z + (.010 * math.sin(2 * a + .5) * (R / r) ** 2)))
    for i in range(len(prof) - 1):
        for j in range(n): ff.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    me = bpy.data.meshes.new('hat'); me.from_pydata(vv, [], ff); me.materials.append(m)
    for f in me.polygons: f.use_smooth = True
    o = bpy.data.objects.new('hat', me); stat.objects.link(o); headat(p, o, (0, .118, -.022), Matrix.Rotation(-.26, 4, 'X') @ UP)
    b = cyl('hband', .114, .026, cloth('hbd', band, dust=0), 40, .108); headat(p, b, (0, .132, -.026), Matrix.Rotation(-.26, 4, 'X') @ UP)
def slits(p, up=False, col=(.16, .13, .11)):
    """slit dust goggles: one bar with two narrow lenses, on the eyes or pushed up"""
    m = mat('slt', col, .55); gl = mat('slg', (.55, .33, .14), .3, .2); y, z, t = (.128, .098, -.75) if up else (.052, .102, 0)
    b = box('slb', (.135, .040, .030), m, .012); headat(p, b, (0, y, z), Matrix.Rotation(t, 4, 'X'))
    for k in (-1, 1): g = box('slg%d' % k, (.044, .012, .008), gl, .003); headat(p, g, (.030 * k, y + (.010 if up else 0), z + .016), Matrix.Rotation(t, 4, 'X'))
    st = torus('sls', .110 if up else .102, .008, m); headat(p, st, (0, y - .002, -.002), Matrix.Rotation(-.1 if not up else -.25, 4, 'X') @ UP @ Matrix.Diagonal((.85, 1.02, 1.6, 1)))
def flask(p, side=1, col=(.30, .47, .47)):
    """every Halden adult carries their own water: round flat flask on the hip"""
    m = mat('flk', col, .35, .3); br = mat('flb', (.62, .46, .24), .35, .8); sd = 'L' if side > 0 else 'R'
    q = (.215 * side, -.03, -.05); r = (0, math.radians(90), math.radians(-20 * side))
    at(p, cyl('flask', .085, .06, m, 28), 'pelvis.' + sd, q, r); at(p, torus('flr', .085, .008, br), 'pelvis.' + sd, q, r)
    at(p, cyl('flc', .018, .035, br, 12), 'pelvis.' + sd, (q[0], q[1], q[2] + .10))
def strap(p, col, side=1, w=.045, off=.02):
    """cross-body strap lying on the outer layer"""
    from mathutils.bvhtree import BVHTree
    sol = solid(p); bv = BVHTree.FromObject(sol, DG()); c = J(p, 'spine02'); a0 = Vector((-.10 * side, 0, .20)); a1 = Vector((.17 * side, 0, -.26)); ax = (a0 - a1).normalized(); mid = c + (a0 + a1) / 2
    n = 80; vv = []; u = ax; h = Vector((0, 1, 0)); L = (a0 - a1).length / 2
    pts = []
    for j in range(n):
        a = 2 * math.pi * j / n; d = u * math.cos(a) * L * 1.15 + h * math.sin(a) * .30; o = mid + d * 1.2; hit = bv.ray_cast(o, (mid - o).normalized(), 2)
        pts.append(hit[0] - (mid - o).normalized() * .012 if hit[0] is not None else mid + d * .6)
    for _ in range(3): pts = [(pts[j - 1] + pts[j] * 2 + pts[(j + 1) % n]) / 4 for j in range(n)]
    sidev = u.cross(h).normalized()
    for q in pts: vv += [tuple(q - sidev * w / 2), tuple(q + sidev * w / 2)]
    ff = [(2 * j, 2 * j + 1, (2 * j + 3) % (2 * n), (2 * j + 2) % (2 * n)) for j in range(n)]
    me = bpy.data.meshes.new('strap'); me.from_pydata(vv, [], ff); o = bpy.data.objects.new('strap', me); stat.objects.link(o); bpy.data.objects.remove(sol)
    wear(p, o, mat('str', col, .7), .008, 0, layer=False)
def satchel(p, side=1, col=(.34, .22, .13)):
    m = mat('sat', col, .75); sd = 'L' if side > 0 else 'R'; q = Vector((.225 * side, .03, -.10))
    at(p, box('satchel', (.09, .25, .20), m, .025), 'pelvis.' + sd, q); at(p, box('satf', (.10, .26, .10), mat('satf', tuple(x * .8 for x in col), .75), .02), 'pelvis.' + sd, q + Vector((.004 * side, 0, .06)))
def quilt(p, col, seam, hem=.80, collar=True, name='qlt', sleeve='none', flare=1.15, colc=None, back=0):
    """padded vest or jacket: puffed rows, tall storm collar, wrapped shut to one side"""
    zc = 1.53 if p.sex == 'm' else 1.48
    bones = TORSO + {'full': UARM + LARM, 'half': UARM, 'none': ()}[sleeve]
    o = shell(p, name, lambda b, c: b.startswith(bones + ('upperleg01',)) and not (sleeve == 'none' and abs(c.x) > .20), .046, .90, zc, 4)
    extend(o, hem, flare); clearof(p, o, .020)
    sm_ = o.modifiers.new('q', 'SMOOTH'); sm_.factor = .5; sm_.iterations = 4; bpy.context.view_layer.update(); n_ = freeze(o, name); bpy.data.objects.remove(o); o = n_; o.data.materials.clear()
    m = cloth(name, col, dust=.45, weave=.6); nt = m.node_tree; b = nt.nodes['Principled BSDF']
    for f in o.data.polygons: f.use_smooth = True
    me = o.data; rows = .115
    me.update(); nor = [v.normal.copy() for v in me.vertices]
    for v, nn in zip(me.vertices, nor):
        t = (v.co.z % rows) / rows; v.co += nn * (.015 * (math.sin(math.pi * t) ** .5) - .006) if abs(nn.z) < .95 else Vector()
    # seams: darker thin line where the puff pinches
    geo = nt.nodes.new('ShaderNodeAttribute'); geo.attribute_name = 'orig'; sp = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(geo.outputs['Vector'], sp.inputs[0])
    mo = nt.nodes.new('ShaderNodeMath'); mo.operation = 'PINGPONG'; mo.inputs[1].default_value = rows / 2; nt.links.new(sp.outputs[2], mo.inputs[0])
    lt = nt.nodes.new('ShaderNodeMath'); lt.operation = 'LESS_THAN'; lt.inputs[1].default_value = .005; nt.links.new(mo.outputs[0], lt.inputs[0])
    src = b.inputs['Base Color'].links[0].from_socket; mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; nt.links.new(lt.outputs[0], mx.inputs['Factor']); nt.links.new(src, mx.inputs[6]); mx.inputs[7].default_value = (*lin(seam), 1); nt.links.new(mx.outputs[2], b.inputs['Base Color'])
    wear(p, o, m, .012, 1)
    if collar: cape(p, colc or seam, .215, None, r0=.088, name='yoke', frames=40, bend=1.0, drop=.35); storm(p, colc or seam)
    return o
def storm(p, col, h=.10, r=.098):
    """tall stand collar, higher behind"""
    n = 48; vv = []; ff = []; c = J(p, 'neck01', .45); rows = 6
    for i in range(rows + 1):
        t = i / rows
        for j in range(n):
            a = 2 * math.pi * j / n; bk = (math.sin(a) + 1) / 2; R = r * (1.10 - .02 * t + .10 * t * t)
            vv.append((c.x + R * 1.08 * math.cos(a), c.y - .005 + R * 1.12 * math.sin(a), c.z - .035 + (h + .045 * bk) * t))
    for i in range(rows):
        for j in range(n): ff.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    me = bpy.data.meshes.new('storm'); me.from_pydata(vv, [], ff); o = bpy.data.objects.new('storm', me); stat.objects.link(o)
    cut(o, lambda q: abs(q.x - c.x - .035) < .010 and q.y < c.y)
    wear(p, o, cloth('stc', col, dust=.1), .018, 1)
def apron(p, col, pocket, lo=.50, w=.30):
    """heavy canvas work apron hung from the waist"""
    bz = beltz(p) + .02; c = J(p, 'spine04'); vv = []; ff = []; nr = int((bz - lo) / .02); n = 22; y0 = c.y - .25
    for i in range(nr + 1):
        for k in range(n): x = (k / (n - 1) - .5) * w * (1 + .12 * i / nr); vv.append((c.x + x, y0 + 1.1 * x * x, bz - (bz - lo) * i / nr))
    for i in range(nr):
        for k in range(n - 1): ff.append((i * n + k, i * n + k + 1, (i + 1) * n + k + 1, (i + 1) * n + k))
    me = bpy.data.meshes.new('apron'); me.from_pydata(vv, [], ff); o = bpy.data.objects.new('apron', me); stat.objects.link(o)
    o = drape(p, o, lambda q: 1 if q.z > bz - .03 else 0, 30, bend=1.0, stiff=15); wear(p, o, cloth('apr', col, dust=.5), .008)
    for k in (-1, 1): at(p, box('app%d' % k, (.10, .03, .11), cloth('app%d' % k, pocket, dust=.4), .008), 'spine05', (.075 * k, -.235, -.13), (.05, 0, 0), 0)
def boots(col): return {'boot': (col,), 'sole': ((.10, .09, .08),), 'heel': ((.10, .09, .08),), 'bootshaft': (col,)}

def kerchief(p, col, tails=True):
    """close-tied dust cloth, knot and two short ends behind"""
    m = cloth('ker', col, dust=.05); wear(p, headshell(p, 'ker', 0, .027, lambda c: c.y < .075 - .55 * max(0, -c.z) - .3 * max(0, -c.z - .06)), m, .009, 5)
    b = p.rig.matrix_world @ p.rig.pose.bones['head'].matrix; q = b @ Vector((0, .02, -.125)); kn = ball('kkn', .024, m, (1.3, .8, .9)); kn.matrix_world = Matrix.Translation(q); add(p, kn)
    for sd in (-1, 1):
        o = box('kt%d' % sd, (.04, .010, .13), m, .004); o.matrix_world = Matrix.Translation(q + Vector((.028 * sd, .012, -.065))) @ Matrix.Rotation(.3 * sd, 4, 'Y') @ Matrix.Rotation(-.2, 4, 'X'); add(p, o)
def staff(p, side=-1):
    q = J(p, 'wrist.' + ('L' if side > 0 else 'R'), 1) + Vector((.03 * side, -.05, 0)); o = cyl('staff', .013, 1.55, mat('stf', (.40, .28, .18), .8), 12); o.matrix_world = Matrix.Translation((q.x, q.y, .775)); add(p, o)
    h = cyl('stc', .018, .09, mat('stb', (.62, .46, .24), .35, .8), 12); h.matrix_world = Matrix.Translation((q.x, q.y, 1.53)); add(p, h)
def carrier(p, col=(.30, .47, .47)):
    """water carrier's back frame: two upright tanks, tap at the hip. TANKIN = metres nearer the back, for the moves that round it (sitting, falling)"""
    y = .24 - float(os.environ.get('TANKIN', 0))
    m = mat('car', col, .4, .3); fr = mat('caf', (.22, .20, .18), .6, .4); br = mat('cab', (.62, .46, .24), .35, .8)
    for k in (-1, 1):
        at(p, cyl('tank%d' % k, .075, .40, m, 24), 'spine03', (.082 * k, y, -.06)); at(p, ball('tkt%d' % k, .075, m, (1, 1, .5)), 'spine03', (.082 * k, y, .14)); at(p, cyl('cap%d' % k, .022, .05, br, 12), 'spine03', (.082 * k, y, .19))
        for z in (-.17, .06): at(p, torus('bnd%d%d' % (k, z * 100), .077, .007, br), 'spine03', (.082 * k, y, z))
    at(p, box('frm', (.26, .03, .46), fr, .01), 'spine03', (0, y - .075, -.06))
def patch(p, col, bone, off, size=(.10, .012, .09), rot=(0, 0, 0)):
    at(p, box('pat', size, cloth('pat', col, dust=.3), .004), bone, off, rot)
def bun(p, hc):
    o = ball('bun', .044, mat('bun', hc, .6)); headat(p, o, (0, .088, -.098))

def toggles(p, col, n=5, z0=.86, dz=.11, x=.02):
    """brass-and-cord coat closures on the outer layer"""
    from mathutils.bvhtree import BVHTree
    sol = solid(p, hands=False); bv = BVHTree.FromObject(sol, DG()); c = J(p, 'spine03'); m = mat('tgl', col, .4, .6)
    for i in range(n):
        z = z0 + dz * i; h = bv.ray_cast(Vector((c.x + x, c.y - .6, z)), Vector((0, 1, 0)), 1)
        if h[0] is not None: o = box('tg%d' % i, (.055, .014, .016), m, .005); o.matrix_world = Matrix.Translation(h[0] + Vector((0, -.012, 0))); add(p, o)
    bpy.data.objects.remove(sol)
def pouch(p, col, a, z=None, size=(.09, .05, .11)):
    """belt pouch at angle a (deg, -90 = front) on whatever is worn"""
    from mathutils.bvhtree import BVHTree
    sol = solid(p, hands=False); bv = BVHTree.FromObject(sol, DG()); c = J(p, 'spine05'); d = Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)); o0 = Vector((c.x, c.y, z or c.z - .06))
    h = bv.ray_cast(o0 + d * .5, -d, .6); q = (h[0] if h[0] is not None else o0 + d * .17) + d * .02
    for k, (sz, dzz, cc) in enumerate(((size, 0, col), ((size[0] * 1.06, size[1] * 1.15, size[2] * .4), size[2] * .32, tuple(x * .75 for x in col)))):
        o = box('pch%d' % k, sz, mat('pch%d' % k, cc, .75), .010); o.matrix_world = Matrix.Translation(q + Vector((0, 0, dzz))) @ Matrix.Rotation(math.radians(a + 90), 4, 'Z'); add(p, o)
    bpy.data.objects.remove(sol)
