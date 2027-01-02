#!/usr/bin/env python3
"""Pictures of the vehicle kit for the catalog: every vehicle with a name put together the way the game does it, and every part alone.
  python3 vehicles.py        reads the kit's own lists (vehicle_kind.gd, vehicle_kit.gd) and sheets (pixel/vehicles) -> vehicles/*.png"""
import json, math, os, re
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
LIB = os.path.join(HERE, "..", "game", "pixel", "library")
SHEETS = os.path.join(HERE, "..", "game", "pixel", "vehicles")
MPP, TILT, VIEW = .03, math.radians(35), 2       # fine sheets; the camera's tilt; which of the 32 drawn sides is shown


def const(file, name):
    """a const of a script as data (the lists are written so that this works)"""
    s = open(os.path.join(LIB, file)).read()
    s = s[s.index("const %s := " % name):]
    a = re.search(r"[\[{]", s).start()
    d = 0
    for i in range(a, len(s)):
        d += (s[i] in "[{") - (s[i] in "]}")
        if d == 0:
            break
    s = re.sub(r"#.*", "", s[a:i + 1]) if name != "PAINTS" else s[a:i + 1]
    s = re.sub(r"Vector2\(([^)]*)\)", r"[\1]", s).replace("true", "True").replace("false", "False")
    return eval(s, {})


KINDS, FRAMES = const("vehicle_kind.gd", "KINDS"), const("vehicle_kind.gd", "FRAMES")
PAINTS, OWN = const("vehicle_kit.gd", "PAINTS"), const("vehicle_kit.gd", "OWN")
ALL = OWN + ["%s_%s" % (a, b) for a in ("car", "pick", "truck") for b in ("bits", "wheels")]
JS = {s: json.load(open(os.path.join(SHEETS, s + "_hd.json"))) for s in ALL}
PARTS = {p: s for s in ALL for p in JS[s]["parts"]}
_pic = {}


def sheet(s, k):
    if (s, k) not in _pic:
        _pic[s, k] = np.asarray(Image.open(os.path.join(SHEETS, "%s_hd_%s.png" % (s, k))).convert("RGBA")) / 255.
    return _pic[s, k]


def put(img, dep, part, side, at, paint, flip=False, bias=0.):
    """one piece at a spot (to the right, height, towards the camera), the higher dot in front: seen from above that is the nearer one"""
    s = PARTS[part]
    p = JS[s]["parts"][part]
    x, y, w, h, ax, ay = p["f"][0][side]
    c, n = sheet(s, "col")[y:y + h, x:x + w], sheet(s, "nh")
    n = n[y // 2:(y + h + 1) // 2, x // 2:(x + w + 1) // 2].repeat(2, 0).repeat(2, 1)[:h, :w]
    if flip:
        c, n, ax = c[:, ::-1], n[:, ::-1], w - ax
    H, W = dep.shape
    x0 = W // 2 + round(at[0] / MPP) - ax
    y0 = int(H * .66) + round((at[2] * math.sin(TILT) - at[1] * math.cos(TILT)) / MPP) - ay
    sl = np.s_[y0:y0 + h, x0:x0 + w]
    z = p["y0"] + p["range"] * n[..., 2] + at[1] + bias
    on = (c[..., 3] > .3) & (z >= dep[sl])
    cls = np.rint((1 - c[..., 3]) * 255 / 32).astype(int).clip(0, 3)
    rgb = c[..., :3].copy()
    for i in range(3):
        m = cls == i + 1
        rgb[m] = np.outer(c[..., 0][m] / .8, paint[i])
    nx, ny = (n[..., 0] * 2 - 1) * (-1 if flip else 1), n[..., 1] * 2 - 1
    nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
    li = np.clip(-.35 * nx + .62 * ny + .7 * nz, 0, 1)
    rgb = np.clip(rgb * (.62 + .55 * li)[..., None], 0, 1)
    img[sl][on] = np.concatenate([rgb, np.ones(rgb.shape[:2] + (1,))], 2)[on]
    dep[sl] = np.where(on, z, dep[sl])


def save(img, name):
    im = Image.fromarray((img * 255).astype("uint8"))
    im = im.crop(im.getbbox())
    im.save(os.path.join(HERE, "vehicles", name + ".png"), optimize=True)
    return im


def colours(i):
    return [[int(h[j:j + 2], 16) / 255 for j in (0, 2, 4)] for h in PAINTS[i]["c"]]


def whole(k):
    fr, paint = FRAMES[k["frame"]], colours(k["paint"])
    img, dep = np.zeros((420, 520, 4)), np.full((420, 520), -1e9)
    for p in k["parts"]:
        put(img, dep, p, VIEW, (0, 0, 0), paint, bias=.05 if JS[PARTS[p]]["parts"][p]["bit"] else 0)
    a = math.radians(VIEW * 360 / 32)               # 0 = she looks away to the upper right ... as the sheets turn
    for x in fr["axles"]:
        for s in (-1, 1):                         # s = 1: her right side
            wx, wz = x * math.cos(a + math.pi / 4) + s * fr["track"] * math.sin(a + math.pi / 4), -x * math.sin(a + math.pi / 4) + s * fr["track"] * math.cos(a + math.pi / 4)
            r, d = (wx + wz) * math.sqrt(.5), (wz - wx) * math.sqrt(.5)
            put(img, dep, k["wheel"], VIEW if s > 0 else -VIEW % 32, (r, 0, d), paint, flip=s < 0, bias=-.03)
    return img


if __name__ == "__main__":
    for f in os.listdir(os.path.join(HERE, "vehicles")):
        os.remove(os.path.join(HERE, "vehicles", f))
    for i, k in KINDS.items():
        save(whole(k), i)
    for n, p in enumerate(sorted(PARTS)):
        img, dep = np.zeros((420, 520, 4)), np.full((420, 520), -1e9)
        wheel = p.startswith("wheel")                # (the side with the rim)
        put(img, dep, p, -VIEW % 32 if wheel else VIEW, (0, 0, 0), colours(0 if p.startswith("car") else 7 if p[:4] in ("pick", "bed_") else 8), flip=wheel)
        save(img, "part_" + p)
    print(len(KINDS), "vehicles", len(PARTS), "parts")
