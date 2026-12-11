import sys; sys.path.insert(0,'/home/user/kit')
from klib import *
reset(); mt = M('fig', '#5d6b78', .8, 0, 0)
# 1.8 m figure, standing, arms down
sph(.115, (0, 0, 1.68), mt, 1, 1.05, 1.15)
cyl(.05, .12, (0, 0, 1.53), mt)
sph(.2, (0, 0, 1.3), mt, 1.0, .6, 1.25)
sph(.18, (0, 0, 1.0), mt, .95, .6, 1.0)
for s in (-1, 1):
    cyl(.05, .62, (s * .23, 0, 1.12), mt, (0, s * 5, 0), 12)
    sph(.05, (s * .25, 0, .8), mt)
    cyl(.075, .85, (s * .1, 0, .45), mt, (0, s * 2, 0), 12)
    box(.1, .24, .07, (s * .1, -.03, .04), mt, bevel=.02)
setup((0, 0, .9), 2.4, 800, 1)
s = sc(); s.objects['GROUND'].hide_render = True
for o in s.objects:
    if o.type == 'LIGHT': o.hide_render = True
s.cycles.samples = 6; matmode('alb'); s.render.filepath = '/home/user/kit/out/fig.png'; bpy.ops.render.render(write_still=True)
import json; json.dump(dict(ppm=800 / 2.4, foot=proj((0, 0, 0))), open('/home/user/kit/out/fig.json', 'w'))
