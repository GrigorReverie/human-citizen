extends SceneTree
## Taking the trucks and pickups that stand about (Grigor 2027-01-02: "I want the vehicles that are in game to be able to be
## driver by my character too. Maybe I need to be able to unlock with a mini game and then Hotwire with another mini game to
## be innitially able to start using it"). The door and the wires are played through with fingers on the screen, small and big;
## in, off down the road, out; the squad along; slips, heads and the owner; Rook; the keys lent; seen taking her and bringing
## her back; a driver waved down; saving.
## Rules: godot --headless --fixed-fps 30 --path . -s tests/v3_rides_test.gd [-- part=take|truck|slips|owner|rook|lend|blame|lift|save|own]
## Stills: xvfb-run -a -s "-screen 0 1200x2600x24" godot --rendering-driver opengl3 --resolution 1179x2556 --fixed-fps 30 ... -- part=take shots=<dir> dpr=3
var main
var w                                  # V3Rides
var b                                  # RideBench
var parts := ["take", "truck", "slips", "owner", "rook", "lend", "blame", "lift", "save", "own"]
var part := ""
var shots := ""
var dpr := "1"
var fails := 0
var f := 0
var step := 0
var t0 := 0
var q := {}
var r := {}
const AT := {"take": "134,-13", "truck": "139,-20", "slips": "86,-9", "owner": "134,-13", "rook": "86,-9", "lend": "134,-13", "blame": "134,-13", "lift": "110,-14", "save": "290,-82", "own": "52,8"}
const OF := {"take": "h_tools", "truck": "h_trader", "slips": "h_crates", "owner": "h_tools", "rook": "h_crates", "lend": "h_tools", "blame": "h_tools", "lift": "h_tools", "save": "x_drums", "own": "rally"}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + part + ": " + what)
	if not c:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"part": parts = Array(kv[1].split(","))
			"shots": shots = kv[1]
			"dpr": dpr = kv[1]
	next()

func next() -> void:
	part = parts.pop_front()
	step = 0
	f = 0
	t0 = 0
	q = {}
	if main != null:
		main.free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "1", "wx": "0", "welcome": "0", "steps": "1", "t": "1" if part == "owner_night" else "10", "at": AT[part], "dpr": dpr})
	root.add_child(main)
	RenderingServer.render_loop_enabled = false

func go(n: int) -> void:
	step = n
	t0 = f

func s() -> float:
	return (f - t0) / 30.0

func end() -> void:
	part = ""
	if parts.is_empty():
		print("DONE fails=%d" % fails)
		quit(1 if fails else 0)
	else:
		next.call_deferred()

var _still := ""
var _still_n := 0
var _had := {}

func snap(nm: String) -> void:
	if shots != "" and _still == "" and not _had.has(nm):
		_had[nm] = true
		_still = nm
		_still_n = f
		paused = true
		RenderingServer.render_loop_enabled = true

func art(p: Vector2) -> Vector2:
	return b.view.screen_of(p)

func press(p: Vector2) -> void:
	main.hud._down(7, art(p))

func drag(p: Vector2) -> void:
	main.hud._move(7, art(p))

func lift(p: Vector2) -> void:
	main.hud._up(7, art(p))

func ids() -> Array:
	return main.ui_actions().map(func(a): return a["id"])

func near_him(at: Vector2) -> void:
	main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
	main.rig.snap()

## one frame of somebody who knows how
var _fing := Vector2.ZERO
var _down := false
var _touch := Vector2.ZERO
func lock_one(slow := 0.28) -> void:
	var j = b.job
	if j.done:
		if _down:
			lift(_fing)
		_down = false
		return
	if not j._held:
		if _down:
			lift(_fing)
		_fing = Vector2(86, 160)
		press(_fing)
		_down = true
		return
	var l: Vector2 = j.goal()
	var d := Vector2.ZERO
	if j.hooked:
		d.y = -slow
	elif absf(j.at.x - l.x) > 2.0:
		if j.at.y > 56.0:
			d.y = -3.0
		else:
			d.x = clampf(l.x - j.at.x, -4.0, 4.0)
	elif j.at.y < l.y + 8.0 and not q.get("low", false):
		d.y = 2.5
		if j.at.y + 2.5 >= l.y + 8.0:
			q["low"] = true
	else:
		d.y = -1.0
	if j.hooked:
		q["low"] = false
	_fing += d
	drag(_fing)

func wires_one() -> void:
	var j = b.job
	match j.step:
		0:
			press(Vector2(86, 60)); drag(Vector2(86, 110)); lift(Vector2(86, 110))
		1:
			var a: Vector2 = j.end_of(j.of_kind("battery"))
			var c: Vector2 = j.end_of(j.of_kind("key")) + Vector2(0, 8)
			press(a); drag(c); lift(c)
		2:
			var a: Vector2 = j.end_of(j.of_kind("starter"))
			press(a); drag(j.joint + Vector2(0, 8)); lift(j.joint + Vector2(0, 8))
		3:
			var want: float = (RideJobs.Wires.BANDS[j.hard][0] + RideJobs.Wires.BANDS[j.hard][1]) * 0.5
			if j.revs < want and not j.gas:
				press(Vector2(86, 150))
			elif j.revs > want and j.gas:
				lift(Vector2(86, 150))
		_:
			if j.gas:
				lift(Vector2(86, 150))

## whoever is with him, at his side
func _bring() -> void:
	main.play.press("crew_all:follow")
	var i := 0
	for n in main.play.crew.members():
		var c: Dictionary = main.play.crew.members()[n]
		c["node"].global_position = w._p3(w._cap() + Vector2.from_angle(i * 0.9) * 3.5)
		i += 1
	print("CREW ", main.play.crew.members().keys(), " ", main.play.crew.orders)

## the stick, on the screen
func stick(v: Vector2) -> void:
	main._stick_id = 99 if v != Vector2.ZERO else -1
	main._stick = v

## along the street of Halden (z -15.5), or toward `to`
func along(x: float, line := -15.5) -> void:
	var d := Vector2(x, clampf((line - r["at"].y) * 0.16, -1.2, 1.2)).normalized()
	var c: Basis = main.rig.camera.global_basis
	var u := Vector2(c.x.x, c.x.z).normalized()
	var v := Vector2(-c.z.x, -c.z.z).normalized()
	stick(Vector2(d.dot(u), d.dot(v)))

func _process(_d: float) -> bool:
	if _still != "":
		if f < _still_n + 4:
			f += 1
			return false
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, _still])
		print("SHOT ", _still)
		_still = ""
		paused = false
		RenderingServer.render_loop_enabled = false
		f = _still_n + 1
		return false
	f += 1
	if part == "" or main == null:
		return false
	if f == 1:
		return false
	if f == 30:
		w = main.play.rides
		b = w.bench
		r = w.of_id(OF[part])
		ok(r.get("node") != null, "she stands there")
		if part != "lift":
			near_him(w.door(r) + (w.door(r) - r["at"]).normalized() * 1.2)
		if part == "take":
			_bring()
		if part == "rook":
			_bring()
	if f < 45:
		return false
	if f > 30 * 150:
		ok(false, "stuck at step %d" % step)
		end()
		return false
	call("_" + part)
	return false

# ------------------------------------------------------------------
func _take() -> void:
	if step == 8 and f % 2 == 0 and w.body != null:          # a finger on the handbrake
		if not main.hud.held("p:ride:brake") and main.hud._find("p:ride:brake").has("c"):
			main.hud._down(5, main.hud._find("p:ride:brake")["c"])
			q["hand"] = main.hud.held("p:ride:brake")
	match step:
		0:
			ok("p:ride:unlock" in ids(), "a button to unlock her: %s" % [ids()])
			ok(main._solid(Vector3(r["at"].x, main.ground.height_at(r["at"].x, r["at"].y), r["at"].y)), "she is solid")
			snap("1-beside")
			w._look = 0.0
			q["watched"] = not w._watched(r).is_empty()
			if q["watched"]:
				w.press("ride:unlock")
				ok(not b.on(), "the owner stands there: no")
				var o: Dictionary = w.owner_of(r)
				o["folk"]["p"] = r["at"] + Vector2(-60, -8)
			go(1)
		1:
			if not b.on() and s() > 0.1 and not main.auto_busy():
				w.press("ride:unlock")
				go(2)
		2:
			if b.on():
				ok(b.what == "lock", "the lock opens up")
				go(3)
			elif s() > 12.0:
				ok(false, "never got to the door")
				end()
		3:
			if s() > 0.5:
				if b.on() and b.what == "lock":
					lock_one()
					if b.job.hooked:
						snap("2-lock")
				else:
					ok(r["open"], "the lock gives (%.0f s)" % s())
					ok(r["stir"] == 0, "and nobody heard")
					go(4)
		4:
			if w.cur == r and not main.auto_busy():
				ok(not main.captain.visible, "he sits in her")
				ok("p:ride:wires" in ids() and "p:ride:out" in ids(), "wires and out: %s" % [ids()])
				ok(not w.driving(), "she does not run yet")
				snap("3-seat")
				go(5)
			elif s() > 12.0:
				ok(false, "never got in")
				end()
		5:
			if s() > 0.2:
				w.press("ride:wires")
				ok(b.on() and b.what == "wires", "the wires open up")
				go(6)
		6:
			if b.on():
				if s() > 0.5:
					if b.job.step == 1:
						snap("4-wires")
					if b.job.step == 3 and b.job.got > 0.4:
						snap("5-catch")
					if int(s() * 30) % 6 == 0 or b.job.step == 3:
						wires_one()
			else:
				ok(r["hot"] and w.driving(), "she runs (%.0f s)" % s())
				ok(not main._solid(Vector3(r["at"].x, main.ground.height_at(r["at"].x, r["at"].y), r["at"].y)), "no longer in her own way")
				ok(w.riders.size() > 0, "%d of the squad come along" % w.riders.size())
				q["from"] = r["at"]
				q["top"] = 0.0
				q["jump"] = 0.0
				q["last"] = r["at"]
				go(7)
		7:
			if s() > 8.0:
				along(-1.0)
			q["top"] = maxf(q["top"], w.body.speed)
			q["jump"] = maxf(q["jump"], (r["at"] as Vector2).distance_to(q["last"]))
			q["last"] = r["at"]
			if s() > 12.0:
				snap("6-drive")
			if s() > 20.0:
				stick(Vector2.ZERO)
				ok((r["at"] as Vector2).distance_to(q["from"]) > 25.0, "drove %.0f m, top %.1f m/s" % [(r["at"] as Vector2).distance_to(q["from"]), q["top"]])
				ok(q["jump"] < 1.0, "no jumps (%.2f m)" % q["jump"])
				var inn := 0
				for n in w.riders:
					inn += 1 if w.riders[n]["st"] == "in" else 0
				ok(inn > 0, "%d sit in her" % inn)
				go(8)
		8:
			if absf(w.body.speed) < 0.1:
				ok(q.get("hand", false), "the handbrake holds under his finger (%.1f s to a stand)" % s())
				main.hud._up(5, main.hud._find("p:ride:brake")["c"])
				w.press("ride:out")
				go(9)
			elif s() > 8.0:
				ok(false, "she does not stop")
				end()
		9:
			if s() > 3.0:
				ok(main.captain.visible and w.cur.is_empty(), "he is out")
				ok(not main._solid(main.captain.position), "and not inside anything")
				ok(w._gap(r, w._cap()) < 2.0, "beside her (%.1f m)" % w._gap(r, w._cap()))
				ok(main._solid(Vector3(r["at"].x, main.ground.height_at(r["at"].x, r["at"].y), r["at"].y)), "she is solid again")
				ok("p:ride:in" in ids(), "and open to him: %s" % [ids()])
				snap("7-out")
				go(10)
		10:
			if s() > 4.0:
				ok(w.riders.is_empty(), "everybody is out")
				w.press("ride:in")
				go(11)
		11:
			if w.driving():
				ok(not b.on(), "she starts without the wires now (%.1f s)" % s())
				end()
			elif s() > 10.0:
				ok(false, "she does not start again")
				end()

func _truck() -> void:
	match step:
		0:
			w.owner_of(r)["folk"]["p"] = r["at"] + Vector2(40, 8)
			b.open(r, "lock")
			ok(b.job.hard == 1 and b.job.of == 4, "a big truck has two levers")
			go(1)
		1:
			if s() > 0.5:
				if b.on() and b.what == "lock":
					lock_one()
					if b.job.step == 2:
						snap("truck-lock")
				else:
					ok(r["open"], "both levers up (%.0f s)" % s())
					go(2)
		2:
			if w.cur == r:
				ok(true, "in the cab")
				w.press("ride:wires")
				ok(b.job.wires.size() == 6, "six wires, two and two alike")
				go(3)
			elif s() > 12.0:
				ok(false, "never got in")
				end()
		3:
			if b.on():
				if b.job.step == 1:
					snap("truck-wires")
				if int(s() * 30) % 6 == 0 or b.job.step == 3:
					wires_one()
			else:
				ok(w.driving(), "the truck runs")
				go(4)
		4:
			along(-1.0)
			if s() > 6.0:
				snap("truck-drive")
			if s() > 12.0:
				ok((r["at"] as Vector2).distance_to(r["spot"]) > 8.0, "and rolls (%.0f m)" % (r["at"] as Vector2).distance_to(r["spot"]))
				end()

func _slips() -> void:
	match step:
		0:
			b.open(r, "lock")
			go(1)
		1:
			if s() > 0.5 and not q.get("bang", false):
				q["bang"] = true
				press(Vector2(30, 160)); drag(Vector2(30, 200)); drag(Vector2(140, 200))
				ok(b.job.slips == 1, "against the rail: a slip")
				ok(b.noise > 0.2, "it makes a noise")
				lift(Vector2(140, 200))
				snap("slip")
			if s() > 1.0:
				b.back()
				ok(not r["open"], "closed without the door open")
				w.cur = {}
				b.open(r, "wires")
				b.job.step = 1
				b.job.drop = 200.0
				var c: Vector2 = b.job.end_of(b.job.of_kind("horn")) + Vector2(0, 8)
				var p: Vector2 = b.job.end_of(b.job.of_kind("battery"))
				press(p); drag(c); lift(c)
				ok(b.job.slips == 1 and b.job.loud == 2, "the horn: the whole street")
				var z: Vector2 = b.job.end_of(b.job.of_kind("starter")) + Vector2(0, 8)
				press(p); drag(z); lift(z)
				ok(b.job.step == 1, "and nothing is lost")
				b.job.step = 3
				go(2)
		2:
			if s() < 0.1:
				press(Vector2(86, 150))
			if b.job.choke > 0.0:
				ok(true, "held too long: she chokes")
				b.close()
				go(3)
			elif s() > 6.0:
				ok(false, "never choked")
				end()
		3:
			b.open(r, "lock")
			b.job.levers[0]["x"] = 110.0
			q["low"] = false
			go(4)
		4:
			lock_one(3.0 if b.job.hooked else 0.3)
			if b.job.slips > 0:
				ok(b.job.step == 0, "yanked: the lever springs back")
				b.close()
				end()
			elif s() > 12.0:
				ok(false, "never sprang back")
				end()

func _owner() -> void:
	match step:
		0:
			q["o"] = w.owner_of(r)
			ok(q["o"]["name"] == "Juno", "Juno's")
			q["o"]["folk"]["p"] = w.door(r) + Vector2(-13, 3)
			q["st"] = main.play.factions.standing("halden")
			b.open(r, "lock")
			go(1)
		1:
			if s() > 0.3:
				w.heard(r, 1)
				ok(w.runner.is_empty(), "one knock: nobody runs yet")
				w.heard(r, 1)
				ok(not w.runner.is_empty(), "two: somebody comes")
				go(2)
		2:
			if not w.runner.is_empty() and w.runner["st"] == "there":
				ok(s() > 1.5, "ran there in %.0f s" % s())
				ok(w.runner["pr"] == q["o"], "the owner")
				ok(not b.on(), "the window shuts")
				ok(r["blamed"] and main.play.factions.standing("halden") < q["st"], "the town thinks less of him (%.0f to %.0f)" % [q["st"], main.play.factions.standing("halden")])
				snap("owner")
				go(3)
			elif s() > 40.0:
				ok(false, "nobody came")
				end()
		3:
			if w.runner.is_empty():
				ok(s() > 10.0, "stays by her a while (%.0f s)" % s())
				q["p"] = q["o"]["folk"]["p"]
				go(4)
			elif s() > 60.0:
				ok(false, "never goes back")
				end()
		4:
			if s() > 20.0:
				ok((q["o"]["folk"]["p"] as Vector2).distance_to(q["p"]) > 2.0, "and goes back to work")
				end()

func _rook() -> void:
	match step:
		0:
			w.owner_of(r)["folk"]["p"] = r["at"] + Vector2(60, -10)
			if "p:ride:rook" in ids():
				ok(true, "Rook can do it")
				w.press("ride:rook")
				go(1)
			elif s() > 10.0:
				ok(false, "no Rook: %s %s" % [ids(), w._mate("Rook").get("state", "-")])
				end()
		1:
			if not w.rook.is_empty() and w.rook["st"] == "work" and w.rook["t"] > 2.0:
				var c: Dictionary = w._mate("Rook")
				ok(c["node"].global_position.distance_to(w._p3(w.door(r))) < 1.6, "he stands at her door")
				snap("rook")
				go(2)
			elif s() > 40.0:
				ok(false, "he never got there")
				end()
		2:
			if w.rook.is_empty():
				ok(r["open"] and r["hot"] and r["stir"] == 0, "open and running, without a sound (%.0f s)" % s())
				ok(w._mate("Rook")["state"] == "order", "and he follows again")
				w.press("ride:in")
				go(3)
			elif s() > 30.0:
				ok(false, "never done")
				end()
		3:
			if w.driving():
				ok(true, "the captain just drives off")
				end()
			elif s() > 12.0:
				ok(false, "does not drive")
				end()

func _lend() -> void:
	match step:
		0:
			main.play.people.bump(w.owner_of(r), 60.0)
			ok(w.lends(r) and "p:ride:in" in ids(), "Juno likes him: the keys are in")
			w.press("ride:in")
			go(1)
		1:
			if w.driving():
				ok(r["lent"], "lent")
				q["st"] = main.play.factions.standing("halden")
				go(2)
			elif s() > 12.0:
				ok(false, "does not drive")
				end()
		2:
			along(-1.0)
			if s() > 14.0 or (r["at"] as Vector2).distance_to(r["spot"]) > 45.0:
				stick(Vector2.ZERO)
				ok(r["took"] and not r["blamed"] and main.play.factions.standing("halden") == q["st"], "nobody minds (%.0f m)" % (r["at"] as Vector2).distance_to(r["spot"]))
				end()

func _blame() -> void:
	match step:
		0:
			r["open"] = true
			r["hot"] = true
			q["st"] = main.play.factions.standing("halden")
			w.press("ride:in")
			go(1)
		1:
			if w.driving():
				go(2)
			elif s() > 12.0:
				ok(false, "does not drive")
				end()
		2:
			along(-1.0)
			if r["took"] and r["blamed"] or s() > 20.0:
				q["low"] = main.play.factions.standing("halden")
				ok(r["blamed"] and q["low"] < q["st"], "seen driving off (%.0f to %.0f)" % [q["st"], q["low"]])
				snap("blame")
				stick(Vector2.ZERO)
				go(3)
		3:
			if s() > 4.0:
				w.body.body.place(r["spot"], r["h0"])
				go(4)
		4:
			if s() > 0.5:
				w.press("ride:out")
				go(5)
		5:
			if s() > 2.5:
				ok(not r["took"] and main.play.factions.standing("halden") > q["low"], "brought back: some of it is mended (%.0f)" % main.play.factions.standing("halden"))
				end()

func _lift() -> void:
	match step:
		0:
			var tr = main.land.traffic
			for e in tr.rounds:
				if e["truck"] != null and e["truck"].position.distance_to(main.captain.position) < 400.0:
					q["r"] = e
			if q.has("r"):
				ok(true, "a %s comes by" % q["r"]["kind"])
				go(1)
			elif s() > 60.0:
				ok(false, "no traffic")
				end()
		1:
			var e: Dictionary = q["r"]
			if e["truck"] == null:
				go(0)
				return
			var t: Node3D = e["truck"]
			var d := Vector2(cos(t.heading), -sin(t.heading))
			var way: FollowRoad = e["way"]
			if absf(way.speed) > 3.0 and not e["broken"]:
				near_him(Vector2(t.position.x, t.position.z) + d * 16.0 + Vector2(-d.y, d.x) * 4.5)
				if "p:ride:wave" in ids():
					ok(true, "he can wave")
					w.press("ride:wave")
					ok(not w.lift.is_empty(), "the driver saw him")
					go(2)
				elif s() > 20.0:
					ok(false, "no wave: %s" % [ids()])
					end()
			elif s() > 30.0:
				ok(false, "never drives (%.1f)" % way.speed)
				end()
		2:
			if w.lift.is_empty():
				ok(false, "drove on")
				end()
			elif q["r"]["broken"] and not q["r"].get("halt", false):
				ok(true, "stops (%.1f s, %.1f m off)" % [s(), w._lift_gap()])
				var t: Node3D = q["r"]["truck"]
				near_him(w.door({"at": Vector2(t.position.x, t.position.z), "h": t.heading, "kind": q["r"]["kind"]}, true))
				go(3)
			elif s() > 15.0:
				ok(false, "does not stop")
				end()
		3:
			if s() > 0.2:
				ok("p:ride:climb" in ids(), "climb in: %s" % [ids()])
				snap("lift")
				w.press("ride:climb")
				go(4)
		4:
			if w.lift.get("in", false):
				ok(w.aboard() and not main.captain.visible, "he rides along")
				q["at"] = q["r"]["truck"].position
				go(5)
			elif s() > 12.0:
				ok(false, "never climbs in")
				end()
		5:
			if s() > 15.0:
				ok(q["r"]["truck"].position.distance_to(q["at"]) > 20.0, "they drive on (%.0f m)" % q["r"]["truck"].position.distance_to(q["at"]))
				snap("lift-ride")
				w.press("ride:out")
				go(6)
		6:
			if main.captain.visible and not main.auto_busy():
				ok(not main._solid(main.captain.position), "and lets him off (%.1f s)" % s())
				go(7)
			elif s() > 15.0:
				ok(false, "never lets him off")
				end()
		7:
			if w.lift.is_empty() and not q["r"]["broken"]:
				ok(true, "the driver goes on")
				end()
			elif s() > 12.0:
				ok(false, "the driver stays")
				end()

func _save() -> void:
	match step:
		0:
			ok(r["open"] and "p:ride:in" in ids(), "nobody's: her door is open: %s" % [ids()])
			w.press("ride:in")
			go(1)
		1:
			if w.cur == r:
				ok(not r["hot"] and "p:ride:wires" in ids(), "but no key")
				snap("drums")
				w.worked(r, "wires")
				go(2)
			elif s() > 12.0:
				ok(false, "never got in")
				end()
		2:
			stick(Vector2(1, 0.6))
			if s() > 8.0:
				stick(Vector2.ZERO)
				q["d"] = JSON.parse_string(JSON.stringify(w.save_state()))
				q["at"] = r["at"]
				ok(q["d"].has("x_drums"), "she is in the save")
				ok(not main._solid(Vector3(w.out_spot().x, 0, w.out_spot().y)), "he wakes beside her, not in her")
				w.leave_now()
				ok(main.captain.visible and w.cur.is_empty(), "off at once when carried away")
				r["at"] = r["spot"]
				r["hot"] = false
				w.load_state(q["d"])
				w._look = 0.0
				go(3)
		3:
			if s() > 0.6:
				ok(r["hot"] and (r["at"] as Vector2).distance_to(q["at"]) < 0.1 and r["node"] != null, "back where he left her, and she starts")
				end()

## his own rally car: open, runs, goes sideways on the handbrake; then her battery dies and he finds out why
func _own() -> void:
	if step == 2 and f % 15 == 0:
		print("  %.1f s at %s h %.2f v %.1f slide %.2f hand %s" % [s(), r["at"], r["h"], w.body.body.speed(), w.body.slide, main.hud.held("p:ride:brake")])
	match step:
		0:
			ok("p:ride:in" in ids(), "open to him: %s" % [ids()])
			w.care_of(r).chance = false
			w.press("ride:in")
			go(1)
		1:
			if w.driving():
				ok(true, "she starts at once")
				q["slide"] = 0.0
				w.body.body.place(Vector2(146, -15.5), 0.0)       # (the open end of the street: room to throw her round)
				w.body.step(0.01, Vector2.ZERO)
				main.rig.snap()
				q["from"] = w.body.body.at
				go(2)
			elif s() > 12.0:
				ok(false, "she does not start")
				end()
		2:
			if s() < 3.5:
				along(1.0)
			else:
				along(0.2, 40.0)
				if s() < 4.3 and not main.hud.held("p:ride:brake"):
					main.hud._down(5, main.hud._find("p:ride:brake")["c"])
				elif s() > 4.3 and main.hud.held("p:ride:brake"):
					main.hud._up(5, main.hud._find("p:ride:brake")["c"])
				q["slide"] = maxf(q["slide"], w.body.slide)
				if q["slide"] > 0.5:
					snap("drift")
			if s() > 6.0:
				stick(Vector2.ZERO)
				ok((r["at"] as Vector2).distance_to(q["from"]) > 20.0, "drove %.0f m" % (r["at"] as Vector2).distance_to(q["from"]))
				ok(q["slide"] > 0.3, "she slides on the handbrake (%.2f)" % q["slide"])
				go(3)
		3:
			w.body.body.vel = Vector2.ZERO
			if s() > 0.5:
				w.press("ride:out")
				print("  faults ", w.care_of(r).faults)
				w.care_of(r).give("battery")
				go(4)
		4:
			if s() > 2.5:
				ok(main.captain.visible, "he is out")
				ok(not w.runs(r), "a flat battery")
				var bt: Vector3 = r["node"].part_at("battery")
				near_him(Vector2(bt.x, bt.z) + Vector2(1.6, 0))
				ok(main.play.breaks.markers().any(func(m): return String(m["key"]).begins_with("brk_") and String(m["key"]).ends_with("_battery")), "a mark where he can mend her")
				snap("flat")
				w.press("ride:in")
				go(5)
		5:
			if w.cur == r and not main.auto_busy():
				ok(not w.driving(), "she only clicks")
				w.press("ride:out")
				w.care_of(r).mend("battery", 0.8, false)
				go(6)
			elif s() > 12.0:
				ok(false, "never got in")
				end()
		6:
			if s() > 2.5:
				w.press("ride:in")
				go(7)
		7:
			if w.driving():
				ok(true, "mended, she starts")
				end()
			elif s() > 12.0:
				ok(false, "mended, but she does not start")
				end()
