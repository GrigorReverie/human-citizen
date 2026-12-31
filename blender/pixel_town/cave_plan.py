"""One number gives a whole cave (12-31). The rules are the old cave generator's (Version 2, caveplan.py): a way of rooms
with the obstacles the cave owes him, blind side branches with something at the end, a loop to get lost in, and nothing
laid out closer than the rock can carry. What comes out is the list cave.py draws and the game walks on (the same keys as
Lowhollow's), so every rule Lowhollow has works in it: the dark, falls, ropes, scree, the squeeze, water, bad air.

    python3 cave_plan.py <seed> [small|medium] [picture.png]       (pure Python, a second or less)

Metres: x east, y north from the outer end of the cut, as in cave.py; the mouth is at (1, 6) and looks south-west.
"""
import json
import math
import random
import sys
import zlib

ROCK = 1.5                  # rock left between two parts that do not meet
LIMIT = [-24.0, 3.5, 27.0, 47.0]
SURF = -0.35                # one water level for the whole cave
SIZES = {
    "small": {"rooms": (3, 3), "want": ["crawl|sump", "ledge|squeeze"], "blind": 1, "loops": 0, "pit": 0.4},
    "medium": {"rooms": (4, 5), "want": ["ledge", "sump", "crawl"], "blind": 2, "loops": 1, "pit": 1.0},
}
NAME_A = ["Dry", "Red", "Still", "Blind", "Long", "Split", "Cold", "Narrow", "Sunk", "Quiet", "Broken", "Wind", "Echo", "Ember", "Hollow"]
NAME_B = ["throat", "stair", "cellar", "gallery", "well", "seam", "warren", "reach", "vault", "gut", "pocket", "rift", "sink", "keep"]


class Fail(Exception):
    pass


def _r(v):
    return round(float(v), 2)


def _inside(sh, x, y):
    """signed distance of one shape (cave.py's _shape_d for one point)"""
    if sh[0] == "c":
        return math.hypot(x - sh[1], y - sh[2]) - sh[3]
    if sh[0] == "e":
        return (math.hypot((x - sh[1]) / sh[3], (y - sh[2]) / sh[4]) - 1.0) * min(sh[3], sh[4])
    ax, ay, bx, by, w = sh[1:6]
    dx, dy = bx - ax, by - ay
    t = min(1.0, max(0.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(x - ax - t * dx, y - ay - t * dy) - w


class Part:
    """a room or a passage: its shapes, and the discs that stand for it when two parts are held against each other"""

    def __init__(self, shapes, near=()):
        self.shapes = shapes
        self.near = set(id(n) for n in near)
        self.discs = []
        for sh in shapes:
            if sh[0] == "c":
                self.discs.append((sh[1], sh[2], sh[3]))
            elif sh[0] == "e":
                a, b = sh[3], sh[4]
                m = min(a, b)
                for k in range(-2, 3):
                    q = (max(a, b) - m) * k / 2.0
                    self.discs.append((sh[1] + (q if a >= b else 0), sh[2] + (0 if a >= b else q), m * (1.0 - 0.09 * abs(k))))
            else:
                n = max(1, int(math.hypot(sh[3] - sh[1], sh[4] - sh[2]) / 0.6))
                for k in range(n + 1):
                    self.discs.append((sh[1] + (sh[3] - sh[1]) * k / n, sh[2] + (sh[4] - sh[2]) * k / n, sh[5]))

    def gap(self, other, skip=None):
        """rock between the two; skip = (x, y, r): where they are meant to meet"""
        best = 99.0
        for x, y, r in self.discs:
            if skip and math.hypot(x - skip[0], y - skip[1]) < skip[2]:
                continue
            for u, v, s in other.discs:
                best = min(best, math.hypot(x - u, y - v) - r - s)
        return best


class Cave:
    def __init__(self, seed, size="medium"):
        self.seed, self.size, self.cfg = int(seed), size, SIZES[size]

    def rng(self, tag):
        return random.Random(zlib.crc32(("%d/%s/%s" % (self.seed, self.size, tag)).encode()))

    # -------------------------------------------------------------- laying parts
    def fits(self, part, meets):
        """meets: {id(part): (x, y, r)} the parts it opens into, and where"""
        for x, y, r in part.discs:
            if x - r < LIMIT[0] or y - r < LIMIT[1] or x + r > LIMIT[2] or y + r > LIMIT[3]:
                return False
        for q in self.parts:
            m = meets.get(id(q))
            if part.gap(q, m) < (ROCK if m is None else 0.9):
                return False
        # the cut's own rock: nothing beside the mouth
        return all(math.hypot(x + 2.5, y - 2.5) - r > 4.6 or y > 8.0 for x, y, r in part.discs)

    def room(self, x, y, hd, rx, ry, dy, kind):
        """a room whose near wall is at x, y when one walks in along hd"""
        rho = rx * ry / math.hypot(ry * math.cos(hd), rx * math.sin(hd))
        cx, cy = x + math.cos(hd) * rho * 0.9, y + math.sin(hd) * rho * 0.9
        sh = ["c", _r(cx), _r(cy), _r(rx)] if abs(rx - ry) < 0.15 else ["e", _r(cx), _r(cy), _r(rx), _r(ry)]
        p = Part([sh])
        p.kind, p.c, p.r, p.dy, p.exits = kind, (cx, cy), (rx, ry), dy, [hd + math.pi]
        return p

    def door(self, R, hd, back=0.7):
        """the point on a room's wall that way, a step inside"""
        rx, ry = R.r
        rho = rx * ry / math.hypot(ry * math.cos(hd), rx * math.sin(hd)) - back
        return R.c[0] + math.cos(hd) * rho, R.c[1] + math.sin(hd) * rho

    def free(self, R, hd, sep=1.0):
        return all(abs((hd - e + math.pi) % math.tau - math.pi) > sep for e in R.exits)

    def tube(self, x, y, hd, length, w, r, bends=2):
        """a passage as straight stretches that turn a little: [shapes, end x, y, heading]"""
        out = []
        for k in range(bends):
            hd += r.uniform(-0.38, 0.38) if k else r.uniform(-0.12, 0.12)
            x1, y1 = x + math.cos(hd) * length / bends, y + math.sin(hd) * length / bends
            out.append(["s", _r(x), _r(y), _r(x1), _r(y1), _r(w * r.uniform(0.94, 1.08))])
            x, y = x1, y1
        return out, x, y, hd

    def ramp(self, shapes, a, b, w=0.5):
        """the floor along a passage from height a to b"""
        n = [math.hypot(s[3] - s[1], s[4] - s[2]) for s in shapes]
        at, out = 0.0, []
        for s, m in zip(shapes, n):
            u, v = at / sum(n), (at + m) / sum(n)
            if abs(a) > 0.01 or abs(b) > 0.01:
                out.append(["r", *s[1:5], _r(s[5] + w), _r(a + (b - a) * u), _r(a + (b - a) * v)])
            at += m
        return out

    def flat(self, R):
        """a room's own floor height"""
        s = R.shapes[0]
        if abs(R.dy) > 0.01:
            self.levels.append([*s[:3], *[_r(v + 0.3) for v in s[3:]], _r(R.dy)])

    def step(self, src, kind, rkind, r, main, tries=60):
        """leaves src by a passage of one kind into a new room"""
        for t in range(tries):
            hd = r.uniform(-math.pi, math.pi)
            if main and math.sin(hd) < -0.55:
                continue                              # the way goes on into the hill
            if not self.free(src, hd):
                continue
            size = 1.0 - 0.3 * t / tries
            x, y = self.door(src, hd)
            meet = {id(src): (x, y, 3.2)}
            got = getattr(self, "_" + kind)(src, x, y, hd, rkind, r, meet, size)
            if got:
                src.exits.append(hd)
                got.main, got.by = main, kind
                return got
        return None

    def _put(self, src, shapes, R, meet, end):
        P = Part(shapes)
        P.kind = "way"
        if not self.fits(P, meet) or not self.fits(R, {}) or R.gap(P, (end[0], end[1], 3.2)) < 0.9:
            return False
        self.parts += [P, R]
        self.rooms.append(R)
        self.flat(R)
        self.ways.append((src, R, P))
        return True

    SIZE_OF = {"hall": ((4.8, 6.4), (3.6, 5.0)), "round": ((3.8, 4.8), (3.6, 4.6)), "low": ((4.0, 5.4), (2.6, 3.4)),
               "pocket": ((1.5, 2.2), (1.4, 2.0)), "heart": ((5.2, 6.4), (4.4, 5.4)), "knot": ((1.9, 2.2), (1.9, 2.2))}

    def _size(self, rkind, r, k):
        a, b = self.SIZE_OF[rkind]
        rx, ry = r.uniform(*a) * k, r.uniform(*b) * k
        return (rx, ry) if r.random() < 0.6 else (ry, rx)

    def _walk(self, src, x, y, hd, rkind, r, meet, k, width=(1.05, 1.35), length=(4.5, 9.0)):
        sh, x1, y1, h1 = self.tube(x, y, hd, r.uniform(*length), r.uniform(*width), r)
        dy = max(0.0, min(1.4, src.dy + r.choice((0.0, 0.6, 0.9, -0.6)))) if rkind != "heart" or not self.wet_room else 0.0
        R = self.room(x1 - math.cos(h1) * 0.7, y1 - math.sin(h1) * 0.7, h1, *self._size(rkind, r, k), dy, rkind)
        if not self._put(src, sh, R, meet, (x1, y1)):
            return None
        self.levels += self.ramp(sh, src.dy, dy)
        return R

    def _crawl(self, src, x, y, hd, rkind, r, meet, k):
        n = r.uniform(4.5, 6.5)
        w = _r(r.uniform(0.92, 1.0))
        x1, y1 = x + math.cos(hd) * n, y + math.sin(hd) * n
        sh = [["s", _r(x), _r(y), _r(x1), _r(y1), w]]
        R = self.room(x1 - math.cos(hd) * 0.7, y1 - math.sin(hd) * 0.7, hd, *self._size(rkind, r, k), src.dy, rkind)
        if not self._put(src, sh, R, meet, (x1, y1)):
            return None
        self.levels += self.ramp(sh, src.dy, src.dy)
        self.spec["crawl"] = sh[0]
        return R

    def _squeeze(self, src, x, y, hd, rkind, r, meet, k):
        n = r.uniform(5.0, 7.5)
        x1, y1 = x + math.cos(hd) * n, y + math.sin(hd) * n
        sh = [["s", _r(x), _r(y), _r(x1), _r(y1), 0.5]]
        R = self.room(x1 - math.cos(hd) * 0.8, y1 - math.sin(hd) * 0.8, hd, *self._size(rkind, r, k), src.dy, rkind)
        if not self._put(src, sh, R, meet, (x1, y1)):
            return None
        self.levels += self.ramp(sh, src.dy, src.dy)
        self.spec["squeeze"] = [list(sh[0])]
        return R

    def _sump(self, src, x, y, hd, rkind, r, meet, k):
        """the passage dips under the water between two dry rooms: he swims its middle"""
        if src.dy != 0.0:
            return None
        sh, x1, y1, h1 = self.tube(x, y, hd, r.uniform(7.0, 9.5), 1.2, r)
        R = self.room(x1 - math.cos(h1) * 0.7, y1 - math.sin(h1) * 0.7, h1, *self._size(rkind, r, k), 0.0, rkind)
        if not self._put(src, sh, R, meet, (x1, y1)):
            return None
        mx, my = sh[0][3], sh[0][4]
        for s, (u, v) in zip(sh, ((0.24, 1.0), (0.0, 0.76))):
            ax, ay = s[1] + (s[3] - s[1]) * u, s[2] + (s[4] - s[2]) * u
            bx, by = s[1] + (s[3] - s[1]) * v, s[2] + (s[4] - s[2]) * v
            self.spec["water"].append(["s", _r(ax), _r(ay), _r(bx), _r(by), 1.45, SURF])
            self.levels.append(["r", _r(ax), _r(ay), _r(bx), _r(by), 1.7, *((-0.25, -1.3) if u else (-1.3, -0.25))])
        self.levels.append(["c", _r(mx), _r(my), 1.6, -1.9])
        self.spec["deep"].append(["c", _r(mx), _r(my), 2.2])
        return R

    def _ledge(self, src, x, y, hd, rkind, r, meet, k):
        """up a slope of scree to a ledge, and off it a sheer drop into the next room"""
        up = r.uniform(2.6, 3.2)
        n = up / r.uniform(0.52, 0.6)
        w = r.uniform(1.25, 1.4)
        ax, ay = x + math.cos(hd) * 1.2, y + math.sin(hd) * 1.2
        bx, by = ax + math.cos(hd) * n, ay + math.sin(hd) * n
        scree = ["s", _r(ax), _r(ay), _r(bx), _r(by), _r(w)]
        lx, ly = bx + math.cos(hd) * 1.7, by + math.sin(hd) * 1.7
        down = hd + r.choice((-1, 1)) * r.uniform(0.35, 1.5)
        if math.cos(down) + math.sin(down) > 0.75:
            return None                               # its face must not look away from the camera
        d = (math.cos(down), math.sin(down))
        fx, fy = lx + d[0] * 5.0, ly + d[1] * 5.0
        dy = src.dy if src.dy == 0.0 else 0.0
        R = self.room(fx - d[0] * 0.9, fy - d[1] * 0.9, down, *self._size(rkind, r, k), dy, rkind)
        ways = [["s", _r(x), _r(y), _r(ax), _r(ay), 1.15], scree, ["c", _r(lx), _r(ly), 2.0],
                ["s", _r(lx + d[0] * 1.4), _r(ly + d[1] * 1.4), _r(fx), _r(fy), 1.1]]
        if not self._put(src, ways, R, meet, (fx, fy)):
            return None
        top = src.dy + up
        self.levels += [["r", *scree[1:5], _r(w + 0.5), _r(src.dy), _r(top)], ["c", _r(lx), _r(ly), 2.5, _r(top)]]
        if src.dy:
            self.levels.append(["r", *ways[0][1:5], 1.6, _r(src.dy), _r(src.dy)])
        ex, ey = lx + d[0] * 2.5, ly + d[1] * 2.5
        self.spec["drops"] = [[_r(ex - d[1] * 1.05), _r(ey + d[0] * 1.05), _r(ex + d[1] * 1.05), _r(ey - d[0] * 1.05), _r(top - dy)]]
        self.spec["scree"] = [list(scree)]
        self.ledge = (lx, ly)
        self.spec["deep"].append([*R.shapes[0][:3], *[_r(v + 0.3) for v in R.shapes[0][3:]]])
        return R

    def loop(self, r):
        """one more way between two rooms that are not joined yet"""
        joined = {frozenset((id(a), id(b))) for a, b, _p in self.ways}
        pairs = [(a, b) for i, a in enumerate(self.rooms) for b in self.rooms[i + 1:]
                 if frozenset((id(a), id(b))) not in joined and "pocket" not in (a.kind, b.kind)
                 and not getattr(a, "hidden", False) and not getattr(b, "hidden", False)]
        pairs.sort(key=lambda p: math.hypot(p[0].c[0] - p[1].c[0], p[0].c[1] - p[1].c[1]))
        for a, b in pairs:
            for t in range(24):
                h = math.atan2(b.c[1] - a.c[1], b.c[0] - a.c[0]) + r.uniform(-0.7, 0.7)
                g = math.atan2(a.c[1] - b.c[1], a.c[0] - b.c[0]) + r.uniform(-0.7, 0.7)
                p, q = self.door(a, h), self.door(b, g)
                if not self.free(a, h, 0.8) or not self.free(b, g, 0.8) or abs(a.dy - b.dy) > 0.3 * math.dist(p, q):
                    continue
                m = ((p[0] + q[0]) / 2 + r.uniform(-1.5, 1.5), (p[1] + q[1]) / 2 + r.uniform(-1.5, 1.5))
                w = _r(r.uniform(1.0, 1.2))
                sh = [["s", _r(p[0]), _r(p[1]), _r(m[0]), _r(m[1]), w], ["s", _r(m[0]), _r(m[1]), _r(q[0]), _r(q[1]), w]]
                P = Part(sh)
                if self.fits(P, {id(a): (*p, 3.0), id(b): (*q, 3.0)}):
                    P.kind = "way"
                    self.parts.append(P)
                    self.ways.append((a, b, P))
                    self.levels += self.ramp(sh, a.dy, b.dy)
                    a.exits.append(h)
                    b.exits.append(g)
                    return True
        return False

    # -------------------------------------------------------------- the whole cave
    def build(self):
        for k in range(900):
            self.tried = k
            if self._try(self.rng("plan/%d" % k)):
                p = self._finish()
                if [not h["hidden"] for h in p["rooms"]] == reach(p):      # every room on foot, but the one past the squeeze
                    return p
        raise Fail("no cave for %d %s" % (self.seed, self.size))

    def _try(self, r):
        cfg = self.cfg
        self.parts, self.rooms, self.ways, self.levels = [], [], [], []
        self.spec = {"water": [], "deep": [], "scree": [], "squeeze": [], "drops": []}
        self.ledge, self.wet_room = None, False
        # the way in from the mouth: always the same first steps, then the first room
        x1, y1 = r.uniform(-0.6, 0.8), r.uniform(9.6, 11.2)
        first = Part([["s", 1.0, 5.4, _r(x1), _r(y1), 1.45]])
        first.kind = "way"
        A = self.room(x1, y1 - 0.8, math.pi / 2, *self._size("hall", r, 1.0), 0.0, "hall")
        A.main, A.by = True, "mouth"
        if A.shapes[0][2] - A.r[1] < 8.0 or not self.fits(A, {}):
            return False
        self.parts, self.rooms = [first, A], [A]
        self.ways.append((None, A, first))
        want = [r.choice(w.split("|")) for w in cfg["want"]]
        r.shuffle(want)
        n, cur = r.randint(*cfg["rooms"]), A
        for i in range(1, n):
            last = i == n - 1
            left = n - i
            kinds = [w for w in want if w not in ("squeeze", "crawl")]
            if left > len(kinds) and r.random() < 0.5 or not kinds:
                kinds = ["walk"] + kinds
            got = None
            for k in kinds + ["walk"]:
                got = self.step(cur, k, "heart" if last else r.choice(("hall", "round", "low")), r, True)
                if got:
                    if k in want:
                        want.remove(k)
                    break
            if not got:
                return False
            cur = got
        self.heart = cur
        if any(w in want for w in ("ledge", "sump")):
            return False
        # blind side ways: the crawl it still owes, an alcove behind a knot, and through the squeeze a hidden room
        side = [R for R in self.rooms[:-1]]
        r.shuffle(side)
        todo = [w for w in want if w == "crawl"] + ["walk"] * cfg["blind"]
        done = 0
        for k in todo[:max(cfg["blind"], len(todo) - 1)]:
            if any(self.step(R, k, "pocket", r, False, 30) for R in side):
                done += 1
        if done < cfg["blind"] or "crawl" in want and "crawl" not in self.spec:
            return False
        if self.size == "medium" or "squeeze" in want:
            hid = None
            for R in [self.heart] + side:
                hid = self.step(R, "squeeze", "round" if self.size == "medium" else "pocket", r, False, 40)
                if hid:
                    break
            if not hid:
                return False
            hid.hidden = True
            self.spec["deep"].append([*hid.shapes[0][:3], *[_r(v + 0.3) for v in hid.shapes[0][3:]]])
        n = 0
        while n < cfg["loops"] and self.loop(r):
            n += 1
        return n >= cfg["loops"]

    # -------------------------------------------------------------- what stands in it
    def _spot(self, R, r, room, back=None, tries=200):
        """a place on a room's floor clear of everything put down so far; back = by the far wall, where he sees it"""
        for _ in range(tries):
            a = r.uniform(0, math.tau) if back is None else math.pi / 4 + r.uniform(-0.9, 0.9)
            q = r.uniform(0.15, 0.8) if back is None else back
            x, y = R.c[0] + math.cos(a) * R.r[0] * q, R.c[1] + math.sin(a) * R.r[1] * q
            if all(math.hypot(x - u, y - v) > s + room for u, v, s in self.taken) and self._off_way(x, y, room):
                return _r(x), _r(y)
        return None

    def _off_way(self, x, y, room):
        """not in anybody's way: clear of the lines from each room's middle to its doors"""
        for a, b, P in self.ways:
            for R, s in ((a, P.shapes[0][1:3]), (b, P.shapes[-1][3:5] if P.shapes[-1][0] == "s" else P.shapes[-1][1:3])):
                if R is None:
                    continue
                line = ["s", R.c[0], R.c[1], s[0] + 0.001, s[1], 0.0]
                if _inside(line, x, y) < room + 0.75:
                    return False
        return True

    def _finish(self):
        r = self.rng("things")
        sp = self.spec
        shapes = [s for P in self.parts for s in P.shapes]
        self.taken = []
        d = {"pillars": [], "spikes": [], "boulders": [], "fungus": [], "crystals": [], "drips": [], "homes": [], "props": []}
        blocks = []
        # a pit in a big dry room off the straight way
        pit = None
        if r.random() < self.cfg["pit"]:
            for R in sorted(self.rooms[1:], key=lambda q: -min(q.r)):
                if min(R.r) < 3.2 or any(_inside(w, *R.c) < 4.0 for w in sp["water"]):
                    continue
                for k in range(60):
                    a, q = r.uniform(0, math.tau), r.uniform(0.3, 0.62)
                    x, y = R.c[0] + math.cos(a) * R.r[0] * q, R.c[1] + math.sin(a) * R.r[1] * q
                    if _inside(R.shapes[0], x, y) < -1.75 and self._off_way(x, y, 1.45):
                        pit = [_r(x), _r(y), 1.45, 3.5]
                        self.taken.append((x, y, 2.4))
                        break
                if pit:
                    break
        ends = [R for R in self.rooms if R.kind == "pocket" and not getattr(R, "hidden", False)]
        hid = [R for R in self.rooms if getattr(R, "hidden", False)]
        # finds: at the end of every blind way, in the hidden room, in the heart; the pit has its own
        for R, kind in [(self.heart, "heart")] + [(R, "hidden") for R in hid] + [(R, "end") for R in ends]:
            at = self._spot(R, r, 0.5, 0.45) or self._spot(R, r, 0.3) or (_r(R.c[0]), _r(R.c[1]))
            d["props"].append([kind, *at])
            self.taken.append((*at, 0.9))
        big = [R for R in self.rooms if min(R.r) > 2.4]
        for R in big:
            if R is not self.rooms[0] and r.random() < 0.45 or R is self.heart:
                at = self._spot(R, r, 1.0)
                if at:
                    d["pillars"].append([*at, _r(r.uniform(0.6, 0.8))])
                    blocks.append(["c", *at, d["pillars"][-1][2]])
                    self.taken.append((*at, 1.2))
            for _ in range(r.randint(1, 2)):
                at = self._spot(R, r, 0.8)
                if at:
                    q = _r(r.uniform(0.45, 0.8))
                    d["boulders"].append([*at, q])
                    blocks.append(["c", *at, q])
                    self.taken.append((*at, q + 0.4))
            for _ in range(r.randint(2, 5)):
                at = self._spot(R, r, 0.35, r.uniform(0.7, 0.88) if r.random() < 0.6 else None)
                if at:
                    d["spikes"].append([*at, _r(r.uniform(0.4, 1.4))])
                    self.taken.append((*at, 0.4))
                    if d["spikes"][-1][2] > 0.8:
                        blocks.append(["c", *at, 0.35])
            d["homes"].append([_r(R.c[0] + r.uniform(-1, 1)), _r(R.c[1] + r.uniform(-1, 1))])
            if r.random() < 0.7:
                at = self._spot(R, r, 0.1)
                if at:
                    d["drips"].append([*at, _r(r.uniform(2.6, 5.4))])
        # what glows grows on the far walls, never in every room: some stay black
        lit = [R for R in big if R is not self.heart]
        r.shuffle(lit)
        for R in lit[:max(1, len(lit) * 2 // 3)]:
            for _ in range(r.randint(1, 2)):
                a = math.pi / 4 + r.uniform(-0.75, 0.75)
                x, y = R.c[0] + math.cos(a) * (R.r[0] + 0.05), R.c[1] + math.sin(a) * (R.r[1] + 0.05)
                if all(P is R or _inside(s, x, y) > 0.4 for P in self.parts for s in P.shapes):
                    d["fungus"].append([_r(x), _r(y), r.randint(5, 7), _r(R.dy)])
        for R in [self.heart] + hid:
            for _ in range(r.randint(3, 4) if R is self.heart else 1):
                at = self._spot(R, r, 0.5, r.uniform(0.78, 0.9))
                if at:
                    d["crystals"].append([*at, _r(R.dy), r.randint(1, 9999)])
                    blocks.append(["c", *at, 0.5])
                    self.taken.append((*at, 0.9))
        x0 = min(x - q for P in self.parts for x, y, q in P.discs) - 3.0
        x1 = max(x + q for P in self.parts for x, y, q in P.discs) + 3.0
        y1 = max(y + q for P in self.parts for x, y, q in P.discs) + 3.0
        rn = self.rng("name")
        out = {"seed": self.seed, "size": self.size, "name": rn.choice(NAME_A) + rn.choice(NAME_B),
               "shapes": shapes, "levels": self.levels, "blocks_c": blocks, "dress": d,
               "body": [_r(min(x0, -12.0)), -0.5, _r(max(x1, 13.0)), _r(max(y1, 17.0))],
               "rooms": [{"kind": R.kind, "c": [_r(R.c[0]), _r(R.c[1])], "r": [_r(R.r[0]), _r(R.r[1])], "dy": _r(R.dy), "by": R.by,
                          "main": R.main, "hidden": getattr(R, "hidden", False)} for R in self.rooms]}
        out.update({k: v for k, v in sp.items() if v})
        if pit:
            out["pit"] = pit
        return out


def floor(p, x, y):
    """the floor's height (the game's cave_floor_dy)"""
    up = down = 0.0
    for lv in p["levels"]:
        if lv[0] == "c":
            v = lv[4] * min(1.0, max(0.0, (lv[3] - math.hypot(x - lv[1], y - lv[2])) / 0.5))
        elif lv[0] == "e":
            v = lv[5] * min(1.0, max(0.0, -_inside(lv[:5], x, y) / 0.5))
        else:
            dx, dy = lv[3] - lv[1], lv[4] - lv[2]
            t = min(1.0, max(0.0, ((x - lv[1]) * dx + (y - lv[2]) * dy) / (dx * dx + dy * dy)))
            q = math.hypot(x - lv[1] - t * dx, y - lv[2] - t * dy)
            v = (lv[6] + (lv[7] - lv[6]) * t) * min(1.0, max(0.0, (lv[5] - q) / 0.5))
        up, down = max(up, v), min(down, v)
    return up + down


def reach(p, rope=True):
    """walks the whole plan on a grid from the mouth: which rooms he gets to on foot (rope = down the ledge too).
    Rules as in the game: rock, things, no step steeper than he climbs, no walking off a drop"""
    st = 0.25
    def ok(x, y):
        if min(_inside(s, x, y) for s in p["shapes"]) > -0.25 or any(_inside(s, x, y) < -0.1 for s in p.get("squeeze", [])):
            return False
        if "pit" in p and math.hypot(x - p["pit"][0], y - p["pit"][1]) < p["pit"][2] + 0.15:
            return False
        return all(math.hypot(x - b[1], y - b[2]) > b[3] + 0.2 for b in p["blocks_c"])
    start = (4, 28)
    seen, todo = {start}, [start]
    fl = {}
    def f(c):
        if c not in fl:
            fl[c] = floor(p, c[0] * st, c[1] * st)
        return fl[c]
    while todo:
        c = todo.pop()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (c[0] + dx, c[1] + dy)
            if q in seen or not ok(q[0] * st, q[1] * st):
                continue
            rise = f(q) - f(c)
            if rise > st * 1.2 or rise < -st * 1.6:
                near = rope and "drops" in p and min(math.hypot(q[0] * st - e[0], q[1] * st - e[1]) for e in [((p["drops"][0][0] + p["drops"][0][2]) / 2, (p["drops"][0][1] + p["drops"][0][3]) / 2)]) < 1.6
                if not near:
                    continue
            seen.add(q)
            todo.append(q)
    out = []
    for R in p["rooms"]:
        out.append(any(math.hypot(c[0] * st - R["c"][0], c[1] * st - R["c"][1]) < min(R["r"]) * 0.8 for c in seen))
    return out


def draw(plans, path):
    from PIL import Image, ImageDraw
    k = 9
    W, H = 54 * k, 54 * k
    im = Image.new("RGB", (W * len(plans), H), (28, 24, 24))
    dr = ImageDraw.Draw(im)
    for i, p in enumerate(plans):
        def P(x, y):
            return i * W + (x + 25.5) * k, H - (y + 3) * k
        for sh in p["shapes"]:
            for x, y, r in Part([sh]).discs if sh[0] != "e" else []:
                a, b = P(x - r, y + r), P(x + r, y - r)
                v = max(0, min(255, int(120 + 45 * floor(p, x, y))))
                dr.ellipse([a, b], fill=(v, int(v * 0.85), int(v * 0.7)))
            if sh[0] == "e":
                v = max(0, min(255, int(120 + 45 * floor(p, sh[1], sh[2]))))
                dr.ellipse([P(sh[1] - sh[3], sh[2] + sh[4]), P(sh[1] + sh[3], sh[2] - sh[4])], fill=(v, int(v * 0.85), int(v * 0.7)))
        for sh in p.get("water", []):
            dr.line([P(sh[1], sh[2]), P(sh[3], sh[4])], fill=(60, 120, 150), width=int(1.6 * k))
        for sh in p.get("squeeze", []):
            dr.line([P(sh[1], sh[2]), P(sh[3], sh[4])], fill=(220, 90, 60), width=k)
        for e in p.get("drops", []):
            dr.line([P(e[0], e[1]), P(e[2], e[3])], fill=(240, 230, 90), width=4)
        for b in p["blocks_c"]:
            dr.ellipse([P(b[1] - b[3], b[2] + b[3]), P(b[1] + b[3], b[2] - b[3])], fill=(60, 54, 50))
        if "pit" in p:
            x, y, r = p["pit"][:3]
            dr.ellipse([P(x - r, y + r), P(x + r, y - r)], fill=(0, 0, 0))
        for n, c in (("fungus", (90, 220, 170)), ("crystals", (130, 170, 240)), ("props", (250, 120, 220))):
            for e in p["dress"][n]:
                x, y = (e[1], e[2]) if n == "props" else (e[0], e[1])
                dr.ellipse([P(x - .4, y + .4), P(x + .4, y - .4)], fill=c)
        dr.text((i * W + 8, 8), "%d %s  %s" % (p["seed"], p["name"], "".join("x" if q else "-" for q in reach(p))), fill=(255, 255, 255))
    im.save(path)


if __name__ == "__main__":
    a = sys.argv[1:]
    size = a[1] if len(a) > 1 else "medium"
    if ".." in a[0]:
        lo, hi = a[0].split("..")
        plans = [Cave(s, size).build() for s in range(int(lo), int(hi) + 1)]
        draw(plans, a[2])
    else:
        p = Cave(a[0], size).build()
        if len(a) > 2:
            draw([p], a[2])
        print(json.dumps(p))
