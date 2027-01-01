extends SceneTree
## Squad BOARD / DISEMBARK the parked Brask + the ramp button (Grigor 12-24 05:21-05:23Z: "a way to get the squad to
## board the ship ... and to deboard", "a button to raise and lower the ramp").
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_board_test.gd
var main
var hud
var f := 0
var t0 := 39
var stage := "start"
var fails := 0
var out_n := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func acts() -> Array:
	return main.ui_actions().map(func(a): return String(a["id"]))

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "steps": "1", "move": "tap", "at": "-15,3"})
	root.add_child(main)

func _go(s: String) -> void:
	stage = s
	t0 = f

func cr():
	return main.play.crew

func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	if hud == null:
		hud = main.hud
	var el := f - t0
	match stage:
		"start":
			main.play.press("crew_all:follow")
			_go("gather")
		"gather":
			if el == 60:
				ok(hud.squad.moment() == "ship", "by the parked Brask: the ship shouts (%s)" % hud.squad.moment())
				for e in cr().squad():
					if not bool(e["in_rover"]):
						out_n += 1
				hud.squad.do_shout("board")
				_go("boarding")
		"boarding":
			if cr().flown.size() >= out_n and out_n > 0:
				ok(true, "BOARD: all %d walked up the ramp (%.0f s)" % [out_n, el / 30.0])
				ok(hud.squad.moment() == "shipin", "aboard: the shouts offer DISEMBARK")
				hud.squad.do_shout("disembark")
				_go("down")
			elif el > 30 * 60:
				ok(false, "BOARD: aboard %d of %d" % [cr().flown.size(), out_n])
				_go("end")
		"down":
			if el == 2:
				var vis := 0
				for n in cr().members():
					if cr().node_of(n).visible:
						vis += 1
				ok(cr().flown.is_empty() and vis >= out_n, "DISEMBARK: everyone back out, following")
				# Rook stays out on a hold, away from the ship
				var far: Vector3 = main._ship_at + Vector3(-70, 0, 0)
				cr().node_of("Rook").global_position = Vector3(far.x, main.ground.height_at(far.x, far.z), far.z)
				cr().order("Rook", "hold")
				main.ui_press("fly")
				_go("aboard")
		"aboard":
			if main.aboard_parked:
				ok(acts().has("step_ramp"), "aboard: RAMP button (%s)" % str(acts()))
				_go("ramp_free")
			elif el > 30 * 40:
				ok(false, "he boarded")
				_go("end")
		"ramp_free":                          # the crew walks in when it likes, and the ramp waits for whoever is on it
			if main._on_ramp() == "" or el > 30 * 40:
				ok(main._on_ramp() == "", "nobody stands on the ramp for good")
				main.ui_press("step_ramp")
				_go("ramp_up")
		"ramp_up":
			if el == 2:
				ok(not main.ramp_open, "ramp coming up: shut at once")
			if el == 30 * 4:
				var r: Vector3 = main._ship_at + Vector3(main.sk.ramp_x.y - 1.5, 0, main.sk.foot.z)
				ok(main._solid(r), "ramp up: her stern is solid")
				main.ui_press("step_ramp")
			if el == 30 * 8:
				ok(main.ramp_open, "RAMP DOWN again")
				_go("wait_crew")
		"wait_crew":
			if cr().left_outside() == ["Rook"] or el > 30 * 60:
				ok(cr().left_outside() == ["Rook"], "the others came aboard with him; Rook left out (%s)" % str(cr().left_outside()))
				main.ui_press("step_engines")
				_go("spool")
		"spool":
			if main.engines_on:
				main.ui_press("step_lift")
				_go("warned")
			elif el > 30 * 8:
				ok(false, "spooled")
				_go("end")
		"warned":
			if el == 3:
				var said := ""
				for t in hud._toasts:
					said += String(t[0])
				ok(main.aboard_parked and said.contains("Rook"), "LIFT OFF: Ines says Rook is outside (%s)" % said)
				main.ui_press("step_lift")
			if el == 8:
				ok(not main.ramp_open, "second LIFT OFF: ramp comes up first")
			if main.flight.phase == "air" or el > 30 * 12:
				ok(main.flight.phase == "air", "then she lifts")
				_go("end")
		"end":
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
