# The weapon moves for a one-hand-size weapon held in both hands (Grigor 2026-12-23: draw, hold, shoot, holster), on the captain's
# own rig, so every body and outfit that shares his bones gets them: draw (backwards = put away), ready, aim + fire,
# aim walk, run, crouch walk, reload, kneel aim + fire, kneel reload.
#   python -I gunmoves.py in.blend out.blend        (in = man_r8.blend)
# The weapon itself is not in here: rig scripts hang it on wrist.R with HOLD (weapon frame -> hand).
import sys, os, json, math
_out = sys.argv[2]; _in = sys.argv[1]
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), '/tmp/m2', '/tmp/w']
sys.argv = ['x', '--', _in, _out]
_s = open('/tmp/m2/moves6.py').read()
exec(_s[:_s.rindex('# ------------------------------------------------------------------ bake')])
_kp = {}

# ---- hands on the weapon. Weapon frame: +X barrel, +Z up, origin mid-grip.
from gunrig import PALM, HOL_AT, HOL_T, HOL_AIM, holster_at
def frame(aim, up=Z):
    f = aim.normalized(); l = up.cross(f).normalized(); u = f.cross(l)
    return Matrix((f, l, u)).transposed()            # columns: barrel, his left, up
def hand_R(pos, aim, up=Z, pole=None, finger=0.0):
    """right hand closed on the grip: the hand runs along the barrel, tipped down with the grip's rake"""
    G = frame(aim, up)
    y = (G @ Vector((0.93, 0.0, -0.37))).normalized(); x = (G @ Vector((0.0, -1.0, 0.0))).normalized()
    W = Matrix((x, y, x.cross(y))).transposed()
    w = pos - W @ PALM['R']
    R.ik(*ARM['R'], w, pole or Vector((-0.55, 0.35, -1.0)))
    R.set_world_rot('wrist.R', W)
    fingers('R', 1.9)
    for k, a in ((1, 0.25 + finger), (2, 0.35 + finger), (3, 0.2 + finger)):       # trigger finger lies along the guard
        P['finger2-%d.R' % k].matrix_basis = Quaternion(X, CURL['R']*rad((0, 30, 40, 30)[k])*a).to_matrix().to_4x4()
    R.upd()
def hand_L(pos, aim, up=Z, pole=None, curl=1.7, tip=-0.45, roll=0.0):
    """support hand wraps the right hand from the left, thumb forward"""
    G = frame(aim, up)
    y = (G @ Vector((0.85, -0.28, tip))).normalized(); x0 = G @ Vector((0.0, -1.0, 0.0)); x = (x0 - y*x0.dot(y)).normalized()
    W = Matrix((x, y, x.cross(y))).transposed()
    w = pos - W @ PALM['L']
    R.ik(*ARM['L'], w, pole or Vector((0.6, 0.35, -1.0)))
    R.set_world_rot('wrist.L', W)
    fingers('L', curl); R.upd()
def grip2(pos, aim, up=Z, finger=0.0):
    G = frame(aim, up)
    hand_R(pos, aim, up, finger=finger)
    hand_L(pos + G @ Vector((0.012, 0.030, -0.016)), aim, up)
def aim_dir(down, yaw=0.0):
    return Vector((math.sin(rad(yaw))*math.cos(rad(down)), -math.cos(rad(yaw))*math.cos(rad(down)), -math.sin(rad(down))))

# ---- where the weapon sits for each pose, in the chest's frame (his right, forward, up), so it rides with the body
def chest_pt(r, f, u):
    c, rt, fw, up = chest_frame(); return c + rt*r + fw*f + up*u
AIMP = (0.02, 0.50, 0.075); READYP = (0.05, 0.33, -0.17); TUCK = (0.06, 0.22, -0.10)
def combat_stance(dz=0.045, lean=6, breath=0.0):
    """feet a shoulder apart, left a step ahead, knees soft, weight forward"""
    reset()
    body(Vector((0.0, HC0.y - 0.025, HC0.z - 0.006 - dz - 0.002*breath)), yaw=rad(6), pitch=rad(lean*0.5))
    spine(yaw=rad(-4), pitch=rad(lean*0.6 - 0.8*breath), chest_up=-1.5)
    aL, _ = foot('L', Y0 - 0.17, 0, 0.135); aR, _ = foot('R', Y0 + 0.13, 0, -0.145)
    set_leg('L', aL, 0, knee_out=0.10, yaw=8); set_leg('R', aR, 0, knee_out=0.14, yaw=22)
def look(nod=4.0, yaw=0.0): head(nod=rad(nod), yaw=rad(yaw))
def pose_aim(kick=0.0, breath=0.0):
    pos = chest_pt(*AIMP) + Vector((0, 0.045*kick, 0.030*kick - 0.002*breath))
    grip2(pos, aim_dir(-13*kick), finger=0.8)
    look(5)
def pose_ready(breath=0.0):
    grip2(chest_pt(*READYP) + Vector((0, 0, 0.004*breath)), aim_dir(42))
    look(3)

# ---- holster on the right thigh: the grip point and barrel direction there, riding with the leg
def holster_frame(): return holster_at(P)
def arm_rest(S, flex=6, elbow=22, abd=12): arm(S, flex=flex, elbow=elbow, abd=abd, inward=4, curl=0.6)

def g_ready(i, n):
    b = 0.5 - 0.5*math.cos(math.pi*i/max(n - 1, 1)); combat_stance(breath=b); pose_ready(b)
KICK = [0.0, 1.0, 0.45, 0.12]
def g_fire(i, n):
    k = KICK[i]; combat_stance(lean=6 - 4*k); pose_aim(k)
def g_draw(i, n):
    """hand to the holster, out, both hands meet at the chest, push out to the aim"""
    u = i/(n - 1)
    combat_stance(dz=0.045*ss(0, .5, u), lean=6*ss(0, .6, u))
    hp, hd, hu = holster_frame()
    aim = aim_dir(0); A = chest_pt(*AIMP); T = chest_pt(*TUCK)
    pull = hp + Vector((-0.02, 0.05, 0.17))
    if u < 0.40:                       # hand down on the grip (frame 0 is already reaching, so the move reads at once)
        k = ss(0.0, 0.36, u)
        arm_rest('R', flex=-6 - 10*k, elbow=20 + 30*k); w0 = P['lowerarm02.R'].tail.copy()
        hand_R(hp, hd, hu, pole=Vector((-0.5, 1.0, 0.1))); w1 = P['lowerarm02.R'].tail.copy()
        if k < 1:
            R.ik(*ARM['R'], w0.lerp(w1, k), Vector((-0.5, 1.0, 0.1))); fingers('R', lerp(0.4, 1.9, k)); R.upd()
    else:
        k = ss(0.40, 0.62, u); k2 = ss(0.62, 1.0, u)
        p = hp.lerp(pull, ss(0.40, 0.52, u)).lerp(T, k).lerp(A, k2)
        d = hd.lerp(aim, k).normalized(); up = hu.lerp(Z, k).normalized()
        if k2 > 0.25: grip2(p, d, up)
        else: hand_R(p, d, up, pole=Vector((-0.6, 0.9, -0.3)))
    if not (u >= 0.40 and ss(0.62, 1.0, u) > 0.25):
        k = ss(0.05, 0.62, u); arm_rest('L'); w0 = P['lowerarm02.L'].tail.copy()
        R.ik(*ARM['L'], w0.lerp(chest_pt(-0.03, 0.22, -0.13), k), Vector((0.7, 0.4, -0.9))); R.aim('wrist.L', Vector((-0.6, -0.8, 0.1)).lerp(Vector((0, -0.3, -1)), 1 - k)); fingers('L', 0.7); R.upd()
    look(lerp(16, 5, ss(0.35, 0.75, u)), lerp(-14, 0, ss(0.3, 0.7, u)))
def _reload(u, dz_look=1.0):
    """weapon back to the chest tipped up, magazine drops, left hand to the belt, new one in, slide forward, back out"""
    back = ss(0.0, 0.16, u)*(1 - ss(0.84, 1.0, u))
    p = chest_pt(*AIMP).lerp(chest_pt(0.07, 0.30, -0.03), back)
    d = aim_dir(-26*back, -16*back); up = (Z + Vector((0.45, 0, 0))*back).normalized()
    hand_R(p, d, up); G = frame(d, up)
    well = p + G @ Vector((-0.02, 0.012, -0.11))
    belt = hc() + Vector((0.17, -0.10, 0.10))
    if u < 0.12 or u > 0.93: hand_L(p + G @ Vector((0.012, 0.030, -0.016)), d, up)
    else:
        k = ss(0.12, 0.34, u) - ss(0.40, 0.62, u); hit = 0.03*bump(ss(0.60, 0.72, u))
        t = well.lerp(belt, k) + Vector((0, 0, -0.05*bump(ss(0.34, 0.64, u)) + hit))
        if u > 0.72: t = well.lerp(p + G @ Vector((0.0, 0.0, 0.10)), ss(0.72, 0.80, u)).lerp(p + G @ Vector((0.012, 0.030, -0.016)), ss(0.84, 0.95, u))
        hand_L(t, (Vector((-0.35, -0.75, 0.35)) if k < 0.5 else Vector((0.1, -0.5, -0.8))), curl=1.1, tip=0.0)
    look(5 + 15*back*dz_look, -4*back)
def g_reload(i, n): combat_stance(); _reload(i/(n - 1))

# ---- moving: legs from the shared gait, the weapon held level by the chest
AIMW = dict(DEF); AIMW.update(D=1.10, reach=0.30, beta=0.64, low=0.055, bob=0.008, sway=0.014, yaw=2.5, roll=2.0, lean=5, counter=1.9, land=-10, toe=38, lift=0.05, swingpitch=8, knee_out=0.08)
def up_aim(ph, G):
    pose_aim(); 
def up_ready(ph, G):
    pose_ready(0.5 + 0.5*math.sin(4*math.pi*ph))
def g_walk(i, n): gait(i/n, AIMW, up_aim)
READYW = dict(DEF); READYW.update(D=1.45, low=0.036, lean=4, yaw=3.5)
def g_rwalk(i, n): gait(i/n, READYW, up_ready)
def g_run(i, n):
    """the jog with the weapon in: right hand close to the ribs, muzzle down and ahead, left arm still pumps"""
    ph = i/n; run_pose(ph)
    c = math.cos(2*math.pi*(ph - 0.03))
    hand_R(chest_pt(0.13, 0.24 + 0.045*c, -0.19 + 0.012*c), aim_dir(38, 10), pole=Vector((-0.5, 0.9, -0.6)))
# the faster crouch (Grigor 2026-12-30), weapon in: the body of the captain's 'lowrun' (old-moves/src/moves11.py), both hands on it, muzzle down ahead
LOWRUN = dict(D=1.56, beta=0.50, reach=0.36, sx=0.105, low=0.235, bob=0.016, sway=0.018, yaw=5.0, roll=2.5, lean=29, counter=1.4, spitch=12,
              land=-6, toe=52, lift=0.13, over=0.03, swingpitch=24, knee_out=0.13, chest_up=-6)
def up_lowready(ph, G):
    grip2(chest_pt(0.04, 0.34, 0.02) + Vector((0, 0, 0.006*math.cos(4*math.pi*ph))), aim_dir(20)); head(nod=rad(-9))
def g_lowrun(i, n): gait(i/n, LOWRUN, up_lowready)
_cr = [None]*12
def base_snap(mv, fr):
    s.frame_set(int(math.floor(fr)) + rng[mv]['start'], subframe=fr - math.floor(fr)); d = R.snap(); return d
def low_base(mv, fr):
    """the captain's own baked kneel / crouch frame, arms free"""
    d = _kp[(mv, fr)]; R.setp(d)
def g_crouch(i, n):
    low_base('crouch', i*30/n); R.rot_world('spine03', Quaternion(X, rad(-9)).to_matrix())
    grip2(chest_pt(0.03, 0.42, -0.02), aim_dir(4)); look(2)
def kneel_base():
    low_base('kneel', 0.0); R.rot_world('spine04', Quaternion(X, rad(-3)).to_matrix())
def g_kneel(i, n):
    k = KICK[i]; kneel_base(); R.rot_world('spine03', Quaternion(X, rad(-3*k)).to_matrix()); pose_aim(k)
def g_kreload(i, n): kneel_base(); _reload(i/(n - 1))

# (name, frames, distance per loop, pose, fps)
GUN_MOVES = [('g_draw', 7, 0.0, g_draw, 16), ('g_ready', 4, 0.0, g_ready, 4), ('g_fire', 4, 0.0, g_fire, 16), ('g_reload', 9, 0.0, g_reload, 6.5),
             ('g_walk', 8, AIMW['D'], g_walk, 9), ('g_rwalk', 8, READYW['D'], g_rwalk, 9), ('g_run', 8, 2.364, g_run, 12),
             ('g_crouch', 8, 0.90, g_crouch, 9), ('g_lowrun', 8, 1.56, g_lowrun, 12), ('g_kneel', 4, 0.0, g_kneel, 16), ('g_kreload', 9, 0.0, g_kreload, 6.5)]
def key_all(f):
    for nm in R.KEY:
        P[nm].keyframe_insert('rotation_quaternion', frame=f)
        if nm == 'root': P[nm].keyframe_insert('location', frame=f)
if __name__ == '__main__' or True:
    ONLY = os.environ.get('ONLY')
    PLAN = json.loads(s.get('spr_plan', '{}')); FPS = json.loads(s.get('spr_fps', '{}')); RES = json.loads(s.get('spr_res', '{}'))
    for i in range(8): _kp[('crouch', i*30/8)] = base_snap('crouch', i*30/8)
    _kp[('kneel', 0.0)] = base_snap('kneel', 0.0)
    act0 = ao.animation_data.action
    _hid = [o for o in bpy.data.objects if o.type == 'MESH' and not o.hide_viewport]
    for o in _hid: o.hide_viewport = True            # posing only needs the bones (ten times faster)
    snaps = {}; HOLF = {}
    ao.animation_data.action = None
    reset(); reset(); combat_stance()       # the first edit after letting the action go still shows the old frame
    for name, n, dist, poser, fps in GUN_MOVES:
        if ONLY and name not in ONLY.split('+'): continue
        ps = []
        for i in range(n): poser(i, n); ps.append(R.snap())
        snaps[name] = ps
    ao.animation_data.action = act0; R.upd(); R.setp(next(iter(snaps.values()))[0])     # (same: the first edit is overwritten by the action)
    end = max(v['start'] + v['n'] for v in rng.values()) + 5
    for name, n, dist, poser, fps in GUN_MOVES:
        if name not in snaps: continue
        for i, ps in enumerate(snaps[name]): R.setp(ps); key_all(end + i)
        rng[name] = dict(start=end, n=n, fps=fps, dist=dist); PLAN[name] = [float(i) for i in range(n)]; FPS[name] = fps
        end += n + 5
        print('baked', name, rng[name], flush=True)
    for o in _hid: o.hide_viewport = False
    s['anim_ranges'] = json.dumps(rng); s['spr_plan'] = json.dumps(PLAN); s['spr_fps'] = json.dumps(FPS); s['spr_res'] = json.dumps(RES)
    s.frame_end = end
    bpy.ops.wm.save_as_mainfile(filepath=_out); print('saved', _out, flush=True)
