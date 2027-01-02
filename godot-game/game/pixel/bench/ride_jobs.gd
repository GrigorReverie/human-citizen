class_name RideJobs
extends RefCounted
## Getting into somebody else's truck and making her run without the key (Grigor 2027-01-02: "I want the vehicles that are in
## game to be able to be driver by my character too. Maybe I need to be able to unlock with a mini game and then Hotwire with
## another mini game to be innitially able to start using it"). Two jobs in the same picture as the ship's repairs (ShipJob):
##   Lock   a thin strip down inside the door: find the lever in the dark, hook it, ease it up
##   Wires  under the wheel: the cover off, battery and key twisted, the starter touched, then gas until she catches
## `hard` 0 = a pickup, 1 = a big truck; `paint` = the colour of her door. Nobody fails: a slip costs noise (loud: 0..2), and
## whoever opened the job hears about it (V3Rides). A new lock or another kind of wiring is another class here.

const PAINT := {"p_crates": "c98a42", "p_drums": "7fa5a8", "p_wool": "7d7a48", "p_tools": "b3532f", "logger": "4f6b45", "tanker": "d08a3a", "crane": "a8472f", "trader": "7fa3ab"}


static func make(what: String, kind: String) -> ShipJob:
	var j = Lock.new() if what == "lock" else Wires.new()
	j.hard = 0 if Truck.KINDS[kind].get("body", "truck") == "pickup" else 1
	j.paint = Color(PAINT.get(kind, "7c8f86"))
	j.live = true
	j.begin()
	return j


class Base extends ShipJob:
	var hard := 0
	var paint := Color("7c8f86")
	var loud := 0                          # of the last slip: 0 nobody could hear, 1 a knock, 2 the whole street

	func slot_at() -> Vector2:
		return Vector2.ZERO

	func oops(why: String, n: int) -> void:
		loud = n
		slip(why)
		if n > 0:
			snd("rover_bump", 0.5 + n * 0.4)

	func tab(x: float, y: float, w: float, h: float) -> void:
		g.grip(x, y, w, h, AMBER)
		for i in [-1, 0, 1]:
			g.box(x - 4, y + i * 3, 8, 1, Pix.tint(AMBER, -0.45))


# ------------------------------------------------------------------ the door
class Lock extends Base:
	const PULL_V := [14.0, 11.0]            # px a second the lever follows his hand
	const LAG := 15.0                       # further ahead than this and it springs back
	const UP := 20.0
	var at := Vector2(30, 44)               # the strip's hook
	var rails: Array = []                   # [x, its top]: the strip has to go over them
	var levers: Array = []                  # {x, y, up, done}
	var hooked := false
	var open := false
	var want := 0.0
	var pull := 0.0                         # 0..1 how hard he strains
	var _held := false
	var _grab := Vector2.ZERO
	var _bump := false
	var _near := false
	var _q := -1

	func begin() -> void:
		of = 2 if hard == 0 else 4
		rails = [[92.0, 68.0]] if hard == 0 else [[62.0, 66.0], [112.0, 62.0]]
		for r in [[106, 146]] if hard == 0 else [[74, 100], [124, 146]]:
			levers.append({"x": float(randi_range(r[0], r[1])), "y": float(randi_range(84, 95)), "up": 0.0, "done": false})

	func task() -> String:
		return "" if open else "Ease it up, slowly" if hooked else "Feel for the lever in the dark" if step < 2 else "Now the second lever"

	func _lever() -> Dictionary:
		var k := step >> 1
		return levers[k] if k < levers.size() else {}

	func down(p: Vector2, _i := 0) -> void:
		if p.y >= TOP - 4:
			_held = true
			_grab = p - at

	func up() -> void:
		want = at.y
		_held = false
		_bump = false

	func move(p: Vector2) -> void:
		if not _held or open:
			return
		var n := Vector2(clampf(p.x - _grab.x, 10, 162), clampf(p.y - _grab.y, 40, 106))
		if hooked:
			want = n.y
			at.x += clampf(n.x - at.x, -0.4, 0.4)
			return
		var fast := absf(n.x - at.x)
		for r in rails:
			if maxf(at.y, n.y) > r[1] - 1.0 and (at.x - r[0]) * (n.x - r[0]) <= 0.0:
				if fast > 9.0 and not _bump:
					_bump = true
					oops("The strip banged against the rail", 1)
				elif not _bump:
					click()
				n.x = r[0] - 4.0 if at.x < r[0] else r[0] + 4.0
				_grab = p - n
		for r in rails:
			if absf(n.x - r[0]) < 3.0 and n.y > r[1] - 2.0:
				n.y = minf(n.y, r[1] - 2.0)
		var l := _lever()
		if not l.is_empty():
			if absf(n.x - l["x"]) < 6.0 and at.y >= l["y"] + 2.0 and at.y < l["y"] + 13.0 and n.y < at.y:
				hooked = true
				at = Vector2(l["x"], l["y"] + 3.0)
				want = at.y
				_grab = p - at
				step += 1
				clunk()
				say(task())
				return
			if absf(n.x - l["x"]) < 7.0 and absf(n.y - l["y"]) < 5.0 and not _near:
				_near = true
				click()
			elif absf(n.x - l["x"]) > 11.0:
				_near = false
		at = n

	func tick(dt: float) -> void:
		if not hooked:
			return
		var l := _lever()
		var lag := at.y - want
		pull = clampf(lag / LAG, 0.0, 1.0)
		if lag > LAG:
			hooked = false
			step -= 1
			pull = 0.0
			l["up"] = 0.0
			at.y = l["y"] + 8.0
			_held = false
			oops("Too fast. The lever sprang back", 1)
			say(task())
			return
		if lag > 0.5:
			var d := minf(lag, PULL_V[hard] * dt)
			at.y -= d
			l["up"] += d
			if int(l["up"]) / 4 != _q:
				_q = int(l["up"]) / 4
				click()
		if l["up"] >= UP:
			l["done"] = true
			hooked = false
			pull = 0.0
			_held = false
			step += 1
			clunk()
			if step >= of:
				open = true
				good()
				win()
			else:
				say(task())

	func draw() -> void:
		# the window and the painted door, opened up so that he sees what his fingers feel
		g.plate(0, 0, W, TOP, paint, 0.25, 4)
		g.box(6, 0, 160, 27, Color("2a3a42"))
		for i in 27:
			g.box(20 + i * 1.2, 26 - i, 26, 1, Color("3b4f58"))
		g.box(74, 0, 3, 27, Color("3b4f58"))
		g.box(6, 27, 160, 5, Color("15181b"))
		g.box(6, 27, 160, 1, Color("3a4046"))
		g.box(8, 36, 156, 72, Pix.tint(paint, -0.55))
		g.plate(10, 38, 152, 70, Color("39424a"), 0.2, 7, true)
		for i in 4:
			g.box(18 + i * 38, 92, 18, 10, Color("2b3238"))
		for r in rails:
			g.box(r[0] - 3, r[1], 7, TOP - r[1] - 4, Color("7a838a"))
			g.box(r[0] - 3, r[1], 2, TOP - r[1] - 4, Color("a3abb0"))
			g.box(r[0] - 4, r[1] - 2, 9, 3, Color("8d969c"))
		for q in levers:
			var y: float = q["y"] - q["up"]
			var c := TEAL if q["done"] else Color("c9a25a")
			g.pipe(q["x"] + 4, y - 4, 161, y - 4, 3, Color("8f989e"))
			g.box(q["x"] - 4, y - 6, 9, 5, c)
			g.box(q["x"] - 4, y - 6, 9, 1, Pix.tint(c, 0.4))
			g.box(q["x"] - 4, y - 2, 3, 5, c)
			g.box(q["x"] - 1, y + 1, 5, 2, c)
		if not open:
			_dark()
		var bend := pull * 7.0
		var c := RED if pull > 0.7 else AMBER if pull > 0.35 else Color("cfd6da")
		for y in range(18, int(at.y) + 1):
			var k := (y - 30.0) / maxf(at.y - 30.0, 1.0)
			var x := at.x + (sin(k * PI) * bend if y > 30 else 0.0)
			g.box(x - 1, y, 3, 1, c)
			g.box(x - 1, y, 1, 1, Color.WHITE)
		g.box(at.x - 4, at.y - 3, 4, 2, c)
		g.box(at.x - 4, at.y - 5, 2, 3, c)
		g.plate(at.x - 9, 4, 19, 16, Color("a8542f"), 0.2, 3)
		deck()
		g.plate(4, 118, 164, 82, Color("2c3237"), 0.0, 6, true)
		for r in rails:
			g.box(r[0], 152, 1, 44, Color("3b444b"))
		tab(clampf(at.x, 16, 156), clampf(118 + (at.y - 38) * 1.05, 128, 190), 30, 18)
		if hooked:
			g.box(8, 122, 6, 72, INK)
			var h := 70.0 * pull
			g.box(9, 193 - h, 4, h, c)
			g.box(7, 193 - 49, 8, 1, RED)

	## dark but for the little lamp on the strip
	func _dark() -> void:
		var X := roundf(at.x)
		var Y := int(roundf(at.y)) - 2
		for y in range(38, 108):
			var d := y - Y
			var h := int(sqrt(23.0 * 23.0 - d * d)) if absi(d) < 23 else 0
			var h2 := int(sqrt(28.0 * 28.0 - d * d)) if absi(d) < 28 else 0
			if h2 == 0:
				g.box(10, y, 152, 1, Color("0a0d10e8"))
				continue
			var a := clampf(X - h2, 10, 162)
			var b := clampf(X + h2, 10, 162)
			var a2 := clampf(X - h, 10, 162)
			var b2 := clampf(X + h, 10, 162)
			g.box(10, y, a - 10, 1, Color("0a0d10e8"))
			g.box(b, y, 162 - b, 1, Color("0a0d10e8"))
			g.box(a, y, a2 - a, 1, Color("0a0d1088"))
			g.box(b2, y, b - b2, 1, Color("0a0d1088"))
		g.disc(X, Y, 16, Color(1.0, 0.886, 0.627, 0.08))

	## tests: where the lever is he has to find, in the picture
	func goal() -> Vector2:
		var l := _lever()
		return Vector2(l["x"], l["y"]) if not l.is_empty() else Vector2.ZERO


# ------------------------------------------------------------------ under the wheel
class Wires extends Base:
	const COLS := ["c8453a", "e0b23e", "4f8f5c", "4a7fb5"]
	const END_Y := 150.0
	const LID := 34.0                       # the cover has come this far: it is off
	const BANDS := [[0.44, 0.66], [0.5, 0.64]]
	const CATCH_S := 1.7                    # s the needle stays in the green until she catches
	var wires: Array = []                   # {k: what it belongs to, a: its x above, b: below, c, s, m, in}
	var lid := 0.0
	var drop := -1.0                        # the cover falling away
	var held := -1                          # wire, 99 = the cover
	var hand := Vector2.ZERO
	var joint := Vector2.ZERO
	var revs := 0.0
	var gas := false
	var got := 0.0
	var choke := 0.0
	var running := false
	var beam := 0.0
	var _crank := 0.0
	var _puff := 0.0

	func begin() -> void:
		of = 4
		var ks := ["battery", "key", "starter", "horn"] if hard == 0 else ["battery", "key", "starter", "horn", "lamps", "fan"]
		ks.shuffle()
		var n := ks.size()
		var ord := range(n)
		ord.shuffle()
		var col := [0, 1, 2, 3] if hard == 0 else [0, 0, 3, 3, 1, 1]
		col.shuffle()
		var straight := true                 # never simply straight down
		for i in n:
			straight = straight and absi(ord[i] - i) < 2
		if straight:
			ord = range(n - 1, -1, -1)
		for i in n:
			wires.append({"k": ks[i], "a": 16.0 + (W - 32.0) * i / (n - 1), "b": 16.0 + (W - 32.0) * ord[i] / (n - 1), "c": Color(COLS[col[i]]),
				"s": randf() * 6.0, "m": (randf() - 0.5) * 26.0, "in": false})

	func task() -> String:
		return ["Pull the cover off", "Follow the wires. Twist battery and key together", "Touch the starter wire to the joint", "Give it gas. Keep the needle in the green", "She runs"][step]

	func of_kind(k: String) -> Dictionary:
		for w in wires:
			if w["k"] == k:
				return w
		return {}

	func end_of(w: Dictionary) -> Vector2:
		return Vector2(w["b"], END_Y)

	func down(p: Vector2, _i := 0) -> void:
		if step == 0:
			if p.y < 120.0:
				held = 99
				hand = p - Vector2(0, lid)
			return
		if step >= 3:
			gas = p.y > TOP
			return
		var best := 20.0
		var b := -1
		for i in wires.size():
			if wires[i]["in"]:
				continue
			var e := end_of(wires[i])
			var d := Vector2(p.x - e.x, (p.y - e.y) * 0.6).length()
			if d < best:
				best = d
				b = i
		if b >= 0:
			held = b
			hand = p
			click()

	func move(p: Vector2) -> void:
		if held == 99:
			lid = clampf(p.y - hand.y, 0.0, 130.0)
		elif held >= 0:
			hand = p

	func up() -> void:
		gas = false
		var h := held
		held = -1
		if h == 99:
			if lid > LID:
				step = 1
				drop = lid
				clunk()
				say(task())
			else:
				lid = 0.0
			return
		if h < 0:
			return
		var me: Dictionary = wires[h]
		var at := hand - Vector2(0, 8)
		if step == 2:
			if at.distance_to(joint) < 20.0:
				if me["k"] == "starter":
					me["in"] = true
					step = 3
					_sparks(joint, 8)
					clunk()
					say(task())
				else:
					_wrong(me["k"], joint)
			return
		for i in wires.size():
			var o: Dictionary = wires[i]
			if i == h or end_of(o).distance_to(at) >= 16.0:
				continue
			var two := [me["k"], o["k"]]
			if "battery" in two and "key" in two:
				me["in"] = true
				o["in"] = true
				joint = end_of(o)
				step = 2
				_sparks(joint, 4)
				good()
				say(task())
			elif "battery" in two:
				_wrong(two[0] if two[1] == "battery" else two[1], end_of(o))
			else:
				oops("No power in those two", 0)
			return

	func _sparks(p: Vector2, n: int) -> void:
		for i in n:
			puff("spark", p.x, p.y)

	func _wrong(k: String, p: Vector2) -> void:
		_sparks(p, 5)
		match k:
			"horn":
				snd("rover_horn", 1.0)
				oops("That was the horn!", 2)
			"lamps":
				beam = 0.8
				oops("That was the lights!", 1)
			"starter":
				oops("She kicked. The key wire goes first", 1)
			_:
				oops("That was only the heater", 0)

	func tick(dt: float) -> void:
		if drop >= 0.0 and drop < 140.0:
			drop += dt * 260.0
		beam = maxf(0.0, beam - dt)
		if running:
			revs += (0.34 + sin(t * 9.0) * 0.01 - revs) * minf(dt * 3.0, 1.0)
			return
		if step != 3:
			return
		choke = maxf(0.0, choke - dt)
		var on := gas and choke <= 0.0
		var b: Array = BANDS[hard]
		var rise := ([0.62, 0.75][hard] as float) * (1.05 - revs * 0.45)
		revs = clampf(revs + (rise if on else -([0.5, 0.62][hard] as float)) * dt + (randf() - 0.5) * 0.02, 0.06, 1.0)
		if revs > 0.93:
			choke = 0.7
			got = 0.0
			puff("steam", 60, 40)
			puff("steam", 70, 36)
			oops("Too much gas. She choked", 1)
		var ok: bool = revs > b[0] and revs < b[1]
		got = clampf(got + (dt / CATCH_S if ok else -dt * 0.35), 0.0, 1.0)
		_crank -= dt
		if _crank <= 0.0:
			_crank = 0.16 - 0.07 * revs
			snd("ui_release", 0.5 + revs * 0.6)
		_puff -= dt
		if ok and _puff <= 0.0:
			_puff = 0.2
			puff("steam", 58 + randf() * 20.0, 40)
		if got >= 1.0:
			running = true
			step = 4
			snd("rover_on", 1.0)
			good()
			win()

	func _x(w: Dictionary, k: float) -> float:
		var s := k * k * (3.0 - 2.0 * k)
		return lerpf(w["a"], w["b"], s) + sin(k * PI) * w["m"] + sin(k * 9.0 + w["s"]) * 3.0 * sin(k * PI)

	func _wire(i: int) -> void:
		var w: Dictionary = wires[i]
		var to := end_of(w)
		if held == i:
			to = hand - Vector2(0, 8)
		if w["in"]:
			to = joint
		var pts := PackedVector2Array()
		for q in 27:
			pts.append(Vector2(_x(w, q / 26.0) + 0.5, 26.0 + q / 26.0 * 92.0))
		for q in range(1, 11):
			var k := q / 10.0
			pts.append(Vector2(lerpf(w["b"], to.x, k * k) + 0.5, lerpf(118.0, to.y - 6.0, k)))
		for e in [[1.0, 4.0, -0.55], [0.0, 3.0, 0.0], [-1.0, 1.0, 0.4]]:
			var line := pts.duplicate()
			for q in line.size():
				line[q].x += e[0]
			g.ci.draw_polyline(line, Pix.tint(w["c"], e[2]), e[1])
		g.box(to.x - 1, to.y - 6, 3, 9, Color("e59a5c"))
		g.box(to.x - 1, to.y - 6, 1, 9, Color("ffd2a4"))

	func _thing(k: String, x: float, y: float) -> void:
		g.plate(x - 12, y - 11, 25, 23, Color("4a535b"), 0.0, int(x))
		match k:
			"battery":
				g.box(x - 8, y - 4, 17, 11, Color("22303f"))
				g.box(x - 6, y - 7, 4, 3, Color("b0b6bb"))
				g.box(x + 3, y - 7, 4, 3, Color("c6803c"))
				g.box(x - 5, y, 4, 1, PALE)
				g.box(x + 2, y, 5, 1, PALE)
				g.box(x + 4, y - 2, 1, 5, PALE)
			"key":
				g.disc(x, y, 7, Color("9aa1a7"))
				g.disc(x, y, 5, Color("2b3136"))
				g.box(x - 1, y - 4, 2, 8, Color("0d1013"))
				g.ring(x, y, 7, 1, Color("c9d0d5"))
			"starter":
				g.pipe(x - 8, y + 1, x + 4, y + 1, 11, Color("8b6a4a"))
				g.box(x + 4, y - 2, 5, 6, Color("a7aeb4"))
				for i in [-2, 0, 2]:
					g.box(x + 7, y + i, 3, 1, Color("4a5157"))
			"horn":
				for i in 9:
					g.box(x - 6 + i, y - 1 - i * 0.7, 1, 3 + i * 1.4, Color("c9a25a"))
				g.box(x - 9, y - 3, 4, 7, Color("7c848a"))
			"lamps":
				g.disc(x - 1, y, 7, Color("e9e2c4"))
				g.disc(x - 2, y - 1, 4, Color("fffbe6"))
				g.ring(x - 1, y, 7, 1, Color("8d949a"))
			_:
				for i in 4:
					var a := i * PI * 0.5 + 0.5
					g.disc(x + cos(a) * 5, y + sin(a) * 5, 3, Color("8fa3ad"))
				g.disc(x, y, 2, Color("2b3136"))

	func draw() -> void:
		g.plate(0, 0, W, TOP, Color("33393f"), 0.3, 12)
		g.box(0, 0, W, 3, Color("1a1e21"))
		if step < 3:
			_loom()
		else:
			_dash()
		if beam > 0.0:
			g.box(0, 0, W, ALL, Color(1.0, 0.965, 0.847, minf(beam, 1.0) * 0.7))

	func _loom() -> void:
		deck()
		for w in wires:
			_thing(w["k"], w["a"], 15)
		for i in wires.size():
			if i != held:
				_wire(i)
		if held >= 0 and held < wires.size():
			_wire(held)
			g.box(hand.x - 9, hand.y + 2, 19, 3, Color(0, 0, 0, 0.33))
		if step == 1 and held < 0:
			for w in wires:
				g.ring(w["b"], END_Y, 8, 1, Pix.fade(AMBER, 0.35 + 0.25 * sin(t * 4.0)))
		if step == 2:
			for i in 4:
				g.box(joint.x - 3 + i % 2, joint.y - 6 + i * 3, 6, 2, Color("ffd2a4") if i % 2 else Color("e59a5c"))
			g.ring(joint.x, joint.y, 12, 1, Pix.fade(TEAL, 0.5 + 0.3 * sin(t * 5.0)))
			if held < 0:
				g.ring(of_kind("starter")["b"], END_Y, 8, 1, Pix.fade(AMBER, 0.4 + 0.3 * sin(t * 5.0)))
		if step == 0 or drop < 140.0:
			var y := lid if step == 0 else drop
			g.plate(0, y, W, TOP + 4, paint, 0.35, 21)
			for e in [[9, 9], [162, 9], [9, 106], [162, 106]]:
				g.bolt(e[0], y + e[1], e[0])
			g.box(30, y + 22, 112, 26, Color("1d2125"))
			for i in 9:
				g.box(34 + i * 12, y + 25, 6, 20, Color("2c3237"))
			g.plate(58, y + 70, 56, 20, Color("22272b"), 0.0, 5, true)
			if step == 0:
				g.box(70, y + 78, 32, 4, AMBER)
				g.box(70, y + 78, 32, 1, Color("ffd48a"))

	## the dash: a rev gauge, and the engine behind it
	func _dash() -> void:
		deck()
		var b: Array = BANDS[hard]
		g.dial(118, 52, 36, revs, b[0], b[1])
		for i in 9:
			var a := PI * (0.8 + 1.4 * i / 8.0)
			g.line(118 + cos(a) * 29, 52 + sin(a) * 29, 118 + cos(a) * 32, 52 + sin(a) * 32, Color("4a4f53"))
		var sh := 0.0 if running or revs < 0.1 else (randf() - 0.5) * 2.0
		g.plate(12 + sh, 34, 56, 52, Color("6b6154"), 0.5, 9)
		for i in 4:
			g.box(18 + i * 12 + sh, 24 + absf(sin(t * (16.0 if running else 6.0 + revs * 10.0) + i * 1.6)) * 6.0, 7, 14, Color("9aa1a7"))
			g.box(18 + i * 12 + sh, 40, 7, 30, Color("4b443b"))
		g.disc(40 + sh, 92, 10, Color("2b3035"))
		g.ring(40 + sh, 92, 10, 2, Color("8d949a"))
		var a := t * (12.0 if running else 4.0 + revs * 9.0)
		g.line(40, 92, 40 + cos(a) * 8.0, 92 + sin(a) * 8.0, Color("c9d0d5"), 2)
		for i in 10:
			g.box(84 + i * 7, 96, 5, 6, TEAL if i < got * 10.0 else Color("1b1f23"))
		var d := 8.0 if gas else 0.0
		var c := Color("7a3f3a") if choke > 0.0 else Color("c98a2c")
		g.box(60, 188, 52, 8, INK)
		g.box(64, 128 + d, 44, 62 - d, Color("1b1f23"))
		g.plate(62, 122 + d, 48, 56, c, 0.2, 2)
		for i in 6:
			g.box(68, 130 + d + i * 8, 36, 3, Pix.tint(c, -0.4))
