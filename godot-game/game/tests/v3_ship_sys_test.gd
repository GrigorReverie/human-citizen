extends SceneTree
## Her systems and the look ahead (Grigor 12-29: "add functions to the ship ... the systems that we need to repair", "it
## was showing me if I was going to hit the ground. And when I'm hovering, it was showing me where the ground is below").
## Every mark inside can be walked to with a tap and opens its menu; repair, service, faults, fuel, saving; what bad ones do
## in the air; the path ahead says clear / close / impact and the hover spot says whether she can set down.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_ship_sys_test.gd [-- part=1|2]
var main
var w
var f := 0
var fails := 0
var step := 0
var t0 := 0
var todo := []
var part := "0"
var was := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.substr(5)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "12", "steps": "1", "move": "tap", "at": "-4.6,0.2"})
	root.add_child(main)
	RenderingServer.render_loop_enabled = false       # rules only, no picture needed (with --fixed-fps)

func next() -> void:
	step += 1
	t0 = f

func mk(key: String) -> Dictionary:
	for m in main.play.markers():
		if m["key"] == key:
			return m
	return {}

func has(m: Dictionary, id: String) -> bool:
	return m.get("items", []).any(func(i): return String(i[1]) == id)

## its window is open (a spot that is no machine, as her ramp controls, has a ring)
func opened(id: String) -> bool:
	return w.bench.id == id and w.bench.mode == "info" or main.hud.ring_open and main.hud.ring_target == "m:sys_" + id

func done() -> bool:
	print("RESULT %s" % ("ok" if fails == 0 else "%d failed" % fails))
	quit(1 if fails > 0 else 0)
	return true

func _process(_d) -> bool:
	f += 1
	if f < 60:
		return false
	w = main.play.wear
	var el := f - t0
	if el > 30 * 40:
		ok(false, "stuck at step %d" % step)
		return done()
	match step:
		0:
			if part == "2":
				step = 20
				return false
			ok(w is V3ShipSys and w.sys.size() == 10, "the Mule has her ten systems")
			var full := 0
			var small := 0
			for m in main.play.markers():
				if m.has("tone"):
					if m.get("small", false): small += 1
					else: full += 1
			ok(full == 7 and small == 5, "in the hold: 7 marks with names, the other rooms as dots (%d, %d)" % [full, small])
			ok(mk("kit_brask").is_empty(), "no ramp mark on top of them while he is inside")
			ok(mk("sys_battery")["tone"] == "bad" and mk("sys_cooler")["tone"] == "worn" and mk("sys_computer")["tone"] == "fine", "red, amber and teal say how each one is")
			ok(w.entries().size() == 10 and w.entries()[0]["key"] == "sys_battery", "the list has all ten, the worst first")
			for s in main.sk.systems:
				if not s.get("out", false):
					todo.append(s["id"])
			for s in main.sk.spots:
				todo.append(s["id"])
			todo.sort_custom(func(a, b): return a.hash() < b.hash())     # criss-cross through her
			next()
		1:
			if todo.is_empty():
				next()
				return false
			if el == 1:
				main.hud.close_ring()
				w.bench.close()
				w.go(todo[0])
			elif el > 3 and opened(todo[0]):
				ok(w.near(todo[0]), "tap %s: he walks over and it opens" % todo[0])
				todo.pop_front()
				t0 = f
			elif el > 30 * 14:
				ok(false, "tap %s: never got there (%s)" % [todo[0], str(main.captain.global_position - main._ship_at)])
				todo.pop_front()
				t0 = f
		2:
			main.hud.close_ring()
			w.bench.close()
			w.go("cooler")
			next()
		3:
			if not opened("cooler"):
				return false
			was["n"] = w.state.supplies.count("coolant")
			ok(w.bench.options().map(func(o): return o["id"]).slice(0, 2) == ["fit", "serve"], "a worn cooler offers a new part and a service")
			w.bench.close()
			print(main.play.press("repair:cooler"))
			next()
		4:
			if el == 20:
				ok(has(mk("sys_cooler"), "tool_stop") and mk("sys_cooler")["ring"] > 0.0, "while he works the mark fills up and offers STOP")
			if main.play.kit.working != "" or el < 21:
				return false
			ok(w.state.parts["cooler"] >= 0.95 and w.state.supplies.count("coolant") == was["n"] - 1, "repaired with one coolant can (%.2f)" % w.state.parts["cooler"])
			w.fault("tank")
			ok(mk("sys_tank")["tone"] == "bad" and has(mk("sys_tank"), "sys:stop:tank"), "a fuel leak turns its mark red with STOP LEAK")
			w.go("tank")
			next()
		5:
			if not opened("tank"):
				return false
			w.bench.choose("stop")
			next()
		6:
			if main.play.kit.working != "" or el < 5:
				return false
			ok(not w.faults.has("tank"), "the leak is stopped")
			w.state.fuel = 0.5
			main.play.jobs.credits = 100
			print(main.play.press("sys:refuel"))
			ok(w.state.fuel > 0.99 and main.play.jobs.credits == 80, "filled up on the pad for 20 cr")
			w.fault("coils")
			ok(w.lamp_k() < 0.6, "a tripped power plant takes her lights down")
			var d: Dictionary = w.save_state()
			w.faults.clear()
			w.state.parts["gear"] = 0.1
			w.load_state(JSON.parse_string(JSON.stringify(d)))
			ok(w.faults.has("coils") and absf(w.state.parts["gear"] - 0.74) < 0.05, "faults and wear are saved")
			w.load_state({"parts": {"engines": 0.2, "hull": 0.2}, "dirt": {}, "air": 0.9, "lights": true})
			ok(w.state.parts["hull"] > 0.6, "a save from before she had systems leaves her own condition alone")
			w.faults.clear()
			main.ui_press("p:sys:list")
			next()
		7:
			if el < 5:
				return false
			ok(main.hud.stack_open and main.hud.stack_rows.size() == w.sys.size(), "SYSTEMS opens the list in the middle, all ten on it (%d)" % main.hud.stack_rows.size())
			ok(main.hud._stack_max_scroll() > 0.0, "the list scrolls")
			ok(w.tone(String(main.hud.stack_rows[0]["key"]).substr(4)) != "fine", "worst first")
			main.hud.close_stack()
			main.captain.position = main._ship_at + Vector3(-1.0, 0, 5.0)
			next()
		8:
			if el == 10:
				w.go("gear")
			if el > 12 and opened("gear"):
				w.bench.close()
				ok(w.near("gear"), "outside: he walks to her landing legs")
				return done() if part == "1" else _adv(20)
		20, 21:
			step = 22
			main.hud.close_ring()
			if main.flight.phase != "air":
				main._take_off()
			t0 = f
		22:
			if el < 100:
				return false
			main.core.vy_goal = null
			main.core.pos = Vector2(60, 60)
			main.core.y = main.core.ground.call(60.0, 60.0) + 30.0
			main.core.hold_y = main.core.y
			next()
		23:
			if el < 30:
				return false
			var ring = _ring()
			ok(ring._pad_key.x != INF and ring.spot_why == "", "hovering over open sand: the spot below is marked, clear to land (%s)" % ring.spot_why)
			main.core.pos = Vector2(ValleyMap.BUTTE.get_center())
			main.core.hold_pos = null
			main.core.y = main.core.ground.call(main.core.pos.x, main.core.pos.y) + 40.0
			main.core.hold_y = main.core.y
			next()
		24:
			if el < 30:
				return false
			ok(_ring().spot_why != "", "hovering over the butte: it says why not (%s)" % _ring().spot_why)
			_fly(Vector2(300, 200), 200.0, 0.0)
			_ring().look_ahead()
			ok(_ring().path["kind"] == "clear", "level and high: the path is clear")
			_fly(Vector2(300, 200), 60.0, -20.0)
			_ring().look_ahead()
			var p: Dictionary = _ring().path
			ok(p["kind"] == "hit" and p["t"] > 1.5 and p["t"] < 4.5, "diving from 60 m at 20 m/s: impact in %.1f s" % float(p.get("t", -1)))
			_fly(Vector2(300, 200), 9.0, 0.0)
			_ring().look_ahead()
			ok(_ring().path["kind"] in ["close", "hit"], "skimming at 9 m: close (%s, %.0f m)" % [_ring().path["kind"], _ring().path["m"]])
			_fly(Vector2(300, 200), 150.0, 0.0)
			w._base = {}
			was["top"] = main.core.P.flight_top
			w.state.parts["engines"] = 0.2
			next()
		25:
			if el < 3:
				return false
			ok(main.core.P.flight_top < was["top"] * 0.65, "worn pod drives take her top speed down (%.0f to %.0f)" % [was["top"], main.core.P.flight_top])
			w.state.parts["engines"] = 0.95
			w.fault("computer")
			ok(not w.sees_ahead(), "with the flight computer down there is no path line")
			ok(main.ship_systems().any(func(i): return i["id"] == "p:sys:crew:computer"), "hold the ship: someone can go and restart it")
			main.play.press("sys:crew:computer")
			next()
		26:
			if w.faults.has("computer"):
				return false
			ok(w.sees_ahead(), "the crew has it running again after %.0f s" % (el / 30.0))
			w.fault("coils")
			w.batt = 0.0
			was["top"] = main.core.P.flight_top
			next()
		27:
			if el < 30 * 6:
				return false
			ok(main.core.P.flight_top < was["top"] * 0.6 and main.core.P.flight_top > was["top"] * 0.3 and main.flight.phase == "air", "no power and flat batteries: slow, but she still flies")
			return done()
	return false

func _adv(n: int) -> bool:
	step = n
	t0 = f
	return false

func _ring():
	return main.hud.get_child(0) if main.hud.get_child(0).get("path") != null else main.hud.ring_node

func _fly(at: Vector2, alt: float, vy: float) -> void:
	var c = main.core
	c.mode = "flight"
	c.pos = at
	c.y = c.ground.call(at.x, at.y) + alt
	c.h = 0.0
	c.yaw_rate = 0.0
	c.vel = c.nose() * 100.0
	c.vy = vy
	c.thr = 0.7
