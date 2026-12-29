# Portraits for everyone else in Halden, from the same three faces on Grigor's interface sheet, in the colours each
# person wears in pixel/townsfolk.gd (LOOKS). Run again when their clothes change:
#   python3 folk.py ../../godot-game/game/pixel/ui/v3_faces_town.png [preview.png]
import sys
import numpy as np
from PIL import Image
from town4 import f, R, mask, tint, suit, COLL, shift, cm, sc, cloth, edge_, hr, hair, r as rhea_head, juno, rhea, ruk, marlo
rgb = lambda a: (np.clip(a, 0, 1) * 255).astype('uint8')
L3 = np.array([.3, .59, .11])
capm = mask([(11,34),(11,22),(16,12),(24,4),(36,1),(48,3),(57,11),(70,13),(77,18),(75,24),(67,24),(60,21),(48,24),(38,24),(28,28),(20,32),(13,36)], .5)
beard = mask([(35,42),(45,50),(52,48),(62,44),(70,47),(72,56),(70,66),(62,71),(48,68),(38,60),(32,44)], 1)
oldhair = mask([(11,34),(20,31),(28,27),(34,25),(36,34),(40,44),(48,50),(54,48),(66,47),(70,54),(68,64),(58,70),(44,62),(32,52),(28,44),(22,50),(14,48)], 1)
coll = mask(COLL, .6)
# skin tone and hair of LOOKS, then jacket
LOOKS = [((.55,.40,.31),(.12,.09,.07),(.40,.42,.30)), ((.72,.55,.44),(.36,.24,.14),(.45,.44,.42)), ((.36,.24,.17),(.07,.06,.06),(.58,.30,.16)),
 ((.80,.63,.52),(.62,.50,.32),(.22,.28,.40)), ((.46,.32,.23),(.13,.10,.08),(.66,.58,.42)), ((.66,.48,.37),(.55,.53,.50),(.50,.18,.15)),
 ((.50,.35,.26),(.30,.19,.11),(.30,.31,.30)), ((.78,.60,.50),(.66,.64,.60),(.55,.42,.28)), ((.40,.27,.19),(.08,.07,.06),(.72,.68,.58)),
 ((.60,.44,.34),(.45,.22,.10),(.25,.38,.36))]
def skin(a, hm, col):
    r_, b_ = a[..., 0], a[..., 2]
    m = np.clip((r_ - b_ - .04) * 9, 0, 1)[..., None] * (1 - hm) * (1 - coll)
    k = np.minimum(np.array(col) / np.array([.66, .47, .38]), 1.1)
    return a * (1 - m) + a * k * m
def paint(a, hm, col):
    lum = (a @ L3)[..., None]
    c = np.array(col); c = c / max(c.max(), .01)
    g = .55 + 1.5 * max(col)
    return a * (1 - hm) + np.clip(lum * g * (c * .8 + .2) * 1.25, 0, 1) * hm
def person(base, look, cap=None, scarf=None, flip=False):
    sk, ha, ja = LOOKS[look]
    if base == 'w':
        a = f[1].copy(); hm = hair
        if cap or look % 2 == 0:                       # no goggles: the Watch head without them
            a = rhea_head.copy() if cap else a
    elif base == 'm':
        a = f[0].copy(); hm = np.maximum(hr, beard)
    else:
        a = f[2].copy(); hm = oldhair
    a = skin(a, np.maximum(hm, capm if base == 'o' else 0), sk)
    a = paint(a, hm, ha)
    if base == 'o':
        a = tint(a, capm, cap or (.7,.66,.55), 1.0)
    elif cap:
        c = tint(f[2], np.ones((R, R, 1)), cap, 1.0)
        a = a * (1 - shift(cm, 1, 1)) + shift(c, 1, 1) * shift(cm, 1, 1)
    if scarf:
        L = cloth / cloth.max()
        a = a * (1 - sc) + L.mean(2, keepdims=True) * 1.9 * np.array(scarf) * sc
        a = np.clip(a - np.abs(edge_) * .35, 0, 1)
    j = np.array(ja); a = suit(a, COLL, tuple(j / j.max() * .9), .55 + .75 * float(j.max()), tuple(np.clip(j * .6 + .2, 0, 1)))
    return a[:, ::-1] if flip else a
FOLK = [  # id, picture, in the order of V3TalkWindow.TOWN_FACES after the first four
 ('nadia', person('w', 0, scarf=(.62,.58,.42), flip=True)), ('halvar', person('o', 1, cap=(.55,.62,.70))), ('senna', person('w', 2, cap=(.95,.60,.30))),
 ('wenna', person('w', 5)), ('petr', person('m', 6, flip=True)), ('ama', person('w', 7, cap=(.80,.66,.45), flip=True)),
 ('lio', person('o', 8, cap=(.85,.80,.66), flip=True)), ('doran', person('m', 9)), ('teodor', person('o', 3, cap=(.42,.55,.80))),
 ('saba', person('w', 7, flip=True)), ('bex', person('w', 5, cap=(.75,.40,.36), flip=True)), ('oren', person('m', 8, scarf=(.62,.60,.52))),
 ('cass', person('w', 1, cap=(.70,.72,.56))), ('ivo', person('o', 1, cap=(.60,.60,.62), flip=True)), ('tamsin', person('w', 3, flip=True)),
 ('gus', person('o', 0, cap=(.62,.64,.46))), ('yara', person('w', 7, scarf=(.70,.52,.36))), ('kofi', person('m', 9, flip=True)),
 ('ansel', person('m', 4)), ('miri', person('w', 9)), ('toby', person('m', 0, flip=True)), ('lena', person('w', 3, cap=(.42,.55,.70))),
 ('niko', person('m', 6, scarf=(.70,.60,.44)))]
COLS = 8
if __name__ == '__main__':
    alls = [juno, rhea, ruk, marlo] + [a for _, a in FOLK]
    P = Image.new('RGB', (R * COLS, R * ((len(alls) + COLS - 1) // COLS)))
    for i, a in enumerate(alls):
        P.paste(Image.fromarray(rgb(a)), (i % COLS * R, i // COLS * R))
    P = P.quantize(256, dither=Image.Dither.NONE)
    P.save(sys.argv[1], optimize=True)
    print([n for n, _ in FOLK], P.size)
    if len(sys.argv) > 2:
        P.convert('RGB').resize((P.width * 2, P.height * 2), 0).save(sys.argv[2])
