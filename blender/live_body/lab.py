# still pictures of whole looks, straight from the draping (before anything is hung on the skeleton)
# python lab.py out own,sand 25,-35       (needs FOLK = a copy of ../pixel_folk with ref/man_r12.blend and ref/woman.blend)
import sys, os
ME = os.path.dirname(os.path.abspath(__file__)); FOLK = os.environ.get('FOLK', '/home/user/rig/folk')
OUTD, NAMES, AZ = sys.argv[1], sys.argv[2].split(','), sys.argv[3] if len(sys.argv) > 3 else '25,-35'
os.environ['BASEB'] = 'man_r12.blend'
def setup():
    src = open(FOLK + '/lab.py').read(); a, b = src.split("cam = bpy.data.objects['cam']; cam.data.ortho_scale = 2.35")
    return a
sys.argv = ['lab.py', OUTD, 'x', AZ]; __file__ = FOLK + '/lab.py'
exec(setup()); exec(open(ME + '/wardrobe.py').read())
cam = bpy.data.objects['cam']; cam.data.ortho_scale = 2.35; s.render.resolution_x, s.render.resolution_y = 400, 560; s.cycles.samples = int(os.environ.get('SPP', '24')); s.cycles.max_bounces = 3
s.frame_set(F)
for r_ in (mrig, wrig): r_.animation_data.action = None
def person(gl=True):
    return start('m', 1.0, 'light', True, (.11, .08, .06), ('boot', 'sole', 'heel', 'tread', 'lace', 'ankstrap', 'ankbuckle', 'beard') + (('gloves',) if gl else ()), {'boot': (BOOTC,), 'sole': ((.10, .09, .08),), 'heel': ((.10, .09, .08),), 'bootshaft': (BOOTC,), 'lace': ((.66, .55, .38),), 'gloves': (GLOVE,)})
if __name__ == '__main__':
    for w in NAMES:
        for o in list(stat.objects): bpy.data.objects.remove(o)
        t0 = time.time(); s.frame_set(F); p = person()
        for k in LOOKS[w]: WARDROBE[k][1](p); print('PIECE', k, round(time.time() - t0, 1), flush=True)
        s.frame_set(F)
        for o in MEN + WOMEN: o.hide_render = True
        for o in bpy.data.objects:
            if o.name in stat.objects and o not in p.vis: o.hide_render = True
        mark(p)
        for az in AZL: place(az); s.render.filepath = os.path.join(OUTD, '%s_%d.png' % (w, int(az))); bpy.ops.render.render(write_still=True)
        print('DONE', w, round(time.time() - t0, 1), flush=True)
