#!/usr/bin/env python3
"""12-29, room in the phone's 30 MB game pack: packs the pictures inside an exported .pck tighter, pixel for pixel the same.

Godot's importer stores them as lossless WebP at a quick setting (project-wide slow settings made every fresh import take over
ten minutes). This runs after the export instead, only on the pictures that are in the pack: each is encoded again with
the slowest search, decoded and compared (every channel, also under clear pixels), and kept only when smaller.
Results are cached in ~/.cache/hc_webp, so a second run takes seconds.

  python3 tools/squeeze_pck.py index.pck [more.pck ...]      (rewrites the files in place; needs Pillow with WebP)
"""
import hashlib, io, os, struct, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

CACHE = os.path.expanduser("~/.cache/hc_webp")
ALIGN = 32


def squeeze_webp(b):
    key = os.path.join(CACHE, hashlib.sha256(b).hexdigest())
    if os.path.exists(key):
        c = open(key, "rb").read()
        return c or b
    im = Image.open(io.BytesIO(b)); im.load()
    best = b
    out = io.BytesIO()
    im.save(out, "WEBP", lossless=True, quality=100, method=6, exact=True)
    c = out.getvalue()
    if len(c) < len(b):
        im2 = Image.open(io.BytesIO(c)); im2.load()
        # an alpha channel that is all solid may come back as RGB: the engine reads the stored format from the header
        if im2.mode == im.mode and im2.size == im.size and im2.tobytes() == im.tobytes():
            best = c
    tmp = "%s.%d" % (key, os.getpid())
    with open(tmp, "wb") as f:
        f.write(b"" if best is b else best)
    os.replace(tmp, key)
    return best


def squeeze_ctex(b):
    if b[:4] != b"GST2" or len(b) < 56:
        return b
    kind, w, h, mips, fmt = struct.unpack("<IHHII", b[36:52])
    if kind != 2:                    # only lossless WebP
        return b
    p, parts = 52, []
    for _ in range(mips + 1):
        n, = struct.unpack("<I", b[p:p + 4])
        d = b[p + 4:p + 4 + n]
        p += 4 + n
        if len(d) != n or d[:4] != b"RIFF":
            return b
        parts.append(squeeze_webp(d))
    if p != len(b):
        return b
    return b[:52] + b"".join(struct.pack("<I", len(d)) + d for d in parts)


def squeeze_pck(path):
    d = open(path, "rb").read()
    ver, _, _, _, flags = struct.unpack("<5I", d[4:24])
    base, diro = struct.unpack("<QQ", d[24:40])
    if d[:4] != b"GDPC" or ver not in (3, 4) or flags & 1 or not flags & 2:
        sys.exit("%s: not a plain relative-offset pack (version %d, flags %d): left alone" % (path, ver, flags))
    n, = struct.unpack("<I", d[diro:diro + 4])
    p, files = diro + 4, []
    for _ in range(n):
        l, = struct.unpack("<I", d[p:p + 4])
        name = d[p + 4:p + 4 + l]
        p += 4 + l
        off, size = struct.unpack("<QQ", d[p:p + 16])
        fl, = struct.unpack("<I", d[p + 32:p + 36])
        files.append((name, off, size, d[p + 16:p + 32], fl))
        p += 36
    tail = d[p:]

    def one(f):
        name, off, size, md5, fl = f
        b = d[base + off:base + off + size]
        if name.rstrip(b"\0").endswith(b".ctex") and fl == 0:
            c = squeeze_ctex(b)
            if c is not b and len(c) < len(b):
                return c, hashlib.md5(c).digest()
        return b, md5

    with ThreadPoolExecutor(os.cpu_count()) as ex:
        new = list(ex.map(one, files))
    out = bytearray(d[:base])
    entries = {}
    for i in sorted(range(n), key=lambda i: files[i][1]):
        out += b"\0" * (-len(out) % ALIGN)
        entries[i] = len(out) - base
        out += new[i][0]
    out += b"\0" * (-len(out) % ALIGN)
    dir_at = len(out)
    out += struct.pack("<I", n)
    for i, (name, _, _, _, fl) in enumerate(files):
        out += struct.pack("<I", len(name)) + name + struct.pack("<QQ", entries[i], len(new[i][0])) + new[i][1] + struct.pack("<I", fl)
    out += tail
    out[32:40] = struct.pack("<Q", dir_at)
    with open(path + ".tmp", "wb") as f:
        f.write(out)
    os.replace(path + ".tmp", path)
    print("SQUEEZED %s %.2f -> %.2f MB" % (os.path.basename(path), len(d) / 1e6, len(out) / 1e6))


if __name__ == "__main__":
    os.makedirs(CACHE, exist_ok=True)
    for a in sys.argv[1:]:
        squeeze_pck(a)
