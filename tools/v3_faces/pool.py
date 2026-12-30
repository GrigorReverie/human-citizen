# Spare portraits for people of generated places: two for every outfit of the wardrobe (pixel/folk_looks.gd), in the order
# a1 a1 a2 a2 a3 a3 a4 a4 b1 b1 b4 b4 c1 c1 c2 c2 c3 c3 c4 c4 d1 d1 d2 d2 (V3TalkWindow.POOL_LOOKS)
#   python3 pool.py ../../godot-game/game/pixel/ui/v3_faces_pool.png [preview.png]
import sys
from folk import *  # noqa: F401,F403
POOL = [
 w(doran, sk='fair', ha='brown'), w(doran, b='o', gg=False, sk='olive', ha='grey', flip=True),
 w(ama, sk='light', ha='auburn'), w(ama, sk='brown', ha='black', flip=True),
 w(lio, b='m', sk='medium', ha='dark'), w(lio, sk='fair', ha='redbrown', flip=True),
 w(nadia, veil=None, sk='light', ha='brown'), w(nadia, veil=None, sk='olive', ha='grey', flip=True),
 w(halvar, sk='olive', ha='grey'), w(halvar, b='m', sk='brown', ha='black', flip=True),
 w(wenna, sk='deep', ha='black'), w(wenna, sk='olive', ha='grey', flip=True),
 w(petr, b='o', sk='light', ha='grey'), w(petr, sk='deep', ha='black', flip=True),
 w(senna, gg=False, head='bun', sk='fair', ha='grey'), w(senna, sk='deep', ha='black', flip=True),
 w(juno, gg=False, sk='fair', ha='redbrown'), w(juno, gg=False, sk='olive', ha='grey', flip=True),
 w(rhea, veil=None, sk='medium', ha='auburn'), w(rhea, veil=None, sk='deep', ha='grey', flip=True),
 w(teodor, sk='fair', ha='grey'), w(teodor, b='m', sk='deep', ha='black', flip=True),
 w(saba, sk='olive', ha='grey'), w(saba, sk='brown', ha='dark', head='kerchief', hcol='indigo', flip=True)]
P = Image.new('RGB', (R * 8, R * 3))
for i, a in enumerate(POOL): P.paste(Image.fromarray(rgb(a)), (i % 8 * R, i // 8 * R))
P = P.quantize(256, dither=Image.Dither.NONE); P.save(sys.argv[1], optimize=True)
if len(sys.argv) > 2: P.convert('RGB').resize((P.width * 2, P.height * 2), 0).save(sys.argv[2])
