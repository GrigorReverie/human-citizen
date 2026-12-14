import sys, os, json
from PIL import Image, ImageDraw
base = sys.argv[1]; out = sys.argv[2]; names = sys.argv[3].split(','); cell = 360
cols = 5; rows = (len(names) + cols - 1) // cols
W = Image.new('RGBA', (cols * cell, rows * cell), (238, 233, 222, 255))
for i, n in enumerate(names):
    p = f'{base}/{n}/quick.png'
    if not os.path.exists(p): continue
    im = Image.open(p); bb = im.getbbox(); im = im.crop(bb) if bb else im; im.thumbnail((cell - 10, cell - 30))
    W.alpha_composite(im, ((i % cols) * cell + 5, (i // cols) * cell + 25))
    ImageDraw.Draw(W).text(((i % cols) * cell + 8, (i // cols) * cell + 6), n, fill=(60, 50, 40, 255))
W.convert('RGB').save(out)
