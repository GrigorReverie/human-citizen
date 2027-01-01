"""The great sights of Tessaly (01-01, Grigor: "Look at what Earth has as unique places like the Niagara Falls", "I want there
to be a volcano", "lava fields, lava rivers"): one place each, up to 2.6 km across, drawn on 1024 x 1024 texels with the same
tools as the small ones. Where they stand: PlanetRecipe.WORLDS. Everything a wonder does to the land ends inside its circle."""
from sights import *


def along(t, p):
    d, s, _, sgn = t.line(p)
    return d, s, sgn


def downhill(t, p, h, drop=0.0):
    """the ground along a line, never rising on the way"""
    q = np.sqrt(0.5)
    wx, wz = (p[:, 0] + p[:, 1]) * q, (p[:, 0] - p[:, 1]) * q
    g = gaussian_filter(h, 6)
    y = map_coordinates(g, [(wz / t.size + 0.5) * t.n - 0.5, (wx / t.size + 0.5) * t.n - 0.5], order=1, mode="nearest")
    y = np.minimum.accumulate(y)
    k = 41
    y = np.convolve(np.pad(y, k // 2, "edge"), np.ones(k) / k, "valid")
    return y - drop


@sight("Old Ember", 2600, {}, seed=101, big=True, liquid="lava", kind=2, c1="433636", c2="7d3b2a", flat=1.0)
def old_ember(t):
    """a volcano that never went out: a lake of lava in its crater, a breach, two rivers of it and the fields they made"""
    a = np.arctan2(t.y, t.x)
    r = t.r * (1 + 0.07 * t.fbm(700, 3)) + 10 * t.fbm(120, 3)
    Rc = 138.0
    top = 330.0
    cone = top * np.clip(1 - r / 1120.0, 0, 1) ** 1.75
    rim = top * (1 - Rc / 1120.0) ** 1.75
    # older, lower shoulders: the mountain grew more than once
    cone += 34 * np.exp(-((t.x + 330) ** 2 + (t.y - 190) ** 2) / 210.0 ** 2) + 26 * np.exp(-((t.x - 380) ** 2 + (t.y + 60) ** 2) / 180.0 ** 2)
    h = cone + t.fbm(300, 5) * 16 * (1 - t.fade(0.5, 0.95))
    for x0, y0, r0, tall in [(600, 330, 120, 46), (-690, 250, 150, 58), (-520, -330, 95, 34), (760, -260, 90, 30)]:      # its children
        q = np.hypot(t.x - x0, t.y - y0) * (1 + 0.08 * t.fbm(90, 3, 0.5, x0))
        c = tall * np.clip((r0 - q) / (r0 - r0 * 0.24), 0, 1) ** 1.15
        c = np.where(q < r0 * 0.24, tall - tall * 0.42 * (1 - (q / (r0 * 0.24)) ** 2), c)
        h = h + gaussian_filter(c, 1.5)
    # the way the lava takes
    main = curve([(10, -40), (-6, -110), (-30, -190), (10, -285), (-40, -380), (-20, -455)], 1.5)
    left = curve([(-20, -455), (-95, -520), (-130, -600), (-240, -660), (-290, -750), (-410, -800), (-470, -900)], 1.5)
    right = curve([(-20, -455), (60, -520), (70, -610), (170, -680), (190, -780), (320, -850), (350, -950)], 1.5)
    hard = np.full_like(h, 1.0)
    d1, s1, _ = along(t, main)
    d2, s2, _ = along(t, left)
    d3, s3, _ = along(t, right)
    near = np.minimum(d1, np.minimum(d2, d3))
    hard *= sm(20, 70, near) * sm(Rc * 1.1, Rc * 1.5, r) * (1 - sm(1000, 1180, t.r))
    h = rain(h.copy(), 420000, 5, t.tex, hard, cap=7.0, erode=0.35, life=110)
    h = gaussian_filter(h, 0.7)
    # crater: walls in two steps down to the lake
    lake = rim - 78.0
    lip = rim + 9 * t.nz.fbm(np.cos(a) * 3, np.sin(a) * 3, 1.0, 3) + 5 * t.fbm(40, 3)
    u = r / Rc
    bowl = lake - 6 + (lip - lake + 6) * (0.52 * sm(0.50, 0.66, u + 0.03 * t.fbm(40, 3)) + 0.48 * sm(0.80, 0.99, u + 0.03 * t.fbm(30, 3)))
    h = np.where(r < Rc, np.minimum(bowl, lip), np.where(r < Rc * 1.5, mix(np.minimum(h, lip), h, sm(1.02, 1.5, u)), h))
    # the breach towards the south
    wall = 1 - sm(20, 66, d1 + 9 * t.fbm(50, 3))
    lev1 = np.minimum(downhill(t, main, np.where(r < Rc * 1.25, lake, h)), lake)
    lev1 = np.minimum.accumulate(lev1 - np.linspace(0, 10, len(lev1)))
    lev2 = np.minimum(downhill(t, left, h, 1.0), lev1[-1])
    lev3 = np.minimum(downhill(t, right, h, 1.0), lev1[-1])
    lv1 = lev1[(s1 * (len(main) - 1)).astype(int)]
    lv2 = lev2[(s2 * (len(left) - 1)).astype(int)]
    lv3 = lev3[(s3 * (len(right) - 1)).astype(int)]
    h = mix(h, np.minimum(h, lv1 + 3 + 0.35 * np.maximum(d1 - 16, 0)), wall)
    # the fields: tongue on tongue of black crust, ridged, split by glowing cracks
    f2 = np.hypot((t.x + 400) / 330, (t.y + 860) / 190) + 0.34 * t.fbm(160, 4)
    f3 = np.hypot((t.x - 300) / 300, (t.y + 900) / 170) + 0.34 * t.fbm(150, 4, 0.5, 300)
    field = np.maximum(1 - sm(0.86, 0.97, f2), 1 - sm(0.86, 0.97, f3))
    for k, (x0, y0, rx, ry) in enumerate([(-330, -690, 130, 80), (200, -730, 120, 80), (-90, -520, 80, 56)]):
        q = np.hypot((t.x - x0) / rx, (t.y - y0) / ry) + 0.4 * t.fbm(90, 4, 0.5, 900 + k * 70)
        field = np.maximum(field, 1 - sm(0.84, 0.98, q))
    ropes = t.ridge(46, 4) * 2.6 + np.sin((t.y + 26 * t.fbm(80, 3)) / 3.1) * 0.35 + t.ridge(13, 2) * 0.8
    h = h + field * (4.0 + ropes)
    near2 = np.minimum(np.where(s1 < 0.03, 99, d1), np.minimum(d2, d3))
    t.h = h * (1 - t.fade(0.86, 1.0))
    # liquid: lake, rivers, cracks
    t.pool(np.where(u < 0.53 + 0.05 * t.fbm(40, 3), (0.53 * Rc - r) * 0.3 + 0.5, -9) * (r < Rc * 0.7), np.full_like(h, lake))
    w1 = 12.5 + 5 * t.fbm(60, 2)
    w2 = (9.5 + 5 * t.fbm(50, 2)) * (1 - 0.5 * sm(0.7, 1, s2)) + 15 * np.exp(-((s2 - 0.62) / 0.05) ** 2)
    w3 = (9.0 + 5 * t.fbm(50, 2)) * (1 - 0.5 * sm(0.7, 1, s3)) + 13 * np.exp(-((s3 - 0.45) / 0.05) ** 2)
    for d, w, lv, s in ((d1, w1, lv1, s1), (d2, w2, lv2, s2), (d3, w3, lv3, s3)):
        sd = d - w
        over = (sd < 46) & ~((r < Rc * 0.55))
        levee = lv + 2.8 * np.exp(-((sd - 5) / 4.5) ** 2) * (d is not d1) + 0.4
        t.h = np.where(over, mix(np.where(sd < 6, levee, np.maximum(levee * 0 + t.h, np.minimum(levee, t.h + 3))), t.h, sm(6, 40, sd)), t.h)
    for d, w, lv, s in ((d1, w1, lv1, s1), (d2, w2, lv2, s2), (d3, w3, lv3, s3)):
        t.pool(np.where((d < w) & (r > Rc * 0.40) & (s < 0.995), (w - d) * 0.35 + 0.1, -9), lv)
    crack = t.ridge(64, 2)
    glow = field * (crack > 0.86) * (t.fbm(190, 2) > -0.05) * (near2 > 24)
    t.pool(np.where(glow > 0.5, (crack - 0.86) * 9, -9), gaussian_filter(t.h, 1.5) - 0.3)
    t.h = np.where(t.r > t.R * 0.86, t.h * (1 - t.fade(0.86, 1.0)), t.h)
    red = np.exp(-((r - Rc * 1.02) / 42.0) ** 2)
    for x0, y0, r0 in [(600, 330, 120), (-690, 250, 150), (-520, -330, 95), (760, -260, 90)]:
        red = np.maximum(red, 0.9 * np.exp(-(np.hypot(t.x - x0, t.y - y0) / (r0 * 0.42)) ** 2))
    t.mat = np.clip(np.maximum(0.66 * (1 - sm(0.52, 0.80, t.r / t.R + 0.10 * t.fbm(160, 4))), 0.68 * field) + 0.36 * red, 0, 1)
    t.fx = [["plume", 0, 10, lake, 90], ["sparks", 0, 0, lake + 2, 50], ["smoke", -690, 250, 40, 20], ["smoke", -290, -740, 8, 12], ["smoke", 190, -770, 8, 12],
            ["sparks", -130, -600, 4, 12], ["sparks", 70, -610, 4, 12], ["smoke", 20, -285, rim * 0.5, 14]]


@sight("Thunder Crescent", 1800, {}, seed=103, big=True, liquid="water", kind=1, c1="7c7768", c2="6a6a5a", flat=1.0)
def thunder(t):
    """a river as wide as a town comes to the edge of the high land and goes over it in one great bow, 56 m down"""
    tall = 56.0
    # the lip: a horseshoe eaten back into the edge, and a straight piece right of the island
    shoe = 250.0 * np.exp(-((t.x + 90) / 150.0) ** 4) * (1 - 0.10 * t.fbm(60, 3))
    edge = -60 + shoe + 34 * t.fbm(300, 3) * sm(200, 420, np.abs(t.x)) + 8 * t.fbm(60, 3) + 3.0 * t.fbm(17, 3) - 70 * sm(330, 800, np.abs(t.x))
    d = t.y - edge
    dd = gaussian_filter(d, 1.0)
    gy, gx = np.gradient(dd, t.tex)
    dd = d / np.maximum(np.hypot(gx, gy), 1.0)                     # metres to the lip, whichever way it runs
    dd = np.clip(dd, -400, 400)
    top = sm(-6, 1.5, dd + 1.5 * t.fbm(13, 3))
    back = 1 - sm(0.64, 0.98, np.hypot(t.x / (t.R * 0.98), np.maximum(t.y, 0) / (t.R * 0.98)))
    side = 1 - sm(0.50, 0.92, np.abs(t.x) / t.R)
    high = (tall + 7 * t.fbm(260, 4) + 14 * sm(100, 700, t.y)) * back * side
    talus = 12.0 * np.clip(1 + dd / 34.0, 0, 1) ** 1.5 * (0.6 + 0.8 * t.fbm(40, 3))
    h = np.maximum(high * top, np.minimum(talus, high)) + t.fbm(90, 4) * 2.0 * (1 - t.fade())
    # the upper water: a lake in the hills, the broad river, its rapids and islands
    up = curve([(-60, 520), (-40, 470), (-20, 400), (10, 320), (20, 210), (0, 100), (0, -80)], 2.0)
    du, su, sg = along(t, up)
    wu = 118 + 26 * t.fbm(160, 2) + 36 * sm(0.45, 0.85, su) + 74 * sm(0.30, 0.04, su) * (1 + 0.4 * t.fbm(110, 3))
    arm = curve([(60, 300), (150, 235), (206, 140), (222, 40), (232, -90)], 2.0)
    da, sa, _ = along(t, arm)
    sdu = np.minimum(du - wu, da - 34 - 30 * sm(0.6, 0.95, sa) - 8 * t.fbm(40, 2))
    isle = np.hypot((t.x - 118) / 40, (t.y - 70) / 120) + 0.16 * t.fbm(40, 3) - 1                 # the island that parts the falls
    sdu = np.maximum(sdu, -isle * 40)
    for x0, y0, rx, ry in [(-60, 300, 15, 34), (30, 360, 12, 26), (-85, 340, 9, 20), (60, 250, 8, 18), (-20, 232, 7, 13)]:
        q = np.hypot((t.x - x0) / rx, (t.y - y0) / ry) + 0.2 * t.fbm(20, 3) - 1
        sdu = np.maximum(sdu, -q * rx)
    lvl_u = tall - 2.5 + 7.0 * (1 - sm(0.30, 0.80, su)) + 0 * h
    lvl_u = lvl_u - 1.6 * sm(18, 0, dd)
    upper = dd > -1.0
    h = np.where(upper, np.where(sdu < 0, np.minimum(h, lvl_u), mix(lvl_u + 0.5 + 0.09 * np.maximum(sdu, 0), h, sm(2, 46, sdu))), h)
    # the basin under it and the river that leaves
    low = curve([(-80, -10), (-60, -130), (-30, -240), (60, -340), (60, -440), (-40, -540), (-60, -640), (30, -720)], 2.0)
    dl, sl, _ = along(t, low)
    wl = 74 + 22 * t.fbm(120, 2) + 90 * np.exp(-((sl - 0.13) / 0.13) ** 2) + 74 * sm(0.72, 0.95, sl) * (1 + 0.5 * t.fbm(90, 3))
    sdl = dl - wl
    pool_in = np.hypot((t.x + 88) / 165, (t.y - 20) / 175) - 1
    sdl = np.minimum(sdl, pool_in * 120)
    foot2 = np.maximum(np.abs(t.x - 232) - 74, np.abs(dd + 20) - 22)                                  # where the straight fall lands
    runoff = curve([(232, -84), (200, -120), (120, -160), (20, -190)], 2.0)
    dr, sr, _ = along(t, runoff)
    sdl = np.minimum(sdl, np.minimum(foot2, dr - 24 - 10 * t.fbm(40, 2)))
    for x0, y0, rx, ry in [(70, -395, 18, 36), (-50, -560, 14, 30)]:
        sdl = np.maximum(sdl, -(np.hypot((t.x - x0) / rx, (t.y - y0) / ry) + 0.2 * t.fbm(20, 3) - 1) * rx)
    lvl_l = -2.5
    lower = dd < 1.0
    h = np.where(lower & (sdl < 0), np.minimum(h, lvl_l + 30 * sm(-7, 1, dd)), np.where(lower, np.minimum(np.maximum(h, lvl_l + 0.4), mix(lvl_l + 0.5 + 0.10 * np.maximum(sdl, 0), 999, sm(30, 90, sdl))), h))
    h = blocks(t, h, 150, lambda r: (lambda x: (x, float(np.interp(x, EX, EY)) - r.uniform(5, 26)) if not -235 < x < 62 and not 168 < x < 300 else None)(r.uniform(-560, 560)), 2.0, 6.5) if False else h
    t.h = h * (1 - t.fade(0.90, 1.0))
    # water
    lipw = (sdu < 0) & (dd > -9) & (dd < 3)
    t.pool(np.where(upper & (sdu < 0.5), np.minimum(-sdu * 0.30, 3.0) * mix(0.35, 1.0, sm(0, 60, dd)) + 0.12, -9), np.minimum(lvl_u, high + 1))
    curtain = np.where((sdu < 2) & (dd > -8) & (dd < 2), 1.6, -9)
    t.pool(curtain, np.where(dd < -6.5, lvl_l, lvl_l + (lvl_u - lvl_l) * sm(-6.5, 1.0, dd + 1.2 * t.fbm(13, 3))))
    t.pool(np.where(lower & (dd < -5) & (sdl < 0.5), np.minimum(-sdl * 0.30, 5.0) + 0.1, -9), np.full_like(h, lvl_l))
    rapid = sm(0.40, 0.56, su) * sm(0.99, 0.9, su) * (0.30 + 0.5 * sm(0.0, 0.35, t.fbm(26, 3)))
    under = (sdu < 14) * np.exp(-np.maximum(-dd - 6, 0) / (26.0 + 22 * t.fbm(50, 3))) * (dd < -5.5)
    t.mat = np.where(t.wet > 0, np.clip(np.where(upper, rapid, under * 1.0), 0, 1), 0)
    t.fx = [["mist", x, y, 2, s] for x, y, s in [(-90, 168, 64), (-165, 140, 56), (-20, 140, 56), (-222, 40, 44), (38, 40, 44), (232, -84, 36), (-90, 110, 70)]]
    t.open_ = None


@sight("Serpent's Bend", 2400, {}, seed=107, big=True, liquid="water", kind=4, c1="b4623c", c2="c98a5a", flat=1.0)
def serpent(t):
    """a river coiled six times through a red plateau, each wall a stair of beds a hundred metres high"""
    p = curve([(-1010, 120), (-880, 60), (-770, 150), (-690, 330), (-560, 400), (-450, 300), (-460, 110), (-500, -90), (-430, -290), (-280, -340), (-170, -210),
               (-170, 0), (-200, 210), (-120, 390), (40, 430), (150, 300), (130, 100), (70, -90), (90, -300), (230, -420), (380, -340), (420, -140), (380, 60),
               (430, 250), (570, 320), (690, 210), (700, 20), (760, -130), (890, -170), (1010, -110)], 2.0)
    p[:, 0] += 26 * np.sin(p[:, 1] / 97.0)
    d, s, sgn = along(t, p)
    tall = 104.0
    plate = (1 - sm(0.50, 0.86, t.r / t.R + 0.10 * t.fbm(420, 3)))
    w = 23 + 7 * t.fbm(130, 2) + 22 * sm(0.05, 0.0, s) + 22 * sm(0.95, 1.0, s)
    # side canyons: where the noise's valleys run to the river the wall steps back
    side = np.clip(t.ridge(230, 3), 0, 1)
    gul = np.clip(t.ridge(90, 3, 0.5, 400), 0, 1)
    e = d - w - 16 + 26 * t.fbm(140, 3) + 8 * t.fbm(34, 3) - 42 * sm(0.62, 0.95, side) - 15 * sm(0.6, 0.95, gul)
    g = np.clip(e / 168.0, 0, 1.25)
    g = gaussian_filter(g, 0.6)
    # beds: wall, ledge, wall, ledge (share of the height against the way out)
    X = [0, 0.05, 0.10, 0.30, 0.335, 0.52, 0.565, 0.74, 0.80, 1.0, 1.25]
    Y = [0, 0.05, 0.27, 0.335, 0.56, 0.60, 0.80, 0.835, 0.965, 1.0, 1.02]
    hh = np.interp(g, X, Y)
    far = sm(1.0, 1.25, g)
    up = tall * plate * (1 + 0.05 * t.fbm(300, 3))
    h = hh * up
    rim = 26.0 * sm(0.0, 0.5, t.fbm(330, 3) - 0.10) * plate * far
    rim = np.round(rim / 9.0 + 0.0) * 9.0 * 0.6 + rim * 0.4
    h = h + gaussian_filter(rim, 1.3) + t.fbm(60, 4) * 2.2 * (1 - t.fade()) * sm(0, 0.1, g) + 0.03 * np.maximum(d - w, 0) * (g < 0.1)
    lvl = 1.5 - 3.5 * s
    sd = d - w * (1 + 0.0 * s)
    h = np.where(sd < 0.5, np.minimum(h, lvl + 0.2), np.maximum(h, lvl + 0.4 + 0.05 * np.minimum(sd, 20)))
    h = blocks(t, h, 260, lambda r: (lambda i, sd_: (p[i, 0] + sd_ * r.uniform(36, 78), p[i, 1] + r.uniform(-40, 40)))(r.integers(60, len(p) - 60), r.choice([-1, 1])), 1.6, 5.0, 0.6)
    h = np.where(sd < 0.5, np.minimum(h, lvl + 0.2), h)
    t.h = h * (1 - t.fade(0.90, 1.0))
    bar = sm(0.15, 0.5, t.fbm(70, 3)) * (sd > -9)
    t.pool(np.where(sd < 0.3, np.minimum(-sd * 0.17, 3.4) - 1.2 * bar + 0.05, -9), lvl)
    t.mat = np.zeros_like(h)
