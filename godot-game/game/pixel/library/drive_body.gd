class_name DriveBody
extends RefCounted
## How anything on wheels drives: the rally car, the pickups, the haulers, and whatever comes later. Every tyre has its own grip,
## weight, spin and the ground under it, so she slides, squats, digs in and gets out again by herself; nothing of it is played.
## It knows nothing of the game: numbers in (VehicleKind.drive), the ground as GoingKind rows, a push, and out come place and speed.
## The same sums as the drift test page's drive.js, number for number (tests/drive_body_test.gd compares them).
##
##   var body := DriveBody.new(VehicleKind.drive("rally"))
##   body.place(Vector2(x, z), heading)
##   body.step(delta, gas, brake, hand, steer, ground, high)     ground: func(x, z) -> GoingKind row; high: func(x, z) -> metres, or none
##   body.at, body.heading, body.fwd(), body.pitch, body.roll, body.wheels[i].dig ...
##
## Metres, seconds, newtons. x east, z south; heading: forward = (cos h, -sin h), + turns left. steer + = left.
## What floats her or blows at her comes in by `push` (N, world x z), `twist` (N m, + left) and `on_ground` (1 wheels carry her .. 0 afloat).

const G := 9.81
const SUB := 1.0 / 240.0

class Wheel:
	extends RefCounted
	var ax := 0.0                # where: along her, and to her left
	var ly := 0.0
	var share := 0.0             # of her weight
	var tx := 0.0
	var ty := 0.0
	var steers := 0.0
	var drive := 0.0
	var brake := 0.0
	var hand := 0.0
	var om := 0.0                # how fast it turns (rad/s)
	var rolled := 0.0            # metres its tread has gone: turns the picture
	var load := 0.0              # N on it now
	var dig := 0.0               # how far it has sunk in, 0 .. about 1
	var deep := 0.0              # ... of that, dug by its own spinning
	var firm := 0.0              # rocking to and fro packs what is under it
	var way := 1.0
	var slide := 0.0             # below 1 it holds, above it slides
	var skid := 0.0              # m/s between tread and ground: marks, dust, noise
	var slip := 0.0
	var g: Dictionary = {}       # the ground it stands on (GoingKind row)

var k: Dictionary
var at := Vector2.ZERO
var vel := Vector2.ZERO             # m/s, world x z
var heading := 0.0
var spin := 0.0                     # rad/s, + left
var steer := 0.0                    # the front wheels now
var pitch := 0.0                    # her body on its springs: nose up +, right side up +
var roll := 0.0
var y := NAN                        # her middle's own height while she rides over the land
var lift := 1.0                     # 0 in the air .. 1 standing .. more in a dip
var mass := 0.0
var inertia := 0.0
var cargo := 0.0:                    # kg on top of her own
	set(v):
		cargo = v
		fit()
var care := {"power": 1.0, "top": 1.0, "brake": 1.0, "steer_pull": 0.0, "grip": [], "drag": [], "runs": true}      # what wear leaves her (VehicleCare.drive: steer_pull + = to her right; grip and drag = times her own, a wheel each)
var push := Vector2.ZERO
var twist := 0.0
var on_ground := 1.0
var wheels: Array[Wheel] = []
var _af := 0.0
var _al := 0.0
var _pv := 0.0
var _rv := 0.0
var _vy := 0.0


func _init(kind: Dictionary) -> void:
	k = kind
	fit()


func place(p: Vector2, h: float) -> void:
	at = p
	heading = h
	vel = Vector2.ZERO
	spin = 0.0
	steer = 0.0
	pitch = 0.0
	roll = 0.0
	_af = 0.0
	_al = 0.0
	_pv = 0.0
	_rv = 0.0
	y = NAN
	_vy = 0.0
	for w in wheels:
		w.om = 0.0
		w.dig = 0.0
		w.deep = 0.0
		w.firm = 0.0


## works out what its numbers mean: who carries how much, how hard she is to turn
func fit() -> void:
	var ax: Array = k["axles"]
	var n := ax.size()
	var sx := 0.0
	var sxx := 0.0
	for a in ax:
		sx += a
		sxx += a * a
	var d := n * sxx - sx * sx
	var mean := sx / n
	var far := 0.0
	for a in ax:
		far += (a - mean) * (a - mean) * 2.0
	var fresh := wheels.is_empty()
	var tr: float = k["track"]
	for i in n:
		for s in 2:
			var w: Wheel = Wheel.new() if fresh else wheels[i * 2 + s]
			var side := 1.0 if s == 0 else -1.0
			w.ax = ax[i]
			w.ly = side * tr
			w.share = (sxx - ax[i] * sx) / d / 2.0
			w.tx = (ax[i] - mean) / far
			w.ty = side * tr / (tr * tr * 2.0 * n)
			w.steers = k["turns"][i]
			w.drive = k["drive"][i] / 2.0
			w.brake = k["brake"][i] / 2.0
			w.hand = k["hand"][i]
			if fresh:
				wheels.append(w)
	mass = k["mass"] + cargo
	var sz: Vector2 = k["size"]
	inertia = mass * (sz.x * sz.x * 4.0 + sz.y * sz.y * 4.0) / 12.0 * 0.95


func fwd() -> float:
	return vel.x * cos(heading) - vel.y * sin(heading)


func left() -> float:
	return -vel.x * sin(heading) - vel.y * cos(heading)


func speed() -> float:
	return vel.length()


## a spot on her, along and to her left, in the world
func spot(a: float, l: float) -> Vector2:
	var c := cos(heading)
	var s := sin(heading)
	return Vector2(at.x + a * c - l * s, at.y - a * s - l * c)


## gas -1 .. 1 (- = backwards), brake and hand 0 .. 1, want = the angle asked of the front wheels
func step(dt: float, gas: float, brake: float, hand: float, want: float, ground: Callable, high := Callable()) -> void:
	var n := maxi(1, ceili(dt / SUB - 1e-6))
	var t := dt / n
	var wr: float = k["wr"]
	var lock: float = k["lock"]
	var quick: float = k["quick"]
	var cg: float = k["cg"]
	var stiff: float = k["stiff"]
	var tyre: float = k["tyre"]
	var bite: float = k["bite"]
	var wide: float = k["wide"]
	var Iw: float = k["wi"]
	var coast: float = k["coast"]
	var stop: float = k["stop"]
	var spring: float = k["spring"]
	var damp: float = k["damp"]
	var air: float = k["air"]
	var calm: float = k["calm"]
	var diff_e := exp(-t * float(k["diff"]))
	var centre_e := exp(-t * float(k["centre"]))
	var grips: Array = care["grip"]
	var drags: Array = care["drag"]
	want = clampf(want - float(care["steer_pull"]), -lock, lock)
	if not care["runs"]:
		gas = 0.0
	for w in wheels:
		var q := spot(w.ax, w.ly)
		w.g = ground.call(q.x, q.y)
	# the land's slope under her, and how high it is
	var hills := high.is_valid()
	var sx := 0.0
	var sz := 0.0
	var hy := 0.0
	if hills:
		var e: float = k["axles"][0]
		var tr: float = k["track"]
		var pa := spot(e, 0.0)
		var pb := spot(-e, 0.0)
		var pl := spot(0.0, tr)
		var pr := spot(0.0, -tr)
		var ya: float = high.call(pa.x, pa.y)
		var yb: float = high.call(pb.x, pb.y)
		sx = (ya - yb) / (2.0 * e)
		sz = (float(high.call(pl.x, pl.y)) - float(high.call(pr.x, pr.y))) / (2.0 * tr)
		hy = (ya + yb) * 0.5
	for s in n:
		steer += clampf(want - steer, -quick * t, quick * t)
		# riding over the land: light on a crest, heavy in a dip, off the ground when it drops away
		if hills:
			if is_nan(y):
				y = hy
			var rise := fwd() * sx + left() * sz
			var gy := hy + rise * t * (s + 1)
			lift = maxf(0.0, 1.0 + (-(y - gy) * spring * spring - (_vy - rise) * 2.0 * damp * spring) / G)
			_vy += (lift - 1.0) * G * t
			y += _vy * t
			if y < gy - 0.18:
				y = gy - 0.18
				_vy = maxf(_vy, rise)
		var ch := cos(heading)
		var sh := sin(heading)
		var vf := vel.x * ch - vel.y * sh
		var vl := -vel.x * sh - vel.y * ch
		var W := mass * G * lift * on_ground
		var om := 0.0
		var dr := 0.0
		for w in wheels:
			om += w.om * w.drive
			dr += w.drive
		om = absf(om / dr) * wr
		# the engine: strong from a standstill, then only as strong as its power; lifting off holds her back a little
		var top: float = (k["top"] if gas >= 0.0 else k["back"]) * float(care["top"])
		var pull := minf(k["force"], float(k["power"]) / maxf(om, 1.0)) * float(care["power"]) * clampf((top - om) / 1.5, 0.0, 1.0) * gas
		var idle := coast if absf(gas) < 0.05 else 0.0
		var Ff := 0.0
		var Fl := 0.0
		var Tq := 0.0
		for i in wheels.size():
			var w := wheels[i]
			var g := w.g
			var soft: float = g["soft"]
			var d := steer * w.steers
			var cd := cos(d)
			var sd := sin(d)
			var u0 := vf - spin * w.ly
			var l0 := vl + spin * w.ax
			var u := u0 * cd + l0 * sd
			var l := -u0 * sd + l0 * cd
			var Fz := maxf(0.0, W * w.share - mass * cg * (_af * w.tx + _al * w.ty * (stiff if w.ax > 0.0 else 2.0 - stiff)))
			w.load = Fz
			# sinking in: soft ground gives way under weight, quick wheels ride over it, spinning ones dig
			var v := absf(u)
			var spun := absf(w.om * wr - u)
			var press := Fz / (wide * wr * 0.5 * 1e5)
			var S := soft * (1.0 - w.firm)
			w.deep = clampf(w.deep + (S * minf(press, 1.5) * maxf(0.0, spun - 1.4) * 0.045 * exp(-v * 0.5) - v * 0.09 - (1.0 if S < 0.05 else 0.0)) * t, 0.0, 0.7)
			var sink := minf(0.6, S * pow(press, 0.7) * (0.22 + 0.34 / (1.0 + v * v / 16.0))) + w.deep * minf(1.0, S * 2.0)
			w.dig += (sink - w.dig) * (1.0 - exp(-t * 1.6) if sink > w.dig else 1.0 - exp(-(v * 0.55 + 0.02 + w.firm * 0.6) * t))
			if v > 0.05 and signf(u) != w.way:
				w.way = signf(u)
				if soft > 0.1:
					w.firm = minf(0.7, w.firm + 0.16)
			w.firm = maxf(0.0, w.firm - v * 0.05 * t)
			# the tyre: how it slips along and across, against how much slip it likes
			var D := maxf(v, 2.6)
			var give: float = g["give"]
			var hold: float = g["slide"]
			var px := 0.10 * give
			var py := 0.13 * give
			var D0 := maxf(D, absf(w.om) * wr * 0.5)
			var ax := (w.om * wr - u) / D0
			var ay := -l / D0
			var q := sqrt(ax * ax / (px * px) + ay * ay / (py * py)) + 1e-6
			var mu: float = float(g["grip"]) * tyre * (bite if w.steers > 0.0 else 1.0) * (float(grips[i]) if i < grips.size() else 1.0) * (1.0 - 0.25 * minf(1.0, w.dig))
			var m := mu * Fz * (q * (1.5 - 0.5 * q * q) if q < 1.0 else hold + (1.0 - hold) / (1.0 + (q - 1.0) * (q - 1.0) * 0.5))
			var b := clampf((q - 1.0) / 3.0, 0.0, 1.0)
			var r := sqrt(ax * ax + ay * ay) + 1e-6
			var Fx := m * lerpf(ax / px / q, ax / r, b)
			var Fy := m * lerpf(ay / py / q, ay / r, b)
			w.slip = ax
			w.slide = q
			w.skid = sqrt(spun * spun + l * l)
			# the wheel itself: the engine, the brakes, and the ground holding on to it
			var T := 0.0 if hand > 0.5 and w.hand > 0.0 else pull * wr * w.drive
			var F1 := absf(Fx / ax) / D0 * wr if absf(ax) > 1e-4 else mu * Fz * 1.5 / px / D0 * wr
			var bt := brake * stop * w.brake * float(care["brake"]) * wr + idle * float(k["mass"]) * wr * w.drive
			if brake > 0.0 and hand < 0.5 and absf(ax) > px * 1.6 and v > 3.0:
				bt *= 0.25                      # a locked wheel is let go again
			if hand > 0.5 and w.hand > 0.0:
				bt += mu * Fz * wr * 3.0 * hand
			var o1 := w.om + t * (T - Fx * wr) / (Iw + t * F1 * wr)
			var bd := t * bt / (Iw + t * F1 * wr * 0.15)
			w.om = 0.0 if absf(o1) <= bd else o1 - signf(o1) * bd
			w.rolled += w.om * wr * t
			# what the ground takes: rolling, and ploughing through what it has sunk into
			var sp := sqrt(u * u + l * l) + 1e-6
			var R := Fz * (float(g["roll"]) * (float(drags[i]) if i < drags.size() else 1.0) + float(g["cling"]) * w.dig * clampf(sp / 1.1, 0.25, 1.0) + float(g["thick"]) * sp * 0.1) * tanh(sp / 0.4) / sp
			var X := Fx - R * u
			var Y := Fy - R * l * 0.6
			var fx := X * cd - Y * sd
			var fy := X * sd + Y * cd
			Ff += fx
			Fl += fy
			Tq += w.ax * fy - w.ly * fx
		# wheels on one axle, and the axles among themselves, pull each other along
		if hand < 0.5:
			var all := 0.0
			var c2 := 0
			for i in range(0, wheels.size(), 2):
				var a := wheels[i]
				var b := wheels[i + 1]
				if a.drive > 0.0:
					var m := (a.om + b.om) * 0.5
					a.om = m + (a.om - m) * diff_e
					b.om = m + (b.om - m) * diff_e
					all += m * 2.0
					c2 += 2
			all /= c2
			for w in wheels:
				if w.drive > 0.0:
					w.om = all + (w.om - all) * centre_e
		var sp := vel.length()
		Ff -= air * vf * sp + W * sx
		Fl -= air * 2.0 * vl * sp + W * sz
		Tq -= spin * inertia * calm * minf(1.0, lift) * (0.2 if hand > 0.5 else 1.0)
		Ff += push.x * ch - push.y * sh
		Fl += -push.x * sh - push.y * ch
		Tq += twist
		var a1 := Ff / mass
		var a2 := Fl / mass
		var e1 := 1.0 - exp(-t * 12.0)
		_af += (a1 - _af) * e1
		_al += (a2 - _al) * e1
		vel += Vector2(a1 * ch - a2 * sh, -a1 * sh - a2 * ch) * t
		spin += Tq / inertia * t
		# at rest: nothing creeps
		if absf(gas) < 0.05 and sp < 0.25 and absf(spin) < 0.1 and sx * sx + sz * sz < 0.25 and on_ground >= 0.5:
			var e0 := exp(-t * 14.0)
			vel *= e0
			spin *= e0
		at += vel * t
		heading = wrapf(heading + spin * t, -PI, PI)
		# the body on its springs: squats, dives, leans out
		_pv += ((_af * float(k["squat"]) - pitch) * spring * spring - _pv * 2.0 * damp * spring) * t
		pitch += _pv * t
		_rv += ((_al * float(k["sway"]) - roll) * spring * spring - _rv * 2.0 * damp * spring) * t
		roll += _rv * t


## run into something at p, which pushes back along n: gives how hard (m/s), or 0 when she was leaving it anyway.
## heft = the other's own weight (kg), when it can be shoved
func knock(p: Vector2, n: Vector2, bounce := 0.25, rub := 0.35, heft := INF) -> float:
	var r := p - at
	var pv := Vector2(vel.x + spin * r.y, vel.y - spin * r.x)
	var vn := pv.dot(n)
	if vn >= 0.0:
		return 0.0
	var rn := n.x * r.y - n.y * r.x
	var other := 0.0 if is_inf(heft) else 1.0 / heft
	var j := -(1.0 + bounce) * vn / (1.0 / mass + other + rn * rn / inertia)
	var tn := Vector2(-n.y, n.x)
	var rt := tn.x * r.y - tn.y * r.x
	var jt := clampf(-pv.dot(tn) / (1.0 / mass + other + rt * rt / inertia), -rub * j, rub * j)
	vel += (n * j + tn * jt) / mass
	spin += (rn * j + rt * jt) / inertia
	return -vn
