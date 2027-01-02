# body part and kind of surface of every piece, as the game's clothes rules know them (CaptainCoat, sprite.gdshader)
PARTS = ['head', 'torso', 'hips', 'uarm.L', 'uarm.R', 'farm.L', 'farm.R', 'hand.L', 'hand.R', 'thigh.L', 'thigh.R', 'shin.L', 'shin.R', 'foot.L', 'foot.R']
def part_of(b):
    side = b[-2:] if b[-2:] in ('.L', '.R') else ''
    for k, v in (('head', 'head'), ('neck', 'head'), ('jaw', 'head'), ('spine01', 'torso'), ('spine02', 'torso'), ('spine03', 'torso'), ('clavicle', 'torso'), ('shoulder', 'torso'),
                 ('spine', 'hips'), ('pelvis', 'hips'), ('root', 'hips')):
        if b.startswith(k): return v
    for k, v in (('upperarm', 'uarm'), ('lowerarm', 'farm'), ('wrist', 'hand'), ('finger', 'hand'), ('upperleg', 'thigh'), ('lowerleg', 'shin'), ('foot', 'foot'), ('toe', 'foot')):
        if b.startswith(k): return v + side
    return 'torso'
def class_of(n):
    """1 skin, 2 hair, 3 shirt, 4 jacket, 5 trousers, 6 boots, 7 gear, 8 metal and small things, 9 gloves"""
    n = n.lower()
    for ks, c in ((('hair', 'beard'), 2), (('glove',), 9), (('sh',), 3), (('boot', 'sole', 'heel', 'tread', 'lace', 'ank', 'eyelet'), 6),
                  (('trs', 'trh', 'cg', 'knp'), 5), (('hst', 'hbelt', 'hchest', 'hpch', 'ruck', 'rk', 'rf', 'ssh', 'ls', 'hpch'), 7), (('hbuck', 'glint', 'hmg', 'slb', 'slg', 'sls', 'sulm', 'snap'), 8)):
        if any(k in n.replace('man_', '') if len(k) > 3 else n.replace('man_', '').startswith(k) for k in ks): return c
    return 1 if n in ('man', 'man_st') else 4
