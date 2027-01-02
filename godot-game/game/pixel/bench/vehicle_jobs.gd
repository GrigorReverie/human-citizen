class_name VehicleJobs
extends RefCounted
## What his hands do to a vehicle that gave up on the road (Grigor 2027-01-02: "vehicle breakdowns that will require
## minigames to fix them, such as changing tires and all sorts of other things that could break"). One job for each part
## of VehicleCare, for any vehicle: rules, helpers and the picture's measure are ShipJob's, so the same window shows them
## (HandsBench). `fit` = with the spare part; without one each job has a way that holds for now (a plug in the tyre, a cord
## for a belt). `paint` is the vehicle's own colour, `wheel` how many nuts hold a wheel.
## A new part = a class here and a line in make().

static func make(kind: String) -> ShipJob:
	match kind:
		"tyre": return Tyre.new()
		"radiator": return Radiator.new()
		"battery": return Battery.new()
		"belt": return Belt.new()
		"fuel": return FuelLine.new()
		"brakes": return Brakes.new()
		"spring": return Spring.new()
		"body": return Arch.new()
	return null


class VehicleJob extends ShipJob:
	const SAND := Color("a98e66")
	var paint := Color("d8d2c2")
	var right := false                 # the right side of her: the picture stays, the sky is the same
	var idle := 0.0                    # s without a touch: after a while the picture shows the way

	func slot_at() -> Vector2: return Vector2.ZERO
	func swaps() -> bool: return false

	func hint() -> bool: return idle > 2.5

	## outdoors: sky, far land, sand from y down
	func outside(y: float) -> void:
		for e in [[0, 22, "7f8fa0"], [22, 20, "97a0a6"], [42, 26, "b5ab98"]]:
			g.box(0, e[0], W, e[1], Color(e[2]))
		g.poly(PackedVector2Array([Vector2(0, 62), Vector2(30, 50), Vector2(64, 60), Vector2(110, 46), Vector2(W, 58), Vector2(W, y), Vector2(0, y)]), Color("93826b"))
		g.box(0, y, W, TOP - y, SAND)
		g.box(0, y, W, 2, Pix.tint(SAND, 0.18))
		for i in 30:
			g.box(i * 53 % W, y + 4 + i * 17 % int(maxf(TOP - y - 4, 1)), 3 + i % 3, 1, Pix.tint(SAND, -0.18 if i % 2 else 0.14))

	## her side above the wheel, with the arch
	func flank(cx: float, cy: float, r: float, seed := 4) -> void:
		g.plate(0, 0, W, cy - 8, paint, (1.0 - v) * 0.35, seed)
		g.box(0, cy - 10, W, 3, Pix.tint(paint, -0.35))
		g.disc(cx, cy, r + 7, Pix.tint(paint, -0.45))
		g.disc(cx, cy, r + 4, Color("17191b"))

	func tyre(x: float, y: float, r: float, a: float, c := Color("2b2d30")) -> void:
		g.disc(x, y, r, Pix.tint(c, -0.45))
		for i in 20:
			var d := Vector2.from_angle(a + i * TAU / 20.0)
			var s := Vector2(-d.y, d.x)
			var o := Vector2(x + 0.5, y + 0.5)
			var k := Pix.tint(c, 0.14 if d.y < -0.2 else 0.0)
			g.poly(PackedVector2Array([o + d * (r - 7) - s * 3.0, o + d * (r + 1.5) - s * 2.4, o + d * (r + 1.5) + s * 2.4, o + d * (r - 7) + s * 3.0]), k)
		g.disc(x, y, r - 5, c)
		g.ring(x, y, r - 6, 1, Pix.tint(c, 0.16))
		g.ring(x, y, r - 12, 1, Pix.tint(c, -0.4))

	func rim(x: float, y: float, r: float, a: float) -> void:
		g.disc(x, y, r + 1, Color("1a1c1e"))
		g.disc(x, y, r, Color("767d83"))
		g.ring(x, y, r, 2, Color("a5abb0"))
		g.disc(x, y, r - 4, Color("59616a"))
		for i in 5:
			var d := Vector2.from_angle(a + (i + 0.5) * TAU / 5.0) * (r - 6.5)
			g.disc(x + d.x, y + d.y, 2.6, Color("23282c"))

	## the wrench on a nut, its handle towards the finger
	func wrench(at: Vector2, a: float, n := 34.0) -> void:
		var d := Vector2.from_angle(a)
		g.line(at.x + 1, at.y + 2, at.x + d.x * n + 1, at.y + d.y * n + 2, INK, 7)
		g.line(at.x, at.y, at.x + d.x * n, at.y + d.y * n, Color("8d949a"), 5)
		g.line(at.x + d.x * n * 0.55, at.y + d.y * n * 0.55, at.x + d.x * n, at.y + d.y * n, AMBER, 6)
		g.ring(at.x, at.y, 6, 3, Color("b0b6bb"))

	func nut(at: Vector2, a: float, c := Color("c9ced2")) -> void:
		g.disc(at.x + 1, at.y + 1, 4, Color("17191b"))
		g.disc(at.x, at.y, 4, Pix.tint(c, -0.25))
		g.disc(at.x, at.y, 3, c)
		var d := Vector2.from_angle(a) * 2.0
		g.line(at.x - d.x, at.y - d.y, at.x + d.x, at.y + d.y, Color("3a4046"))

	## a bar of what he does, in the bench: now, and where it should be
	func gauge(y: float, now: float, lo: float, hi: float) -> void:
		g.box(12, y, 148, 12, INK)
		g.box(14 + 144 * lo, y + 2, 144 * (hi - lo), 8, KEEP)
		g.box(14, y + 4, 144 * clampf(now, 0.0, 1.0), 4, PALE)
		g.box(13 + 144 * clampf(now, 0.0, 1.0), y - 1, 3, 14, Color.WHITE)

	## the amber ring that says: take this
	func here(x: float, y: float, r: float, c := AMBER) -> void:
		g.ring(x, y, r, 1, Pix.fade(c, 0.6 + 0.35 * sin(t * 5.0)))

	func arrow(at: Vector2, d: Vector2, c: Color) -> void:
		var s := Vector2(-d.y, d.x)
		g.poly(PackedVector2Array([at + d * 7.0, at - d * 2.0 + s * 6.0, at - d * 2.0 - s * 6.0]), c)


# ------------------------------------------------------------------ a wheel change; without a spare: find the hole, plug it, pump
class Tyre extends VehicleJob:
	const C := Vector2(86, 58)
	const R := 42.0
	const DROP := 6.0                  # how far she sinks on a flat one
	const NR := 11.0
	const TURN := 1.7                  # rad of wrench for one nut
	const STAR := [0, 2, 4, 1, 3]
	const PUMP := Rect2(96, 116, 64, 84)
	var nuts := [0.0, 0.0, 0.0, 0.0, 0.0]     # 1 = loose
	var on := -1
	var from := Vector2.ZERO
	var hand_a := 0.0
	var run := 0.0
	var lift := 0.0                    # how far she is jacked up; clear at 0.7
	var stroke := 0.0                  # the pump handle, 0 up 1 down
	var low := false
	var held := false
	var off := 0                       # 0 the flat one on, 1 it is off, 2 the new one is on
	var at := Vector2.ZERO
	var tight := 0
	var hole := 0.0                    # angle on the tyre
	var wet := 0.0
	var found := false
	var nail := 0.0
	var plug := 0.0
	var air := 0.06
	var spot := Vector2.ZERO

	func bad() -> String: return "No air in it"
	func task() -> String: return "Loosen the five nuts while she stands" if fit else "Wet the tyre. Watch for bubbles"

	func begin() -> void:
		of = 4
		hole = randf_range(-2.9, -0.25)

	static func nut_at(i: int) -> Vector2:
		return C + Vector2.from_angle(-PI / 2.0 + i * TAU / 5.0) * NR

	func hole_at() -> Vector2:
		return C + Vector2.from_angle(hole) * (R - 5.0)

	func flat() -> float:              # 0 round .. 1 flat on the ground
		if not live:
			return clampf((0.75 - v) * 2.0, 0.0, 1.0)
		if fit:
			return 1.0 if off == 0 else 0.0
		return 1.0 - air

	func draw() -> void:
		var up := lift * 12.0 if live else 0.0
		var y := C.y + DROP * flat() - (up if off != 1 or not fit else up)
		outside(98)
		flank(C.x, C.y - up, R)
		# the jack beside the wheel
		if live and fit and step >= 1:
			var jy := 40.0 - up
			g.poly(PackedVector2Array([Vector2(18, 100), Vector2(42, 100), Vector2(36, 92), Vector2(24, 92)]), Color("8c3530"))
			g.pipe(30, jy + 14, 30, 94, 7, Color("b0b6bb"))
			g.pipe(30, 74, 30, 94, 11, Color("a8413a"))
			g.box(22, jy + 10, 17, 4, Color("767d83"))
		if off == 1 and live:
			g.disc(C.x, C.y - up, 18, Color("3a4046"))
			g.ring(C.x, C.y - up, 18, 3, Color("59616a"))
			g.disc(C.x, C.y - up, 7, Color("8d949a"))
			for i in 5:
				var q := nut_at(i) - Vector2(0, up)
				g.disc(q.x, q.y, 2, Color("c9ced2"))
			if not held:
				here(C.x, C.y - up, R, TEAL)
		else:
			_wheel(C.x, y, flat() > 0.5 and fit or not fit and live, flat())
		if flat() > 0.3 and not (live and fit and step > 0):          # it bulges where she stands on it
			for s in [-1, 1]:
				g.disc(C.x + s * 20, 94, 4 + 3 * flat(), Color("2e3033"))
				g.disc(C.x + s * 20, 92, 3 + 2 * flat(), Color("3a3c3f"))
			g.box(C.x - 20, 90, 41, 10, Color("2b2d30"))
		g.box(0, 99, W, TOP - 99, SAND)
		g.box(0, 99, W, 1, Pix.tint(SAND, 0.2))
		for i in 16:
			g.box(i * 53 % W, 102 + i * 7 % 9, 3 + i % 3, 1, Pix.tint(SAND, -0.18 if i % 2 else 0.14))
		if lift <= 0.1:
			g.box(C.x - 30, 99, 61, 2, Pix.tint(SAND, -0.35))
		if not live:
			return
		deck()
		if fit:
			_draw_change(up)
		else:
			_draw_plug()

	func _wheel(x: float, y: float, old: bool, f: float) -> void:
		tyre(x, y, R - f * 1.5, 0.1, Color("34322f") if old else Color("2b2d30"))
		rim(x, y, 21, 0.1)
		g.disc(x, y, 5, Color("8d949a"))
		for i in 5:
			if live and fit and off == 2 and i not in STAR.slice(0, tight) and on != i:
				nut(nut_at(i) + Vector2(x, y) - C, 0.3, Color("8d949a"))
			else:
				nut(nut_at(i) + Vector2(x, y) - C, nuts[i] * 3.0)

	func _draw_change(up: float) -> void:
		var o := Vector2(0, -up)
		match step:
			0:
				g.cable(50, 190, 126, 190, 0, Color("3a4046"))
				if on < 0:
					wrench(Vector2(60, 158), 0.0, 56)
				for i in 5:
					if nuts[i] < 1.0:
						var q := nut_at(i) + Vector2(0, DROP)
						if on < 0:
							here(q.x, q.y, 6)
				if on >= 0:
					wrench(nut_at(on) + Vector2(0, DROP), hand_a, 40)
					_turn_sign(nut_at(on), -1.0)
			1:
				g.box(20, 122, 10, 74, INK)
				g.box(21, 195 - 72 * 0.86, 8, 72 * 0.16, KEEP)
				g.box(23, 195 - 72 * lift, 4, 72 * lift, PALE)
				g.box(17, 195 - 72 * lift, 16, 2, Color.WHITE)
				g.rail(122, 128, 56)
				var hy := 132.0 + 48.0 * stroke
				g.line(70, 190, 122, hy, Color("8d949a"), 5)
				g.disc(70, 190, 6, Color("a8413a"))
				g.grip(122, hy, 42, 15, DOWN if held else AMBER)
				if not held:
					arrow(Vector2(152, 158), Vector2.UP if low else Vector2.DOWN, AMBER)
			2:
				if off == 0:
					if not held:
						arrow(Vector2(86, 150 + 4.0 * sin(t * 4.0)), Vector2.DOWN, AMBER)
						here(C.x, C.y - up, R)
					g.ring(86, 172, 20, 1, Pix.fade(TEAL, 0.5))
				elif held:
					_wheel(at.x, at.y - 10, false, 0.0)
				else:
					tyre(86, 160, R, 0.3)
					rim(86, 160, 21, 0.3)
					here(86, 160, R + 2)
			3:
				if on < 0:
					wrench(Vector2(60, 158), 0.0, 56)
					if hint() or tight == 0:
						var q: Vector2 = nut_at(STAR[tight]) + o
						here(q.x, q.y, 7, TEAL)
				else:
					wrench(nut_at(on) + o, hand_a, 40)
					_turn_sign(nut_at(on), 1.0)

	func _turn_sign(at0: Vector2, d: float) -> void:
		var a := hand_a + d * 0.5
		g.arc(at0.x, at0.y, 34, minf(a, a + d), maxf(a, a + d), Pix.fade(AMBER, 0.8), 2)
		var e := Vector2.from_angle(a + d)
		arrow(at0 + e * 34.0, Vector2(-e.y, e.x) * d, AMBER)

	func _draw_plug() -> void:
		var h := hole_at() + Vector2(0, DROP * flat())
		if step == 0 and wet > 0.1:
			for i in int(3 + wet * 8):
				g.ring(h.x + sin(t * 3.0 + i * 2.1) * 4.0, h.y + cos(t * 2.3 + i * 1.7) * 4.0 - 2, 1 + i % 3, 1, Color(0.9, 0.97, 1.0, 0.85))
		if step == 1:
			var d := Vector2.from_angle(hole)
			var q := h + d * nail * 22.0
			g.line(q.x - d.x * 4, q.y - d.y * 4, q.x + d.x * 7, q.y + d.y * 7, Color("c9ced2"), 2)
			g.disc(q.x + d.x * 8, q.y + d.y * 8, 3, AMBER)
			here(q.x + d.x * 8, q.y + d.y * 8, 9)
		elif step >= 2:
			g.disc(h.x, h.y, 3, Color("7a4a30") if step == 2 else Color("191a1c"))
		match step:
			0:
				g.plate(16, 128, 60, 62, Color("3a6ea0"), 0.0, 6)
				g.box(20, 132, 52, 20, Color("8fc3d6"))
				if on < 0:
					_sponge(Vector2(112, 160))
					here(112, 160, 18)
				else:
					_sponge(spot)
			1:
				g.box(20, 158, 132, 8, INK)
				g.box(20, 158, 132 * minf(nail, 1.0), 8, TEAL)
			2:
				gauge(122, plug, 0.66, 0.82)
				g.disc(86, 173, 26, INK)
				g.disc(86, 171, 26, DOWN if held else AMBER)
				g.box(83, 156 + plug * 10, 7, 22, DARK)
				g.box(76, 154 + plug * 10, 21, 5, DARK)
			3:
				g.dial(42, 158, 26, air, 0.72, 0.84)
				g.rail(122, 128, 56)
				var hy := 132.0 + 48.0 * stroke
				g.pipe(122, hy, 122, 196, 5, Color("b0b6bb"))
				g.pipe(122, 184, 122, 202, 17, Color("5d7d52"))
				g.grip(122, hy, 46, 15, DOWN if held else AMBER)
				if not held:
					arrow(Vector2(154, 158), Vector2.UP if low else Vector2.DOWN, AMBER)

	func _sponge(p: Vector2) -> void:
		g.box(p.x - 12, p.y - 7, 25, 16, INK)
		g.plate(p.x - 13, p.y - 9, 25, 16, Color("e0c050"), 0.0, 3)
		for i in 6:
			g.box(p.x - 9 + i * 7 % 19, p.y - 6 + i * 5 % 11, 2, 2, Color("b89a34"))

	func tick(dt: float) -> void:
		idle += dt
		if not fit:
			if step == 0 and on == 0:
				if spot.distance_to(hole_at() + Vector2(0, DROP * flat())) < 12.0:
					wet = minf(1.0, wet + dt * 1.6)
				elif spot.distance_to(C) < R + 8 and spot.distance_to(C) > 20:
					run += dt
					if run > 0.25:
						run = 0.0
						puff("drip", spot.x + randf_range(-6, 6), spot.y)
				if wet >= 1.0:
					on = -1
					step = 1
					good()
					say("There is the nail. Pull it straight out")
			elif step == 2 and held:
				plug += dt * (0.35 + plug * 0.5)
				if plug > 0.97:
					held = false
					plug = 0.2
					slip("Too deep. It went right through")

	func down(p: Vector2, _i := 0) -> void:
		idle = 0.0
		if fit:
			match step:
				0, 3:
					var o := Vector2(0, DROP) if step == 0 else Vector2(0, -lift * 12.0)
					var best := -1
					for i in 5:
						var free: bool = nuts[i] < 1.0 if step == 0 else nuts[i] > 0.0
						if free and (best < 0 or p.distance_to(nut_at(i) + o) < p.distance_to(nut_at(best) + o)):
							best = i
					if best < 0 or p.distance_to(C + o) > 34.0:
						return
					if step == 3 and best != STAR[tight]:
						slip("Crosswise, or the wheel sits crooked")
						return
					on = best
					from = p
					hand_a = (nut_at(on) - C).angle()
					clunk()
				1: held = p.y > TOP; from = p
				2:
					if off == 0 and p.distance_to(C - Vector2(0, lift * 12.0)) < R + 4 or off == 1 and p.y > TOP:
						held = true
						at = p
						from = p
						click()
		else:
			match step:
				0:
					on = 0
					spot = p
				1:
					held = p.distance_to(hole_at()) < 30.0
					from = p
				2: held = p.y > TOP
				3: held = p.y > TOP; from = p

	func move(p: Vector2) -> void:
		idle = 0.0
		if fit:
			match step:
				0, 3:
					if on < 0:
						return
					var q := nut_at(on) + (Vector2(0, DROP) if step == 0 else Vector2(0, -lift * 12.0))
					if p.distance_to(q) < 7.0:
						from = p
						return
					var d := turned(q, from, p)
					if from.distance_to(q) < 7.0 or absf(d) > 1.2:
						d = 0.0
					from = p
					var w := -1.0 if step == 0 else 1.0
					if d * w > 0.0:
						hand_a += d
						nuts[on] = clampf(nuts[on] + absf(d) / TURN * (1.0 if step == 0 else -1.0), 0.0, 1.0)
						run += absf(d)
						if run > 0.3:
							run = 0.0
							click()
					if step == 0 and nuts[on] >= 1.0:
						on = -1
						clunk()
						if nuts.min() >= 1.0:
							step = 1
							good()
							say("Pump the jack till the wheel hangs free")
					elif step == 3 and nuts[on] <= 0.0:
						on = -1
						tight += 1
						clunk()
						if tight == 5:
							step = 4
							good()
							win()
				1: _pump(p, func(): _jack())
				2: at = p
		else:
			match step:
				0: spot = p
				1:
					if held:
						var d := Vector2.from_angle(hole)
						var along := (p - from).dot(d)
						nail = clampf(along / 24.0, 0.0, 1.0)
						if absf((p - from).dot(Vector2(-d.y, d.x))) > 20.0 and nail < 0.9:
							held = false
							nail = 0.0
							slip("It broke off at the head. Straight, now")
						elif nail >= 1.0:
							held = false
							step = 2
							clunk()
							say("Hold to press the plug in. Stop in the green")
				3: _pump(p, func(): _blow())

	func _pump(p: Vector2, each: Callable) -> void:
		if not held:
			return
		stroke = clampf((p.y - 132.0) / 48.0, 0.0, 1.0)
		if not low and stroke > 0.9:
			low = true
			clunk()
			each.call()
		elif low and stroke < 0.15:
			low = false
			click()

	func _jack() -> void:
		lift = minf(1.0, lift + 0.15)
		if lift > 0.97:
			lift = 0.72
			slip("Too high. She rocks on the jack")

	func _blow() -> void:
		air += 0.115
		if air > 0.86:
			air = 0.62
			slip("Too much. Let some out again")

	func up() -> void:
		if fit:
			if step == 0 or step == 3:
				on = -1
			elif step == 1:
				held = false
				if lift >= 0.7:
					step = 2
					good()
					say("Pull the flat wheel off")
			elif step == 2 and held:
				held = false
				if off == 0 and at.y - from.y > 34.0:
					off = 1
					clunk()
					say("Now the spare onto the hub")
				elif off == 1 and (at - Vector2(0, 10)).distance_to(C - Vector2(0, lift * 12.0)) < 26.0:
					off = 2
					step = 3
					good()
					say("Tighten the nuts crosswise")
		else:
			if step == 0:
				on = -1
			elif step == 1:
				held = false
				nail = 0.0
			elif step == 2 and held:
				held = false
				if plug >= 0.66 and plug <= 0.82:
					step = 3
					good()
					say("Pump it up. The needle into the green")
				elif plug > 0.82:
					plug = 0.3
					slip("A little too deep")
			elif step == 3:
				held = false
				if air >= 0.72:
					step = 4
					win()


# ------------------------------------------------------------------ the radiator: steam out slowly, tape the hose, fill it
class Radiator extends VehicleJob:
	const CAP := Vector2(54, 24)
	const HOSE := Vector2(132, 62)
	var open := 0.0                    # how far the cap is turned, rad; out at 2.6
	var hot := 1.0
	var from := Vector2.INF
	var wraps := 0
	var side := 0
	var level := 0.12
	var flow := 0.0
	var held := false
	var hiss := 0.0
	var mark := 0.8

	func bad() -> String: return "Split hose"
	func task() -> String: return "Turn the cap a little. Let the steam out"

	func begin() -> void:
		of = 3
		mark = randf_range(0.68, 0.84)

	func draw() -> void:
		wall(Color("4b5257"), 31)
		g.plate(14, 34, 88, 72, Color("2c3135"), 0.0, 3, true)
		for x in range(18, 100, 4):
			g.box(x, 37, 2, 66, Color("5d666d") if x % 8 else Color("48515a"))
		for y in range(42, 102, 10):
			g.box(18, y, 82, 1, Color("20252a"))
		g.pipe(12, 32, 104, 32, 11, Color("8d949a"))
		# the glass that shows how full she is
		g.box(106, 36, 9, 68, INK)
		var l := level if live else clampf(v, 0.1, 0.9)
		g.box(108, 103 - 64 * l, 5, 64 * l, Color("3aa6c4"))
		if live and step == 2:
			g.box(104, 103 - 64 * (mark + 0.07), 13, 2, TEAL)
			g.box(104, 103 - 64 * (mark - 0.07), 13, 2, TEAL)
		# the hose with the split
		g.pipe(HOSE.x + 10, 8, HOSE.x + 10, 104, 17, Color("26292c"))
		g.collar(HOSE.x + 10, 14, 21, true)
		g.collar(HOSE.x + 10, 98, 21, true)
		var split := not live and v < 0.7 or live and wraps < 4
		if split:
			g.line(HOSE.x + 8, 52, HOSE.x + 13, 60, Color("0c0d0e"), 2)
			g.line(HOSE.x + 13, 60, HOSE.x + 7, 72, Color("0c0d0e"), 2)
			if randf() < 0.12 * (hot if live else 1.0) + 0.02:
				puff("steam", HOSE.x + 8, 62)
		for i in (wraps if live else 4 if fit else 0):
			g.plate(HOSE.x, 46 + i * 7, 21, 8, Color("b9bec2"), 0.0, i)
		# the cap
		g.disc(CAP.x, CAP.y + 2, 17, INK)
		if live and step == 2:
			g.disc(CAP.x, CAP.y, 12, Color("15181a"))
			g.ring(CAP.x, CAP.y, 14, 2, Color("8d949a"))
		else:
			g.disc(CAP.x, CAP.y, 16, Color("8d949a") if not live or step else AMBER)
			g.ring(CAP.x, CAP.y, 16, 2, Color("c9ced2"))
			var d := Vector2.from_angle(-0.4 - open)
			g.line(CAP.x - d.x * 13, CAP.y - d.y * 13, CAP.x + d.x * 13, CAP.y + d.y * 13, DARK if live and step == 0 else Color("59616a"), 6)
		if not live:
			if v < 0.4 and randf() < 0.1:
				puff("steam", CAP.x + randf_range(-9, 9), CAP.y - 8)
			return
		deck()
		match step:
			0:
				g.dial(50, 160, 30, hot, 0.0, 0.14)
				g.glow(50, 160, 34, RED, 0.12 * hot)
				g.box(98, 126, 62, 66, INK)
				g.arc(129, 168, 28, PI, TAU, Color("3a4046"), 6)
				g.arc(129, 168, 28, PI * 1.24, PI * 1.5, KEEP, 6)
				var a := PI + PI * clampf(open / 2.0, 0.0, 1.0)
				g.line(129, 168, 129 + cos(a) * 24, 168 + sin(a) * 24, Color.WHITE, 2)
			1:
				g.disc(40, 160, 24, INK)
				g.disc(40, 158, 24, Color("b9bec2"))
				g.disc(40, 158, 12, Color("59616a"))
				g.disc(40, 158, 9, Color("23282d"))
				var y := 50.0 + wraps * 7.0
				arrow(Vector2(HOSE.x + (30 if side <= 0 else -12), y), Vector2(1 if side <= 0 else -1, 0), AMBER)
				here(HOSE.x + 10, y, 14)
				for i in 4:
					g.box(84 + i * 18, 154, 13, 10, TEAL if i < wraps else Color("3a4249"))
			2:
				var tilt := flow * 0.9
				var o := Vector2(112, 166)
				var d := Vector2.from_angle(-PI / 2.0 - 0.5 - tilt)
				var s := Vector2(-d.y, d.x)
				var c := Color("3aa6c4") if fit else Color("9fb9c4")
				g.poly(PackedVector2Array([o - d * 24 - s * 13, o + d * 12 - s * 13, o + d * 12 + s * 13, o - d * 24 + s * 13]), c)
				g.poly(PackedVector2Array([o - d * 24 + s * 7, o + d * 12 + s * 7, o + d * 12 + s * 13, o - d * 24 + s * 13]), Pix.tint(c, -0.3))
				g.poly(PackedVector2Array([o + d * 12 - s * 6, o + d * 24 - s * 4, o + d * 24 + s * 4, o + d * 12 + s * 6]), AMBER)
				if flow > 0.15:
					g.cable(o.x + d.x * 24, o.y + d.y * 24, CAP.x, CAP.y, -20, c)
				here(o.x, o.y, 30)

	func tick(dt: float) -> void:
		if step == 0:
			if open > 0.35:
				hot = maxf(0.0, hot - dt * 0.42 * minf(open, 1.0))
				if randf() < 0.5 * hot:
					puff("steam", CAP.x + randf_range(-12, 12), CAP.y - 6)
				hiss += dt
				if hiss > 0.2 and hot > 0.1:
					hiss = 0.0
					click()
			if open > 1.05 and hot > 0.14:
				open = 0.0
				from = Vector2.INF
				hot = minf(1.0, hot + 0.25)
				slip("Hot! Not so far, let her hiss first")
			elif hot <= 0.14 and open >= 0.0 and says == "" and not held:
				held = true
				say("The pressure is gone. Take the cap off")
		elif step == 2:
			flow = move_toward(flow, 1.0 if held else 0.0, dt * (2.2 if held else 3.0))
			level += flow * dt * 0.28
			if level > 0.98:
				level = mark - 0.25
				held = false
				flow = 0.0
				slip("It runs over")
			elif not held and flow <= 0.0:
				if absf(level - mark) < 0.07:
					step = 3
					win()
				elif level > mark:
					level = mark - 0.2
					slip("Too full. Some has to come out again")

	func down(p: Vector2, _i := 0) -> void:
		if step == 2:
			held = p.y > TOP
		else:
			from = p

	func move(p: Vector2) -> void:
		if from == Vector2.INF:
			return
		if step == 0:
			if p.distance_to(CAP) > 5.0 and from.distance_to(CAP) > 5.0:
				var d := turned(CAP, from, p)
				if absf(d) < 1.2:
					open = clampf(open - d, 0.0, 3.0)
			from = p
			if open > 2.2 and hot <= 0.14:
				step = 1
				from = Vector2.INF
				held = false
				clunk()
				good()
				say("Wind the tape round the split, to and fro")
		elif step == 1:
			var want := 1 if side <= 0 else -1
			if absf(p.y - 62.0) < 34.0 and (p.x - HOSE.x - 10) * want > 11.0:
				side = want
				wraps += 1
				click()
				if wraps == 4:
					step = 2
					from = Vector2.INF
					good()
					say("Hold to pour. Stop between the marks")

	func up() -> void:
		from = Vector2.INF
		if step == 2:
			held = false


# ------------------------------------------------------------------ the battery: scrub the posts, red, black, crank
class Battery extends VehicleJob:
	const POST := [Vector2(52, 36), Vector2(120, 36)]
	const HOME := [Vector2(52, 164), Vector2(120, 164)]
	const WHEEL := Vector2(86, 158)
	var laid := false
	var crust := [1.0, 1.0]
	var on := [false, false]
	var drag := -1
	var at := Vector2.ZERO
	var from := Vector2.INF
	var spin := 0.0
	var a := 0.0
	var run := 0.0

	func bad() -> String: return "Dead battery"
	func task() -> String: return "Scrub both posts till they shine"
	func swaps() -> bool: return true
	func swap_says() -> String: return "Set the new battery in the tray"
	func lay_at() -> Vector2: return Vector2(86, 72)
	func lay_half() -> Vector2: return Vector2(58, 32)

	func draw_part(x: float, y: float, _old: bool) -> void:
		_case(x - 58, y - 32, true)

	func begin() -> void:
		of = 4

	func draw() -> void:
		wall(Color("474e54"), 12)
		g.plate(20, 24, 132, 84, Color("23282c"), 0.0, 5, true)
		if live and fit and not laid:
			g.box(28, 96, 116, 4, Color("59616a"))
			for p in POST:
				g.cable(p.x + (-40 if p.x < 86 else 44), 8, p.x, 20, 5, Color("3a4046"))
			return
		var fresh := live and fit or not live and v >= 0.7
		_case(28, 40, fresh)
		for i in 2:
			var p: Vector2 = POST[i]
			g.disc(p.x, p.y + 2, 11, INK)
			g.disc(p.x, p.y, 10, Color("a5abb0") if i else Color("c6803c"))
			g.disc(p.x - 2, p.y - 2, 5, Color("e2e6e8") if i else Color("e6a565"))
			if i == 0:
				g.box(p.x - 3, 52, 7, 2, PALE)
				g.box(p.x - 1, 50, 2, 7, PALE)
			else:
				g.box(p.x - 3, 52, 7, 2, PALE)
			var k: float = crust[i] if live else 1.0 - v
			for q in int(k * 22.0):
				var d := Vector2.from_angle(q * 2.4) * (3.0 + q % 9)
				g.disc(p.x + d.x, p.y + d.y, 1 + q % 3, Color("a9d0bf") if q % 2 else Color("d5e6dd"))
			if live and on[i]:
				_clamp(p, i)
		if not live:
			for i in 2:
				_clamp(POST[i], i)
			if v < 0.5 and randf() < 0.02:
				puff("spark", POST[0].x, POST[0].y)
			return
		deck()
		if step < 2:
			for i in 2:
				if crust[i] > 0.0 and drag < 0:
					here(POST[i].x, POST[i].y, 15)
			var b := at if drag >= 0 else Vector2(86, 160)
			g.box(b.x - 4, b.y - 2, 9, 34, AMBER)
			g.box(b.x - 9, b.y - 9, 19, 9, Color("767d83"))
			for x in range(-9, 10, 3):
				g.box(b.x + x, b.y - 15, 1, 7, Color("e0c050"))
		elif step == 2:
			for i in 2:
				if on[i]:
					continue
				var p: Vector2 = at if drag == i else HOME[i]
				g.cable(p.x, p.y + 8, 30 if i == 0 else 142, 204, 8, _col(i))
				_clamp(p, i)
				if drag < 0:
					here(p.x, p.y, 17)
				elif drag == i:
					here(POST[i].x, POST[i].y, 14, TEAL)
		else:
			g.box(20, 120, 8, 76, INK)
			g.box(22, 194 - 72 * spin, 4, 72 * spin, TEAL)
			g.box(17, 194 - 72 * 0.9, 14, 2, KEEP)
			g.ring(WHEEL.x, WHEEL.y, 32, 6, Color("59616a"))
			g.disc(WHEEL.x, WHEEL.y, 8, Color("8d949a"))
			var d := Vector2.from_angle(a) * 29.0
			g.line(WHEEL.x, WHEEL.y, WHEEL.x + d.x, WHEEL.y + d.y, Color("8d949a"), 5)
			g.disc(WHEEL.x + d.x, WHEEL.y + d.y + 1, 10, INK)
			g.disc(WHEEL.x + d.x, WHEEL.y + d.y, 10, AMBER)

	func _case(x: float, y: float, fresh: bool) -> void:
		var c := Color("3f5f8c") if fresh else Color("4b443d")
		g.plate(x, y, 116, 64, c, 0.0 if fresh else 0.6, 7)
		g.box(x, y, 116, 10, Pix.tint(c, -0.3))
		g.box(x + 22, y + 24, 72, 24, Color("dfe3e6") if fresh else Color("8f8672"))
		g.box(x + 28, y + 32, 60 if fresh else 14, 8, Color("3b9a8f") if fresh else Color("b8332b"))

	func _col(i: int) -> Color:
		return Color("b8332b") if i == 0 else Color("3a4046")

	func _clamp(p: Vector2, i: int) -> void:
		g.ring(p.x, p.y, 12, 4, Pix.tint(_col(i), 0.15))
		g.box(p.x - 5, p.y + 8, 11, 12, _col(i))
		g.box(p.x - 5, p.y + 8, 3, 12, Pix.tint(_col(i), 0.3))

	func tick(dt: float) -> void:
		if step == 3:
			spin = maxf(0.0, spin - dt * 0.12)
			if spin >= 0.9:
				step = 4
				snd("ui_confirm", 1.5)
				win()

	func down(p: Vector2, _i := 0) -> void:
		at = p
		from = p
		if step < 2:
			drag = 0
		elif step == 2:
			for i in 2:
				if not on[i] and p.distance_to(HOME[i]) < 30.0:
					drag = i
					click()

	func move(p: Vector2) -> void:
		if step < 2 and drag >= 0:
			for i in 2:
				if p.distance_to(POST[i]) < 20.0 and crust[i] > 0.0:
					crust[i] = maxf(0.0, crust[i] - minf(p.distance_to(from), 20.0) / 130.0)
					run += p.distance_to(from)
					if run > 14.0:
						run = 0.0
						click()
						puff("drip", p.x, p.y)
					if crust[i] <= 0.0:
						clunk()
			step = int(crust[0] <= 0.0) + int(crust[1] <= 0.0)
			if step == 2:
				drag = -1
				good()
				say("Red cable on first, then the black")
		elif step == 3 and from != Vector2.INF and p.distance_to(WHEEL) > 8.0:
			var d := turned(WHEEL, from, p)
			if absf(d) < 1.3:
				a += d
				spin = minf(1.0, spin + absf(d) * 0.045)
				run += absf(d)
				if run > 1.0:
					run = 0.0
					click()
		at = p
		from = p

	func up() -> void:
		if step == 2 and drag >= 0:
			var i := drag
			for k in 2:
				if at.distance_to(POST[k]) < 22.0:
					if k != i:
						puff("spark", POST[k].x, POST[k].y)
						slip("Wrong post")
					elif i == 1 and not on[0]:
						puff("spark", POST[k].x, POST[k].y)
						slip("Red first")
					else:
						on[i] = true
						clunk()
			if on[0] and on[1]:
				step = 3
				good()
				say("Turn the crank till she catches")
		drag = -1
		from = Vector2.INF


# ------------------------------------------------------------------ the belt: lay it round the wheels in order, then tension it
class Belt extends VehicleJob:
	const P := [Vector2(44, 82), Vector2(34, 28), Vector2(88, 52), Vector2(134, 26), Vector2(132, 84)]
	const R := [19.0, 12.0, 11.0, 14.0, 17.0]
	var way := [0, 1, 2, 3, 4]
	var n := 0                         # wheels it lies on
	var at := Vector2.INF
	var pull := 0.0
	var held := 0.0
	var on := false
	var spin := 0.0
	var wrong := -1

	func bad() -> String: return "Belt snapped"
	func task() -> String: return "Lay the belt over the wheels, 1 to 5" if fit else "No belt. Lay a cord over the wheels, 1 to 5"

	func begin() -> void:
		of = 2
		if randf() < 0.5:
			way = [0, 4, 3, 2, 1]

	func col() -> Color:
		return Color("35383c") if fit or not live else Color("b89a5a")

	func draw() -> void:
		wall(Color("545c63"), 9)
		g.plate(10, 8, 152, 98, Color("3a4249"), 0.0, 6, true)
		for i in 5:
			var p: Vector2 = P[i]
			var r: float = R[i]
			g.disc(p.x + 1, p.y + 2, r + 1, INK)
			g.disc(p.x, p.y, r, Color("8d949a"))
			g.ring(p.x, p.y, r, 2, Color("59616a"))
			g.disc(p.x, p.y, r - 4, Color("767d83"))
			for q in 3:
				var d := Vector2.from_angle(spin / r * 10.0 + q * TAU / 3.0) * (r - 6.0)
				g.line(p.x, p.y, p.x + d.x, p.y + d.y, Color("4c545c"), 2)
			g.disc(p.x, p.y, 3, Color("c9ced2"))
		if live:
			var c := col()
			for i in clampi(n - 1, 0, 4):
				_run(way[i], way[i + 1], c)
			if n == 6 or step >= 1:
				_run(way[4], way[0], c)
			elif n > 0 and at != Vector2.INF:
				var q: Vector2 = P[way[n - 1]]
				g.line(q.x, q.y, at.x, at.y, INK, 6)
				g.line(q.x, q.y, at.x, at.y, c, 4)
			if step == 0:
				for i in 5:
					_number(P[way[i]], i + 1, i < n)
				var w: Vector2 = P[way[n % 5]]
				here(w.x, w.y, R[way[n % 5]] + 4, AMBER if n == 0 else TEAL)
		elif v >= 0.5:
			for i in 5:
				_run(i, (i + 1) % 5, col())
		else:
			g.cable(44, 64, 70, 104, 9, col())
			g.cable(118, 92, 84, 104, 5, col())
		if not live:
			return
		deck()
		if step == 0:
			g.ring(86, 158, 26, 5, Pix.tint(col(), 0.1))
			g.ring(86, 158, 26, 1, Pix.tint(col(), 0.5))
		else:
			gauge(122, _tension(), 0.58, 0.72)
			g.box(20, 166, 132, 7, INK)
			g.box(20, 168, 132, 2, Color("2c3237"))
			g.grip(24 + 124 * pull, 169, 20, 34, DOWN if on else AMBER)

	func _tension() -> float:
		return clampf(pull * 0.9 + sin(t * 2.3) * 0.035 + sin(t * 5.1) * 0.015, 0.0, 1.0)

	func _run(i: int, k: int, c: Color) -> void:
		var d: Vector2 = (P[k] - P[i]).normalized()
		var s := Vector2(d.y, -d.x) * (1.0 if way[1] == 1 or not live else -1.0)
		var a: Vector2 = P[i] + s * R[i]
		var b: Vector2 = P[k] + s * R[k]
		var sag := (1.0 - pull) * 4.0 if live else 0.0
		g.cable(a.x, a.y + 1, b.x, b.y + 1, sag, INK)
		g.cable(a.x, a.y, b.x, b.y, sag, c)
		g.cable(a.x, a.y - 1, b.x, b.y - 1, sag, Pix.tint(c, 0.12))
		g.arc(P[i].x, P[i].y, R[i] + 1, 0, TAU, Pix.fade(c, 0.8), 3)

	func _number(p: Vector2, k: int, past: bool) -> void:
		g.disc(p.x, p.y, 7, KEEP if past else INK)
		for e in [[], [[0, -3, 1, 7], [-1, -2, 1, 1]], [[-2, -3, 4, 1], [1, -2, 1, 2], [-1, 0, 2, 1], [-2, 1, 1, 2], [-2, 3, 4, 1]], [[-2, -3, 4, 1], [1, -2, 1, 5], [-1, 0, 2, 1], [-2, 3, 4, 1]], [[-2, -3, 1, 4], [-2, 0, 4, 1], [1, -3, 1, 7]], [[-2, -3, 4, 1], [-2, -2, 1, 2], [-2, 0, 4, 1], [1, 1, 1, 2], [-2, 3, 4, 1]]][k]:
			g.box(p.x + e[0], p.y + e[1], e[2], e[3], PALE)

	func _over(p: Vector2) -> int:
		for i in 5:
			if p.distance_to(P[i]) < R[i] + 5.0:
				return i
		return -1

	func down(p: Vector2, _i := 0) -> void:
		if step == 0:
			at = p
			wrong = -1
			move(p)
		else:
			on = p.y > TOP
			move(p)

	func move(p: Vector2) -> void:
		if step == 0:
			if at == Vector2.INF:
				return
			at = p
			var i := _over(p)
			if i < 0 or i == wrong:
				return
			if i == way[n % 5]:
				n += 1
				clunk()
				if n == 6:
					step = 1
					at = Vector2.INF
					good()
					say("Pull it tight and hold it in the green")
			elif n > 0 and i != way[n - 1]:
				wrong = i
				slip("It has to go round in order")
		elif on:
			pull = clampf((p.x - 24.0) / 124.0, 0.0, 1.0)

	func tick(dt: float) -> void:
		if step != 1:
			return
		var q := _tension()
		spin += dt * q
		held = held + dt if q >= 0.58 and q <= 0.72 else 0.0
		if q > 0.9:
			pull = 0.3
			on = false
			slip("Too tight. That wears the bearings")
		if held > 1.0:
			step = 2
			win()

	func up() -> void:
		at = Vector2.INF
		on = false


# ------------------------------------------------------------------ the fuel line: where does it stop? clear it, prime it
class FuelLine extends VehicleJob:
	const J := [Vector2(20, 88), Vector2(20, 50), Vector2(52, 24), Vector2(92, 24), Vector2(92, 64), Vector2(62, 88)]
	const FUEL := Color("d79a3a")
	var clog := 2                      # the pipe between joint clog and clog + 1
	var seen := {}
	var poke := 0.0
	var last := 0.0
	var held := false
	var at := Vector2.ZERO
	var bulb := 1.0                    # how full
	var squeezed := 0
	var drop := -1
	var drip := 0.0

	func slot_at() -> Vector2: return Vector2(144, 60)
	func swaps() -> bool: return true
	func bad() -> String: return "Dirt in the line"
	func task() -> String: return "Tap the joints. Where does the fuel stop?"

	func begin() -> void:
		of = 3
		clog = randi_range(1, 4)

	func draw() -> void:
		wall(Color("505a55"), 14)
		for i in 5:
			_pipe(i, Color("a3884e") if not live or step or not (seen.has(i) and seen.has(i + 1)) else Color("c0a060"))
		g.cable(92, 64, 126, 60, 4, Color("3a4046"))
		g.plate(104, 84, 58, 22, Color("59616a"), 0.0, 3)
		for i in 6:
			var p: Vector2 = J[i]
			g.disc(p.x, p.y, 8, INK)
			g.disc(p.x, p.y, 7, Color("8d949a"))
			g.disc(p.x - 1, p.y - 1, 4, Color("b0b6bb"))
			if live and step == 0:
				if seen.has(i):
					g.disc(p.x, p.y, 4, FUEL if i <= clog else Color("23282c"))
				elif drop < 0:
					here(p.x, p.y, 10)
		if live and step == 1:
			var m := _mid(clog)
			here(m.x, m.y, 13)
		if not live:
			if v < 0.7 and randf() < 0.04:
				puff("drip", J[3].x, J[3].y + 6)
			return
		deck()
		match step:
			0:
				g.disc(40, 160, 9, FUEL)
				g.poly(PackedVector2Array([Vector2(32, 157), Vector2(40, 142), Vector2(49, 157)]), FUEL)
				g.disc(112, 160, 10, Color("3a4046"))
				g.ring(112, 160, 10, 2, Color("767d83"))
				g.line(104, 168, 120, 152, Color("767d83"), 2)
			1:
				g.pipe(8, 158, 164, 158, 31, Color("a3884e"))
				g.box(8, 148, 157, 21, Color("2b2118"))
				var k := 1.0 - poke
				for i in int(18 * k):
					g.disc(96 + i * 7 % 26, 151 + i * 11 % 17, 3, Color("5e4a34") if i % 2 else Color("47382a"))
				var x := clampf(at.x, 30, 128) if held else 46.0
				g.line(8, 158, x, 158, Color("c9ced2"), 2)
				for q in range(-3, 4):
					g.line(x + q * 3, 152, x + q * 3, 164, Color("8d949a"))
				g.grip(x - 24, 186, 34, 15, DOWN if held else AMBER)
				g.line(x - 24, 178, x - 24, 158, Color("8d949a"), 2)
			2:
				var r := 16.0 + 12.0 * bulb
				g.pipe(8, 158, 164, 158, 11, Color("a3884e"))
				g.disc(86, 160, r + 2, INK)
				g.disc(86, 158, r, AMBER if bulb >= 0.95 and not held else DOWN)
				g.disc(80, 150, r * 0.35, Pix.tint(AMBER, 0.35))
				for i in 5:
					g.box(42 + i * 19, 192, 13, 7, TEAL if i < squeezed else Color("3a4249"))

	func _mid(i: int) -> Vector2:
		return (J[i] + J[i + 1]) * 0.5

	func _pipe(i: int, c: Color) -> void:
		var a: Vector2 = J[i]
		var b: Vector2 = J[i + 1]
		g.line(a.x, a.y + 2, b.x, b.y + 2, INK, 10)
		g.line(a.x, a.y, b.x, b.y, Pix.tint(c, -0.25), 10)
		g.line(a.x, a.y - 1, b.x, b.y - 1, c, 7)
		g.line(a.x, a.y - 2, b.x, b.y - 2, Pix.tint(c, 0.3), 2)

	func down(p: Vector2, _i := 0) -> void:
		at = p
		if step == 0:
			var j := -1
			for i in 6:
				if p.distance_to(J[i]) < 15.0 and (j < 0 or p.distance_to(J[i]) < p.distance_to(J[j])):
					j = i
			if j >= 0 and not seen.has(j):
				seen[j] = true
				click()
				if j <= clog:
					for q in 4:
						puff("drip", J[j].x + randf_range(-4, 4), J[j].y + 6)
				if seen.has(clog) and seen.has(clog + 1):
					say("Wet here, dry there. Tap the pipe between")
			elif j < 0 and p.y < TOP:
				var best := 0
				for i in 5:
					if p.distance_to(_mid(i)) < p.distance_to(_mid(best)):
						best = i
				if p.distance_to(_mid(best)) < 18.0:
					if best == clog:
						step = 1
						good()
						say("Brush the dirt out, to and fro")
					elif seen.size() > 1:
						slip("Not that piece. Wet before, dry behind")
		elif step == 1:
			held = p.y > TOP
			last = p.x
		elif step == 2 and p.y > TOP and not held:
			held = true
			if bulb >= 0.95:
				squeezed += 1
				clunk()
				if squeezed == 5:
					step = 3
					win()
			else:
				slip("Let it fill first")

	func move(p: Vector2) -> void:
		if step != 1 or not held:
			return
		at = p
		if p.x > 70.0:
			poke = minf(1.0, poke + minf(absf(p.x - last), 20.0) / 420.0)
			drip += absf(p.x - last)
			if drip > 26.0:
				drip = 0.0
				click()
				puff("drip", p.x, 168)
		last = p.x
		if poke >= 1.0:
			held = false
			step = 2
			good()
			say("Squeeze the bulb. Let it fill in between")

	func tick(dt: float) -> void:
		if step == 2:
			bulb = move_toward(bulb, 0.0 if held else 1.0, dt * (6.0 if held else 1.5))

	func up() -> void:
		held = false


# ------------------------------------------------------------------ the brakes: pedal down, screw open, bubbles out, screw shut, pedal up
class Brakes extends VehicleJob:
	const PEDAL := Vector2(46, 158)
	const SCREW := Vector2(126, 158)
	var foot := -1                     # the finger on the pedal
	var key := -1                      # the finger on the screw
	var pedal := 0.0
	var screw := 0.0
	var air := 1.0
	var gave := false
	var wash := 0.0

	func slot_at() -> Vector2: return Vector2(144, 46)
	func swaps() -> bool: return true
	func bad() -> String: return "Air in the line"
	func two_hands() -> bool: return true
	func task() -> String: return "Hold the pedal, then hold the screw open"

	func begin() -> void:
		of = 4

	func draw() -> void:
		wall(Color("4d545b"), 21)
		# the disc and its calliper
		g.disc(48, 58, 42, INK)
		g.disc(48, 56, 42, Color("8d949a"))
		g.ring(48, 56, 42, 2, Color("b0b6bb"))
		for i in 12:
			var d := Vector2.from_angle(i * TAU / 12.0 + 0.2) * 33.0
			g.disc(48 + d.x, 56 + d.y, 2, Color("2c3136"))
		g.disc(48, 56, 20, Color("59616a"))
		for i in 5:
			g.bolt(48 + cos(i * TAU / 5.0) * 12, 56 + sin(i * TAU / 5.0) * 12, i)
		g.plate(70, 30, 30, 52, Color("a8413a"), (1.0 - v) * 0.6, 3)
		g.bolt(78, 38)
		g.bolt(78, 74)
		# the glass hose: what comes out of her
		g.pipe(100, 88, 166, 88, 11, Color("2b3238"))
		g.box(100, 85, 67, 7, Color("c9b36a") if not live else Color("d9c27a"))
		g.disc(100, 88, 7, Color("8d949a"))
		var n := int(ceil((air if live else 1.0 - v) * 8.0))
		for i in n:
			var x := 106.0 + fposmod(i * 23.0 + wash * 60.0, 58.0)
			g.disc(x, 88 - i % 3 + 1, 2 + i % 2, Color(1, 1, 1, 0.75))
		if not live:
			return
		deck()
		var py := PEDAL.y + pedal * 16.0
		g.line(46, 116, 46, py, Color("767d83"), 6)
		g.box(18, py - 15, 57, 36, INK)
		g.plate(18, py - 18, 57, 34, DOWN if foot >= 0 else AMBER, 0.0, 2)
		for i in 4:
			g.box(26, py - 12 + i * 7, 41, 3, DARK)
		g.box(4, 124, 6, 72, INK)
		g.box(5, 125, 4, 70 * pedal, TEAL if pedal < 0.8 else RED)
		var ready := pedal > 0.25 and not gave
		g.disc(SCREW.x, SCREW.y + 2, 27, INK)
		g.disc(SCREW.x, SCREW.y, 27, DOWN if key >= 0 else AMBER if ready or screw > 0.0 else Color("59616a"))
		var a := -0.5 - screw * 1.5
		g.line(SCREW.x - cos(a) * 15, SCREW.y - sin(a) * 15, SCREW.x + cos(a) * 15, SCREW.y + sin(a) * 15, DARK, 6)
		if ready and key < 0 and air > 0.0:
			here(SCREW.x, SCREW.y, 31, TEAL)
		elif foot < 0 and pedal <= 0.0:
			here(PEDAL.x, PEDAL.y, 32, TEAL)

	func tick(dt: float) -> void:
		screw = move_toward(screw, 1.0 if key >= 0 else 0.0, dt * 6.0)
		var open := screw > 0.5
		if foot >= 0:
			pedal = minf(1.0, pedal + dt * (0.52 if open else 4.0)) if open or pedal < 0.3 else pedal
		else:
			pedal = maxf(0.0, pedal - dt * (0.75 if open else 2.0))
		if open and pedal > 0.0:
			if foot >= 0:
				wash += dt
				air = maxf(0.0, air - dt * 0.19)
				gave = true
				if randf() < 0.2:
					puff("drip", 166, 92)
		if open and (pedal >= 1.0 or foot < 0 and pedal <= 0.2):
			key = -1
			screw = 0.0
			air = minf(1.0, air + 0.18)
			slip("Shut the screw first, or she sucks air")
		if gave and pedal <= 0.0 and not open:
			gave = false
		step = clampi(int((1.0 - air) * 4.01), 0, 4)
		if air <= 0.0 and not open:
			win()

	func down(p: Vector2, i := 0) -> void:
		if p.y < TOP:
			return
		if p.x < 86:
			foot = i
			click()
		elif pedal > 0.2:
			key = i
			click()
		else:
			say("The pedal first")

	func let_go(i: int) -> void:
		if i == foot:
			foot = -1
		if i == key:
			key = -1

	func up() -> void:
		foot = -1
		key = -1


# ------------------------------------------------------------------ the spring: lever the axle in line, pin it, both nuts evenly
class Spring extends VehicleJob:
	const EYE := Vector2(64, 76)
	var bar := 0.0
	var on := false
	var pin := 0.0
	var at := Vector2.ZERO
	var nuts := [0.0, 0.0]
	var k := -1
	var from := Vector2.ZERO
	var hot := false
	var run := 0.0
	var want := 0.6

	func slot_at() -> Vector2: return Vector2(146, 36)
	func swaps() -> bool: return true
	func bad() -> String: return "Broken leaf"
	func task() -> String: return "Lever the axle up till the holes line up"

	func begin() -> void:
		of = 3
		want = randf_range(0.5, 0.75)

	static func nut_at(i: int) -> Vector2:
		return Vector2(40 + i * 48, 146)

	func off() -> float:               # how far the axle's hole is from the spring's, px
		if not live:
			return 0.0 if v >= 0.7 else 9.0
		return 0.0 if step > 0 else (want - bar) * 34.0 + sin(t * 2.0) * 1.2

	func draw() -> void:
		wall(Color("3f464c"), 8)
		g.plate(0, 0, W, 22, Color("59616a"), 0.2, 5)
		for i in 4:                    # the leaves
			var w := 58.0 - i * 11.0
			var pts := PackedVector2Array()
			var back := PackedVector2Array()
			for q in 9:
				var x := lerpf(-w, w, q / 8.0)
				var y := 34.0 + 22.0 * (1.0 - x * x / 3364.0) + i * 6.0
				pts.append(Vector2(EYE.x + x, y))
				back.insert(0, Vector2(EYE.x + x, y + 5))
			pts.append_array(back)
			g.poly(pts, Color("767d83") if i % 2 else Color("8d949a"))
		if not live and v < 0.7:
			g.line(28, 48, 34, 62, Color("0c0d0e"), 3)
		g.plate(EYE.x - 13, 54, 27, 28, Color("4c545c"), 0.0, 3)
		g.disc(EYE.x, EYE.y - 6, 6, Color("0c0d0e"))
		g.ring(EYE.x, EYE.y - 6, 7, 1, TEAL if live and step == 0 else Color("8d949a"))
		var y := 92.0 + off()
		g.pipe(0, y + 4, W, y + 4, 19, Color("6a7279"))
		g.plate(EYE.x - 9, y - 22 - 4, 19, 20, Color("a8542f"), 0.0, 5)
		g.disc(EYE.x, y - 16, 5, Color("0c0d0e"))
		if live and step >= 1:
			var px := lerpf(EYE.x + 48.0, EYE.x, clampf(pin, 0.0, 1.0)) if step == 1 else EYE.x
			g.pipe(px - 8, EYE.y - 6, px + 8, EYE.y - 6, 7, AMBER if step == 1 else Color("c9ced2"))
			g.disc(px + 9, EYE.y - 6, 5, Color("c9ced2") if step > 1 else AMBER)
			if step == 1:
				here(px + 9, EYE.y - 6, 11)
				arrow(Vector2(px - 18, EYE.y - 6), Vector2.LEFT, TEAL)
		if not live:
			return
		deck()
		if step == 0:
			g.rail(140, 126, 64)
			g.line(20, 176, 140, 188 - 60 * bar, INK, 9)
			g.line(20, 174, 140, 186 - 60 * bar, Color("8d949a"), 7)
			g.poly(PackedVector2Array([Vector2(40, 196), Vector2(52, 174), Vector2(64, 196)]), Color("59616a"))
			g.grip(140, 188 - 60 * bar, 40, 16, DOWN if on else AMBER)
		elif step == 2:
			g.plate(14, 124, 100, 44, Color("4c545c"), 0.0, 9)
			for i in 2:
				var q := nut_at(i)
				if k != i and nuts[i] < 1.0:
					here(q.x, q.y, 11)
				g.disc(q.x, q.y, 8, INK)
				nut(q, nuts[i] * 9.0)
				g.box(q.x - 18, 174, 37, 7, INK)
				g.box(q.x - 17, 175, 35 * nuts[i], 5, TEAL)
			if k >= 0:
				wrench(nut_at(k), (at - nut_at(k)).angle(), 32)
			var d: float = clampf((nuts[1] - nuts[0]) / 0.4, -1.0, 1.0)
			g.box(124, 142, 40, 9, INK)
			g.box(126, 144, 36, 5, Color("8fb35a"))
			g.disc(144 + d * 14, 146, 3, Color("eaf7c8"))

	func down(p: Vector2, _i := 0) -> void:
		at = p
		from = p
		if step == 0:
			on = p.y > TOP
			move(p)
		elif step == 1:
			on = p.distance_to(Vector2(lerpf(EYE.x + 57, EYE.x + 9, pin), EYE.y - 6)) < 30.0
		elif step == 2:
			k = 0 if p.distance_to(nut_at(0)) < p.distance_to(nut_at(1)) else 1
			if nuts[k] >= 1.0:
				k = 1 - k
			click()

	func move(p: Vector2) -> void:
		if step == 0 and on:
			bar = clampf((188.0 - p.y) / 60.0, 0.0, 1.0)
		elif step == 1 and on:
			pin = clampf(pin + (from.x - p.x) / 44.0, 0.0, 1.0)
			from = p
			if pin >= 1.0:
				step = 2
				on = false
				k = -1
				clunk()
				good()
				say("Tighten both nuts, turn about")
		elif step == 2 and k >= 0:
			var q := nut_at(k)
			if p.distance_to(q) > 7.0 and from.distance_to(q) > 7.0:
				var d := turned(q, from, p)
				if d > 0.0 and d < 1.2:
					nuts[k] = minf(1.0, nuts[k] + d / 9.0)
					run += d
					if run > 0.5:
						run = 0.0
						click()
			at = p
			from = p
			var gap := absf(nuts[0] - nuts[1])
			if gap > 0.4 and not hot:
				hot = true
				slip("One side only. It pulls crooked")
			elif gap < 0.25:
				hot = false
			if minf(nuts[0], nuts[1]) >= 1.0:
				step = 3
				win()

	func tick(dt: float) -> void:
		if step == 0:
			idle = idle + dt if absf(off()) < 2.6 and on else 0.0
			if idle > 0.55:
				step = 1
				on = false
				clunk()
				good()
				say("In line. Push the pin through")

	func up() -> void:
		on = false
		k = -1


# ------------------------------------------------------------------ the arch: pull the metal off the tyre, it springs back; then hammer
class Arch extends VehicleJob:
	const C := Vector2(86, 112)
	const R := 62.0
	const A := [-2.45, -1.57, -0.7]
	var out := [0.0, 0.0, 0.0]         # -1 on the tyre .. 0 right
	var on := -1
	var pull := 0.0
	var from := Vector2.ZERO
	var laid := false
	var ridge: Array = []
	var beat := 0.0
	var hit := 0.0

	func bad() -> String: return "It rubs on the tyre"
	func task() -> String: return "Pull the metal past the line. It springs back"
	func swaps() -> bool: return true
	func swap_says() -> String: return "Lay the new plate over the tear"
	func lay_at() -> Vector2: return Vector2(86, 31)
	func lay_half() -> Vector2: return Vector2(28, 13)

	func draw_part(x: float, y: float, _old: bool) -> void:
		g.plate(x - 28, y - 13, 56, 26, Pix.tint(paint, -0.12), 0.0, 3)
		for e in [-24, 0, 23]:
			g.bolt(x + e, y - 8)
			g.bolt(x + e, y + 8)

	func begin() -> void:
		of = 5
		out = [-randf_range(0.6, 0.8), -1.0, -randf_range(0.5, 0.75)]
		ridge = [0.0, 0.0]

	func bow(a: float) -> float:       # how far the edge is off its line at an angle, px
		if not live:
			return -12.0 * (1.0 - v) * exp(-pow((a + 1.57) / 0.5, 2.0))
		var s := 0.0
		for i in 3:
			var o: float = out[i] + (pull if on == i else 0.0)
			s += o * 13.0 * exp(-pow((a - A[i]) / 0.34, 2.0))
		return s

	func draw() -> void:
		g.plate(0, 0, W, TOP, paint, (1.0 - v) * 0.4, 7)
		g.box(0, 14, W, 1, Pix.tint(paint, -0.3))
		g.box(0, 15, W, 1, Pix.tint(paint, 0.3))
		for x in [12, 160]:
			g.bolt(x, 8)
			g.bolt(x, 24)
		if laid or not live and fit:
			g.plate(58, 18, 56, 26, Pix.tint(paint, -0.12), 0.0, 3)
			for x in [62, 86, 109]:
				g.bolt(x, 23)
				g.bolt(x, 39)
		elif live or v < 0.7:
			g.line(74, 26, 82, 34, Color("17191b"), 2)
			g.line(82, 34, 79, 42, Color("17191b"), 2)
		var hole := PackedVector2Array()
		var lip := PackedVector2Array()
		for i in 25:
			var a := -PI + i * PI / 24.0
			var d := Vector2.from_angle(a)
			hole.append(C + d * (R + bow(a)))
			lip.append(C + d * (R + bow(a) + 1.0))
		g.poly(hole, Color("121416"))
		tyre(C.x, C.y + 4, 46, 0.1)
		rim(C.x, C.y + 4, 24, 0.1)
		g.ci.draw_polyline(lip, Pix.tint(paint, -0.4), 5.0)
		g.ci.draw_polyline(lip, Pix.tint(paint, 0.35), 2.0)
		if not live:
			return
		if step < 3:
			g.arc(C.x, C.y, R + 1, -PI, 0, Pix.fade(TEAL, 0.7), 1)
			for i in 3:
				if absf(out[i]) > 0.12:
					var d := Vector2.from_angle(A[i])
					var p: Vector2 = C + d * (R + bow(A[i]) - 1.0)
					g.line(p.x, p.y, p.x + d.x * 7, p.y + d.y * 7, Color("8d949a"), 3)
					g.disc(p.x + d.x * 11, p.y + d.y * 11, 6, INK)
					g.disc(p.x + d.x * 11, p.y + d.y * 11, 5, DOWN if on == i else AMBER)
					if on < 0:
						here(p.x + d.x * 11, p.y + d.y * 11, 9)
		else:
			for i in 2:
				if ridge[i] < 1.0:
					var p := _bump(i)
					g.disc(p.x, p.y, 8 - ridge[i] * 5, Pix.tint(paint, 0.3))
					g.disc(p.x + 1, p.y + 2, 6 - ridge[i] * 4, Pix.tint(paint, -0.25))
		deck()
		if step < 3:
			gauge(140, clampf(0.5 + (out[on] + pull) * 0.5 if on >= 0 else 0.0, 0.0, 1.0), 0.62, 0.8)
		else:
			g.ring(86, 158, 24, 2, TEAL)
			g.ring(86, 158, 24 + 20 * (1.0 - _ring()), 2, AMBER)
			g.disc(86, 160, 17, INK)
			g.disc(86, 158, 17, DOWN if hit > 0.0 else AMBER)
			g.box(76, 150, 20, 8, DARK)
			g.box(84, 156, 5, 13, DARK)

	func _bump(i: int) -> Vector2:
		return Vector2(38 + i * 96, 34)

	func _ring() -> float:             # 1 = the ring lies on the line
		return 1.0 - absf(1.0 - fposmod(beat, 2.0))

	func down(p: Vector2, _i := 0) -> void:
		from = p
		if step < 3:
			on = -1
			for i in 3:
				var d := Vector2.from_angle(A[i])
				if absf(out[i]) > 0.12 and p.distance_to(C + d * (R + bow(A[i]) + 10.0)) < 20.0:
					on = i
					click()
		elif p.y > TOP:
			hit = 0.15
			var i := step - 3
			if _ring() > 0.72:
				ridge[i] += 0.34
				clunk()
				puff("spark", _bump(i).x, _bump(i).y)
				beat = 0.0
				if ridge[i] >= 1.0:
					step += 1
					good()
					if step == 5:
						win()
			else:
				slip("Wait for the ring, then strike")

	func move(p: Vector2) -> void:
		if on >= 0:
			pull = clampf((p - from).dot(Vector2.from_angle(A[on])) / 20.0, 0.0, 1.8)

	func tick(dt: float) -> void:
		beat += dt * 1.1
		hit = maxf(0.0, hit - dt)

	func up() -> void:
		if on < 0:
			return
		var e: float = out[on] + pull        # where he let go: 0.24 .. 0.6 past the line, and it lies right
		if e > 0.62:
			out[on] = -0.45
			slip("Too far. It buckled")
		elif e >= 0.22:
			out[on] = 0.0
			step += 1
			clunk()
			good()
			if step == 3:
				say("Strike when the rings meet")
		else:
			out[on] = clampf(e - 0.4, -1.0, -0.2)
			click()
			if e > -0.3:
				say("It springs back. A little past the line")
		pull = 0.0
		on = -1
