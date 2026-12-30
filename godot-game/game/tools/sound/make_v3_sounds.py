#!/usr/bin/env python3
"""Version 3's own sounds, made from maths (no recordings), as 16-bit WAV files.

  python3 tools/sound/make_v3_sounds.py OUT_DIR
  godot --headless --path . -s res://tools/bake_v3_sounds.gd -- OUT_DIR      (packs them into pixel/sound/v3/*.res)

Needs numpy + scipy (only here; the game just loads the baked files).
Grigor's rules: calm and low, no snare-like noise bursts, nothing busy, no animals, nothing for a suit; buttons are
"worn mechanical clicks: soft switches and latches, like old ship equipment that still works" (12-24).
A phone speaker plays nothing below ~150 Hz, so every body sits at 200-1200 Hz and noise stays under ~4 kHz.
Loops are built on a circle (FFT filters, wrap-round grains), so they join up without a seam.
"""
import json, os, sys, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

OUT = {}                       # name -> (rate, samples, loop)
HI, MID, LO, SUB = 22050, 16000, 11025, 8000          # nothing here lives above ~4 kHz, and every KB counts on the phone


# ---------------------------------------------------------------- toolbox
class Mk:
    def __init__(self, sr, secs, seed):
        self.sr, self.n = sr, int(sr * secs)
        self.r = np.random.default_rng(seed)
        self.x = np.zeros(self.n)
        self.t = np.arange(self.n) / sr

    def add(self, y, at=0.0, a=1.0, wrap=False):
        i = int(at * self.sr)
        if wrap:
            idx = (i + np.arange(len(y))) % self.n
            np.add.at(self.x, idx, a * y)
        else:
            m = min(len(y), self.n - i)
            if m > 0:
                self.x[i:i + m] += a * y[:m]
        return self


def filt(x, sr, lo=None, hi=None, order=2):
    if lo:
        x = sosfilt(butter(order, lo, 'hp', fs=sr, output='sos'), x)
    if hi and hi < sr * 0.47:
        x = sosfilt(butter(order, hi, 'lp', fs=sr, output='sos'), x)
    return x


def ring_noise(m, lo, hi, tilt=0.0):
    """noise on a circle between lo and hi Hz (soft edges), tilt = power of 1/f: loops without a seam"""
    s = np.fft.rfft(m.r.standard_normal(m.n))
    f = np.fft.rfftfreq(m.n, 1 / m.sr) + 1e-3
    s *= 1 / (1 + (lo / f) ** 4) / (1 + (f / hi) ** 4) * (f / lo) ** (-tilt)
    y = np.fft.irfft(s, m.n)
    return y / np.std(y)


def slow(m, rate, lo=0.0, hi=1.0):
    """a slow random swell on the circle, about `rate` changes per second"""
    k = max(2, int(round(rate * m.n / m.sr)))
    p = m.r.random(k)
    i = np.arange(m.n) / m.n * k
    a = i.astype(int) % k
    e = i - np.floor(i)
    e = e * e * (3 - 2 * e)
    return lo + (hi - lo) * (p[a] * (1 - e) + p[(a + 1) % k] * e)


def modes(sr, secs, fs, ds, amps, r=None, jitter=0.0):
    """a struck body: decaying partials (Hz, decay s, level)"""
    t = np.arange(int(sr * secs)) / sr
    y = np.zeros(len(t))
    for f, d, a in zip(fs, ds, amps):
        if r is not None:
            f = f * (1 + jitter * r.uniform(-1, 1))
        y += a * np.sin(2 * np.pi * f * t) * np.exp(-t / d)
    return y


def puff(m, secs, lo, hi, at=0.004, dc=0.05):
    """a soft breath of noise: never a snap (attack of at least a few ms)"""
    n = int(secs * m.sr)
    t = np.arange(n) / m.sr
    y = filt(m.r.standard_normal(n + 400), m.sr, lo, hi)[400:]
    y /= np.std(y) + 1e-9
    return y * np.minimum(1, t / at) * np.exp(-np.maximum(0, t - at) / dc)


def bubble(sr, f, d, rise=0.25):
    t = np.arange(int(sr * d * 6)) / sr
    ph = 2 * np.pi * f * (t + rise * t * t / (2 * d * 6))
    return np.sin(ph) * np.exp(-t / d) * np.minimum(1, t / 0.0015)


def bubbles(m, count, f0, f1, d0, d1, wrap=False, t0=0.0, t1=None, lvl=1.0):
    t1 = m.n / m.sr if t1 is None else t1
    for _ in range(count):
        f = np.exp(m.r.uniform(np.log(f0), np.log(f1)))
        d = m.r.uniform(d0, d1) * (700 / f) ** 0.5
        m.add(bubble(m.sr, f, d, m.r.uniform(0.05, 0.6)), m.r.uniform(t0, t1), lvl * m.r.pareto(2.2) * 0.4 + 0.05 * lvl, wrap)
    return m


def hall(x, sr, secs=1.1, dark=1400, wet=0.35, pre=0.012, seed=5):
    """stone room: a dark, quickly thinning tail"""
    r = np.random.default_rng(seed)
    n = int(sr * secs)
    t = np.arange(n) / sr
    ir = filt(r.standard_normal(n), sr, 180, dark) * np.exp(-t / (secs / 4.5))
    ir *= np.minimum(1, t / 0.02)
    for k, g in ((0.031, .8), (0.053, .6), (0.087, .45)):            # first walls
        ir[int(k * sr)] += g * 6 * np.std(ir[:n // 4])
    ir /= np.sqrt(np.sum(ir ** 2))
    y = fftconvolve(x, ir)
    o = np.zeros(len(x) + int(pre * sr) + n)
    o[:len(x)] = x
    o[int(pre * sr):int(pre * sr) + len(y)] += wet * y[:len(o) - int(pre * sr)]
    return o


def out(name, sr, x, loop=False, peak=0.85, hp=110, fade=0.12):
    x = np.asarray(x, float)
    if loop:
        s = np.fft.rfft(x)
        f = np.fft.rfftfreq(len(x), 1 / sr)
        s *= 1 / (1 + (hp / (f + 1e-3)) ** 4)
        x = np.fft.irfft(s, len(x))
    else:
        x = filt(x, sr, hp, None)
        k = max(1, int(len(x) * fade))
        x[-k:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, k))
        q = int(sr * 0.0008)
        x[:q] *= np.linspace(0, 1, q)
    x = x / (np.max(np.abs(x)) + 1e-9)
    x = np.tanh(1.25 * x) / np.tanh(1.25) * peak                     # a little warmth, no hard peaks
    OUT[name] = (sr, x, loop)


# ---------------------------------------------------------------- buttons and the wrist device
def clack(m, at, f, a=1.0, d=1.0, contact=0.35, body=0.5):
    """one hard part meeting another inside a worn housing"""
    r = m.r
    f = f * (1 + 0.03 * r.uniform(-1, 1))
    y = modes(m.sr, .12, [f, f * 1.52, f * 2.31, f * 3.4, f * 4.9], [.020 * d, .013 * d, .008 * d, .005 * d, .003 * d], [1, .55, .38, .2, .1], r, .02)
    m.add(y, at, a)
    m.add(modes(m.sr, .12, [190, 262], [.018 * d, .012 * d], [1, .5]), at, a * body)
    n = int(.006 * m.sr)
    c = filt(r.standard_normal(n + 200), m.sr, 700, 3600)[200:] * np.exp(-np.arange(n) / m.sr / .0014)
    m.add(c / (np.std(c) + 1e-9) * .4, at, a * contact)


def housing(m, wet=.25):
    """the panel it sits in: a few very short dull reflections"""
    y = m.x.copy()
    for k, g in ((.0031, .5), (.0067, -.36), (.0113, .26), (.0190, .15)):
        i = int(k * m.sr)
        y[i:] += wet * g * filt(m.x, m.sr, None, 1500)[:-i]
    return y


def buttons():
    # A soft switch: a short travel, then a rounded snap. (the set the game uses)
    for v in range(3):
        m = Mk(HI, .12, 10 + v)
        m.add(puff(m, .02, 500, 1800, .006, .006), 0, .05)
        clack(m, .012, 520 + 25 * v, 1.0, 1.0, .28, .55)
        out(f'ui_press_{v}', HI, housing(m), hp=130)
    for v in range(2):
        m = Mk(HI, .09, 20 + v)
        clack(m, .003, 700 + 40 * v, 1.0, .7, .22, .3)
        out(f'ui_release_{v}', HI, housing(m), hp=150)
    m = Mk(HI, .05, 30)                                             # a detent: a knob passing a notch
    clack(m, .002, 640, 1, .45, .2, .25)
    out('ui_tick_0', HI, housing(m, .15), hp=160)
    for v in range(2):                                               # tabs: a rotary selector, two notches
        m = Mk(HI, .16, 40 + v)
        clack(m, .004, 600, .5, .6, .2, .3)
        clack(m, .052, 430 + 20 * v, 1, 1.0, .25, .6)
        out(f'ui_tab_{v}', HI, housing(m), hp=130)
    m = Mk(HI, .46, 50)                                              # wrist device comes up: latch lifts, lid swings, seats
    clack(m, .004, 560, .8, .8, .25, .4)
    clack(m, .043, 390, .7, 1.1, .2, .5)
    m.add(puff(m, .22, 350, 1300, .07, .05), .07, .09)
    m.add(modes(HI, .25, [1180, 1770], [.045, .03], [1, .4]), .05, .035)     # its spring
    clack(m, .275, 330, 1, 1.5, .18, .8)
    out('ui_open_0', HI, housing(m), hp=120)
    m = Mk(HI, .36, 51)                                              # and shuts: swing, then the latch drops
    m.add(puff(m, .15, 300, 1100, .05, .04), 0, .08)
    clack(m, .125, 340, 1, 1.4, .2, .8)
    clack(m, .176, 520, .6, .8, .25, .3)
    out('ui_close_0', HI, housing(m), hp=120)
    m = Mk(HI, .2, 52)                                               # a ring or a fan of choices springs open
    clack(m, .003, 480, .8, .8, .2, .5)
    for k in range(3):
        clack(m, .034 + k * .021, 720 + 70 * k, .22, .4, .12, .1)
    out('ui_ring_0', HI, housing(m), hp=140)
    m = Mk(HI, .3, 53)                                               # an order given: a two-stage latch, ka-chunk
    clack(m, .004, 500, .65, .8, .25, .4)
    clack(m, .070, 300, 1, 1.7, .22, .9)
    m.add(modes(HI, .2, [920, 1390], [.03, .02], [1, .5]), .072, .05)
    out('ui_confirm_0', HI, housing(m), hp=115)
    m = Mk(HI, .2, 54)                                               # nothing there: the switch moves but does not catch
    clack(m, .004, 250, 1, 1.0, .06, 1)
    clack(m, .085, 225, .6, .9, .05, .9)
    out('ui_deny_0', HI, filt(housing(m), HI, None, 1200), hp=120)
    # B heavy latch and C old relay: only for the listening page
    m = Mk(HI, .22, 60); clack(m, .004, 380, .6, 1.2, .2, .7); clack(m, .048, 270, 1, 2.0, .16, 1); out('alt_b_press', HI, housing(m, .4), hp=110)
    m = Mk(HI, .14, 61); clack(m, .003, 430, 1, 1.2, .16, .6); out('alt_b_release', HI, housing(m, .4), hp=110)
    m = Mk(HI, .10, 62)
    for at, a in ((.002, 1), (.011, .42), (.0165, .2)):
        clack(m, at, 980, a, .55, .5, .2)
    out('alt_c_press', HI, housing(m, .15), hp=180)
    m = Mk(HI, .07, 63); clack(m, .002, 1180, 1, .45, .45, .15); clack(m, .009, 1100, .3, .4, .4, .1); out('alt_c_release', HI, housing(m, .15), hp=180)


# ---------------------------------------------------------------- walking: brush, twigs, water, mud, cave stone
def feet():
    for v in range(3):                                               # through dry brush
        m = Mk(MID, .42, 100 + v)
        for _ in range(26):
            at = abs(m.r.normal(.13, .08))
            m.add(puff(m, .05, 1200, 4200, .004, m.r.uniform(.006, .02)), min(at, .33), m.r.uniform(.1, .5))
        m.add(puff(m, .3, 700, 2600, .06, .09), 0, .4)
        out(f'brush_{v}', MID, m.x, hp=250)
    for v in range(2):                                               # a dry twig under a boot
        m = Mk(MID, .2, 110 + v)
        for at, a in ((.004, 1), (.021 + .008 * v, .55), (.05, .25)):
            m.add(modes(MID, .06, [760 + 160 * v, 1430, 2350], [.008, .005, .003], [1, .7, .4], m.r, .08), at, a)
        m.add(puff(m, .1, 900, 3000, .003, .02), .01, .12)
        out(f'twig_{v}', MID, m.x, hp=200)
    for v in range(3):                                               # ankle deep: a light plash
        m = Mk(MID, .42, 120 + v)
        m.add(puff(m, .3, 300, 1900, .012, .055), 0, .6)
        m.add(puff(m, .3, 900, 3400, .02, .04), .03, .22)
        bubbles(m, 16, 500, 1900, .008, .02, t0=.03, t1=.26, lvl=.8)
        out(f'splash_step_{v}', MID, m.x, hp=170)
    for v in range(3):                                               # knee to waist: push, fold over, trickle back
        m = Mk(MID, .85, 130 + v)
        t = m.t
        push = filt(m.r.standard_normal(m.n), MID, 180, 900)
        m.x += push / np.std(push) * (np.sin(np.pi * np.minimum(t / .42, 1)) ** 1.5) * .5
        fold = filt(m.r.standard_normal(m.n), MID, 500, 2300)
        m.x += fold / np.std(fold) * np.exp(-((t - .4) / .1) ** 2) * .3
        bubbles(m, 30, 280, 1300, .012, .035, t0=.2, t1=.65, lvl=.9)
        out(f'wade_{v}', MID, m.x, hp=150, fade=.25)
    for v in range(2):                                               # a swim stroke
        m = Mk(MID, 1.25, 140 + v)
        t = m.t
        pull = filt(m.r.standard_normal(m.n), MID, 170, 1000)
        m.x += pull / np.std(pull) * (np.exp(-((t - .38) / .17) ** 2) * .6 + np.exp(-((t - .85) / .16) ** 2) * .25)
        bubbles(m, 46, 260, 1200, .014, .04, t0=.25, t1=1.0, lvl=.9)
        out(f'swim_{v}', MID, m.x, hp=150, fade=.25)
    m = Mk(MID, 1.1, 150)                                            # going in
    m.add(modes(MID, .3, [170, 240], [.06, .04], [1, .5]), 0, .7)
    m.add(puff(m, .8, 220, 2200, .02, .15), 0, .6)
    bubbles(m, 60, 250, 1500, .012, .04, t0=.06, t1=.8, lvl=.9)
    out('splash_in_0', MID, m.x, hp=140, fade=.3)
    m = Mk(MID, 1.4, 151)                                            # climbing out: water runs off
    env = np.exp(-m.t / .4)
    y = filt(m.r.standard_normal(m.n), MID, 800, 3000)
    m.x += y / np.std(y) * env * .12
    for _ in range(38):
        at = m.r.exponential(.38)
        if at < 1.2:
            m.add(bubble(MID, m.r.uniform(700, 2100), .010, .5), at, m.r.uniform(.15, .8) * np.exp(-at / 1.1))
    out('drip_off_0', MID, m.x, hp=200, fade=.3)
    for v in range(3):                                               # into mud: a soft heavy press
        m = Mk(MID, .4, 160 + v)
        m.add(modes(MID, .2, [185, 255], [.035, .025], [1, .5], m.r, .05), 0, .7)
        y = puff(m, .3, 200, 1000, .018, .06)
        m.add(y, .005, .5)
        bubbles(m, 9, 220, 620, .012, .03, t0=.03, t1=.2, lvl=1.1)
        out(f'mud_step_{v}', MID, m.x, hp=140)
    for v in range(2):                                               # the boot comes out again: suck, then a pop
        m = Mk(MID, .5, 170 + v)
        t = m.t
        f = 230 + 260 * np.minimum(t / .27, 1) ** 2
        gate = (np.sin(2 * np.pi * np.cumsum(17 + 30 * np.minimum(t / .27, 1)) / MID) > -.3) * np.minimum(1, t / .05) * (t < .27)
        gate = filt(gate.astype(float), MID, None, 220)
        m.x += np.sin(2 * np.pi * np.cumsum(f) / MID) * gate * .35
        w = filt(m.r.standard_normal(m.n), MID, 300, 1300)
        m.x += w / np.std(w) * gate * .22
        m.add(bubble(MID, 430 + 60 * v, .02, .7), .275, .9)
        out(f'mud_pull_{v}', MID, m.x, hp=150)
    for v in range(2):                                               # wet boots on dry ground
        m = Mk(MID, .16, 180 + v)
        m.add(puff(m, .12, 500, 1700, .012, .025), 0, .5)
        bubbles(m, 5, 500, 1200, .006, .012, t0=.01, t1=.08, lvl=1)
        out(f'boot_wet_{v}', MID, m.x, hp=200)
    for v in range(3):                                               # boot on cave stone, and the cave answering
        m = Mk(MID, .16, 190 + v)
        m.add(modes(MID, .12, [210, 340 + 25 * v, 690], [.022, .014, .007], [1, .6, .25], m.r, .05), 0, 1)
        for _ in range(7):
            m.add(puff(m, .02, 900, 3200, .0015, .004), m.r.uniform(0, .07), m.r.uniform(.05, .2))
        out(f'step_cave_{v}', MID, hall(m.x, MID, .95, 1300, .42, seed=5), hp=150, fade=.35)
    for v in range(2):                                               # straps and pack shift when he runs
        m = Mk(MID, .16, 200 + v)
        m.add(puff(m, .12, 400, 1500, .02, .03), 0, .4)
        m.add(puff(m, .07, 700, 2200, .008, .02), .04, .2)               # cloth and leather only: a buckle rang (Grigor 12-30)
        out(f'straps_{v}', MID, m.x, hp=220)


# ---------------------------------------------------------------- places
def places():
    m = Mk(LO, 4.0, 300)                                             # the creek: body, ripple, hundreds of small bubbles
    m.x += ring_noise(m, 260, 900, .5) * slow(m, 1.2, .75, 1.0) * .34
    m.x += ring_noise(m, 900, 2600, .5) * slow(m, 2.2, .5, 1.0) * .10
    bubbles(m, 500, 340, 1900, .010, .030, wrap=True, lvl=.55)
    out('river_0', LO, m.x, True, hp=170)
    m = Mk(LO, 4.0, 301)                                             # leaves: thousands of small touches that come in swells
    sw = slow(m, .8, .25, 1.0)
    base = ring_noise(m, 1000, 3000, .5)
    fl = np.abs(ring_noise(m, 8, 40))
    m.x += base * sw * (.35 + .4 * fl)
    m.x += ring_noise(m, 350, 1000, .4) * sw ** 2 * .22
    out('leaves_0', LO, m.x, True, hp=250)
    for v in range(2):                                               # a big trunk leaning in the wind
        m = Mk(SUB, 1.8, 310 + v)
        t = m.t
        rate = 26 + 10 * np.sin(np.pi * t / 1.8) + 4 * v
        ph = np.cumsum(rate * (1 + .12 * filt(m.r.standard_normal(m.n), SUB, None, 8) * 20)) / SUB
        tick = np.diff(np.floor(ph), prepend=0) > 0
        ex = tick * m.r.uniform(.4, 1, m.n)
        ir = modes(SUB, .12, [290 - 20 * v, 455, 760, 1120], [.018, .013, .008, .005], [1, .7, .35, .15])
        m.x = fftconvolve(ex, ir)[:m.n] * np.sin(np.pi * np.clip(t / 1.75, 0, 1)) ** 1.4
        out(f'tree_creak_{v}', SUB, hall(m.x, SUB, .7, 1000, .3), hp=170, fade=.3)
    m = Mk(LO, 3.0, 320)                                             # sand blown against things in a storm
    t = m.t
    m.x += ring_noise(m, 1300, 3300, .4) * (.25 + .75 * slow(m, 3.0) ** 2) * (.5 + .4 * np.abs(ring_noise(m, 15, 90))) * .5
    m.x += ring_noise(m, 450, 1300, .3) * slow(m, 1.5, .1, .6) * .4
    out('grit_0', LO, m.x, True, hp=300)
    # Halden
    m = Mk(8000, 6.0, 330)                                          # people talking somewhere: no words, only the shape of talk
    for who in range(5):
        f0 = [104, 122, 178, 205, 138][who]
        at = m.r.uniform(0, 6)
        end = at + 6
        while at < end - .3:
            for _ in range(m.r.integers(3, 9)):
                d = m.r.uniform(.09, .22)
                n = int(d * m.sr)
                tt = np.arange(n) / m.sr
                f = f0 * (1 + m.r.uniform(-.13, .16)) * (1 - .12 * tt / d)
                ph = np.cumsum(f * (1 + .01 * np.sin(2 * np.pi * 5 * tt))) / m.sr
                src = 2 * (ph % 1) - 1
                F1, F2 = m.r.choice([[330, 1900], [480, 1650], [640, 1150], [520, 900], [380, 800]])
                y = np.zeros(n)
                for fc, bw, g in ((F1, 90, 1.0), (F2, 140, .4)):
                    w0 = 2 * np.pi * fc / m.sr
                    rr = np.exp(-np.pi * bw / m.sr)
                    y += g * sosfilt([[1 - rr, 0, 0, 1, -2 * rr * np.cos(w0), rr * rr]], src)
                y *= np.sin(np.pi * np.clip(tt / d, 0, 1)) ** .8
                m.add(y / (np.std(y) + 1e-9), at % 6.0, .25 * m.r.uniform(.5, 1), True)
                at += d * m.r.uniform(.85, 1.15)
            at += m.r.uniform(.5, 2.2)
    s = np.fft.rfft(m.x); f = np.fft.rfftfreq(m.n, 1 / m.sr); s *= 1 / (1 + (f / 820) ** 4)
    out("murmur_0", 8000, np.fft.irfft(s, m.n), True, hp=150)
    m = Mk(8000, 3.0, 331)                                          # inside a room: air moving, one old unit running
    for f, a in ((120, .5), (180, .22), (240, .3), (360, .1)):
        m.x += a * np.sin(2 * np.pi * f * m.t + f)
    m.x *= .16 * (.9 + .1 * np.sin(2 * np.pi * .5 * m.t))
    m.x += ring_noise(m, 170, 520, .8) * .13
    out("room_0", 8000, m.x, True, hp=110)
    for v in range(2):                                               # a hanging sign on a dry hinge
        m = Mk(SUB, 1.3, 340 + v)
        t = m.t
        f = 520 + 60 * v + 130 * np.sin(np.pi * t / .8) * (t < .8)
        e = np.exp(-((t - .33) / .17) ** 2) + .55 * np.exp(-((t - .88) / .13) ** 2)
        chat = .6 + .4 * np.sign(np.sin(2 * np.pi * 47 * t))
        ph = 2 * np.pi * np.cumsum(f) / SUB
        m.x = (np.sin(ph) + .4 * np.sin(2.01 * ph) + .2 * np.sin(3.02 * ph)) * e * filt(chat, SUB, None, 300)
        out(f'sign_{v}', SUB, hall(m.x, SUB, .4, 1800, .2), hp=220, fade=.3)
    for v in range(2):                                               # an awning filling and letting go
        m = Mk(LO, .9, 350 + v)
        t = m.t
        e = sum(a * np.exp(-((t - c) / w) ** 2) for a, c, w in ((1, .14, .05), (.6, .30 + .03 * v, .04), (.45, .44, .035), (.25, .6, .04)))
        y = filt(m.r.standard_normal(m.n), LO, 170, 750)
        z = filt(m.r.standard_normal(m.n), LO, 900, 2200)
        m.x = y / np.std(y) * e + z / np.std(z) * e ** 2 * .16
        out(f'awning_{v}', LO, m.x, hp=150, fade=.3)
    for v in range(2):                                               # someone at a bench two houses away
        m = Mk(SUB, 1.6, 360 + v)
        for k, at in enumerate([0.0, .31, .58, .92][:3 + v]):
            m.add(modes(SUB, .3, [610, 930, 1480, 2230], [.05, .035, .02, .012], [1, .6, .35, .15], m.r, .01), at + m.r.uniform(0, .03), [1, .7, .85, .5][k])
        out(f'bench_{v}', SUB, hall(filt(m.x, SUB, None, 1500), SUB, .6, 1100, .5), hp=200, fade=.3)
    for v in range(2):                                               # the door of a house: catch, hinge, shut
        m = Mk(MID, .8, 370 + v)
        clack(m, .004, 470, .5, 1.0, .2, .5)
        t = np.arange(int(.32 * MID)) / MID
        f = 300 + 70 * np.sin(np.pi * t / .32) + 30 * v
        m.add((np.sin(2 * np.pi * np.cumsum(f) / MID) * (.5 + .5 * np.sign(np.sin(2 * np.pi * 38 * t)))) * np.sin(np.pi * t / .32) ** 2, .09, .07)
        m.add(puff(m, .3, 200, 800, .08, .06), .1, .10)
        m.add(modes(MID, .25, [185, 265, 420], [.05, .035, .02], [1, .7, .3]), .47, .9)
        clack(m, .478, 390, .35, 1.0, .15, .3)
        out(f'house_door_{v}', MID, m.x, hp=130, fade=.25)
    # weather
    m = Mk(LO, 4.0, 380)                                             # rain on open ground: a soft bed with near drops
    m.x += ring_noise(m, 900, 3600, .5) * .20
    for _ in range(350):
        m.add(puff(m, .02, 700, 2800, .0015, m.r.uniform(.002, .005)), m.r.uniform(0, 4), .25 * m.r.pareto(2.6), True)
    bubbles(m, 90, 700, 2200, .005, .012, True, lvl=.35)
    out('rain_ground_0', LO, m.x, True, hp=250)
    m = Mk(LO, 4.0, 381)                                             # rain on a roof or hull, from inside
    m.x += ring_noise(m, 240, 1000, .5) * .22
    for _ in range(300):
        fm = m.r.choice([330, 410, 520, 640])
        m.add(modes(LO, .06, [fm, fm * 1.7], [.012, .006], [1, .35]), m.r.uniform(0, 4), .3 * m.r.pareto(2.4), True)
    out('rain_roof_0', LO, m.x, True, hp=170)
    # camp
    m = Mk(LO, 4.0, 390)                                             # a small fire: breath, crackle, now and then a pop
    m.x += ring_noise(m, 170, 520, .8) * slow(m, 3, .5, 1) * .16
    for _ in range(76):
        a = .12 * m.r.pareto(1.5)
        f = m.r.uniform(600, 2300)
        m.add(modes(LO, .03, [f, f * 1.8], [.0035, .002], [1, .5]), m.r.uniform(0, 4), min(a, 1.4), True)
    out('fire_0', LO, m.x, True, hp=160)
    # cave
    for v in range(3):
        m = Mk(MID, .12, 400 + v)
        m.add(bubble(MID, [620, 840, 1080][v], .016, .9), 0, 1)
        m.add(bubble(MID, [980, 1300, 1500][v], .008, .5), .035, .3)
        out(f'cave_drip_{v}', MID, hall(m.x, MID, 1.15, 1700, .5, .03, seed=8), hp=250, fade=.4)
    for v in range(2):                                               # a stone lets go somewhere in the dark
        m = Mk(SUB, .9, 410 + v)
        at = 0
        for k in range(5 + v):
            m.add(modes(SUB, .09, [260, 430, 820], [.016, .010, .005], [1, .6, .3], m.r, .2), at, .9 * .72 ** k)
            at += .16 * .78 ** k * m.r.uniform(.8, 1.25)
        out(f'cave_stone_{v}', SUB, hall(filt(m.x, SUB, None, 1400), SUB, 1.3, 900, .8, .04, seed=9), hp=170, fade=.4)
    m = Mk(8000, 5.0, 420)                                          # deep in: the whole hill breathing
    a = ring_noise(m, 168, 200) * slow(m, .5, .2, 1)
    b = ring_noise(m, 262, 300) * slow(m, .4, .1, .8)
    m.x = a * .5 + b * .28 + ring_noise(m, 170, 600, 1.0) * .10
    out("cave_deep_0", 8000, m.x, True, hp=130)
    for v in range(2):                                               # rope taking his weight
        m = Mk(MID, .75, 430 + v)
        t = m.t
        ph = np.cumsum(33 + 22 * t / .7) / MID
        ex = (np.diff(np.floor(ph), prepend=0) > 0) * m.r.uniform(.3, 1, m.n)
        m.x = fftconvolve(ex, modes(MID, .05, [410 + 40 * v, 780, 1290], [.007, .005, .003], [1, .6, .3]))[:m.n] * np.sin(np.pi * np.clip(t / .7, 0, 1))
        m.add(puff(m, .5, 500, 1700, .15, .1), .05, .05)
        out(f'rope_{v}', MID, m.x, hp=200, fade=.25)


# ---------------------------------------------------------------- the rover (fuel cell and hub motors: no engine, a hum that works)
def rover():
    m = Mk(8000, 2.0, 500)
    for f, a in ((92, .5), (184, 1), (276, .45), (368, .32), (552, .14), (736, .07)):
        m.x += a * np.sin(2 * np.pi * f * m.t + f)
    m.x *= .22 * (.82 + .18 * np.sin(2 * np.pi * 3 * m.t))           # its pump
    m.x += ring_noise(m, 180, 620, .6) * .10
    out("rover_idle_0", 8000, m.x, True, hp=120)
    m = Mk(LO, 2.0, 501)                                             # hub motors under load; the game bends the pitch with speed
    wob = .5 * np.sin(2 * np.pi * 1.5 * m.t) + .3 * np.sin(2 * np.pi * 4 * m.t)
    for f, a in ((150, .7), (300, 1), (450, .55), (600, .38), (900, .20), (1350, .09), (1500, .05)):
        m.x += a * np.sin(2 * np.pi * f * m.t + wob * f / 300 + f)
    m.x *= .20
    m.x += ring_noise(m, 200, 700, .5) * (.8 + .2 * np.sin(2 * np.pi * 13 * m.t)) * .16
    out('rover_drive_0', LO, m.x, True, hp=130)
    m = Mk(LO, 2.5, 502)                                             # tyres on sand and dust
    m.x += ring_noise(m, 300, 1500, .5) * slow(m, 5, .7, 1) * .3
    m.x += ring_noise(m, 1500, 3600, .2) * (.3 + .5 * np.abs(ring_noise(m, 10, 50))) * .10
    out('tyres_soft_0', LO, m.x, True, hp=200)
    m = Mk(LO, 2.5, 503)                                             # tyres on stones
    m.x += ring_noise(m, 250, 1100, .5) * slow(m, 6, .6, 1) * .22
    for _ in range(350):
        f = m.r.uniform(420, 1900)
        m.add(modes(LO, .03, [f, f * 1.6], [.004, .0025], [1, .5]), m.r.uniform(0, 2.5), min(.16 * m.r.pareto(1.9), 1.2), True)
    out('tyres_hard_0', LO, m.x, True, hp=180)
    m = Mk(LO, 2.5, 504)                                             # tyres through water
    m.x += ring_noise(m, 260, 1700, .5) * slow(m, 5, .55, 1) * .34
    bubbles(m, 220, 300, 1500, .01, .03, True, lvl=.6)
    out('tyres_wet_0', LO, m.x, True, hp=170)
    for v in range(3):                                               # springs and loose tools over a bump
        m = Mk(MID, .35, 510 + v)
        m.add(modes(MID, .2, [205, 310, 470], [.035, .025, .015], [1, .6, .35], m.r, .06), 0, 1)
        for k in range(3):
            m.add(modes(MID, .08, [880 + 130 * v, 1420, 2150], [.012, .008, .005], [1, .6, .3], m.r, .1), .03 + k * .045 + m.r.uniform(0, .02), .22 * .6 ** k)
        out(f'rover_bump_{v}', MID, m.x, hp=140)
    m = Mk(MID, 1.5, 520)                                            # wakes: main contactor, pump and whine come up
    clack(m, .01, 330, 1, 1.8, .2, .9)
    clack(m, .22, 560, .45, .9, .25, .3)
    t = np.arange(int(1.2 * MID)) / MID
    f = 95 + 90 * (1 - np.exp(-t / .35))
    ph = 2 * np.pi * np.cumsum(f) / MID
    m.add((np.sin(2 * ph) + .5 * np.sin(3 * ph) + .3 * np.sin(4 * ph)) * np.minimum(1, t / .3) * np.minimum(1, (1.2 - t) / .4), .25, .16)
    out('rover_on_0', MID, m.x, hp=130, fade=.2)
    m = Mk(MID, 1.1, 521)
    t = np.arange(int(.8 * MID)) / MID
    f = 185 * np.exp(-t / .6)
    ph = 2 * np.pi * np.cumsum(f) / MID
    m.add((np.sin(2 * ph) + .5 * np.sin(3 * ph) + .3 * np.sin(4 * ph)) * np.minimum(1, t / .03) * np.exp(-t / .3), .0, .18)
    clack(m, .62, 300, .8, 1.8, .2, .9)
    out('rover_off_0', MID, m.x, hp=130, fade=.2)
    for v in range(2):                                               # climbing in or out: boot on steel, frame, seat
        m = Mk(MID, .7, 530 + v)
        m.add(modes(MID, .2, [230, 395, 640, 1120], [.045, .03, .018, .01], [1, .6, .35, .15], m.r, .04), .0, 1)
        m.add(modes(MID, .2, [250, 420, 700], [.035, .025, .015], [1, .6, .3], m.r, .05), .24, .6)
        m.add(puff(m, .25, 250, 900, .05, .06), .36, .16)
        out(f'rover_climb_{v}', MID, m.x, hp=140)
    m = Mk(LO, 1.05, 540)                                           # BAA-MP
    for at, d, g in ((0, .20, .9), (.27, .58, 1)):
        n = int(d * LO)
        t = np.arange(n) / LO
        y = np.zeros(n)
        for f in (186, 234):
            ph = np.cumsum(f * (1 - .05 * np.exp(-t / .03) - .06 * np.maximum(0, t - d + .1) / .1)) / LO
            y += 2 * (ph % 1) - 1
        y = filt(y, LO, 250, 1500) + .8 * filt(y, LO, 520, 760)
        m.add(y * np.minimum(1, t / .015) * np.minimum(1, (d - t) / .06), at, .5 * g)
    out('rover_horn_0', LO, hall(m.x, LO, .7, 1200, .22), hp=160, fade=.3)


# ---------------------------------------------------------------- the Brask, his kit
def ship_and_kit():
    m = Mk(LO, 1.7, 600)                                            # engine switches: three big breakers, then relays settle
    for k, at in enumerate((.01, .30, .57)):
        clack(m, at, 360 - 30 * k, .7 + .15 * k, 1.8, .2, .9)
        clack(m, at + .035, 620, .25, .7, .2, .2)
    for at, a in ((.88, .3), (.97, .22), (1.13, .26), (1.21, .16)):
        clack(m, at, 760, a, .6, .3, .15)
    t = np.arange(int(.95 * LO)) / LO
    m.add(sum(a * np.sin(2 * np.pi * f * t) for f, a in ((180, 1), (240, .6), (360, .4))) * np.minimum(1, t / .4) * np.minimum(1, (.95 - t) / .35), .7, .05)
    out('breakers_on_0', LO, housing(m, .4), hp=130, fade=.12)
    m = Mk(LO, .8, 601)
    clack(m, .01, 420, .7, 1.4, .2, .7); clack(m, .19, 330, .85, 1.7, .2, .9); clack(m, .42, 250, 1, 2.2, .15, 1)
    out('breakers_off_0', LO, housing(m, .4), hp=130)
    m = Mk(LO, 2.4, 602)                                            # pods swing: a long, low worm drive and its stop
    t = np.arange(int(2.0 * LO)) / LO
    f = 62 + 22 * np.sin(np.pi * t / 2.0)
    ph = 2 * np.pi * np.cumsum(f) / LO
    y = sum(a * np.sin(k * ph) for k, a in ((3, 1), (4, .7), (6, .4), (9, .18))) * (.85 + .15 * np.sin(2 * np.pi * 21 * t))
    m.add(y * np.minimum(1, t / .3) * np.minimum(1, (2.0 - t) / .25), 0, .3)
    m.add(modes(LO, .35, [180, 262, 430], [.08, .05, .03], [1, .7, .3]), 2.02, .7)
    out('pods_0', LO, m.x, hp=130, fade=.08)
    m = Mk(LO, 4.0, 603)                                             # flying, choice B: only air along the hull
    m.x = ring_noise(m, 190, 700, .9) * slow(m, .8, .7, 1) * .4 + ring_noise(m, 700, 1700, .5) * slow(m, .6, .4, 1) * .05
    out('fly_air_0', LO, m.x, True, hp=150)
    m = Mk(8000, 4.0, 604)                                          # flying, choice C: a far, steady hum through the deck
    for f, a in ((92, .5), (138, .6), (184, 1), (276, .5), (368, .22), (460, .10)):
        m.x += a * np.sin(2 * np.pi * f * m.t + f) * (1 + .12 * np.sin(2 * np.pi * (.25 + .25 * (f % 3)) * m.t + f))
    m.x = m.x * .2 + ring_noise(m, 170, 420, .8) * .12
    out("fly_hum_0", 8000, m.x, True, hp=110)
    for v in range(2):                                               # pack: buckle, flap
        m = Mk(MID, .5, 610 + v)
        clack(m, .01, 640 + 60 * v, .5, .7, .2, .2)
        m.add(puff(m, .3, 350, 1600, .06, .07), .05, .28)
        clack(m, .33, 470, .4, .8, .2, .3)
        out(f'pack_{v}', MID, m.x, hp=180)
    for v in range(3):                                               # one thing put down among others
        m = Mk(MID, .22, 620 + v)
        f = [420, 540, 350][v]
        m.add(modes(MID, .12, [f, f * 1.7, f * 2.9], [.018, .011, .006], [1, .5, .25], m.r, .05), .02, .8)
        m.add(puff(m, .15, 350, 1300, .012, .03), 0, .25)
        out(f'item_{v}', MID, m.x, hp=180)
    m = Mk(MID, 1.5, 630)                                            # canteen: cap, two swallows, cap
    clack(m, .01, 760, .35, .6, .2, .15)
    for at in (.36, .74):
        t = np.arange(int(.16 * MID)) / MID
        f = 230 + 210 * (t / .16) ** 2
        m.add(np.sin(2 * np.pi * np.cumsum(f) / MID) * np.sin(np.pi * t / .16) ** 2, at, .55)
        m.add(bubble(MID, 520, .012, .6), at + .15, .3)
    clack(m, 1.2, 600, .4, .8, .2, .2)
    out('drink_0', MID, m.x, hp=170)
    m = Mk(MID, 1.8, 631)                                            # filling it at the water: the note climbs as it fills
    t = m.t
    f = 330 + 420 * (t / 1.8) ** 1.6
    n = m.r.standard_normal(m.n)
    ph = 2 * np.pi * np.cumsum(f) / MID
    w = filt(n * np.sin(ph), MID, 200, 1600)
    m.x += w / np.std(w) * .10 * np.minimum(1, t / .1) * np.minimum(1, (1.8 - t) / .15)
    at = .05
    while at < 1.65:
        m.add(bubble(MID, (330 + 420 * (at / 1.8) ** 1.6) * m.r.uniform(.9, 1.1), .018, .4), at, m.r.uniform(.4, .9))
        at += m.r.uniform(.045, .12)
    out('fill_0', MID, m.x, hp=180)
    m = Mk(HI, .12, 632); clack(m, .004, 860, .8, .6, .25, .25); clack(m, .034, 640, .5, .6, .2, .2); out('torch_0', HI, housing(m, .15), hp=200)
    m = Mk(MID, 1.7, 633)                                            # scan: a relay, then a round low ping that opens out
    clack(m, .005, 520, .7, .9, .25, .4)
    t = np.arange(int(1.6 * MID)) / MID
    y = (np.sin(2 * np.pi * 440 * t) + .35 * np.sin(2 * np.pi * 663 * t) + .12 * np.sin(2 * np.pi * 1108 * t)) * np.exp(-t / .3) * np.minimum(1, t / .012)
    m.add(y, .06, .5)
    out('scan_0', MID, hall(m.x, MID, 1.0, 1500, .3)[:int(1.9 * MID)], hp=170, fade=.3)
    m = Mk(MID, .6, 634)                                             # chalk on rock: three short strokes
    for k, at in enumerate((0, .17, .33)):
        m.add(puff(m, .13, 900, 2700, .03, .035), at, .5 - .08 * k)
    out('chalk_0', MID, m.x, hp=300)
    m = Mk(LO, 1.7, 635)                                             # canvas shaken out, two pegs
    for at, a in ((.05, 1), (.33, .7), (.6, .4)):
        m.add(puff(m, .3, 180, 850, .05, .06), at, a * .5)
    for at in (.98, 1.24, 1.42):
        m.add(modes(LO, .15, [470, 720, 1180], [.02, .014, .008], [1, .6, .3]), at, .7)
    out('tent_0', LO, m.x, hp=150)


if __name__ == '__main__':
    d = sys.argv[1]
    os.makedirs(d, exist_ok=True)
    for f in (buttons, feet, places, rover, ship_and_kit):
        f()
    info = {}
    for n, (sr, x, loop) in OUT.items():
        with wave.open(f'{d}/{n}.wav', 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
        info[n] = {'sr': sr, 'loop': loop, 's': round(len(x) / sr, 3)}
    json.dump(info, open(f'{d}/info.json', 'w'), indent=0)
    tot = sum(len(x) for _, x, _ in OUT.values())
    print(len(OUT), 'sounds,', round(sum(len(x) / sr for sr, x, _ in OUT.values()), 1), 's, about', round(tot * .4 / 1024), 'KB packed')
