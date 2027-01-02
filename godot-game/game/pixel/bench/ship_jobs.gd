class_name ShipJobs
extends RefCounted
## The ten systems' machines and what his hands do to each (rules and helpers: ShipJob). Tried first as a tappable
## mock-up (2027-01-01, Grigor: "Not bad was for the repair yes"). A new ship uses these through its systems' ids; a
## system can name another one with "bench" in ShipKind.systems. A new machine = a class here and a line in KINDS.

static func make(kind: String) -> ShipJob:
	match kind:
		"coils": return PowerPlant.new()
		"battery": return Batteries.new()
		"filter": return LifeSupport.new()
		"computer": return FlightComputer.new()
		"cooler": return Cooler.new()
		"engines": return PodDrives.new()
		"airlock": return RampMotor.new()
		"tank": return FuelTanks.new()
		"gear": return LandingLegs.new()
		"hull": return HullPlate.new()
	return null


# ------------------------------------------------------------------ power: three lines that pull on each other
class PowerPlant extends ShipJob:
	const WANT := [0.62, 0.78, 0.5]
	const OK := 0.07
	var s := [0.0, 0.0, 0.0]
	var k := -1
	var hot := false
	var held := 0.0

	func bad() -> String: return "Burnt coil"
	func task() -> String: return "Bring all three lines into the green"

	func level(i: int) -> float:
		return clampf(s[i] * 1.1 - 0.28 * (s[(i + 1) % 3] * 0.6 + s[(i + 2) % 3] * 0.4) + sin(t * 1.3 + i * 2) * 0.012, 0.0, 1.0)

	func draw() -> void:
		wall(Color("59636b"), 2)
		for i in 3:
			var x := 24 + i * 36
			var l: float = level(i) if live else [v * 0.9, v * 0.55 + 0.06 * sin(t * 9.0) if v < 0.7 else v * 0.95, v * 0.8][i]
			var ok := live and absf(l - WANT[i]) < OK
			g.plate(x - 12, 8, 25, 92, Color("3a4249"), 0.0, i + 3)
			g.box(x - 8, 15, 17, 76, Color("0d1013"))
			var h := 72.0 * l
			var c: Color = RED if l > 0.92 and live else TEAL if ok or not live and v >= 0.7 else AMBER
			g.glow(x, 89 - h / 2, 14, c, 0.16)
			for y in range(0, int(h), 3):
				g.box(x - 7 + (y / 3) % 2, 88 - y, 14, 2, Color("fff3cf") if y > h - 6 else c)
			if live:
				var y: float = 88.0 - 72.0 * WANT[i]
				g.box(x - 11, y - 6, 3, 13, KEEP)
				g.box(x + 9, y - 6, 3, 13, KEEP)
			g.box(x - 8, 15, 2, 76, Color(1, 1, 1, 0.09))
			g.bolt(x, 11, i)
			g.cable(x, 100, x, 112, 0, Color("a8542f"))
		g.cable(110, 24, 126, 48, 8, Color("a8542f"))
		g.cable(110, 90, 126, 70, 6, Color("3a6ea0"))
		if live:
			deck()
			for i in 3:
				g.rail(24 + i * 36, 124, 64)
				g.grip(24 + i * 36, 188 - 64.0 * s[i], 26, 13)

	func tick(dt: float) -> void:
		var n := 0
		var top := 0.0
		for i in 3:
			var l := level(i)
			top = maxf(top, l)
			if absf(l - WANT[i]) < OK:
				n += 1
		if top > 0.93 and not hot:
			hot = true
			slip("Too much power")
			puff("spark", 148, 40)
		elif top < 0.9:
			hot = false
		if n > step:
			click()
		step = n
		held = held + dt if n == 3 else 0.0
		if held > 0.7:
			win()

	func down(p: Vector2, _i := 0) -> void:
		if p.y < TOP - 4:
			return
		k = clampi(int(roundf((p.x - 24) / 36.0)), 0, 2)
		move(p)

	func move(p: Vector2) -> void:
		if k >= 0:
			s[k] = clampf((188.0 - p.y) / 64.0, 0.0, 1.0)

	func up() -> void:
		k = -1


# ------------------------------------------------------------------ batteries: find the two dead cells
class Batteries extends ShipJob:
	const NEW := 99
	var c: Array = []
	var sel := -1
	var drag := -1
	var at := Vector2.ZERO
	var needle := 0.0

	func slot_at() -> Vector2: return Vector2.ZERO
	func bad() -> String: return "Dead cells"
	func task() -> String: return "Tap the cells to find the two dead ones"

	func begin() -> void:
		of = 2
		var n := range(8)
		n.shuffle()
		for i in 8:
			var dead: bool = i in [n[0], n[1]]
			c.append({"v": randf_range(0.12, 0.24) if dead else randf_range(0.72, 0.9), "dead": dead, "seen": not live and dead and v < 0.7, "out": false, "new": false})

	static func pos(i: int) -> Vector2:
		return Vector2(30 + i % 4 * 37, 32 + (i >> 2) * 52)

	func draw() -> void:
		wall(Color("4c565e"), 5)
		for i in 8:
			var p := pos(i)
			var e: Dictionary = c[i]
			g.plate(p.x - 15, p.y - 22, 31, 42, Color("20252a"), 0.0, i, true)
			if drag != i and (not e["out"] or e["new"]):
				g.part("battery", p.x, p.y + 2, e["seen"] and e["dead"] and not e["new"])
			elif e["out"]:
				g.box(p.x - 7, p.y - 10, 3, 3, Color("c6803c"))
			if sel == i:
				g.box(p.x - 17, p.y - 23, 2, 45, AMBER)
				g.box(p.x + 16, p.y - 23, 2, 45, AMBER)
			var lit: bool = e["seen"] or e["new"] or not live
			g.lamp(p.x, p.y + 17, Color("ff6a5e") if e["dead"] and not e["new"] and (live or v < 0.7) else TEAL, lit and not (e["out"] and not e["new"]))
		if not live and v < 0.5 and randf() < 0.03:
			puff("spark", 30, 18)
		if live:
			deck()
			g.dial(42, 160, 26, needle, 0.6, 1.0)
			g.plate(92, 126, 70, 66, Color("39424a"), 0.0, 8)
			if fit:
				g.part("battery", 127, 162)
			else:
				g.box(110, 148, 34, 28, Color("1b1f23"))
			if drag >= 0:
				g.part("battery", at.x, at.y - 10, drag != NEW)

	func tick(dt: float) -> void:
		var x := 0.0
		if sel >= 0 and not (c[sel]["out"] and not c[sel]["new"]):
			x = 0.88 if c[sel]["new"] else float(c[sel]["v"])
		needle = lerpf(needle, x, 1.0 - exp(-dt * 10.0))

	func hit(p: Vector2) -> int:
		for i in 8:
			var q := pos(i)
			if absf(p.x - q.x) < 18 and absf(p.y - q.y) < 25:
				return i
		return -1

	func down(p: Vector2, _i := 0) -> void:
		at = p
		if p.y > TOP and p.x > 88:
			if fit:
				drag = NEW
			return
		var i := hit(p)
		if i < 0:
			return
		var e: Dictionary = c[i]
		sel = i
		if e["out"] or e["new"]:
			return
		if not e["seen"]:
			e["seen"] = true
			snd("ui_release" if e["dead"] else "ui_tick", 1.3)
			if e["dead"]:
				say("Dead cell. Pull it out")
			return
		drag = i

	func move(p: Vector2) -> void:
		at = p

	func up() -> void:
		var k := drag
		drag = -1
		if k < 0:
			return
		var i := hit(at - Vector2(0, 10))
		if i < 0:
			i = hit(at)
		if k == NEW:
			if i >= 0 and c[i]["out"] and not c[i]["new"]:
				c[i]["new"] = true
				clunk()
				_one_done()
			else:
				say("Drag the new cell into the empty place")
			return
		if i == k:
			return
		if not c[k]["dead"]:
			slip("That one was fine")
			return
		c[k]["out"] = true
		clunk()
		if fit:
			say("Now drag a new cell in")
		else:
			_one_done()

	func _one_done() -> void:
		step += 1
		good()
		say("One more dead cell")
		if step == 2:
			win()


# ------------------------------------------------------------------ life support: dust off, then get the fan going
class LifeSupport extends ShipJob:
	const C := Vector2(62, 56)
	const DUST := ["6d6251", "7a6e5b", "5f5546", "857862", "736753"]
	var d := {}
	var all := 1
	var a := 0.0
	var w := 0.0
	var fan := false
	var at := Vector2.INF
	var held := 0.0

	func slot_at() -> Vector2: return Vector2(146, 56)
	func moves() -> bool: return true
	func bad() -> String: return "Clogged filter"
	func task() -> String: return "Rub the dust off the vent"

	func begin() -> void:
		of = 2
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for y in range(8, 106, 4):
			for x in range(12, 112, 4):
				if Vector2(x, y).distance_to(C) < 45.0:
					d[Vector2(x, y)] = 0.6 + r.randf() * 0.4
		all = d.size()

	func draw() -> void:
		wall(Color("717b80"), 7)
		g.disc(62, 56, 49, Color("3b4248"))
		g.ring(62, 56, 49, 3, Color("9aa1a6"))
		g.disc(62, 56, 45, Color("14181b"))
		for i in 6:
			var b := a + i * TAU / 6.0
			var p := PackedVector2Array()
			for q in [10.0, 20.0, 30.0, 40.0]:
				p.append(C + Vector2.from_angle(b + q * 0.012) * q)
			for q in [40.0, 30.0, 20.0, 10.0]:
				p.append(C + Vector2.from_angle(b + q * 0.012 + 0.46 - q * 0.003) * q)
			g.poly(p, Color("76808a"))
			g.line(p[0].x, p[0].y, p[3].x, p[3].y, Color("a3acb2"), 2.0)
		g.disc(62, 56, 10, Color("98a0a5"))
		g.disc(61, 55, 7, Color("b6bcc0"))
		g.bolt(62, 56, a)
		for k in range(-2, 3):
			g.box(17, 56 + k * 17, 91, 1, Color("4f585f"))
		for q in d:
			var z: float = d[q] * (1.0 if live else clampf((1.0 - v) * 1.9, 0.0, 1.0))
			if z > 0.03:
				var s := int(q.x * 7 + q.y * 13) % 5
				g.box(q.x - 2 + s % 2, q.y - 2, 5, 5, Pix.fade(Color(DUST[s]), clampf(z, 0.0, 1.0)))
		if not live:
			return
		deck()
		if not fan:
			g.plate(56, 134, 60, 34, Color("c9c1ae"), 0.0, 3)
			for i in 7:
				g.box(60 + i * 8, 137, 4, 28, Color("b3aa95"))
		else:
			g.box(20, 152, 132, 12, INK)
			g.box(22, 154, 128.0 * clampf(w / 9.0, 0.0, 1.0), 8, TEAL if w > 7.0 else AMBER)
			g.box(22 + 128 * 0.78, 149, 2, 18, PALE)

	func tick(dt: float) -> void:
		a += (w if live else v * 2.2) * dt
		if not fan:
			return
		w = maxf(0.0, w - dt * 1.1)
		if w > 7.2:
			held += dt
			if held > 0.5:
				step = 2
				win()

	func down(p: Vector2, _i := 0) -> void:
		at = p
		move(p)

	func move(p: Vector2) -> void:
		if at == Vector2.INF:
			return
		if fan:
			if p.distance_to(C) > 8.0 and p.distance_to(C) < 100.0:
				w = minf(9.0, w + absf(turned(C, at, p)) * 0.62)
			at = p
			return
		var hit := false
		for q in d.keys():
			if Geometry2D.get_closest_point_to_segment(q, at, p).distance_to(q) < 8.0:
				d[q] -= 0.34
				hit = true
				if d[q] <= 0.0:
					d.erase(q)
		if hit and randf() < 0.25:
			snd("rustle", 0.5)
		at = p
		if d.size() < all * 0.05:
			d.clear()
			fan = true
			step = 1
			good()
			say("Swipe round the fan to get it going")

	func up() -> void:
		at = Vector2.INF


# ------------------------------------------------------------------ flight computer: turn the pieces till the signal gets through
class FlightComputer extends ShipJob:
	const D := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]      # up, right, down, left
	var c: Array = []                  # {k: [end, end], r: turns, a: still turning}
	var out := 1
	var taps := 0
	var held := 0.0
	var way: Array = []                # the cells of the one sure way, for tests
	var _flow: Array = [{}, false]

	func bad() -> String: return "Blown fuse"
	func task() -> String: return "Turn the pieces to guide the signal"

	func begin() -> void:
		var m := []
		m.resize(20)
		var x := 0
		var y := 1
		var from := 3
		while x < 5:
			var o := [1]
			if from != 2 and y < 3 and randf() < 0.62:
				o.append(2)
			if from != 0 and y > 0 and randf() < 0.62:
				o.append(0)
			var to: int = 1 if way.size() > 11 else o.pick_random()
			m[y * 5 + x] = [from, to]
			way.append(y * 5 + x)
			if to == 1:
				x += 1
				from = 3
			elif to == 2:
				y += 1
				from = 0
			else:
				y -= 1
				from = 2
		out = int(way[-1]) / 5
		for i in 20:
			var q: Array = m[i] if m[i] != null else [[0, 2], [0, 1]].pick_random()
			var r := 1 + randi() % 3
			if m[i] != null and (q[0] + q[1]) % 2 == 0 and r == 2:
				r = 1                          # a straight piece turned half round would be right already
			c.append({"k": q, "r": r if live or v < 0.75 else 0, "a": 0.0})
		_flow = flow()

	func ends(e: Dictionary) -> Array:
		return [(e["k"][0] + e["r"]) % 4, (e["k"][1] + e["r"]) % 4]

	func flow() -> Array:
		var s := {}
		var x := 0
		var y := 1
		var f := 3
		while x >= 0 and y >= 0 and x < 5 and y < 4:
			var i := y * 5 + x
			var e := ends(c[i])
			if not f in e or s.has(i):
				break
			s[i] = true
			var o: int = e[1] if e[0] == f else e[0]
			x += int(D[o].x)
			y += int(D[o].y)
			f = (o + 2) % 4
			if x == 5 and y == out:
				return [s, true]
		return [s, false]

	static func pos(i: int) -> Vector2:
		return Vector2(16 + i % 5 * 24, 18 + i / 5 * 25)

	func draw() -> void:
		wall(Color("2f4a44"), 11)
		g.box(3, 4, 121, 104, Color("1b322e"))
		var s: Dictionary = _flow[0]
		var through: bool = _flow[1]
		for i in 20:
			var p := pos(i)
			var e: Dictionary = c[i]
			var on: bool = s.has(i)
			g.plate(p.x - 11, p.y - 11, 23, 23, Color("2c5a52") if on else Color("2a423d"), 0.0, i % 4)
			var col := AMBER if on else Color("8fa39b")
			for q in e["k"]:
				var b: float = (q + e["r"]) * PI / 2.0 - PI / 2.0 - float(e["a"])
				g.line(p.x, p.y, p.x + cos(b) * 11.0, p.y + sin(b) * 11.0, Pix.tint(col, -0.45), 5)
				g.line(p.x, p.y, p.x + cos(b) * 11.0, p.y + sin(b) * 11.0, col, 3)
			g.disc(p.x, p.y, 2, Pix.tint(col, 0.3))
		g.box(0, 42, 5, 3, AMBER)
		if through:
			g.lamp(127, 18 + out * 25, TEAL, true)
		else:
			g.lamp(127, 18 + out * 25, Color("ff6a5e"), not live and sin(t * 9.0) > 0.0)
		if live:
			deck()
			g.plate(18, 126, 136, 64, Color("171b1e"), 0.0, 2, true)
			var k := 1.0 if through else s.size() / 8.0
			for i in 12:
				g.line(24 + i * 10, 160.0 - sin(t * 5.0 + i) * 14.0 * k, 34 + i * 10, 160.0 - sin(t * 5.0 + i + 1) * 14.0 * k, TEAL if through else AMBER, 2)

	func tick(dt: float) -> void:
		for e in c:
			e["a"] = lerpf(e["a"], 0.0, 1.0 - exp(-dt * 18.0))
		step = 3 if _flow[1] else mini(2, _flow[0].size() >> 1)
		held = held + dt if _flow[1] else 0.0
		if live and held > 0.5:
			win()

	func down(p: Vector2, _i := 0) -> void:
		var x := int(roundf((p.x - 16) / 24.0))
		var y := int(roundf((p.y - 18) / 25.0))
		if x < 0 or y < 0 or x > 4 or y > 3 or _flow[1]:
			return
		var e: Dictionary = c[y * 5 + x]
		e["r"] = (e["r"] + 1) % 4
		e["a"] = PI / 2.0
		_flow = flow()
		taps += 1
		click()
		if taps == 24 or taps == 36:
			slip("That took a while")


# ------------------------------------------------------------------ cooler: let the air out as it passes the valve
class Cooler extends ShipJob:
	var b: Array = [-12.0, -66.0]
	var o := 0.0

	func slot_at() -> Vector2: return Vector2(146, 84)
	func bad() -> String: return "Air in the coolant"
	func task() -> String: return "Open the valve as bubbles pass under it"

	func begin() -> void:
		of = 5

	func draw() -> void:
		wall(Color("57646e"), 13)
		for i in 9:
			g.box(8 + i * 13, 64, 9, 42, Color("39434b"))
			g.box(8 + i * 13, 64, 2, 42, Color("7c8891"))
			if (i * 7 + 3) % 5 < (1.0 - v) * 5.0:
				g.box(10 + i * 13, 80, 6, 20, Color("5f5546"))
		g.pipe(0, 40, W, 40, 31, Color("8e979d"))
		g.box(0, 29, W, 23, Color("0f2a35"))
		g.box(0, 31, W, 19, Color("1f86a6"))
		for i in 14:
			g.box(fmod(i * 31 + t * 26.0, W), 33 + i * 7 % 15, 6, 1, Color("5cc0da"))
		g.box(0, 31, W, 2, Color("8fdcee"))
		var q: Array = b
		if not live:
			q = [] if v > 0.75 else [fmod(t * 26.0, 190.0) - 9.0, fmod(t * 26.0 + 70.0, 190.0) - 9.0, fmod(t * 26.0 + 125.0, 190.0) - 9.0]
		for x in q:
			g.ring(x, 41, 8, 1, Color("e7fbff"))
			g.disc(x, 41, 6, Color("9fdcec"))
			g.box(x - 4, 37, 3, 2, Color.WHITE)
		g.box(0, 29, W, 2, Color(1, 1, 1, 0.19))
		for x in [20, 122]:
			g.collar(x, 40, 37, false, Color("9aa1a7"))
		g.plate(60, 5, 25, 20, Color("8a9197"), 0.0, 2)
		g.pipe(72, 0, 72, 24, 11, Color("a7aeb4"))
		g.disc(72, 11, 9, AMBER if o > 0.0 else Color("b8332b"))
		var e := Vector2.from_angle(o * 1.5) * 8.0
		g.line(72 - e.x, 11 - e.y, 72 + e.x, 11 + e.y, Color("2b1714"), 3)
		if not live:
			return
		g.box(60, 26, 2, 28, TEAL)
		g.box(83, 26, 2, 28, TEAL)
		deck()
		g.disc(86, 161, 31, INK)
		g.ring(86, 159, 31, 4, Color("767d83"))
		g.disc(86, 159, 26, DOWN if o > 0.0 else AMBER)
		for i in 4:
			var a := o * 1.5 + i * TAU / 4.0
			g.line(86, 159, 86 + cos(a) * 22.0, 159 + sin(a) * 22.0, DARK, 5)
		g.disc(86, 159, 6, DARK)

	func tick(dt: float) -> void:
		o = maxf(0.0, o - dt * 3.5)
		for i in b.size():
			b[i] += (34.0 + step * 7.0) * dt
		b = b.filter(func(x): return x < W + 12)
		while b.size() < 2:
			b.append(minf(-10.0, b.min() if not b.is_empty() else 0.0) - randf_range(38, 78))

	func down(p: Vector2, _i := 0) -> void:
		if p.y < TOP or o > 0.5:
			return
		o = 1.0
		snd("drip_off", 1.5)
		puff("steam", 72, 4)
		puff("steam", 75, 2)
		for i in b.size():
			if absf(b[i] - 72.0) < 12.0:
				b.remove_at(i)
				step += 1
				good()
				if step >= 5:
					win()
				return
		slip("No bubble there. You lost some coolant")


# ------------------------------------------------------------------ pod drives: line up three rings that drag each other along
class PodDrives extends ShipJob:
	const C := Vector2(62, 56)
	const R := [50.0, 35.0, 20.0]
	const COL := [Color("7f888f"), Color("8f7a55"), Color("9aa1a7")]
	var a := [0.0, 0.0, 0.0]
	var k := 0
	var at := Vector2.INF
	var held := 0.0
	var run := 0.0

	func bad() -> String: return "Tired drive coil"
	func task() -> String: return "Turn the outer ring: mark to the top"

	func begin() -> void:
		a = [randf_range(1.2, 2.6), -randf_range(1.1, 2.4), randf_range(1.4, 2.8)]

	func draw() -> void:
		wall(Color("565c66"), 17)
		g.disc(62, 57, 54, Color("1b1f23"))
		for i in 3:
			var r: float = R[i]
			var b: float = a[i] if live else [0.3, -0.24, 0.14][i] * (1.0 - v) * 3.0
			var ok := live and i < k or not live and v >= 0.9
			g.disc(62, 56, r, Pix.tint(COL[i], -0.5))
			g.disc(62, 56, r - 1, COL[i])
			g.ring(62, 56, r - 1, 1, Pix.tint(COL[i], 0.25))
			var n := 8 if i == 2 else 16
			for q in n:
				var z := b + q * TAU / n
				g.disc(62 + cos(z) * (r - 3), 56 + sin(z) * (r - 3), 1, Pix.tint(COL[i], -0.55))
			g.disc(62, 56, r - 13, Color("1b1f23"))
			var m := b - PI / 2.0
			var tip := C + Vector2(0.5, 0.5) + Vector2.from_angle(m) * (r - 12.0)
			var side := Vector2.from_angle(m + PI / 2.0) * 4.0
			var far := Vector2.from_angle(m) * 10.0
			g.poly(PackedVector2Array([tip, tip + far + side, tip + far - side]), TEAL if ok else AMBER)
		g.disc(62, 56, 7, Color("c6803c"))
		g.disc(61, 55, 4, Color("e6a565"))
		g.box(60, 0, 5, 8, PALE)
		g.line(57, 0, 62, 6, PALE)
		g.line(67, 0, 62, 6, PALE)
		g.cable(112, 40, 129, 50, 8, Color("a8542f"))
		if not live:
			return
		deck()
		# the pod outside swings home as the rings line up
		g.plate(44, 130, 84, 56, Color("39424a"), 0.0, 2)
		var off := (absf(Pix.turn(a[0])) + absf(Pix.turn(a[1])) + absf(Pix.turn(a[2]))) / 6.0
		var o := Vector2(86 + 12 * off, 158)
		var x := Vector2.from_angle(-off * 1.1)
		var y := Vector2(-x.y, x.x)
		g.poly(PackedVector2Array([o - x * 26 - y * 8, o - x * 18 - y * 11, o + x * 16 - y * 11, o + x * 26 - y * 7, o + x * 26 + y * 7, o + x * 16 + y * 11, o - x * 18 + y * 11, o - x * 26 + y * 8]), Color("c7a968"))
		g.poly(PackedVector2Array([o - x * 18 - y * 11, o + x * 16 - y * 11, o + x * 26 - y * 7, o + x * 25 - y * 4, o + x * 16 - y * 8, o - x * 18 - y * 8]), Color("ecd49c"))
		g.poly(PackedVector2Array([o - x * 26 - y * 8, o - x * 18 - y * 8, o - x * 18 + y * 8, o - x * 26 + y * 8]), Color("4b5157"))
		g.disc(o.x, o.y, 6, Color("767d83"))
		g.bolt(o.x, o.y)

	func tick(dt: float) -> void:
		if k > 2:
			return
		held = held + dt if absf(Pix.turn(a[k])) < (0.1 if at == Vector2.INF else 0.07) else 0.0
		if held < 0.28:
			return
		a[k] = 0.0
		k += 1
		step = k
		held = 0.0
		at = Vector2.INF
		clunk()
		good()
		if k == 3:
			win()
		else:
			say(["", "Now the middle ring", "Now the small ring"][k])

	func down(p: Vector2, _i := 0) -> void:
		at = p

	func move(p: Vector2) -> void:
		if at == Vector2.INF or k > 2:
			return
		if p.distance_to(C) < 5.0:
			return
		var d := turned(C, at, p)
		at = p
		a[k] += d
		for i in range(k + 1, 3):
			a[i] -= d * 0.6
		run += absf(d)
		if run > 0.25:
			run = 0.0
			click()

	func up() -> void:
		at = Vector2.INF


# ------------------------------------------------------------------ ramp motor: wind the chain at an even speed
class RampMotor extends ShipJob:
	const C := Vector2(80, 159)
	var a := 0.0
	var p := 0.0                       # how far the ramp is down
	var s := 0.0                       # speed
	var moved := 0.0
	var at := Vector2.INF
	var hot := false
	var tooth := 0.0

	func bad() -> String: return "Blown fuse"
	func task() -> String: return "Turn the crank at an even speed"

	func begin() -> void:
		of = 4

	func draw() -> void:
		wall(Color("5e6468"), 19)
		g.box(8, 12, 112, 88, Color("1a1e22"))
		for e in [[36, 38, 22, 12, 1.0], [94, 72, 16, 9, 1.35]]:
			var r: float = e[2]
			g.disc(e[0] + 1, e[1] + 2, r, Color("0e1114"))
			g.disc(e[0], e[1], r - 2, Color("838b91"))
			for i in e[3]:
				var b: float = a * e[4] + i * TAU / e[3]
				g.disc(e[0] + cos(b) * (r - 1), e[1] + sin(b) * (r - 1), 2, Color("a5acb1"))
			g.ring(e[0], e[1], r - 4, 2, Color("656d73"))
			g.disc(e[0], e[1], 6, Color("c0a14e"))
			for i in 4:
				var b2: float = a + i * TAU / 4.0
				g.disc(e[0] + cos(b2) * r * 0.52, e[1] + sin(b2) * r * 0.52, 2, Color("2a2f34"))
		for l in [[36, 15, 98, 55], [92, 89, 28, 59]]:
			for i in 13:
				var z := (i + fposmod(a * 3.4, 1.0)) / 13.0
				var x := lerpf(l[0], l[2], z)
				var y := lerpf(l[1], l[3], z)
				g.box(x - 2, y - 2, 4, 4, Color("4b443a") if i % 2 else Color("8a7c62"))
				g.box(x - 1, y - 2, 2, 1, Color("b9a987"))
		if not live:
			if v < 0.7 and randf() < 0.03:
				puff("spark", 94, 72)
			return
		deck()
		g.box(8, 122, 10, 76, INK)
		g.box(10, 196 - 72 * 0.72, 6, 72 * 0.44, KEEP)
		g.box(6, 195.0 - 72.0 * clampf(s / 12.0, 0.0, 1.0), 14, 3, PALE)
		g.plate(140, 122, 26, 76, Color("171b1e"), 0.0, 2, true)
		g.line(143, 130, 143 + 18.0 * cos(1.35 * p), 130 + 58.0 * maxf(0.02, sin(1.35 * p)), AMBER, 3)
		g.box(142, 192, 22, 2, Color("5c636b"))
		g.disc(80, 161, 38, INK)
		g.ring(80, 159, 38, 5, Color("767d83"))
		var k := C + Vector2.from_angle(a) * 31.0
		g.line(80, 159, k.x, k.y, Color("8d949a"), 7)
		g.disc(80, 159, 8, Color("a5abb0"))
		g.disc(k.x + 1, k.y + 2, 9, INK)
		g.disc(k.x, k.y, 9, AMBER)
		g.disc(k.x - 2, k.y - 2, 4, Color("ffd58a"))

	func tick(dt: float) -> void:
		s = lerpf(s, moved / maxf(dt, 0.001), 1.0 - exp(-dt * 7.0))
		moved = 0.0
		if s > 3.0 and s < 8.6:
			p += dt / 7.0
		elif s < 1.0:
			p = maxf(0.0, p - dt * 0.03)
		if s > 10.5 and not hot:
			hot = true
			p = maxf(0.0, p - 0.1)
			puff("spark", 94, 72)
			puff("spark", 94, 72)
			slip("Too fast. The chain jumped")
		elif s < 7.5:
			hot = false
		step = mini(4, int(p * 4.0))
		tooth += s * dt
		if tooth > 0.55:
			tooth = 0.0
			click()
		if p >= 1.0:
			win()

	func down(q: Vector2, _i := 0) -> void:
		at = q if q.distance_to(C) < 52.0 else Vector2.INF

	func move(q: Vector2) -> void:
		if at == Vector2.INF or q.distance_to(C) < 5.0:
			return
		var d := turned(C, at, q)
		at = q
		a += d
		moved += absf(d)

	func up() -> void:
		at = Vector2.INF


# ------------------------------------------------------------------ fuel tanks: four clamps, tight but not too tight
class FuelTanks extends ShipJob:
	const P := [Vector2(30, 30), Vector2(94, 30), Vector2(30, 82), Vector2(94, 82)]
	const Z := [0.62, 0.74, 0.55, 0.8]
	const OK := 0.08
	var i := 0
	var f := 0.0                       # how tight
	var sp := 0.25
	var held := false
	var tooth := 0.0

	func bad() -> String: return "Worn clamp"
	func task() -> String: return "Hold the wrench. Let go in the green"

	func begin() -> void:
		of = 4

	func draw() -> void:
		wall(Color("4f5b57"), 23)
		g.pipe(0, 30, 126, 30, 17, Color("a3884e"))
		g.pipe(0, 82, 126, 82, 17, Color("a3884e"))
		g.pipe(62, 30, 62, 82, 13, Color("8c7544"))
		for k in 4:
			var q: Vector2 = P[k]
			var ok := k < i if live else v > 0.75 or k != 1 and (v > 0.55 or k != 2)
			var on := live and k == i
			if on:
				g.disc(q.x, q.y, 20, Pix.fade(AMBER, 0.35 + 0.2 * sin(t * 6.0)))
			g.plate(q.x - 7, q.y - 14, 15, 29, Color("a7aeb4") if ok else Color("86705a"), 0.0 if ok else 0.8, k)
			g.bolt(q.x, q.y - 9, f * 9.0 if on else 0.4 + k)
			g.bolt(q.x, q.y + 9, -f * 9.0 if on else 1.0 + k)
			if not ok and randf() < (0.1 * (1.0 - f) if on else 0.05):
				puff("drip", q.x + randf_range(-5, 5), q.y + 14)
		if not live:
			return
		var z: float = Z[mini(i, 3)]
		deck()
		g.box(12, 120, 148, 16, INK)
		g.box(14 + 144 * (z - OK), 122, 144 * OK * 2.0, 12, KEEP)
		g.box(14 + 144 * 0.94, 122, 144 * 0.06, 12, Color("8c3530"))
		g.box(14, 126, 144 * f, 4, PALE)
		g.box(13 + 144 * f, 119, 3, 18, Color.WHITE)
		var a := Vector2.from_angle(-0.5 - f * 1.6)
		g.disc(86, 172, 27, INK)
		g.disc(86, 170, 27, DOWN if held else AMBER)
		g.line(86 - a.x * 13, 170 - a.y * 13, 86 + a.x * 14, 170 + a.y * 14, DARK, 6)
		g.ring(86 + a.x * 15, 170 + a.y * 15, 7, 4, DARK)

	func tick(dt: float) -> void:
		if not held:
			return
		sp += dt * 0.55
		f += sp * dt
		tooth += dt
		if tooth > 0.09:
			tooth = 0.0
			click()
		if f > 0.95:
			held = false
			f = 0.2
			slip("Too tight. The thread slipped")

	func down(p: Vector2, _i := 0) -> void:
		if p.y > TOP and i < 4:
			held = true
			sp = 0.25

	func up() -> void:
		if not held:
			return
		held = false
		var z: float = Z[i]
		if absf(f - z) < OK:
			i += 1
			step = i
			f = 0.0
			clunk()
			good()
			if i == 4:
				win()
		elif f > z:
			f = maxf(0.15, z - 0.35)
			slip("A little too tight")


# ------------------------------------------------------------------ landing legs: pump both, keep her level
class LandingLegs extends ShipJob:
	var l := 0.06
	var r := 0.2
	var push := [0.0, 0.0]
	var hot := false

	func bad() -> String: return "Leg strut leaks"
	func task() -> String: return "Pump both legs up. Keep her level"
	func two_hands() -> bool: return true

	func begin() -> void:
		of = 4

	func draw() -> void:
		for e in [[0, 30, "5d5a72"], [30, 30, "625e74"], [60, 24, "696478"], [84, 28, "8a745c"]]:
			g.box(0, e[0], W, e[1], Color(e[2]))
		g.box(0, 84, W, 2, Color("6d5b49"))
		for i in 26:
			g.box(i * 53 % W, 88 + i * 17 % 23, 4, 1, Color("77634e"))
		var hl := 52.0 - (l if live else 0.55) * 22.0
		var hr := 52.0 - (r if live else 0.55 - (0.0 if v >= 0.78 else 1.0 - v) * 0.5) * 22.0
		for e in [[28, hl, l, 0], [100, hr, r, 1]]:
			var x: float = e[0]
			var y: float = lerpf(hl, hr, (x - 28) / 72.0)
			g.pipe(x, y, x, 82, 9, Color("c9ced2"))
			g.pipe(x, y + 6 + e[2] * 6, x, 70, 15, Color("6a7279"))
			g.collar(x, 70, 19, true)
			g.plate(x - 14, 80, 29, 7, Color("767d83"), 0.3, e[3])
			g.line(x - 8, y + 6, x, 68, Color("3a4046"), 3)
		var q := func(x: float) -> float: return lerpf(hl, hr, (x - 28) / 72.0) - 22.0
		var a := Vector2(4, q.call(4))
		var b := Vector2(126, q.call(126))
		g.poly(PackedVector2Array([a, b, b + Vector2(0, 26), a + Vector2(0, 26)]), Color("d1b276"))
		g.poly(PackedVector2Array([a + Vector2(0, 23), b + Vector2(0, 23), b + Vector2(0, 26), a + Vector2(0, 26)]), Color("6b583a"))
		g.poly(PackedVector2Array([a, b, b + Vector2(0, 2), a + Vector2(0, 2)]), Color("ecd49c"))
		for x in range(20, 126, 20):
			g.box(x, q.call(x), 1, 24, Color("a98e55"))
		g.plate(128, 8, 40, 96, Color("59616a"), 0.0, 3)
		if not live:
			if v < 0.7 and randf() < 0.05:
				puff("drip", 102, 70)
			return
		g.box(28, 3, 72, 11, INK)
		g.box(30, 5, 68, 7, Color("8fb35a"))
		g.box(56, 4, 1, 9, INK)
		g.box(72, 4, 1, 9, INK)
		g.disc(64 - clampf((l - r) / 0.36, -1.0, 1.0) * 28.0, 8, 3, Color("eaf7c8"))
		deck()
		for e in [[46, 0, l], [126, 1, r]]:
			var x: float = e[0]
			var o: float = push[e[1]] * 10.0
			g.box(x - 30, 122, 6, 74, INK)
			g.box(x - 29, 195 - 72 * e[2], 4, 72 * e[2], TEAL)
			g.disc(x + 4, 162, 25, INK)
			g.pipe(x + 4, 128, x + 4, 150 + o, 7, Color("b0b6bb"))
			g.disc(x + 4, 160 + o * 0.6, 23, DOWN if o > 3.0 else AMBER)
			var y := 151.0 + o * 0.6
			g.line(x - 3, y + 7, x + 4, y, DARK, 4)
			g.line(x + 11, y + 7, x + 4, y, DARK, 4)
			g.line(x + 4, y + 1, x + 4, y + 17, DARK, 4)

	func tick(dt: float) -> void:
		for k in 2:
			push[k] = maxf(0.0, push[k] - dt * 6.0)
		if l < 1.0:
			l = maxf(0.0, l - dt * 0.018)
		if r < 1.0:
			r = maxf(0.0, r - dt * 0.018)
		var d := absf(l - r)
		if d > 0.34 and not hot:
			hot = true
			slip("She tipped to one side")
		elif d < 0.2:
			hot = false
		step = mini(4, int(minf(l, r) * 4.05))
		if minf(l, r) >= 0.99:
			win()

	func down(p: Vector2, _i := 0) -> void:
		if p.y < TOP:
			return
		if p.x < 86:
			push[0] = 1.0
			l = minf(1.0, l + 0.085)
		else:
			push[1] = 1.0
			r = minf(1.0, r + randf_range(0.05, 0.13))
		click()


# ------------------------------------------------------------------ hull: steer the torch along the crack, or round the new patch
class HullPlate extends ShipJob:
	const CRACK := [Vector2(16, 70), Vector2(36, 60), Vector2(48, 66), Vector2(70, 44), Vector2(88, 50), Vector2(104, 34), Vector2(126, 42), Vector2(152, 24)]
	const EDGE := [Vector2(58, 37), Vector2(114, 37), Vector2(114, 75), Vector2(58, 75), Vector2(58, 39)]
	const C := Vector2(86, 159)
	const SPEED := 27.0
	var q := PackedVector2Array()      # the seam, a point every 2 pixels
	var i := 0
	var at := Vector2.ZERO
	var held := false
	var joy := Vector2.ZERO
	var off := 0.0
	var burn: Array = []
	var laid := false                  # the patch is on
	var tooth := 0.0

	func slot_at() -> Vector2: return Vector2.ZERO
	func swaps() -> bool: return true
	func bad() -> String: return "Cracked plate"
	func task() -> String: return "Steer the torch round the patch" if fit else "Steer the torch along the crack"

	func begin() -> void:
		of = 4
		var p: Array = EDGE if fit else CRACK
		for k in p.size() - 1:
			var n := int(p[k].distance_to(p[k + 1]) / 2.0)
			for z in n:
				q.append(p[k].lerp(p[k + 1], float(z) / n))
		q.append(p[-1])
		at = q[0]

	func _crack() -> void:
		for k in 7:
			g.line(CRACK[k].x, CRACK[k].y, CRACK[k + 1].x, CRACK[k + 1].y, Color("8a6d42"), 5)
		for k in 7:
			g.line(CRACK[k].x, CRACK[k].y, CRACK[k + 1].x, CRACK[k + 1].y, Color("1c1512"), 2 if k % 2 else 3)
		g.line(70, 44, 66, 30, Color("1c1512"))
		g.line(104, 34, 112, 22, Color("1c1512"))
		g.disc(86, 50, 5, Color("15110f"))

	func draw() -> void:
		g.plate(0, 0, W, TOP, Color("cdb07a"), 1.0 - v, 29)
		g.plate(0, 0, 84, 54, Color("d3b681"), (1.0 - v) * 0.6, 31)
		g.plate(84, 54, 88, 58, Color("c5a872"), (1.0 - v) * 0.6, 37)
		for k in 7:
			g.bolt(8 + k * 26, 5, k)
			g.bolt(8 + k * 26, 107, k)
		if live and not fit or not live and v <= 0.75 or live and not done:
			_crack()
		elif not live and v < 0.85:
			for k in 7:
				g.line(CRACK[k].x, CRACK[k].y, CRACK[k + 1].x, CRACK[k + 1].y, Color("7d858b"), 4)
		if laid or not live and v >= 0.85:
			g.part("patch", 86, 56)
			if not live:
				for k in 4:
					g.line(EDGE[k].x, EDGE[k].y, EDGE[(k + 1) % 4].x, EDGE[(k + 1) % 4].y, Color("7d858b"), 4)
		if not live:
			return
		for b in burn:
			g.disc(b.x, b.y, 3, Color("4b3524"))
		if laid or not fit:
			for k in range(i, q.size(), 3):
				g.box(q[k].x - 1, q[k].y - 1, 2, 2, Color("1d5f58"))
			for k in i:
				g.disc(q[k].x, q[k].y, 2, Color("7d858b"))
				if k % 2 == 0:
					g.box(q[k].x - 1, q[k].y - 1, 2, 1, Color("c9ced2"))
				var h := clampf(1.0 - (i - k) / 16.0, 0.0, 1.0)
				if h > 0.0:
					g.disc(q[k].x, q[k].y, 2, Pix.fade(Color("fff0b8") if h > 0.6 else Color("f4903c"), h))
			var on := held and joy.length() > 0.15
			if on:
				g.glow(at.x, at.y, 16, Color("bfe6ff"), 0.3)
			g.disc(at.x, at.y, 3 if on else 2, Color.WHITE if on else AMBER)
			g.line(at.x + 3, at.y - 3, at.x + 16, at.y - 16, Color("2b3036"), 5)
			g.line(at.x + 6, at.y - 7, at.x + 16, at.y - 17, Color("767d83"), 2)
		deck()
		g.disc(86, 161, 36, INK)
		g.ring(86, 159, 36, 2, Color("5c636b"))
		g.disc(86, 159, 33, Color("2c3237"))
		var k := C + joy * 24.0
		g.disc(k.x + 1, k.y + 2, 14, INK)
		g.disc(k.x, k.y, 14, AMBER)
		g.disc(k.x - 3, k.y - 3, 6, Color("ffd58a"))

	func tick(dt: float) -> void:
		if not held or joy.length() < 0.15:
			return
		at = (at + joy * SPEED * dt).clamp(Vector2(4, 4), Vector2(W - 4, TOP - 6))
		var near := 99.0
		var k := -1
		for z in range(i, mini(q.size(), i + 5)):
			if q[z].distance_to(at) < near:
				near = q[z].distance_to(at)
				k = z
		if near < 5.5:
			i = maxi(i, k + 1)
		var any := 99.0
		for z in range(maxi(0, i - 6), mini(q.size(), i + 5)):
			any = minf(any, q[z].distance_to(at))
		if randf() < dt * 24.0:
			puff("spark", at.x, at.y)
		tooth += dt
		if tooth > 0.16:
			tooth = 0.0
			snd("drip_off", 0.7)
		if any > 7.5:
			off += dt
			if randf() < dt * 9.0:
				burn.append(at)
			if off > 0.6:
				off = 0.0
				at = q[mini(i, q.size() - 1)]
				slip("Off the line. That scorched the plate")
		else:
			off = 0.0
		step = mini(4, int(float(i) / q.size() * 4.0))
		if i >= q.size() - 1:
			win()

	func down(p: Vector2, _i := 0) -> void:
		if p.y > TOP:
			held = true
			move(p)

	func move(p: Vector2) -> void:
		if held:
			joy = ((p - C) / 24.0).limit_length(1.0)

	func up() -> void:
		held = false
		joy = Vector2.ZERO
