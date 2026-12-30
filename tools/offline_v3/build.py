#!/usr/bin/env python3
"""Build the offline copy of Version 3 (the /v3/ folder of the app site) from the export behind the test link.
usage: python3 -I tools/offline_v3/build.py <export dir> <note html> <out dir> "<build name>" ["<what is new>"]
  export dir   the "Web Pixel" export: index.pck, index.wasm, index.js, worklets, icons, outfit_*.pck
  note html    the test link's index.html: its note block (<!--HCFB--> to <!--/HCFB-->) and loading poster (<!--POSTER--> to
               <!--/POSTER-->) are used as they are
  out dir      v3 at the top of this repository (replaced)
  what is new  a few words for the "New version saved" line on the phone, such as: the sandstorm
The game is cut into small content-named pieces, so a phone fetches only what changed."""
import glob, gzip, hashlib, importlib.util, json, os, re, shutil, struct, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("play_package", os.path.join(HERE, "..", "play_package.py"))
pp = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pp)


def in_path_order(d):
    """The same pck with its files laid out in path order. Godot's own order shifts from export to export, which would
    make every piece new (29 MB) for an update that touches 1 MB of files."""
    files, diroff = pp.pck_files(d)
    base, = struct.unpack("<Q", d[24:32])
    n, = struct.unpack("<I", d[diroff:diroff + 4])
    rows, o = [], diroff + 4
    for _ in range(n):
        ln, = struct.unpack("<I", d[o:o + 4])
        path = d[o + 4:o + 4 + ln]
        off, size = struct.unpack("<QQ", d[o + 4 + ln:o + 20 + ln])
        rows.append((path, d[base + off:base + off + size], d[o + 20 + ln:o + 40 + ln]))   # last: md5 + flags
        o += 40 + ln
    assert o == len(d) and n == len(files), "unexpected pck layout"
    first = min(s for _, s, _ in files)
    out, table = bytearray(d[:first]), bytearray(struct.pack("<I", n))
    for path, body, tail in sorted(rows):
        assert hashlib.md5(body).digest() == tail[:16], path
        out += b"\0" * (-len(out) % 16)
        table += struct.pack("<I", len(path)) + path + struct.pack("<QQ", len(out) - base, len(body)) + tail
        out += body
    out += b"\0" * (-len(out) % 16)
    out[32:40] = struct.pack("<Q", len(out))
    return bytes(out + table)


def main(src, note, out, build, news=""):
    rd = lambda *p: open(os.path.join(*p), "rb").read()
    shutil.rmtree(out, ignore_errors=True)
    p = os.path.join(out, "p")
    os.makedirs(p)
    flat = lambda d: list(range(0, len(d), pp.SLICE)) + [len(d)]
    pck, wasm, js = in_path_order(rd(src, "index.pck")), rd(src, "index.wasm"), rd(src, "index.js")
    wz = gzip.compress(wasm, 9, mtime=0)
    m = {"build": build, "news": news, "built": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
         "js": {"size": len(js), "parts": pp.split(js, flat(js), p, ".bin")},
         "wasm": {"size": len(wasm), "parts": pp.split(wz, flat(wz), p, ".bin")},
         "pck": {"size": len(pck), "parts": pp.split(pck, pp.cuts(pck), p, ".bin")}, "packs": {}}
    for f in sorted(glob.glob(os.path.join(src, "outfit_*.pck"))):
        d = rd(f)
        m["packs"][os.path.basename(f)[:-4]] = {"size": len(d), "parts": pp.split(d, [0, len(d)], p, ".bin")}
    m["sizes"] = {n: os.path.getsize(os.path.join(p, n)) for n in sorted(os.listdir(p))}
    m["total"] = sum(m["sizes"].values())
    m["version"] = hashlib.sha256(json.dumps([m[k] for k in ("js", "wasm", "pck", "packs")], sort_keys=True).encode()).hexdigest()[:10]
    page = rd(note).decode()
    block, poster = (re.search("<!--%s-->.*<!--/%s-->" % (k, k), page, re.S) for k in ("HCFB", "POSTER"))
    if not block or not poster:
        sys.exit("no note block or poster in " + note)
    m["poster"] = True   # this game takes the page's poster away itself; versions saved before 12-30 do not have this mark
    json.dump(m, open(os.path.join(out, "version.json"), "w"), indent=1)

    html = rd(HERE, "shell.html").decode()
    for mark, text in (("<!--HCFB-->", block.group(0)), ("<!--POSTER-->", poster.group(0)), ("/*LOADER*/", rd(HERE, "loader.js").decode()), ("/*NOTES*/", rd(HERE, "notes.js").decode())):
        assert html.count(mark) == 1, mark
        html = html.replace(mark, text)
    open(os.path.join(out, "index.html"), "w").write(html)
    for f in ("sw.js", "manifest.webmanifest"):
        shutil.copy(os.path.join(HERE, f), out)
    for f in ("index.audio.worklet.js", "index.audio.position.worklet.js", "index.icon.png", "index.apple-touch-icon.png", "index.png"):
        shutil.copy(os.path.join(src, f), out)
    for f in ("icon-192.png", "icon-512.png"):
        shutil.copy(os.path.join(HERE, "..", "..", f), out)
    print("version", m["version"], "pieces", len(m["sizes"]), "total MB", round(m["total"] / 1e6, 1))


if __name__ == "__main__":
    main(*sys.argv[1:6])
