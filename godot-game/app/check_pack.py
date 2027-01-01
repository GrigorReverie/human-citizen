#!/usr/bin/env python3
"""The iPhone app carries everything inside; the browser fetches small packs (tools/pack_outfits.gd). A new pack that the
app's preset leaves out would simply never show on the phone, so: every file of every small pack must be in the app's pack.
  python3 check_pack.py app.pck dir-of-outfit-packs"""
import glob, os, struct, sys


def names(path):
    d = open(path, "rb").read()
    if d[:4] != b"GDPC":
        sys.exit("%s is not a pack" % path)
    p, = struct.unpack("<Q", d[32:40])
    n, = struct.unpack("<I", d[p:p + 4])
    p += 4
    out = set()
    for _ in range(n):
        l, = struct.unpack("<I", d[p:p + 4])
        out.add(d[p + 4:p + 4 + l].rstrip(b"\0").decode().removeprefix("res://"))
        p += 4 + l + 36
    return out


app = names(sys.argv[1])
# (a .tres goes into the app in a faster form: what is left under its name is NAME.remap, and the game finds it by NAME)
app |= {n.removesuffix(".remap") for n in app if n.endswith(".remap")}
packs = sorted(glob.glob(os.path.join(sys.argv[2], "outfit_*.pck")))
if not packs:
    sys.exit("no small packs in " + sys.argv[2])
bad = 0
for f in packs:
    miss = sorted(names(f) - app)
    if miss:
        bad += len(miss)
        print("MISSING from the app, %s: %d, such as %s" % (os.path.basename(f), len(miss), miss[0]))
print("%d small packs looked through, %d files in the app, %d missing" % (len(packs), len(app), bad))
sys.exit(1 if bad else 0)
