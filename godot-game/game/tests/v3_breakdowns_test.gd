extends SceneTree
## Vehicles that give up on him (Grigor 2027-01-02: "vehicle breakdowns that will require minigames to fix them, such as
## changing tires and all sorts of other things that could break. They would break based on crashes and random events").
## What breaks and when (VehicleCare), every repair played through with fingers on the screen, with a part and without
## (VehicleJobs), what it does to the rover, Rook, a driver on the road, saving.
## Rules only: godot --headless --fixed-fps 30 --path . -s tests/v3_breakdowns_test.gd [-- part=care|jobs|slips|drive|mate|lent|road only=tyre]
## Stills: xvfb-run -a -s "-screen 0 1200x2600x24" godot --rendering-driver opengl3 --resolution 1179x2556 --fixed-fps 30 ... -- part=jobs shots=<dir> dpr=3
const KINDS := ["tyre", "radiator", "battery", "belt", "fuel", "brakes", "spring", "body"]
var main
var br
var b
var parts := ["care", "jobs", "slips", "drive", "mate", "lent", "road"]
var part := ""
var shots := ""
var dpr := "1"
var only := ""
var fails := 0
var f := 0
var step := 0
var t0 := 0
var todo := []
var was := {}
var n := 0
var _still := ""
var _still_n := 0
var _had := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + part + ": " + what)
	if not c:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"part": parts = [kv[1]]
			"shots": shots = kv[1]
			"dpr": dpr = kv[1]
			"only": only = kv[1]
	next()

func next() -> void:
	part = parts.pop_front()
	step = 0
	f = 0
	if main != null:
		main.free()
		main = null
	if part == "care":
		_care()
		end()
		return
	var o := {"save": "0", "time_run": "0", "folk": "0", "wx": "0", "ship": "mule", "steps": "1", "welcome": "0", "t": "10", "at": "230,-10", "rover_at": "236,-10", "squad": "pick", "dpr": dpr, "breaks": "1"}
	if part == "mate":
		o["squad"] = "all"
	if part == "road":
		o.merge({"folk": "1"}, true)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	RenderingServer.render_loop_enabled = false

func go(k: int) -> void:
	step = k
	t0 = f

func end() -> void:
	part = ""
	if parts.is_empty():
		print("DONE fails=%d" % fails)
		quit(1 if fails else 0)
	else:
		next.call_deferred()

func snap(nm: String) -> void:
	if shots != "" and _still == "" and not _had.has(nm):
		_had[nm] = true
		_still = nm
		_still_n = f
		paused = true
		RenderingServer.render_loop_enabled = true

func _process(_d) -> bool:
	f += 1
	if part in ["", "care"] or f < 50:
		return false
	br = main.play.breaks
	b = br.bench
	if _still != "":
		t0 += 1
		if f - _still_n < 5:
			return false
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, _still])
		_still = ""
		paused = false
		RenderingServer.render_loop_enabled = false
	call("_" + part)
	return false

# ------------------------------------------------------------------ the numbers
func _care() -> void:
	var c := VehicleCare.new(VehicleCare.kit(4))
	ok(c.parts.size() == 11 and c.drive()["top"] == 1.0 and c.drive()["runs"] and c.drive()["grip"].size() == 4, "a sound car loses nothing")
	ok(c.knock(3.0, Vector2(1, 0)) == 0.0 and c.news.is_empty(), "a bump is a bump")
	for k in [["a flat front right tyre", "tyre_1"], ["a boiling radiator", "radiator"], ["a snapped belt", "belt"], ["a blocked fuel line", "fuel"], ["a broken spring", "spring"], ["a bent arch", "body"]]:
		c.all_new()
		c.give(k[1])
		c.heat = 1.0
		ok(c.drive()["top"] < 0.7 and c.drive()["runs"], "%s: %d %% of her speed is left" % [k[0], roundi(c.drive()["top"] * 100)])
	c.all_new()
	c.give("tyre_1")
	ok(c.drive()["steer_pull"] > 0.05 and c.drive()["grip"][1] < 0.5 and c.drive()["drag"][1] > 3.0 and c.name_of("tyre_1") == "Front right tyre", "and she pulls to that side")
	c.give("battery")
	c.give("brakes")
	ok(not c.drive()["runs"] and c.drive()["brake"] < 0.5, "no battery, no start; air in the brakes, hardly a brake")
	var d = JSON.parse_string(JSON.stringify(c.state()))
	var e := VehicleCare.new(VehicleCare.kit(4))
	e.load_state(d)
	ok(e.faults.size() == 3 and absf(e.parts["tyre_1"] - c.parts["tyre_1"]) < 0.001, "it is saved and read again")
	c.mend("tyre_1", 1.0, true, true)
	ok(not c.faults.has("tyre_1") and c.hand.has("tyre_1"), "mended by hand")
	# how often: a hundred long drives each
	for r in [["on the road", 0.1], ["over open land", 0.5]]:
		var m := 0.0
		var broke := 0
		var warned := 0
		for i in 100:
			var q := VehicleCare.new(VehicleCare.kit(6))
			q.rng.seed = i
			q._next = q._draw()
			while q.odo < 30000.0:
				q.roll(10.0, r[1], 0.6, 0.7)
				for z in q.news:
					if z[0] == "warn": warned += 1
					if z[0] == "broke":
						broke += 1
						q.mend(z[1], 1.0, true)
				q.news.clear()
			m += q.odo
		ok(m / broke > 6000.0 and m / broke < 30000.0 and warned > broke * 0.5, "%s something gives every %.1f km, %d of %d with a sign before" % [r[0], m / broke / 1000.0, warned, broke])
	var hits := {}
	for v in [6.0, 9.0, 12.0, 16.0]:
		var k := 0
		for i in 200:
			var q := VehicleCare.new(VehicleCare.kit(6))
			q.rng.seed = i
			q.knock(v, Vector2(1, 0))
			k += q.faults.size()
		hits[v] = k / 200.0
	ok(hits[6.0] < 0.3 and hits[9.0] > hits[6.0] and hits[12.0] > hits[9.0] and hits[16.0] >= 1.9, "the harder the hit, the more breaks: %s" % hits)
	var back := VehicleCare.new(VehicleCare.kit(6))
	back.knock(17.0, Vector2(-1, 0))
	ok(not back.faults.has("radiator") and not back.faults.has("tyre_0"), "a hit from behind leaves the nose alone: %s" % [back.faults.keys()])

# ------------------------------------------------------------------ fingers
func press(p: Vector2, i := 7) -> void: main.hud._down(i, b.view.screen_of(p))
func drag(p: Vector2, i := 7) -> void: main.hud._move(i, b.view.screen_of(p))
func lift(p: Vector2, i := 7) -> void: main.hud._up(i, b.view.screen_of(p))
func tap(p: Vector2) -> void:
	press(p)
	lift(p)

func tap_row(id: String) -> bool:
	for r in b.view.layout()["rows"]:
		if r["o"]["id"] == id and not r["o"]["off"]:
			main.hud._down(7, r["r"].get_center())
			main.hud._up(7, r["r"].get_center())
			return true
	return false

func stroke(j) -> void:
	press(Vector2(122, 132 + 48 * j.stroke)); drag(Vector2(122, 182)); drag(Vector2(122, 131)); lift(Vector2(122, 131))

## one frame of a player who knows what to do
func play_one() -> void:
	var j = b.job
	n += 1
	if not b.swap.is_empty():
		var sw: Dictionary = b.swap
		if sw["st"] == 0:
			press(sw["to"]); drag(sw["to"] + Vector2(-20, 30)); drag(Vector2(90, 150)); lift(Vector2(90, 150))
		else:
			press(Vector2(86, 159)); drag(sw["to"] + Vector2(0, 8)); lift(sw["to"] + Vector2(0, 8))
		return
	match VehicleCare.sort_of(b.id):
		"tyre":
			if j.fit:
				match j.step:
					0, 3:
						var i: int = j.on
						var o := Vector2(0, j.DROP) if j.step == 0 else Vector2(0, -j.lift * 12.0)
						if i < 0:
							i = j.STAR[j.tight] if j.step == 3 else range(5).filter(func(x): return j.nuts[x] < 1.0)[0]
							was["a"] = 0.0
							press(j.nut_at(i) + o)
							drag(j.nut_at(i) + o + Vector2(30, 0))
							return
						was["a"] += (-0.25 if j.step == 0 else 0.25)
						drag(j.nut_at(i) + o + Vector2.from_angle(was["a"]) * 30.0)
						if j.on < 0: lift(Vector2(90, 150))
					1:
						if j.lift < 0.7: stroke(j)
					2:
						var c: Vector2 = j.C - Vector2(0, j.lift * 12.0)
						if j.off == 0:
							press(c); drag(c + Vector2(0, 60)); lift(c + Vector2(0, 60))
						else:
							press(Vector2(86, 160)); drag(c + Vector2(0, 10)); lift(c + Vector2(0, 10))
			else:
				match j.step:
					0:
						if n < 4: press(Vector2(112, 160))
						var a := -3.0 + n * 0.05
						drag(j.hole_at() if j.wet > 0.02 else j.C + Vector2.from_angle(a) * 37.0)
					1:
						lift(j.hole_at())
						press(j.hole_at()); drag(j.hole_at() + Vector2.from_angle(j.hole) * 30.0); lift(j.hole_at())
					2:
						if not j.held: press(Vector2(86, 170))
						elif j.plug > 0.7: lift(Vector2(86, 170))
					3: stroke(j)
		"radiator":
			match j.step:
				0:
					if j.from == Vector2.INF:
						was["a"] = 0.0
						press(j.CAP + Vector2(20, 0))
						return
					if j.open < 0.6 or j.hot <= 0.14:
						was["a"] -= 0.1
					drag(j.CAP + Vector2.from_angle(was["a"]) * 20.0)
				1:
					if j.from == Vector2.INF: press(Vector2(150, 60))
					drag(Vector2(160 if n % 2 else 120, 60))
				2:
					if not j.held and j.flow <= 0.0: press(Vector2(112, 166))
					elif j.held and j.level > j.mark - 0.05: lift(Vector2(112, 166))
		"battery":
			if j.step < 2:
				var i := 0 if j.crust[0] > 0 else 1
				press(j.POST[i]); drag(j.POST[i] + Vector2(9, 0)); drag(j.POST[i] + Vector2(-9, 0)); lift(j.POST[i])
			elif j.step == 2:
				var i := 0 if not j.on[0] else 1
				press(j.HOME[i]); drag(j.POST[i]); lift(j.POST[i])
			else:
				if j.from == Vector2.INF: press(j.WHEEL + Vector2(29, 0)); n = 0
				drag(j.WHEEL + Vector2.from_angle(n * 0.5) * 29.0)
		"belt":
			if j.step == 0:
				if j.at == Vector2.INF: press(j.P[j.way[0]])
				elif j.n < 6: drag(j.P[j.way[j.n % 5]])
			else:
				if not j.on: press(Vector2(24 + 124 * j.pull, 169))
				drag(Vector2(24 + 124 * clampf(j.pull + (0.65 - j._tension()) * 0.3, 0, 1), 169))
		"fuel":
			match j.step:
				0:
					for i in 6:
						if not j.seen.has(i) and not (j.seen.has(j.clog) and j.seen.has(j.clog + 1)):
							tap(j.J[i])
							return
					tap(j._mid(j.clog))
				1:
					if not j.held: press(Vector2(100, 158))
					drag(Vector2(80 if n % 2 else 120, 158))
				2:
					if j.held: lift(Vector2(86, 158))
					elif j.bulb >= 0.95: press(Vector2(86, 158))
		"brakes":
			if j.foot < 0 and j.pedal <= 0.0 and not j.gave: press(j.PEDAL, 7)
			elif j.foot >= 0 and j.key < 0 and j.pedal > 0.25 and not j.gave: press(j.SCREW, 8)
			elif j.key >= 0 and (j.pedal > 0.85 or j.air <= 0.0): lift(j.SCREW, 8)
			elif j.key < 0 and j.gave and j.screw <= 0.0: lift(j.PEDAL, 7)
		"spring":
			match j.step:
				0:
					if not j.on: press(Vector2(140, 188))
					drag(Vector2(140, 188 - 60 * j.want))
				1:
					press(Vector2(j.EYE.x + 57 - 48 * j.pin, j.EYE.y - 6)); drag(Vector2(40, j.EYE.y - 6)); lift(Vector2(40, 60))
				2:
					var i := 0 if j.nuts[0] <= j.nuts[1] else 1
					press(j.nut_at(i))
					for q in 6: drag(j.nut_at(i) + Vector2.from_angle(q * 0.4) * 30.0)
					lift(j.nut_at(i))
		"body":
			if j.step < 3:
				if n % 6 == 0:
					for i in 3:
						if absf(j.out[i]) > 0.12:
							var d := Vector2.from_angle(j.A[i])
							var p: Vector2 = j.C + d * (j.R + j.bow(j.A[i]) + 10.0)
							press(p); drag(p + d * 20.0 * (0.4 - j.out[i])); lift(p)
							return
			elif j._ring() > 0.9:
				tap(Vector2(86, 158))

func stand(id: String) -> void:
	b.close()
	main._auto.clear()
	main.hud.close_stack()
	main.hud.close_ring()
	var at: Vector3 = br.part_at(id)
	var c: Vector3 = main.rover.position
	var d := (Vector3(at.x, 0, at.z) - Vector3(c.x, 0, c.z))
	main.captain.position = at + d.normalized() * 1.0
	main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)
	main.rig.snap()

func id_of(kind: String) -> String:
	return "tyre_0" if kind == "tyre" else kind

func _jobs() -> void:
	match step:
		0:
			for k in KINDS:
				if only == "" or only == k:
					todo.append([k, true])
					todo.append([k, false])
			go(1)
		1:
			if todo.is_empty():
				end()
				return
			stand(id_of(todo[0][0]))
			go(2)
		2:
			if f - t0 < 5: return
			var id := id_of(todo[0][0])
			var it: String = VehicleCare.info(id)["spare"]
			br.care.all_new()
			br.care.give(id)
			br.care.parts[id] = 0.3
			while br._use(it): pass
			main.play.kit.rover_box.add(it, 1)
			n = 0
			was = {}
			var mk: Array = main.play.markers().filter(func(m): return m["key"] == "brk_rover_" + id)
			ok(mk.size() == 1 and mk[0]["tone"] == "bad", "%s: her mark is there" % id)
			main.hud._mark_open("brk_rover_" + id)
			ok(b.on() and b.mode == "info" and b.id == id and main.hud.hands() == b.view, "%s: a tap opens it" % id)
			go(3)
		3:
			var id := id_of(todo[0][0])
			if f - t0 < 10: return
			if f - t0 == 10:
				var card: Rect2 = b.view.rect("card")
				ok(Rect2(Vector2.ZERO, main.hud.vsize()).encloses(card) and b.effects().size() == 2, "it fits on the screen (%s)" % card)
				snap("info_" + id)
				return
			if f - t0 == 11:
				ok(tap_row("fit" if todo[0][1] else "serve"), "%s: the row %s can be tapped" % [id, "fit" if todo[0][1] else "serve"])
				return
			if f - t0 > 30 * 70:
				ok(false, "%s: not done in 70 s (step %d of %d, %s, %d slips, last %s)" % [todo[0], b.job.step if b.job else -1, b.job.of if b.job else -1, b.mode, b.job.slips if b.job else -1, b.job.slip_says if b.job else ""])
				todo.pop_front()
				go(1)
				return
			if b.mode == "work":
				var tag := "%s_%s_%s" % [id, "fit" if todo[0][1] else "serve", "swap" if not b.swap.is_empty() else str(b.job.step)]
				if shots != "" and not _had.has("w_" + tag) and was.get("s", "") == tag and f - int(was["sf"]) > 7:
					snap("w_" + tag)
					return
				if was.get("s", "") != tag:
					was["s"] = tag
					was["sf"] = f
				if f % 2 == 0: play_one()
				if f == t0 + 40 and todo[0][1]:
					ok(main.cs.act == "work" or main.hud.hands() != null, "he is at it")
				return
			if b.mode != "end":
				ok(false, "%s: closed on the way (%s)" % [id, b.mode])
				todo.pop_front()
				go(1)
				return
			var want := 1.0 if todo[0][1] else 0.78
			var left: int = br.stock(VehicleCare.info(id)["spare"])
			ok(b.job.slips == 0 and absf(br.care.parts[id] - want) < 0.01 and not br.care.faults.has(id) and left == (0 if todo[0][1] else 1),
				"%s %s: done in %.0f s, %d slips %s, %.2f, %d left" % [id, "with a part" if todo[0][1] else "without one", (f - t0) / 30.0, b.job.slips, b.job.slip_says, br.care.parts[id], left])
			if shots != "" and not _had.has("end_" + id):
				snap("end_" + id)
				return
			b.choose("done")
			b.close()
			todo.pop_front()
			go(1)

## what goes wrong costs a little and never stops him
func _slips() -> void:
	stand("battery")
	var r: Dictionary = br._rover
	br.care.all_new()
	br.care.give("battery")
	br.open(r, "battery")
	b.choose("serve")
	var j = b.job
	j.crust = [0.0, 0.0]
	j.step = 2
	press(j.HOME[1]); drag(j.POST[1]); lift(j.POST[1])
	ok(j.slips == 1 and not j.on[1], "black first: %s" % j.slip_says)
	press(j.HOME[0]); drag(j.POST[1]); lift(j.POST[1])
	ok(j.slips == 2, "red on the wrong post: %s" % j.slip_says)
	ok(absf(b.aim() - 0.73) < 0.001, "it costs a little: %.2f" % b.aim())
	b.back()
	ok(b.mode == "info" and br.care.faults.has("battery"), "walking away costs nothing and mends nothing")
	b.close()
	br.open(r, "radiator")
	b._set_job(true, false)
	b.mode = "work"
	j = b.job
	j.open = 1.5
	j.tick(0.1)
	ok(j.slips == 1 and j.open == 0.0, "the cap off while she boils: %s" % j.slip_says)
	b.close()
	ok(b.play(ShipJobs.make("tank"), "A lock") == null and b.mode == "work" and b.alone, "a job by itself opens in the same window (locks, wires)")
	b.back()
	ok(not b.on(), "and its X closes it")
	main.ui_press("p:brk:check")
	ok(b.on() and b.id == "battery", "REPAIRS opens what is worst")
	b.choose("next")
	ok(b.on() and b.id != "battery", "and goes on to the next part")
	b.close()
	var t = main.play.testing
	ok(t._ship_rows().any(func(q): return q.get("id", "") == "brk:tyre"), "the test menu can break her")
	t.press("brk:none")
	ok(br.care.sound(), "and mend her")
	var c: Dictionary = JSON.parse_string(JSON.stringify(br.save_state()))
	br.care.give("belt")
	br.load_state(c)
	ok(br.care.sound() and br.stocked, "saved and read")
	ok(main.play.kit.rover_box.count("tyre") == 1 and main.play.kit.rover_box.count("belt") == 1, "a spare wheel and a belt ride in her box")
	end()

# ------------------------------------------------------------------ at the wheel
func _drive() -> void:
	var rv = main.rover
	match step:
		0:
			br.care.all_new()
			rv.get_in(true)
			go(1)
		1:
			if f - t0 < 90: return
			ok(rv.driving, "he has the wheel")
			ok(absf(br.top() - 1.0) < 0.01, "sound, she has all her speed")
			was["full"] = rv._top()
			br.care.give("tyre_0")
			ok(rv._top() < was["full"] * 0.7, "a flat: %.1f of %.1f m/s" % [rv._top(), was["full"]])
			go(2)
		2:
			if f - t0 < 60: return
			ok(br.sag.x > 0.02, "and she hangs to that side (%.3f)" % br.sag.x)
			ok(br.care.news.is_empty(), "it was told")
			br.care.all_new()
			br.care.give("battery")
			rv.speed = 8.0
			go(3)
		3:
			main._stick = Vector2(0, 1)
			if f - t0 < 120: return
			ok(absf(rv.speed) < 0.3, "no battery: she rolls out and stands (%.2f)" % rv.speed)
			main._stick = Vector2.ZERO
			br.care.all_new()
			was["n"] = br.care.news.size()
			rv.speed = 0.0
			br._v = 16.0                           # (from 16 m/s to nothing in one frame, as a rock does it)
			br._p = Vector2(rv.position.x, rv.position.z)
			br._quiet_m = 0.0
			br._feel(rv, br._p, 0.1, 0.03)
			ok(br.care.faults.size() == 2, "a rock at 58 km/h: %s" % [br.care.faults.keys()])
			br._v = 16.0
			br._feel(rv, br._p, 0.1, 0.03)
			ok(br.care.faults.size() == 2, "straight after, nothing more breaks")
			br.care.all_new()
			br._quiet_m = 0.0
			br.care.chance = true
			ok(br._tick_spot(1.0, Vector2(0, 0)) == false, "nothing gives by itself in Halden")
			br._tick = 0.0
			ok(br._tick_spot(1.0, Vector2(700, 300)) == true, "out there it may")
			br.care.give("radiator")
			br.care.give("tyre_1")
			go(4)
		4:
			main._stick = Vector2(0.2, -1)
			if f - t0 < 90: return
			if f - t0 == 90:
				ok(br._fx.has("steam"), "and a boiling radiator steams")
				snap("rover_steam")
				return
			main._stick = Vector2.ZERO
			end()

# ------------------------------------------------------------------ Rook
func _mate() -> void:
	match step:
		0:
			main.play.crew.press("crew_team:Rook") if main.play.crew.has_method("press") else null
			main.play.testing.squad_here()
			br.care.all_new()
			br.care.give("tyre_0")
			stand("tyre_0")
			go(1)
		1:
			if f - t0 == 1:
				br.care.give("radiator")
				br.care.heat = 1.0
			if f - t0 < 90: return
			if f - t0 == 90:
				snap("rover_flat")
				return
			br.care.mend("radiator", 1.0, true, true)
			main.play.press("brk:open:rover:tyre_0")
			var o: Array = b.options().filter(func(q): return q["id"] == "mate")
			ok(o.size() == 1, "somebody can do it for him: %s" % [b.options().map(func(q): return q["label"])])
			if o.is_empty():
				end()
				return
			b.choose("mate")
			ok(br.mate_at() == "tyre_0" and b.tell != "", "told: %s" % b.tell)
			b.close()
			go(2)
		2:
			if br.care.faults.has("tyre_0") and f - t0 < 30 * 60: return
			ok(not br.care.faults.has("tyre_0") and absf(br.care.parts["tyre_0"] - 0.95) < 0.02 and main.play.kit.rover_box.count("tyre") == 0, "done after %.0f s: %.2f" % [(f - t0) / 30.0, br.care.parts["tyre_0"]])
			ok(br.mate_at() == "", "and off again")
			end()

# ------------------------------------------------------------------ a car he has taken (V3Breakdowns.join)
func _lent() -> void:
	match step:
		0:
			var c := VehicleCare.new(VehicleCare.kit(4))
			var q: Vector2 = br.cap2() + Vector2(1.2, 0)
			was["still"] = true
			br.join({"who": "rally_1", "care": c, "name": "Rally car", "paint": Color("4f7a8a"), "at": func(_p): return Vector3(q.x, 1.0, q.y), "still": func(): return was["still"]})
			c.give("radiator")
			main.play.kit.pack.add("coolant", 1)
			go(1)
		1:
			if f - t0 < 30: return
			var c: VehicleCare = br.rides["rally_1"]["care"]
			ok(c.news.is_empty() and br._fx.has("rally_1:steam"), "told, and she steams")
			ok(br.markers().any(func(m): return m["key"] == "brk_rally_1_radiator"), "the mark is on her")
			was["still"] = false
			ok(br.markers().is_empty(), "not while she rolls")
			was["still"] = true
			main.play.press("brk:open:rally_1:radiator")
			ok(b.on() and b.stock() >= 1, "opened, his own spares: %d" % b.stock())
			ok(not b.options().any(func(o): return o["id"] == "mate"), "Rook keeps to the rover")
			was["had"] = br.stock("coolant")
			br.hands_done(b.ride, "radiator", 1.0, true, true)
			ok(not c.faults.has("radiator") and br.stock("coolant") == was["had"] - 1 and br.care.parts["radiator"] < 1.0, "mended, and only she")
			b.close()
			br.leave("rally_1")
			ok(br.rides.is_empty() and not br._fx.has("rally_1:steam"), "and gone")
			end()

# ------------------------------------------------------------------ Juna's flat tyre
func _road() -> void:
	var e = main.play.encounters
	match step:
		0:
			if not main.play.people._bound: return
			var k := RoadKits.kit("juna")
			main.play.story.f["juna_n"] = 1            # (her second time out: the tyre)
			e.next = INF
			var way: FollowRoad = e.traffic().round_of(k["ride"])["way"]
			for i in 60:
				var s := way.length * (0.1 + i * 0.013)
				var h := way.at(s)
				if V3Encounters.town_near(h, 200.0) != "": continue
				way.s = fposmod(s + way.length * 0.5, way.length)
				e._dir = (way.at(s + 3.0) - h).normalized()
				main.captain.position = Vector3(h.x, main.ground.height_at(h.x, h.y), h.y)
				if e._break_down(k, h): break
			ok(e.cur.get("id", "") == "juna", "Juna has broken down")
			if e.cur.is_empty():
				end()
				return
			main.captain.position = Vector3(e.cur["at"].x + 9.0, 0, e.cur["at"].y + 9.0)
			main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)
			main.rig.snap()
			go(1)
		1:
			if not e.cur.has("f") and f - t0 < 30 * 30: return
			ok(e.cur.get("part", "") == "tyre", "her second trouble is a tyre: %s" % [e.cur.get("part", "")])
			ok(br.road_ride().is_empty(), "no hands on it before she agrees")
			var at: Vector3 = e.help_at()
			main.captain.position = Vector3(at.x, 0, at.z) + Vector3(e.cur["look"].x, 0, e.cur["look"].y) * -1.5 + Vector3(0.8, 0, 0)
			main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)
			main.rig.snap()
			main.play.encounters.event({"id": "juna"}, ["fix"])
			go(2)
		2:
			if f - t0 < 20: return
			var mk: Array = main.play.markers().filter(func(m): return m["key"].begins_with("brk_juna"))
			ok(mk.size() == 1, "then the mark is on her truck")
			snap("road")
			main.hud._mark_open(mk[0]["key"])
			ok(b.on() and b.options().size() == 1 and not b.options()[0]["off"], "her own spare wheel: %s" % [b.options().map(func(q): return q["label"])])
			was["left"] = e.cur["left"]
			was["cr"] = main.play.jobs.credits
			go(3)
		3:
			if f - t0 < 60: return
			ok(e.cur["left"] == was["left"], "she waits while his hands are in it")
			b.choose("fit")
			b.job.win()
			b._listen(0)
			ok(b.mode == "end" and main.play.jobs.credits == was["cr"] + 10, "clean work is worth 10 credits more")
			b.choose("done")
			b.close()
			go(4)
		4:
			if e.cur.get("st", "") == "fix" and f - t0 < 300: return
			ok(e.cur.get("st", "") in ["go", "done"] and main.play.jobs.credits == was["cr"] + 30, "she drives on, and pays as ever")
			end()
