"""Walk maps for the game from walkmask.py rays: python walk_game.py <_walk dir> <godot interior_v3 dir>
walk_<deck>.png (L8, row 0 = lowest Blender y, col 0 = lowest x, 10 cm cells): 255 = the captain's centre may stand
here (floor, kept ERODE m from anything standing on it), 128 = floor but too close to a wall or furniture, 0 = no floor.
Crawl hatches and the survey bay doors stay shut: their doorways are cut out of the floor. walk.json = the grid."""
import sys, os, json, array
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import rooms
src, dst = sys.argv[1], sys.argv[2]
ERODE = 0.15
FLOOR = (-0.10, 0.16)          # a top hit this close to deck level is floor (plates, grates, door sills)

def centre(R, q):
    if 'x' in q: return (q['x'], q['y'])
    s, p = q['side'], q['pos']
    return {'S': (p, R['y1']), 'P': (p, R['y0']), 'F': (R['x1'], p), 'A': (R['x0'], p)}[s]

meta = {}
for dk in ('up', 'main'):
    if not os.path.exists(os.path.join(src, 'walk_%s.json' % dk)): continue
    g = json.load(open(os.path.join(src, 'walk_%s.json' % dk)))
    a = array.array('f'); a.frombytes(open(os.path.join(src, 'walk_%s.bin' % dk), 'rb').read())
    z = np.array(a, dtype=np.float32).reshape(g['ny'], g['nx'])
    cell = g['cell']
    floor = (z >= FLOOR[0]) & (z <= FLOOR[1])
    # hairline seams where two rooms' floor plates meet (the ray slips through, up to 2 cells): floor when floor lies
    # on both sides
    nh = z < FLOOR[0]
    f = np.pad(floor, 2, constant_values=False)
    H, W = floor.shape
    def sh(dj, di): return f[2 + dj:2 + dj + H, 2 + di:2 + di + W]
    seam = (sh(0, -1) & sh(0, 1)) | (sh(0, -1) & sh(0, 2)) | (sh(0, -2) & sh(0, 1)) | \
           (sh(-1, 0) & sh(1, 0)) | (sh(-1, 0) & sh(2, 0)) | (sh(-2, 0) & sh(1, 0))
    floor |= nh & seam
    if dk == 'up':
        # the forward gallery over the hold is open grating (rays slip through the holes): all of it is floor
        i0, i1 = int((-13.2 - g['x0']) / cell), int((-12.0 - g['x0']) / cell)
        j0, j1 = int((-6.6 - g['y0']) / cell), int((6.6 - g['y0']) / cell)
        box = z[j0:j1, i0:i1]
        floor[j0:j1, i0:i1] |= box <= FLOOR[1]
    cell = g['cell']
    # open doorways (doors, pressure doors, wide hatch, escape hatches with their 20 cm coaming you step over): the
    # clear opening is floor through the wall, so every door drawn is a way through
    OW = dict(d=0.9, p=0.9, h=0.9, w=1.8)
    for rid, R in rooms.ROOMS.items():
        if R.get('deck') != dk: continue
        for q in R.get('doors', []) + R.get('pdoors', []):
            if q.get('type') not in OW: continue
            cx, cy = centre(R, q)
            across_x = q.get('side') in ('F', 'A') or (q.get('side') is None and q.get('rot', 0) % 180 == 90)
            w = OW[q['type']]
            hx, hy = (.45, w / 2) if across_x else (w / 2, .45)
            i0, i1 = int(round((cx - hx - g['x0']) / cell)), int(round((cx + hx - g['x0']) / cell))
            j0, j1 = int(round((cy - hy - g['y0']) / cell)), int(round((cy + hy - g['y0']) / cell))
            floor[max(0, j0):j1, max(0, i0):i1] = True
    # shut doorways: crawl hatches and bay doors (a block across the wall line)
    for rid, R in rooms.ROOMS.items():
        if R.get('deck') != dk: continue
        for q in R.get('doors', []) + R.get('pdoors', []):
            if q.get('type') not in ('c', 'b'): continue
            cx, cy = centre(R, q)
            w = 3.2 if q['type'] == 'b' else 1.6
            along_x = q.get('side') in ('S', 'P')
            hx, hy = (w / 2, .45) if along_x else (.45, w / 2)
            i0, i1 = int((cx - hx - g['x0']) / cell), int((cx + hx - g['x0']) / cell) + 1
            j0, j1 = int((cy - hy - g['y0']) / cell), int((cy + hy - g['y0']) / cell) + 1
            floor[max(0, j0):j1, max(0, i0):i1] = False
    # erode: a cell is standable when no non-floor cell lies within ERODE (disc)
    r = int(round(ERODE / cell))
    stand = floor.copy()
    pad = np.pad(floor, r, constant_values=False)
    for dj in range(-r, r + 1):
        for di in range(-r, r + 1):
            if di * di + dj * dj > r * r: continue
            stand &= pad[r + dj:r + dj + floor.shape[0], r + di:r + di + floor.shape[1]]
    # specks: standable bits smaller than half a square metre (between grating bars, inside machinery) are not floor
    from collections import deque
    seen = np.zeros(stand.shape, bool)
    H, W = stand.shape
    for j0, i0 in zip(*np.nonzero(stand)):
        if seen[j0, i0]: continue
        comp = [(j0, i0)]; seen[j0, i0] = True; q = deque(comp)
        while q:
            j, i = q.popleft()
            for jj, ii in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
                if 0 <= jj < H and 0 <= ii < W and stand[jj, ii] and not seen[jj, ii]:
                    seen[jj, ii] = True; q.append((jj, ii)); comp.append((jj, ii))
        if len(comp) < 50:
            for j, i in comp: stand[j, i] = False
    img = np.where(stand, 255, np.where(floor, 128, 0)).astype(np.uint8)
    Image.fromarray(img, 'L').save(os.path.join(dst, 'walk_%s.png' % dk))
    meta[dk] = dict(file='walk_%s.png' % dk, x0=g['x0'], y0=g['y0'], cell=cell, nx=g['nx'], ny=g['ny'])
    print(dk, 'floor', int(floor.sum()), 'stand', int(stand.sum()))
json.dump(meta, open(os.path.join(dst, 'walk.json'), 'w'))
