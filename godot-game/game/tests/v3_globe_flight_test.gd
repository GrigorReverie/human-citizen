extends SceneTree
## Flying over the whole planet (12-31, his plan step 2): past the old 24 km edge, the invisible jumps, another land,
## landing there, Ines flying to a tap on the globe, the save far from home, and home again.
## -- PART=jump|land|home|pilot|save (one start each; land takes go=<land>)
var main
var f := 0
var fails := 0
var step := 0
var t0 := 0
var o := {"save": "0", "time_run": "0", "t": "11", "wx": "0", "welcome": "0", "fly": "1", "falt": "300"}
var part := "jump"
var last := {}
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv[0] == "PART":
			part = kv[1]
		elif kv.size() == 2:
			o[kv[0]] = kv[1]
	if part == "land":
		o["falt"] = "90"
		o["go"] = o.get("go", "snow")
	if part == "save":
		o = {"save": "1", "new": "1", "time_run": "0"}
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
func done() -> bool:
	print("DONE %s fails=%d" % [part, fails])
	quit()
	return true
func _process(_d) -> bool:
	f += 1
	# (nothing is looked at here, only the jump part compares pictures; needs --fixed-fps)
	RenderingServer.render_loop_enabled = part == "jump" or f < 4
	if f < 40 or main.core == null and not main._parked:
		return false
	return call("_" + part)
# ---- the picture just before and just after a jump
func _jump() -> bool:
	var pl: Planet = main.ground.planet
	if f == 40:
		main.core.mode = "flight"
		main.core.pos = Vector2(500, 40959.5)
		main.rig._focus = Vector3(500, 400, 40959.5)
		main.core.vel = Vector2(1, 0)
		main.core.thr = 0.0
	if f == 68:
		last["b"] = root.get_texture().get_image()
	if f == 75:                                   # she stands still, then is put just over the line
		root.get_texture().get_image().save_png("/tmp/j0.png")
		last = {"b": last["b"], "img": root.get_texture().get_image(), "ll": pl.lat_lon(main.core.pos.x, main.core.pos.y), "y": main.ground.height_at(main.core.pos.x, main.core.pos.y), "p": main.core.pos}
		main.core.vel = Vector2.ZERO
		var d := pl.jump(Vector2(500, 41000))
		ok(d == Vector2(65536, -65536), "past %d m she jumps back by whole repeats (%s)" % [Planet.HOME_OUT, d])
		pl.origin = Vector2i.ZERO
		set_meta("d", d)
		main.core.pos.y = 40960.5                 # (the few metres over the line are what the pictures may differ by)
		last["dx"] = 40960.5 - last["p"].y
	if f == 77:
		var d: Vector2 = get_meta("d")
		ok(main.jumps == 1 and main.core.pos.distance_to(last["p"] + Vector2(0, last["dx"]) + d) < 30.0, "the game did it itself: x, z %s, origin %s" % [main.core.pos, pl.origin])
		var ll := pl.lat_lon(main.core.pos.x, main.core.pos.y)
		ok(ll.distance_to(last["ll"]) < 0.05, "the same place on the globe: %s, %s" % [last["ll"], ll])
		var a: Vector2 = main.core.pos
		pl.origin = Vector2i.ZERO
		var y0: float = main.ground.height_at(a.x - d.x, a.y - d.y)
		pl.origin = Vector2i(-d)
		ok(absf(main.ground.height_at(a.x, a.y) - y0) < 0.05, "and the same height under her (%.2f, %.2f)" % [y0, main.ground.height_at(a.x, a.y)])
	if f == 82:
		root.get_texture().get_image().save_png("/tmp/j1.png")
		var still := _apart(last["b"], last["img"])              # 7 frames with no jump between them
		var df := _apart(last["img"], root.get_texture().get_image())
		ok(df < still * 1.5 + 0.6, "nothing on the screen shows the jump: %.2f of 255 apart, %.2f without one" % [df, still])
		return done()
	return false
func _apart(a: Image, b: Image) -> float:
		var df := 0.0
		for y in range(200, 740, 6):                  # (the middle of the screen: no buttons, no notes)
			for x in range(4, 280, 6):
				if Vector2(x, y).distance_to(Vector2(196, 440)) > 70.0:
					var c := a.get_pixel(x, y) - b.get_pixel(x, y)
					df = maxf(df, 0.0) + absf(c.r) + absf(c.g) + absf(c.b)
		return df / (90.0 * 46.0) / 3.0 * 255.0
# ---- land in another land, step out, walk
func _land() -> bool:
	var c = main.core
	if step == 0:
		print("  over ", main.place_name(), " ", main.ground.planet.lat_lon(c.pos.x, c.pos.y))
		# how much of this land she can set down on, and where the nearest such spot is
		var good := 0
		var why := {}
		for i in 200:
			var q: Vector2 = c.pos + Vector2(180.0 * (i % 20 - 10), 180.0 * (i / 20 - 5))
			var r: Dictionary = main.play.land_check(q)
			good += 1 if r["ok"] else 0
			if not r["ok"]:
				why[r["why"]] = why.get(r["why"], 0) + 1
			elif not has_meta("q"):
				set_meta("q", q)
		print("  over %d of 100 spots will take her %s" % [good / 2, why])
		ok(good > 40, "there is open ground enough to land on (%d %%)" % (good / 2))
		if not main.play.land_check(c.pos)["ok"]:
			c.pos = get_meta("q", c.pos)
			c.hold_pos = c.pos
		main._land()
		step = 1
		t0 = f
	if step == 1 and (f - t0) % 300 == 299 and c != null:
		print("  over ", Time.get_ticks_msec(), " fps cap ", Engine.max_fps, " ", main._parked, main._landing, main._land_pending, " alt ", main.flight.alt, " v ", c.speed(), " mode ", c.mode, " ho ", c.ho, " pos ", c.pos)
	if step == 1 and (main._parked or f - t0 > 30 * 60):
		ok(main._parked, "landed in %s after %.0f s" % [main.place_name(), (f - t0) / 30.0])
		ok(absf(main._ship_at.y - main.ground.height_at(main._ship_at.x, main._ship_at.z)) < 1.5, "she stands on the ground there")
		return done()
	return false
# ---- a tap on the globe, and Ines flies there
func _pilot() -> bool:
	var c = main.core
	var pl: Planet = main.ground.planet
	if step == 0:
		var dv = main.hud.device
		dv.open("map")
		dv.open_t = 1.0
		step = 1
		t0 = f
	if step == 1 and f == t0 + 3:
		main.hud.device._to_globe()
	if step == 1 and f == t0 + 6:
		var dv = main.hud.device
		var want := Vector2(22.5, -6.0)                # in the red canyon, clear of the city there (a tap near one takes the city)
		var spot = dv.globe.on_sheet(want)
		dv.globe.zoom = 2.0
		dv.globe.step(0.03, dv._map_rect(), c.pos, 2.0, true)
		spot = dv.globe.on_sheet(want)
		dv._map_tap(spot)
		var got: Vector2 = pl.lat_lon(main.play.world.waypoint.x, main.play.world.waypoint.y)
		ok(got.distance_to(want) < 0.6, "tap on the globe marks that very place (%s, %s): %s" % [want, got, dv.waypoint_line()])
		last["d"] = c.pos.distance_to(main.play.world.waypoint)
		dv.close()
		main.pilot_on()
		step = 2
		t0 = f
		last["hi"] = 0.0
	if step == 2:
		last["hi"] = maxf(last["hi"], main.flight.alt)
		last["low"] = minf(last.get("low", 1e9), main.flight.alt) if f - t0 > 300 else 1e9
		if (f - t0) % 900 == 0:
			print("  over %s alt %.0f, %.0f m/s, %.1f km to go, %s" % [main.place_name(), main.flight.alt, c.ground_speed(), c.pos.distance_to(c.dest) / 1000.0 if c.dest != null else -1.0, c.mode])
		if c.arrived or f - t0 > 30 * 300:
			ok(c.arrived, "Ines took her %.0f km in %.0f s, %.0f m up at most, never under %.0f m" % [last["d"] / 1000.0, (f - t0) / 30.0, last["hi"], last["low"]])
			ok(main.place_name() == "Red canyon", "and that is where she is: " + main.place_name())
			return done()
	return false
# ---- saved in the air far from home, and picked up there again
func _where() -> Array:
	var pl: Planet = main.ground.planet
	var w = main.play.world
	var q: Vector3 = main.rig.target.global_position
	return [pl.lat_lon(q.x, q.z), pl.lat_lon(w.waypoint.x, w.waypoint.y) if w.waypoint != null else Vector2(99, 99),
		(w.PLACES["halden"]["at"] as Vector2) - pl.home_at(), pl.origin]
func _save() -> bool:
	if step == 0 and f == 45:
		main._take_off(true)
	if step == 0 and f == 90:
		main.core.pos = Vector2(500, 41500)
	if step == 0 and f == 100:
		main.play.world.waypoint = main.core.pos + Vector2(900, 300)
		main.play.world.waypoint_name = "Test"
		last = {"w": _where()}
		ok(main.ground.planet.origin != Vector2i.ZERO and main.play.save_now(), "saved in flight at %s" % last["w"][0])
		main.queue_free()
		main = load("res://pixel/pixel_valley.tscn").instantiate()
		main.set_meta("opts", {"save": "1", "time_run": "0"})
		root.add_child(main)
		step = 1
		t0 = f
	if step == 1 and f == t0 + 45:
		var w := _where()
		var a: Array = last["w"]
		ok(w[3] == a[3], "the same stretch of the planet (%s)" % w[3])
		ok((w[0] as Vector2).distance_to(a[0]) < 0.02, "he is where he was: %s, %s" % [a[0], w[0]])
		ok((w[1] as Vector2).distance_to(a[1]) < 0.001, "so is his waypoint: %s, %s" % [a[1], w[1]])
		ok((w[2] as Vector2).distance_to(a[2]) < 0.5, "and Halden stands where it stood: %s, %s" % [a[2], w[2]])
		main.play.save.wipe() if main.play.save.has_method("wipe") else null
		return done()
	return false
# ---- out over the edge, up to the ceiling, and turned round
func _home() -> bool:
	var c = main.core
	if step == 0:
		c.mode = "flight"
		c.thr = 1.0
		c.y += 3000.0
		c.pos = Vector2(11000, 200)
		main.rig._focus = Vector3(11000, 3300, 200)
		c.vel = c.nose() * 200.0
		step = 1
		t0 = f
		last = {"g": c.pos, "far": 0.0, "jolt": 0.0}
	var pl: Planet = main.ground.planet
	var ll := pl.lat_lon(c.pos.x, c.pos.y)
	if last.has("ll"):
		var d: float = pl.here_of(ll, c.pos).distance_to(pl.here_of(last["ll"], c.pos))
		last["jolt"] = maxf(last["jolt"], d)
	last["ll"] = ll
	last["far"] = maxf(last["far"], c.pos.distance_to(pl.home_at()))
	last["big"] = maxf(last.get("big", 0.0), maxf(absf(c.pos.x), absf(c.pos.y)))
	if step == 1 and f - t0 == 30 * 100:
		ok(last["far"] > 80000.0, "100 s on: %.0f km from home, over %s, at %.0f m/s" % [last["far"] / 1000.0, main.place_name(), c.ground_speed()])
		ok(main.jumps >= 1 and last["big"] < 110000.0, "%d jumps, the numbers never grew past %.0f km" % [main.jumps, last["big"] / 1000.0])
		ok(last["jolt"] < 60.0, "no jolt on the globe: at most %.0f m in a frame" % last["jolt"])
		c.h += PI                          # back the way she came
		c.vel = -c.vel
		step = 2
		t0 = f
	if step == 2 and (c.pos.distance_to(pl.home_at()) < 9000.0 or f - t0 > 30 * 240):
		ok(pl.origin == Vector2i.ZERO and c.pos.length() < 9000.0 and main.ground.planet_w(c.pos.x, c.pos.y) == 0.0, "home again after %.0f s, at %s" % [(f - t0) / 30.0, c.pos])
		return done()
	return false
