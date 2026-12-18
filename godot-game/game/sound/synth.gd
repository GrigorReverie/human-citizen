class_name SoundSynth
## The small sound-making toolbox: noise, filters, envelopes, tones, and the step that turns numbers into a stream.
## Everything in the game's sound is made here from maths when the game starts (no sound files), the same way the
## old HTML game did it with Web Audio. Ported from classic.html (stepMake / makeIdle / voice / sbq) into plain
## GDScript so it also runs on the phone build. Buffers are mono Float32 arrays; to_wav() makes the stream.

const SR := 22050          ## short, bright sounds (steps, shots, clicks)
const SR_LO := 11025       ## long, low or noisy sounds (engine, wind, rain): phone speakers have nothing above 5 kHz to spare


static func make(n: int) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(n)
	return a


static func secs(sr: int, s: float) -> int:
	return maxi(int(round(s * float(sr))), 1)


## white noise in -1..1 (own generator, so a recipe + seed always sounds the same)
static func noise(n: int, seed_: int = 1) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var a := make(n)
	for i in n:
		a[i] = rng.randf() * 2.0 - 1.0
	return a


## brown noise (the soft, low rumble under engines and wind), roughly -1..1
static func brown(n: int, seed_: int = 1) -> PackedFloat32Array:
	var w := noise(n, seed_)
	var a := make(n)
	var b := 0.0
	for i in n:
		b = b * 0.97 + w[i] * 0.03
		a[i] = b * 6.0
	return a


static func peak(x: PackedFloat32Array) -> float:
	var p := 1e-6
	for v in x:
		p = maxf(p, absf(v))
	return p


static func normalize(x: PackedFloat32Array, level := 1.0) -> PackedFloat32Array:
	var k := level / peak(x)
	for i in x.size():
		x[i] *= k
	return x


## RBJ biquad, type "lp" "hp" or "bp" (the old game's sbq). Returns a new array.
static func biquad(x: PackedFloat32Array, type: String, f: float, q: float, sr: int) -> PackedFloat32Array:
	var w := TAU * minf(f, float(sr) * 0.45) / float(sr)
	var al := sin(w) / (2.0 * q)
	var cw := cos(w)
	var b0: float
	var b1: float
	var b2: float
	if type == "lp":
		b0 = (1.0 - cw) * 0.5
		b1 = 1.0 - cw
		b2 = b0
	elif type == "hp":
		b0 = (1.0 + cw) * 0.5
		b1 = -(1.0 + cw)
		b2 = b0
	else:
		b0 = al
		b1 = 0.0
		b2 = -al
	var a0 := 1.0 + al
	var a1 := -2.0 * cw
	var a2 := 1.0 - al
	b0 /= a0
	b1 /= a0
	b2 /= a0
	a1 /= a0
	a2 /= a0
	var y := make(x.size())
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in x.size():
		var xi := x[i]
		var v := b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = xi
		y2 = y1
		y1 = v
		y[i] = v
	return y


## band between lo and hi Hz (the old game's sband)
static func band(x: PackedFloat32Array, lo: float, hi: float, sr: int) -> PackedFloat32Array:
	var c := sqrt(lo * hi)
	return biquad(x, "bp", c, maxf(0.4, c / maxf(hi - lo, 1.0)), sr)


## out += a * b (b may be shorter; offset in samples)
static func add_into(out: PackedFloat32Array, b: PackedFloat32Array, a := 1.0, offset := 0) -> void:
	var n := out.size()
	for i in b.size():
		var j := i + offset
		if j >= n:
			break
		if j >= 0:
			out[j] += a * b[i]


## a thump: sine with a fast pitch drop and a decay (feet, hits, doors)
static func thump(n: int, sr: int, f: float, amp: float, decay: float) -> PackedFloat32Array:
	var o := make(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(sr)
		ph += TAU * f * (1.0 + 0.6 * exp(-t / 0.01)) / float(sr)
		o[i] = amp * sin(ph) * exp(-t / decay) * minf(1.0, t / 0.002)
	return o


## a burst of band-limited noise: lo..hi Hz, level a, attack at, decay dc (seconds)
static func burst(n: int, sr: int, lo: float, hi: float, a: float, at: float, dc: float, seed_ := 1) -> PackedFloat32Array:
	var b := band(noise(n, seed_), lo, hi, sr)
	var pk := peak(b)
	for i in n:
		var t := float(i) / float(sr)
		b[i] = a * b[i] / pk * minf(1.0, t / maxf(at, 0.0005)) * exp(-t / maxf(dc, 0.001))
	return b


## grains: a spray of tiny crackles (sand, snow, gravel, needles) at `rate` per second, in lo..hi Hz, decaying over d seconds
static func grains(n: int, sr: int, rate: float, lo: float, hi: float, a: float, d: float, seed_ := 1) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var w := make(n)
	var t := 0.0
	while true:
		t += -log(1.0 - rng.randf()) / rate
		var i0 := int(round(t * float(sr)))
		if i0 >= n:
			break
		var env := minf(1.0, t / 0.012) * exp(-t / (d * 0.35))
		var amp := env * (0.3 + rng.randf() * 0.7)
		var l := int(round(float(sr) * (0.0015 + rng.randf() * 0.003)))
		for j in l:
			if i0 + j >= n:
				break
			w[i0 + j] += amp * (rng.randf() * 2.0 - 1.0) * exp(-float(j) / (float(l) * 0.3))
	var b := band(w, lo, hi, sr)
	var pk := peak(b)
	for i in n:
		b[i] = a * b[i] / pk
	return b


## a ringing tap: one click through a narrow resonance (a metal deck, a tin roof), frequency f, sharpness q
static func ring(n: int, sr: int, f: float, q: float, a: float, dc: float, seed_ := 1) -> PackedFloat32Array:
	var w := make(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in mini(n, int(float(sr) * 0.006)):
		w[i] = rng.randf() * 2.0 - 1.0
	var b := biquad(w, "bp", f, q, sr)
	var pk := peak(b)
	for i in n:
		b[i] = a * b[i] / pk * exp(-(float(i) / float(sr)) / dc)
	return b


## a tone with a pitch slide f0 -> f1 (Hz) and a soft attack/decay, waveform "sine" "saw" "square" "tri"
static func tone(n: int, sr: int, f0: float, f1: float, wave := "sine", a := 1.0, at := 0.01, dc := 0.2) -> PackedFloat32Array:
	var o := make(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(sr)
		var k := float(i) / float(maxi(n - 1, 1))
		var f := lerpf(f0, f1, k)
		ph += f / float(sr)
		var fr := ph - floorf(ph)
		var v: float
		match wave:
			"saw":
				v = fr * 2.0 - 1.0
			"square":
				v = 1.0 if fr < 0.5 else -1.0
			"tri":
				v = 4.0 * absf(fr - 0.5) - 1.0
			_:
				v = sin(TAU * fr)
		o[i] = a * v * minf(1.0, t / maxf(at, 0.0005)) * exp(-t / maxf(dc, 0.001))
	return o


## fade the last `frac` of the buffer to nothing (no click at the end)
static func fade_tail(x: PackedFloat32Array, frac := 0.15) -> void:
	var n := x.size()
	var tail := int(n * frac)
	for i in range(n - tail, n):
		x[i] *= float(n - i) / float(maxi(tail, 1))


## make a loop seamless: the last `xf` samples are blended into the first `xf`, then the buffer is shortened by xf
static func loopable(x: PackedFloat32Array, xf: int) -> PackedFloat32Array:
	var n := x.size() - xf
	var o := make(n)
	for i in n:
		o[i] = x[i]
	for i in xf:
		var k := float(i) / float(xf)
		o[i] = x[i] * k + x[n + i] * (1.0 - k)
	return o


## an echo tail for caves and distance: a few decaying repeats
static func echo(x: PackedFloat32Array, sr: int, delay: float, fb := 0.4, repeats := 3) -> PackedFloat32Array:
	var d := int(delay * float(sr))
	var o := make(x.size() + d * repeats)
	add_into(o, x, 1.0)
	for r in range(1, repeats + 1):
		add_into(o, x, pow(fb, r), d * r)
	return o


## numbers -> an AudioStreamWAV (16-bit mono). loop = looping stream over the whole buffer.
static func to_wav(x: PackedFloat32Array, sr: int, loop := false, level := 0.9) -> AudioStreamWAV:
	var n := x.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(x[i] * level, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = sr
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = n
	return s


## what the recipes check themselves with: [peak, rms, any NaN]
static func stats(x: PackedFloat32Array) -> Array:
	var pk := 0.0
	var ss := 0.0
	var bad := false
	for v in x:
		if is_nan(v) or is_inf(v):
			bad = true
			continue
		pk = maxf(pk, absf(v))
		ss += v * v
	return [pk, sqrt(ss / float(maxi(x.size(), 1))), bad]
