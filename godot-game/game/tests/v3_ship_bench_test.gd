extends SceneTree
## Her machines opened up (Grigor 2027-01-01: "When I check a system, I want a pop up box with the info displayed and the
## action that can be taken as options ... some sort of gameplay mechanic if I decide to fix it myself or maintain it that is
## related to each system"). A tap on a mark opens the window; every job is played through with fingers on the screen,
## with a new part and without; what it costs and gives; slips; the engineer; faults; in the air; saving.
## Rules only: godot --headless --fixed-fps 30 --path . -s tests/v3_ship_bench_test.gd [-- ship=brask|mule part=look|jobs|rules|air]
## Stills: xvfb-run -a -s "-screen 0 1200x2600x24" godot --rendering-driver opengl3 --resolution 1179x2556 --fixed-fps 30 ... -- part=jobs shots=<dir> dpr=3
var main
var w
var b
var parts := ["look", "jobs", "rules", "air"]
var part := ""
var ship := "brask"
var shots := ""
var dpr := "1"
var only := ""
var fails := 0
var f := 0
var step := 0
var t0 := 0
var todo := []
var was := {}
var bot := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + part + ": " + what)
	if not c:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"part": parts = [kv[1]]
			"ship": ship = kv[1]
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
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "0", "wx": "0", "ship": ship, "steps": "1", "welcome": "0", "t": "10", "at": "-40,9", "squad": "pick", "dpr": dpr})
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

func snap(nm: String) -> void:
	if shots != "" and _still == "" and not _had.has(nm):
		_had[nm] = true
		_still = nm
		_still_n = f
		paused = true
		RenderingServer.render_loop_enabled = true       # nothing is drawn but the last frames before a still (needs --fixed-fps)

var _still := ""
var _still_n := 0
var _had := {}

## puts him in front of it
func at(id: String) -> void:
	var q: Dictionary = w.by[id]
	b.close()
	main.hud.close_stack()
	main.hud.close_ring()
	main._auto.clear()
	var dk = main.sk.decks
	main.captain.position = main._ship_at + q["stand"]
	if dk != null:
		dk.level = ""
		if not q.get("out", false):
			dk.wake(q.get("lv", "main"))
			main.captain.position.y = main._ship_at.y + dk.y_at(q.get("lv", "main"), q["stand"].x, q["stand"].z)
	main.rig.snap()

func art(p: Vector2) -> Vector2:
	return b.view.screen_of(p)

func press(p: Vector2, i := 7) -> void:
	main.hud._down(i, art(p))

func drag(p: Vector2, i := 7) -> void:
	main.hud._move(i, art(p))

func lift(p: Vector2, i := 7) -> void:
	main.hud._up(i, art(p))

func tap(p: Vector2, i := 7) -> void:
	press(p, i)
	lift(p, i)

func tap_row(id: String) -> bool:
	for r in b.view.layout()["rows"]:
		if r["o"]["id"] == id and not r["o"]["off"]:
			main.hud._down(7, r["r"].get_center())
			main.hud._up(7, r["r"].get_center())
			return true
	return false

func opt(id: String) -> Dictionary:
	for o in b.options():
		if o["id"] == id:
			return o
	return {}

## one frame of a player who knows what to do
func play_one() -> void:
	var j = b.job
	if not b.swap.is_empty():
		var sw: Dictionary = b.swap
		if sw["st"] == 0:
			press(sw["to"]); drag(sw["to"] + Vector2(-20, 30)); drag(Vector2(90, 150)); lift(Vector2(90, 150))
		else:
			press(Vector2(86, 159)); drag(sw["to"] + Vector2(0, 8)); lift(sw["to"] + Vector2(0, 8))
		return
	var n: int = bot.get("n", 0)
	bot["n"] = n + 1
	match b.id:
		"coils":
			var i := n % 3
			press(Vector2(24 + i * 36, 188 - 64 * j.s[i]))
			drag(Vector2(24 + i * 36, 188 - 64 * clampf(j.s[i] + (j.WANT[i] - j.level(i)) * 0.5, 0, 1)))
			lift(Vector2(24 + i * 36, 150))
		"battery":
			for i in 8:
				var c: Dictionary = j.c[i]
				if c["dead"] and not c["new"]:
					if c["out"]:
						if not b.fit: continue
						press(Vector2(127, 162)); drag(j.pos(i) + Vector2(0, 10)); lift(j.pos(i) + Vector2(0, 10))
					elif not c["seen"]:
						tap(j.pos(i))
					else:
						press(j.pos(i)); drag(Vector2(60, 160)); lift(Vector2(60, 160))
					return
		"filter":
			if not j.fan:
				var x := 14 + n * 9 % 96
				press(Vector2(x, 6)); drag(Vector2(x, 106)); lift(Vector2(x, 106))
			else:
				var c := Vector2(62, 56)
				press(c + Vector2.from_angle(n * 0.3) * 25.0); drag(c + Vector2.from_angle(n * 0.3 + 0.3) * 25.0); lift(c)
		"computer":
			if n % 4: return
			for i in j.way.size():
				var z: int = j.way[i]
				var c: Dictionary = j.c[z]
				var want: Array = c["k"].duplicate()
				want.sort()
				var has: Array = j.ends(c)
				has.sort()
				if want != has:
					tap(j.pos(z))
					return
		"cooler":
			if j.o <= 0.3 and j.b.any(func(x): return absf(x - 72.0) < 5.0):
				tap(Vector2(86, 159))
		"engines":
			if j.k > 2: return
			var c := Vector2(62, 56)
			var a: float = Pix.turn(j.a[j.k])
			if absf(a) < 0.03: return
			press(c + Vector2(40, 0)); drag(c + Vector2.from_angle(clampf(-a, -0.2, 0.2)) * 40.0); lift(c + Vector2(40, 0))
		"airlock":
			var c := Vector2(80, 159)
			if n == 0: press(c + Vector2(31, 0))
			drag(c + Vector2.from_angle(n * 5.5 / 30.0) * 31.0)
		"tank":
			if not j.held: press(Vector2(86, 170))
			elif j.f > j.Z[j.i] - 0.02: lift(Vector2(86, 170))
		"gear":
			if n % 5 == 0: tap(Vector2(46, 160) if j.l < j.r else Vector2(126, 160))
			if n % 5 == 2 and absf(j.l - j.r) < 0.1:      # (both thumbs at once)
				press(Vector2(46, 160), 7); press(Vector2(126, 160), 8); lift(Vector2(46, 160), 7); lift(Vector2(126, 160), 8)
		"hull":
			if n == 0: press(Vector2(86, 159))
			var q: Vector2 = j.q[mini(j.i + 2, j.q.size() - 1)]
			drag(Vector2(86, 159) + (q - j.at).limit_length(1.0) * 24.0)

func _process(_d) -> bool:
	f += 1
	if part == "" or f < 50:
		return false
	w = main.play.wear
	b = w.bench
	if _still != "":
		t0 += 1                                    # (waiting for a still is no part of the play)
		if f - _still_n < 5:
			return false
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, _still])
		_still = ""
		paused = false
		RenderingServer.render_loop_enabled = false
	call("_" + part)
	return false

func _look() -> void:
	match step:
		0:
			at("coils")
			go(1)
		1:
			if f - t0 < 4: return
			ok(main.play.markers().any(func(m): return m["key"] == "sys_coils" and m["items"].size() == 1 and m["items"][0][1] == "sys:check:coils"), "the mark has one thing: CHECK")
			was["mem"] = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
			main.hud._mark_open("sys_coils")
			ok(b.on() and b.mode == "info" and b.id == "coils" and not main.hud.ring_open, "a tap on the mark opens the machine")
			ok(main.hud.mining() and main.hud._buttons.size() >= 0, "the screen is the window's")
			go(2)
		2:
			if f - t0 < 12: return
			ok(main.hud._buttons.is_empty(), "no buttons beside it")
			var more: float = (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) - was["mem"]) / 1048576.0
			ok(more < 8.0, "the window takes %.2f MB of video memory" % more)
			var card: Rect2 = b.view.rect("card")
			ok(Rect2(Vector2.ZERO, main.hud.vsize()).encloses(card), "it fits on the screen (%s in %s)" % [card, main.hud.vsize()])
			ok(b.effects().size() == 2 and b.options().size() >= 2, "two effects, its options")
			snap("info_coils")
			var out := card.position - Vector2(3, 3)
			main.hud._down(7, Vector2(out.x, 4))
			main.hud._up(7, Vector2(out.x, 4))
			ok(not b.on() and b.view._vp == null, "a tap outside closes it and frees the picture")
			for id in w.by:
				todo.append(id)
			go(3)
		3:
			if todo.is_empty():
				end()
				return
			var id: String = todo[0]
			if f - t0 == 1:
				at(id)
			elif f - t0 == 4:
				was["mem"] = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
				w.check(id)
				if not b.on(): ok(false, id + " opens")
			elif f - t0 == 14:
				var card: Rect2 = b.view.rect("card")
				ok(b.id == id and Rect2(Vector2.ZERO, main.hud.vsize()).encloses(card), "%s: open, %d options, fits (+%.2f MB)" % [id, b.options().size(), (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) - was["mem"]) / 1048576.0])
				snap("info_" + id)
				todo.pop_front()
				go(3)

func _jobs() -> void:
	match step:
		0:
			for id in w.by:
				if only == "" or only == id:
					todo.append([id, true])
					todo.append([id, false])
			go(1)
		1:
			if todo.is_empty():
				end()
				return
			at(todo[0][0])
			go(2)
		2:
			if f - t0 < 4: return
			var id: String = todo[0][0]
			w.faults.clear()
			w.state.parts[id] = 0.4
			w.dirt[id] = 0.6
			w.hand.erase(id)
			w.state.supplies.add(w.by[id]["spare"], 1)
			was["n"] = b.w.state.supplies.count(w.by[id]["spare"]) + main.play.kit.pack.count(w.by[id]["spare"])
			w.check(id)
			bot = {}
			go(3)
		3:
			if f - t0 < 10: return
			if f - t0 == 10:
				ok(tap_row("fit" if todo[0][1] else "serve"), "%s: the row %s can be tapped" % todo[0])
				return
			if f - t0 > 30 * 75:
				ok(false, "%s: not done in 75 s (step %d of %d, %s)" % [todo[0][0], b.job.step if b.job else -1, b.job.of if b.job else -1, b.mode])
				todo.pop_front()
				b.close()
				go(1)
				return
			if b.mode == "work":
				if f - t0 == 14 or b.swap.is_empty() and bot.get("n", 0) == (70 if b.id in ["hull", "airlock", "cooler"] else 12):
					snap("work_%s_%s_%d" % [todo[0][0], "fit" if todo[0][1] else "serve", f - t0])
				if f % 2 == 0 or b.id in ["airlock", "hull", "tank", "cooler"]:
					play_one()
				return
			var id: String = todo[0][0]
			var n: int = w.state.supplies.count(w.by[id]["spare"]) + main.play.kit.pack.count(w.by[id]["spare"])
			if b.mode == "end" and not was.has("end"):
				was["end"] = f
				ok(b.job.slips == 0 and absf(w.state.parts[id] - (1.0 if todo[0][1] else 0.78)) < 0.01 and w.dirt[id] < 0.05 and n == was["n"] - (1 if todo[0][1] else 0) and w.hand.has(id) == todo[0][1],
					"%s %s: done in %.0f s, %d slips, %.2f, %d of %d parts left" % [id, "with a part" if todo[0][1] else "serviced", s(), b.job.slips, w.state.parts[id], n, was["n"]])
				return
			if f - int(was["end"]) < 8: return
			var end_nm := "end_%s_%s" % [id, "fit" if todo[0][1] else "serve"]
			if shots != "" and not _had.has(end_nm):
				snap(end_nm)
				return
			was.erase("end")
			b.choose("done")
			ok(b.mode == "info", "back to how it is now") if not todo[0][1] else null
			b.close()
			todo.pop_front()
			go(1)

func _rules() -> void:
	match step:
		0:
			at("tank")
			go(1)
		1:
			if f - t0 < 4: return
			w.state.parts["tank"] = 0.3
			w.fault("tank")
			w.check("tank")
			ok(not opt("stop").is_empty() and opt("stop").get("main", false), "a leak: stopping it comes first")
			ok(b.effects()[1][1] == "fuel leak", "and it says so")
			while w.state.supplies.take("clamp", 1) > 0: pass
			while main.play.kit.pack.take("clamp", 1) > 0: pass
			ok(opt("fit")["off"] and not opt("serve")["off"], "no clamp aboard: only a service")
			w.stock("clamp", 1, 2)
			ok(not opt("fit")["off"] and "pure" in opt("fit")["sub"], "a pure one is named")
			b.choose("fit")
			ok(b.mode == "work" and not b.swap.is_empty() and b.steps() == [0, 5], "first the old one out, then the four clamps")
			go(2)
		2:
			if f - t0 < 3: return
			b.back()
			ok(b.mode == "info" and w.state.supplies.count("clamp") == 1, "stopping half way costs nothing")
			b.choose("fit")
			b.swap = {}
			b.job.slip("x")
			b.job.slip("x")
			b.job.slip("x")
			b.job.win()
			b._listen(0)
			ok(b.mode == "end" and absf(w.state.parts["tank"] - 0.88) < 0.01 and not w.hand.has("tank") and w.fitted.get("tank", 0) == 2, "three slips: it holds (0.88), the part's own grade counts")
			ok(not w.faults.has("tank") and w.state.supplies.count("clamp") == 0, "the leak is gone with the repair")
			w.hand["tank"] = true
			var d = JSON.parse_string(JSON.stringify(w.save_state()))
			w.hand.clear()
			w.load_state(d)
			ok(w.hand.has("tank"), "his own clean work is saved")
			w.state.parts["tank"] = 0.9
			w.bump("tank", 0.1)
			ok(absf(w.state.parts["tank"] - (0.9 - 0.1 * 0.7 * 0.85)) < 0.001, "and wears slower, on top of the part's grade")
			w.fit_from_shelf("tank")
			b.close()
			at("coils")
			go(3)
		3:
			if f - t0 < 4: return
			w.state.parts["coils"] = 0.3
			w.check("coils")
			if ship != "brask":
				ok(opt("mate").is_empty(), "no engineer's rooms: he does it himself")
				b.choose("serve")
				go(5)
				return
			ok("Tomas" in opt("mate")["label"] and opt("mate")["gain"] == "to 95 %", "Tomas can do it: %s" % opt("mate"))
			b.choose("mate")
			ok(b.mode == "info" and b.tell != "" and opt("mate")["off"], "he is told, the window stays: %s" % b.tell)
			go(4)
		4:
			if f - t0 < 30: return
			b.choose("serve")
			ok(b.mode == "work" and not main.play.care.busy_with("coils") and not main.play.care.queue.has("coils"), "he can take it back out of Tomas's hands")
			go(5)
		5:
			if f - t0 < 5: return
			ok(main.cs.act == "work", "he works at it while his hands are in it (%s)" % main.cs.act)
			main.captain.position += Vector3(1.5, 0, 0)
			go(6)
		6:
			if f - t0 < 5: return
			ok(not b.on(), "walking off closes it")
			at("computer")
			go(7)
		7:
			if f - t0 < 4: return
			w.check("computer")
			b.choose("sys:list")
			ok(not b.on() and main.hud.stack_open, "ALL SYSTEMS opens the list")
			main.hud.close_stack()
			end()

func _air() -> void:
	if ship != "brask":
		end()
		return
	match step:
		0:
			at("coils")
			go(1)
		1:
			if f - t0 < 30: return
			main.ui_press("ines_lift")
			go(2)
		2:
			if s() > 60: ok(false, "she never lifted"); end(); return
			if not (main.aloft.on and main.aloft.phase == ""): return
			at("coils")
			go(3)
		3:
			if f - t0 < 20: return
			w.fault("coils")
			w.check("coils")
			ok(b.on() and main.in_air(), "in the air, with him on his feet, the machine opens")
			b.choose("serve")
			go(4)
		4:
			if f - t0 > 30 * 30: ok(false, "never done in the air"); end(); return
			if b.mode == "work":
				if f % 2 == 0: play_one()
				return
			ok(b.mode == "end" and not w.faults.has("coils"), "the tripped power plant is running again")
			snap("air_end")
			b.close()
			end()
