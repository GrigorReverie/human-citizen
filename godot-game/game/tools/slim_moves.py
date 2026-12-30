#!/usr/bin/env python3
"""Makes people's move sheets take less than half the room (12-29), with no difference to see at game zoom.
python3 tools/slim_moves.py <folder under people/captain, or .> <move+move+...|all>      then run the Godot import
  _c  alpha in 7 steps instead of 256 (the shader cuts at half), lossy 0.7 instead of 0.8
  _n  half size each way where it still matches _c, the empty part filled from the nearest body pixel (no dark rims),
      lossy 0.9 instead of lossless
      in water and mud (HEIGHT) it stays lossless in steps of 4, since the water line on the body is cut by its blue
  _p  body angle and height in steps of 4 (5.6 degrees, 3 cm); part and class numbers untouched
A sheet that was done already is skipped, so it can be run again after new moves are added."""
import os, re, sys
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'people', 'captain')


HEIGHT = ['wade', 'mud', 'swim', 'tread']


def setting(f, mode, quality):
    s = open(f, newline='').read()
    s = re.sub(r'compress/mode=\d', 'compress/mode=%d' % mode, s)
    s = re.sub(r'compress/lossy_quality=[\d.]+', 'compress/lossy_quality=%s' % quality, s)
    open(f, 'w', newline='').write(s)


def slim(base):
    c, n, p = (base + '_%s.png' % k for k in 'cnp')
    if not os.path.exists(n) or 'compress/mode=1' in open(n + '.import').read():
        return False
    b = np.asarray(Image.open(n).convert('RGB'))
    exact = os.path.basename(base).rsplit('_', 1)[0] in HEIGHT
    if exact and not ((b % 4 != 0) & (b != 255)).any():
        return False
    a = np.asarray(Image.open(c).convert('RGBA')).copy()
    a[..., 3] = np.round(np.round(a[..., 3] / 255 * 6) / 6 * 255)
    Image.fromarray(a).save(c, optimize=True)
    setting(c + '.import', 1, 0.7)
    i = distance_transform_edt(~b.any(2), return_distances=False, return_indices=True)
    im = Image.fromarray(b[i[0], i[1]])
    if im.width > a.shape[1] * 0.75:
        im = im.resize(((im.width + 1) // 2, (im.height + 1) // 2), Image.BOX)
    if exact:
        im = Image.fromarray(np.clip((np.asarray(im).astype(int) + 2) // 4 * 4, 0, 255).astype(np.uint8))
    im.save(n, optimize=True)
    if not exact:
        setting(n + '.import', 1, 0.9)
    if os.path.exists(p):
        q = np.asarray(Image.open(p).convert('RGB')).copy()
        q[..., :2] = np.clip((q[..., :2].astype(int) + 2) // 4 * 4, 0, 255)
        Image.fromarray(q).save(p, optimize=True)
    return True


if __name__ == '__main__':
    d = os.path.join(P, sys.argv[1])
    for f in sorted(os.listdir(d)):
        m = re.fullmatch(r'(.+)_(8|16|8x)_c\.png', f)
        if m and (sys.argv[2] == 'all' or m[1] in sys.argv[2].split('+')):
            if slim(os.path.join(d, f[:-6])):
                print('slim', sys.argv[1], m[1])
