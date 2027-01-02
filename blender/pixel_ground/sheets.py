"""The ground's painted sheets (01-01, Grigor: "Look at the terrain for the forest and notice we see boxy terrain compared
to the good sand details", "always consider modularity, layering and other aspects so we can add it all to the library").

A sheet is one kind of ground cover (short turf, fallen leaves, a conifer wood's floor, bare soil, loose stones, bare rock),
built out of thousands of real little shapes and looked at through the game's camera (35 degrees down), so blades stand up,
stones have a foot and leaves lie on each other. It has no colour of its own land in it: what is written is how each dot
differs from the sheet's middle colour (0.5 = the same), so a land tints it with its own paint and any world can use it.

Each sheet is drawn at four sizes of dot (0.025, 0.05, 0.1, 0.2 m), each from shapes that are never smaller than a dot of it
and over twice the ground: no flicker far away, and no pattern that shows. 256 x 256 dots, and every edge fits the other.

  python3 blender/pixel_ground/sheets.py <out dir> [sheet,sheet|all] [level,level|all]     (about 20 s a picture)
  python3 blender/pixel_ground/sheets.py pack <dir>       -> godot-game/game/pixel/ground/sheets.bin (a webp: 4 dots x 8 kinds)

A new kind of ground = one more function that lays layers on a Patch, and its name in SHEETS.
"""
import json
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "../../godot-game/game/pixel/ground"))
N = 256
DOT = [0.025, 0.05, 0.1, 0.2]
SIN = math.sin(math.radians(35.0))
SS = 3


def rot_z(a):
    c, s = np.cos(a), np.sin(a)
    return c, s


class Patch:
    """a piece of ground that repeats; layers are laid on it one after the other"""

    def __init__(self, seed, t):
        self.r = np.random.default_rng(seed)
        self.t = t                                    # metres a dot
        self.W, self.D = N * t, N * t / SIN           # metres across, and into the picture
        self.V, self.F, self.C = [], [], []
        self.n = 0
        self._nz = {}

    # ---- numbers that repeat with the patch
    def noise(self, size, seed=0):
        """a smooth picture 0..1 of blobs about `size` metres wide"""
        k = (size, seed)
        if k not in self._nz:
            g = np.random.default_rng(1000 + seed * 77 + int(size * 1000))
            M = 512
            f = np.fft.fft2(g.standard_normal((M, M)))
            fy = np.fft.fftfreq(M, self.D / M)[:, None]
            fx = np.fft.fftfreq(M, self.W / M)[None]
            q = np.hypot(fx, fy) * size
            a = np.real(np.fft.ifft2(f * np.exp(-(q * 1.5) ** 2)))
            order = a.ravel().argsort().argsort().reshape(M, M) / (M * M - 1.0)
            self._nz[k] = order
        return self._nz[k]

    def at(self, size, p, seed=0):
        a = self.noise(size, seed)
        M = a.shape[0]
        x, y = (p[:, 0] / self.W) % 1.0 * M, (p[:, 1] / self.D) % 1.0 * M
        i, j = np.floor(x).astype(int), np.floor(y).astype(int)
        u, v = x - i, y - j
        i1, j1, i, j = (i + 1) % M, (j + 1) % M, i % M, j % M
        return (a[j, i] * (1 - u) + a[j, i1] * u) * (1 - v) + (a[j1, i] * (1 - u) + a[j1, i1] * u) * v

    def spots(self, per_m2, where=None):
        """places for about so many things a square metre; where(p) 0..1 = how many of them stay"""
        n = int(per_m2 * self.W * self.D)
        p = self.r.random((n, 2)) * [self.W, self.D]
        return p if where is None else p[self.r.random(n) < where(p)]

    def size(self, natural, least=1.0):
        """a thing is drawn at least `least` dots wide: (its size, how many fewer there are, how much of its contrast is left)"""
        s = max(natural, least * self.t)
        k = natural / s
        return s, k * k, 0.35 + 0.65 * k

    def lift(self, p):
        return (self.at(1.6, p, 91) - 0.5) * 0.10 + (self.at(0.5, p, 92) - 0.5) * 0.035

    # ---- shapes
    def add(self, p, verts, faces, cols):
        """p (m,2): where; verts (m,k,3) round it; faces (f,3) or (f,4); cols (m,k,3)"""
        if len(p) == 0:
            return
        v = verts.copy()
        v[..., 0] += p[:, None, 0]
        v[..., 1] += p[:, None, 1]
        v[..., 2] += self.lift(p)[:, None]
        reach = np.abs(verts).max() + 0.05
        vs, cs = [v], [cols]
        for dx in (-1, 0, 1):                        # what hangs over an edge comes in at the other
            for dy in (-1, 0, 1):
                if dx or dy:
                    x, y = p[:, 0] + dx * self.W, p[:, 1] + dy * self.D
                    lift = verts[..., 2].max() * 1.5
                    k = (x > -reach) & (x < self.W + reach) & (y > -reach - lift) & (y < self.D + reach)
                    if k.any():
                        vs.append(v[k] + np.array([dx * self.W, dy * self.D, 0.0]))
                        cs.append(cols[k])
        v, c = np.concatenate(vs), np.concatenate(cs)
        m, k = v.shape[:2]
        f = np.asarray(faces)
        if f.shape[1] == 3:
            f = np.concatenate([f, f[:, 2:]], 1)
        self.F.append((f[None] + (np.arange(m) * k)[:, None, None] + self.n).reshape(-1, 4))
        self.V.append(v.reshape(-1, 3))
        self.C.append(np.clip(c, 0.005, 1.0).reshape(-1, 3))
        self.n += m * k

    def tone(self, n, cols, spread=0.10, weights=None):
        cols = np.asarray(cols, float)
        i = self.r.choice(len(cols), n, p=None if weights is None else np.asarray(weights) / np.sum(weights))
        return cols[i] * (1.0 + (self.r.random((n, 1)) - 0.5) * 2 * spread)

    def floor(self, col, rough=0.02, mott=0.16, size=0.35, seed=3):
        """the bare ground under it all: a fine grid, bumpy, mottled"""
        M = 360
        gx, gy = np.meshgrid(np.linspace(-0.1, 1.1, M) * self.W, np.linspace(-0.1, 1.1, M) * self.D)
        p = np.stack([gx.ravel(), gy.ravel()], 1)
        a, b = self.at(size, p, seed), self.at(max(size * 0.3, self.t * 2.5), p, seed + 1)
        z = self.lift(p) + (b - 0.5) * 2 * rough
        c = np.asarray(col)[None] * (1.0 + (a - 0.5)[:, None] * 2 * mott + (b - 0.5)[:, None] * mott)
        j, i = np.meshgrid(np.arange(M - 1), np.arange(M - 1), indexing="ij")
        q = (j * M + i).ravel()
        self.F.append(np.stack([q, q + 1, q + M + 1, q + M], 1) + self.n)
        self.V.append(np.concatenate([p, z[:, None]], 1))
        self.C.append(np.clip(c, 0.005, 1))
        self.n += M * M

    def blades(self, p, length, width, cols, lean=0.5, root=0.55, tip=1.12, flat=0.0, toward=None):
        """grass: each a bent strip that narrows, dark at the root and light at the tip"""
        n = len(p)
        a = self.r.random(n) * math.tau if toward is None else toward + self.r.normal(0, 0.5, n)
        L = length * self.r.uniform(0.65, 1.25, n) if np.isscalar(length) else length * self.r.uniform(0.75, 1.2, n)
        w = width * self.r.uniform(0.7, 1.15, n)
        b = lean * self.r.uniform(0.4, 1.4, n)
        d = np.stack([np.cos(a), np.sin(a)], 1)
        side = np.stack([np.ones(n), np.zeros(n)], 1)                      # (always broad to the camera: thinner than a dot it would be gone)
        side = side * 0.8 + 0.35 * np.stack([-d[:, 1], d[:, 0]], 1)
        V, C = np.zeros((n, 7, 3)), np.zeros((n, 7, 3))
        for k, (u, ww) in enumerate([(0.0, 1.0), (0.45, 0.95), (0.78, 0.62), (1.0, 0.0)]):
            out = d * (L * b * u * u)[:, None]
            z = L * (u - 0.35 * b * u * u) * (1.0 - flat) + 0.004
            col = cols * (root + (tip - root) * u)
            if k < 3:
                for s in (0, 1):
                    V[:, k * 2 + s, :2] = out + side * ((s - 0.5) * w * ww)[:, None]
                    V[:, k * 2 + s, 2] = z
                    C[:, k * 2 + s] = col
            else:
                V[:, 6, :2], V[:, 6, 2], C[:, 6] = out, z, col
        self.add(p, V, [[0, 1, 3, 3], [0, 3, 2, 2], [2, 3, 5, 5], [2, 5, 4, 4], [4, 5, 6, 6]], C)

    def leaves(self, p, length, cols, slim=0.5, tilt=0.35, fold=0.18, up=0.012, vein=1.14):
        """fallen leaves: a pointed oval folded along its middle, lying this way and that"""
        n = len(p)
        a = self.r.random(n) * math.tau
        L = length * self.r.uniform(0.7, 1.25, n)
        pts = np.array([[-0.5, 0, 0], [-0.18, 0.42, 1], [0.22, 0.34, 1], [0.5, 0, 0], [0.22, -0.34, 1], [-0.18, -0.42, 1]])
        x = pts[None, :, 0] * L[:, None]
        y = pts[None, :, 1] * (L * slim)[:, None]
        z = pts[None, :, 2] * (L * fold * self.r.uniform(-0.6, 1.0, n))[:, None]
        tx, ty = self.r.normal(0, tilt, n), self.r.normal(0, tilt, n)
        z = z + x * tx[:, None] + y * ty[:, None]
        z = z - z.min(1, keepdims=True) + up * self.r.uniform(0.3, 2.2, n)[:, None]
        c, s = np.cos(a)[:, None], np.sin(a)[:, None]
        V = np.stack([x * c - y * s, x * s + y * c, z], 2)
        C = np.repeat(cols[:, None], 6, 1)
        C[:, [1, 2]] *= vein
        C[:, [4, 5]] *= 2.0 - vein
        self.add(p, V, [[0, 1, 2, 3], [0, 3, 4, 5]], C)

    def sticks(self, p, length, width, cols, bend=0.25, up=0.01, kids=0.0):
        """twigs, needles, roots: a bent three-sided rod lying down, light along its top"""
        n = len(p)
        a = self.r.random(n) * math.tau
        L = length * self.r.uniform(0.5, 1.3, n)
        w = width * self.r.uniform(0.7, 1.2, n)
        b = self.r.normal(0, bend, n)
        K = 4
        V, C = np.zeros((n, K * 3, 3)), np.zeros((n, K * 3, 3))
        for k in range(K):
            u = k / (K - 1) - 0.5
            x, y = u * L, b * L * (0.25 - u * u) * 1.6
            ww = w * (1.0 - 0.55 * abs(u + 0.3))
            for s, (o, z, t) in enumerate([(-0.5, 0.0, 0.62), (0.0, 0.9, 1.18), (0.5, 0.0, 0.80)]):
                yy = y + o * ww
                V[:, k * 3 + s, 0] = x * np.cos(a) - yy * np.sin(a)
                V[:, k * 3 + s, 1] = x * np.sin(a) + yy * np.cos(a)
                V[:, k * 3 + s, 2] = z * ww + up
                C[:, k * 3 + s] = cols * t
        F = []
        for k in range(K - 1):
            for s in range(3):
                i, j = k * 3 + s, k * 3 + (s + 1) % 3
                F.append([i, j, j + 3, i + 3])
        self.add(p, V, F, C)
        if kids > 0 and n:
            m = self.r.random(n) < kids
            o = (self.r.random(m.sum()) - 0.5) * L[m] * 0.6
            q = p[m] + np.stack([np.cos(a[m]) * o, np.sin(a[m]) * o], 1)
            self.sticks(q, length * 0.45, width * 0.7, cols[m], bend, up)

    def stones(self, p, size, cols, flat=0.62, sink=0.28, jag=0.20, top=1.16, foot=0.62, kinds=14):
        """pebbles to boulders: a cut, lumpy ball pressed into the ground; flat faces, a light top, a dark foot"""
        if len(p) == 0:
            return
        t = (1 + 5 ** 0.5) / 2
        ico = np.array([[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]], float)
        ico /= np.linalg.norm(ico, axis=1, keepdims=True)
        fs = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
        vs, mid = list(map(tuple, ico)), {}

        def half(i, j):
            k = (min(i, j), max(i, j))
            if k not in mid:
                m = np.add(vs[i], vs[j])
                vs.append(tuple(m / np.linalg.norm(m)))
                mid[k] = len(vs) - 1
            return mid[k]
        f2 = []
        for a, b, c in fs:
            ab, bc, ca = half(a, b), half(b, c), half(c, a)
            f2 += [[a, ab, ca], [b, bc, ab], [c, ca, bc], [ab, bc, ca]]
        ball = np.array(vs)
        kind = self.r.integers(0, kinds, len(p))
        g = np.random.default_rng(5)
        for k in range(kinds):
            m = np.nonzero(kind == k)[0]
            if len(m) == 0:
                continue
            b = ball.copy()
            for _ in range(7):                        # cut flat on some sides
                d = g.standard_normal(3)
                d /= np.linalg.norm(d)
                h = g.uniform(0.55, 0.9)
                over = np.maximum(b @ d - h, 0.0)
                b -= over[:, None] * d
            b *= 1.0 + g.normal(0, jag * 0.35, (len(b), 1))
            st = np.array([g.uniform(0.85, 1.35), g.uniform(0.75, 1.1), flat * g.uniform(0.7, 1.2)])
            b = b * st
            a = self.r.random(len(m)) * math.tau
            s = (size if np.isscalar(size) else size[m]) * (self.r.uniform(0.6, 1.3, len(m)) if np.isscalar(size) else 1.0) * 0.5
            x = (b[None, :, 0] * np.cos(a)[:, None] - b[None, :, 1] * np.sin(a)[:, None]) * s[:, None]
            y = (b[None, :, 0] * np.sin(a)[:, None] + b[None, :, 1] * np.cos(a)[:, None]) * s[:, None]
            zz = b[None, :, 2] * s[:, None] + (st[2] * (1.0 - 2 * sink)) * s[:, None]
            u = np.clip((b[:, 2] / st[2] + 0.55) / 1.4, 0, 1)
            C = cols[m][:, None] * (foot + (top - foot) * u)[None, :, None] * (1.0 + g.normal(0, 0.05, (1, len(b), 1)))
            self.add(p[m], np.stack([x, y, zz], 2), f2, C)

    def cushions(self, p, size, cols, high=0.45, top=1.18):
        """moss and low herbs: soft domes, knobbly"""
        n = len(p)
        if n == 0:
            return
        R, S = 5, 14
        V, C = np.zeros((n, R * S + 1, 3)), np.zeros((n, R * S + 1, 3))
        s = size * self.r.uniform(0.6, 1.4, n) * 0.5 if np.isscalar(size) else size * 0.5
        h = high * self.r.uniform(0.7, 1.2, n)
        ph = self.r.random((n, 4)) * math.tau
        for i in range(R):
            q = (i + 1) / R
            for j in range(S):
                a = j / S * math.tau
                w = 1.0 + 0.16 * np.sin(3 * a + ph[:, 0]) + 0.10 * np.sin(5 * a + ph[:, 1])
                kn = 1.0 + 0.14 * np.sin(7 * a + ph[:, 2] + i * 2.3) + self.r.normal(0, 0.05, n)
                V[:, i * S + j, 0] = np.cos(a) * s * q * w
                V[:, i * S + j, 1] = np.sin(a) * s * q * w
                V[:, i * S + j, 2] = s * h * math.sqrt(max(1 - q * q, 0.0)) * kn - 0.004
                C[:, i * S + j] = cols * (top - (top - 0.62) * q ** 1.5) * (0.90 + 0.2 * self.r.random((n, 1)))
        V[:, -1, 2], C[:, -1] = s * h, cols * top
        F = [[R * S, j, (j + 1) % S, (j + 1) % S] for j in range(S)]
        for i in range(R - 1):
            for j in range(S):
                a, b = i * S + j, i * S + (j + 1) % S
                F.append([a, a + S, b + S, b])
        self.add(p, V, F, C)

    # ---- the picture
    def draw(self, tmp):
        """colour with its crannies dark, and height: N x N dots, the top row is furthest away"""
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene
        V, F, C = np.concatenate(self.V), np.concatenate(self.F), np.concatenate(self.C)
        me = bpy.data.meshes.new("g")
        me.vertices.add(len(V))
        me.vertices.foreach_set("co", V.astype(np.float32).ravel())
        tri = F[:, 2] == F[:, 3]
        cnt = np.where(tri, 3, 4)
        loops = F.ravel()[~np.stack([np.zeros_like(tri)] * 3 + [tri], 1).ravel()]
        me.loops.add(len(loops))
        me.loops.foreach_set("vertex_index", loops.astype(np.int32))
        me.polygons.add(len(F))
        me.polygons.foreach_set("loop_start", (np.cumsum(cnt) - cnt).astype(np.int32))
        at = me.color_attributes.new("c", "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", np.concatenate([C, np.ones((len(C), 1))], 1).astype(np.float32).ravel())
        me.update()
        ob = bpy.data.objects.new("g", me)
        sc.collection.objects.link(ob)
        m = bpy.data.materials.new("g")
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        NN, LL = nt.nodes.new, nt.links.new
        out, em = NN("ShaderNodeOutputMaterial"), NN("ShaderNodeEmission")
        LL(em.outputs[0], out.inputs[0])
        ca = NN("ShaderNodeVertexColor")
        ca.layer_name = "c"
        ao = NN("ShaderNodeAmbientOcclusion")
        ao.samples = 4
        ao.inputs["Distance"].default_value = max(0.10, self.t * 3.0)
        geo = NN("ShaderNodeNewGeometry")
        sep = NN("ShaderNodeSeparateXYZ")
        LL(geo.outputs["Normal"], sep.inputs[0])

        def math_(op, a, b):
            q = NN("ShaderNodeMath")
            q.operation = op
            for i, v in enumerate((a, b)):
                if isinstance(v, (int, float)):
                    q.inputs[i].default_value = v
                else:
                    LL(v, q.inputs[i])
            return q.outputs[0]
        k = math_("ADD", math_("MULTIPLY", ao.outputs["AO"], 0.62), 0.38)
        k = math_("MULTIPLY", k, math_("ADD", math_("MULTIPLY", math_("ABSOLUTE", sep.outputs["Z"], 0.0), 0.22), 0.80))
        mul = NN("ShaderNodeVectorMath")
        mul.operation = "SCALE"
        LL(ca.outputs[0], mul.inputs[0])
        LL(k, mul.inputs["Scale"])
        pos = NN("ShaderNodeSeparateXYZ")
        LL(geo.outputs["Position"], pos.inputs[0])
        z = math_("ADD", math_("MULTIPLY", pos.outputs["Z"], 1.0), 0.2)
        ob.data.materials.append(m)
        cd = bpy.data.cameras.new("c")
        cd.type = "ORTHO"
        cd.ortho_scale = self.W
        cd.clip_end = 400
        cam = bpy.data.objects.new("c", cd)
        sc.collection.objects.link(cam)
        cam.rotation_euler = (math.radians(55.0), 0, 0)
        cam.location = (self.W / 2, self.D / 2 - 100 * math.cos(math.radians(35)), 100 * SIN)
        sc.camera = cam
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.use_denoising = False
        sc.cycles.max_bounces = 0
        sc.render.resolution_x = sc.render.resolution_y = N * SS
        sc.render.filter_size = 0.6
        sc.view_settings.view_transform = "Raw"
        sc.render.image_settings.file_format = "OPEN_EXR"
        sc.render.image_settings.color_mode = "RGB"
        sys.path.insert(0, os.path.join(HERE, "..", "pixel_critters"))
        import critters
        got = []
        for what, sock, spp in (("c", mul.outputs[0], 16), ("h", z, 4)):
            LL(sock, em.inputs["Color"])
            sc.cycles.samples = spp
            sc.render.filepath = "%s_%s.exr" % (tmp, what)
            bpy.ops.render.render(write_still=True)
            got.append(critters.read_exr(sc.render.filepath)[..., :3])
        return [a.reshape(N, SS, N, SS, 3).mean((1, 3)) for a in got]


# ------------------------------------------------------------------ the kinds of ground
def turf(q):
    """short grass: an even sward under hundreds of little tufts that lean on each other, each with its dark foot and light
    tips, patches of clover, a few straws"""
    q.floor((0.22, 0.26, 0.11), 0.012, 0.12)
    g = [(0.31, 0.42, 0.15), (0.36, 0.47, 0.18), (0.27, 0.38, 0.14), (0.41, 0.50, 0.21)]
    w, k, c = q.size(0.016, 0.85)
    L = max(0.075, q.t * 2.0)
    p = q.spots(1100 * k)
    q.blades(p, L * (0.6 + 0.5 * q.at(0.6, p, 2)), w * 1.5, q.tone(len(p), g, 0.05) * (0.84 + 0.18 * q.at(0.9, p, 7))[:, None], 0.75, 0.78, 1.04)
    s, k2, _ = q.size(0.13, 3.6)                      # tufts
    c0 = q.spots(34 * k2, lambda p: 0.15 + 0.85 * q.at(0.8, p, 3))
    t0 = q.tone(len(c0), g, 0.05)
    lean = 1.9 + 1.3 * (q.at(1.4, c0, 9) - 0.5)
    for _ in range(20):
        o = c0 + q.r.normal(0, s * 0.27, c0.shape)
        q.blades(o, max(0.13, q.t * 3.0) * (0.7 + 0.5 * q.r.random(len(o))), w * 1.5, t0 * q.r.uniform(0.90, 1.10, (len(o), 1)) * 1.05, 0.8, 0.46, 1.24, 0.0, lean)
    s, k2, _ = q.size(0.05, 1.5)                      # clover
    p = q.spots(70 * k2, lambda p: np.clip(q.at(1.1, p, 4) * 4.0 - 3.0, 0, 1))
    q.leaves(p, s, q.tone(len(p), [(0.28, 0.44, 0.19), (0.34, 0.49, 0.24)], 0.08), 0.95, 0.2, 0.1, 0.07)
    p = q.spots(7 * k, lambda p: q.at(1.0, p, 5))      # straws
    q.blades(p, L * 1.9, w * 1.3, q.tone(len(p), [(0.56, 0.53, 0.30), (0.50, 0.47, 0.26)], 0.08), 1.0, 0.7, 1.1)


def litter(q):
    """under broad trees: leaves of several autumns on each other, twigs, soil showing through, a green shoot"""
    q.floor((0.23, 0.17, 0.11), 0.018, 0.22)
    br = [(0.44, 0.29, 0.16), (0.52, 0.36, 0.19), (0.36, 0.24, 0.14), (0.60, 0.44, 0.24), (0.47, 0.25, 0.13), (0.30, 0.21, 0.13)]
    s, k, c = q.size(0.15, 3.4)
    p = q.spots(330 * k)                               # an old, dark, pressed layer
    q.leaves(p, s * 0.9, q.tone(len(p), np.array(br) * 0.52, 0.10), 0.5, 0.15, 0.08, 0.004, 1.05)
    p = q.spots(46 * k, lambda p: 0.2 + 0.8 * q.at(0.8, p, 2))      # and this autumn's, each for itself on top of it
    q.leaves(p, s * 1.05, q.tone(len(p), br, 0.10, [3, 3, 1, 2, 2, 0.5]) * 1.08, 0.56, 0.30, 0.25, 0.035, 1.20)
    w, k2, _ = q.size(0.014, 0.8)
    p = q.spots(5.0 * k2 ** 0.5)
    q.sticks(p, max(0.30, q.t * 6), w, q.tone(len(p), [(0.37, 0.29, 0.21), (0.46, 0.38, 0.29), (0.28, 0.21, 0.15)], 0.1), 0.3, 0.03, 0.6)
    s2, k3, _ = q.size(0.07, 2.0)
    p = q.spots(7 * k3, lambda p: q.at(1.1, p, 4) ** 2)
    q.blades(p, s2 * 1.3, s2 * 0.35, q.tone(len(p), [(0.36, 0.48, 0.18), (0.44, 0.55, 0.22)], 0.1), 1.0, 0.7, 1.15)


def pine(q):
    """a conifer wood's floor: a mat of needles, moss in cushions, cones, twigs, small ferny green"""
    q.floor((0.27, 0.22, 0.14), 0.02, 0.24)
    nd = [(0.46, 0.34, 0.19), (0.54, 0.41, 0.24), (0.37, 0.27, 0.16), (0.60, 0.47, 0.27)]
    w, k, c = q.size(0.008, 0.62)
    p = q.spots(1500 * k ** 0.85, lambda p: 0.3 + 0.7 * q.at(0.55, p, 1))
    q.sticks(p, max(0.085, q.t * 2.8), w, q.tone(len(p), nd, 0.14), 0.12, 0.004)
    gm = [(0.34, 0.42, 0.17), (0.40, 0.48, 0.20), (0.29, 0.37, 0.16), (0.45, 0.51, 0.23)]
    grow = lambda p: np.clip(q.at(0.75, p, 2) * 2.3 - 1.05 + 0.5 * (q.at(0.22, p, 6) - 0.5), 0, 1)      # where the moss sits
    for big, per in ((0.26, 9.0), (0.13, 26.0)):       # low cushions give it its swell
        s, k2, _ = q.size(big, 3.2)
        p = q.spots(per * k2 * 1.6, lambda p: grow(p) ** 1.5)
        q.cushions(p, s, q.tone(len(p), gm, 0.05) * 0.88, 0.24, 1.10)
    w4, k4, _ = q.size(0.014, 0.85)
    p = q.spots(1500 * k4 * 1.3, lambda p: grow(p))
    q.blades(p, max(0.045, q.t * 1.5), w4 * 1.35, q.tone(len(p), gm, 0.14) * (0.84 + 0.32 * q.at(0.3, p, 8))[:, None], 0.8, 0.72, 1.2)
    s, k2, _ = q.size(0.055, 1.7)
    p = q.spots(1.6 * k2)
    q.stones(p, s, q.tone(len(p), [(0.40, 0.27, 0.16), (0.33, 0.22, 0.14)], 0.1), 0.75, 0.1, 0.3)
    w2, k3, _ = q.size(0.015, 0.8)
    p = q.spots(3.2 * k3 ** 0.5)
    q.sticks(p, max(0.36, q.t * 6), w2, q.tone(len(p), [(0.42, 0.35, 0.27), (0.50, 0.44, 0.36), (0.31, 0.24, 0.17)], 0.1), 0.25, 0.03, 0.7)
    w3, k4, _ = q.size(0.016, 0.85)
    p = q.spots(150 * k4, lambda p: np.clip(q.at(0.9, p, 5) * 2.4 - 1.35, 0, 1))
    q.blades(p, max(0.10, q.t * 2.2), w3 * 1.3, q.tone(len(p), [(0.38, 0.50, 0.20), (0.32, 0.45, 0.19)], 0.12), 0.9, 0.6, 1.15)


def soil(q):
    """bare earth: crumbs and clods, a few stones, root threads, a dead leaf"""
    q.floor((0.40, 0.30, 0.20), 0.03, 0.20, 0.30)
    br = [(0.41, 0.31, 0.21), (0.47, 0.36, 0.25), (0.34, 0.25, 0.17), (0.51, 0.41, 0.29)]
    for big, per in ((0.030, 210.0), (0.060, 45.0), (0.11, 5.0)):
        s, k, _ = q.size(big, 1.35)
        p = q.spots(per * k, lambda p: 0.15 + 0.85 * q.at(0.5, p, 1))
        q.stones(p, s, q.tone(len(p), br, 0.10), 0.6, 0.35, 0.35, 1.12, 0.66)
    s, k, _ = q.size(0.07, 1.6)
    p = q.spots(4.0 * k)
    q.stones(p, s, q.tone(len(p), [(0.56, 0.52, 0.46), (0.47, 0.42, 0.37), (0.63, 0.56, 0.46)], 0.08), 0.6, 0.25)
    w, k2, _ = q.size(0.010, 0.7)
    p = q.spots(7 * k2 ** 0.5)
    q.sticks(p, max(0.22, q.t * 5), w, q.tone(len(p), [(0.55, 0.45, 0.33), (0.30, 0.22, 0.15)], 0.1), 0.5, 0.004)


def stones(q):
    """loose stones lying on each other, finer grit between them"""
    q.floor((0.36, 0.34, 0.31), 0.03, 0.20, 0.25)
    gr = [(0.52, 0.50, 0.47), (0.44, 0.42, 0.40), (0.60, 0.57, 0.52), (0.38, 0.36, 0.35), (0.55, 0.49, 0.42)]
    for big, per in ((0.035, 300.0), (0.075, 110.0), (0.15, 26.0), (0.30, 4.2), (0.52, 0.5)):
        s, k, _ = q.size(big, 1.5)
        p = q.spots(per * k, lambda p: 0.25 + 0.75 * q.at(1.0, p, int(big * 100)))
        q.stones(p, s, q.tone(len(p), gr, 0.10), 0.62, 0.2, 0.28, 1.18, 0.58)
    w, k2, _ = q.size(0.016, 0.85)
    p = q.spots(30 * k2, lambda p: np.clip(q.at(1.2, p, 6) * 3 - 2.1, 0, 1))
    q.blades(p, max(0.11, q.t * 2.2), w * 1.3, q.tone(len(p), [(0.50, 0.50, 0.30), (0.58, 0.55, 0.36)], 0.1), 1.0)


def rock(q):
    """bedrock laid bare: broad worn slabs with joints, flakes, lichen in rings, grit and moss in the cracks"""
    q.floor((0.30, 0.27, 0.24), 0.01, 0.10, 0.3)
    gr = [(0.50, 0.48, 0.45), (0.55, 0.52, 0.48), (0.46, 0.44, 0.42)]
    # slabs: the cells of scattered points, each a flat plate at its own height
    for big, lift, lo in ((1.15, 0.05, 0.0), ):
        s = max(big, q.t * 9)
        nx, ny = max(int(q.W / s), 3), max(int(q.D / s), 3)
        gx, gy = np.meshgrid(np.arange(nx), np.arange(ny))
        c = np.stack([(gx.ravel() + 0.5) / nx * q.W, (gy.ravel() + 0.5) / ny * q.D], 1) + q.r.uniform(-0.42, 0.42, (nx * ny, 2)) * [q.W / nx, q.D / ny]
        M = 640
        X, Y = np.meshgrid((np.arange(M) / (M - 1) * 1.2 - 0.1) * q.W, (np.arange(M) / (M - 1) * 1.2 - 0.1) * q.D)
        pts = np.stack([X.ravel(), Y.ravel()], 1)
        wob = np.stack([q.at(0.55, pts, 11) - 0.5, q.at(0.55, pts, 12) - 0.5], 1) * s * 0.20
        d1, d2, who = np.full(len(pts), 9e9), np.full(len(pts), 9e9), np.zeros(len(pts), int)
        for i in range(len(c)):
            d = np.minimum.reduce([np.hypot(pts[:, 0] + wob[:, 0] - c[i, 0] - a * q.W, pts[:, 1] + wob[:, 1] - c[i, 1] - b * q.D) for a in (-1, 0, 1) for b in (-1, 0, 1)])
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            who = np.where(near, i, who)
            d1 = np.where(near, d, d1)
        gap = (d2 - d1) / q.t
        hi = q.r.uniform(0.0, 1.0, len(c))[who]
        tl = q.r.normal(0, 0.05, (len(c), 2))[who]
        fl = q.at(max(0.22, q.t * 4), pts, 14)
        step = np.floor(fl * 4) / 4
        z = lift * hi + step * 0.02 + (pts[:, 0] - c[who, 0]) * tl[:, 0] * (np.abs(pts[:, 0] - c[who, 0]) < s) + (q.at(q.t * 2.5, pts, 15) - 0.5) * 0.008
        crack = np.clip((gap - 0.6) / 1.1, 0, 1)
        z = q.lift(pts) + 0.09 + np.where(crack > 0, z, 0) - (1 - crack) * 0.05
        col = q.tone(len(c), gr, 0.10)[who] * (0.90 + 0.20 * fl + 0.10 * (q.at(q.t * 3, pts, 16) - 0.5) * 2)[:, None]
        li = q.at(0.5, pts, 17)
        sp = q.at(max(0.10, q.t * 2), pts, 18)
        col = np.where(((li > 0.72) & (sp > 0.60))[:, None], col * 0.35 + np.array([0.62, 0.62, 0.47]) * 0.65, col)
        col = np.where(((li < 0.14) & (sp > 0.72))[:, None], col * 0.4 + np.array([0.66, 0.48, 0.26]) * 0.6, col)
        col *= (0.50 + 0.50 * crack + 0.10 * np.exp(-((gap - 2.4) / 0.8) ** 2))[:, None]
        j, i = np.meshgrid(np.arange(M - 1), np.arange(M - 1), indexing="ij")
        k = (j * M + i).ravel()
        q.F.append(np.stack([k, k + 1, k + M + 1, k + M], 1) + q.n)
        q.V.append(np.concatenate([pts, z[:, None]], 1))
        q.C.append(np.clip(col, 0.005, 1))
        q.n += M * M
    s, k, _ = q.size(0.05, 1.4)
    p = q.spots(22 * k, lambda p: np.clip(q.at(0.9, p, 5) * 2.2 - 1.2, 0, 1))
    q.stones(p, s, q.tone(len(p), gr, 0.14), 0.6, 0.1)


def thatch(q):
    """tall dry grass pressed by the wind: clumps that lean and hide each other, old straw and earth between them"""
    q.floor((0.34, 0.27, 0.17), 0.015, 0.2)
    st = [(0.60, 0.50, 0.28), (0.68, 0.58, 0.34), (0.52, 0.42, 0.23), (0.57, 0.52, 0.27), (0.74, 0.65, 0.41)]
    w, k, _ = q.size(0.010, 0.7)
    p = q.spots(260 * k ** 0.8)
    q.sticks(p, max(0.16, q.t * 4), w, q.tone(len(p), np.array(st) * 0.80, 0.14), 0.3, 0.004)
    w, k, _ = q.size(0.016, 0.85)
    s, k2, _ = q.size(0.16, 3.4)
    c0 = q.spots(15 * k2, lambda p: 0.25 + 0.75 * q.at(0.9, p, 1))
    L = max(0.22, q.t * 4.2)
    t0 = q.tone(len(c0), st, 0.06)
    for i in range(26):
        o = c0 + q.r.normal(0, s * 0.30, c0.shape)
        q.blades(o, L * (0.7 + 0.5 * q.r.random(len(o))), w * 1.45, t0 * q.r.uniform(0.84, 1.16, (len(o), 1)), 1.05, 0.46, 1.18, 0.0, 0.5)


def crust(q):
    """a hard crust of salt, or ice, or dried lime: grains, blisters and little broken plates standing up"""
    q.floor((0.70, 0.68, 0.64), 0.012, 0.06, 0.25)
    wh = [(0.80, 0.78, 0.74), (0.74, 0.71, 0.67), (0.85, 0.83, 0.79)]
    for big, per in ((0.028, 260.0), (0.055, 60.0)):
        s, k, _ = q.size(big, 1.3)
        p = q.spots(per * k, lambda p: np.clip(q.at(0.5, p, 1) * 1.7 - 0.45, 0, 1))
        q.stones(p, s, q.tone(len(p), wh, 0.05), 0.55, 0.3, 0.5, 1.10, 0.74)
    s, k, _ = q.size(0.13, 2.4)
    p = q.spots(9 * k, lambda p: np.clip(q.at(0.9, p, 2) * 2.4 - 1.1, 0, 1))
    q.leaves(p, s, q.tone(len(p), wh, 0.06), 0.8, 0.30, 0.02, 0.02, 1.04)


SHEETS = {"turf": turf, "litter": litter, "pine": pine, "soil": soil, "stones": stones, "rock": rock, "thatch": thatch, "crust": crust}
# how far its dots may stray from the middle colour at each size: from further off a field is calmer
CALM = [1.0, 0.92, 0.80, 0.66]
CONTRAST = {"turf": 0.18, "litter": 0.21, "pine": 0.215, "soil": 0.17, "stones": 0.25, "rock": 0.18, "thatch": 0.20, "crust": 0.09}
HUE = {"turf": 0.30, "litter": 0.75, "pine": 0.55, "soil": 0.6, "stones": 0.7, "rock": 0.6, "thatch": 0.5, "crust": 0.5}


def main():
    a = sys.argv[1:]
    if a[0] == "pack":
        return pack(a[1])
    out = a[0]
    os.makedirs(out, exist_ok=True)
    names = list(SHEETS) if len(a) < 2 or a[1] == "all" else a[1].split(",")
    levels = range(4) if len(a) < 3 or a[2] == "all" else [int(x) for x in a[2].split(",")]
    for n in names:
        for lv in levels:
            q = Patch(11 + lv * 7 + list(SHEETS).index(n) * 101, DOT[lv])
            SHEETS[n](q)
            col, h = q.draw(os.path.join(out, "_%s%d" % (n, lv)))
            np.savez_compressed(os.path.join(out, "%s_%d.npz" % (n, lv)), col=col.astype(np.float32), h=h[..., 0].astype(np.float32))
            print("SHEET", n, lv, "faces", sum(len(f) for f in q.F), flush=True)


def pack(d):
    from PIL import Image
    os.makedirs(GAME, exist_ok=True)
    book = {"sheets": list(SHEETS), "dot": DOT, "mean": []}
    rows = []
    for n in SHEETS:
        row = []
        for lv in range(4):
            z = np.load(os.path.join(d, "%s_%d.npz" % (n, lv)))
            c, h = z["col"], z["h"]
            mean = c.mean((0, 1))
            if lv == 0:
                book["mean"].append([round(float(x), 4) for x in mean])
            r = c / mean
            # crisp: a dot stands out from those round it
            blur = sum(np.roll(r, (i, j), (0, 1)) for i in (-1, 0, 1) for j in (-1, 0, 1)) / 9.0
            r = r + 0.35 * (r - blur)
            lum = r @ np.array([0.40, 0.42, 0.18])
            r = lum[..., None] + (r - lum[..., None]) * HUE[n]      # (a land's paint brings the colour: here only hints of it)
            sd = lum.std()
            want = CONTRAST[n] * CALM[lv]
            r = 1.0 + (r - 1.0) * want / sd
            hh = (h - h.mean()) / (4.0 * max(h.std(), 1e-4)) + 0.5
            row.append(np.concatenate([np.clip(r * 0.5, 0, 1), np.clip(hh, 0, 1)[..., None]], 2))
        rows.append(np.concatenate(row, 1))
    im = np.concatenate(rows, 0)
    Image.fromarray((im * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(GAME, "sheets.bin"), "WEBP", quality=80, method=6, exact=True)
    print("PACKED", im.shape, os.path.getsize(os.path.join(GAME, "sheets.bin")) // 1024, "KB", book["mean"])


if __name__ == "__main__":
    main()
