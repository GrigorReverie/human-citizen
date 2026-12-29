"""Smaller sheets for the phone (12-29, Grigor is short on space): python3 slim.py folder [folder ...]
Colour: 48 colours a sheet, chosen for that sheet, stored without loss. The old setting (lossy, quality 80) was twice the size
and further from the drawing. Clear pixels beside a person carry their colour, so soft edges stay clean.
Normals: steps of 24 (light) and 4 (height, 5 cm, for the waterline), stored without loss. tools/slim_moves.py does the
squad and the captain with lossy pictures: the same size here, but it puts the height off by 15 cm.
A sheet that is done is skipped (marked inside the png). Then run the Godot import."""
import sys, os, re, glob
import numpy as np
from PIL import Image
from scipy.cluster.vq import kmeans2
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt
from concurrent.futures import ProcessPoolExecutor
COLOURS, STEP = 48, np.array([24, 24, 4])
SEE = np.array([[.3, 2, 0, 0], [.6, -2, -2, 0], [.1, 0, 2, 0], [0, 0, 0, .35]], np.float32)      # by brightness, red-green, blue-green, edge: a hue that drifts shows most

def colour(im):
    a = np.asarray(im.convert('RGBA')).astype(np.float32); al = a[..., 3]; al = np.round(np.round(al/255*6)/6*255)      # 7 steps: the shader cuts at half
    on = al > 0; px = np.concatenate([a[..., :3], al[..., None]], -1)[on]
    seen, n = np.unique(px.astype(np.uint8), axis=0, return_counts=True); seen = seen.astype(np.float32)
    # start from the busiest colour, then always the one furthest from what is there (weighted), so small bright or blue bits
    # keep a colour of their own; then settle on the pixels
    w = np.sqrt(n); seen = seen@SEE; px = px@SEE; k = [seen[w.argmax()]]; far = ((seen - k[0])**2).sum(1)
    for _ in range(COLOURS - 1): k.append(seen[(far*w).argmax()]); far = np.minimum(far, ((seen - k[-1])**2).sum(1))
    k = np.array(k)
    for _ in range(25):
        near = cKDTree(k).query(seen)[1]; s = np.bincount(near, w, len(k)); 
        for j in range(4): k[:, j] = np.where(s > 0, np.bincount(near, w*seen[:, j], len(k))/np.maximum(s, 1e-6), k[:, j])
    near = cKDTree(k).query(px)[1]; k = np.round(k@np.linalg.inv(SEE)); k[:, 3] = np.round(np.round(k[:, 3]/255*6)/6*255)
    out = np.zeros(a.shape, np.uint8); out[on] = k[near]
    d, (y, x) = distance_transform_edt(~on, return_indices=True); rim = (~on) & (d <= 1.5)
    out[rim, :3] = out[y[rim], x[rim], :3]; out[rim, 3] = 0
    return Image.fromarray(out, 'RGBA')

def normal(im):
    n = np.asarray(im.convert('RGB')).astype(np.int32)
    return Image.fromarray(np.clip((n + STEP//2)//STEP*STEP, 0, 255).astype(np.uint8))

MARK = 'slim 48'
def one(f):
    im = Image.open(f)
    if im.info.get('made') == MARK: return None
    from PIL.PngImagePlugin import PngInfo; tag = PngInfo(); tag.add_text('made', MARK)
    (colour if f.endswith('_c.png') else normal)(im).save(f, optimize=True, pnginfo=tag)
    imp = f + '.import'
    if os.path.exists(imp):
        s = open(imp).read(); t = s.replace('compress/mode=1', 'compress/mode=0').replace('process/fix_alpha_border=true', 'process/fix_alpha_border=false')
        if s != t: open(imp, 'w').write(t)
    return f

if __name__ == '__main__':
    fs = [f for d in sys.argv[1:] for f in sorted(glob.glob(d + '/*_8_[cn].png'))]
    with ProcessPoolExecutor(4) as p: print(len([f for f in p.map(one, fs) if f]), 'sheets')
