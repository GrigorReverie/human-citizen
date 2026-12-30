# round 1 look: each design close up (Cycles, lit). python -I look_board.py out.png-prefix
import sys, os, math
sys.path.insert(0, '/home/user/human-citizen/blender/pixel_weapons')
import bpy, gunlib
from mathutils import Vector
gunlib.SPRITE = False
out = sys.argv[1]; kinds = sys.argv[2].split(',')
for kind in kinds:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    P = gunlib.build(kind)
    s.render.engine = 'CYCLES'; s.cycles.samples = 48; s.cycles.use_denoising = True; s.render.film_transparent = True
    s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.55, 0.62, 0.75, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.75
    def area(loc, e, size, col):
        l = bpy.data.lights.new('a', 'AREA'); l.energy = e; l.size = size; l.color = col; o = bpy.data.objects.new('a', l); s.collection.objects.link(o); o.location = loc
        o.rotation_euler = (Vector((0.05, 0, 0.03)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    area((-0.35, -0.7, 0.9), 16, 0.35, (1, 0.93, 0.82)); area((0.7, -0.4, 0.3), 4, 0.5, (0.75, 0.86, 1)); area((0.2, 0.8, 0.5), 6, 0.3, (1, 0.8, 0.6))
    c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; co = bpy.data.objects.new('c', c); s.collection.objects.link(co); s.camera = co
    for v, (d, sc, res) in {'close': (Vector((0.45, -1, 0.42)), 0.31, (960, 720)), 'side': (Vector((0, -1, 0)), 0.30, (900, 600))}.items():
        co.location = Vector((0.062, 0, 0.008)) + d.normalized()*2; co.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); c.ortho_scale = sc
        s.render.resolution_x, s.render.resolution_y = res; s.render.filepath = f'{out}/{kind}_{v}.png'; bpy.ops.render.render(write_still=True)
