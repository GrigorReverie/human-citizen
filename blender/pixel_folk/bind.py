# hang the draped clothes on the skeleton: one drape, every move. Weights come from the nearest skin, blurred over the cloth
def mark(p):
    for o in p.vis:
        if o.type != 'MESH' or 'orig' in o.data.attributes: continue
        o.data = o.data.copy() if o.data.users > 1 else o.data
        a = o.data.attributes.new('orig', 'FLOAT_VECTOR', 'POINT'); M = o.matrix_world
        a.data.foreach_set('vector', [x for v in o.data.vertices for x in M @ v.co])
def relink(p):
    p.rig.animation_data.action = act
    try: p.rig.animation_data.action_slot = mrig.animation_data.action_slot or SLOT
    except Exception: p.rig.animation_data.action_slot = SLOT
def bind(p):
    import numpy as np
    bones = [b.name for b in p.rig.pose.bones]; ix = {n: i for i, n in enumerate(bones)}; A = np.array(p.rig.matrix_world); Ai = np.linalg.inv(A)
    M = np.stack([np.array(b.matrix) @ np.linalg.inv(np.array(b.bone.matrix_local)) for b in p.rig.pose.bones])
    # skin weights on the posed solid (same vertex order as the body)
    names = [g.name for g in p.body.vertex_groups]; sv = p.solid.data.vertices; W0 = np.zeros((len(sv), len(bones)), np.float32)
    for v in p.body.data.vertices:
        for g in v.groups:
            if names[g.group] in ix: W0[v.index, ix[names[g.group]]] += g.weight
    W0 /= np.maximum(W0.sum(1, keepdims=True), 1e-6); co0 = np.array([v.co for v in sv])
    kd = kdtree.KDTree(len(sv))
    for v in sv: kd.insert(v.co, v.index)
    kd.balance()
    armb = [i for n, i in ix.items() if n.startswith(('wrist', 'metacarpal', 'finger', 'lowerarm', 'upperarm'))]; noarm = (W0[:, armb].sum(1) < .02) & (W0.sum(1) > .5)
    kl = kdtree.KDTree(len(sv))             # legs and skirts never borrow from a hand hanging beside them
    for v in sv:
        if noarm[v.index]: kl.insert(v.co, v.index)
    kl.balance(); hand = [i for n, i in ix.items() if n.startswith(('wrist', 'metacarpal', 'finger'))]
    fing = {i: ix['lowerarm02' + bones[i][-2:]] for i in hand}
    LOWER = ('trs', 'trh', 'shn', 'apr', 'tail', 'sash')
    # legs that a skirt hides are taken away, so they can never show through it
    from mathutils.bvhtree import BVHTree
    outer = [o for o in p.vis if o.name.startswith(('tun', 'coat', 'und', 'qlt', 'apr'))]
    tr = {}
    for o in outer:
        M_ = o.matrix_world; tr[o.name] = BVHTree.FromPolygons([M_ @ v.co for v in o.data.vertices], [list(f.vertices) for f in o.data.polygons])
    for o in list(p.vis):
        if not o.name.startswith(('trs', 'und')): continue
        und = o.name.startswith('und'); cov = [t for n, t in tr.items() if n != o.name and not (und and n.startswith('und'))]
        if not cov: continue
        M_ = o.matrix_world; Mi = M_.inverted(); bm = bmesh.new(); bm.from_mesh(o.data); cx = J(p, 'spine04'); hid = set()
        for v in bm.verts:
            c = M_ @ v.co
            if c.z > J(p, 'pelvis.L').z + .05: continue
            sd = 'L' if c.x > cx.x else 'R'
            if und: ax = Vector((cx.x, cx.y, c.z))
            else:
                bn = 'upperleg01.' if c.z > J(p, 'lowerleg01.L').z else 'lowerleg01.'; a0, a1 = J(p, bn + sd), J(p, bn + sd, 1.0); ax = Vector((a0.x, a0.y, c.z)) if abs(a1.z - a0.z) < .05 else a0.lerp(a1, max(0, min(1.2, (c.z - a0.z) / (a1.z - a0.z))))
            d = c - ax; d.z = 0
            if d.length < 1e-4: continue
            d.normalize(); s = c - d * .03
            if any(t.ray_cast(s, d, .30)[0] and t.ray_cast(s - Vector((0, 0, .09)), d, .34)[0] for t in cov): hid.add(v)
        dead = [f for f in bm.faces if all(v in hid for v in f.verts)]; print('HIDE', o.name, len(dead), len(bm.faces))
        bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(o.data); bm.free()
    def own(o):                             # skin, hair and boots keep the weights they were made with (a hand resting on a thigh stays a hand)
        src = bpy.data.objects.get(o.get('src', '')); nm = [g.name for g in src.vertex_groups] if src else []
        if not any(x in ix for x in nm): return None
        W = np.zeros((len(o.data.vertices), len(bones)), np.float32)
        for v in o.data.vertices:
            for g in v.groups:
                if g.group < len(nm) and nm[g.group] in ix: W[v.index, ix[nm[g.group]]] += g.weight
        t = W.sum(1, keepdims=True); print('OWN', o.name, int((t[:, 0] < .01).sum()), len(t))
        return W / t if t.min() > .01 else None
    p.solid.name = 'woman_solid'; p.solid.hide_render = True
    for o in list(p.vis) + [p.solid]:
        if o.type != 'MESH': continue
        o.data = o.data.copy() if o.data.users > 1 else o.data; mw = np.array(o.matrix_world); n = len(o.data.vertices)
        co = np.empty(n * 3); o.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
        rigid = o.get('rigid', not any(m.type == 'SOLIDIFY' for m in o.modifiers) and not o.name.startswith(('man', 'woman')))
        body = o.name.startswith(('man', 'woman'))
        if o.get('bone'): W = np.zeros((n, len(bones)), np.float32); W[:, ix[o['bone']]] = 1
        elif body and own(o) is not None: W = own(o)
        else:
            pts = [Vector(co.mean(0))] if rigid else [Vector(c) for c in co]
            W = np.stack([sum(W0[i] / max(d, 1e-3) for _, i, d in (kl if o.name.startswith(LOWER) else kd).find_n(q, 1 if body else 4)) for q in pts])
            if not body:                    # clothes never follow fingers
                for h, f in fing.items(): W[:, f] += W[:, h]; W[:, h] = 0
            if not body and not rigid and o.name.startswith(('tun', 'coat', 'und', 'qlt')):
                # below the elbows a sleeve and a skirt are separate pieces of the mesh: only sleeves follow the arms
                from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
                E0 = np.empty(len(o.data.edges) * 2, np.int32); o.data.edges.foreach_get('vertices', E0); E0 = E0.reshape(-1, 2)
                lo = co[:, 2] < J(p, 'pelvis.L').z + .10; E0 = E0[lo[E0].all(1)]
                nc, lab = connected_components(coo_matrix((np.ones(len(E0)), (E0[:, 0], E0[:, 1])), shape=(n, n)), directed=False)
                ad = np.array([armd(p, Vector(c)) if l else 9 for c, l in zip(co, lo)])
                for c in np.unique(lab[lo]):
                    q = np.nonzero((lab == c) & lo)[0]
                    if len(q) > 60 and np.percentile(ad[q], 80) > .10:
                        for i in q: W[i] = sum(W0[j] / max(d, 1e-3) for _, j, d in kl.find_n(pts[i], 4)); W[i, armb] = 0
                        print('SKIRT', o.name, len(q))
            if o.name.startswith(('trsL', 'trsR')):   # each trouser leg belongs to its own leg
                oth = [i for nm, i in ix.items() if nm.endswith('.' + ('R' if o.name[3] == 'L' else 'L'))]; W1 = W.copy(); W1[:, oth] = 0; k_ = W1.sum(1) > .05 * W.sum(1); W[k_] = W1[k_]
            W /= W.sum(1, keepdims=True)
            if rigid: W = np.repeat(W, n, 0)
            elif not body:
                cx = J(p, 'spine04').x; low = co[:, 2] < J(p, 'pelvis.L').z - .02; trs = o.name.startswith(('trs', 'trh', 'shn'))
                if not trs:                 # skirts, coats and tails: hips on top, both thighs sharing the hem, a little shin
                    zt = J(p, 'pelvis.L').z - .02; far = np.array([armd(p, Vector(c)) for c in co]) > .09; far |= o.name.startswith(('tun', 'coat', 'und', 'qlt', 'apr', 'tail'))
                    for i in np.nonzero(low & far)[0]:
                        t = min(1, (zt - co[i, 2]) / .45); r = .5 + .5 * math.tanh((co[i, 0] - cx) / .09); w = np.zeros(len(bones), np.float32)
                        w[ix['spine05']] = 1 - .85 * t; th = .85 * t; sh = max(0, min(.35, (zt - .42 - co[i, 2]) * 1.2)) * th
                        for sd, f in (('L', r), ('R', 1 - r)): w[ix['upperleg01.' + sd]] += (th - sh) * f; w[ix['lowerleg01.' + sd]] += sh * f
                        W[i] = w
                E_ = np.empty(len(o.data.edges) * 2, np.int32); o.data.edges.foreach_get('vertices', E_); E_ = E_.reshape(-1, 2); deg = np.bincount(E_.ravel(), minlength=n)[:, None] + 1.0
                loose = o.name.startswith(('cap', 'yoke', 'cwl', 'hood'))
                for _ in range(40 if loose else 14 if not trs else 6):
                    S = W.copy(); np.add.at(S, E_[:, 0], W[E_[:, 1]]); np.add.at(S, E_[:, 1], W[E_[:, 0]]); W = S / deg
                if o.name.startswith('cwl'): W = W * .3; W[:, ix['spine01']] += .7
        W[W < .01] = 0; top = np.sort(W, 1)[:, -6][:, None]; W[W < top] = 0; W /= W.sum(1, keepdims=True)
        X = np.einsum('vb,bij->vij', W, M); h = np.c_[co, np.ones(n)] @ Ai.T; rest = np.einsum('vij,vj->vi', np.linalg.inv(X), h) @ A.T
        o.matrix_world = Matrix.Identity(4); o.data.vertices.foreach_set('co', rest[:, :3].ravel()); o.data.update()
        o.vertex_groups.clear()
        for b in np.nonzero(W.any(0))[0]:
            g = o.vertex_groups.new(name=bones[b])
            for i in np.nonzero(W[:, b])[0]: g.add([int(i)], float(W[i, b]), 'REPLACE')
        a = o.modifiers.new('Arm', 'ARMATURE'); a.object = p.rig
        while o.modifiers[0].name != a.name:
            with bpy.context.temp_override(object=o): bpy.ops.object.modifier_move_to_index(modifier=a.name, index=0)
    # skirts and capes stay outside knees and arms in every pose
    legs = [o for o in p.vis if o.name.startswith(('trsL', 'trsR'))]
    for o in legs:
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if sum((f.normal.dot(f.calc_center_median() - sum((v.co for v in f.verts[0].link_faces[0].verts), Vector()) / 4)) for f in bm.faces) and bm.calc_volume(signed=True) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(o.data); bm.free()
    prox = []
    for o in legs:                          # wrap targets: the same legs without their thickness, so inside means inside
        c = o.copy(); c.name = 'prox'; stat.objects.link(c); c.hide_render = True; prox.append(c)
        for m in list(c.modifiers):
            if m.type != 'ARMATURE': c.modifiers.remove(m)
    c = p.solid.copy(); c.name = 'proxb'; stat.objects.link(c); c.hide_render = True
    hz = J(p, 'pelvis.L').z
    for o in list(p.vis):
        sk = o.name.startswith(('tun', 'coat', 'und', 'qlt', 'apr')); cp = o.name.startswith('cap')
        if not (sk or cp): continue
        vg = o.vertex_groups.new(name='keepout'); og = o.data.attributes['orig'].data
        for v in o.data.vertices:
            z = og[v.index].vector.z
            if (sk and z < hz - .06 and armd(p, og[v.index].vector) > .09) or (cp and z < J(p, 'shoulder01.L').z - .06): vg.add([v.index], 1, 'REPLACE')
        for k, tg in enumerate([c]):
            m = o.modifiers.new('out%d' % k, 'SHRINKWRAP'); m.target = tg; m.wrap_method = 'NEAREST_SURFACEPOINT'; m.wrap_mode = 'OUTSIDE'; m.offset = (.055 if o.name.startswith(('tun', 'coat', 'apr')) else .035) if sk else .034; m.vertex_group = 'keepout'
            with bpy.context.temp_override(object=o): bpy.ops.object.modifier_move_to_index(modifier=m.name, index=1 + k)
SLOT = mrig.animation_data.action_slot
