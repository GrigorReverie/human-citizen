"""Every kind of animal on Tessaly: its body, its coat and its moves. A new one is an entry in KINDS."""
import numpy as np

from body import fbm, mix, noise, rot, step
from frames import TAU, Bird, Crawler, Quad, Snake, foot

A = lambda *c: np.array(c, np.float32)


def hexc(s):
    return np.array([int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


def coat(hide, belly=None, back=None, legs=None, feet="2a221d", nose="241c1a", muzzle=None, tail=None, tip=None, ears=None, line=0.45, grain=0.16, freq=26.0, H=1.0, extra=None):
    """the usual coat: a darker back, a pale belly, legs, face; grain = the fall of the hair; extra(c, p, n, m) paints over it"""
    def fn(p, n, m):
        c = np.tile(hexc(hide), (len(p), 1))
        if back:
            c = mix(c, hexc(back), step(0.35, 0.95, n[:, 2] + (fbm(p, 9 / H, 5) - 0.5) * 0.7) * (1 - m("leg", "shin")))
        if belly:
            c = mix(c, hexc(belly), step(line - 0.65, line - 1.0, n[:, 2] + (noise(p, 12 / H, 7) - 0.5) * 0.25) * (1 - m("shin", "foot")))
        if legs:
            c = mix(c, hexc(legs), (m("shin") * 1.0 + m("leg") * step(0.50 * H, 0.34 * H, p[:, 2] + (noise(p, 14 / H, 9) - 0.5) * 0.10 * H)))
        if tail:
            c = mix(c, hexc(tail), m("tail", "tailtip") * 1.0)
        if tip:
            c = mix(c, hexc(tip), m("tailtip") * 1.0)
        if muzzle:
            c = mix(c, hexc(muzzle), m("muzzle") * 1.0)
        if ears:
            c = mix(c, hexc(ears), m("ear") * step(0.0, 0.5, n[:, 0]))
        if extra:
            c = extra(c, p, n, m)
        h = fbm(p * A(1.0, 1.0, 0.45), freq / H, 11)
        c = c * (1.0 + (h - 0.5) * grain * 2.0)[:, None]
        c = mix(c, hexc(nose), m("nose") * 1.0)
        c = mix(c, hexc(feet), m("foot") * 1.0)
        return eyes(c, p, m)
    return fn


def eyes(c, p, m, col="14100e"):
    return mix(c, hexc(col), m("eye") * 1.0)


def horned(pts, rs, part="horn", ring=True):
    """a pair of horns: points from the brow, as shares of H: (back, out, up)"""
    def fn(s, b, H):
        for sd in (-1, 1):
            base = s.hc + s.up * s.o["head"][2] * H * 0.7
            q = [base + H * (-s.ahead * x * 0.0 + np.array([-x, sd * y, z])) for x, y, z in pts]
            b.chain(q, [r * H for r in rs], "head", part)
    return fn


def skirt(b, H, z0, z1, y, half):
    """long hair that hangs off its sides in one uneven curtain"""
    for sd in (-1, 1):
        for i, x in enumerate(np.linspace(-half, half, 15)):
            z = z1 + 0.05 * abs(np.sin(i * 2.4)) + 0.05 * (abs(x) / half) ** 3
            b.limb(H * np.array((x, sd * y * 0.62, z0 + 0.16)), H * np.array((x - 0.015, sd * y * 1.05, z)), 0.085 * H, 0.035 * H, "rear" if x < -0.1 else "front", "skirt", k=0.10 * H)


def both(*fs):
    def fn(*a):
        for f in fs:
            f(*a)
    return fn


HORN = hexc("2f2823")
def horns(col="2f2823", tip="6a5c4c", H=1.0):
    def fn(c, p, n, m):
        k = m("horn") * 1.0
        ring = 0.5 + 0.5 * np.sin(np.linalg.norm(p, axis=1) * 130 / H)
        return mix(c, hexc(col) * 0.85 + 0.15 * ring[:, None] * hexc(tip), k)
    return fn


def over(*fs):
    def fn(c, p, n, m):
        for f in fs:
            c = f(c, p, n, m)
        return c
    return fn


# ------------------------------------------------------------------ grassland
def _reed(c, p, n, m):
    body = 1 - m("leg", "shin", "foot", "tail", "tailtip", "head", "muzzle", "neck", "ear", "horn")
    z = p[:, 2] + (noise(p, 8, 3) - 0.5) * 0.04
    c = mix(c, hexc("3a241b"), body * step(0.655, 0.67, z) * step(0.755, 0.735, z) * (n[:, 2] < 0.75))
    c = mix(c, hexc("f2ead8"), body * step(0.665, 0.65, z))
    c = mix(c, hexc("f0e6d2"), m("thigh", "tail") * step(-0.44, -0.50, p[:, 0]))
    c = mix(c, hexc("f0e6d2"), m("head") * step(0.03, 0.05, np.abs(p[:, 1])) * 0.7)
    return c


def _drum(c, p, n, m):
    body = 1 - m("leg", "shin", "foot", "tail", "tailtip", "head", "muzzle", "horn", "ear")
    wob = (noise(p, 5, 4) - 0.5) * 0.35
    st = step(0.15, 0.55, np.sin((p[:, 0] * 1.0 + p[:, 2] * 0.35 + wob * 0.5) * 24))
    c = mix(c, hexc("b79a78"), body * st * step(-0.75, -0.35, p[:, 0]) * step(0.55, 0.15, p[:, 0]) * step(0.72, 0.9, p[:, 2]) * 0.8)
    c = mix(c, hexc("1d1715"), m("neck", "beard") * step(0.1, 0.5, np.abs(n[:, 2]) + 0.25))
    return c


def drum_more(s, b, H):
    horned([(0.0, 0.05, 0.0), (0.0, 0.15, 0.0), (0.0, 0.20, 0.09), (-0.01, 0.17, 0.17)], [0.035, 0.032, 0.022, 0.006])(s, b, H)
    n0, n2 = b.bones["neck1"][0], b.bones["head"][0]
    for i, t in enumerate(np.linspace(0.1, 0.95, 5)):
        q = n0 + (n2 - n0) * t + np.array([0.0, 0, 0.085 * H])
        b.limb(q, q + np.array([-0.05, 0, 0.05]) * H, 0.032 * H, 0.012 * H, "neck1" if t < 0.5 else "neck2", "beard", k=0.03 * H)
    b.limb(s.hc - np.array([0, 0, 0.06 * H]), s.hc + np.array([-0.02, 0, -0.17]) * H, 0.035 * H, 0.008 * H, "head", "beard", k=0.02 * H)


def _tall(c, p, n, m):
    body = 1 - m("shin", "foot", "tailtip", "muzzle", "knob", "ear", "mane")
    w = (noise(p, 3.2, 21) - 0.5) * 2.2
    fl = np.sin(p[:, 0] * 11 + w * 2 + np.abs(p[:, 2] - 2.0) * 3)
    k = step(-0.1, 0.25, fl) * step(1.25, 1.6, p[:, 2] + w * 0.12)
    c = mix(c, hexc("8a4a2a"), body * (1 - m("neck", "head")) * k * step(-0.8, -0.3, n[:, 2]) * 0.92)
    rg = np.sin((p[:, 2] + p[:, 0] * 0.4) * 17 + w * 0.7)
    c = mix(c, hexc("8a4a2a"), m("neck") * step(-0.15, 0.2, rg) * 0.92)
    c = mix(c, hexc("7c3f22"), m("mane", "knob", "tailtip") * 1.0)
    return c


def tall_more(s, b, H):
    horned([(0.02, 0.022, 0.0), (0.035, 0.030, 0.07)], [0.013, 0.017], "knob")(s, b, H)
    n0, n1, n2 = (b.bones[k][0] for k in ("neck1", "neck2", "head"))
    for a, q, bn in ((n0, n1, "neck1"), (n1, n2, "neck2")):
        d = (q - a) / np.linalg.norm(q - a)
        o = np.array([-d[2], 0, d[0]]) * 0.055 * H
        b.limb(a + o, q + o * 0.8, 0.018 * H, 0.014 * H, bn, "mane", k=0.01 * H, flat=0.6)


def _hound(c, p, n, m):
    body = 1 - m("muzzle", "head", "foot", "nose")
    a = noise(p, 13, 31)
    c = mix(c, hexc("2b211c"), body * step(0.60, 0.66, a) * step(-0.7, -0.2, n[:, 2]))
    c = mix(c, hexc("efe2c6"), body * step(0.66, 0.70, noise(p, 9, 33)) * 0.9)
    c = mix(c, hexc("2b211c"), m("muzzle") * 1.0)
    return c


# ------------------------------------------------------------------ snow
def _wool(c, p, n, m):
    z = p[:, 2]
    c = mix(c, hexc("e9eef4"), step(0.55, 0.95, n[:, 2] + (fbm(p, 2.2, 41) - 0.5) * 0.8) * (1 - m("tusk", "muzzle", "shin")) * 0.85)
    c = mix(c, hexc("3b2a22"), step(1.25, 0.75, z) * (1 - m("tusk")) * 0.55)
    st = noise(p * A(1, 1, 0.16), 9, 42)
    c = c * (0.80 + 0.42 * st)[:, None]
    c = mix(c, hexc("e6dcc4"), m("tusk") * 1.0)
    return c


def wool_more(s, b, H):
    hc, a = s.hc, s.ahead
    for sd in (-1, 1):                      # two great tusks that sweep down, out and up again: it ploughs the snow with them
        q = [hc + H * np.array(v) for v in ((0.08, sd * 0.055, -0.05), (0.16, sd * 0.10, -0.16), (0.27, sd * 0.13, -0.20), (0.37, sd * 0.11, -0.13), (0.41, sd * 0.07, -0.03))]
        b.chain(q, [0.030 * H, 0.030 * H, 0.026 * H, 0.018 * H, 0.006 * H], "head", "tusk")
        b.limb(hc + H * np.array((-0.05, sd * 0.10, 0.03)), hc + H * np.array((-0.09, sd * 0.15, -0.09)), 0.035 * H, 0.02 * H, "head", "ear", k=0.02 * H)
    b.ball(hc + H * np.array((-0.03, 0, 0.09)), np.array((0.10, 0.085, 0.085)) * H, "head", "head", k=0.05 * H)
    skirt(b, H, 0.52, 0.28, 0.155, 0.40)


def _wolf(c, p, n, m):
    c = mix(c, hexc("777c8a"), step(0.35, 0.85, n[:, 2] + (fbm(p, 7, 44) - 0.5) * 0.8) * (1 - m("muzzle")) * 0.75)
    c = mix(c, hexc("f4f6f8"), m("muzzle", "ruff") * 0.8)
    c = mix(c, hexc("6d717d"), m("tailtip") * 0.8)
    return c


def wolf_more(s, b, H):
    n0, n1 = b.bones["neck1"][0], b.bones["neck2"][0]
    b.ball((n0 + n1) / 2 + np.array([0, 0, -0.01]) * H, np.array((0.19, 0.165, 0.20)) * H, "neck1", "ruff", k=0.06 * H)


def hare_more(s, b, H):
    for sd in (-1, 1):
        e0 = s.hc + np.array([-0.10, sd * 0.08, 0.13]) * H
        e1 = e0 + np.array([-0.22, sd * 0.05, 0.36]) * H
        b.limb(e0, (e0 + e1) / 2, 0.035 * H, 0.055 * H, "head", "ear", k=0.02 * H, flat=0.55)
        b.limb((e0 + e1) / 2, e1, 0.055 * H, 0.022 * H, "head", "eartip", k=0.02 * H, flat=0.55)


def _hare(c, p, n, m):
    return mix(c, hexc("2c2a2e"), m("eartip") * 1.0)


# ------------------------------------------------------------------ desert, dunes
def _shale(c, p, n, m):
    c = mix(c, hexc("33251e"), m("head") * step(0.030, 0.018, np.abs(p[:, 1])) * 0.9)
    c = mix(c, hexc("f6efe2"), m("shin") * step(0.02, 0.05, p[:, 2]) * step(0.40, 0.34, p[:, 2]))
    return c


def _fox(c, p, n, m):
    c = mix(c, hexc("f7ecd8"), m("muzzle") * step(0.1, -0.3, n[:, 2]))
    return c


def _walker(c, p, n, m):
    c = mix(c, hexc("8a5a36"), step(1.75, 2.15, p[:, 2] + (fbm(p, 4, 51) - 0.5) * 0.5) * (1 - m("head", "muzzle", "neck")) * 0.85)
    c = mix(c, hexc("7a4f31"), m("beard") * 1.0)
    return c


def walker_more(s, b, H):
    n0, n1, n2 = (b.bones[k][0] for k in ("neck1", "neck2", "head"))
    for t in (0.1, 0.35, 0.6, 0.85):
        q = n0 + (n1 - n0) * t
        b.limb(q + np.array([0.02, 0, -0.05]) * H, q + np.array([0.04, 0, -0.15]) * H, 0.035 * H, 0.008 * H, "neck1", "beard", k=0.02 * H)
    b.ball(n2 + np.array([-0.03, 0, 0.05]) * H, np.array((0.05, 0.035, 0.035)) * H, "head", "beard", k=0.02 * H)


# ------------------------------------------------------------------ canyon, highlands
def goat_more(s, b, H):
    t = np.linspace(0, 1, 9)
    a = 2.0 - t * 4.6                                # a horn that curls back, down and forward again
    r = 0.20 * (1 - 0.35 * t)
    pts = [(0.20 - 0.20 * np.cos(0) - 0.17 + 0.17 + r[i] * -np.cos(a[i]) * 0.95 - 0.10, 0.055 + 0.13 * t[i], 0.0 + r[i] * np.sin(a[i]) - 0.165) for i in range(9)]
    horned(pts, list(np.linspace(0.048, 0.012, 9)))(s, b, H)
    b.limb(s.hc + np.array([0.04, 0, -0.06]) * H, s.hc + np.array([0.04, 0, -0.19]) * H, 0.028 * H, 0.006 * H, "head", "beard", k=0.02 * H)


def _goat(c, p, n, m):
    c = mix(c, hexc("efe3cf"), m("thigh", "tail") * step(-0.42, -0.50, p[:, 0]))
    c = mix(c, hexc("e5d6bd"), m("beard", "muzzle") * 0.9)
    c = mix(c, hexc("3a2a22"), step(0.02, 0.0, np.abs(p[:, 1]) - 0.02) * step(0.7, 0.95, n[:, 2]) * (1 - m("horn", "head")) * 0.7)
    return c


def ox_more(s, b, H):
    horned([(0.0, 0.05, 0.0), (-0.01, 0.17, -0.02), (-0.03, 0.29, 0.02), (-0.05, 0.35, 0.12)], [0.036, 0.032, 0.022, 0.006])(s, b, H)
    skirt(b, H, 0.52, 0.27, 0.165, 0.46)
    b.ball(s.hc + np.array([0.02, 0, 0.07]) * H, np.array((0.08, 0.075, 0.045)) * H, "head", "fringe", k=0.03 * H)


def _ox(c, p, n, m):
    st = noise(p * A(1, 1, 0.14), 20, 61)
    c = c * (0.72 + 0.56 * st)[:, None]
    c = mix(c, hexc("c9905c"), step(0.5, 1.0, n[:, 2]) * 0.45 * (1 - m("horn", "muzzle")))
    c = mix(c, hexc("d8cdb6"), m("horn") * 1.0)
    k = m("horn") * step(0.30, 0.42, np.abs(p[:, 1]))
    return mix(c, hexc("2f2823"), k)


# ------------------------------------------------------------------ forest
def deer_more(s, b, H):
    hc = s.hc + s.up * s.o["head"][2] * H * 0.7
    for sd in (-1, 1):
        v = lambda x, y, z: hc + H * np.array((x, sd * y, z))
        b.chain([v(-0.02, 0.03, 0), v(-0.09, 0.11, 0.12), v(-0.10, 0.22, 0.24), v(-0.02, 0.30, 0.38), v(0.06, 0.28, 0.48)], [0.020 * H, 0.019 * H, 0.016 * H, 0.012 * H, 0.004 * H], "head", "horn")
        for a, e in (((-0.05, 0.07, 0.06), (0.08, 0.10, 0.14)), ((-0.10, 0.20, 0.22), (0.02, 0.20, 0.33)), ((-0.10, 0.22, 0.24), (-0.20, 0.30, 0.36)), ((-0.03, 0.29, 0.37), (-0.13, 0.36, 0.48))):
            b.chain([v(*a), v(*e)], [0.013 * H, 0.004 * H], "head", "horn")


def _deer(c, p, n, m):
    c = mix(c, hexc("f0dfc2"), (m("hide", "thigh") * step(0.66, 0.70, noise(p, 19, 71)) * step(0.0, 0.35, n[:, 2] + 0.15)) * 0.85)
    c = mix(c, hexc("f3e8d4"), m("thigh", "tail") * step(-0.60, -0.68, p[:, 0]))
    return mix(c, hexc("cbb089"), m("horn") * 1.0)


def boar_more(s, b, H):
    for x in np.linspace(-0.35, 0.5, 9):
        z = 1.0 - 0.02 * abs(x) * 3
        b.limb(H * np.array((x, 0, z - 0.05)), H * np.array((x - 0.07, 0, z + 0.065)), 0.045 * H, 0.010 * H, "rear" if x < -0.1 else "front", "mane", k=0.02 * H, flat=0.6)
    for sd in (-1, 1):
        q = s.tip + np.array([-0.07, sd * 0.05, -0.01]) * H
        b.chain([q, q + np.array([0.01, sd * 0.03, 0.03]) * H, q + np.array([-0.015, sd * 0.035, 0.085]) * H], [0.014 * H, 0.012 * H, 0.004 * H], "head", "tusk")


def _boar(c, p, n, m):
    c = mix(c, hexc("1f1815"), m("mane") * 1.0)
    return mix(c, hexc("eadfc8"), m("tusk") * 1.0)


# ------------------------------------------------------------------ wetland, jungle
def mud_more(s, b, H):
    hc = s.hc
    b.ball(s.tip + np.array([-0.06, 0, -0.005]) * H, np.array((0.13, 0.165, 0.12)) * H, "head", "muzzle", k=0.05 * H)
    for sd in (-1, 1):
        b.ball(s.tip + np.array([0.0, sd * 0.055, 0.075]) * H, 0.022 * H, "head", "nostril", k=0.01 * H)
        b.ball(hc + np.array([0.01, sd * 0.065, 0.085]) * H, 0.035 * H, "head", "head", k=0.02 * H)
        b.chain([s.tip + np.array([-0.02, sd * 0.10, -0.05]) * H, s.tip + np.array([0.0, sd * 0.115, 0.03]) * H], [0.017 * H, 0.007 * H], "head", "tusk")


def _mud(c, p, n, m):
    c = mix(c, hexc("b07a72"), m("muzzle") * step(0.3, -0.4, n[:, 2]) * 0.8)
    wet = step(0.45, 0.62, fbm(p, 3.0, 81) + 0.25 * step(0.9, 0.3, p[:, 2]))
    c = mix(c, hexc("4a3a2c"), wet * 0.55 * step(1.3, 0.7, p[:, 2]))
    c = mix(c, hexc("2c2026"), m("nostril") * 1.0)
    return mix(c, hexc("e5d8b8"), m("tusk") * 1.0)


def _cat(c, p, n, m):
    q = p * A(1, 1, 1)
    a = noise(q, 12, 91)
    ring = step(0.060, 0.030, np.abs(a - 0.58))
    c = mix(c, hexc("1c2422"), ring * (1 - m("muzzle", "eye", "nose")) * 0.95)
    c = mix(c, hexc("6a7a66"), step(0.62, 0.68, a) * (1 - m("muzzle", "head")) * 0.6)
    return c


def monkey_more(s, b, H):
    b.ball(s.hc + np.array([-0.02, 0, 0.05]) * H, np.array((0.15, 0.17, 0.16)) * H, "head", "mane", k=0.02 * H)
    b.ball(s.hc + np.array([0.10, 0, 0.02]) * H, np.array((0.09, 0.11, 0.11)) * H, "head", "face", k=0.015 * H)
    for sd in (-1, 1):
        b.ball(s.hc + np.array([0.18, sd * 0.05, 0.055]) * H, 0.022 * H, "head", "eye", hard=True)


def _monkey(c, p, n, m):
    c = mix(c, hexc("e8b54a"), m("mane") * 1.0)
    c = mix(c, hexc("6f86ab"), m("face", "muzzle") * 1.0)
    c = mix(c, hexc("e8b54a"), m("tailtip") * step(-0.72, -0.9, p[:, 0]))
    return c


# ------------------------------------------------------------------ crawlers
def scales(hide, belly, back, bands=None, band_n=9, spots=None, head=None, S=1.0, legs=None, extra=None, grain=0.20):
    def fn(p, n, m):
        c = np.tile(hexc(hide), (len(p), 1))
        c = mix(c, hexc(back), step(0.2, 0.9, n[:, 2] + (fbm(p, 12 / S, 101) - 0.5) * 0.6))
        if bands:
            k = np.sin(p[:, 0] / S * TAU * band_n + (noise(p, 8 / S, 102) - 0.5) * 3)
            c = mix(c, hexc(bands), step(0.35, 0.75, k) * step(-0.3, 0.2, n[:, 2]) * (1 - m("head", "leg", "foot")) * 0.85)
        if spots:
            c = mix(c, hexc(spots), step(0.63, 0.69, noise(p, 34 / S, 103)) * step(-0.2, 0.3, n[:, 2]))
        if legs:
            c = mix(c, hexc(legs), m("leg", "foot") * 1.0)
        if head:
            c = mix(c, hexc(head), m("head") * 1.0)
        c = mix(c, hexc(belly), step(-0.25, -0.6, n[:, 2]))
        c = c * (1 + (noise(p, 70 / S, 104) - 0.5) * grain * 2)[:, None]
        if extra:
            c = extra(c, p, n, m)
        return eyes(c, p, m)
    return fn


def plates(rows, size, part="plate", tail=True):
    """knobs of bone along its back"""
    def fn(s, b, S):
        z = s.o["z"] * S
        bl, bw, bh = np.array(s.o["body"]) * S
        for x in np.linspace(bl * 0.85, -bl * 0.95, rows):
            bn = "chest" if x > bl * 0.35 else "hips" if x < -bl * 0.35 else "mid"
            w = np.sqrt(max(0.0, 1 - (x / (bl * 1.1)) ** 2))
            for y in (-0.62, -0.22, 0.22, 0.62):
                b.ball((x, y * bw * w, z + bh * w * np.sqrt(1 - y * y * 0.9)), np.array((1.1, 0.9, 0.75)) * size * S, bn, part, hard=True)
        if tail:
            for i, t in enumerate(s.tails[:4]):
                a = b.bones[t][0]
                for j in (0.0, 0.5):
                    q = a + np.array([-0.10 * S * j, 0, 0.030 * S * (1 - 0.18 * i)])
                    for y in (-1, 1):
                        b.ball(q + np.array([0, y * 0.018 * S * (1 - 0.2 * i), 0]), size * S * (0.8 - 0.14 * i), t, part, hard=True)
    return fn


def crest(h, part="crest"):
    def fn(s, b, S):
        z = s.o["z"] * S
        bl, bw, bh = np.array(s.o["body"]) * S
        for x in np.linspace(s.head_at[0] - 0.02 * S, -bl * 1.0, 13):
            bn = "neck" if x > bl else "chest" if x > bl * 0.35 else "hips" if x < -bl * 0.35 else "mid"
            k = 0.55 + 0.45 * np.sin(np.pi * np.clip((x + bl) / (s.head_at[0] + bl), 0, 1))
            b.limb((x, 0, z + bh * 0.8), (x - 0.02 * S, 0, z + bh * 0.9 + h * S * k), 0.010 * S, 0.002 * S, bn, part, k=0.004 * S, flat=0.6)
        b.ball(s.head_at + np.array((0.02, 0, -0.030)) * S, np.array((0.030, 0.008, 0.028)) * S, "head", "flap", k=0.006 * S)
    return fn


def turtle_more(s, b, S):
    b.ball((0, 0, s.o["z"] * S + 0.03 * S), np.array((0.33, 0.27, 0.125)) * S, "mid", "shell", k=0.01 * S, hard=True)


def _turtle(c, p, n, m):
    a = np.minimum(np.abs(np.sin(p[:, 0] * 15)), np.abs(np.sin(p[:, 1] * 13 + 0.8)))
    c = mix(c, hexc("6a5a30"), m("shell") * 1.0)
    c = mix(c, hexc("b9974e"), m("shell") * step(0.5, 0.9, a + (noise(p, 9, 111) - 0.5) * 0.4) * 0.8)
    c = mix(c, hexc("2f2a1c"), m("shell") * step(0.22, 0.10, a))
    return mix(c, hexc("d9c48a"), m("shell") * step(0.10, 0.02, p[:, 2] - 0.06))


def _ember(c, p, n, m):
    a = np.abs(noise(p, 17, 121) - 0.5)
    k = step(0.035, 0.012, a) * step(-0.1, 0.4, n[:, 2]) * (1 - m("leg", "foot", "eye"))
    return mix(c, hexc("ff7a2a"), k)


def _log(c, p, n, m):
    return mix(c, hexc("39402a"), m("plate") * 1.0)


# ------------------------------------------------------------------ birds
def plume(body, breast=None, wing=None, wtip=None, head=None, neck=None, beak="3a332c", leg="4a3d33", tail=None, under=None, span=1.6, bars=None, face=None, extra=None):
    def fn(p, n, m):
        c = np.tile(hexc(body), (len(p), 1))
        if breast:
            c = mix(c, hexc(breast), m("body", "breast") * step(0.25, -0.35, n[:, 2]))
        if wing:
            c = mix(c, hexc(wing), m("wing", "arm", "finger") * 1.0)
        y = np.abs(p[:, 1]) / (span / 2)
        if bars:
            c = mix(c, hexc(bars), m("wing", "tail") * step(0.1, 0.5, np.sin(p[:, 0] * 60 / span + 1.0)) * 0.6)
        if wtip:
            sh = m("wing") * step(0.50, 0.62, y + (np.sin(y * 60) * 0.02)) + m("finger") * 1.0
            c = mix(c, hexc(wtip), np.clip(sh, 0, 1))
        if tail:
            c = mix(c, hexc(tail), m("tail") * 1.0)
        c = c * (1 + (noise(p, 40 / span, 131) - 0.5) * 0.22)[:, None]
        if neck:
            c = mix(c, hexc(neck), m("neck") * 1.0)
        if head:
            c = mix(c, hexc(head), m("head") * 1.0)
        c = mix(c, hexc(beak), m("beak") * 1.0)
        c = mix(c, hexc(leg), m("leg", "foot") * 1.0)
        if extra:
            c = extra(c, p, n, m)
        return eyes(c, p, m)
    return fn


def _rose(c, p, n, m):
    b = m("beak") * 1.0
    return mix(c, hexc("26201f"), b * step(0.0, 0.3, p[:, 0] - 0.335) if True else b)


def _heron(c, p, n, m):
    return mix(c, hexc("232a38"), m("crest") * 1.0)


def heron_more(s, b, S, air):
    h = b.bones["head"][0]
    b.limb(h + np.array([-0.01, 0, 0.035]) * S, h + np.array([-0.17, 0, 0.005]) * S, 0.014 * S, 0.004 * S, "head", "crest", k=0.01 * S)


def _flare(c, p, n, m):
    y = np.abs(p[:, 1])
    c = mix(c, hexc("f0c03c"), m("wing") * step(0.10, 0.15, y) * step(0.30, 0.25, y))
    c = mix(c, hexc("2460b8"), m("wing") * step(0.25, 0.30, y))
    c = mix(c, hexc("2460b8"), m("tail") * step(-0.34, -0.44, p[:, 0]))
    return mix(c, hexc("f4ead8"), m("head") * step(0.0, 0.02, p[:, 0] - 0.20) * (n[:, 2] < 0.6))


def _owl(c, p, n, m):
    c = mix(c, hexc("f2e6cf"), m("head", "face") * step(0.1, 0.6, n[:, 0]))
    return mix(c, hexc("6a5138"), (1 - m("beak", "eye")) * step(0.60, 0.67, noise(p, 22, 141)) * step(-0.2, 0.4, n[:, 2]) * 0.8)


def tail_streamer(s, b, S, air):
    t = b.bones["tail"][0]
    b.sheet([[t + np.array([-0.55 * d, y * 0.05 * (1 - 0.7 * d), 0]) * S for d in np.linspace(0, 1, 5)] for y in (-1, 0, 1)], "tail", "tail")


def plumes(s, b, S, air):
    """a runner's loose tail of plumes"""
    t = b.bones["tail"][0]
    for y in (-0.5, 0.0, 0.5):
        b.limb(t, t + np.array([-0.17, y * 0.16, 0.05 - 0.10 * abs(y)]) * S, 0.050 * S, 0.022 * S, "tail", "tail", k=0.03 * S)


# ------------------------------------------------------------------ the odd ones
class Frog(Quad):
    """sits folded up, and leaps"""

    def __init__(self, paint):
        super().__init__(H=0.13, L=0.55, w=0.30, chest=(0.48, 0.42, 0.36), rump=(0.42, 0.34, 0.30), belly=(0.5, 0.42, 0.33), neck=0.12, neck_up=10, neck_r=(0.35, 0.34), head=(0.42, 0.40, 0.28), muzzle=(0.10, 0.28, 0.20),
                         nose_down=12, ear=(0, 0, 0, 0), leg_r=(0.13, 0.085, 0.06), thigh=(0.28, 0.16, 0.20), paw=(0.16, 0.12, 0.05), tail=(0.05, 0.05, 0.03, -20), eye=0.10, paint=paint, res=90, k=0.10)
        self.moves = [("idle", 4, 3.0, "pingpong"), ("walk", 6, 0, "loop")]
        self.cycle = {"walk": 0.55}
        self.more = lambda s, b, H: [b.ball(s.hc + np.array([0.12, sd * 0.24, 0.26]) * H, 0.13 * H, "head", "eye2", hard=True) for sd in (-1, 1)]

    def pose(self, move, f, n):
        b = self.b
        H = 0.13
        P = {}
        t = f / n
        up = 0.0 if move == "idle" else max(0.0, np.sin(np.pi * t)) * 1.5
        pitch = 0.42 if move == "idle" else 0.42 + 0.35 * np.cos(np.pi * t) * (up > 0)
        M = mat_(rot(pitch), b.bones["rear"][0], up * H)
        P["rear"] = P["front"] = M
        P["neck1"] = rot(-0.15 + (0.05 * f if move == "idle" else 0))
        from body import at, reach
        for k, (h, kn, fo, bend) in self.legs.items():
            h2 = at(M, h)
            if up > 0.05:
                f2 = h2 + (np.array([-0.55, 0, -0.65]) if k[1] == "R" else np.array([0.35, 0, -0.45])) * H * (1.25 if t < 0.5 and k[1] == "R" else 0.8)
            else:
                f2 = fo + np.array([0.25 if k[1] == "R" else 0.05, 0, 0]) * H
            mu, ml, _, _ = reach(h, kn, fo, h2, f2, bend)
            P[k + "u"], P[k + "l"] = mu, ml
        return P


def mat_(R, pv, dz):
    from body import mat
    return mat(R, pv, np.asarray(pv, float) + np.array([0, 0, dz]))


class Seal:
    """a bag of blubber on flippers"""

    def __init__(self, S, paint):
        self.S, self.paint = S, paint
        self.moves = [("idle", 4, 1.5, "pingpong"), ("walk", 6, 0, "loop"), ("lie", 2, 0.8, "pingpong")]
        self.cycle = {"walk": 0.55 * S / 1.9}

    def build(self, move):
        if getattr(self, "b", None):
            return self.b
        from body import Body
        S = self.S
        b = self.b = Body(130)
        b.bone("root", (0, 0, 0))
        b.bone("hip", (-0.20 * S, 0, 0.10 * S), "root")
        b.bone("chest", (0.02 * S, 0, 0.11 * S), "root")
        b.bone("neck", (0.20 * S, 0, 0.14 * S), "chest")
        b.bone("head", (0.34 * S, 0, 0.19 * S), "neck")
        b.bone("end", (-0.38 * S, 0, 0.055 * S), "hip")
        k = 0.06 * S
        b.ball((0.08 * S, 0, 0.125 * S), np.array((0.22, 0.125, 0.125)) * S, "chest", k=k)
        b.ball((-0.14 * S, 0, 0.105 * S), np.array((0.24, 0.11, 0.105)) * S, "hip", k=k)
        b.limb((-0.28 * S, 0, 0.08 * S), (-0.42 * S, 0, 0.045 * S), 0.065 * S, 0.03 * S, "hip", k=k)
        b.limb((0.18 * S, 0, 0.14 * S), (0.34 * S, 0, 0.19 * S), 0.10 * S, 0.065 * S, "neck", k=k)
        b.ball((0.37 * S, 0, 0.20 * S), np.array((0.075, 0.058, 0.056)) * S, "head", "head", k=k * 0.5)
        b.limb((0.41 * S, 0, 0.19 * S), (0.45 * S, 0, 0.18 * S), 0.036 * S, 0.026 * S, "head", "muzzle", k=0.02 * S)
        b.ball((0.475 * S, 0, 0.188 * S), 0.012 * S, "head", "nose", hard=True)
        for s, n in ((1, "L"), (-1, "R")):
            b.ball((0.415 * S, s * 0.036 * S, 0.222 * S), 0.011 * S, "head", "eye", hard=True)
            b.bone("f" + n, (0.12 * S, s * 0.10 * S, 0.07 * S), "chest")
            b.limb((0.12 * S, s * 0.09 * S, 0.06 * S), (0.04 * S, s * 0.20 * S, 0.018 * S), 0.035 * S, 0.018 * S, "f" + n, "fin", k=0.02 * S)
            b.limb((-0.41 * S, 0, 0.045 * S), (-0.52 * S, s * 0.055 * S, 0.02 * S), 0.022 * S, 0.014 * S, "end", "fin", k=0.02 * S)
        b.mesh()
        b.paint(self.paint)
        return b

    def pose(self, move, f, n):
        S = self.S
        q = f / max(n - 1, 1)
        if move == "lie":
            return {"neck": rot(-0.42 + 0.02 * q, 0.2), "head": rot(-0.1, 0.2)}
        if move == "idle":
            return {"chest": rot(0.18), "neck": rot(0.42 + 0.05 * q, 0.15 * (q - 0.5)), "head": rot(-0.45, 0.5 * (q - 0.5))}
        p = TAU * f / n                    # it heaves itself along
        a = np.sin(p)
        return {"chest": (rot(0.16 + 0.12 * a), (0.02 * S * np.cos(p), 0, 0.02 * S * max(0, a))), "hip": (rot(-0.14 * a), (0.02 * S * np.cos(p), 0, 0.03 * S * max(0, -a))), "neck": rot(0.25 - 0.12 * a), "head": rot(-0.3),
                "fL": rot(0, 0.4 * np.cos(p)), "fR": rot(0, -0.4 * np.cos(p))}


class Whale:
    """only what comes up: the back rolls over out of the sea, it breathes, the tail follows it down"""

    def __init__(self, S, paint):
        self.S, self.paint = S, paint
        self.moves = [("swim", 14, 3.2, "once")]
        self.cycle = {}
        self.cut = 0.0

    def build(self, move):
        if getattr(self, "b", None):
            return self.b
        from body import Body
        S = self.S
        b = self.b = Body(170)
        self.n = 9
        xs = np.linspace(0.5, -0.5, self.n + 1) * S
        rad = np.array([0.035, 0.085, 0.105, 0.110, 0.105, 0.090, 0.068, 0.045, 0.028, 0.018]) * S
        for i in range(self.n):
            b.bone("s%d" % i, (xs[i], 0, 0))
            b.limb((xs[i], 0, 0), (xs[i + 1], 0, 0), rad[i], rad[i + 1], "s%d" % i, "hide", k=0.03 * S)
        b.limb((-0.17 * S, 0, 0.07 * S), (-0.24 * S, 0, 0.125 * S), 0.030 * S, 0.006 * S, "s6", "fin", k=0.02 * S, flat=0.5)
        for s in (-1, 1):
            b.limb((-0.47 * S, 0, 0), (-0.55 * S, s * 0.13 * S, 0), 0.020 * S, 0.006 * S, "s8", "fluke", k=0.01 * S)
            b.limb((-0.50 * S, 0, 0), (-0.55 * S, s * 0.13 * S, 0), 0.016 * S, 0.006 * S, "s8", "fluke", k=0.01 * S)
        b.ball((0.34 * S, 0, 0.088 * S), 0.012 * S, "s1", "hole", k=0.01 * S)
        b.mesh()
        b.paint(self.paint)
        self.xs = xs
        return b

    def pose(self, move, f, n):
        from body import mat
        S = self.S
        t = f / (n - 1)
        # it goes along an arch that just clears the water: where along it each piece is now
        P = {}
        R = 0.62 * S
        def pt(s):
            a = (s + (0.62 - 1.35 * t) * -1.0 * S) / R
            return np.array([R * np.sin(a) - R * np.sin(0), 0, R * np.cos(a) - R + 0.045 * S]), a
        lift = 0.0
        for i in range(self.n):
            q, a = pt(self.xs[i])
            P["s%d" % i] = mat(rot(-a), (self.xs[i], 0, 0), q)
        # (the ground point stays under the top of the arch)
        return P


# ------------------------------------------------------------------ the list
def Q(**kw):
    return lambda: Quad(**kw)


KINDS = {
    # grassland
    "reedhorn": dict(make=Q(H=0.95, L=0.78, chest=(0.22, 0.14, 0.225), rump=(0.21, 0.135, 0.19), belly=(0.28, 0.135, 0.165), tuck=0.03, neck=0.50, neck_up=55, leg_r=(0.075, 0.030, 0.020), tail=(0.20, 0.022, 0.016, -70),
        more=horned([(0.0, 0.03, 0.0), (0.05, 0.055, 0.12), (0.10, 0.10, 0.24), (0.07, 0.085, 0.36), (0.03, 0.065, 0.42)], [0.022, 0.021, 0.018, 0.012, 0.004]),
        paint=coat("b8703a", belly="f2ead8", back="96552c", legs="c68c58", muzzle="5b3a29", tip="2a1d18", H=0.95, extra=over(_reed, horns(H=0.95))))),
    "drumback": dict(make=Q(H=1.45, hip=0.90, L=0.82, w=0.12, chest=(0.30, 0.19, 0.31), rump=(0.24, 0.165, 0.23), belly=(0.34, 0.185, 0.235), bow=0.10, hump=(0.28, 0.90, 0.22, 0.12, 0.13), neck=0.36, neck_up=8, neck_r=(0.19, 0.12), head=(0.14, 0.085, 0.105),
        muzzle=(0.16, 0.065, 0.058), nose_down=52, ear=(0.10, 0.028, 15, 0.9), leg_r=(0.095, 0.042, 0.030), tail=(0.46, 0.022, 0.034, -75), stride=(0.17, 0.30), more=drum_more, moves=[("warn", 4, 3, "pingpong")], fur=[(0.006, (16, 16, 6), 3, None)],
        paint=coat("5a4234", belly="4a362c", back="3a2a23", legs="2c211d", muzzle="2a201d", tip="191311", H=1.45, extra=over(_drum, horns("3b322b", "8a7860", 1.45))))),
    "tallneck": dict(make=Q(H=2.55, hip=0.88, L=0.56, w=0.085, chest=(0.20, 0.115, 0.215), rump=(0.17, 0.11, 0.165), belly=(0.22, 0.115, 0.165), tuck=0.03, neck=0.98, neck_up=62, neck_r=(0.098, 0.042), head=(0.075, 0.042, 0.050), muzzle=(0.095, 0.030, 0.024), nose_down=30,
        ear=(0.07, 0.018, 25, 0.9), leg_r=(0.065, 0.027, 0.019), thigh=(0.09, 0.058, 0.13), paw=(0.028, 0.024, 0.022), tail=(0.36, 0.012, 0.016, -78), eye=0.009, high=True, stride=(0.17, 0.27), lift=(0.06, 0.11), res=170, sleepy=0.78, more=tall_more, k=0.035,
        paint=coat("e3c48c", belly="f2e4c4", legs="eedbb4", muzzle="c9a06c", tip="3a261c", feet="3f3027", H=2.55, grain=0.08, extra=_tall))),
    "goldhound": dict(make=Q(H=0.72, L=0.86, chest=(0.21, 0.125, 0.225), rump=(0.19, 0.115, 0.165), belly=(0.27, 0.11, 0.145), tuck=0.05, neck=0.36, neck_up=38, neck_r=(0.11, 0.085), head=(0.13, 0.088, 0.090), muzzle=(0.15, 0.052, 0.036), nose_down=10,
        ear=(0.15, 0.058, 74, 0.35), leg_r=(0.070, 0.036, 0.026), paw=(0.046, 0.034, 0.028), tail=(0.44, 0.030, 0.052, -52), stride=(0.24, 0.46), eye=0.016, tail_up_run=35, sleepy=0.8,
        paint=coat("c98f45", belly="a87238", back="a8722f", muzzle="2b211c", tip="f6efdf", feet="3a2c24", H=0.72, extra=_hound))),
    "strider": dict(make=lambda: Bird(S=1.55, fly=False, body=(0.235, 0.135, 0.145), lean=6, leg=0.60, leg_r=(0.075, 0.021, 0.017), neck=[(0.20, 0.10), (0.19, 0.28), (0.24, 0.46)], neck_r=(0.055, 0.027), head=(0.050, 0.033, 0.034), beak=(0.065, 0.017, 0.007), beak_down=10, tail=(0.20, 0.13), stride=0.17, foot=0.07, more=plumes,
        paint=plume("4a4038", breast="6b5a4a", wing="362e2a", head="c96f4a", neck="d8a27c", beak="4a3d33", leg="b58a6a", tail="efe4d0", span=1.5))),
    # snow
    "woolhorn": dict(make=Q(H=3.0, hip=0.86, L=0.68, w=0.13, chest=(0.27, 0.19, 0.28), rump=(0.23, 0.175, 0.23), belly=(0.30, 0.19, 0.24), hump=(0.26, 0.92, 0.17, 0.115, 0.11), neck=0.25, neck_up=14, neck_r=(0.17, 0.125), head=(0.13, 0.095, 0.115), muzzle=(0.13, 0.062, 0.036),
        nose_down=72, ear=(0, 0, 0, 0), leg_r=(0.095, 0.062, 0.055), thigh=(0.12, 0.085, 0.17), paw=(0.062, 0.058, 0.040), tail=(0.24, 0.030, 0.020, -80), eye=0.010, stride=(0.13, 0.19), lift=(0.05, 0.07), run="trot", res=150, sleepy=0.6, bow=0.13,
        more=wool_more, moves=[("warn", 4, 2, "pingpong")], fur=[(0.008, (14, 14, 4), 5, None)],
        paint=coat("6f4d38", belly="4b352a", back="8f6d52", feet="3a2f2a", muzzle="5a4033", H=3.0, grain=0.10, extra=_wool))),
    "palewolf": dict(make=Q(H=0.88, L=0.80, chest=(0.25, 0.165, 0.275), rump=(0.225, 0.15, 0.225), belly=(0.29, 0.15, 0.205), tuck=0.03, neck=0.34, neck_up=32, neck_r=(0.175, 0.14), head=(0.145, 0.112, 0.108), muzzle=(0.135, 0.055, 0.036), nose_down=10,
        ear=(0.11, 0.036, 78, 0.25), leg_r=(0.085, 0.044, 0.034), paw=(0.046, 0.034, 0.026), tail=(0.46, 0.065, 0.060, -52), stride=(0.24, 0.45), eye=0.014, tail_up_run=35, sleepy=0.8, more=wolf_more, fur=[(0.014, (13, 13, 7), 6, None)],
        paint=coat("dfe4ea", belly="f5f7f9", back="8f95a3", feet="c8ccd4", nose="1e1c20", H=0.86, grain=0.10, extra=_wolf))),
    "snowhare": dict(make=Q(H=0.30, hip=1.02, L=0.66, w=0.16, chest=(0.27, 0.20, 0.28), rump=(0.34, 0.25, 0.36), belly=(0.33, 0.22, 0.28), neck=0.28, neck_up=45, neck_r=(0.19, 0.15), head=(0.20, 0.14, 0.15), muzzle=(0.08, 0.09, 0.07), nose_down=18, ear=(0, 0, 0, 0),
        leg_r=(0.10, 0.06, 0.05), thigh=(0.22, 0.12, 0.24), paw=(0.10, 0.055, 0.04), tail=(0.12, 0.09, 0.07, 20), eye=0.035, hop=True, squat=0.20, bow=0.02, stride=(0.30, 0.75), lift=(0.10, 0.30), more=hare_more, res=110, k=0.08,
        paint=coat("eef1f5", belly="ffffff", back="d9dfe8", feet="e6eaf0", nose="5a4a4c", H=0.30, grain=0.07, extra=_hare))),
    # desert and dunes
    "shalebuck": dict(make=Q(H=1.18, L=0.80, neck=0.46, neck_up=50, chest=(0.24, 0.15, 0.245), ear=(0.11, 0.030, 45, 0.7), tail=(0.34, 0.016, 0.030, -76),
        more=horned([(0.0, 0.03, 0.0), (0.10, 0.045, 0.17), (0.23, 0.065, 0.33), (0.40, 0.08, 0.46)], [0.024, 0.021, 0.015, 0.005]),
        paint=coat("d6c9b0", belly="f5efe2", back="b8a78d", legs="4a382d", muzzle="33251e", tip="2a1f1a", tail="4a382d", H=1.18, extra=over(_shale, horns("3a322c", "7a6c5c", 1.18))))),
    "dustfox": dict(make=Q(H=0.38, L=0.92, chest=(0.22, 0.135, 0.215), rump=(0.20, 0.125, 0.185), belly=(0.29, 0.125, 0.165), tuck=0.03, neck=0.32, neck_up=42, neck_r=(0.12, 0.10), head=(0.155, 0.125, 0.115), muzzle=(0.15, 0.055, 0.028), nose_down=14, ear=(0.34, 0.085, 70, 0.42),
        leg_r=(0.070, 0.038, 0.030), paw=(0.05, 0.036, 0.03), tail=(0.74, 0.055, 0.100, -42), stride=(0.24, 0.48), eye=0.024, tail_up_run=12, sleepy=0.85, res=120,
        paint=coat("dca96c", belly="f8ecd6", back="c08a50", feet="7a5738", tip="4a3327", ears="f3d9b4", H=0.38, grain=0.10, extra=_fox))),
    "dunewalker": dict(make=Q(H=1.95, hip=0.97, L=0.64, w=0.105, chest=(0.21, 0.135, 0.21), rump=(0.18, 0.125, 0.18), belly=(0.27, 0.145, 0.185), tuck=0.03, hump=(-0.05, 0.99, 0.20, 0.095, 0.145), neck=0.62, neck_up=40, neck_r=(0.095, 0.055), head=(0.095, 0.052, 0.058),
        muzzle=(0.11, 0.040, 0.034), nose_down=8, ear=(0.06, 0.018, 70, 0.4), leg_r=(0.070, 0.036, 0.024), paw=(0.046, 0.042, 0.024), tail=(0.26, 0.014, 0.020, -72), eye=0.010, stride=(0.21, 0.30), run="trot", res=150, sleepy=0.85, more=walker_more, k=0.04,
        paint=coat("9d6438", belly="c99d6b", back="7d4b2b", feet="5c4230", H=1.95, grain=0.09, extra=_walker))),
    "sidewinder": dict(make=lambda: Snake(1.15, 0.028, scales("d9a566", "f0d9ae", "c98f50", bands="7d4a2a", band_n=11, S=1.15))),
    "sandmonitor": dict(make=lambda: Crawler(len=1.45, paint=scales("c69c62", "efdcb4", "a97b45", bands="6a4a2e", band_n=12, spots="ecd29a", S=1.45))),
    # canyon and highlands
    "cliffgoat": dict(make=Q(H=0.98, L=0.72, chest=(0.245, 0.17, 0.265), rump=(0.22, 0.155, 0.225), belly=(0.28, 0.165, 0.205), neck=0.36, neck_up=48, neck_r=(0.135, 0.095), head=(0.115, 0.072, 0.085), muzzle=(0.13, 0.050, 0.038), nose_down=36, ear=(0.08, 0.024, 10, 0.9),
        leg_r=(0.085, 0.042, 0.032), tail=(0.12, 0.030, 0.018, -30), more=goat_more, moves=[("warn", 4, 3, "pingpong")],
        paint=coat("9a7454", belly="d9c6a8", back="785640", legs="5b4234", H=0.98, extra=over(_goat, horns("7a6650", "b8a284", 0.98))))),
    "plateback": dict(make=lambda: Crawler(len=0.95, body=(0.21, 0.085, 0.055), head=(0.07, 0.042, 0.030), tail=(0.40, 0.050, 0.010), jaw=(0.035, 0.026, 0.018), more=plates(6, 0.020), res=170,
        paint=scales("a85a3c", "e0b48c", "8f4630", S=0.95, extra=lambda c, p, n, m: mix(c, hexc("d68a5c"), m("plate") * (0.5 + 0.5 * step(0.2, 0.8, n[:, 2])))))),
    "moorhare": dict(make=Q(H=0.30, hip=1.02, L=0.66, w=0.16, chest=(0.27, 0.20, 0.28), rump=(0.34, 0.25, 0.36), belly=(0.33, 0.22, 0.28), neck=0.28, neck_up=45, neck_r=(0.19, 0.15), head=(0.20, 0.14, 0.15), muzzle=(0.08, 0.09, 0.07), nose_down=18, ear=(0, 0, 0, 0),
        leg_r=(0.10, 0.06, 0.05), thigh=(0.22, 0.12, 0.24), paw=(0.10, 0.055, 0.04), tail=(0.12, 0.09, 0.07, 20), eye=0.035, hop=True, squat=0.20, bow=0.02, stride=(0.30, 0.75), lift=(0.10, 0.30), more=hare_more, res=110, k=0.08,
        paint=coat("a07a55", belly="e6d5b8", back="7d5c3f", feet="b08a64", nose="5a4a4c", H=0.30, grain=0.07, extra=_hare))),
    "shagox": dict(make=Q(H=1.42, hip=0.95, L=0.84, w=0.125, chest=(0.285, 0.19, 0.285), rump=(0.25, 0.18, 0.25), belly=(0.34, 0.195, 0.235), neck=0.30, neck_up=14, neck_r=(0.17, 0.125), head=(0.135, 0.088, 0.10), muzzle=(0.13, 0.062, 0.056), nose_down=42, ear=(0.10, 0.028, 0, 0.9),
        leg_r=(0.085, 0.048, 0.038), tail=(0.44, 0.020, 0.040, -80), stride=(0.15, 0.26), bow=0.10, more=ox_more, moves=[("warn", 4, 2.5, "pingpong")], fur=[(0.010, (20, 20, 5), 8, None)],
        paint=coat("9c5a32", belly="6d3c24", back="b06e40", muzzle="d9b694", feet="3a2c24", H=1.42, grain=0.08, extra=_ox))),
    # forest
    "crowndeer": dict(make=Q(H=1.34, L=0.76, chest=(0.235, 0.145, 0.245), rump=(0.215, 0.14, 0.20), belly=(0.28, 0.14, 0.18), tuck=0.025, neck=0.50, neck_up=54, neck_r=(0.125, 0.08), leg_r=(0.075, 0.031, 0.021), tail=(0.10, 0.026, 0.02, -40), more=deer_more, res=160,
        paint=coat("9c5a33", belly="e9d6b6", back="7c4327", legs="6d4630", muzzle="4f3527", H=1.34, extra=_deer))),
    "crownhind": dict(make=Q(H=1.15, L=0.78, chest=(0.22, 0.135, 0.23), rump=(0.21, 0.135, 0.195), belly=(0.28, 0.135, 0.175), tuck=0.025, neck=0.50, neck_up=54, neck_r=(0.095, 0.066), leg_r=(0.072, 0.030, 0.020), ear=(0.15, 0.036, 50, 0.7), tail=(0.10, 0.026, 0.02, -40),
        paint=coat("b0703f", belly="efdcc0", back="8f5532", legs="84583a", muzzle="5b3e2c", H=1.15, extra=_deer))),
    "bristleback": dict(make=Q(H=0.84, hip=0.90, L=0.80, w=0.12, chest=(0.27, 0.165, 0.285), rump=(0.23, 0.145, 0.22), belly=(0.32, 0.165, 0.225), neck=0.24, neck_up=-4, neck_r=(0.19, 0.145), head=(0.17, 0.095, 0.115), muzzle=(0.20, 0.072, 0.045), nose_down=24, ear=(0.12, 0.04, 62, 0.4),
        leg_r=(0.085, 0.040, 0.027), tail=(0.24, 0.016, 0.016, -60), stride=(0.17, 0.34), more=boar_more, moves=[("warn", 4, 3.5, "pingpong")], fur=[(0.009, (26, 26, 8), 9, None)],
        paint=coat("7a5d49", belly="66503f", back="5a4436", legs="3b2e27", nose="a0766a", H=0.84, extra=_boar))),
    # wetland
    "mudback": dict(make=Q(H=1.45, hip=0.97, L=0.92, w=0.16, chest=(0.32, 0.25, 0.30), rump=(0.30, 0.245, 0.285), belly=(0.42, 0.285, 0.335), neck=0.30, neck_up=6, neck_r=(0.24, 0.20), head=(0.19, 0.155, 0.155), muzzle=(0.17, 0.125, 0.12), nose_down=18, ear=(0.05, 0.022, 70, 0.5),
        leg_r=(0.11, 0.075, 0.066), thigh=(0.15, 0.10, 0.17), paw=(0.072, 0.066, 0.045), tail=(0.16, 0.025, 0.018, -75), eye=0.014, stride=(0.13, 0.24), lift=(0.05, 0.08), bow=0.16, run="trot", sleepy=0.45, more=mud_more, moves=[("warn", 4, 2.5, "pingpong")],
        paint=coat("7c6468", belly="b98d84", back="5f4d54", feet="463a3c", nose="5a444a", H=1.45, grain=0.07, extra=_mud))),
    "logjaw": dict(make=lambda: Crawler(len=3.9, body=(0.17, 0.065, 0.040), neck=0.05, head=(0.055, 0.040, 0.024), jaw=(0.115, 0.030, 0.016), tail=(0.46, 0.046, 0.007), z=0.052, leg=(0.070, 0.019, 0.012), stride=0.035, wave=0.22, more=plates(8, 0.011), head_up=0.10, res=210, fps=0.8,
        paint=scales("5b6238", "c9c08e", "454c2e", bands="2f3522", band_n=10, S=3.9, extra=_log))),
    "greywader": dict(make=lambda: Bird(S=1.0, body=(0.21, 0.085, 0.10), lean=22, leg=0.58, neck=[(0.17, 0.10), (0.10, 0.26), (0.14, 0.44), (0.20, 0.50)], neck_r=(0.045, 0.022), head=(0.060, 0.030, 0.032), beak=(0.17, 0.016, 0.003), beak_down=6, span=1.75, chord=0.36, neck_fly=[(0.24, 0.02), (0.20, 0.10), (0.30, 0.07)], more=heron_more, tail=(0.12, 0.07), fps=4.5,
        paint=plume("8b97a8", breast="e4e8ec", wing="74839a", wtip="2b3240", head="eef0f2", neck="dfe3e8", beak="d9a13e", leg="6b6a3f", span=1.75, extra=_heron))),
    "reedfrog": dict(make=lambda: Frog(coat("5f9a3c", belly="e8e6b0", back="3f7a2c", H=0.13, feet="6fa84a", nose="3f7a2c", grain=0.1, extra=lambda c, p, n, m: mix(mix(c, hexc("24401c"), step(0.60, 0.66, noise(p, 60, 151)) * step(0, 0.5, n[:, 2])), hexc("e2b23a"), m("eye2") * step(0.5, 0.0, n[:, 2]))))),
    # salt, coast, sea
    "rosewader": dict(make=lambda: Bird(S=1.08, body=(0.205, 0.105, 0.125), lean=10, leg=0.64, leg_r=(0.046, 0.019, 0.016), neck=[(0.18, 0.13), (0.10, 0.27), (0.12, 0.45), (0.21, 0.53), (0.27, 0.50)], neck_r=(0.048, 0.030), head=(0.052, 0.034, 0.038), beak=(0.095, 0.019, 0.006), beak_down=48, span=1.5, chord=0.26, neck_fly=[(0.26, 0.05), (0.40, 0.05), (0.54, 0.03)], tail=(0.10, 0.07), fps=8,
        paint=plume("f58a92", breast="ffb9b4", wing="ea5568", wtip="2a2022", head="ffa3a4", neck="ff9a9e", beak="f6dccb", leg="ef5f78", span=1.5, extra=_rose))),
    "saddleturtle": dict(make=lambda: Crawler(len=1.15, body=(0.26, 0.20, 0.07), neck=0.05, head=(0.085, 0.055, 0.050), jaw=(0.02, 0.035, 0.022), tail=(0.06, 0.03, 0.008), z=0.09, leg=(0.22, 0.040, 0.016), stride=0.07, wave=0.06, more=turtle_more, head_up=0.35, res=120,
        paint=scales("7f8a52", "d9cf9a", "5e6a3c", spots="c9c07e", S=1.15, extra=_turtle))),
    "shoreseal": dict(make=lambda: Seal(1.95, coat("8c8680", belly="c9c1b4", back="625d5b", H=1.0, feet="4a4644", nose="1c191a", grain=0.06, extra=lambda c, p, n, m: mix(c, hexc("4b4645"), step(0.60, 0.68, noise(p, 9, 161)) * 0.7)))),
    "seagull": dict(make=lambda: Bird(S=0.62, body=(0.30, 0.12, 0.13), lean=8, leg=0.20, leg_r=(0.04, 0.016, 0.013), neck=[(0.26, 0.10), (0.32, 0.19)], neck_r=(0.09, 0.062), head=(0.085, 0.062, 0.066), beak=(0.10, 0.022, 0.008), beak_down=14, span=1.9, chord=0.30, sweep=0.22, stride=0.12, neck_fly=[(0.34, 0.04)], tail=(0.20, 0.12), fps=6, flap=0.6, foot=0.06,
        paint=plume("f5f5f2", breast="ffffff", wing="aab4bf", wtip="26272b", head="f7f7f4", beak="e8a92e", leg="e0913a", span=1.18))),
    "deepback": dict(make=lambda: Whale(14.0, lambda p, n, m: mix(mix(np.tile(hexc("3f5363"), (len(p), 1)) * (0.85 + 0.3 * noise(p, 0.9, 171))[:, None], hexc("b9c6c8"), step(0.62, 0.70, noise(p, 1.6, 172)) * 0.5), hexc("20303c"), m("hole", "fluke", "fin") * 0.8))),
    # jungle
    "shadecat": dict(make=Q(H=0.74, hip=0.98, L=1.05, chest=(0.25, 0.155, 0.235), rump=(0.23, 0.15, 0.215), belly=(0.34, 0.145, 0.19), tuck=0.02, neck=0.32, neck_up=24, neck_r=(0.155, 0.13), head=(0.16, 0.125, 0.125), muzzle=(0.075, 0.062, 0.050), nose_down=18, ear=(0.075, 0.036, 72, 0.3),
        leg_r=(0.085, 0.048, 0.038), paw=(0.060, 0.048, 0.030), tail=(0.90, 0.036, 0.034, -48), stride=(0.26, 0.52), lift=(0.06, 0.13), low=0.04, eye=0.017, tail_up_run=18, sleepy=0.8, res=150,
        paint=coat("8a8f70", belly="c2b88e", back="6a7460", muzzle="6a6a58", feet="2a312f", H=0.74, grain=0.06, extra=lambda c, p, n, m: _cat(c, p, n, m)))),
    "leaper": dict(make=Q(H=0.46, hip=0.86, L=0.74, w=0.14, chest=(0.25, 0.17, 0.24), rump=(0.20, 0.15, 0.19), belly=(0.27, 0.15, 0.18), tuck=0.03, neck=0.22, neck_up=40, neck_r=(0.14, 0.13), head=(0.16, 0.14, 0.15), muzzle=(0.05, 0.075, 0.055), nose_down=14, ear=(0, 0, 0, 0), leg_r=(0.085, 0.052, 0.042),
        paw=(0.065, 0.044, 0.030), tail=(1.10, 0.042, 0.036, 34), stride=(0.26, 0.5), eye=0.001, tail_up_run=-20, more=monkey_more, moves=[("sit", 4, 1.6, "pingpong")], res=150,
        paint=coat("7a4a2c", belly="c99a62", back="5c3520", feet="2d3a50", H=0.46, grain=0.10, extra=_monkey))),
    "flarebird": dict(make=lambda: Bird(S=0.62, walk=False, legs_back=False, body=(0.26, 0.11, 0.12), neck=[(0.27, 0.05)], neck_r=(0.10, 0.08), head=(0.095, 0.075, 0.08), beak=(0.10, 0.045, 0.010), beak_down=60, span=1.75, chord=0.34, tail=(0.25, 0.08), fps=9, more=tail_streamer,
        paint=plume("d8402e", breast="e8603a", wing="d8402e", head="d8402e", tail="d8402e", beak="2c2723", span=1.08, extra=_flare))),
    "crestback": dict(make=lambda: Crawler(len=1.35, body=(0.19, 0.055, 0.052), head=(0.062, 0.034, 0.034), jaw=(0.030, 0.024, 0.018), tail=(0.56, 0.036, 0.004), more=crest(0.045), head_up=0.45, res=190,
        paint=scales("6fa23e", "cfd88a", "4f8434", bands="2f5a34", band_n=9, S=1.35, extra=lambda c, p, n, m: mix(mix(c, hexc("e0a24a"), m("crest") * 1.0), hexc("d9683c"), m("flap") * 1.0)))),
    # lava
    "ashlizard": dict(make=lambda: Crawler(len=1.25, body=(0.20, 0.070, 0.048), head=(0.070, 0.042, 0.032), jaw=(0.035, 0.028, 0.018), tail=(0.44, 0.042, 0.006), more=plates(5, 0.015, tail=False), res=150,
        paint=scales("1c191c", "4a3a38", "121013", S=1.25, extra=lambda c, p, n, m: _ember(mix(c, hexc("2b272b"), m("plate") * 1.0), p, n, m))), glow="ff7a2a"),
    # the sky
    "skyhook": dict(make=lambda: Bird(S=1.0, walk=False, legs_back=False, body=(0.33, 0.14, 0.13), neck=[(0.34, 0.03), (0.50, 0.03)], neck_r=(0.10, 0.075), head=(0.085, 0.058, 0.058), beak=(0.09, 0.028, 0.008), beak_down=40, span=3.1, chord=0.46, sweep=0.16, fingers=6, tail=(0.46, 0.20), fan=1.5, fps=3.5, flap=0.45,
        paint=plume("3a2c27", breast="5a4238", wing="4a372f", wtip="221a18", head="c9694a", neck="efe6da", beak="d9c9a8", tail="2e2421", span=2.9))),
    "moorhawk": dict(make=lambda: Bird(S=0.62, walk=False, legs_back=False, body=(0.28, 0.11, 0.115), neck=[(0.26, 0.03)], neck_r=(0.095, 0.072), head=(0.080, 0.060, 0.060), beak=(0.055, 0.024, 0.006), beak_down=45, span=2.0, chord=0.40, fingers=5, tail=(0.34, 0.16), fan=1.2, fps=5, flap=0.55,
        paint=plume("8a5f3e", breast="e6d2b0", wing="7a5236", wtip="33251e", tail="b06a3c", beak="2c2723", bars="5a3d2b", span=1.24))),
    "duskowl": dict(make=lambda: Bird(S=0.62, walk=False, legs_back=False, body=(0.25, 0.13, 0.14), neck=[(0.22, 0.05)], neck_r=(0.13, 0.12), head=(0.12, 0.13, 0.12), beak=(0.03, 0.016, 0.006), beak_down=60, span=1.9, chord=0.44, tail=(0.22, 0.15), fan=1.1, fps=4.5, flap=0.6, eye=0.016,
        paint=plume("b08a5c", breast="f0e2c6", wing="a37c50", wtip="6a4c33", tail="a37c50", beak="2c2723", bars="6a4c33", span=1.18, extra=_owl))),
}
