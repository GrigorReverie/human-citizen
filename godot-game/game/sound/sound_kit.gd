class_name SoundKit
## The sound kit: every sound the game makes, as a named recipe (the shared sound library; same rule as the props
## library: new sounds join this list and later content reuses them). build(name, variant) renders one recipe into
## an AudioStreamWAV from maths, so nothing is downloaded. Variants only change the noise seed (a different grain of
## the same step). The old HTML game's recipes (footsteps by ground, engine growl + start-up, ramp, weather, voice)
## are ported from classic.html; the rest are made from the same parts (burst, thump, ring, grains, tone).
##
## Calm and low on purpose (Grigor 2026-11-18: the first engine was "way too busy"): no snare-like noise bursts,
## nothing sharp or loud, mids and harmonics rather than sub-bass so a phone speaker can play it.

const S = preload("res://sound/synth.gd")

## how a step is made: d seconds, th = [Hz, level, decay] body thump, nz = [lo, hi, level, attack, decay] noise,
## gr = [rate, lo, hi, level] crunch grains, ring = [[Hz, q, level, decay]], echo = seconds of cave echo
const STEPS := {
	"hard": {"d": .16, "th": [95, 1, .03], "nz": [1500, 6000, .5, .001, .025]},
	"deck": {"d": .26, "th": [115, 1, .035], "nz": [2000, 7000, .35, .001, .02], "ring": [[640, 14, .45, .12], [1480, 18, .25, .08]]},
	"stone": {"d": .30, "th": [100, 1, .04], "nz": [1200, 5000, .4, .001, .03], "ring": [[900, 10, .3, .18]], "echo": .11},
	"litter": {"d": .24, "th": [80, .35, .03], "nz": [2500, 8000, .7, .02, .09], "gr": [320, 3000, 8000, .45]},
	"dust": {"d": .18, "th": [70, .6, .04], "nz": [400, 3000, .4, .006, .06], "gr": [600, 1000, 4000, .7]},
	"mud": {"d": .24, "th": [70, .9, .05], "nz": [250, 900, .6, .006, .08], "ring": [[420, 3, .5, .06]]},
	"sand": {"d": .20, "th": [70, .45, .04], "nz": [800, 5000, .35, .008, .08], "gr": [900, 1500, 6000, 1]},
	"snow": {"d": .26, "th": [70, .5, .05], "nz": [1000, 3000, .3, .01, .1], "gr": [520, 900, 3500, 1]},
	"salt": {"d": .20, "th": [85, .7, .035], "nz": [1200, 5000, .45, .002, .04], "gr": [500, 1500, 5500, .9]},
	"gravel": {"d": .22, "th": [75, .8, .04], "nz": [700, 4500, .5, .002, .06], "gr": [1100, 1200, 7000, 1.1]},
	"regolith": {"d": .20, "th": [60, 1, .06], "nz": [80, 300, .45, .002, .06]},     # airless: only a muffled thump
}
## how loud each ground is (the old table's g): hard and deck are loudest, sand and dust soft
const STEP_GAIN := {"hard": .55, "deck": .5, "stone": .5, "litter": .4, "dust": .3, "mud": .5, "sand": .38, "snow": .45,
	"salt": .4, "gravel": .5, "regolith": .6}

const LOOPS := ["engine", "rush", "wind", "moan", "rain", "rain_hull", "lap", "hum", "cave_air", "engine_in", "rush_in", "wind_in", "moan_in", "lap_in", "hum_in"]


static func is_loop(n: String) -> bool:
	return n in LOOPS


## every name the kit makes (tests walk this list)
static func names() -> Array:
	var out: Array = []
	for k in STEPS:
		out.append("step_" + k)
	out.append_array(["step_water", "step_wade", "engine", "rush", "engine_start", "engine_stop", "ramp_down", "ramp_up", "door",
		"gear", "touchdown", "tick", "clunk", "cool", "creak", "beacon", "wind", "moan", "rain", "rain_hull", "thunder_near",
		"thunder_far", "lap", "drip", "hum", "pebbles", "shot", "shot_hostile", "shot_far", "impact_rock", "impact_metal",
		"impact_dirt", "impact_body", "ricochet", "whiz", "grunt_hit", "grunt_jump", "grunt_land", "aim", "reload", "cave_air",
		"engine_in", "rush_in", "wind_in", "moan_in", "lap_in", "hum_in"])
	return out


static func variants_of(n: String) -> int:
	if n.begins_with("step_") and n != "step_water" and n != "step_wade":
		return 3
	if n in ["cool", "drip", "pebbles", "step_water", "step_wade", "impact_rock", "impact_metal", "impact_dirt", "impact_body", "whiz", "ricochet"]:
		return 2
	return 1


static func build(n: String, v := 0) -> AudioStreamWAV:
	var sr := S.SR_LO if is_loop(n) or n in ["engine_start", "engine_stop", "thunder_near", "thunder_far", "creak", "ramp_down", "ramp_up"] else S.SR
	var x: PackedFloat32Array = recipe(n, v, sr)
	return S.to_wav(_phone(x, n, sr), sr, is_loop(n))


## A phone speaker plays nothing below about 150 Hz, so energy down there only eats headroom and leaves the sound
## thin and quiet. Cut it softly (keeps the body of the old recipes, loses the sub), then bring the level back up.
static func _phone(x: PackedFloat32Array, n: String, sr: int) -> PackedFloat32Array:
	if n.ends_with("_in"):
		return x
	var cut := 70.0 if (n.begins_with("thunder") or n in ["touchdown", "engine_start", "engine_stop", "ramp_down", "ramp_up", "gear"]) else 120.0
	var before := S.peak(x)
	var y := S.biquad(x, "hp", cut, 0.7, sr)
	var k := before / S.peak(y)
	for i in y.size():
		y[i] *= minf(k, 3.0)
	return y


## the numbers behind a sound (for tests and for the rest of the kit to mix)
static func recipe(n: String, v: int, sr: int) -> PackedFloat32Array:
	if n.ends_with("_in"):
		# the same sound heard from inside the ship: the highs shut out by the hull
		var x := recipe(n.trim_suffix("_in"), v, sr)
		var k := x.size()
		var x3 := PackedFloat32Array()
		x3.append_array(x)
		x3.append_array(x)
		x3.append_array(x)
		var f := S.biquad(x3, "lp", 420.0, 0.7, sr)      # three laps so the loop joins up smoothly
		return S.normalize(f.slice(k, 2 * k), 0.7)
	if n.begins_with("step_") and STEPS.has(n.substr(5)):
		return _step(STEPS[n.substr(5)], sr, 100 + v * 17 + hash(n) % 97)
	var seed_ := 500 + v * 31 + absi(hash(n)) % 997
	match n:
		"step_water": return _splash(sr, seed_, 1.0)
		"step_wade": return _splash(sr, seed_, 0.5)
		"engine": return _engine(sr)
		"rush": return _rush(sr)
		"engine_start": return _engine_start(sr)
		"engine_stop": return _engine_stop(sr)
		"ramp_down": return _ramp(sr, true)
		"ramp_up": return _ramp(sr, false)
		"door": return _door(sr)
		"gear": return _gear(sr)
		"touchdown": return _touchdown(sr)
		"tick": return _tick(sr, 0.6)
		"clunk": return _clunk(sr, 0.7, 1.0)
		"cool": return _cool(sr, seed_)
		"creak": return _creak(sr)
		"beacon": return _beacon(sr)
		"wind": return _wind(sr)
		"moan": return _moan(sr)
		"rain": return _rain(sr)
		"rain_hull": return _rain_hull(sr)
		"thunder_near": return _thunder(sr, true)
		"thunder_far": return _thunder(sr, false)
		"lap": return _lap(sr)
		"drip": return _drip(sr, v)
		"hum": return _hum(sr)
		"pebbles": return _pebbles(sr, seed_)
		"shot": return _shot(sr, false)
		"shot_hostile": return _shot(sr, true)
		"shot_far": return _shot_far(sr)
		"impact_rock": return _impact_rock(sr, seed_)
		"impact_metal": return _impact_metal(sr, seed_)
		"impact_dirt": return _impact_dirt(sr, seed_)
		"impact_body": return _impact_body(sr, seed_)
		"ricochet": return _ricochet(sr, v)
		"whiz": return _whiz(sr, seed_)
		"grunt_hit": return _voice(sr, 0.24, 98.0, 0.35, [[560, 5, 1.0], [1100, 7, .45], [2400, 9, .2]], 0.7)
		"grunt_jump": return _voice(sr, 0.22, 112.0, 0.28, [[640, 6, 1.0], [1190, 9, .5], [2390, 11, .22]], 0.8)
		"grunt_land": return _voice(sr, 0.20, 95.0, 0.75, [[560, 5, 1.0], [1100, 7, .45], [2400, 9, .2]], 0.5)
		"aim": return _aim(sr)
		"reload": return _reload(sr)
		"cave_air": return _cave_air(sr)
	return S.make(sr / 10)


# ------------------------------------------------------------------ footsteps (the old game's stepMake, ported)
static func _step(k: Dictionary, sr: int, seed_: int) -> PackedFloat32Array:
	var n := S.secs(sr, k["d"])
	var out := S.make(n)
	var th: Array = k["th"]
	S.add_into(out, S.thump(n, sr, th[0], float(th[1]) * 0.5, th[2]))      # half the old thump: a phone cannot play it
	if k.has("nz"):
		var z: Array = k["nz"]
		S.add_into(out, S.burst(n, sr, z[0], z[1], z[2], z[3], z[4], seed_))
	if k.has("gr"):
		var g: Array = k["gr"]
		S.add_into(out, S.grains(n, sr, g[0], g[1], g[2], g[3], k["d"], seed_ + 3))
	if k.has("ring"):
		for r in k["ring"]:
			S.add_into(out, S.ring(n, sr, r[0], r[1], r[2], r[3], seed_ + 5))
	var pk := S.peak(out)
	var tail := int(n * 0.15)
	for i in n:
		out[i] /= pk
		if i > n - tail:
			out[i] *= float(n - i) / float(tail)
	if k.has("echo"):
		out = S.echo(out, sr, k["echo"], 0.35, 3)
		S.normalize(out)
	return out


## a foot in water: a splash and a few bubbles; level 1 = a stride, 0.5 = a slow wade
static func _splash(sr: int, seed_: int, lvl: float) -> PackedFloat32Array:
	var n := S.secs(sr, 0.4)
	var o := S.make(n)
	S.add_into(o, S.burst(n, sr, 250, 2400, 0.9 * lvl, 0.004, 0.09, seed_))
	S.add_into(o, S.thump(n, sr, 70, 0.6 * lvl, 0.05))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in 3:
		var at := int(sr * (0.03 + rng.randf() * 0.18))
		var f := 350.0 + rng.randf() * 300.0
		S.add_into(o, S.tone(S.secs(sr, 0.08), sr, f, f * 2.2, "sine", 0.28 * lvl, 0.004, 0.03), 1.0, at)
	S.normalize(o)
	S.fade_tail(o)
	return o


# ------------------------------------------------------------------ small mechanical parts
static func _tick(sr: int, a: float) -> PackedFloat32Array:
	var n := S.secs(sr, 0.05)
	var o := S.burst(n, sr, 1500, 6000, a, 0.0008, 0.006, 3)
	S.add_into(o, S.thump(n, sr, 240, a * 0.5, 0.012))
	return o


static func _clunk(sr: int, a: float, pitch: float) -> PackedFloat32Array:
	var n := S.secs(sr, 0.36)
	var o := S.thump(n, sr, 120.0 * pitch, a, 0.07)
	S.add_into(o, S.burst(n, sr, 300, 2200, a * 0.5, 0.001, 0.035, 7))
	S.add_into(o, S.ring(n, sr, 420.0 * pitch, 9.0, a * 0.35, 0.09, 4))
	return o


## air let out: a soft "psst" through a band
static func _psst(sr: int, dur: float, a: float, hi: float) -> PackedFloat32Array:
	var n := S.secs(sr, dur)
	var o := S.burst(n, sr, 500, hi, a, 0.03, dur * 0.4, 11)
	return o


## a motor whine: saw sweep f0 -> f1 through a low filter
static func _servo(sr: int, dur: float, f0: float, f1: float, a: float) -> PackedFloat32Array:
	var n := S.secs(sr, dur)
	var t := S.tone(n, sr, f0, f1, "saw", a, 0.05, dur * 2.0)
	t = S.biquad(t, "lp", 900.0, 0.9, sr)
	for i in n:
		t[i] *= minf(1.0, float(n - i) / (sr * 0.08))
	return t


static func _ratchet(sr: int, dur: float, count: int, a: float) -> PackedFloat32Array:
	var n := S.secs(sr, dur)
	var o := S.make(n)
	for i in count:
		S.add_into(o, _tick(sr, a), 1.0, int(float(n) * float(i) / float(count)))
	return o


static func _door(sr: int) -> PackedFloat32Array:
	var o := S.make(S.secs(sr, 0.9))
	S.add_into(o, _psst(sr, 0.55, 0.5, 4500), 1.0, 0)
	S.add_into(o, _clunk(sr, 0.55, 1.1), 1.0, int(sr * 0.5))
	return S.normalize(o)


static func _gear(sr: int) -> PackedFloat32Array:
	var o := S.make(S.secs(sr, 0.8))
	S.add_into(o, _servo(sr, 0.45, 70, 105, 0.5), 1.0, 0)
	S.add_into(o, _clunk(sr, 0.9, 0.8), 1.0, int(sr * 0.42))
	return S.normalize(o)


static func _touchdown(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.7)
	var o := S.thump(n, sr, 52, 1.0, 0.16)
	S.add_into(o, S.burst(n, sr, 80, 700, 0.5, 0.004, 0.14, 21))
	S.add_into(o, _clunk(sr, 0.4, 0.7), 1.0, int(sr * 0.03))
	S.fade_tail(o)
	return S.normalize(o)


## the ramp: hydraulic start, a motor and ratchets, then three telescoping clunks and a final seat (the old rampG, shortened)
static func _ramp(sr: int, down: bool) -> PackedFloat32Array:
	var d := 2.6
	var o := S.make(S.secs(sr, d + 0.2))
	var f := func(x: float) -> int: return int(sr * d * x)
	S.add_into(o, _tick(sr, 0.5), 1.0, f.call(0.0))
	S.add_into(o, _psst(sr, d * 0.25, 0.3, 1100), 1.0, f.call(0.03))
	S.add_into(o, _servo(sr, d * 0.52, 70, 110, 0.55), 1.0, f.call(0.1))
	S.add_into(o, _ratchet(sr, d * 0.09, 5, 0.12), 1.0, f.call(0.12))
	for i in 3:
		var s: int = f.call(0.68 + float(i) * 0.085)
		S.add_into(o, _servo(sr, d * 0.08, 90 + i * 14, 95 + i * 16, 0.45), 1.0, s)
		S.add_into(o, _clunk(sr, 0.6, 0.9 + (float(i) if down else float(2 - i)) * 0.1), 1.0, s + f.call(0.075))
	S.add_into(o, _clunk(sr, 0.8, 0.7), 1.0, f.call(0.96))
	return S.normalize(o)


## cooling metal after a flight: one small tick (many are scheduled over half a minute)
static func _cool(sr: int, seed_: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var n := S.secs(sr, 0.14)
	var f := 1200.0 + rng.randf() * 1500.0
	var o := S.ring(n, sr, f, 24.0, 1.0, 0.045, seed_)
	S.add_into(o, S.ring(n, sr, f * 1.52, 30.0, 0.35, 0.03, seed_ + 1))
	S.fade_tail(o, 0.3)
	return S.normalize(o, 0.8)


## a quiet hull creak: a slow wooden groan
static func _creak(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 1.4)
	var t := S.tone(n, sr, 120, 88, "saw", 0.5, 0.2, 0.7)
	t = S.biquad(t, "bp", 300, 3.0, sr)
	S.add_into(t, S.burst(n, sr, 150, 600, 0.12, 0.2, 0.5, 31))
	for i in n:
		var k := float(i) / float(n)
		t[i] *= sin(PI * k)
	return S.normalize(t, 0.8)


static func _beacon(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 1.1)
	var o := S.tone(n, sr, 1320, 1320, "sine", 0.6, 0.004, 0.22)
	S.add_into(o, S.tone(n, sr, 1760, 1760, "sine", 0.35, 0.004, 0.2), 1.0, int(sr * 0.14))
	S.fade_tail(o, 0.3)
	return S.normalize(o, 0.7)


# ------------------------------------------------------------------ engine: the calm growl (the old makeIdle, as a 2 s loop)
static func _engine(sr: int) -> PackedFloat32Array:
	var L := 2.0
	var n := S.secs(sr, L)
	var a := S.make(n)
	var b := S.make(n)
	var c := S.make(n)
	var d := S.make(n)
	for i in n:
		var t := float(i) / float(sr)
		var ph4 := t * 138.0
		d[i] = (ph4 - floorf(ph4)) * 2.0 - 1.0
		var ph1 := t * 46.0
		var ph2 := t * 92.0
		var ph3 := t * 23.0
		a[i] = (ph1 - floorf(ph1)) * 2.0 - 1.0
		b[i] = (ph2 - floorf(ph2)) * 2.0 - 1.0
		c[i] = 1.0 if (ph3 - floorf(ph3)) < 0.5 else -1.0
	a = S.biquad(a, "lp", 520, 1.2, sr)
	b = S.biquad(b, "lp", 900, 1.2, sr)
	c = S.biquad(c, "lp", 300, 1.2, sr)
	d = S.biquad(d, "lp", 1100, 1.2, sr)
	var nz := S.band(S.brown(n + 2000, 91), 250, 600, sr)
	var o := S.make(n)
	for i in n:
		var t := float(i) / float(sr)
		var chug := 0.82 + 0.18 * sin(TAU * 11.5 * t)            # the combustion pulse
		o[i] = (a[i] * 0.45 + b[i] * 0.5 + d[i] * 0.3 + c[i] * 0.15 + nz[i + 1000] * 0.9) * chug
	return S.normalize(o, 0.85)


## air rush and thrust roar: seamless noise loop, the level is set by speed and power in the game
static func _rush(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 2.0)
	var w := S.noise(n + 4000, 77)
	var b := S.band(w, 180, 1400, sr)
	return S.normalize(S.loopable(b.slice(500, 500 + n + 3000), 3000), 0.8)


static func _engine_start(sr: int) -> PackedFloat32Array:
	var T := 3.6
	var o := S.make(S.secs(sr, T + 0.6))
	var f := func(x: float) -> int: return int(sr * T * x)
	S.add_into(o, _tick(sr, 0.6), 1.0, 0)
	S.add_into(o, _clunk(sr, 0.45, 1.3), 1.0, int(sr * 0.07))
	S.add_into(o, S.tone(S.secs(sr, 0.25), sr, 120, 220, "square", 0.05, 0.03, 0.12), 1.0, int(sr * 0.2))
	var sp0: float = T * 0.14
	var sp1: float = T * 0.58
	var sd := sp1 - sp0
	S.add_into(o, _servo(sr, sd, 38, 120, 0.16), 1.0, int(sr * sp0))                     # the starter spins the turbine up
	var air := S.burst(S.secs(sr, sd), sr, 80, 480, 0.2, sd * 0.5, sd * 2.0, 5)
	S.add_into(o, air, 1.0, int(sr * sp0))                                                # air through the fans
	for i in 3:                                                                            # misfires
		var p := int(sr * (sp0 + sd * (0.45 + float(i) * 0.17)))
		S.add_into(o, S.thump(S.secs(sr, 0.35), sr, 60, 0.3, 0.1), 1.0, p)
	S.add_into(o, S.thump(S.secs(sr, 0.6), sr, 45, 0.5, 0.15), 1.0, int(sr * sp1))       # ignition: a soft deep whump
	S.add_into(o, S.burst(S.secs(sr, 0.5), sr, 60, 300, 0.35, 0.05, 0.2, 6), 1.0, int(sr * sp1))
	return S.normalize(o, 0.9)


static func _engine_stop(sr: int) -> PackedFloat32Array:
	var o := S.make(S.secs(sr, 2.2))
	S.add_into(o, _servo(sr, 1.5, 150, 35, 0.35))
	S.add_into(o, _psst(sr, 0.9, 0.2, 2000), 1.0, int(sr * 0.1))
	S.add_into(o, _clunk(sr, 0.4, 1.1), 1.0, int(sr * 1.7))
	return S.normalize(o, 0.85)


# ------------------------------------------------------------------ world
## wind: low brown noise with gusts baked in (whole cycles so it loops), a faint whistle on top
static func _wind(sr: int) -> PackedFloat32Array:
	var L := 4.0
	var n := S.secs(sr, L)
	var base := S.band(S.brown(n + 4000, 41), 90, 900, sr)
	var wh := S.band(S.noise(n + 4000, 42), 1500, 2300, sr)
	var o := S.make(n + 4000)
	for i in o.size():
		var t := float(i) / float(sr)
		var gust := 0.65 + 0.2 * sin(TAU * 0.25 * t) + 0.15 * sin(TAU * 0.75 * t + 1.0)
		o[i] = base[i] * gust + wh[i] * 0.05 * gust
	return S.normalize(S.loopable(o, 4000), 0.8)


## the low moan of wind along a ridge: noise through a narrow, slowly moving band
static func _moan(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 4.0)
	var w := S.noise(n + 4000, 55)
	var a := S.biquad(w, "bp", 330, 14.0, sr)
	var b := S.biquad(w, "bp", 470, 14.0, sr)
	var o := S.make(n + 4000)
	for i in o.size():
		var t := float(i) / float(sr)
		var k := 0.5 + 0.5 * sin(TAU * 0.25 * t)
		o[i] = a[i] * (1.0 - k) + b[i] * k
	return S.normalize(S.loopable(o, 4000), 0.7)


static func _rain(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 3.0)
	var h := S.band(S.noise(n + 3000, 61), 1500, 5000, sr)
	var o := S.make(n + 3000)
	for i in o.size():
		var t := float(i) / float(sr)
		o[i] = h[i] * (0.85 + 0.15 * sin(TAU * 0.33 * t))
	return S.normalize(S.loopable(o, 3000), 0.7)


## rain drumming on a hull: separate drops through a metal resonance plus a low body
static func _rain_hull(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 62
	var w := S.make(n + 3000)
	for i in w.size():
		if rng.randf() < 40.0 / float(sr):
			w[i] = (rng.randf() * 0.7 + 0.3)
	var o := S.biquad(w, "bp", 1100, 3.0, sr)
	var o2 := S.biquad(w, "bp", 380, 4.0, sr)
	for i in o.size():
		o[i] = o[i] + o2[i] * 0.8
	return S.normalize(S.loopable(o, 3000), 0.7)


static func _thunder(sr: int, near: bool) -> PackedFloat32Array:
	var d := 3.8 if near else 5.5
	var n := S.secs(sr, d)
	var o := S.make(n)
	var rb := S.biquad(S.brown(n, 71), "lp", 190.0 if near else 130.0, 0.6, sr)
	for i in n:
		var t := float(i) / float(sr)
		var swell := 0.55 + 0.45 * sin(TAU * 0.7 * t + 0.6) * exp(-t / 2.0)
		o[i] = rb[i] * swell * exp(-t / (1.3 if near else 2.2)) * minf(1.0, t / (0.02 if near else 0.5))
	if near:
		S.add_into(o, S.burst(n, sr, 400, 3500, 2.0, 0.002, 0.07, 72))     # the crack
	S.fade_tail(o, 0.2)
	return S.normalize(o, 0.9)


static func _lap(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 4.0)
	var b := S.band(S.noise(n + 3000, 81), 200, 1500, sr)
	var o := S.make(n + 3000)
	for i in o.size():
		var t := float(i) / float(sr)
		var k := 0.5 + 0.5 * sin(TAU * 0.5 * t)
		o[i] = b[i] * (0.25 + 0.75 * k * k)
	return S.normalize(S.loopable(o, 3000), 0.6)


static func _drip(sr: int, v: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.16)
	var f := 900.0 + float(v) * 260.0
	var o := S.tone(n, sr, f, f * 1.6, "sine", 1.0, 0.002, 0.03)
	S.fade_tail(o, 0.4)
	o = S.echo(o, sr, 0.17, 0.4, 3)
	return S.normalize(o, 0.6)


## a mains hum (machines, pad lights): harmonics a phone can play, whole cycles so it loops
static func _hum(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 2.0)
	var o := S.make(n)
	for i in n:
		var t := float(i) / float(sr)
		o[i] = 0.5 * sin(TAU * 120.0 * t) + 0.3 * sin(TAU * 180.0 * t) + 0.18 * sin(TAU * 240.0 * t) + 0.08 * sin(TAU * 360.0 * t)
		o[i] *= 0.85 + 0.15 * sin(TAU * 1.5 * t)
	return S.normalize(o, 0.5)


static func _cave_air(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 4.0)
	var b := S.band(S.brown(n + 3000, 83), 70, 380, sr)
	var o := S.make(n + 3000)
	for i in o.size():
		var t := float(i) / float(sr)
		o[i] = b[i] * (0.7 + 0.3 * sin(TAU * 0.25 * t))
	return S.normalize(S.loopable(o, 3000), 0.5)


## small stones skittering down a slope
static func _pebbles(sr: int, seed_: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.6)
	var o := S.grains(n, sr, 70.0, 800, 5000, 1.0, 0.5, seed_)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in 5:
		S.add_into(o, _tick(sr, 0.25 + rng.randf() * 0.3), 1.0, int(sr * rng.randf() * 0.5))
	S.fade_tail(o, 0.4)
	return S.normalize(o, 0.8)


# ------------------------------------------------------------------ the captain's voice (the old game's formant voice)
static func _voice(sr: int, dur: float, f0: float, breathy: float, formants: Array, level: float) -> PackedFloat32Array:
	var n := S.secs(sr, dur)
	var osc := S.make(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(sr)
		var f := lerpf(f0 * 1.12, f0 * 0.82, float(i) / float(n))
		f *= 1.0 + 0.03 * sin(TAU * 26.0 * t)
		ph += f / float(sr)
		osc[i] = (ph - floorf(ph)) * 2.0 - 1.0
	var br := S.biquad(S.noise(n, 99), "hp", 500, 0.7, sr)
	var src := S.make(n)
	for i in n:
		src[i] = osc[i] * (1.0 - breathy) + br[i] * breathy * 1.8
	var mix := S.make(n)
	for fm in formants:
		var bq := S.biquad(src, "bp", fm[0], fm[1], sr)
		S.add_into(mix, bq, float(fm[2]) * float(fm[1]) * 0.5)
	mix = S.biquad(mix, "lp", 3400, 0.7, sr)
	for i in n:
		var t := float(i) / float(sr)
		var env: float
		if t < 0.03:
			env = t / 0.03
		elif t < dur * 0.45:
			env = 1.0
		else:
			env = exp(-(t - dur * 0.45) / (dur * 0.2))
		mix[i] *= env
	S.fade_tail(mix, 0.2)
	return S.normalize(mix, level)


# ------------------------------------------------------------------ combat (short and punchy, no long echoes)
static func _shot(sr: int, hostile: bool) -> PackedFloat32Array:
	var n := S.secs(sr, 0.42)
	var o := S.make(n)
	S.add_into(o, S.burst(n, sr, 900 if hostile else 1400, 6000 if hostile else 8500, 1.0, 0.0006, 0.018, 41))     # the crack
	S.add_into(o, S.burst(n, sr, 200, 1800, 0.7, 0.001, 0.09, 42))                                                  # the body
	S.add_into(o, S.thump(n, sr, 70 if hostile else 90, 0.45, 0.08))
	S.fade_tail(o, 0.3)
	return S.normalize(o, 0.9)


## a fight far away: muffled, a short slap of echo
static func _shot_far(sr: int) -> PackedFloat32Array:
	var s := _shot(sr, true)
	s = S.biquad(s, "lp", 650, 0.7, sr)
	var o := S.echo(s, sr, 0.16, 0.32, 3)
	return S.normalize(o, 0.7)


static func _impact_rock(sr: int, seed_: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.28)
	var o := S.burst(n, sr, 1800, 7000, 1.0, 0.0005, 0.03, seed_)
	S.add_into(o, S.ring(n, sr, 2400.0 + float(seed_ % 5) * 120.0, 20.0, 0.4, 0.05, seed_))
	S.add_into(o, S.grains(n, sr, 400.0, 1500, 6000, 0.35, 0.2, seed_ + 2))
	S.fade_tail(o)
	return S.normalize(o, 0.85)


static func _impact_metal(sr: int, seed_: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.55)
	var o := S.ring(n, sr, 780.0 + float(seed_ % 7) * 30.0, 28.0, 1.0, 0.26, seed_)
	S.add_into(o, S.ring(n, sr, 2050.0, 30.0, 0.55, 0.18, seed_ + 1))
	S.add_into(o, S.burst(n, sr, 1500, 6000, 0.6, 0.0005, 0.015, seed_ + 2))
	S.fade_tail(o, 0.3)
	return S.normalize(o, 0.85)


static func _impact_dirt(sr: int, seed_: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.26)
	var o := S.thump(n, sr, 62, 1.0, 0.05)
	S.add_into(o, S.burst(n, sr, 300, 1500, 0.8, 0.002, 0.05, seed_))
	S.fade_tail(o)
	return S.normalize(o, 0.85)


static func _impact_body(sr: int, seed_: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.26)
	var o := S.thump(n, sr, 80, 1.0, 0.07)
	S.add_into(o, S.burst(n, sr, 200, 900, 0.6, 0.002, 0.04, seed_))
	S.fade_tail(o)
	return S.normalize(o, 0.8)


static func _ricochet(sr: int, v: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.4)
	var f := 3300.0 - float(v) * 500.0
	var o := S.tone(n, sr, f, f * 0.4, "sine", 0.7, 0.002, 0.12)
	S.add_into(o, S.burst(n, sr, 2000, 7000, 0.3, 0.001, 0.02, 9))
	S.fade_tail(o, 0.4)
	return S.normalize(o, 0.6)


## a bullet going past your head: a quick rise and fall of high noise
static func _whiz(sr: int, seed_: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.32)
	var w := S.band(S.noise(n, seed_), 1800, 6500, sr)
	var tone := S.tone(n, sr, 3600, 1500, "sine", 0.35, 0.01, 0.2)
	var o := S.make(n)
	for i in n:
		var k := float(i) / float(n)
		o[i] = (w[i] * 0.8 + tone[i]) * sin(PI * pow(k, 0.55)) * (1.0 - k * 0.3)
	return S.normalize(o, 0.7)


## the aim: a soft rising charge and a click
static func _aim(sr: int) -> PackedFloat32Array:
	var n := S.secs(sr, 0.4)
	var o := S.tone(n, sr, 260, 760, "saw", 0.35, 0.05, 0.35)
	o = S.biquad(o, "lp", 1100, 0.8, sr)
	S.add_into(o, _tick(sr, 0.5), 1.0, int(sr * 0.32))
	S.fade_tail(o, 0.2)
	return S.normalize(o, 0.6)


static func _reload(sr: int) -> PackedFloat32Array:
	var o := S.make(S.secs(sr, 1.2))
	S.add_into(o, _clunk(sr, 0.5, 1.4), 1.0, 0)                                                       # magazine out
	S.add_into(o, S.ring(S.secs(sr, 0.25), sr, 3200, 30.0, 0.4, 0.08, 5), 1.0, int(sr * 0.14))        # a spent cell drops
	S.add_into(o, S.burst(S.secs(sr, 0.18), sr, 1800, 6500, 0.3, 0.02, 0.1, 4), 1.0, int(sr * 0.45))  # the new one slides in
	S.add_into(o, _clunk(sr, 0.6, 1.2), 1.0, int(sr * 0.68))
	S.add_into(o, _tick(sr, 0.7), 1.0, int(sr * 0.92))                                                # chambered
	return S.normalize(o, 0.8)
