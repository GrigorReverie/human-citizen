#!/usr/bin/env python3
"""The Outrider as one mesh with every moving part's own number on its corners.
solid.py DUMP.json OUT.bin : tessellates the big plates, works out the soft contact shade per corner, and packs it.
Corner: position 3f, normal 3f, colour 4 bytes (sRGB, a = open to the sky), 4 bytes: part, class, height dust, 0.
Parts and classes: see pixel/rover/outrider_solid.gd. tools/outrider_solid_mesh.gd turns the file into outrider_solid.res."""
import ctypes, json, os, struct, subprocess, sys, tempfile
import numpy as np

D = json.load(open(sys.argv[1]))
here = os.path.dirname(os.path.abspath(__file__))
so = os.path.join(tempfile.mkdtemp(), "ao.so")
subprocess.check_call(["gcc", "-O3", "-march=native", "-ffast-math", "-fopenmp", "-shared", "-fPIC", os.path.join(here, "ao.c"), "-o", so, "-lm"])
lib = ctypes.CDLL(so)
F = np.ctypeslib.ndpointer(np.float32, flags="C")
lib.ao.argtypes = [F, ctypes.c_int, F, F, ctypes.c_int, F, ctypes.c_int, F]

dirs = []
for i in range(40):
    u = (i + .5) / 40; r = u ** .5; a = i * 2.39996
    dirs.append([r * np.cos(a), (1 - u) ** .5 + .02, r * np.sin(a), 1])
for i in range(8):
    a = i / 8 * 2 * np.pi
    dirs.append([np.cos(a) * .85, -.35, np.sin(a) * .85, .7])
dirs = np.array(dirs, np.float32)
dirs[:, :3] /= np.linalg.norm(dirs[:, :3], axis=1)[:, None]

PARTS = ["body", "ramp", "drill", "dome", "mast_a", "mast_b"] + ["arm%d" % i for i in range(6)] + ["ram%d" % i for i in range(6)] + ["wheel%d" % i for i in range(6)] + ["tur_gun", "tur_scan", "tur_light"] + ["hub%d" % i for i in range(6)]
AT = {"ramp": [-3.3, .72, 0], "drill": [-3.46, 0, -1.24], "dome": [D["mastAt"][0], 2.64, D["mastAt"][2]], "tur_gun": [.45, 2.45, 0], "tur_scan": [.45, 2.45, 0], "tur_light": [.45, 2.45, 0]}
for q in D["arms"]:                                    # (shaded where they ride: the arm a little below level)
    AT["arm%d" % q["i"]] = q["piv"]
MAXE = {"body": .42, "ramp": .4}


def tris(part):
    P = D["parts"][part]
    return (np.array(P["p"], float).reshape(-1, 3, 3), np.array(P["n"], float).reshape(-1, 3, 3), np.array(P["c"], float).reshape(-1, 3, 3), np.array(P["k"]).reshape(-1, 3)[:, 0].round().astype(int))


def split(p, n, c, k, m):
    todo = [(p[i], n[i], c[i], k[i]) for i in range(len(p))]; out = []
    while todo:
        P, N, C, K = todo.pop()
        e = [np.linalg.norm(P[(j + 1) % 3] - P[j]) for j in range(3)]
        j = int(np.argmax(e))
        area = np.linalg.norm(np.cross(P[1] - P[0], P[2] - P[0])) / 2
        if e[j] <= m or area < .02:
            out.append((P, N, C, K)); continue
        a, b, o = j, (j + 1) % 3, (j + 2) % 3
        mp = (P[a] + P[b]) / 2; mn = N[a] + N[b]; mn /= max(np.linalg.norm(mn), 1e-9); mc = (C[a] + C[b]) / 2
        todo.append((np.array([P[a], mp, P[o]]), np.array([N[a], mn, N[o]]), np.array([C[a], mc, C[o]]), K))
        todo.append((np.array([mp, P[b], P[o]]), np.array([mn, N[b], N[o]]), np.array([mc, C[b], C[o]]), K))
    return [np.array(x) for x in zip(*out)]


def enc(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)


def hexc(h):
    v = np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    return np.where(v <= .04045, v / 12.92, ((v + .055) / 1.055) ** 2.4)


MAIN = [hexc("#dfe1dd"), hexc("#dfe3e2"), hexc("#c9cdcb")]
ACC = [hexc("#e2702c"), hexc("#ef7a2f")]
FRAME = hexc("#d7d3c8"); SEAM = hexc("#7e8a99")
DUST = hexc("#d08a4a")
body = tris("body")[0]
verts = {}; order = []; index = []
for pi, part in enumerate(PARTS):
    p, n, c, k = tris(part)
    if part.startswith("tur_"):                       # tools that are put away sit inside the turret's own base
        pass
    if part in MAXE:
        p, n, c, k = split(p, n, c, k, MAXE[part])
    at = np.array(AT.get(part, [0, 0, 0]), float)
    world = (p + at).astype(np.float32)
    cast = [world]
    if part in ("ramp", "drill", "dome") or part.startswith("tur_"):
        cast.append(body.astype(np.float32))
    if part == "body":
        cast = [body.astype(np.float32)]
    cast = np.ascontiguousarray(np.concatenate(cast).reshape(-1, 9))
    # the side of a plate that sees more of the sky is its outside
    g = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]); g /= np.maximum(np.linalg.norm(g, axis=1), 1e-12)[:, None]
    cen = world.mean(1)
    a1 = np.zeros(len(p), np.float32); a2 = a1.copy()
    lib.ao(cast, len(cast), np.ascontiguousarray(cen.astype(np.float32)), np.ascontiguousarray(g.astype(np.float32)), len(p), dirs, len(dirs), a1)
    lib.ao(cast, len(cast), np.ascontiguousarray(cen.astype(np.float32)), np.ascontiguousarray((-g).astype(np.float32)), len(p), dirs, len(dirs), a2)
    flip = a2 > a1 + .02
    p[flip] = p[flip][:, ::-1]; n[flip] = n[flip][:, ::-1]; c[flip] = c[flip][:, ::-1]; world = (p + at).astype(np.float32); g[flip] *= -1
    bad = np.einsum("ijk,ik->ij", n, g) < 0
    n[bad] *= -1
    q = world * .96 + world.mean(1)[:, None] * .04     # (just inside its own plate, so a neighbour's edge doesn't black it out)
    a = np.zeros(len(p) * 3, np.float32)
    lib.ao(cast, len(cast), np.ascontiguousarray(q.reshape(-1, 3).astype(np.float32)), np.ascontiguousarray(n.reshape(-1, 3).astype(np.float32)), len(a), dirs, len(dirs), a)
    a = (.42 + .58 * np.minimum(1, np.maximum(a * 1.9, 0) ** .8).reshape(-1, 3)) ** (1 / 2.2)      # (the game multiplies screen colours)
    for t in range(len(p)):
        col = c[t][0]
        cls = 0
        if k[t] == 2 and np.abs(col - FRAME).max() < .03 and world[t][:, 1].min() > 1.9:
            col = SEAM; c[t] = SEAM                    # the thin light lines between the solar cells, narrower than an art pixel: bright they flicker as dots
        if k[t] == 3: cls = 3
        elif k[t] == 5: cls = 4
        elif any(np.abs(col - m).max() < .03 for m in ACC): cls = 2
        elif k[t] == 0 and any(np.abs(col - m).max() < .03 for m in MAIN): cls = 1
        for j in range(3):
            y = world[t][j][1] + (.66 if not part.startswith(("wheel", "hub", "arm", "ram")) else .86 if part[0] in "wh" else .5)
            s = np.clip((1.9 - y) / 1.5, 0, 1); d = s * s * (3 - 2 * s) * .275 * .7 * .75 * (1 if k[t] == 0 else .6 if k[t] == 2 else .42 if k[t] == 1 else 0)
            e = np.round(enc(c[t][j] * (1 - d) + DUST * d) * 255).astype(int)
            key = (pi, *np.round(p[t][j], 4), *np.round(n[t][j], 2), *e, int(round(a[t][j] * 63)) * 4, cls, int(k[t]))
            if key not in verts:
                verts[key] = len(order); order.append(key)
            index.append(verts[key])
    print(part, len(p), "triangles", "%.2f" % a.mean(), "turned", int(flip.sum()))
with open(sys.argv[2], "wb") as f:
    f.write(struct.pack("<4sii", b"SOL1", len(order), len(index)))
    f.write(np.array([v[1:4] for v in order], np.float32).tobytes())
    f.write(np.array([v[4:7] for v in order], np.float32).tobytes())
    f.write(np.array([[v[7], v[8], v[9], min(v[10], 255)] for v in order], np.uint8).tobytes())
    f.write(np.array([[v[0], v[11], v[12], 0] for v in order], np.uint8).tobytes())
    f.write(np.array(index, np.int32).tobytes())
print(len(order), "corners", len(index) // 3, "triangles", os.path.getsize(sys.argv[2]) // 1024, "KB")
