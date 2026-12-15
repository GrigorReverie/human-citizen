"""Zip every *_painted.png + info.json under brask-rooms-out (rooms + _r3 decks) into brask-rooms-out\_pack\rooms.zip."""
import os, sys, zipfile
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
root = argv[0]; skip = {'_q', '_r2', '_pack', 'deckU'}
os.makedirs(os.path.join(root, '_pack'), exist_ok=True)
out = os.path.join(root, '_pack', 'rooms.zip'); n = 0
with zipfile.ZipFile(out + '.tmp', 'w', zipfile.ZIP_STORED) as z:
    for top in sorted(os.listdir(root)):
        if top in skip or not os.path.isdir(os.path.join(root, top)): continue
        for dp, dn, fn in os.walk(os.path.join(root, top)):
            for f in fn:
                parts = os.path.relpath(dp, root).replace('\\', '/').split('/')
                if len(parts) >= 3 and parts[1] == 'doors' and '_f' not in parts[2]: continue     # old round A-C frame dirs
                if f.endswith(('_painted.png', '_hgt.png')) or f == 'info.json':
                    p = os.path.join(dp, f); z.write(p, os.path.relpath(p, root).replace('\\', '/')); n += 1
if os.path.exists(out): os.remove(out)
os.rename(out + '.tmp', out)
print('PACKED', n, os.path.getsize(out))
