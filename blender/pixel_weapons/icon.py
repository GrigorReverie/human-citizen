# the inventory picture (80 x 80, tilted like the other items) from look_board.py's side view. python -I icon.py side.png out.png
import sys
from PIL import Image, ImageFilter
im = Image.open(sys.argv[1]).convert('RGBA').rotate(24, resample=Image.BICUBIC, expand=True)
im = im.crop(im.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox())
k = 72/max(im.size); a = im.resize((round(im.width*k), round(im.height*k)), Image.LANCZOS)
a = Image.merge('RGBA', [c.point(lambda v: min(255, int(v*1.18 + 10))) for c in a.split()[:3]] + [a.getchannel('A')])
o = Image.new('RGBA', (80, 80)); at = ((80 - a.width)//2, (80 - a.height)//2)
rim = Image.new('RGBA', (80, 80)); rim.paste((34, 24, 18, 255), at, a.getchannel('A')); m = rim.getchannel('A').filter(ImageFilter.MaxFilter(3))
o.paste((34, 24, 18, 255), (0, 0), m); o.alpha_composite(a, at); o.save(sys.argv[2])
