# one piece of clothing (or "skin", "boots", "gloves", "hair") -> piece files for the game
#   python export_piece.py outdir bomber
import sys, os
OUT0, PIECE = sys.argv[1:3]; ME = os.path.dirname(os.path.abspath(__file__)); os.makedirs(OUT0, exist_ok=True)
src = open(ME + '/lab.py').read().split("if __name__ == '__main__':")[0]; sys.argv = ['x', OUT0, 'own', '25']; __file__ = ME + '/lab.py'; exec(src)
import numpy as np; sys.path.insert(0, ME); from bones import kept
BASE = {'skin': ('man',), 'hair': ('man_hair', 'man_beard'), 'boots': ('man_boot', 'man_sole', 'man_heel', 'man_tread', 'man_lace', 'man_ank'), 'gloves': ('man_gloves',)}
t0 = time.time(); p = person(); base = list(p.vis)
for o in list(base):                                 # skin under cloth is never seen: only head, neck, chest opening, arms and hands stay
    if o.name == 'man_st': cut(o, lambda c: c.z < 1.02 and armd(p, c) > .1)
if PIECE in BASE: mine = [o for o in base if o.name.replace('_st', '') in BASE[PIECE] or (PIECE == 'boots' and o.name.startswith(BASE[PIECE]))]
else:
    for k in UNDER.get(PIECE, ('cargo', 'shirt')): WARDROBE[k][1](p)
    n0 = len(p.vis); WARDROBE[PIECE][1](p); mine = p.vis[n0:]
s.frame_set(F); mark(p)
for o in p.vis:                                      # colours that come from the posed place are read before it is hung up
    pass
bind(p)
mine = [o for o in mine if o in p.vis and o.name in bpy.data.objects and o.type == 'MESH']
mrig.data.pose_position = 'POSE'; to, par, order = kept(mrig)
def evald(o, posed):
    for m in o.modifiers:
        if m.type == 'ARMATURE': m.show_viewport = posed
        elif m.type == 'SOLIDIFY': m.show_viewport = False
        elif m.type == 'SUBSURF': m.show_viewport = True; m.levels = 1 if len(o.data.vertices) < 9000 and not o.name.startswith(('man_hair', 'man_beard')) else 0
        else: m.show_viewport = True
        if m.type in ('SMOOTH', 'BEVEL') : m.show_viewport = True
    bpy.context.view_layer.update(); dg = DG(); e = o.evaluated_get(dg); me = bpy.data.meshes.new_from_object(e, preserve_all_data_layers=True, depsgraph=dg); me.transform(o.matrix_world); return me
from partclass import part_of, PARTS, class_of
def nearest_axis(c):
    best = None; bd = 9
    for bn in ('spine03', 'spine05', 'head') + tuple(x + k for x in ('upperarm02', 'lowerarm01', 'lowerarm02', 'upperleg02', 'lowerleg01', 'lowerleg02', 'foot', 'wrist') for k in ('.L', '.R')):
        pb = mrig.pose.bones[bn]; h = mrig.matrix_world @ pb.head; t_ = mrig.matrix_world @ pb.tail; d = t_ - h; u = max(0, min(1, (c - h).dot(d) / max(d.dot(d), 1e-9))); q = h + d * u; e = (c - q).length - (.07 if bn.startswith('spine') else 0)
        if e < bd: bd = e; best = q
    return best
def strip_arms(o, me, W):
    """the hem hangs beside the hands while it is draped, but it must not follow them: an arm only carries cloth that
    is nearer to the elbow than to the waist, measured along the cloth itself"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import dijkstra
    n = len(me.vertices); co = np.empty(n * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    c = J(p, 'spine04'); near = np.array([armd(p, Vector(q)) for q in co]); waist = np.where((np.abs(co[:, 0] - c.x) < .07) & (co[:, 2] > .86) & (co[:, 2] < 1.25) & (near > .10))[0]
    if not len(waist): return W
    el = [np.array(J(p, 'lowerarm01.' + k)) for k in 'LR']; elb = np.where(np.minimum(*[np.linalg.norm(co - e, axis=1) for e in el]) < .085)[0]; elb = elb[co[elb][:, 2] > min(e[2] for e in el) - .02]
    ed = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get('vertices', ed); ed = ed.reshape(-1, 2); ln = np.linalg.norm(co[ed[:, 0]] - co[ed[:, 1]], axis=1); G = coo_matrix((ln, (ed[:, 0], ed[:, 1])), (n, n)).tocsr()
    dw = dijkstra(G, False, waist, min_only=True); elb = elb[dw[elb] > .46]          # (a thick coat's side also hangs close to the elbow)
    de = dijkstra(G, False, elb, min_only=True) if len(elb) else np.full(n, np.inf)
    if not len(elb) or not np.isfinite(de[waist]).any(): off = np.isfinite(dw)
    else: off = dw < de
    low = [i for i, b in enumerate(order) if b.startswith(('upperarm02', 'lowerarm', 'wrist', 'finger'))] + ([i for i, b in enumerate(order) if b.startswith('upperarm01')] if not len(elb) else [])
    ho = ix['spine05']; lost = W[np.ix_(off, low)].sum(1); k = np.where(off)[0]; W[np.ix_(k, low)] = 0; tot = W[k].sum(1)
    bad = k[tot < .02]; W[bad] = 0; W[bad, ho] = 1; W[k] /= np.maximum(W[k].sum(1, keepdims=True), 1e-6)
    if lost.sum() > 1: print('ARMS OFF', o.name, int((lost > .05).sum()), 'of', n, flush=True)
    return W
pieces = []
for o in mine:
    a = evald(o, True); b = evald(o, False); assert len(a.vertices) == len(b.vertices), o.name
    if o.name != 'man_st' and len(a.polygons):          # cloth is one thin sheet: its outside must look out
        q = sum((f.normal.dot(f.center - Vector(nearest_axis(f.center)))) * f.area for f in a.polygons)
        if q < 0: a.flip_normals(); b.flip_normals(); print('FLIP', o.name)
    po = bpy.data.objects.new('bk_' + o.name, a); s.collection.objects.link(po); pieces.append((o, po, b))
for o in bpy.data.objects:
    keep_ = o.name.startswith('bk_') or (o in p.vis and o not in mine and o.type == 'MESH'); o.hide_render = not keep_
    if o.type in ('LIGHT',): o.hide_render = False
for o in bpy.data.objects: o.select_set(False)
def bake(kind):
    for o, po, b in pieces:
        po.data.color_attributes.new(kind, 'FLOAT_COLOR', 'POINT'); po.data.color_attributes.active_color = po.data.color_attributes[kind]
        po.select_set(True); bpy.context.view_layer.objects.active = po
    s.render.bake.target = 'VERTEX_COLORS'; s.render.bake.use_clear = True
    if kind == 'ao': s.cycles.samples = 32; s.world.light_settings.distance = .30; bpy.ops.object.bake(type='AO', target='VERTEX_COLORS')
    else: s.cycles.samples = 1; bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'}, target='VERTEX_COLORS')
# metal parts have no diffuse colour: bake them as plain paint
for m in bpy.data.materials:
    if m.node_tree:
        for n in m.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                for l in list(n.inputs['Metallic'].links): m.node_tree.links.remove(l)
                n.inputs['Metallic'].default_value = 0
bake('dif'); bake('ao')
ix = {n: i for i, n in enumerate(order)}; rb = mrig.data.bones; A = mrig.matrix_world
POSE = {n: np.array(A @ mrig.pose.bones[n].matrix) @ np.linalg.inv(np.array(A @ rb[n].matrix_local)) for n in ('spine05', 'spine01')}
ALLP = np.stack([np.array(A @ mrig.pose.bones[n].matrix) @ np.linalg.inv(np.array(A @ rb[n].matrix_local)) for n in order])
def skin_of(w): return np.einsum('nk,kij->nij', w, ALLP)
def co_moves(o, W): return len(W) > 60
V = []; NR = []; COL = []; AB = []; PC = []; BI = []; BW = []; T = []; base_ = 0; chains = {}; names = list(order)
def chain_weights(kind, rest, W, keepw):
    """tails (round the hips) and capes (round the neck): three joints down each of ten strips, swung by the game"""
    NC = 10; hub = Vector(rest[:, :].mean(0)) if False else None
    c = np.array(A @ rb['spine05'].head_local) if kind == 'tl' else np.array(A @ rb['neck01'].head_local)
    d = rest - c; an = np.degrees(np.arctan2(d[:, 1], d[:, 0])); an = (an + 90) % 360                    # 0 = front, where a coat is open
    if kind == 'tl': top = c[2] - .035; f = (top - rest[:, 2]) / max(top - rest[:, 2].min(), .05)
    else: r = np.hypot(d[:, 0], d[:, 1]) + np.maximum(0, c[2] - rest[:, 2]); f = (r - .13) / (np.percentile(r, 99) - .13)
    f = np.clip(f, 0, 1); u = an / 360 * NC - .5; i0 = np.floor(u).astype(int); fu = u - i0
    if kind == 'tl': fu = np.where(i0 < 0, 1, np.where(i0 >= NC - 1, 0, fu)); i0 = np.clip(i0, 0, NC - 2) * 1; fu = np.where(u < 0, 0, np.where(u > NC - 1, 1, fu)); i1 = i0 + 1
    else: i1 = (i0 + 1) % NC; i0 = i0 % NC
    J_ = np.zeros((NC, 4, 3))
    for i in range(NC):
        for j in range(4):
            ta = (i + .5) * 360 / NC; da = np.abs((an - ta + 180) % 360 - 180); w = np.exp(-(da / 14) ** 2 - ((f - j / 3) / .10) ** 2) + 1e-9 * np.exp(-(da / 40) ** 2 - ((f - j / 3) / .4) ** 2); J_[i, j] = (rest * w[:, None]).sum(0) / w.sum()
    chains[kind] = J_.tolist()
    base = len(order) + (0 if kind == 'tl' else 30); O = np.zeros((len(rest), 60)); g = f * 3
    for j in range(3):
        wj = np.clip(1 - np.abs(g - (j + .5)), 0, 1) if 0 < j < 2 else (np.clip(1.5 - g, 0, 1) if j == 0 else np.clip(g - 1.5, 0, 1))
        for ii, ww in ((i0, 1 - fu), (i1, fu)): np.add.at(O, (np.arange(len(rest)), ii * 3 + j + (0 if kind == 'tl' else 30)), wj * ww)
    O /= np.maximum(O.sum(1, keepdims=True), 1e-6); bl = np.clip(f / .14, 0, 1)[:, None]                    # the top rows stay with the body
    return np.c_[W * (1 - bl), O * bl], bl
for o, po, b in pieces:
    n = len(b.vertices); co = np.empty(n * 3); b.vertices.foreach_get('co', co); co = co.reshape(-1, 3); gn = [g.name for g in o.vertex_groups]
    W = np.zeros((n, len(order)))
    for v in b.vertices:
        for g in v.groups:
            if gn[g.group] in to: W[v.index, ix[to[gn[g.group]]]] += g.weight
    W /= np.maximum(W.sum(1, keepdims=True), 1e-6)
    if PIECE not in BASE and co_moves(o, W):
        pz = np.empty(n * 3); po.data.vertices.foreach_get('co', pz); pz = pz.reshape(-1, 3); W0 = W.copy(); W = strip_arms(o, po.data, W); ch = np.abs(W - W0).sum(1) > .05
        M0 = skin_of(W[ch]); co[ch] = np.einsum('nij,nj->ni', np.linalg.inv(M0), np.c_[pz[ch], np.ones(ch.sum())])[:, :3] if ch.any() else co[ch]
    body = W.copy(); nm = o.name.split('.')[0].replace('_st', '').replace('_d', '')
    full = np.c_[W, np.zeros((n, 60))]
    kind = 'tl' if nm.startswith('coat') else 'cp' if nm.startswith('capl') else None
    if kind:
        pc = np.empty(n * 3); po.data.vertices.foreach_get('co', pc); pc = pc.reshape(-1, 3); inv = np.linalg.inv(POSE['spine05' if kind == 'tl' else 'spine01'])
        rig_ = (np.c_[pc, np.ones(n)] @ inv.T)[:, :3]
        low = np.ones(n, bool) if kind == 'cp' else (rig_[:, 2] < (A @ rb['spine05'].head_local).z - .03) & (np.array([armd(p, Vector(c)) for c in pc]) > .10)
        W2, bl = chain_weights(kind, rig_[low], W[low], None); full[low] = W2; co[low] = co[low] * (1 - bl) + rig_[low] * bl
    b.vertices.foreach_set('co', co.ravel()); b.update(); nn = np.empty(n * 3); b.vertices.foreach_get('normal', nn); nn = nn.reshape(-1, 3)
    dc = np.empty(n * 4); po.data.color_attributes['dif'].data.foreach_get('color', dc); dc = dc.reshape(-1, 4)[:, :3]; ao = np.empty(n * 4); po.data.color_attributes['ao'].data.foreach_get('color', ao); ao = ao.reshape(-1, 4)[:, 0]
    if 'crease' in b.attributes: cr = np.empty(n); b.attributes['crease'].data.foreach_get('value', cr); dc = dc * np.clip(1 + .42 * cr, .55, 1.4)[:, None]
    dom_ = body.argmax(1); pid = np.array([PARTS.index(part_of(order[k])) + 1 for k in dom_]); cls = class_of(nm)
    ang = np.zeros(n)
    for k in np.unique(dom_):
        q = dom_ == k; bn = rb[order[k]]; h = np.array(A @ bn.head_local); t = np.array(A @ bn.tail_local); dv = t - h
        if pid[q][0] >= 4: u = np.clip(((co[q] - h) @ dv) / max(dv @ dv, 1e-6), 0, 1); ce = h + dv * u[:, None]
        else: ce = np.array([[0, .15 * 0 + h[1], 0]])
        ang[q] = np.arctan2(-(co[q][:, 0] - ce[:, 0]), -(co[q][:, 1] - ce[:, 1]))
    top = np.argsort(-full, 1)[:, :4]; w4 = np.take_along_axis(full, top, 1); w4 /= np.maximum(w4.sum(1, keepdims=True), 1e-6)
    b.calc_loop_triangles(); tr = np.empty(len(b.loop_triangles) * 3, np.int32); b.loop_triangles.foreach_get('vertices', tr)
    srgb = lambda x: np.where(x <= .0031308, x * 12.92, 1.055 * np.clip(x, 0, 1) ** (1 / 2.4) - .055)
    V.append(co); NR.append(nn); COL.append(np.c_[np.clip(srgb(dc), 0, 1), np.clip(ao, 0, 1)]); AB.append(np.c_[.5 + .5 * np.cos(ang), .5 + .5 * np.sin(ang), np.clip(co[:, 2] / 1.95, 0, 1), np.zeros(n)]); PC.append(np.c_[pid, np.full(n, cls)]); BI.append(top); BW.append(w4); T.append(tr.reshape(-1, 3) + base_); base_ += n
    print('PART', o.name, n, len(tr) // 3, 'cls', cls, 'col', np.round(dc.mean(0), 2), 'ao', round(float(ao.mean()), 2), flush=True)
cat = np.concatenate; yup = lambda a: np.c_[a[:, 0], a[:, 2], -a[:, 1]]
V = yup(cat(V)); NR = yup(cat(NR)); T = cat(T)
blob = [V.astype('<f4'), NR.astype('<f4'), (cat(COL) * 255).round().astype('u1'), (cat(AB) * 255).round().astype('u1'), cat(PC).astype('<f4'), cat(BI).astype('<i4'), cat(BW).astype('<f4'), T[:, ::-1].astype('<i4')]
with open('%s/%s.bin' % (OUT0, PIECE), 'wb') as f:
    for b_ in blob: f.write(b_.tobytes())
json.dump(dict(verts=len(V), tris=len(T), slot=WARDROBE.get(PIECE, (PIECE,))[0], chains={k: [[[q[0], q[2], -q[1]] for q in r] for r in c] for k, c in chains.items()}), open('%s/%s.json' % (OUT0, PIECE), 'w'))
print('OUT', PIECE, len(V), len(T), round(time.time() - t0, 1), flush=True)
