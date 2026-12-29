# pack one dressed person's passes into people/captain/folk_<home>/<k>/: python3 install_folk.py a1 [moves]
import sys, os, json, subprocess
import numpy as np
from PIL import Image
k = sys.argv[1]; moves = sys.argv[2] if len(sys.argv) > 2 else 'idle+walk'; home = os.environ.get('HOME_', 'tessaly')
import glob
HERE = os.path.dirname(os.path.abspath(__file__)); sd = f'{HERE}/spr/{k}'
pk = f'/tmp/sprpk/{k}'; sh = f'/tmp/sprsh/{k}'
os.environ['INFO'] = moves.split('+')[0]
name = f'folk_{home}/{k}'; G = f'{HERE}/../../godot-game/game/people/captain/{name}'
os.makedirs(G, exist_ok=True)
subprocess.run(['python3', HERE + '/sprpack2.py', '--', sd, pk, moves], check=True, stdout=subprocess.DEVNULL)
subprocess.run(['python3', '/tmp/cap/shrink.py', pk, sh, moves], check=True, stdout=subprocess.DEVNULL)
IMP = open('/tmp/cap/install.py').read().split("IMP = '''")[1].split("'''")[0]
man = json.load(open(pk + '/sprites.json')); old = G + '/sprites.json'; out = json.load(open(old)) if os.path.exists(old) else {}
for mv in moves.split('+'):
    c = np.asarray(Image.open(f'{sh}/{mv}_8_c.png').convert('RGBA')).astype(np.float32); H, W = c.shape[:2]; H2, W2 = (H + 1)//2, (W + 1)//2
    c = np.pad(c, ((0, H2*2 - H), (0, W2*2 - W), (0, 0)), mode='edge'); a = c[..., 3:4]/255
    a2 = a.reshape(H2, 2, W2, 2, 1).mean((1, 3)); rgb = (c[..., :3]*a).reshape(H2, 2, W2, 2, 3).mean((1, 3))/np.maximum(a2, 1e-4)
    im = Image.fromarray(np.clip(np.concatenate([rgb, a2*255], -1), 0, 255).astype(np.uint8), 'RGBA')
    n = Image.open(f'{sh}/{mv}_8_n.png'); n = n.resize(((n.width + 1)//2, (n.height + 1)//2), Image.BILINEAR)
    for c_, img in (('c', im), ('n', n)):
        f = f'{mv}_8_{c_}.png'; img.save(f'{G}/{f}', optimize=True); imp = f'{G}/{f}.import'
        if not os.path.exists(imp):
            open(imp, 'w').write(IMP.replace('res://people/captain/{f}', f'res://people/captain/{name}/{f}').format(f=f, mode=1 if c_ == 'c' else 0, q=.8 if c_ == 'c' else .7, fab='true' if c_ == 'c' else 'false'))
    out[mv] = man[mv]; print(k, mv, im.size, n.size)
json.dump(out, open(old, 'w'), indent=1)
