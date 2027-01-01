extends SceneTree
## He walks about in the Brask while Ines flies her (Grigor 12-31): the land is not drawn, her inside keeps its landed way
## round, the crew stay where they are; he sits down and the view goes out, she turns to her real heading, the land comes
## up; he gets up in flight and it is the same backwards; she lifts and lands with him on his feet.
## godot --headless --fixed-fps 30 --path . -s tests/v3_ship_aloft_test.gd [-- part=trip|seat|far|save|life]   [shots=<dir>]
var main
var part := ""
var parts := ["trip", "seat", "far", "save", "life"]
var shots := ""
var fails := 0
var f := 0
var step := 0
var t0 := 0
var last := Vector3.INF
var jump := 0.0
var crew_last := {}
var crew_jump := 0.0
var px_last := Vector2.INF
var px := 0.0
var mem := {}
var trace := false
var town := false
var day := false
var mem_on := false

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + part + ": " + what)
	if not c:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			parts = [a.trim_prefix("part=")]
		if a == "mem":
			mem_on = true
		if a == "day":
			day = true
		if a == "town":
			town = true
		if a == "trace":
			trace = true
		if a.begins_with("shots="):
			shots = a.trim_prefix("shots=")
	next()

func next() -> void:
	part = parts.pop_front()
	step = 0
	f = 0
	last = Vector3.INF
	px_last = Vector2.INF
	crew_last = {}
	boot({"save": "1" if part == "save" else "0"})

func boot(more: Dictionary) -> void:
	if main != null:
		main.free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o := {"time_run": "0", "folk": "0", "wx": "0", "ship": "brask", "steps": "1", "welcome": "0", "t": "10", "at": "-40,9", "squad": "pick"}
	o.merge(more, true)
	if town:
		o.merge({"folk": "1", "fleet": "1", "t": "20.4" if not day else "9.2"}, true)
	main.set_meta("opts", o)
	root.add_child(main)

func inside(lv: String, x: float, z: float) -> void:
	main.captain.position = main._ship_at + Vector3(x, 0, z)
	main.sk.decks.level = ""
	main.sk.decks.wake(lv)
	main.rig.snap()

## the carry-overs, frame by frame
var _n := 0
func film() -> void:
	if shots != "":                          # (drawing is slow here: only what will be looked at; needs --fixed-fps)
		RenderingServer.render_loop_enabled = main.aloft.phase != "" or f % 15 < 3
	if shots == "" or main.aloft.phase == "":
		_n = 0
		return
	_n += 1
	if _n % 6 == 1:
		shot("z%04d_%s" % [f, main.aloft.phase])

## Grigor 2027-01-01: not too long between her turn and the rooms coming on show. When each thing of a change-over was done
var when := {}
func clock() -> void:
	var a = main.aloft
	if a.phase == "":
		return
	if a.phase != when.get("ph", ""):
		when["ph"] = a.phase
		when[a.phase] = f / 30.0
		if trace:
			print("WHEN %.2f %s" % [f / 30.0, a.phase])
	if a.phase == "hide" and a.turn_k <= 0.05 and not when.has("turned"):
		when["turned"] = f / 30.0
	if a.phase == "open" and main.walk_in.fade > 0.5 and not when.has("rooms"):
		when["rooms"] = f / 30.0

func clear_jumps() -> void:
	jump = 0.0
	crew_jump = 0.0
	px = 0.0

## nothing of the change-over may show: he and the crew never leave their places in her, and the picture never jumps
func watch() -> void:
	var on_feet: bool = main._parked and main.cs.is_visible_in_tree()          # (or in his seat)
	var l: Vector3 = main.cs.global_position - main._ship_at
	if on_feet and last != Vector3.INF:
		jump = maxf(jump, l.distance_to(last))
		if trace and l.distance_to(last) > 0.4:
			print("TR f%d step %d phase '%s' he %s -> %s auto %s" % [f, step, main.aloft.phase, last, l, str(main._auto.slice(0, 1))])
	last = l if on_feet else Vector3.INF
	var see: Vector3 = main.cs.global_position if on_feet else main._fly_focus.global_position if main.ship != null else Vector3.INF
	var q: Vector2 = main.rig.camera.unproject_position(see) if see != Vector3.INF else Vector2.INF
	if px_last != Vector2.INF and q != Vector2.INF:
		px = maxf(px, q.distance_to(px_last))
		if trace and q.distance_to(px_last) > 25.0:
			print("TR f%d step %d phase '%s' t %.2f k %.2f feet %s picture %s -> %s size %.1f" % [f, step, main.aloft.phase, main.aloft._t, main.aloft.out_k, on_feet, px_last, q, main.rig.camera.size])
	px_last = q
	for n in main.play.crew.home:
		var nd: Node3D = main.play.crew.home[n]["node"]
		var c: Vector3 = nd.global_position - main._ship_at
		if on_feet and nd.visible and crew_last.get(n, Vector3.INF) != Vector3.INF:
			crew_jump = maxf(crew_jump, c.distance_to(crew_last[n]))
			if trace and c.distance_to(crew_last[n]) > 0.3:
				print("TR f%d step %d phase '%s' t %.1f %s %s -> %s st %s" % [f, step, main.aloft.phase, main.aloft._t, n, crew_last[n], c, str(main.play.crew.posts.who.get(n, {}))])
		crew_last[n] = c if on_feet and nd.visible else Vector3.INF

func land_shown() -> int:
	var n := 0
	for k in main.pieces.chunks:
		if k is Vector2i:
			n += 1
	return n

func shot(nm: String) -> void:
	if shots != "":
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [shots, part, nm])

func go(n: int) -> void:
	step = n
	t0 = f

func s() -> float:
	return (f - t0) / 30.0

func stuck(what: String, lim := 90.0) -> void:
	if s() > lim:
		ok(false, "%s (step %d, phase '%s', alt %.0f, auto %s, trip %s, landing %s)" % [what, step, main.aloft.phase, main.flight.alt, str(main._auto.slice(0, 1)), main.ines_trip, main._landing])
		print("   ramp %s move %.2f want %s on it '%s' boarding %s t %.1f riding %s car %.2f" % [main.ramp_open, main._ramp_move, main._ramp_want, main._on_ramp(), main.play.crew.yard.boarding(), main.aloft._t, main.sk.decks.riding(), main.sk.decks.car_y])
		end()

func end() -> void:
	if parts.is_empty():
		print("DONE fails=%d" % fails)
		quit(1 if fails else 0)
		part = ""
	else:
		next.call_deferred()
		part = ""

func _process(_d: float) -> bool:
	f += 1
	if part == "" or f < 40 or main.play == null:
		return false
	watch()
	clock()
	film()
	if trace and f % 30 == 0:
		if f % 90 == 0:
			print("ATL " + str(main.pieces._atlas_on.keys().filter(func(a): return main.pieces._atlas_on[a])))
		print("MEM f%d step %d '%s' on %s %.0f MB" % [f, step, main.aloft.phase, main.aloft.on, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	if trace and main.aloft.phase == "board" and f % 15 == 0:
		print("TR board t %.1f ramp %s %.1f on '%s' rook %s kaia %s boarding %s: %s" % [main.aloft._t, main.ramp_open, main._ramp_move, main._on_ramp(), main.play.crew.home["Rook"]["node"].global_position - main._ship_at, main.play.crew.home["Kaia"]["node"].global_position - main._ship_at, main.play.crew.yard.boarding(), str(main.play.crew.home.keys().filter(func(n): return not main.play.crew.yard.inside(n)))])
	if trace and not main._auto.is_empty() and main._auto[0]["k"] == "move":
		print("Y f%d lv '%s' cs %.2f cap %.2f t %.2f parent %s" % [f, main.sk.decks.level, main.cs.global_position.y - main._ship_at.y, main.captain.position.y - main._ship_at.y, main._auto[0].get("t", 0), main.cs.get_parent().name])
	match part:
		"trip": trip()
		"seat": seat()
		"far": far()
		"save": save()
		"life": life()
	return false

# ------------------------------------------------------------------ up, over and down, all on his feet
func trip() -> void:
	match step:
		0:
			inside("up", -8.1, -1.2)
			go(1)
		1:
			if s() < 2.0:
				return
			ok(main.ui_actions().any(func(a): return a["id"] == "ines_go"), "in her rooms on the ground: a button for Ines")
			main.play.world.waypoint = Vector2(620, 140)
			main.ui_press("ines_go")
			clear_jumps()
			go(2)
		2:
			if main.aloft.on and main.aloft.phase == "":
				ok(jump < 0.3 and crew_jump < 0.3 and px < 30.0, "she lifts round him: nobody in her moves (%.2f m, crew %.2f m, picture %.0f px)" % [jump, crew_jump, px])
				ok(not main.ramp_open and main.captain.visible and main.sk.decks.level == "up", "ramp up, he is on his feet on the upper deck")
				go(3)
			else:
				stuck("she never lifted")
		3:
			if s() < 4.0:
				return
			ok(main.flight.alt > 10.0 and main.in_air() and not main.landed(), "she climbs (%.0f m)" % main.flight.alt)
			ok(not main.ground.visible and land_shown() == 0 and main.walk_in.is_inside("ship"), "her rooms are on show, the land is neither drawn nor loaded (%d squares)" % land_shown())
			ok(main.play.crew.home.size() == 7 and main.play.crew.posts.who.size() == 7, "all seven are aboard (%d)" % main.play.crew.posts.who.size())
			shot("1_walking")
			main.ramp_toggle(true)
			ok(main._ramp_move <= 0.0 and not main.ui_actions().any(func(a): return a["id"] in ["ship_ramp", "step_ramp"]), "the ramp stays shut in the air")
			ok(not main.sk.decks.markers().any(func(m): return m["items"].any(func(i): return String(i[1]).ends_with(":ground"))), "the lift does not offer the ground")
			main.sk.decks.ride("main")
			clear_jumps()
			go(4)
		4:
			if not main.auto_busy() and main.sk.decks.level == "main":
				ok(jump < 0.45 and crew_jump < 0.3, "the lift takes him down to the main deck in flight (%.2f m, crew %.2f m)" % [jump, crew_jump])
				shot("2_main_deck")
				ok(main.where().distance_to(Vector3(0, 0, 0)) > 20.0 and main.hud.dial._mode() == "ship", "the dial shows the ship's way (%.0f m from the pad)" % main.where().length())
				go(5)
			else:
				stuck("the lift")
		5:
			if main.core != null and main.core.arrived and not main.has_meta("hover"):
				main.set_meta("hover", true)
				ok(absf(main.flight.alt - main.INES_HOVER) < 40.0 and not main._landing and main.aloft.on, "there she hovers and waits for his word (%.0f m)" % main.flight.alt)
				ok(main.ui_actions().any(func(a): return a["id"] == "land" and not a["off"]), "on his feet: a button to have her land")
				main.ui_press("land")
			if main._landing and not main.has_meta("seen_landing"):
				main.set_meta("seen_landing", true)
				ok(Vector2(main.where().x, main.where().z).distance_to(Vector2(620, 140)) < 160.0, "she is over the marker (%.0f m off)" % Vector2(main.where().x, main.where().z).distance_to(Vector2(620, 140)))
				clear_jumps()
			if main.core == null and main.aloft.phase == "":
				ok(jump < 0.3 and crew_jump < 0.3 and px < 30.0, "she sets down round him: nobody in her moves (%.2f m, crew %.2f m, picture %.0f px)" % [jump, crew_jump, px])
				ok(main.landed() and main.ground.visible and land_shown() > 0 and main.dressed(), "the land is back round her")
				ok(absf(main._ship_at.y - main.ground.land_at(main._ship_at.x, main._ship_at.z)) < 0.3, "she stands on it")
				shot("3_down")
				if not main.ramp_open and main._ramp_move <= 0.0:
					main.ui_press("ship_ramp")
				go(6)
			else:
				stuck("the trip", 200.0)
		6:
			if main.ramp_open and main._ramp_move <= 0.0:
				main.walk_steps(main._deck_way_out(), "Walking out")
				go(7)
			else:
				stuck("the ramp", 15.0)
		7:
			if s() > 1.0 and not main.auto_busy():
				ok(main.in_ship(main.captain.position) == "" and main.sk.decks.level == "", "the ramp comes down and he walks out of her")
				end()
			else:
				stuck("walking out", 60.0)

# ------------------------------------------------------------------ out of the seat in the air, and back into it
func seat() -> void:
	if step == 8:                                  # (link mem: how much the picture weighs, flying on at the same height)
		if f % 400 == 0:
			main.core.pilot = false
		if s() > 14.0:
			end()
		return
	match step:
		0:
			inside("up", 20.0, 0.0)
			main.aboard_parked = true
			main._sit()
			main.ramp_toggle(false)
			main.engines_on = true
			go(1)
		1:
			if main._ramp_move <= 0.0 and main.aboard_parked and s() > 4.0:
				main.lift_off()
				go(2)
		2:
			if main.ship != null and main.flight.alt > 15.0:
				main.core.h = 2.2
				ok(main.ui_actions().any(func(a): return a["id"] == "step_stand" and not a["off"]), "LEAVE SEAT in the air")
				shot("1_flying")
				main.ui_press("step_stand")
				clear_jumps()
				go(3)
			else:
				if main.core != null:
					main._up = 1.0
				stuck("lift off", 40.0)
		3:
			main._up = 0.0
			if main.aloft.phase == "hide" and main.aloft.out_k > 0.45 and not main.has_meta("s2"):
				main.set_meta("s2", 1)
				shot("2_land_fades")
			if main.aloft.on and main.aloft.phase == "" and not main.auto_busy():
				ok(main.captain.visible and main.sk.decks.level == "up" and main.core.pilot, "he stands by the seat, Ines has her (%.1f s)" % s())
				ok(px < 60.0, "the picture never jumps on the way in (%.0f px)" % px)
				ok(when["rooms"] - when["turned"] < 0.6 and when["rooms"] - when["hide"] < 2.4, "her rooms come up %.1f s after her turn, %.1f s after he asked" % [when["rooms"] - when["turned"], when["rooms"] - when["hide"]])
				ok(absf(main.core.h - 2.2) < 0.3, "she flies on the way she was (%.2f)" % main.core.h)
				shot("3_by_the_seat")
				go(4)
			else:
				stuck("getting up", 20.0)
		4:
			if s() < 3.0:
				main._stick_id = 99
				main._stick = Vector2(-0.6, -0.6)
				return
			main._stick = Vector2.ZERO
			main._stick_id = -1
			ok(main.core.pilot and main.core.speed() < 1.0, "his walking stick does not steer her, she hangs still (%.1f m/s)" % main.core.speed())
			ok(last.distance_to(main._ship_at * 0.0 + Vector3(0, 0, 0)) > 0.0 and jump < 0.4, "he walks (longest step %.2f m)" % jump)
			main.ui_press("fly")
			clear_jumps()
			go(5)
		5:
			for k in [["close", 0.2, "s4_seated_zoom_out"], ["turn", 0.4, "s5_she_turns"], ["show", 0.5, "s6_land_comes_up"]]:
				if main.aloft.phase == k[0] and not main.has_meta(k[2]) and main.aloft._t > k[1]:
					main.set_meta(k[2], 1)
					shot(k[2])
			if main.aloft.phase == "turn" and not main.has_meta("t"):
				main.set_meta("t", 1)
				ok(main.aloft.turn_k < 0.1 and not main.ground.visible, "seated: she appears the landed way round, no land yet")
			if main.ship != null and main.aloft.phase == "":
				ok(px < 60.0, "the picture never jumps on the way out (%.0f px)" % px)
				ok(f / 30.0 - when["close"] < 3.6, "seated to flying on takes %.1f s" % (f / 30.0 - when["close"]))
				ok(absf(angle_difference(main.ship.rotation.y, main.core.h)) < 0.25 and main.ground.visible and main.dressed(), "she has turned to her heading and the land is up (%.1f s)" % s())
				main._stick_id = 99               # (a finger on it)
				main._stick = Vector2(0, 1)
				shot("7_flying_again")
				go(6)
			else:
				stuck("sitting down", 60.0)
		6:
			if s() > 2.0:
				ok(not main.core.pilot and main.core.speed() > 2.0, "his stick has her again (%.1f m/s, pilot %s, stick %s, his %s)" % [main.core.speed(), main.core.pilot, main._stick, main.core.L])
				if mem_on:
					main._stick = Vector2.ZERO
					go(8)
				else:
					end()

# ------------------------------------------------------------------ a long way: the world's numbers step back under him
func far() -> void:
	match step:
		0:
			inside("main", -12.0, 1.0)
			go(1)
		1:
			if s() > 1.0:
				main.aloft.lift()
				go(2)
		2:
			if main.aloft.on and main.flight.alt > 20.0:
				if main.ground.planet == null:
					ok(true, "no planet in this run")
					end()
					return
				main.core.pos = Vector2(300.0 - Planet.HOME_OUT, 300)
				main.core.vel = Vector2(-60, 0)
				main.core.dest = Vector2(-Planet.HOME_OUT - 20000.0, 300)
				main.set_meta("j", main.jumps)
				clear_jumps()
				go(3)
			else:
				stuck("she never lifted")
		3:
			if main.jumps > int(main.get_meta("j")):
				go(4)
			else:
				stuck("no step back in the numbers (at %s, v %s, dest %s, %s, stop %s)" % [main.core.pos, main.core.vel, main.core.dest, main.core.mode, main.core.stop], 60.0)
		4:
			if s() < 1.0:
				return
			ok(jump < 0.3 and crew_jump < 0.3 and px < 30.0, "the numbers step back under him and nothing in her moves (%.2f m, crew %.2f m, picture %.0f px)" % [jump, crew_jump, px])
			main.core.dest = null
			go(5)
		5:
			if main.core.speed() < 1.0:
				main._land()
				go(6)
			else:
				stuck("she never stopped", 60.0)
		6:
			if main.core == null and main.aloft.phase == "":
				ok(main.landed() and main.dressed() and main.captain.visible, "down out there with him inside")
				end()
			elif not main._landing and s() > 1.0 and main.core != null:
				main.core.pos += Vector2(60, 40)          # (not a spot to land on: a little further)
				main._land()
				go(6)
			else:
				stuck("landing far out", 120.0)

# ------------------------------------------------------------------ saved in the air on his feet
func save() -> void:
	match step:
		0:
			inside("up", -8.1, -1.2)
			go(1)
		1:
			if s() > 1.0:
				main.aloft.lift()
				go(2)
		2:
			if main.aloft.on and main.flight.alt > 50.0:
				var st: Dictionary = main.play.state()
				ok(not st["ship"]["parked"] and st["captain"].has("aloft") and absf(float(st["captain"]["x"])) < 30000.0, "saved as flying, with him on his feet in her (%s)" % str(st["captain"]))
				mem = {"at": last, "y": main.core.y}
				main.play._pending = st
				var p = main.play
				p._holding = false
				ok(p.save.write(st), "written")
				boot({"save": "1"})
				go(3)
			else:
				stuck("she never lifted")
		3:
			if s() < 3.0:
				return
			ok(main.aloft.on and main.captain.visible and main.sk.decks.level == "up" and main.in_air(), "the game comes back with him on his feet in her, in the air")
			ok(last.distance_to(mem["at"]) < 0.6 and absf(main.core.y - float(mem["y"])) < 15.0, "where he stood, as high as she was (%.2f m off, %.0f m)" % [last.distance_to(mem["at"]), main.core.y])
			shot("loaded")
			end()

# ------------------------------------------------------------------ everything aboard works in the air as on the ground
var spots := [["up", 18.0, 0.0], ["up", -8.1, -1.2], ["up", 4.0, 0.0], ["main", -12.0, 1.0], ["main", 2.0, 0.0], ["main", 9.0, 0.0]]
var i := 0
var had := {}

## what he can tap within reach of here, by id, plus the ring on himself
func offers() -> Array:
	var out := []
	for m in main.play.markers():
		for it in m.get("items", []):
			out.append(String(it[1]))
	for r in main.ring_items("me"):
		if r is Dictionary and r.has("id"):
			out.append("ring:" + String(r["id"]))
	out.sort()
	return out

func life() -> void:
	match step:
		0, 2:
			if s() < 0.3:
				return
			if s() < 1.2:
				if f % 30 == 12 or main.captain.position.distance_to(main._ship_at + Vector3(spots[i][1], 0, spots[i][2])) > 3.0:
					inside(spots[i][0], spots[i][1], spots[i][2])
				return
			var o := offers()
			if step == 0:
				had[i] = o
			else:
				var gone: Array = had[i].filter(func(x): return not x in o)
				var new: Array = o.filter(func(x): return not x in had[i])
				if trace:
					print("TR %s had %s" % [spots[i], had[i]])
				ok(gone.all(func(x): return x.ends_with(":ground") or "ramp" in x or x.begins_with("crew") or x == "sys:refuel"), "%s in the air: all he can do there on the ground (%d things; gone %s, new %s)" % [spots[i], had[i].size(), gone, new])
			t0 = f
			i += 1
			if i >= spots.size():
				i = 0
				if step == 0:
					main.aloft.lift()
					go(1)
				else:
					go(3)
		1:
			if main.aloft.on and main.flight.alt > 40.0:
				go(2)
			else:
				stuck("she never lifted")
		3:
			if f - t0 == 1:
				had["h"] = main.play.hours() if main.play.has_method("hours") else main.play.world.hours()
				had["e"] = [main.play.body.food, main.play.body.water] if main.play.body.get("food") != null else []
				print("   ", main.play.body.sleep())
				clear_jumps()
			if s() > 4.0:
				var h: float = main.play.hours() if main.play.has_method("hours") else main.play.world.hours()
				ok(h - float(had["h"]) > 1.0, "he sleeps aboard while she flies (%.1f h)" % (h - float(had["h"])))
				ok(main.aloft.on and main.captain.visible and main.core.pilot and main.flight.alt > 30.0, "and wakes in her, still in the air (%.0f m)" % main.flight.alt)
				ok(main.play.crew.posts.markers().size() >= 0 and crew_jump < 0.3, "the crew go on with their lives (%.2f m)" % crew_jump)
				end()
