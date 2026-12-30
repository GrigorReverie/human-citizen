import os
LIGHT = os.environ.get('LIGHT', 'dusk')
def arm(k, out=0, fwd=0, ein=0, efwd=0, tw=0):
    q = 1 if k == 'L' else -1
    return [('upperarm01.' + k, X, fwd), ('upperarm01.' + k, Z, out * q), ('upperarm01.' + k, Y, tw * q), ('lowerarm01.' + k, X, efwd), ('lowerarm01.' + k, Z, -ein * q)]
def head(turn=0, tip=0, tilt=0): return [('neck02', Y, turn * .4), ('head', Y, turn * .6), ('head', X, tip), ('head', Z, tilt)]
def legs(o=6): return [('upperleg01.L', Z, o), ('upperleg01.R', Z, -o)]
LEGS = legs(0)
POSE = {
 'Captain': (-14, arm('R', 30, -8, 62, 10) + arm('L', 9, 4, 0, 14) + head(10, -5)),
 'Kaia': (-30, arm('R', 6, 18, 28, 95) + arm('L', 6, 18, 28, 95) + head(-18, -3)),
 'Rook': (30, arm('R', 12, 8, 40, 95) + arm('L', 10, 0, 5, 18) + head(12, 0)),
 'Sefu': (-24, arm('R', 6, 6, 10, 12) + arm('L', 10, 14, 20, 120) + head(10, -3)),
 'Odile': (26, arm('R', 34, -8, 72, 10) + arm('L', 34, -8, 72, 10) + head(-12, -2)),
 'Mira': (-34, arm('R', 8, 0, 10, 20) + arm('L', 34, -8, 72, 10) + head(14, -4)),
 'Ines': (32, arm('R', 10, 0, 10, 20) + arm('L', 10, 0, 10, 20) + head(-16, -4)),
 'Tomas': (22, arm('R', 12, 6, 30, 60) + arm('L', 12, 6, 30, 60) + head(-10, 0)),
}
if LIGHT != 'dusk':
    for l in [o for o in bpy.data.objects if o.type == 'LIGHT' and o.name in ('rimR', 'rimL', 'key')]: l.hide_render = True
if LIGHT == 'night':
    bg.inputs[0].default_value = (0.16, 0.26, 0.46, 1); bg.inputs[1].default_value = 0.6
    L_ = (sun('nr', (-0.6, -0.8, -0.5), (0.45, 0.72, 1.0), 16.0, 2), sun('nl', (0.8, -0.6, -0.4), (0.40, 0.66, 1.0), 11.0, 2), sun('fire', (-0.25, 0.85, 0.42), (1.0, 0.56, 0.28), 1.7, 14))
elif LIGHT == 'storm':
    bg.inputs[0].default_value = (0.62, 0.42, 0.30, 1); bg.inputs[1].default_value = 0.35
    L_ = (sun('nr', (-0.9, -0.35, -0.3), (1.0, 0.66, 0.36), 15.0, 6), sun('k', (0.7, 0.6, -0.5), (1.0, 0.84, 0.74), 1.6, 25))
else: L_ = ()
for l in L_: l.parent = piv
if LIGHT == 'dusk':
    bpy.data.objects['key'].data.energy = 2.3
    bpy.data.objects['key'].rotation_euler = Vector((-0.6, 0.7, -0.5)).to_track_quat('-Z', 'Y').to_euler()
