#!/usr/bin/env python3
"""Package a Godot web export for the app link (Pages loader + side copy of the heavy files).
usage: python3 -I play_package.py <export_dir with index.pck + index.wasm> <out_dir>

Writes <out_dir>/version.json plus small content-named pieces. The pck is cut on Godot file boundaries
(read from the pck's own file table), and where to cut depends only on the file paths, so a game update
changes only the pieces that hold the changed files (plus the small file table piece at the end).
The phone keeps every piece it has; after an update it downloads only the new ones."""
import hashlib, json, os, shutil, struct, sys, time

MIN = 512 * 1024        # a piece is at least this big before it may end on a cut file
MAX = 3 * 1024 * 1024   # and never grows past this; bigger files are sliced alone
SLICE = 2 * 1024 * 1024  # slice size for big files and for the engine (wasm)


def put(data: bytes, out: str, ext: str) -> str:
    name = hashlib.sha256(data).hexdigest()[:16] + ext
    path = os.path.join(out, name)
    if not os.path.exists(path):
        with open(path, "wb") as f:
            f.write(data)
    return name


def pck_files(d: bytes):
    """(path, start, end) of every file in data order, from the GDPC file table."""
    if d[:4] != b"GDPC":
        return None
    flags, base, diroff = struct.unpack("<IQQ", d[20:40])
    o = diroff
    n, = struct.unpack("<I", d[o:o + 4]); o += 4
    files = []
    for _ in range(n):
        ln, = struct.unpack("<I", d[o:o + 4]); o += 4
        p = d[o:o + ln].rstrip(b"\0").decode("utf-8", "replace"); o += ln
        off, sz = struct.unpack("<QQ", d[o:o + 16]); o += 16 + 16 + 4  # offset, size, md5, flags
        files.append((p, base + off, base + off + sz))
    files.sort(key=lambda f: f[1])
    return files, diroff


def cuts(d: bytes):
    """Byte offsets where pieces start/end; together they cover the whole pck exactly."""
    got = pck_files(d)
    if not got:
        return list(range(0, len(d), SLICE)) + [len(d)]
    files, diroff = got
    marks = [0]
    for p, s, e in files:
        if s - marks[-1] >= MAX:            # piece would get too big: close it before this file
            marks.append(s)
        if e - s > MAX:                     # big file: on its own, in fixed slices
            if s != marks[-1]:
                marks.append(s)
            marks += list(range(s + SLICE, e, SLICE))
            marks.append(e)
            continue
        size = e - marks[-1]
        if size >= MIN and hashlib.md5(p.encode()).digest()[0] < 64:   # 1 in 4 paths may end a piece
            marks.append(e)
    if marks[-1] != diroff:
        marks.append(diroff)                # file table (changes on every update) is its own piece
    marks.append(len(d))
    return sorted(set(m for m in marks if 0 <= m <= len(d)))


def split(d: bytes, marks, out: str, ext: str):
    return [put(d[a:b], out, ext) for a, b in zip(marks, marks[1:]) if b > a]


def main(src: str, out: str) -> None:
    if os.path.isdir(out):
        shutil.rmtree(out)
    os.makedirs(out)
    pck = open(os.path.join(src, "index.pck"), "rb").read()
    wasm = open(os.path.join(src, "index.wasm"), "rb").read()
    parts = split(pck, cuts(pck), out, ".bin")
    wparts = split(wasm, list(range(0, len(wasm), SLICE)) + [len(wasm)], out, ".wasm.bin")
    ver = {
        "version": hashlib.sha256(pck + wasm).hexdigest()[:10],
        "built": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "pck": {"size": len(pck), "parts": parts},
        "wasm": {"size": len(wasm), "parts": wparts},
    }
    js = os.path.join(src, "index.js")   # the loader checks the page's engine script matches this engine
    if os.path.exists(js):
        ver["js"] = hashlib.sha256(open(js, "rb").read()).hexdigest()[:16]
    json.dump(ver, open(os.path.join(out, "version.json"), "w"), indent=1)
    print("version", ver["version"], "pck parts", len(parts), "wasm parts", len(wparts))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
