# the skeleton and every drawn move, as one small file for the game:  python export_anim.py man_r12.blend outdir
import bpy, sys, os, json, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); from bones import kept
blend, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=blend); s = bpy.context.scene; rig = bpy.data.objects['man_rig']
for o in bpy.data.objects:
    if o.type == 'MESH': o.hide_viewport = True
to, par, order = kept(rig); A = np.array(rig.matrix_world); C = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1.]])     # Blender up = z, the game's = y
def local(M):
    L = {}
    for n in order: L[n] = (np.linalg.inv(M[par[n]]) if par[n] else C @ A) @ M[n]
    return L
def quat(m):
    from mathutils import Matrix
    q = Matrix(m[:3, :3].tolist()).to_quaternion().normalized(); return (q.x, q.y, q.z, q.w)
R = {n: np.array(rig.data.bones[n].matrix_local) for n in order}; LR = local(R)
bones = [dict(name=n, parent=order.index(par[n]) if par[n] else -1, pos=LR[n][:3, 3].tolist(), rot=quat(LR[n]), len=rig.data.bones[n].length) for n in order]
rng = json.loads(s['anim_ranges']); plan = json.loads(s['spr_plan']); moves = {}; Q = []; P = []; k0 = 0; worst = 0
for mv, r in rng.items():
    if mv.endswith('_t') or mv == 'press': pass
    n = r['n']; step = 1
    while n / step > 24 and step < 3: step += 1                   # 24 poses a move are plenty: the game blends between them
    fr = list(range(0, n, step))
    for f in fr:
        s.frame_set(r['start'] + f); L = local({b: np.array(rig.pose.bones[b].matrix) for b in order})
        Q.append([quat(L[b]) for b in order]); P.append(L['root'][:3, 3])
        worst = max(worst, max(np.abs(L[b][:3, 3] - LR[b][:3, 3]).max() for b in order[1:]))
    moves[mv] = dict(at=k0, n=len(fr), frames=n / step, dist=r.get('dist', 0), fps=r['fps'] / step); k0 += len(fr)
Q = np.array(Q, np.float32); P = np.array(P, np.float32)
for i in range(1, len(Q)): Q[i][(Q[i] * Q[i - 1]).sum(-1) < 0] *= -1
Q.astype('<f4').tofile(out + '/poses.bin')
json.dump(dict(bones=bones, moves=moves, poses=len(Q), root=[round(float(x), 4) for x in P.ravel()]), open(out + '/body.json', 'w'))
print('bones', len(order), 'poses', len(Q), 'joint drift', worst, os.path.getsize(out + '/poses.bin'))
