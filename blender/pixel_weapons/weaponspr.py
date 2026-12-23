# Sprite passes of the weapon moves (g_*) and of the holster layer (h_<move>) for one look.
#   python -I weaponspr.py <look> <weapon kind> <outdir> <g:moves+...,h:moves+...> <part> <parts> [spp]
# look = captain | suit | armour | hazmat (+ _top / _helm) | crew_<name>
# g = the whole person with the weapon in hand; h = only the holster with the weapon in it, cut by the body in front of
# it: a small layer the game lays over any of the person's normal moves, so nothing else has to be drawn again.
# b = the look's plain moves with no weapon at all (for a look whose own sheets need drawing again).
# The ink lines are not drawn here: weapon_pack.py makes them from the depth pass (same look as Freestyle, 5x faster).
# Frames are shared out over <parts> processes; each frame is posed once and drawn from its eight sides (fast).
import sys, os, json, math, time
HERE = '/home/user/human-citizen/blender/pixel_weapons'
sys.path[:0] = [HERE]
LOOK, KIND, OUT, WORK, PART, PARTS = sys.argv[1:7]; PART = int(PART); PARTS = int(PARTS)
WORK = [(w[0], w[2:].split('+')) for w in WORK.split(',')]
SPP = int(sys.argv[7]) if len(sys.argv) > 7 else 8
BL = '/tmp/out/man_gun.blend'
os.makedirs(OUT, exist_ok=True)
import bpy
from mathutils import Vector, Matrix
CS = 1.0; BULK = 0.0; TONE = 'brown'
if LOOK == 'captain':
    bpy.ops.wm.open_mainfile(filepath='/tmp/out/man_gun_p.blend'); rig = bpy.data.objects['man_rig']
elif LOOK.startswith('crew_'):
    NAME = LOOK[5:].capitalize(); CS = 0.7
    os.environ['CREW_DEFS_ONLY'] = '1'; sys.argv = ['x', '--', '/tmp/crew2/unused']
    src = open('/tmp/crew2/crewspr.py').read(); src = src[:src.index('# ---------------- spr.py')]
    look2 = open('/tmp/crew2/crew_look2.py').read().replace('/tmp/out/man_r8.blend', BL); open('/tmp/gun/crew_look2_gun.py', 'w').write(look2)
    sys.argv = ['x', '--', OUT, NAME, '0', 'idle', '16']
    exec(src.replace('/tmp/crew2/crew_look2.py', '/tmp/gun/crew_look2_gun.py'))
    for n in ('hol',):
        if n in bpy.data.objects: bpy.data.objects[n].hide_render = True          # Rook's stand-in holster
    BULK = {'Sefu': 0.035, 'Rook': 0.01}.get(NAME, 0.0); TONE = 'coyote' if NAME in ('Rook', 'Kaia') else 'black' if NAME in ('Ines', 'Sefu') else 'brown'
else:
    outfit = {'armour': 'suit2'}.get(LOOK, LOOK.replace('armour', 'suit2'))
    sys.argv = ['x', '--', BL, OUT, outfit, '0', 'idle', '16']
    src = open('/tmp/outfit/outspr.py').read(); exec(src[:src.index('# ---------------- spr.py')])
    BULK = 0.0 if LOOK.endswith('_helm') or LOOK.endswith('_top') else {'suit': 0.035, 'armour': 0.04, 'hazmat': 0.065}[LOOK]
    TONE = 'black' if LOOK.startswith('armour') else 'coyote' if LOOK.startswith('hazmat') else 'brown'
    # the hazmat hood's clear film is not drawn in the game, so its brow lamp would hang in the air in front of him
    for n in ('lamp', 'lamp_body'):
        if LOOK.startswith('hazmat') and n in bpy.data.objects: bpy.data.objects[n].hide_render = True
    # the plates, stripes and labels cut from the suit were left standing in the air (they hung round the helmet when he
    # knelt): fixed to the chest in the pose they were cut in
    s.frame_set(json.loads(s['anim_ranges'])['idle']['start'] + 6); bpy.context.view_layer.update()
    for o in [o for o in bpy.data.objects if o.type in ('MESH', 'CURVE') and o.parent is None and not o.hide_render and not any(m.type == 'ARMATURE' for m in o.modifiers)]:
        if any(c.name in ('G_ground', 'G_console') for c in o.users_collection) or o.name in ('ground', 'floor', 'plane'): continue
        z = sum((o.matrix_world @ Vector(c)).z for c in o.bound_box)/8
        bone = 'head' if z > 1.58 else 'spine02' if z > 1.12 else 'spine03'
        mw = o.matrix_world.copy(); o.parent = rig; o.parent_type = 'BONE'; o.parent_bone = bone; bpy.context.view_layer.update(); o.matrix_world = mw
        print('FIXED TO', bone, o.name, round(z, 2))
import gunrig
s = bpy.context.scene
rng = json.loads(s['anim_ranges']); PLAN = {'idle': [6 + 5*(1 - math.cos(2*math.pi*i/12)) for i in range(7)], 'walk': [i*2.5 for i in range(12)], 'run': [i*2.5 for i in range(8)],
    'jump': [7 + i*1.25 for i in range(22)], 'press': [i*35/21 for i in range(22)],
    'kneelin': [i*11/7 for i in range(8)], 'kneel': [i*2.5 for i in range(5)], 'crouch': [i*2.5 for i in range(12)]}
PLAN.update(json.loads(s.get('spr_plan', '{}'))); FPSM = json.loads(s.get('spr_fps', '{}')); RESM = json.loads(s.get('spr_res', '{}'))
FPSM = {k: v for k, v in FPSM.items()}
gunrig.HOL_AT = gunrig.HOL_AT + Vector((-BULK, 0, 0))
G = gunrig.Gun(rig, KIND, TONE, idle_frame=rng['idle']['start'] + 6)
mine = set(G.objs(G.h) + G.objs(G.t) + G.hol)
for c in bpy.data.collections:
    if c.name.startswith('L'): c.hide_render = False
    if c.name in ('G_ground', 'G_console'): c.hide_render = True
for o in bpy.data.objects:
    if o.name.endswith(('_briefs', '_tank')) or o.name == 'stripes' or o.name.startswith('torch'): o.hide_render = True
    if 'DressMask' in getattr(o, 'modifiers', {}): o.modifiers['DressMask'].show_render = True
def layer_only():
    for o in bpy.data.objects:
        if o.type in ('MESH', 'CURVE') and o not in mine: o.is_holdout = True
s.render.engine = 'CYCLES'; s.cycles.samples = SPP; s.cycles.use_denoising = False; s.cycles.max_bounces = 0; s.cycles.use_adaptive_sampling = False; [setattr(o, 'hide_render', True) for o in bpy.data.objects if o.type == 'LIGHT']; s.render.film_transparent = True
s.render.use_persistent_data = True; s.render.threads_mode = 'FIXED'; s.render.threads = max(1, 4//PARTS) if PARTS < 4 else 1
vl = s.view_layers[0]
vl.use_pass_combined = True; vl.use_pass_diffuse_color = True; vl.use_pass_normal = True; vl.use_pass_position = True; vl.use_pass_ambient_occlusion = True; vl.use_pass_z = False
s.world.light_settings.distance = 0.12
s.render.use_freestyle = False
st = s.render.image_settings
try: st.media_type = 'MULTI_LAYER_IMAGE'
except Exception: pass
st.file_format = 'OPEN_EXR_MULTILAYER'; st.color_depth = '32'; st.exr_codec = 'ZIP'
cam = bpy.data.objects['cam']; cam.data.type = 'ORTHO'; cam.data.sensor_fit = 'VERTICAL'; cam.data.shift_x = cam.data.shift_y = 0
E = math.radians(35); ZC = 0.75/math.cos(E); info = {}; muz = {}
def place(az):
    a = math.radians(az); fwd = Vector((-math.sin(a)*math.cos(E), math.cos(a)*math.cos(E), -math.sin(E)))
    cam.location = Vector((0, 0, ZC)) - fwd*20; cam.rotation_euler = fwd.to_track_quat('-Z', 'Y').to_euler()
    bpy.context.view_layer.update(); m = cam.matrix_world.to_3x3()
    return dict(R=list(m.col[0]), U=list(m.col[1]), D=list(m.col[2]), T=list(cam.location))
PRE = dict(g='', h='h_', b='b_')
res_out = {(PRE[md] + m): [int(v[0]*CS), int(v[1]*CS)] for md in 'ghb' for m, v in RESM.items()}
FPSM = {**dict(idle=8, walk=12, run=12, kneelin=16, kneel=5, crouch=12, jump=12, press=12), **FPSM}
fps_out = {(PRE[md] + m): v for md in 'ghb' for m, v in FPSM.items()}
VIEWS = []
def setup_views():
    # the eight sides in one render call: the scene is worked out once for all of them
    s.render.use_multiview = True; s.render.views_format = 'MULTIVIEW'; st.views_format = 'INDIVIDUAL'
    for v in s.render.views: v.use = False
    for d in range(0, 16, 2):
        info[str(d)] = place(d*22.5)
        c = bpy.data.objects.new('dcam_%02d' % d, cam.data); s.collection.objects.link(c); c.matrix_world = cam.matrix_world.copy()
        v = s.render.views.new('d%02d' % d); v.camera_suffix = '_%02d' % d; v.file_suffix = '_%02d' % d; v.use = True
    s.camera = bpy.data.objects['dcam_00']
setup_views()
k = -1
for MODE, MOVES in WORK:
    if MODE == 'h': layer_only()
    for mv, i, t in [(mv, i, t) for mv in MOVES for i, t in enumerate(PLAN[mv])]:
        k += 1
        if k % PARTS != PART: continue
        w, h = RESM.get(mv, [304, 416]); s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = int(w*CS), int(h*CS), 100; cam.data.ortho_scale = 2.6*h/416
        G.show(mv, i); f = rng[mv]['start'] + t; s.frame_set(int(math.floor(f)), subframe=f - math.floor(f)); bpy.context.view_layer.update()
        for o in G.hol: o.hide_render = False
        if MODE == 'b':
            for o in mine: o.hide_render = True
        if MODE == 'g':
            p = G.muzzle(); q = G.h['root'].matrix_world.to_3x3() @ Vector((1, 0, 0)); q.normalize()
            muz['%s:%d' % (mv, i)] = [round(-p.x, 3), round(-p.y, 3), round(p.z + 0.024, 3), round(-q.x, 2), round(-q.y, 2), round(q.z, 2)]      # his right, ahead, up + the barrel's direction
        t0 = time.time()
        pre = os.path.join(OUT, '%s%s_' % (PRE[MODE], mv)); todo = [d for d in range(0, 16, 2) if not os.path.exists(pre + '%02d_%02d.exr' % (d, i))]
        if todo:
            tmp = os.path.join(OUT, 'tmp_%d' % PART); s.render.filepath = tmp; bpy.ops.render.render(write_still=True)
            for d in range(0, 16, 2): os.replace('%s_%02d.exr' % (tmp, d), pre + '%02d_%02d.exr' % (d, i))
        print('RENDERED', MODE, mv, i, round(time.time() - t0, 1), flush=True)
json.dump(dict(cams=info, ortho=2.6, res=[int(304*CS), int(416*CS)], zc=ZC, fps=fps_out, res_by_move=res_out), open(os.path.join(OUT, 'spr_info_%d.json' % PART), 'w'))
if muz: json.dump(muz, open(os.path.join(OUT, 'muzzle_%d.json' % PART), 'w'))
print('SPR DONE', flush=True)
