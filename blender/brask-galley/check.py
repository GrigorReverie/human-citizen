import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.open_mainfile(filepath=a[0])
sc = bpy.context.scene
for o in sc.objects:
    if "ghost" in o.name or not o.visible_camera: o.hide_render = True
sc.render.engine = 'CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples = int(a[5]) if len(a)>5 else 6; sc.cycles.use_denoising=False; sc.cycles.max_bounces=2
bg = sc.world.node_tree.nodes['Background']; bg.inputs[1].default_value = 1.2
for o in sc.objects:
    if o.type=='LIGHT' and o.data.type=='AREA': o.data.energy *= 1.0
sc.render.film_transparent = False; sc.render.use_freestyle = False
sc.render.resolution_x, sc.render.resolution_y = int(a[2]), int(a[3])
for m in bpy.data.materials:
    if m.node_tree:
        p = m.node_tree.nodes.get("Principled BSDF") or m.node_tree.nodes.get("BSDF")
        if p:
            v = p.inputs["Base Color"].default_value
            if p.inputs["Base Color"].is_linked and m.name.split('.')[0] in ('panel','olive','frame','frame_dk','steel','leather','bluegrey'):
                pass
            m.diffuse_color = tuple(v)
cam = sc.camera
if len(a) > 4 and a[4] == 'top':
    cam.location = Vector((-7, 1.2, 60)); cam.rotation_euler = (0, 0, 0); cam.data.ortho_scale = 17
if len(a) > 4 and a[4].startswith('zoom'):
    _, x, y, z, s = a[4].split(':'); d = Vector((-math.cos(math.radians(35))*math.cos(math.radians(45)), -math.cos(math.radians(35))*math.sin(math.radians(45)), math.sin(math.radians(35))))
    cam.location = Vector((float(x), float(y), float(z))) + d * 100; cam.data.ortho_scale = float(s)
st = sc.render.image_settings; st.file_format = 'PNG'; st.color_mode='RGB'; st.color_depth='8'
try: st.media_type='IMAGE'
except Exception: pass
sc.render.filepath = a[1]; bpy.ops.render.render(write_still=True)
