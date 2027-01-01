"""Packs the drawing programs that a run of the game handed to the graphics driver, for the "GL check" run (glcheck.m).
Capture them with MESA_SHADER_CACHE_DISABLE=true MESA_SHADER_CAPTURE_PATH=DIR and --rendering-driver opengl3_es (needs libegl1),
then: gl_pack.py DIR... ; a push of gl.tar.xz starts the check."""
import glob, hashlib, io, os, sys, tarfile
seen = set()
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gl.tar.xz')
with tarfile.open(out, 'w:xz') as t:
    for d in sys.argv[1:]:
        for f in sorted(glob.glob(d + '/*.shader_test')):
            s = open(f).read()
            if '[vertex shader]' not in s or '[fragment shader]' not in s:
                continue
            v = s.split('[vertex shader]\n')[1].split('[fragment shader]')[0]
            p = s.split('[fragment shader]\n')[1].split('[vertex shader]')[0]
            h = hashlib.md5((v + p).encode()).digest()
            if h in seen:
                continue
            seen.add(h)
            name = 'gl/%s_%s' % (os.path.basename(d.rstrip('/')), os.path.basename(f).split('.')[0].zfill(3))
            for e, c in (('.vert', v), ('.frag', p)):
                i = tarfile.TarInfo(name + e)
                i.size = len(c.encode())
                t.addfile(i, io.BytesIO(c.encode()))
print(len(seen), 'programs')
