"""The kinds of body an animal can have (four legs, sprawling, bird, snake ...) with all their moves. What makes a kind its
own (size, horns, coat) is in kinds.py."""
import numpy as np

from body import Body, at, mat, reach, rot, step

TAU = 2 * np.pi


def foot(u, s, duty, lift):
    """one foot through a stride: on the ground it goes back from +s to -s, in the air it comes forward again"""
    u = u % 1.0
    if u < duty:
        return s * (1 - 2 * u / duty), 0.0
    t = (u - duty) / (1 - duty)
    return s * (-1 + 2 * (t * t * (3 - 2 * t))), lift * np.sin(np.pi * t)


class Quad:
    """four legs. Lengths as shares of H, the height at the withers."""
    D = dict(H=1.0, hip=1.0, L=0.80, w=0.11, chest=(0.25, 0.155, 0.25), rump=(0.23, 0.15, 0.21), belly=(0.30, 0.15, 0.19), tuck=0.0,
             hump=None, neck=0.48, neck_up=48, neck_r=(0.115, 0.075), head=(0.12, 0.070, 0.085), muzzle=(0.17, 0.052, 0.036), nose_down=28,
             ear=(0.13, 0.032, 62, 0.5), leg_r=(0.085, 0.036, 0.024), thigh=(0.12, 0.075, 0.17), paw=(0.030, 0.026, 0.028), tail=(0.30, 0.022, 0.030, -62), tail_up_run=40,
             eye=0.014, high=False, stride=(0.20, 0.34), lift=(0.07, 0.15), res=130, run="gallop", hop=False, low=0.0, sit=False, bow=0.05, squat=0.0, fps=(2.5, 3.0), sleepy=0.70, k=0.05)

    def __init__(self, **kw):
        self.o = dict(self.D, **kw)
        self.more = self.o.pop("more", None)
        self.fur = self.o.pop("fur", [])
        self.paint = self.o.pop("paint")
        self.extra = self.o.pop("moves", [])
        self.moves = [("idle", 4, self.o["fps"][0], "pingpong"), ("walk", 8, 0, "loop"), ("eat", 4, self.o["fps"][1], "pingpong"), ("run", 8 if not self.o["hop"] else 6, 0, "loop"), ("lie", 2, 0.8, "pingpong")] + self.extra
        H = self.o["H"]
        duty_w, duty_r = 0.62, 0.38
        self.cycle = {"walk": 2 * self.o["stride"][0] * H / duty_w, "run": 2 * self.o["stride"][1] * H / duty_r}

    def build(self, move):
        if getattr(self, "b", None):
            return self.b
        o = self.o
        H = o["H"]
        b = self.b = Body(o["res"])
        hh = H * o["hip"]
        xs, xh = o["L"] * H * 0.5, -o["L"] * H * 0.5
        w = o["w"] * H
        k = o["k"] * H
        cr, rr, br = (np.array(o[n]) * H for n in ("chest", "rump", "belly"))
        zs, zh = H - cr[2] * 0.98, hh - rr[2] * 0.98
        b.bone("root", (0, 0, 0))
        b.bone("rear", (xh * 0.2, 0, zh), "root")
        b.bone("front", (xh * 0.2, 0, zs), "root")
        b.ball((xs, 0, zs), cr, "front", k=k)
        b.ball((xh, 0, zh), rr, "rear", k=k)
        b.ball((0.0, 0, (zs + zh) / 2 - br[2] * 0.15 + o["tuck"] * H), br, "front", k=k * 1.6)
        b.ball((xh * 0.55, 0, zh + o["tuck"] * H * 0.6), (br[0] * 0.8, br[1] * 0.95, br[2] * 0.93), "rear", k=k * 1.6)
        self.under = min(zs - cr[2], zh - rr[2], (zs + zh) / 2 - br[2] * 1.15 + o["tuck"] * H)
        if o["hump"]:
            x, z, rx, ry, rz = np.array(o["hump"]) * H
            b.ball((x, 0, z), (rx, ry, rz), "front", k=k * 2)
        # neck and head
        nu = np.radians(o["neck_up"])
        n0 = np.array([xs + cr[0] * 0.35, 0, zs + cr[2] * 0.25])
        nl = o["neck"] * H
        n1 = n0 + nl * 0.52 * np.array([np.cos(nu * 0.85), 0, np.sin(nu * 0.85)])
        n2 = n1 + nl * 0.50 * np.array([np.cos(nu * 1.12), 0, np.sin(nu * 1.12)])
        b.bone("neck1", n0, "front")
        b.bone("neck2", n1, "neck1")
        b.bone("head", n2, "neck2")
        r0, r1 = o["neck_r"][0] * H, o["neck_r"][1] * H
        b.limb(n0 - np.array([cr[0] * 0.25, 0, 0]), n1, r0 * 1.15, (r0 + r1) / 2, "neck1", "neck", k=k * 1.5, flat=0.8)
        b.limb(n1, n2, (r0 + r1) / 2, r1, "neck2", "neck", k=k, flat=0.8)
        hr = np.array(o["head"]) * H
        ml, m0, m1 = np.array(o["muzzle"]) * H
        nd = np.radians(-o["nose_down"])
        ahead = np.array([np.cos(nd), 0, np.sin(nd)])
        hc = n2 + ahead * hr[0] * 0.35
        b.ball(hc, hr, "head", "head", R=rot(nd), k=k * 0.6)
        tip = hc + ahead * (hr[0] * 0.55 + ml)
        b.limb(hc + ahead * hr[0] * 0.45, tip, m0, m1, "head", "muzzle", k=k * 0.5)
        b.ball(tip + ahead * m1 * 0.55, (m1 * 0.65, m1 * 0.75, m1 * 0.7), "head", "nose", k=0.004 * H)
        self.tip, self.hc, self.n2, self.ahead = tip + ahead * m1, hc, n2, ahead
        up = np.array([-np.sin(nd), 0, np.cos(nd)])
        self.up = up
        for s in (-1, 1):
            b.ball(hc + ahead * hr[0] * 0.42 + up * hr[2] * 0.38 + np.array([0, s * hr[1] * 0.83, 0]), o["eye"] * H, "head", "eye", hard=True)
            el, er, ea, out = o["ear"]
            if el > 0:
                e0 = hc - ahead * hr[0] * 0.35 + up * hr[2] * 0.72 + np.array([0, s * hr[1] * 0.62, 0])
                ang = np.radians(ea)
                e1 = e0 + el * H * (up * np.sin(ang) * (1 - out * 0.35) - ahead * np.cos(ang) * 0.8 + np.array([0, s * out, 0]))
                em = (e0 + e1) / 2
                b.limb(e0, em, er * H * 0.7, er * H, "head", "ear", k=0.01 * H, flat=0.6 if out < 0.4 else 1.0)
                b.limb(em, e1, er * H, er * H * 0.3, "head", "ear", k=0.01 * H, flat=0.6 if out < 0.4 else 1.0)
        # tail
        tl, t0, t1, ta = o["tail"]
        ta = np.radians(ta)
        d = np.array([-np.cos(ta), 0, np.sin(ta)])
        q0 = np.array([xh - rr[0] * 0.86, 0, zh + rr[2] * 0.42])
        q1 = q0 + d * tl * H * 0.5
        q2 = q1 + np.array([-np.cos(ta * 1.1), 0, np.sin(ta * 1.1)]) * tl * H * 0.5
        b.bone("tail1", q0, "rear")
        b.bone("tail2", q1, "tail1")
        b.limb(q0 + np.array([0.03 * H, 0, 0]), q1, t0 * H, (t0 + t1) / 2 * H, "tail1", "tail", k=k * 0.5)
        b.limb(q1, q2, (t0 + t1) / 2 * H, t1 * H, "tail2", "tailtip", k=k * 0.3)
        # legs
        self.legs = {}
        lr = np.array(o["leg_r"]) * H
        pw = np.array(o["paw"]) * H
        for n, sx, s in (("LF", 1, 1), ("RF", 1, -1), ("LR", -1, 1), ("RR", -1, -1)):
            front = sx > 0
            if front:
                h = np.array([xs - 0.01 * H, s * w, zs - cr[2] * 0.25])
                kn = np.array([xs + 0.015 * H, s * w * 1.02, h[2] * 0.50])
                f = np.array([xs + 0.0 * H, s * w, pw[2]])
            else:
                h = np.array([xh + 0.02 * H, s * w, zh - rr[2] * 0.15])
                kn = np.array([xh - 0.10 * H, s * w * 1.02, h[2] * 0.47])
                f = np.array([xh - 0.03 * H, s * w, pw[2]])
            u, l = b.bone(n + "u", h, "root"), b.bone(n + "l", kn, "root")
            if front:
                b.limb(h, (h + kn) / 2, lr[0] * 1.05, lr[0] * 0.75, u, "leg", k=k)
                b.limb((h + kn) / 2, kn, lr[0] * 0.75, lr[1] * 1.15, u, "leg", k=k * 0.5)
            else:
                th = np.array(o["thigh"]) * H
                b.ball(h + np.array([0.01 * H, 0, -th[2] * 0.45]), th, u, "thigh", k=k)
                b.limb(h + np.array([0.035 * H, 0, -th[2] * 1.0]), kn, lr[0] * 0.80, lr[1] * 1.15, u, "leg", k=k * 0.7)
            b.limb(kn, f, lr[1], lr[2], l, "shin", k=k * 0.3)
            b.ball(f + np.array([pw[0] * 0.45, 0, -pw[2] * 0.25]), pw, l, "foot", k=0.006 * H)
            self.legs[n] = (h, kn, f, 1 if front else -1)
        for amt, fr, seed, zone in self.fur:
            b.fur.append((amt * H, np.array(fr) / H, seed, zone))
        if self.more:
            self.more(self, b, H)
        b.mesh()
        b.paint(self.paint)
        return b

    def _bow(self, t):
        """the neck goes down till it hangs steeply, and the nose ends up pointing at the ground"""
        d = t * np.radians(self.o["neck_up"] + 58)
        nose = np.radians(self.o["nose_down"])
        return rot(-0.85 * d), rot(-0.15 * d), rot((d + nose - np.radians(70)) * t)

    def _down(self, M0, want, b):
        """how far the neck has to bend for the mouth to come down to height `want` (turns for neck1, neck2, head)"""
        for t in np.linspace(0.0, 1.0, 80):
            a = self._bow(t)
            M = M0 @ mat(a[0], b.bones["neck1"][0])
            M = M @ mat(a[1], b.bones["neck2"][0])
            M = M @ mat(a[2], b.bones["head"][0])
            if at(M, self.tip)[2] <= want:
                break
        return t

    def pose(self, move, f, n):
        o = self.o
        H = o["H"]
        b = self.b
        p = f / n
        q = f / max(n - 1, 1)                    # for there-and-back moves
        dz, pitch, flex, yaw, roll = 0.0, 0.0, 0.0, 0.0, 0.0
        nk = [0.0, 0.0, 0.0]
        ny = 0.0
        tl = [(0.0, 0.0), (0.0, 0.0)]
        ft = {k: (0.0, 0.0) for k in self.legs}
        if move == "idle":
            dz = -0.006 * H * q - o["squat"] * H
            nk = [0.05 * q, 0.03 * q, 0.02]
            ny = 0.28 * q
            tl = [(0.0, 0.25 * (q - 0.3)), (0.05, 0.45 * (q - 0.3))]
        elif move == "walk":
            s, l = o["stride"][0] * H, o["lift"][0] * H
            for k, ph in {"LR": 0.0, "LF": 0.25, "RR": 0.5, "RF": 0.75}.items():
                ft[k] = foot(p + ph, s, 0.62, l)
            dz = 0.010 * H * np.cos(2 * TAU * p) - (o["low"] * 0.5 + o["squat"] * 0.6) * H
            roll = 0.03 * np.sin(TAU * p)
            nk = [-0.05 + 0.05 * np.sin(2 * TAU * p), 0.03 * np.sin(2 * TAU * p + 1), 0.0]
            tl = [(0.05, 0.18 * np.sin(TAU * p)), (0.0, 0.28 * np.sin(TAU * p - 0.8))]
        elif move == "eat":
            dz, pitch = -(0.02 + o["squat"]) * H, -o["bow"]
            ft = {"LF": (0.07 * H, 0), "RF": (-0.05 * H, 0), "LR": (0.02 * H, 0), "RR": (-0.03 * H, 0)}
            tl = [(0.0, 0.3 * (q - 0.5)), (0.0, 0.4 * (q - 0.5))]
        elif move == "run":
            s, l = o["stride"][1] * H, o["lift"][1] * H
            if o["hop"]:
                # a hare: the fore feet land one after the other, the long hind legs come down ahead of them and throw it on
                for k, ph, a in (("LF", 0.05, 0.7), ("RF", 0.12, 0.7), ("LR", 0.55, 1.15), ("RR", 0.58, 1.15)):
                    ft[k] = foot(p + ph, s * a, 0.34, l)
                dz = H * (0.10 + 0.16 * np.sin(TAU * p + 0.9))
                pitch = 0.30 * np.sin(TAU * p + 2.5)
                flex = 0.30 * np.sin(TAU * p + 0.4)
            elif o["run"] == "trot":
                for k, ph in {"LR": 0.0, "RF": 0.02, "RR": 0.5, "LF": 0.52}.items():
                    ft[k] = foot(p + ph, s, 0.42, l)
                dz = H * (0.02 + 0.03 * np.cos(2 * TAU * p))
            else:
                for k, ph in {"LR": 0.0, "RR": 0.10, "LF": 0.48, "RF": 0.60}.items():
                    ft[k] = foot(p + ph, s, 0.38, l)
                dz = H * (0.03 + 0.045 * np.sin(TAU * p + 2.4))
                pitch = 0.085 * np.sin(TAU * p + 0.3)
                flex = 0.13 * np.sin(TAU * p - 1.0)
            dz -= o["low"] * H
            nk = [-0.22 - pitch * 0.7, -0.12, 0.18]
            up = np.radians(o["tail_up_run"])
            tl = [(up, 0.10 * np.sin(TAU * p)), (up * 0.3, 0.15 * np.sin(TAU * p - 1))]
        elif move == "lie":
            dz = -self.under * 0.97 - 0.006 * H * q
            nk = [-0.25, -0.20, 0.10] if not o["high"] else [-0.1, 0, 0]
            ny = 0.35
            tl = [(-0.1, 0.5), (0.0, 0.6)]
        elif move == "warn":
            pitch = -0.07
            dz = -0.02 * H
            ft["RF"] = ((0.10 - 0.20 * step(0.25, 0.8, q)) * H, 0.09 * H * np.sin(np.pi * min(q * 1.6, 1.0)))
            tl = [(0.5, 0.4 * (q - 0.5)), (0.3, 0.5 * (q - 0.5))]
        elif move == "sit":
            pitch = 0.62
            dz = -0.10 * H
            ny = 0.5 * (q - 0.5)
            nk = [-0.25, -0.15, -0.2]
            tl = [(-0.1, 0.5), (0.2, 0.9 + 0.2 * q)]
        pose = {}
        Mr = mat(rot(pitch - flex * 0.5, yaw, roll), b.bones["rear"][0], b.bones["rear"][0] + np.array([0, 0, dz]))
        Mf = mat(rot(pitch + flex * 0.5, yaw, roll), b.bones["front"][0], b.bones["front"][0] + np.array([0, 0, dz]))
        if move == "sit":                       # on its haunches: turned up round the hips
            pv = self.legs["LR"][0]
            Mr = Mf = mat(rot(pitch), pv, np.array([pv[0], 0, pv[2] * 0.52]))
        pose["rear"], pose["front"] = Mr, Mf
        if move == "eat" and not o["high"]:
            t = self._down(Mf, 0.035 * H, b) * (0.985 + 0.0 * q)
            g = self._bow(t)
            nk = None
            pose["neck1"], pose["neck2"], pose["head"] = g[0] @ rot(0.03 * q, 0.06 * (q - 0.5)), g[1], g[2] @ rot(0.14 * q)
        elif move == "eat":                     # leaves, high up
            nk = [0.03 - 0.10 * q, 0.02 - 0.05 * q, 0.35 - 0.25 * q]
        elif move == "warn":
            t = self._down(Mf, 0.42 * H, b)
            g = self._bow(t)
            nk = None
            pose["neck1"], pose["neck2"], pose["head"] = g[0], g[1], g[2] @ rot(-0.25 + 0.2 * q)
        if nk:
            pose["neck1"] = rot(nk[0], ny * 0.5)
            pose["neck2"] = rot(nk[1], ny * 0.3)
            pose["head"] = rot(nk[2], ny * 0.6)
        pose["tail1"] = rot(-tl[0][0], tl[0][1])
        pose["tail2"] = rot(-tl[1][0], tl[1][1])
        for k, (h, kn, fo, bend) in self.legs.items():
            M = pose["front" if k[1] == "F" else "rear"]
            h2 = at(M, h)
            f2 = fo + np.array([ft[k][0], 0, ft[k][1]])
            if move == "lie":                   # folded under it
                f2 = np.array([h[0] + ((0.10 if k[0] == "L" else -0.04) if k[1] == "F" else 0.20) * H, fo[1] * (1.15 if k[1] == "F" else 1.5), fo[2] * 1.2])
            if move == "sit":
                f2 = fo + np.array([(0.30 if k[1] == "R" else -0.16) * H, 0, 0])
            mu, ml, _, _ = reach(h, kn, fo, h2, f2, bend)
            pose[k + "u"], pose[k + "l"] = mu, ml
        return pose


class Crawler:
    """legs out to the side, belly low: lizards, the crocodile, the turtle. len = nose to tail tip"""
    D = dict(len=1.4, body=(0.20, 0.060, 0.042), neck=0.10, head=(0.075, 0.034, 0.026), jaw=(0.06, 0.020, 0.012), tail=(0.50, 0.040, 0.006), z=0.065, leg=(0.085, 0.016, 0.010),
             out=0.085, wave=0.30, stride=0.05, res=150, k=0.02, shell=None, fps=1.5, n=8, head_up=0.25)

    def __init__(self, **kw):
        self.o = dict(self.D, **kw)
        self.more = self.o.pop("more", None)
        self.paint = self.o.pop("paint")
        self.fur = self.o.pop("fur", [])
        self.moves = [("idle", 4, self.o["fps"], "pingpong"), ("walk", self.o["n"], 0, "loop")]
        self.cycle = {"walk": 4 * self.o["stride"] * self.o["len"]}

    def build(self, move):
        if getattr(self, "b", None):
            return self.b
        o = self.o
        S = o["len"]
        b = self.b = Body(o["res"])
        bl, bw, bh = np.array(o["body"]) * S
        z = o["z"] * S
        k = o["k"] * S
        b.bone("root", (0, 0, 0))
        b.bone("mid", (0, 0, z), "root")
        b.bone("chest", (bl * 0.4, 0, z), "mid")
        b.bone("hips", (-bl * 0.4, 0, z), "mid")
        b.bone("neck", (bl * 0.95, 0, z), "chest")
        nx = bl + o["neck"] * S
        b.bone("head", (nx, 0, z + 0.01 * S), "neck")
        b.ball((bl * 0.45, 0, z), (bl * 0.62, bw * 0.95, bh), "chest", k=k)
        b.ball((-bl * 0.45, 0, z), (bl * 0.62, bw * 0.92, bh), "hips", k=k)
        b.ball((0, 0, z), (bl * 0.7, bw, bh), "mid", k=k)
        b.limb((bl * 0.8, 0, z), (nx, 0, z + 0.012 * S), bw * 0.62, o["head"][1] * S * 0.85, "neck", "neck", k=k, flat=1.0)
        hr = np.array(o["head"]) * S
        b.ball((nx + hr[0] * 0.5, 0, z + 0.014 * S), hr, "head", "head", k=k * 0.6)
        jl, j0, j1 = np.array(o["jaw"]) * S
        b.limb((nx + hr[0], 0, z + 0.010 * S), (nx + hr[0] + jl, 0, z + 0.004 * S), j0, j1, "head", "head", k=k * 0.5)
        self.head_at = np.array([nx + hr[0] * 0.5, 0, z + 0.014 * S])
        self.hr = hr
        for s in (-1, 1):
            b.ball((nx + hr[0] * 0.95, s * hr[1] * 0.72, z + 0.014 * S + hr[2] * 0.62), 0.0075 * S, "head", "eye", hard=True)
        tl, t0, t1 = np.array(o["tail"]) * S
        m = 5
        self.tails = []
        xs = -bl * 0.95 - np.linspace(0, tl, m + 1)
        zs = z + (t1 * 1.1 - z) * step(0.0, 0.8, np.linspace(0, 1, m + 1))
        rs = t0 + (t1 - t0) * np.linspace(0, 1, m + 1) ** 0.8
        par = "hips"
        for i in range(m):
            par = b.bone("t%d" % i, (xs[i], 0, zs[i]), par)
            self.tails.append(par)
            b.limb((xs[i] + (0.03 * S if i == 0 else 0), 0, zs[i]), (xs[i + 1], 0, zs[i + 1]), rs[i], rs[i + 1], par, "tail", k=k * (1.0 if i == 0 else 0.3))
        ll, l0, l1 = np.array(o["leg"]) * S
        for n, x, s in (("LF", bl * 0.72, 1), ("RF", bl * 0.72, -1), ("LR", -bl * 0.75, 1), ("RR", -bl * 0.75, -1)):
            h = np.array([x, s * bw * 0.6, z])
            e = h + np.array([-0.012 * S * (1 if n[1] == "F" else -1), s * ll * 0.62, 0.006 * S])
            f = np.array([x + 0.02 * S, s * (bw * 0.6 + ll * 0.9), l1 * 0.7])
            bn = b.bone(n, h, "chest" if n[1] == "F" else "hips")
            b.limb(h, e, l0 * 1.15, l0, bn, "leg", k=k * 0.7)
            b.limb(e, f, l0 * 0.9, l1, bn, "leg", k=k * 0.3)
            b.ball(f + np.array([0.012 * S, s * 0.004 * S, 0]), (0.020 * S, 0.013 * S, l1 * 0.6), bn, "foot", k=0.004 * S)
        for amt, fr, seed, zone in self.fur:
            b.fur.append((amt * S, np.array(fr) / S, seed, zone))
        if self.more:
            self.more(self, b, S)
        b.mesh()
        b.paint(self.paint)
        return b

    def pose(self, move, f, n):
        o = self.o
        p = f / n
        q = f / max(n - 1, 1)
        P = {}
        if move == "idle":
            P["neck"] = rot(o["head_up"] * (0.45 + 0.55 * q), 0.2 * (q - 0.3))
            P["head"] = rot(-o["head_up"] * 0.35, 0.25 * (q - 0.3))
            for i, t in enumerate(self.tails):
                P[t] = rot(0, 0.16 + 0.03 * q)
            for n_, a in (("LF", 0.35), ("RF", -0.1), ("LR", -0.3), ("RR", 0.2)):
                P[n_] = rot(0, a)
            return P
        w = o["wave"]
        P["chest"] = rot(0, w * 0.5 * np.sin(TAU * p))
        P["hips"] = rot(0, -w * 0.5 * np.sin(TAU * p))
        P["neck"] = rot(0.05, -w * 0.5 * np.sin(TAU * p + 0.3))
        for i, t in enumerate(self.tails):
            P[t] = rot(0, w * 0.75 * np.sin(TAU * p - 0.9 - 0.75 * i))
        ll = (o["leg"][0] + o["body"][1] * 0.3) * o["len"]
        for k, ph in {"LF": 0.0, "RR": 0.05, "RF": 0.5, "LR": 0.55}.items():
            x, up = foot(p + ph, 1.0, 0.56, 1.0)
            s = 1 if k[0] == "L" else -1
            a = np.arctan2(o["stride"] * o["len"] * x, ll)
            P[k] = rot(0, -a * s * 1.0, 0.42 * up * s)
        return P


class Snake:
    """a rope of a body that runs along a wave"""

    def __init__(self, len=1.1, r=0.026, paint=None, res=230, head=1.35):
        self.S, self.r, self.paint, self.res, self.hk = len, r, paint, res, head
        self.moves = [("idle", 4, 1.2, "pingpong"), ("walk", 8, 0, "loop")]
        self.cycle = {"walk": len * 0.42}

    def build(self, move):
        if getattr(self, "b", None):
            return self.b
        S, r = self.S, self.r
        b = self.b = Body(self.res)
        self.n = 16
        xs = np.linspace(S / 2, -S / 2, self.n + 1)
        rad = r * np.array([0.7] + [0.95] * 10 + [0.85, 0.7, 0.5, 0.35, 0.22, 0.1])
        for i in range(self.n):
            b.bone("s%d" % i, (xs[i], 0, r))
            b.limb((xs[i], 0, r), (xs[i + 1], 0, r), rad[i], rad[i + 1], "s%d" % i, "hide", k=0.004)
        b.ball((S / 2 + r * 0.7, 0, r * 1.1), (r * 1.7 * self.hk, r * 1.15 * self.hk, r * 0.8), "s0", "head", k=0.01)
        for s in (-1, 1):
            b.ball((S / 2 + r * 1.3, s * r * 0.85, r * 1.75), r * 0.28, "s0", "eye", hard=True)
        b.mesh()
        b.paint(self.paint)
        self.xs = xs
        return b

    def pose(self, move, f, n):
        S = self.S
        p = f / n if move == "walk" else 0.1 + 0.03 * f
        # the line it lies on: a wave, drawn in where the body bends so that its length stays its own
        amp, wl = (0.10 * S, 0.42 * S) if move == "walk" else (0.085 * S, 0.34 * S)
        u = np.linspace(-0.8 * S, 0.8 * S, 500)
        y = amp * np.sin(TAU * (u / wl - p)) * np.interp(u, [-0.5 * S, 0.5 * S], [1.25, 0.6])
        d = np.concatenate([[0], np.cumsum(np.hypot(np.diff(u), np.diff(y)))])
        mid = d[-1] / 2
        P = {}
        pt = lambda s: np.array([np.interp(mid + s, d, u), np.interp(mid + s, d, y)])
        for i in range(self.n):
            a, c = pt(self.xs[i]), pt(self.xs[i + 1])
            yaw = np.arctan2(a[1] - c[1], a[0] - c[0])
            lift = 0.0 if move == "walk" or i > 1 else 0.0
            P["s%d" % i] = mat(rot(0.25 if i == 0 and move == "idle" else 0.0, yaw), (self.xs[i], 0, self.r), (a[0], a[1], self.r + lift))
        return P


class Bird:
    """on two legs and, when it flies, on wings: two bodies, one for the ground and one for the air"""
    D = dict(S=1.0, body=(0.30, 0.13, 0.145), lean=18, leg=0.55, leg_r=(0.045, 0.014, 0.011), leg_x=-0.02, neck=[(0.16, 0.10), (0.20, 0.30), (0.17, 0.46)], neck_r=(0.055, 0.030), head=(0.055, 0.036, 0.040), beak=(0.14, 0.018, 0.004), beak_down=10,
             tail=(0.16, 0.10), span=1.6, chord=0.30, fingers=0, sweep=0.10, legs_back=True, eye=0.009, stride=0.20, res=130, walk=True, fly=True, neck_fly=None, k=0.05, foot=0.045, fan=1.0, flap=0.75)

    def __init__(self, **kw):
        self.o = dict(self.D, **kw)
        self.more = self.o.pop("more", None)
        self.paint = self.o.pop("paint")
        self.moves = []
        self.cycle = {}
        if self.o["walk"]:
            self.moves += [("idle", 4, 1.5, "pingpong"), ("walk", 6, 0, "loop"), ("eat", 4, 2.5, "pingpong")]
            self.cycle["walk"] = 2 * self.o["stride"] * self.o["S"] / 0.6
            if not self.o["fly"]:
                self.moves.append(("run", 8, 0, "loop"))
                self.cycle["run"] = 2 * self.o["stride"] * 1.9 * self.o["S"] / 0.42
        if self.o["fly"]:
            self.moves += [("fly", 6, self.o.get("fps", 7), "loop"), ("glide", 2, 1.5, "pingpong")]
        self.b = {}

    def build(self, move):
        air = move in ("fly", "glide")
        if air in self.b:
            return self.b[air]
        o = self.o
        S = o["S"]
        b = self.b[air] = Body(o["res"])
        bl, bw, bh = np.array(o["body"]) * S
        k = o["k"] * S
        z0 = (o["leg"] * S if o["walk"] else 0.0) + bh * 0.55
        lean = np.radians(0 if air else o["lean"])
        R = rot(lean)
        c = np.array([0, 0, z0])
        b.bone("root", (0, 0, 0))
        b.bone("body", c, "root")
        b.ball(c, (bl, bw, bh), "body", "body", R=R, k=k)
        b.ball(c + R @ np.array([bl * 0.45, 0, 0.0]), (bl * 0.55, bw * 0.92, bh * 0.98), "body", "breast", R=R, k=k)
        # tail
        tl, tw = np.array(o["tail"]) * S
        t0 = c + R @ np.array([-bl * 0.75, 0, 0.1 * bh])
        b.bone("tail", t0, "body")
        ds = np.linspace(0, 1, 4)
        f = o["fan"] if air else 0.55
        rows = [[t0 + R @ np.array([-tl * d * (1 - 0.18 * abs(y)), y * tw * (0.35 + 0.65 * d) * f, -0.10 * tl * d * (0 if air else 1)]) for d in ds] for y in np.linspace(-1, 1, 7)]
        b.sheet(rows, "tail", "tail")
        b.ball(t0 + R @ np.array([-tl * 0.25, 0, 0]), (tl * 0.45, tw * 0.5 * f + 0.01 * S, bh * 0.3), "tail", "body", R=R, k=k)
        # neck and head
        pts = o["neck_fly"] if air and o["neck_fly"] else o["neck"]
        pts = [c + np.array([x * S, 0, z * S]) for x, z in pts]
        b0 = c + R @ np.array([bl * 0.62, 0, bh * 0.25])
        allp = [b0] + pts
        rr = np.linspace(o["neck_r"][0], o["neck_r"][1], len(allp)) * S
        self.nn = getattr(self, "nn", {})
        names = []
        par = "body"
        for i in range(len(allp) - 1):
            par = b.bone("n%d" % i, allp[i], par)
            names.append(par)
            b.limb(allp[i], allp[i + 1], rr[i], rr[i + 1], par, "neck", k=k * (0.8 if i == 0 else 0.25))
        b.bone("head", allp[-1], par)
        self.nn[air] = names
        hr = np.array(o["head"]) * S
        hc = allp[-1] + np.array([hr[0] * 0.35, 0, hr[2] * 0.15])
        b.ball(hc, hr, "head", "head", k=k * 0.3)
        q, r0, r1 = np.array(o["beak"]) * S
        bd = np.radians(-o["beak_down"])
        e0 = hc + np.array([hr[0] * 0.75, 0, -hr[2] * 0.05])
        b.chain([e0, e0 + np.array([np.cos(bd * 0.5), 0, np.sin(bd * 0.5)]) * q * 0.55, e0 + np.array([np.cos(bd * 0.5) * 0.55 + np.cos(bd * 1.8) * 0.45, 0, np.sin(bd * 0.5) * 0.55 + np.sin(bd * 1.8) * 0.45]) * q], [r0, r0 * 0.8, r1], "head", "beak")
        self.beak = getattr(self, "beak", {})
        self.beak[air] = e0 + np.array([np.cos(bd), 0, np.sin(bd)]) * q
        for s in (-1, 1):
            b.ball(hc + np.array([hr[0] * 0.35, s * hr[1] * 0.85, hr[2] * 0.25]), o["eye"] * S, "head", "eye", hard=True)
        # legs
        self.legs = getattr(self, "legs", {})
        self.legs[air] = {}
        l0, l1, l2 = np.array(o["leg_r"]) * S
        if o["walk"] or o["legs_back"]:
            ll = o["leg"] * S
            for n, s in (("L", 1), ("R", -1)):
                h = c + np.array([o["leg_x"] * S, s * bw * 0.5, -bh * 0.45])
                if air:
                    u = b.bone("leg" + n, h, "body")
                    e = h + np.array([-bl * 0.9 - ll * 0.55, 0, 0.02 * S])
                    b.limb(h, h + np.array([-bl * 0.7, 0, 0]), l0, l1, u, "thigh", k=k * 0.5)
                    b.limb(h + np.array([-bl * 0.7, 0, 0]), e, l1, l2, u, "leg", k=0.01 * S)
                    b.ball(e + np.array([-o["foot"] * S * 0.7, 0, 0]), (o["foot"] * S, l2 * 1.2, l2), u, "foot", k=0.005)
                    continue
                kn = np.array([h[0] - 0.05 * ll, h[1], h[2] * 0.50])
                fo = np.array([h[0] + 0.01 * S, h[1], l2])
                u, l = b.bone(n + "u", h, "root"), b.bone(n + "l", kn, "root")
                b.limb(h + np.array([0, 0, 0.02 * S]), h + (kn - h) * 0.55, l0, l0 * 0.55, u, "thigh", k=k * 0.7)
                b.limb(h + (kn - h) * 0.5, kn, l0 * 0.5, l1, u, "leg", k=0.01 * S)
                b.limb(kn, fo, l1 * 1.1, l2, l, "leg", k=0.006 * S)
                for a in (-0.5, 0.0, 0.5):
                    b.limb(fo, fo + np.array([np.cos(a), np.sin(a), 0]) * o["foot"] * S - np.array([0, 0, l2 * 0.35]), l2 * 0.9, l2 * 0.5, l, "foot", k=0.004 * S)
                self.legs[air][n] = (h, kn, fo)
        # wings
        if air:
            half = o["span"] * S / 2
            ch = o["chord"] * S
            for s, n in ((1, "L"), (-1, "R")):
                r0 = c + np.array([bl * 0.35, s * bw * 0.55, bh * 0.45])
                b.bone("w" + n, r0, "body")
                el = r0 + np.array([ch * 0.12, s * half * 0.42, 0])
                b.bone("x" + n, el, "w" + n)
                rows, bn = [], []
                ys = np.linspace(0, 1, 15)
                for y in ys:
                    lead = ch * (0.28 * np.sin(np.pi * min(y / 0.8, 1.0))) - o["sweep"] * S * max(0.0, y - 0.45) ** 1.3 * 2.2
                    if o["fingers"]:
                        wd = ch * (1.0 - 0.10 * y) * (1.0 if y < 0.72 else 1.0 - 0.45 * (y - 0.72) / 0.28)
                    else:
                        wd = ch * (1.0 - 0.15 * y) * np.sqrt(max(0.0, 1.0 - max(0.0, (y - 0.35) / 0.66) ** 2.2))
                    yy = y * (0.76 if o["fingers"] else 1.0)
                    rows.append([r0 + np.array([lead - wd * d, s * half * yy, -0.02 * S * d + 0.015 * S * np.sin(np.pi * d)]) for d in np.linspace(0, 1, 7)])
                    bl2 = float(step(0.30, 0.55, yy))
                    bn.append([("w" + n, 1 - bl2), ("x" + n, bl2)])
                b.sheet(rows, bn, "wing")
                for i in range(o["fingers"]):
                    g = i / max(o["fingers"] - 1, 1)
                    a0 = r0 + np.array([ch * (0.05 - 0.55 * g) - o["sweep"] * S * 0.3, s * half * 0.74, 0])
                    an = np.radians(70 - 75 * g)
                    dr = np.array([np.sin(an) * 0.35 - 0.55 * g, s * np.cos(an * 0.35), 0.10])
                    dr /= np.linalg.norm(dr)
                    sd = np.array([dr[1] * s, -dr[0] * s, 0]) * ch * 0.075
                    b.sheet([[a0 + dr * half * 0.28 * t + sd * m * (1 - 0.5 * t) for t in np.linspace(0, 1, 5)] for m in (-1, 1)], "x" + n, "finger")
                b.limb(r0, el, 0.030 * S, 0.018 * S, "w" + n, "arm", k=k * 0.4)
                b.limb(el, el + np.array([-ch * 0.12, s * half * 0.30, 0]), 0.018 * S, 0.008 * S, "x" + n, "arm", k=0.01 * S)
        elif o["walk"]:
            for s in (1, -1):                       # folded along its sides
                wc = c + R @ np.array([-bl * 0.22, s * bw * 0.72, bh * 0.16])
                b.ball(wc, (bl * 0.92, bw * 0.42, bh * 0.66), "body", "wing", R=rot(lean - 0.05), k=0.012 * S)
        if self.more:
            self.more(self, b, S, air)
        b.mesh()
        b.paint(self.paint)
        self.c = c
        return b

    def pose(self, move, f, n):
        o = self.o
        S = o["S"]
        p = f / n
        q = f / max(n - 1, 1)
        P = {}
        air = move in ("fly", "glide")
        if air:
            b = self.b[True]
            a = np.sin(TAU * p) if move == "fly" else 0.12 + 0.05 * q
            k = o["flap"]
            up, fold = (k * a + 0.12, (0.15 + 0.55 * max(0.0, -np.cos(TAU * p))) * k) if move == "fly" else (0.10 + 0.05 * q, -0.06)
            P["body"] = (np.eye(3), (0, 0, -0.06 * S * a if move == "fly" else 0))
            for s, w in ((1, "L"), (-1, "R")):
                P["w" + w] = rot(0, 0, s * up)
                P["x" + w] = rot(0, 0, -s * fold)
            return P
        b = self.b[False]
        ft = {"L": (0.0, 0.0), "R": (0.0, 0.0)}
        dz, pitch = 0.0, 0.0
        ns = self.nn[False]
        if move == "idle":
            P[ns[0]] = rot(0.05 * q, 0.25 * (q - 0.4))
            P["head"] = rot(0, 0.7 * (q - 0.4))
        elif move in ("walk", "run"):
            r = move == "run"
            s = o["stride"] * S * (1.9 if r else 1.0)
            for k, ph in (("L", 0.0), ("R", 0.5)):
                ft[k] = foot(p + ph, s, 0.42 if r else 0.6, S * (0.22 if r else 0.12))
            dz = S * (0.03 if r else 0.012) * np.cos(2 * TAU * p)
            pitch = -0.10 if r else 0.0
            P[ns[0]] = rot((-0.25 if r else 0.0) + 0.06 * np.sin(2 * TAU * p))
            P["head"] = rot(0.12 if r else -0.05 * np.sin(2 * TAU * p))
        Mb = mat(rot(pitch), self.c, self.c + np.array([0, 0, dz]))
        if move == "eat":
            pitch = -0.35
            best = None
            for t in np.linspace(0, 1, 50):
                M = mat(rot(pitch * t), self.c)
                P2 = {}
                for i, nm in enumerate(ns):
                    P2[nm] = rot(-(1.9 if i == 0 else 1.0 / max(len(ns) - 1, 1)) * t)
                P2["head"] = rot(0.9 * t)
                Q = M
                for nm in ns + ["head"]:
                    Q = Q @ mat(P2[nm], b.bones[nm][0])
                best = (M, P2)
                if at(Q, self.beak[False])[2] < 0.02 * S:
                    break
            Mb, P = best
            P["head"] = P["head"] @ rot(0.2 * q)
            P[ns[0]] = P[ns[0]] @ rot(0.06 * q)
        P["body"] = Mb
        for k, (h, kn, fo) in self.legs[False].items():
            h2 = at(Mb, h)
            mu, ml, _, _ = reach(h, kn, fo, h2, fo + np.array([ft[k][0], 0, ft[k][1]]), -1)
            P[k + "u"], P[k + "l"] = mu, ml
        return P
