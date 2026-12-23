# quick contact sheet of the weapon moves: python -I pv.py out.png kind "mv:frame:dir,..." [cols] [scale]
import sys, os, json, math
sys.path[:0] = ['/home/user/human-citizen/blender/pixel_weapons']
import bpy, gunlib, gunrig
from mathutils import Vector
from PIL import Image
out, kind, shots = sys.argv[1:4]; cols = int(sys.argv[4]) if len(sys.argv) > 4 else 6; RS = float(sys.argv[5]) if len(sys.argv) > 5 else 0.8
bpy.ops.wm.open_mainfile(filepath='/tmp/out/man_gun.blend'); s = bpy.context.scene
for c in bpy.data.collections:
    if c.name.startswith('L'): c.hide_render = False
    if c.name in ('G_ground', 'G_console'): c.hide_render = True
for o in bpy.data.objects:
    if o.name.endswith(('_briefs', '_tank')) or o.name == 'stripes' or o.name.startswith('torch'): o.hide_render = True
    if 'DressMask' in getattr(o, 'modifiers', {}): o.modifiers['DressMask'].show_render = True
    for m in getattr(o, 'modifiers', []):
        if m.type == 'SUBSURF': m.render_levels = min(m.render_levels, 1)
rng = json.loads(s['anim_ranges']); rig = bpy.data.objects['man_rig']
G = gunrig.Gun(rig, kind, idle_frame=rng['idle']['start'] + 6)
s.render.engine = 'CYCLES'; s.cycles.samples = 12; s.cycles.use_denoising = True; s.cycles.max_bounces = 2; s.render.film_transparent = True; s.render.use_freestyle = False
s.render.use_persistent_data = True
try: s.render.image_settings.media_type = 'IMAGE'
except Exception: pass
s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA'
cam = bpy.data.objects['cam']; cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.6; cam.data.sensor_fit = 'VERTICAL'; cam.data.shift_x = cam.data.shift_y = 0
s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = int(304*RS), int(416*RS), 100
E = math.radians(float(os.environ.get('ELEV', '35'))); ZC = 0.75/math.cos(math.radians(35))
ims = []
for sh in shots.split(','):
    mv, i, d = sh.split(':'); i = int(i); a = math.radians(float(d)*22.5)
    fwd = Vector((-math.sin(a)*math.cos(E), math.cos(a)*math.cos(E), -math.sin(E)))
    cam.location = Vector((0, 0, ZC)) - fwd*20; cam.rotation_euler = fwd.to_track_quat('-Z', 'Y').to_euler()
    pl = json.loads(s['spr_plan']).get(mv); f = rng[mv]['start'] + (pl[i] if pl else i*2.5)
    G.show(mv, i); s.frame_set(int(f)); s.render.filepath = f'/tmp/gun/o/_pv{os.getpid()}.png'; bpy.ops.render.render(write_still=True)
    ims.append(Image.open(s.render.filepath).copy())
w, h = ims[0].size; rows = -(-len(ims)//cols)
if os.environ.get('SEP'):
    for k, im in enumerate(ims): im.save('%s_%d.png' % (out, k))
    print('OK sep'); sys.exit(0)
W = Image.new('RGB', (w*cols, h*rows), (120, 112, 98))
for k, im in enumerate(ims): W.paste(im, (w*(k % cols), h*(k//cols)), im)
W.save(out); print('OK', out)
