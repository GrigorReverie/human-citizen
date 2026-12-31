#!/usr/bin/env python3
"""Version 3's richer sounds (12-30, Grigor: "a bit too simple ... should be a bit more evolved"): real recordings, cut,
darkened and layered into long loops and small sets of one-shots.

  python3 tools/sound/make_v3_rich.py SRC_DIR OUT_DIR          (fetches the recordings into SRC_DIR the first time)
  godot --headless --path . -s res://tools/bake_v3_sounds.gd -- OUT_DIR rich     (packs them into pixel/sound/rich/*.res)

Every recording used here is CC0 1.0 (free to use, no credit needed; credits.md in OUT_DIR lists them all the same).
They come from two npm packages at a fixed version:
  com.mavrodiev.asset-library 1.4.0   Freesound recordings, author and link per file in its "Third Party Notices.md"
  game-sound-effects 0.2.6            Kenney (kenney.nl), OpenGameArt and Freesound (FSD50K) clips marked CC0
Grigor's rules stay: calm and low, no animals (the forest recording there has birds: not used), no suit, no ship engine.

Every file is brought to the same loudness as a phone speaker plays it, so the volumes in v3_sound.gd say how loud a thing is.
Needs numpy, scipy, ffmpeg.
"""
import io, json, os, subprocess, sys, tarfile, urllib.request, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SRC, DST = sys.argv[1], sys.argv[2]
OUT, USED = {}, set()
HI, MID, LO = 22050, 16000, 11025
PK = {"mav": "https://registry.npmjs.org/com.mavrodiev.asset-library/-/com.mavrodiev.asset-library-1.4.0.tgz",
      "gse": "https://registry.npmjs.org/game-sound-effects/-/game-sound-effects-0.2.6.tgz"}
rng = np.random.default_rng(1230)


def fetch():
    for k, url in PK.items():
        if os.path.isdir(os.path.join(SRC, k)):
            continue
        with tarfile.open(fileobj=io.BytesIO(urllib.request.urlopen(url).read())) as t:
            for m in t.getmembers():
                if m.isfile() and m.name.lower().endswith(('.ogg', '.mp3')):
                    p = os.path.join(SRC, k, *m.name.split('/')[-2:])
                    os.makedirs(os.path.dirname(p), exist_ok=True)
                    open(p, 'wb').write(t.extractfile(m).read())


_cache = {}
def rec(name, sr, a=0.0, b=None):
    """a recording as mono at sr, from a to b seconds. name: mav/Bed/Bed-Stream or gse/opengameart/swim-1"""
    if (name, sr) not in _cache:
        k, d, n = name.split('/')
        p = [os.path.join(SRC, k, d, n + e) for e in ('.ogg', '.mp3') if os.path.exists(os.path.join(SRC, k, d, n + e))][0]
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-ac', '1', '-ar', str(sr), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        _cache[(name, sr)] = np.frombuffer(raw, np.float32).astype(float)
        USED.add(name)
    x = _cache[(name, sr)]
    return x[int(a * sr):None if b is None else int(b * sr)].copy()


def bp(x, sr, lo=None, hi=None, order=2):
    if lo:
        x = sosfilt(butter(order, lo, 'hp', fs=sr, output='sos'), x)
    if hi and hi < sr * .47:
        x = sosfilt(butter(order, hi, 'lp', fs=sr, output='sos'), x)
    return x


def phone(x, sr):
    """what is left of it on a phone's speaker"""
    return bp(x, sr, 320, min(7000, sr * .46))


def rms(x):
    return float(np.sqrt(np.mean(x ** 2)) + 1e-12)


def level(x, win):
    """evens out slow loudness changes (win seconds as samples), so a loop has no hole and no bump"""
    c = np.cumsum(np.concatenate([[0], x[-win:] ** 2, x ** 2, x[:win] ** 2]))
    i = np.arange(len(x)) + win
    h = win // 2
    e = np.sqrt(np.maximum((c[i + h] - c[i - h]) / (2 * h), 1e-12))
    return x * (np.median(e) / np.maximum(e, np.median(e) * .25)) ** .8


def seam(x, sr, secs, fade=1.6):
    """secs long, its end folded over its start: loops without a click or a gap"""
    n, f = int(secs * sr), int(fade * sr)
    assert len(x) >= n + f, (len(x) / sr, secs, fade)
    y = x[:n].copy()
    t = np.linspace(0, np.pi / 2, f)
    y[:f] = x[:f] * np.sin(t) + x[n:n + f] * np.cos(t)
    return y


def swell(n, sr, rate, lo, hi, seed):
    r = np.random.default_rng(seed)
    k = max(2, int(round(rate * n / sr)))
    p = r.random(k)
    i = np.arange(n) / n * k
    a = i.astype(int) % k
    e = i - np.floor(i)
    e = e * e * (3 - 2 * e)
    return lo + (hi - lo) * (p[a] * (1 - e) + p[(a + 1) % k] * e)


def unit(x, sr):
    return x / rms(phone(x, sr))


def loop(name, sr, x, hp=150):
    f = np.fft.rfft(x)
    q = np.fft.rfftfreq(len(x), 1 / sr) + 1e-3
    x = np.fft.irfft(f / (1 + (hp / q) ** 4), len(x))
    x = x / rms(phone(x, sr)) * .09
    pk = np.max(np.abs(x))
    if pk > .8:
        x = np.tanh(x / .8 * 1.0) * .8 / np.tanh(1.0) if pk < 1.6 else np.tanh(x / .8) * .8
        x *= .09 / rms(phone(x, sr))
    OUT[name + '_0'] = (sr, np.clip(x, -.95, .95), True)


def shot(name, sr, x, hp=130, tail=.25, loud=.2):
    x = bp(x, sr, hp)
    live = np.nonzero(np.abs(x) > np.max(np.abs(x)) * .012)[0]          # no silence kept at either end
    x = x[max(live[0] - int(.004 * sr), 0):live[-1] + 1]
    n = max(8, int(len(x) * tail))
    x[-n:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, n))
    x[:int(sr * .001)] *= np.linspace(0, 1, int(sr * .001))
    w = int(.06 * sr)
    p = phone(x, sr)
    e = np.sqrt(fftconvolve(p ** 2, np.ones(w) / w, 'same').max()) + 1e-9
    x = x / e * loud
    pk = np.max(np.abs(x))
    if pk > .7:
        x = np.tanh(x * .9 / .7) / .9 * .7                          # rounds off a sharp edge
    OUT[name] = (sr, np.clip(x, -.95, .95), False)


def onsets(x, sr, gap=.28, k=3.0):
    """where the single steps start in a walking recording"""
    h = int(.005 * sr)
    e = np.sqrt(np.convolve(bp(x, sr, 150) ** 2, np.ones(h * 3) / h / 3, 'same'))[::h]
    lo = np.median(e)
    out, last = [], -9
    for i in range(3, len(e)):
        if e[i] > k * lo and e[i] > 1.8 * e[i - 3] and (i * h / sr - last) > gap:
            last = i * h / sr
            out.append((i * h - int(.012 * sr), e[i:i + int(.1 * sr / h)].max()))
    return out


def place(n, *parts):
    y = np.zeros(n)
    for at, a, x in parts:
        i = max(int(at), 0)
        m = min(len(x), n - i)
        if m > 0:
            y[i:i + m] += a * x[:m]
    return y


def pk1(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def ir(sr, secs, dark, walls, seed, bright=180):
    r = np.random.default_rng(seed)
    n = int(sr * secs)
    t = np.arange(n) / sr
    y = bp(r.standard_normal(n), sr, bright, dark) * np.exp(-t / (secs / 5.0)) * np.minimum(1, t / .015)
    for k, g in walls:
        y[int(k * sr)] += g * 8 * np.std(y[:n // 4])
    return y / np.sqrt(np.sum(y ** 2))


def hall(x, sr, wet, secs, dark, walls=((.031, .8), (.053, .6), (.087, .45)), seed=5):
    """the same stone each time: his steps, the drops and the stones all ring in one cave"""
    y = fftconvolve(x, ir(sr, secs, dark, walls, seed))
    d = np.concatenate([x, np.zeros(len(y) - len(x))])
    return d + wet * y * rms(x) / rms(y[:len(x)])


ROOM = ((.007, .9), (.013, .7), (.021, .5))
def room(x, sr, wet=.5):
    return hall(x, sr, wet, .28, 2200, ROOM, 7)


# ------------------------------------------------------------------ loops
def grains(sr, secs, srcs, per_s, sw, seed, rate=(.8, 1.15), size=(.12, .4)):
    """a long rustle built from hundreds of small cuts of short recordings, denser where sw swells"""
    r = np.random.default_rng(seed)
    n = int(secs * sr)
    y = np.zeros(n)
    for _ in range(int(per_s * secs)):
        s = srcs[r.integers(len(srcs))]
        k = r.uniform(*rate)
        m = int(r.uniform(*size) * sr)
        a = r.integers(0, max(1, len(s) - int(m * k) - 2))
        g = np.interp(np.arange(m) * k, np.arange(int(m * k) + 2), s[a:a + int(m * k) + 2]) if a + int(m * k) + 2 <= len(s) else None
        if g is None:
            continue
        g = g * np.hanning(m) ** .7
        at = r.integers(n)
        idx = (at + np.arange(m)) % n
        np.add.at(y, idx, g * sw[at] * r.uniform(.3, 1))
    return y


def air():
    # the body of the wind: a real gale far off, darkened, and gusts through a corridor under it
    x = level(bp(rec('gse/opengameart/wind-4', MID, .3, 14.2), MID, 140, 1500), 2 * MID)
    c = bp(rec('mav/Weather/Wind-Gust-Corridor', MID, 6.5, 16.6), MID, 150, 900)
    c = np.tile(seam(c, MID, 8.2, 1.8), 2)[:int(12 * MID)]
    y = seam(x, MID, 12, 1.8)
    loop('wind_body', MID, unit(y, MID) + .55 * unit(c, MID) * swell(len(y), MID, .33, .2, 1, 3), 140)
    # the high part: dry grass and scrub hissing, only there when it blows
    g = bp(rec('mav/Bed/Bed-Wind', HI, 3, 29), HI, 500, 3400, 3)
    g = seam(level(g, 3 * HI), HI, 14, 2.5)
    bits = [bp(rec('gse/opengameart/leaves-%d' % i, HI), HI, 600, 3300, 3) for i in (2, 4, 5)]
    r = grains(HI, 14, [b / rms(b) for b in bits], 22, swell(14 * HI, HI, .5, .05, 1, 4), 21)
    loop('grass', HI, unit(g, HI) * swell(len(g), HI, .4, .55, 1, 5) + .5 * unit(r, HI), 350)
    # a gust that comes, passes and goes: the game moves it from one side to the other
    for v, (n, a, k) in enumerate((('gse/opengameart/wind-1', .7, 1.0), ('gse/opengameart/wind-2', .7, .84), ('mav/Weather/Wind-Gust-Corridor', 0, 1.0))):
        w = rec(n, MID)
        if v == 2:
            w = w[int(8.6 * MID):int(15.6 * MID)]
        w = bp(np.interp(np.arange(0, len(w) - 1, k), np.arange(len(w)), w), MID, 150, 1300)
        n0 = min(len(w), 6 * MID)
        t = np.linspace(0, 1, n0)
        h = np.interp(np.linspace(0, len(g) / HI, int(6.2 * MID)), np.arange(len(g)) / HI, g)[:n0]
        e = np.sin(np.pi * t ** .8) ** 1.7
        shot('gust_%d' % v, MID, unit(w[:n0], MID) * e + .5 * unit(h, MID) * e ** 2, 150, .3, .16)


def water():
    # near: every bubble of it; far: only the low rush that carries
    s = rec('mav/Bed/Bed-Stream', HI, .3, 29)
    w2 = rec('gse/opengameart/water_flow-2', HI, .1, 8.7)
    a = seam(level(bp(s, HI, 330, 4800), 2 * HI), HI, 14, 2)
    b = np.tile(seam(level(bp(w2, HI, 260, 2600), HI), HI, 7, 1.4), 2)
    loop('river', HI, unit(a, HI) + .6 * unit(b, HI) * swell(len(a), HI, .7, .5, 1, 8), 220)
    w3 = rec('gse/opengameart/water_flow-3', MID, .05, 7.0)
    c = np.tile(seam(level(bp(w3, MID, 170, 720), MID), MID, 5.5, 1.3), 2)
    d = seam(bp(rec('mav/Bed/Bed-Stream', MID, 12, 26), MID, 300, 900), MID, 11, 2)
    loop('river_far', MID, unit(c, MID) + .5 * unit(d, MID), 170)
    for v, (n, t0) in enumerate((('gse/opengameart/water_flow-1', .55), ('gse/opengameart/water_flow-1', 1.7), ('gse/opengameart/water_flow-2', 2.4), ('gse/opengameart/bubbles-1', 1.1))):
        x = bp(rec(n, HI, t0, t0 + .8), HI, 250, 2600)
        shot('gurgle_%d' % v, HI, x * np.hanning(len(x)) ** .6, 220, .3)
    # a trough filling, a tap left running
    x = rec('gse/opengameart/pour-2', HI, .3, 3.3)
    loop('trickle', HI, seam(level(bp(x, HI, 420, 3800), HI // 3), HI, 2.4, .5), 350)


def wood():
    bits = [bp(rec('gse/opengameart/leaves-%d' % i, HI), HI, 420, 3800) for i in (1, 2, 3, 4, 5)]
    bits = [b / rms(b) for b in bits]
    sw = swell(14 * HI, HI, .55, .12, 1, 31)
    y = grains(HI, 14, bits, 60, sw, 32, (.55, .95), (.25, .7))
    g = seam(level(bp(rec('mav/Bed/Bed-Wind', HI, 33, 60), HI, 350, 2600), 3 * HI), HI, 14, 2.5)
    loop('leaves', HI, unit(y, HI) + .8 * unit(g, HI) * (.4 + .6 * sw), 300)
    for v in range(3):                                               # one crown answering a gust
        z = grains(HI, 2.6, bits, 70, np.sin(np.pi * np.linspace(0, 1, int(2.6 * HI))) ** 1.6, 40 + v, (.6, 1.05), (.2, .5))
        z *= np.sin(np.pi * np.linspace(0, 1, len(z))) ** .8
        shot('rustle_%d' % v, HI, z, 350, .2, .16)
    c = rec('mav/Impacts/Wood-Crack', MID)
    for v, a in enumerate((.0, .55, 1.1)):                             # a branch gives, somewhere in there
        x = bp(c[int(a * MID):int((a + .5) * MID)], MID, 300, 2600)
        shot('branch_%d' % v, MID, hall(x * np.exp(-np.arange(len(x)) / MID / .12), MID, .5, .8, 1500), 220, .4)
    x = [bp(rec('gse/rpg-audio/creak%d' % i, MID), MID, 180, 1900) for i in (1, 2, 3)]
    for v in range(3):
        shot('timber_%d' % v, MID, hall(x[v], MID, .35, .6, 1300), 180, .3)


def town():
    c = level(rec('gse/opengameart/crowd-1', LO, .2, 14.8), 2 * LO)
    a = seam(bp(c, LO, 170, 1050, 3), LO, 12.5, 1.9)                    # no word can be made out
    loop('murmur', LO, a, 170)
    x = level(bp(rec('gse/freesound/generator-2', LO, .3, 13.8), LO, 130, 900), LO)
    loop('genset', LO, seam(x, LO, 5, 1), 130)
    x = level(bp(rec('gse/freesound/fridge-1', LO, .5, 13.5), LO, 150, 1300), LO)
    h = level(bp(rec('mav/Bed/Bed-Room-Tone-Electrical-Buzz', LO, 1, 18), LO, 170, 1500), LO)
    loop('hum_box', LO, seam(unit(x, LO)[:len(h)] [:int(11 * LO)] + .5 * unit(h, LO)[:int(11 * LO)], LO, 8, 1.5), 150)
    x = level(bp(rec('mav/Bed/Bed-Room-Tone', LO, 2, 17), LO, 150, 1600), 2 * LO)
    y = level(bp(rec('mav/Mid/Mid-Ventilation-Hum', LO, 2, 17), LO, 150, 700), 2 * LO)
    loop('room', LO, seam(unit(x, LO) + .5 * unit(bp(y, LO, 220), LO), LO, 11, 2), 230)
    x = rec('gse/opengameart/cooking-2', HI, .3, 9.6)
    loop('sizzle', HI, seam(level(bp(x, HI, 350, 3400), HI), HI, 7.5, 1.4), 300)
    # cloth in the wind: awnings, washing, the net on the pad
    cl = [pk1(bp(rec('gse/rpg-audio/cloth%d' % i, HI), HI, 220, 2600)) for i in (1, 2, 3, 4)]
    z = np.zeros(8 * HI)
    r = np.random.default_rng(51)
    t = 0.0
    while t < 8:
        s = cl[r.integers(4)]
        k = r.uniform(.5, .8)
        s = np.interp(np.arange(0, len(s) - 1, k), np.arange(len(s)), s)
        np.add.at(z, (int(t * HI) + np.arange(len(s))) % len(z), s * r.uniform(.25, 1))
        t += r.uniform(.12, .75)
    loop('flap', HI, z, 200)
    # people at work a few houses off, each with the street round it
    yard = lambda x, sr, far=1700: hall(bp(x, sr, 200, far), sr, .45, .5, 1200, ((.045, .8), (.09, .5)), 11)
    for v in range(3):                                               # hammer on a bench
        y = np.zeros(int(2.3 * MID))
        at = 0.02
        for k in range(3 + v):
            h = pk1(rec('gse/opengameart/hammer-%d' % (1 + (k + v) % 5), MID))
            y = y + place(len(y), (at * MID, .6 + .4 * r.random(), h))
            at += r.uniform(.36, .46) if v != 1 else r.uniform(.24, .55)
        shot('work_%d' % v, MID, yard(y, MID), 220, .2)
    for v, a in enumerate((.35, 2.3)):                                # a ratchet
        shot('work_%d' % (3 + v), MID, yard(rec('gse/opengameart/wrench-1', MID, a, a + 1.5), MID, 2000), 250, .2)
    shot('work_5', MID, yard(rec('gse/opengameart/chain-1', MID), MID, 1900), 220, .3)
    for v, n in enumerate(('dishes-1', 'dishes-3', 'dishes-4')):         # someone clears a table
        shot('dishes_%d' % v, MID, yard(rec('gse/opengameart/' + n, MID), MID, 2300), 300, .3)
    for v, n in enumerate(('impactWood_medium_001', 'impactPlank_medium_002', 'impactWood_heavy_003')):   # a crate set down
        a, b = pk1(rec('gse/impact-sounds/' + n, MID)), pk1(rec('gse/impact-sounds/impactWood_light_00%d' % v, MID))
        shot('crate_%d' % v, MID, yard(place(int(.8 * MID), (0, 1, a), (.16 * MID, .4, b)), MID, 1500), 170, .3)
    for v, (n, a, b) in enumerate((('mav/Doors/Door-Creak-Short', 0, .95), ('gse/freesound/gate-1', .2, 1.7))):  # a sign, a gate
        shot('hinge_%d' % v, MID, yard(rec(n, MID, a, b), MID, 1900), 260, .3)
    d = rec('mav/Doors/Door-Wood-Open-Close', MID)
    e = np.convolve(np.abs(d), np.ones(400) / 400, 'same')
    i = int(np.argmax(e > .2 * e.max())) - int(.05 * MID)
    shot('house_door_0', MID, room(bp(d[max(i, 0):max(i, 0) + int(1.2 * MID)], MID, 150, 2800), MID, .3), 140, .3)
    j = len(d) - int(np.argmax(e[::-1] > .3 * e.max())) - int(1.0 * MID)
    shot('house_door_1', MID, room(bp(d[j:j + int(1.2 * MID)], MID, 150, 2800), MID, .3), 140, .3)
    # inside: a board gives, a pipe ticks, a cup is put down
    for v in range(3):
        shot('inside_%d' % v, MID, room([bp(rec('gse/rpg-audio/creak2', MID), MID, 200, 1400), bp(rec('gse/freesound/porcelain-2', MID), MID, 350, 2300),
            bp(rec('gse/impact-sounds/impactPlate_light_001', MID), MID, 300, 1900)][v], MID, .8), 200, .35)


def fire():
    x = rec('gse/opengameart/campfire-1', HI, .1, 14.6)
    c = bp(rec('mav/Details/Detail-Fire-Crackles', HI, 6, 21), HI, 500, 4800)
    c = np.sign(c) * np.minimum(np.abs(c), np.percentile(np.abs(c), 99.8))
    b = bp(x, HI, 150, 900)
    n = min(len(b), len(c))
    loop('fire', HI, seam(unit(b, HI)[:n] * .75 + unit(bp(x, HI, 700, 4800), HI)[:n] * .5 + unit(c, HI)[:n] * .8, HI, 12, 1.6), 150)


def weather():
    x = level(bp(rec('mav/Mid/Mid-Rain-Steady-Close', HI, 13, 30), HI, 320, 4200), 2 * HI)
    d = level(bp(rec('gse/opengameart/rain-2', HI, .1, 10.7), HI, 450, 3800), HI)
    d = np.tile(seam(d, HI, 6, 1.5), 2)
    loop('rain_ground', HI, unit(seam(x, HI, 12, 2), HI) + .5 * unit(d, HI), 260)
    x = level(bp(rec('mav/Mid/Mid-Rain-On-Canopy', HI, 3, 25), HI, 350, 4200), 2 * HI)
    dr = np.zeros(12 * HI)
    r = np.random.default_rng(61)
    drops = [pk1(bp(rec('gse/rpg-audio/bookPlace1', HI), HI, 500, 2600))[:int(.05 * HI)]]
    for _ in range(170):                                             # big drops falling off the crowns
        f = r.uniform(500, 1500)
        t = np.arange(int(.03 * HI)) / HI
        g = np.sin(2 * np.pi * f * t) * np.exp(-t / .004) * .5 + drops[0][:len(t)] * np.hanning(2 * len(t))[len(t):] * .6
        np.add.at(dr, (r.integers(len(dr)) + np.arange(len(g))) % len(dr), g * r.pareto(2.5))
    loop('rain_leaves', HI, unit(seam(x, HI, 12, 2.5), HI) + .55 * unit(dr, HI), 280)
    x = level(bp(rec('mav/Mid/Mid-Rain-Indoor-Cabin-Roof', MID, .3, 16), MID, 170, 1900), 2 * MID)
    loop('rain_roof', MID, seam(x, MID, 12, 2), 170)
    for v, (n, a, b, hi) in enumerate((('mav/Weather/Thunder-Distant-Rumble', 8.5, 15.4, 900), ('mav/Weather/Thunder-Distant-Rumble', 17.5, 25, 900),
            ('mav/Weather/Thunder-Mid-Crack-Rumble', 3.2, 11, 1100))):
        x = bp(rec(n, LO, a, b), LO, 110, hi)
        x = x + 1.4 * np.tanh(bp(x, LO, None, 260) / rms(x)) * rms(x) * .5       # its low part, brought up where a phone can play it
        t = np.arange(len(x)) / LO
        shot('thunder_%d' % v, LO, x * np.minimum(1, t / .5), 120, .45, .2)
    s = rec('mav/Interior/Drip-Single', HI)
    ds = [rec('gse/freesound/drip-%d' % i, HI) for i in (1, 2, 3)]
    singles = [s]
    for d in ds:
        for i, a in sorted(onsets(d, HI, .3, 4), key=lambda q: -q[1])[:3]:
            singles.append(d[max(i, 0):max(i, 0) + int(.25 * HI)])
    for v in range(4):                                               # it still runs off the roofs after the rain
        x = bp(singles[v % len(singles)], HI, 350, 3200)
        shot('drop_%d' % v, HI, x[:int(.3 * HI)], 300, .4)
    return singles


def cave(singles):
    d = level(rec('mav/Bed/Bed-Drone-Deep-Loop', LO, 0, 9.7), LO)
    a = np.tile(seam(bp(d, LO, 150, 700), LO, 7.5, 1.8), 2)
    c = bp(rec('mav/Weather/Wind-Gust-Corridor', LO, 5.5, 16.5), LO, 160, 620)
    c = np.tile(seam(level(c, 2 * LO), LO, 7.5, 1.8), 2)
    n = len(a)
    loop('cave_deep', LO, unit(a, LO) * .5 * swell(n, LO, .3, .4, 1, 71) + unit(c, LO) * swell(n, LO, .4, .25, 1, 72), 150)
    x = bp(rec('gse/opengameart/water_flow-1', MID, .1, 3.5), MID, 300, 2200)       # water finding its way down somewhere
    y = np.tile(seam(level(x, MID // 2), MID, 2.8, .6), 3)
    y = hall(y, MID, .9, 1.4, 1400, seed=8)[:len(y)]
    loop('cave_water', MID, y, 240)
    for v in range(6):
        x = bp(singles[v % len(singles)], HI, 300, 3000)[:int(.22 * HI)]
        k = [1, .8, 1.2, .7, .95, 1.35][v]
        x = np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)
        if v % 2:
            x = place(int(.5 * HI), (0, 1, x), (r3(v) * HI, .4, x))
        shot('cave_drip_%d' % v, HI, hall(x, HI, .9, 1.7, 1900, seed=8), 260, .5)
    for v in range(3):
        y = np.zeros(int(1.3 * MID))
        at = 0
        for k in range(5 + v):
            h = pk1(rec('gse/impact-sounds/impactMining_00%d' % ((k + v) % 5), MID))
            y = y + place(len(y), (at * MID, .9 * .7 ** k, bp(h, MID, 200, 1500)))
            at += .2 * .8 ** k * rng.uniform(.8, 1.25)
        shot('cave_stone_%d' % v, MID, hall(y, MID, .9, 2.0, 1000, seed=9), 170, .5)


def r3(v):
    return [.14, .19, .11, .23, .16, .2][v]


# ------------------------------------------------------------------ steps: heel, ball and what lies loose under them
def feet():
    I = 'gse/impact-sounds/'
    k5 = lambda n, sr=HI: [pk1(rec(I + '%s_00%d' % (n, i), sr)) for i in range(5)]
    conc, grass, snow, wood_, carpet = k5('footstep_concrete'), k5('footstep_grass'), k5('footstep_snow'), k5('footstep_wood'), k5('footstep_carpet')
    metal, soft = k5('impactMetal_light'), k5('impactSoft_heavy')
    boots = rec('mav/Footsteps/Footsteps-Grass-Boots', HI)
    bo = [pk1(boots[max(i, 0):max(i, 0) + int(.42 * HI)]) for i, _ in onsets(boots, HI, .3, 2.2)] or grass
    boards = rec('mav/Footsteps/Footsteps-Floorboards', HI)
    fl = [pk1(boards[max(i, 0):max(i, 0) + int(.4 * HI)]) for i, a in sorted(onsets(boards, HI, .35, 3), key=lambda q: -q[1])[2:14]] or wood_
    leaf = [pk1(rec('gse/opengameart/leaves-%d' % i, HI)) for i in (1, 2, 3, 4, 5)]
    r = np.random.default_rng(81)

    def cut(x, secs, a=0.0):
        y = x[int(a * HI):int((a + secs) * HI)].copy()
        m = max(4, len(y) // 3)
        y[-m:] *= np.linspace(1, 0, m)
        y[:40] *= np.linspace(0, 1, len(y[:40]))
        return y

    def bend(x, k):
        return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)

    def stones(n, lo, hi, count, spread):
        y = np.zeros(n)
        for _ in range(count):
            s = conc[r.integers(5)]                                    # grit under a boot on stone; it was snow until 12-31
            a = r.integers(0, 1400)
            g = pk1(bp(s[a:a + 500], HI, lo, hi)) * np.hanning(500)
            y += place(n, (min(abs(r.normal(.05, spread)), .3) * HI, r.uniform(.15, .8), g))
        return y

    carp = rec('mav/Footsteps/Footsteps-Carpet-Boots', HI)
    cb = [pk1(carp[max(i, 0):max(i, 0) + int(.3 * HI)]) for i, _ in onsets(carp, HI, .3, 2.2)][:12] or carpet

    def pour(q, n, rise, fall, lo, hi):
        """dry grains running: about nine thousand small touches a second, each a different size, none of them a click"""
        t = np.arange(n) / HI
        env = (t / rise) ** 1.6 * np.exp(1.6 * (1 - t / rise)) * (t < rise) + np.exp(-(t - rise) / fall) * (t >= rise)
        y = (q.random(n) < .42) * q.standard_normal(n) * q.lognormal(0, .45, n)
        run = np.interp(t, np.arange(0, n / HI + .03, .022), q.uniform(.55, 1, len(np.arange(0, n / HI + .03, .022))))     # it runs in little streams
        return pk1(bp(bp(y, HI, None, hi, 1), HI, lo, hi * 1.5) * env * run)

    n = int(.42 * HI)
    for v in range(6):
        p = r.uniform(.92, 1.08)
        d = r.uniform(.055, .085) * HI                                 # from the heel to the ball of the foot
        body = bp(bend(soft[v % 5], 1.25 * p), HI, 150, 520)
        body = pk1(body)
        heel = pk1(bp(bend(conc[v % 5], p), HI, 180, 3000))
        ball = pk1(bp(bend(conc[(v + 2) % 5], 1.15 * p), HI, 300, 2600))
        shot('st_hard_%d' % v, HI, place(n, (0, .55, body), (0, 1, heel), (d, .45, ball), (d, .22, stones(n, 700, 3000, 5, .03))), 140, .4)
        shot('st_gravel_%d' % v, HI, place(n, (0, .5, body), (0, .35, heel), (0, .9, stones(n, 450, 3200, 26, .05)), (d, .5, stones(n, 600, 3600, 14, .05)), (d * .5, .5, pour(np.random.default_rng(750 + v), n, .035, .05, 700, 2200))), 170, .4)
        # dry sand (12-31, Grigor: "a bit like walking in snow"): the snow recordings are out of it. Snow creaks and breaks in
        # clumps; sand gives way without a crack, then thousands of grains run back round the boot. So: a dull press, and
        # two soft pours of grains (heel, then ball and push-off) that swell in and trail away. No knock either, that rang
        # like a hollow metal floor (12-30).
        stones(n, 700, 2600, 5, .06)                                   # (not used: keeps the random row of the others as it was)
        r2 = np.random.default_rng(700 + v)
        press = bp(bend(cb[v % len(cb)], .9 * p), HI, 330, 1100)
        shot('st_dust_%d' % v, HI, place(n, (0, .42, pk1(press * np.minimum(np.arange(len(press)) / (.03 * HI), 1))), (0, .62, pour(r2, n, .036, .05, 620, 1700)), (d, .8, pour(r2, n, .046, .062, 780, 2200))), 330, .55)
        b = bo[v % len(bo)]
        lf = leaf[v % 5]
        a = r.uniform(0, max(.01, len(lf) / HI - .35))
        # leaves and grass give under him: hardly any thump, the sound is in what brushes past the boot (Grigor 12-30: "a bit heavy")
        soft_in = np.minimum(np.arange(n) / (.022 * HI), 1) ** .7
        shot('st_litter_%d' % v, HI, soft_in * place(n, (0, .14, body), (0, .75, pk1(bp(b, HI, 420, 3400))), (.012 * HI, .42, pk1(bp(cut(lf, .3, a), HI, 800, 3800))), (d, .25, pk1(bp(grass[v % 5], HI, 600, 3600)))), 300, .6)
        blades = pk1(bp(bend(grass[v % 5], .92 * p), HI, 500, 4200))
        blades2 = pk1(bp(bend(grass[(v + 2) % 5], 1.1 * p), HI, 700, 4600))
        swish = bp(np.random.default_rng(900 + v).normal(0, 1, n), HI, 1300, 4200) * np.hanning(n) ** 1.5
        shot('st_grass_%d' % v, HI, soft_in * place(n, (0, .06, body), (.01 * HI, .8, blades), (d * 1.3, .5, blades2), (0, .16, pk1(swish))), 380, .65)
        pl = pk1(bp(bend(metal[v % 5], .5 * p), HI, 180, 1700))
        shot('st_deck_%d' % v, HI, room(place(n, (0, .7, body), (0, .55, heel), (0, .34, pl), (d, .3, ball)), HI, .7), 150, .4)
        w = pk1(bp(fl[v % len(fl)], HI, 150, 2300))
        shot('st_floor_%d' % v, HI, room(place(n, (0, .6, body), (0, .8, w), (d, .25, heel)), HI, .8), 150, .4)
    for v in range(4):
        heel = pk1(bp(conc[v % 5], HI, 170, 2300))
        body = pk1(bp(bend(soft[v % 5], 1.3), HI, 150, 480))
        dry = place(int(.3 * HI), (0, .7, body), (0, .9, heel), (.07 * HI, .35, pk1(bp(conc[(v + 3) % 5], HI, 300, 2300))), (.05 * HI, .3, stones(int(.25 * HI), 600, 2800, 7, .04)))
        shot('step_cave_%d' % v, HI, hall(dry, HI, .5, .9, 1700, seed=8), 150, .45)
        shot('step_deep_%d' % v, HI, hall(dry, HI, .85, 2.1, 1300, ((.047, .8), (.083, .6), (.131, .5), (.19, .35)), seed=8)[:int(1.6 * HI)], 150, .5)
    # water and mud
    sp = [pk1(bp(rec('gse/opengameart/splash-%d' % i, HI), HI, 220, 3300)) for i in (1, 2, 4, 5)]
    fl1 = pk1(bp(rec('gse/opengameart/water_flow-1', HI), HI, 260, 2300))
    for v in range(4):
        body = pk1(bp(bend(soft[v % 5], 1.2), HI, 150, 480))
        x = place(int(.55 * HI), (0, .4, body), (0, .9, cut(sp[v], .4)), (.12 * HI, .4, cut(fl1, .35, .3 + .6 * v)))
        shot('splash_step_%d' % v, HI, x, 180, .4)
        q = pk1(bp(rec('gse/opengameart/squish-%d' % (v + 1), HI), HI, 170, 1700))
        shot('mud_step_%d' % v, HI, place(int(.45 * HI), (0, .9, body), (.02 * HI, .75, cut(q, .34)), (.1 * HI, .2, cut(sp[(v + 1) % 4], .2))), 150, .4)
    sw = pk1(bp(rec('gse/opengameart/swim-1', HI), HI, 180, 2100))
    s3 = pk1(bp(rec('gse/opengameart/splash-3', HI), HI, 180, 2300))
    for v in range(3):                                               # to the knees: push, fold over, run back
        k = (.8, .92, 1.05)[v]
        a = np.exp(-((np.arange(int(.95 * HI)) / HI - .3) / .2) ** 2)
        x = place(len(a), (0, .8, cut(bend(sw, k), .85)), (.28 * HI, .45, cut(fl1, .55, .5 + .7 * v)), (.05 * HI, .35, cut(s3, .8, .2 * v)))
        shot('wade_%d' % v, HI, x * (.25 + a), 160, .35)
    for v in range(2):
        x = place(int(1.3 * HI), (.05 * HI, 1, cut(bend(sw, .75 + .1 * v), 1.15)), (.5 * HI, .35, cut(fl1, .7, .8 + v)))
        shot('swim_%d' % v, HI, x, 160, .35)
    shot('splash_in_0', HI, place(int(2.0 * HI), (0, .6, pk1(bp(bend(soft[0], .9), HI, 140, 500))), (0, 1, cut(s3, 1.9))), 140, .4)


# ------------------------------------------------------------------ the rover, the ship's inside, a shot rolling away
def machines():
    I = 'gse/impact-sounds/'
    r = np.random.default_rng(91)
    snow = [pk1(rec(I + 'footstep_snow_00%d' % i, HI)) for i in range(5)]
    conc = [pk1(rec(I + 'footstep_concrete_00%d' % i, HI)) for i in range(5)]
    grass = [pk1(rec(I + 'footstep_grass_00%d' % i, HI)) for i in range(5)]
    one = np.ones(6 * HI)
    # tyres: hundreds of real crunches a second or so, overlapping
    a = grains(HI, 6, [bp(s, HI, 300, 2200) for s in snow + grass], 90, one, 92, (.5, .85), (.1, .25))
    loop('tyres_soft', HI, a, 220)
    b = grains(HI, 6, [bp(s, HI, 380, 3600) for s in snow], 75, one, 93, (.8, 1.4), (.03, .09))
    c = grains(HI, 6, [bp(s, HI, 250, 1500) for s in conc], 26, one, 94, (.7, 1.3), (.03, .08))
    loop('tyres_hard', HI, unit(b, HI) + .7 * unit(c, HI) + .5 * unit(a, HI), 200)
    w = bp(rec('gse/opengameart/water_flow-3', HI, .05, 7), HI, 260, 3200)
    s = [pk1(bp(rec('gse/opengameart/splash-%d' % i, HI), HI, 260, 3000)) for i in (1, 2, 5)]
    d = grains(HI, 5, s, 18, np.ones(5 * HI), 95, (.7, 1.1), (.15, .4))
    loop('tyres_wet', HI, unit(seam(level(w, HI), HI, 5, 1.4), HI) + .7 * unit(d, HI), 200)
    # what is strapped on behind: it only speaks on rough ground
    m = [pk1(bp(rec(I + n, MID), MID, 260, 2300)) for n in ('impactMetal_light_000', 'impactMetal_light_002', 'impactTin_medium_001', 'impactPlate_light_003')]
    m += [pk1(bp(rec('gse/opengameart/chain-%d' % i, MID), MID, 300, 2400)) for i in (2, 3)]
    z = np.zeros(6 * MID)
    t = 0.0
    while t < 6:
        s = m[r.integers(len(m))]
        k = r.uniform(.6, .95)
        s = np.interp(np.arange(0, len(s) - 1, k), np.arange(len(s)), s)
        np.add.at(z, (int(t * MID) + np.arange(len(s))) % len(z), s * r.uniform(.1, 1) ** 1.5)
        t += r.exponential(.13)
    loop('rattle', MID, z, 230)
    # hub motors: a machine really turning under the tone, one file easy, one pulling hard
    g = level(bp(rec('gse/freesound/generator-2', LO, 1, 13), LO, 140, 1600), LO)
    t = np.arange(4 * LO) / LO
    tone = lambda parts, wob: sum(a * np.sin(2 * np.pi * f * t + wob * np.sin(2 * np.pi * .75 * t + f) * f / 300 + f) for f, a in parts)
    easy = tone(((150, .6), (300, 1), (450, .4), (600, .2), (900, .07)), .5)
    pull = tone(((150, .8), (225, .5), (300, 1), (375, .35), (450, .7), (600, .5), (750, .3), (900, .28), (1200, .14)), .9)
    pull = np.tanh(pull * 1.1) * (1 + .22 * np.sin(2 * np.pi * 25 * t))
    gg = seam(g, LO, 4, 1.2)
    loop('rover_drive', LO, unit(easy, LO) + .35 * unit(gg, LO), 140)
    loop('rover_pull', LO, unit(pull, LO) + .6 * unit(gg, LO), 140)
    f = level(bp(rec('gse/freesound/fridge-2', LO, 4.5, 14), LO, 140, 900), LO)
    loop('rover_idle', LO, unit(seam(f, LO, 6, 1.4), LO) + .5 * unit(np.tile(tone(((184, 1), (276, .4), (368, .25)), .2), 2)[:6 * LO], LO) * (.8 + .2 * np.sin(2 * np.pi * 3 * np.arange(6 * LO) / LO)), 140)
    P = [pk1(bp(rec(I + n, MID), MID, 160, 1700)) for n in ('impactPlate_heavy_000', 'impactPlate_heavy_002', 'impactPlate_medium_003', 'impactPlate_heavy_004')]
    for v in range(4):
        y = place(int(.6 * MID), (0, 1, P[v]), (.05 * MID, .35, m[v % len(m)]), (.13 * MID, .2, m[(v + 2) % len(m)]), (0, .7, pk1(bp(rec(I + 'impactSoft_heavy_00%d' % v, MID), MID, 150, 600))))
        shot('rover_bump_%d' % v, MID, y, 150, .4)
    for v in range(4):                                               # a stone thrown up under the floor
        y = pk1(bp(rec(I + ('impactTin_medium_00%d' if v % 2 else 'impactPlate_light_00%d') % v, MID), MID, 300, 2200))
        shot('stone_%d' % v, MID, y[:int(.3 * MID)], 250, .5)
    # inside the ship: air moving through the vents, one panel humming. No engine (Grigor 12-18)
    v1 = level(bp(rec('mav/Mid/Mid-Ventilation-Hum', LO, 4, 20), LO, 150, 800), 2 * LO)
    b1 = level(bp(rec('mav/Details/Detail-Neon-Hum', LO, 4, 20), LO, 200, 1300), 2 * LO)
    loop('ship_air', LO, seam(unit(v1, LO) + .3 * unit(b1, LO), LO, 9, 2), 300)
    for v, n in enumerate(('gse/rpg-audio/metalClick', 'gse/impact-sounds/impactPlate_light_002', 'gse/rpg-audio/metalLatch')):
        shot('ship_tick_%d' % v, MID, room(bp(rec(n, MID)[:int(.5 * MID)], MID, 220, 1500), MID, .9), 200, .4)
    # his shot runs along the mesas and comes back twice
    x = pk1(bp(rec('gse/opengameart/gunshot-2', LO), LO, 120, 900))[:int(.35 * LO)]
    for v in range(2):
        e = np.zeros(int(2.6 * LO))
        for at, a in ((.0, .5), (.21 + .05 * v, .8), (.52 + .09 * v, .55), (.97, .3), (1.45, .16)):
            e = e + place(len(e), (at * LO, a, x))
        y = fftconvolve(e, ir(LO, 1.4, 700, (), 13 + v, 130))[:len(e)]
        shot('shot_tail_%d' % v, LO, y, 130, .5)


def main():
    fetch()
    air(); water(); wood(); town(); fire()
    cave(weather())
    feet(); machines()
    os.makedirs(DST, exist_ok=True)
    info = {}
    for n, (sr, x, lp) in sorted(OUT.items()):
        with wave.open(os.path.join(DST, n + '.wav'), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
        info[n] = {'sr': sr, 's': len(x) / sr, 'loop': lp}
    json.dump(info, open(os.path.join(DST, 'info.json'), 'w'), indent=0)
    open(os.path.join(DST, 'credits.md'), 'w').write('\n'.join(sorted(USED)) + '\n')
    kb = sum(i['sr'] * i['s'] * .4 for i in info.values()) / 1024
    print(len(info), 'sounds, about %d KB packed (loops %d KB)' % (kb, sum(i['sr'] * i['s'] * .4 for i in info.values() if i['loop']) / 1024))


main()
