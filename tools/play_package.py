#!/usr/bin/env python3
"""Package a Godot web export for the app link (Pages loader + side copy of the heavy files).
usage: python3 -I play_package.py <export_dir with index.pck + index.wasm> <out_dir>
Writes <out_dir>/version.json plus content-named chunks (pck in 40 MB pieces, wasm whole), so an update
only re-uploads the chunks whose bytes changed."""
import hashlib, json, os, shutil, sys, time

CHUNK = 40 * 1024 * 1024


def put(data: bytes, out: str, ext: str) -> str:
    name = hashlib.sha256(data).hexdigest()[:12] + ext
    with open(os.path.join(out, name), "wb") as f:
        f.write(data)
    return name


def main(src: str, out: str) -> None:
    if os.path.isdir(out):
        shutil.rmtree(out)
    os.makedirs(out)
    pck = open(os.path.join(src, "index.pck"), "rb").read()
    wasm = open(os.path.join(src, "index.wasm"), "rb").read()
    parts = [put(pck[i:i + CHUNK], out, ".bin") for i in range(0, len(pck), CHUNK)]
    ver = {
        "version": hashlib.sha256(pck + wasm).hexdigest()[:10],
        "built": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "pck": {"size": len(pck), "parts": parts},
        "wasm": {"size": len(wasm), "parts": [put(wasm, out, ".wasm.bin")]},
    }
    json.dump(ver, open(os.path.join(out, "version.json"), "w"), indent=1)
    print("version", ver["version"], "pck parts", len(parts))


main(sys.argv[1], sys.argv[2])
