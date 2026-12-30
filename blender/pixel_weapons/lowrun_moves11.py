# Round 11 (Version 3, Grigor 2026-12-30: "I want the faster crouch to have it own pose and animation too"): the low run.
# Bent well over, knees deep, head up and looking ahead, quick soft steps, one hand held low in front to feel the way and
# the other elbow swinging behind. Adds 'lowrun' to man_r10.blend.
# python3 -I -c "import sys; sys.argv=['x','--','/tmp/out/man_r10.blend','/tmp/out/man_r11.blend']; exec(open('/tmp/mv/moves11.py').read())"
_m10 = open('/tmp/mv/moves10.py').read()
_cut = '_s = [x for x in SLOPE_MOVES]'
_end = "if globals().get('JUST')"
LOWRUN = dict(D=1.56, beta=0.50, reach=0.36, sx=0.105, low=0.235, bob=0.016, sway=0.018, yaw=8.0, roll=2.5, lean=31, counter=1.7, spitch=15,
              land=-6, toe=52, lift=0.13, over=0.03, swingpitch=24, knee_out=0.13, chest_up=-6)
def up_lowrun(ph, G):
    c = math.cos(2*math.pi*(ph + 0.46)); cr = math.cos(2*math.pi*(ph - 0.04))
    arm('L', flex=44 + 13*c, elbow=62 + 10*c, abd=8, inward=20, curl=0.55, drop=2)        # the hand that feels the way
    arm('R', flex=2 + 27*cr, elbow=74 + 14*cr, abd=9, inward=12, curl=0.85, drop=2)        # the driving elbow
    head(nod=rad(-9 + 1.5*math.cos(4*math.pi*ph)))
def lowrun(i, n): gait(i/n, LOWRUN, up_lowrun)
exec(_m10[_m10.index('import sys, os, json, math'):_m10.index(_cut)])
MOVES = [('lowrun', 24, LOWRUN['D'], lowrun, loop(8)(24), 12, [336, 416])]
exec(_m10[_m10.index(_end):])
