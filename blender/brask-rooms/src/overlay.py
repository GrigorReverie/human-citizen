"""Check sheet: base image with door frames k composited at their crop offsets."""
import sys, json, os
from PIL import Image
d = sys.argv[1]; k = int(sys.argv[2]); out = sys.argv[3]; kind = sys.argv[4] if len(sys.argv) > 4 else 'quick'
info = json.load(open(d + '/info.json'))
base = Image.open(d + ('/quick.png' if kind == 'quick' else '/%s_painted.png' % info['name'])).convert('RGBA')
for di in info['doors']:
    fd = d + '/doors/%s_%d' % (di['id'], k)
    f = fd + ('/quick.png' if kind == 'quick' else '/%s_%s_%d_painted.png' % (info['name'], di['id'], k))
    if not os.path.exists(f): continue
    im = Image.open(f).convert('RGBA'); x0, y0 = di['crop'][:2]
    base.alpha_composite(im, (x0, y0))
bg = Image.new('RGBA', base.size, (200, 200, 205, 255)); bg.alpha_composite(base); bg.convert('RGB').save(out)
