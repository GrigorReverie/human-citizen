# Portraits for everyone in Halden, from the three faces on Grigor's interface sheet, dressed like the WEAR table in
# pixel/townsfolk.gd (headgear, neck, top, skin, hair). Change a line of FOLK when somebody's clothes change, then:
#   python3 folk.py ../../godot-game/game/pixel/ui/v3_faces_town.png [preview.png]
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from town4 import f, R, mask, hr, ruk, cloth, sc, edge_
rgb = lambda a: (np.clip(a, 0, 1) * 255).astype('uint8')
L3 = np.array([.3, .59, .11])
BG = np.array([.165, .19, .215])
C = dict(madder=(.52,.20,.15), indigo=(.20,.24,.34), oat=(.66,.57,.44), ochre=(.70,.49,.20), plum=(.34,.20,.25), teal=(.17,.34,.34),
 rust=(.58,.30,.16), dkrust=(.36,.18,.11), green=(.41,.43,.27), slate=(.33,.37,.40), sail=(.70,.64,.53), brick=(.47,.25,.19),
 ink=(.17,.18,.22), grey=(.36,.36,.38), brown=(.36,.25,.18))
SKIN = dict(deep=(.38,.255,.18), brown=(.50,.345,.255), medium=(.64,.465,.36), olive=(.61,.46,.335), light=(.71,.54,.44), fair=(.70,.52,.42))
HAIR = dict(auburn=(.42,.19,.09), redbrown=(.40,.22,.13), black=(.13,.11,.11), dark=(.21,.16,.13), grey=(.62,.60,.57), brown=(.30,.20,.14))
wh = mask([(1,18),(8,10),(20,8),(34,3),(50,0),(66,8),(75,18),(78,36),(74,36),(70,22),(60,18),(58,26),(47,37),(40,42),(36,34),(28,36),(28,52),(33,64),(24,58),(14,50),(4,40)], .7)
mbeard = mask([(33,40),(38,48),(46,54),(52,50),(60,43),(69,44),(70,60),(66,67),(50,67),(38,58),(33,50)], .7)
oh = mask([(11,36),(20,31),(28,27),(34,25),(36,34),(39,44),(48,52),(54,44),(66,44),(69,54),(69,64),(58,68),(44,64),(32,54),(28,46),(22,50),(14,48)], .7)
noise = np.random.default_rng(4).normal(0, 1, (R, R))

def dome(pts, soft):                                    # a soft bulge from an outline: how much each spot faces the light
    big = Image.new('L', (R*3, R*3)); ImageDraw.Draw(big).polygon([(x+R, y+R) for x, y in pts], fill=255)
    h = np.array(big.filter(ImageFilter.GaussianBlur(soft))).astype(float)[R:2*R, R:2*R] / 255
    gy, gx = np.gradient(h); return (gx * .55 + gy * .85) * soft
def line(pts, w=1.2):
    m = Image.new('L', (R*4, R*4)); ImageDraw.Draw(m).line([(x*4, y*4) for x, y in pts], fill=255, width=int(w*4), joint='curve')
    return np.array(m.resize((R, R), Image.LANCZOS)).astype(float) / 255
def bend(p0, p1, p2, n=14):
    t = np.linspace(0, 1, n)[:, None]; p0, p1, p2 = map(np.array, (p0, p1, p2))
    return [tuple(q) for q in (1-t)**2 * p0 + 2*t*(1-t) * p1 + t*t * p2]
def piece(a, pts, col, folds=(), soft=9, base=.86, rim=True, grain=.035, split=None):
    m = mask(pts, .35); s = base + dome(pts, soft) * 1.5
    for q in folds:
        l = line(q, 1.5); s = s - .34 * l + .17 * np.roll(np.roll(l, -2, 0), -1, 1)
    s = np.floor((s + noise * grain) * 9) / 9
    c = np.array(C[col] if isinstance(col, str) else col, float) * np.ones((R, R, 3))
    if split: c = np.where((np.arange(R)[None, :, None] - np.arange(R)[:, None, None] * .15) > split[0], np.array(C[split[1]]), c)
    s = np.clip(s, .3, 1.32)[..., None]
    p = c * s * (1 + (1 - s) * np.array([-.10, 0, .14]))  # shadows go a little cool
    if rim:
        hard = (m[..., 0] > .5); e = hard.copy()
        for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)): e &= np.roll(hard, d, ax)
        p = np.where((hard & ~e)[..., None], p * .38, p)
    return a * (1 - m) + p * m
def shade(a, pts, k, blur=2): return a * (1 - mask(pts, blur) * k)
def wipe(a, pts): m = mask(pts, .5); return a * (1 - m) + (BG + noise[..., None] * .006) * m
def recol(a, hm, col, gain):
    lum = (a @ L3)[..., None]; c = np.array(col); return a * (1 - hm) + np.clip(lum * gain * c / (c @ L3), 0, 1) * hm
def skin(a, hm, col):
    m = np.clip((a[..., 0] - a[..., 2] - .04) * 9, 0, 1)[..., None] * (1 - hm)
    return a * (1 - m) + a * np.minimum(np.array(col) / np.array([.66, .47, .38]), 1.18) * m
gog = np.clip(sum(mask(q, .3) for q in ([(43,4),(47,1),(57,1),(61,5),(60,12),(55,15),(47,14),(43,10)], [(61,3),(68,3),(74,9),(73,13),(66,12),(61,7)], [(59,4),(63,4),(63,7),(59,7)], [(44,9),(46,13),(26,42),(20,41),(28,27)])), 0, 1)
def goggles(a, dx=0, dy=0):
    r = lambda b: np.roll(np.roll(b, dx, 1), dy, 0); g = r(gog); return a * (1 - g) + r(f[1]) * g

def kerchief(a, b, col):
    lo = {'w': 0, 'm': 0, 'o': 5}[b]; fr = {'w': 74, 'm': 71, 'o': 67}[b]; bk = {'w': 18, 'm': 9, 'o': 10}[b]
    if b == 'w': a = wipe(a, [(0,8),(22,6),(24,30),(18,56),(0,56)]); a = wipe(a, [(40,-2),(84,-2),(84,30),(79,40),(76,20),(66,12)])
    if b == 'o': a = wipe(a, [(56,-2),(84,-2),(84,28),(68,28),(66,20)])
    if b == 'm': a = wipe(a, [(5,0),(20,0),(12,18),(10,50),(3,50)]); a = wipe(a, [(58,-2),(80,-2),(80,24),(71,24)])
    a = piece(a, [(bk+3,33),(bk-3,40),(bk-7,56),(bk+1,52),(bk+5,58),(bk+9,42)], col, [[(bk+4,38),(bk-1,52)]], 5, .75)
    edge = [(fr,17+lo),(58,15+lo),(46,19+lo),(34,27+lo),(24,36),(bk+4,39)]
    a = shade(a, [(x, y+4) for x, y in edge] + [(x, y-3) for x, y in edge[::-1]], .45, 1.2)
    a = piece(a, edge + [(bk,28),(bk+3,14),(bk+14,4),(40,0),(56,1),(fr-6,7)], col,
        [bend((bk+4,34),(30,14),(fr-6,10)), bend((bk+5,28),(26,8),(52,4)), bend((bk+6,37),(36,20),(fr-3,14+lo*.7))], 10)
    return piece(a, [(bk-1,31),(bk+6,30),(bk+8,37),(bk+2,41),(bk-2,37)], col, soft=4)
def hat(a, b, col, band):
    a = wipe(a, [(-1,-1),(85,-1),(85,14),(-1,14)])
    if b == 'o':
        a = wipe(a, [(66,14),(85,14),(85,34),(69,32)])
        a = piece(a, [(12,20),(38,20),(37,31),(28,33),(20,38),(13,42),(11,34)], HAIR['redbrown'], [bend((14+i*4,22),(12+i*4,30),(13+i*4,42-i*2)) for i in range(5)], 6, rim=False, grain=.09)
    if b == 'w': a = wipe(a, [(0,12),(20,12),(22,30),(16,50),(0,52)])
    a = shade(a, [(8,24),(80,22),(74,33),(40,36),(12,36)], .5, 2)
    a = piece(a, [(1,24),(12,18),(40,14),(66,13),(81,17),(83,21),(74,26),(46,30),(16,31),(4,29)], col, [bend((6,27),(44,31),(80,20))], 6, .86)
    a = piece(a, [(19,21),(20,8),(27,1),(38,2),(48,-1),(60,3),(65,18),(46,23),(28,24)], col, [bend((30,3),(42,8),(54,2))], 8, .95)
    return piece(a, [(19,17),(28,20),(46,19),(64,14),(65,18),(46,23.5),(28,24.5),(19,21.5)], band, soft=4, rim=False, base=.8)
def hood(a, b, col):
    if b == 'w': a = wipe(a, [(0,6),(22,4),(20,60),(0,60)]); a = wipe(a, [(56,-2),(84,-2),(84,40),(77,40),(75,16),(66,8)])
    if b == 'm': a = wipe(a, [(56,-2),(80,-2),(80,24),(72,24)])
    inner = [(72,15),(60,13),(49,17),(41,27),(37,40),(37,54),(43,64),(52,70)]
    a = shade(a, [(76,24),(60,21),(52,26),(47,40),(47,54),(52,66)] + inner[::-1], .55, 2)
    return piece(a, inner + [(46,76),(8,78),(4,60),(3,40),(6,20),(18,5),(36,-3),(54,-3),(68,3),(75,12)], col,
        [bend((66,5),(36,2),(30,40)), bend((30,40),(29,56),(38,72)), bend((14,20),(8,42),(16,68)), bend((40,2),(18,14),(18,44))], 11)
def bun(a):                                             # hair without the goggles
    a = wipe(a, [(42,-1),(84,-1),(84,17),(76,17),(66,8),(42,4)])
    return piece(a, [(22,36),(20,24),(24,12),(36,4),(50,2),(62,5),(71,12),(75,20),(66,16),(58,17),(50,24),(42,32),(34,30),(26,42)], (.19,.17,.18),
        [bend((20+i*2,34-i*3),(34+i*3,12+i),(58+i*3,8+i*2)) for i in range(5)] + [bend((22,38),(34,24),(54,18))], 9, .8, grain=.09)

def top(a, col, sleeve=None, puffy=False):
    a = piece(a, [(-3,68),(8,62),(22,58),(40,68),(56,73),(72,69),(80,73),(87,78),(87,88),(-3,88)], col, [bend((10,64),(14,74),(8,84)), [(56,73),(58,84)]], 9)
    if sleeve: a = piece(a, [(-3,67),(7,63),(13,70),(14,88),(-3,88)], sleeve, [bend((0,74),(6,73),(13,77))], 6)
    if puffy: a = piece(a, [(14,66),(24,62),(50,74),(74,72),(78,88),(14,88)], col, [bend((14,76),(44,86),(77,79))], 7)
    return a
def neck(a, kind, col, col2=None):
    if kind == 'scarf':
        a = piece(a, [(10,60),(20,54),(32,58),(46,67),(58,69),(70,66),(75,71),(71,79),(52,83),(28,79),(12,71)], col,
            [bend((12,63),(36,72),(72,70)), bend((13,68),(38,79),(70,75)), bend((20,57),(34,64),(52,70))], 7)
    elif kind == 'cape':
        a = piece(a, [(-3,72),(8,60),(22,54),(34,60),(48,69),(62,71),(74,69),(82,75),(87,82),(87,90),(-3,90)], col,
            [bend((22,58),(14,70),(4,84)), bend((32,62),(28,74),(22,86)), bend((46,70),(46,78),(42,86)), bend((66,73),(70,78),(72,86))], 10, split=(38, col2) if col2 else None)
        a = piece(a, [(14,56),(23,52),(36,59),(50,68),(68,67),(74,70),(70,74),(50,74),(32,66)], col, soft=5, split=(40, col2) if col2 else None)
    elif kind == 'collar':
        a = piece(a, [(10,51),(18,47),(26,50),(36,58),(48,67),(60,69),(71,65),(77,68),(75,79),(58,85),(30,81),(9,70)], col,
            [bend((13,54),(36,66),(74,70)), bend((30,58),(28,68),(30,78))], 7)
    return a
def person(b, head, hcol, nk, ncol, tcol, sk, ha, veil=None, gg=False, n2=None, sleeve=None, puffy=False, flip=False, dy=0):
    a = f[{'w': 1, 'm': 0, 'o': 2}[b]].copy()
    hm = {'w': wh, 'm': np.maximum(hr, mbeard), 'o': oh}[b]; g = {'w': .95, 'm': 1.15, 'o': .62}[b]
    keep = a.copy(); a = skin(a, hm, SKIN[sk]); hc = HAIR[ha]
    a = recol(a, hm, hc, g * (.45 + 2.2 * (np.array(hc) @ L3)))
    if b == 'w' and gg and not head: a = goggles(a)
    dn = 6 if head == 'hat' else 0
    if dn: a = np.roll(a, dn, 0); a[:dn] = BG
    a[:4, :5] = a[:4, -5:] = BG
    if head == 'bun': a = bun(a)
    a = top(a, tcol, sleeve, puffy)
    if veil:
        fold = cloth / cloth.max(); fold = fold.mean(2, keepdims=True); fold = fold / fold[sc[..., 0] > .5].mean()
        a = a * (1 - sc) + fold * np.array(C[veil]) * .95 * sc; a = np.clip(a - np.abs(edge_) * .35, 0, 1)
    if head == 'hood': a = neck(a, nk, ncol, n2); a = hood(a, b, hcol)
    else: a = neck(a, nk, ncol, n2)
    if head == 'kerchief': a = kerchief(a, b, hcol)
    if head == 'hat': a = hat(a, b, hcol, 'madder' if hcol == 'oat' else 'ink')
    if gg and head == 'kerchief': a = goggles(a, 0 if b == 'w' else -3, 2)
    return np.clip(a[:, ::-1] if flip else a, 0, 1)

nadia  = dict(b='w', head='kerchief', hcol='oat', veil='oat', nk='scarf', ncol='madder', tcol='teal', sk='brown', ha='dark')
halvar = dict(b='o', head='hat', hcol='brown', nk='collar', ncol='dkrust', tcol='indigo', sleeve='oat', puffy=True, sk='fair', ha='redbrown')
senna  = dict(b='w', head=None, hcol=None, gg=True, nk='collar', ncol='grey', tcol='rust', sleeve='sail', sk='medium', ha='auburn')
juno   = dict(b='w', head='kerchief', hcol='teal', gg=True, nk='scarf', ncol='oat', tcol='brick', sk='deep', ha='black')
rhea   = dict(b='w', head='hood', hcol='teal', veil='oat', nk='cape', ncol='ink', n2='teal', tcol='grey', sk='brown', ha='dark')
wenna  = dict(b='w', head='hat', hcol='oat', nk='collar', ncol='plum', tcol='plum', sleeve='ochre', puffy=True, sk='light', ha='redbrown')
petr   = dict(b='m', head='hood', hcol='green', nk='cape', ncol='green', n2='sail', tcol='sail', sk='olive', ha='dark')
ama    = dict(b='w', head='kerchief', hcol='brick', nk='cape', ncol='plum', tcol='ochre', sk='olive', ha='dark')
lio    = dict(b='o', head='kerchief', hcol='ink', nk='cape', ncol='madder', tcol='slate', sk='deep', ha='grey')
doran  = dict(b='m', head='kerchief', hcol='madder', gg=True, nk='scarf', ncol='oat', tcol='indigo', sk='brown', ha='dark')
teodor = dict(b='o', head='kerchief', hcol='ochre', nk='scarf', ncol='teal', tcol='plum', sk='medium', ha='dark')
saba   = dict(b='w', head='bun', hcol=None, nk='cape', ncol='indigo', tcol='brick', sk='medium', ha='black')
w = lambda d, **k: person(**{**d, **k})
FOLK = [  # id, picture, in the order of V3TalkWindow.TOWN_FACES
 ('juno', w(juno)), ('rhea', w(rhea)), ('ruk', ruk), ('marlo', w(lio)),
 ('nadia', w(nadia, flip=True)), ('halvar', w(halvar)), ('senna', w(senna)), ('wenna', w(wenna)), ('petr', w(petr, flip=True)),
 ('ama', w(ama, flip=True)), ('lio', w(lio, flip=True)), ('doran', w(doran)), ('teodor', w(teodor)), ('saba', w(saba, flip=True)),
 ('bex', w(saba)), ('oren', w(petr)), ('cass', w(rhea, flip=True)), ('ivo', w(teodor, flip=True)), ('tamsin', w(ama)),
 ('gus', w(halvar, flip=True)), ('yara', w(nadia)), ('kofi', w(doran, flip=True)), ('ansel', w(petr, sk='brown', ha='brown')),
 ('miri', w(senna, flip=True)), ('toby', w(halvar, b='m')), ('lena', w(wenna, flip=True)),
 ('niko', w(doran, sk='light', ha='redbrown')),
 ('brann', w(halvar, sk='deep', ha='grey')), ('vella', w(saba, sk='light', ha='auburn')), ('dax', w(teodor, b='m', sk='light', ha='brown')),
 ('runa', w(nadia, sk='deep', ha='black', flip=True)), ('emil', w(petr, sk='fair', ha='redbrown')), ('suri', w(ama, sk='deep', ha='grey')),
 ('jory', w(lio, sk='olive', ha='grey')),
 ('kesh', person('w', None, None, 'collar', 'dkrust', 'ochre', 'medium', 'brown', gg=True, sleeve='ochre')),
 # the people jobs call on (JobBook.CAST), dressed like the look each of them wears
 ('isko', w(doran, sk='light', ha='brown', flip=True)), ('edda', w(ama, sk='fair', ha='redbrown')), ('bram', w(lio, sk='fair', ha='grey', flip=True)),
 ('liv', w(nadia, sk='light', ha='auburn')), ('tove', w(halvar, b='m', sk='brown', ha='black', flip=True)), ('maren', w(wenna, sk='deep', ha='black')),
 ('cato', w(petr, b='o', sk='deep', ha='grey')), ('reva', w(senna, sk='deep', ha='black')), ('dita', w(juno, sk='light', ha='auburn', flip=True)),
 ('hild', w(rhea, sk='fair', ha='grey')), ('pim', w(teodor, b='m', sk='olive', ha='black', flip=True)), ('zora', w(saba, sk='deep', ha='grey', flip=True))]
COLS = 8
if __name__ == '__main__':
    P = Image.new('RGB', (R * COLS, R * ((len(FOLK) + COLS - 1) // COLS)))
    for i, (_, a) in enumerate(FOLK): P.paste(Image.fromarray(rgb(a)), (i % COLS * R, i // COLS * R))
    P = P.quantize(256, dither=Image.Dither.NONE)
    P.save(sys.argv[1], optimize=True)
    print([n for n, _ in FOLK], P.size)
    if len(sys.argv) > 2: P.convert('RGB').resize((P.width * 2, P.height * 2), 0).save(sys.argv[2])
