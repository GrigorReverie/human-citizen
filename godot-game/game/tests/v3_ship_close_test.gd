extends SceneTree
## Lighter on the phone inside the Brask (12-31: his phone read 255 and 265 MB in there, budget 256): her outside pictures and
## the land's out of view are let go while he is in her rooms, and are back before her roof goes on again: by the ramp, by
## the lift to the ground and from the pilot's seat.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s tests/v3_ship_close_test.gd
var main
var f := 0
var t0 := 0
var stage := "in"
var fails := 0
var bad := 0
var full := 0.0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "0", "wx": "0", "fleet": "1", "squad": "pick", "steps": "1", "welcome": "0", "t": "10", "at": "-40,9"})
	root.add_child(main)

func go(s: String) -> void:
	stage = s
	t0 = f

func end() -> void:
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)

func on(a: String) -> bool:
	return main.pieces._atlas_on.get(a, false) and not main.pieces.away.has(a)

func video() -> float:
	return Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0

func into(x: float, z: float, lv: String) -> void:
	main.captain.position = main._ship_at + Vector3(x, 0, z)
	main.sk.decks.wake(lv, Vector2(main._ship_at.x + x, main._ship_at.z + z))

func _process(_d: float) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 65 or f % 60 == 0
	if f < 60:
		return false
	# whenever her roof is on, or going on, her pictures are there and shown
	if main._parked and main.walk_in.fade < 0.98 and stage != "in" and f - t0 > 20 and not on("brask_landed"):
		bad += 1
	match stage:
		"in":
			if f == 60:
				full = video()
				ok(on("brask_landed"), "outside: her pictures are there")
				into(9.0, -1.2, "main")
			if f - t0 > 60 + 330:
				ok(not main.pieces._atlas_on.get("brask_landed", false) and not main.pieces._atlas_on.get("forest", false), "in her rooms: her outside and the forest are let go")
				var v := video()
				ok(v < full - 20.0 or DisplayServer.get_name() == "headless", "video memory %.0f MB, outside %.0f" % [v, full])
				var st: Array = main.sk.decks.route("main", Vector2(9.0, -1.2), "main", Vector2(-21, 0.5), 5.0)
				st.append({"k": "walk", "to": main._ship_at + Vector3(-36, 0, 2.0), "spd": 5.0, "max": 25.0})
				main.walk_steps(st, "Test")
				go("ramp")
		"ramp":
			if f - t0 > 60 and not main.auto_busy():
				ok(main.sk.decks.level == "" and bad == 0 and on("brask_landed"), "he runs out by the ramp: there in time (%d frames without)" % bad)
				bad = 0
				into(18.6, 1.6, "main")
				go("lift")
		"lift":
			if f - t0 == 300:
				ok(not on("brask_landed"), "in again: let go again")
				main.sk.decks.ride("ground")
			if f - t0 > 360 and not main.auto_busy():
				ok(main.sk.decks.level == "" and bad == 0 and on("brask_landed"), "down by the lift: there in time (%d frames without)" % bad)
				bad = 0
				into(24.0, 0.0, "up")
				go("seat")
		"seat":
			if f - t0 == 300:
				ok(not on("brask_landed"), "on the flight deck: let go")
				main.play.press("sys:sit")
			if f - t0 > 330 and main.aboard_parked and f - t0 == 480:
				ok(on("brask_landed"), "in the pilot's seat: hers are back")
				main.ui_press("step_engines")
			if f - t0 > 490 and main.aboard_parked and main.engines_on:
				main.lift_off()
			if f - t0 > 700 and (not main._parked and main.pieces.away.is_empty() or f - t0 > 1500):
				ok(not main._parked and bad == 0 and main.pieces.away.is_empty(), "she lifts: nothing missing (%d frames, away %s, parked %s, phase %s, %.1f s)" % [bad, main.pieces.away.keys(), main._parked, main.flight.phase, (f - t0 - 480) / 30.0])
				end()
	return false
