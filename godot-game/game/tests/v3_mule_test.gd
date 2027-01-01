extends SceneTree
## The Mule (Grigor 12-29: "Can we put that small ship in? ... And work on that interior"): walk aboard, through her
## rooms to the seat, spool up, lift off, gear up, FLIGHT, land on the pad, stand up, walk about, get out.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_mule_test.gd [-- shot]
var main
var hud
var f := 0
var t0 := 39
var stage := "outside"
var fails := 0
var poses := {}
var zones := {}
var sets := {}
var opened := 0
var away := false
var out_at := Vector3.ZERO

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/mule_%s.png" % n)

func acts() -> Array:
	return main.ui_actions().map(func(a): return String(a["id"]))

func _initialize():
	var o := {"save": "0", "time_run": "0", "t": "10", "steps": "1", "move": "tap", "at": "-13,5"}
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)

func _go(s: String) -> void:
	stage = s
	t0 = f

func rel() -> Vector3:
	return main.captain.global_position - main._ship_at

func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	if hud == null:
		hud = main.hud
	var el := f - t0
	poses[main._pose] = true
	if main.captain.visible:
		zones[main.in_ship(main.captain.global_position)] = true
	if main.ship != null:
		sets[String(main.ship.frame).get_slice(" ", 0)] = true
	if el > 30 * 60:
		ok(false, "stuck in %s at %s (%s)" % [stage, str(rel()), main._auto_what])
		quit(1)
		return true
	match stage:
		"outside":
			if el == 20:
				ok(main.sk.id == "mule" and acts().has("fly"), "by the Mule: FLY (%s)" % str(acts()))
				ok(main._solid(main._ship_at + Vector3(-3, 0, 2.0)), "her hull is solid")
				ok(not main._solid(main._ship_at + Vector3(-4, 0, 0.3)), "her hold is open")
				ok(main._solid(main._ship_at + Vector3(-5.5, 0, 1.4)), "the crates in it are solid")
				snap("1_outside")
				main.ui_press("fly")
				_go("walk_in")
		"walk_in":
			if main.in_ship(main.captain.global_position) == "hold" and opened == 0:
				opened = f
			if opened > 0 and f == opened + 25:
				ok(main.walk_in.is_inside("ship"), "inside: her roof is off")
				snap("2_hold")
			if main.in_ship(main.captain.global_position) == "cabin" and rel().x > -0.3 and not zones.has("snapc"):
				zones["snapc"] = true
				ok(absf(rel().y - 1.4) < 0.1, "on her deck (%.2f)" % rel().y)
				snap("3_cabin")
			if main.aboard_parked:
				ok(zones.has("hold") and zones.has("cabin"), "he walked ramp, hold, cabin (%s) in %.1f s" % [str(zones.keys()), el / 30.0])
				ok(acts()[0] == "step_engines" and acts().has("step_stand") and not acts().has("step_out"), "seat: %s" % str(acts()))
				_go("seated")
		"seated":
			if el == 20:
				ok(main.cs.visible and not main.captain.visible, "he is seen in the pilot's seat")
				snap("4_seat")
				main.ui_press("step_stand")
			if el == 110:                    # (out of the chair and a step to beside it: 2.3 s since 12-31)
				ok(main.captain.visible and not main.aboard_parked and not main.auto_busy(), "STAND UP: free inside her (%s)" % str(rel()))
				ok(not main._trapped(main.captain.global_position), "not stuck standing by the seat")
				_go("roam")
		"roam":
			# on foot by the stick, down the middle to the ramp: slides round what is in the way
			var cam: Basis = main.rig.camera.global_basis
			var goal: Vector3 = main._ship_at + (Vector3(1.5, 0, 0) if rel().x > 1.75 else Vector3(-6.4, 0, 0))
			var d: Vector3 = (goal - main.captain.global_position)
			d.y = 0
			d = d.normalized()
			var r := Vector3(cam.x.x, 0, cam.x.z).normalized()
			var u := Vector3(-cam.z.x, 0, -cam.z.z).normalized()
			main._stick_id = 99
			main._stick = Vector2(d.dot(r), d.dot(u)) * 0.6
			if rel().x < -5.8:
				main._stick = Vector2.ZERO
				main._stick_id = -1
				ok(true, "walked by the stick from the cockpit to the hold (%.1f s)" % (el / 30.0))
				main.ramp_toggle(false)
				_go("ramp_up")
			elif el > 30 * 25:
				ok(false, "stick walk stuck at %s" % str(rel()))
				quit(1)
				return true
		"ramp_up":
			# he raises the ramp, then sits down (Grigor 12-30: "When I sat down to fly, the ramp went back down")
			if main._ramp_move <= 0.0:
				ok(not main.ramp_open and main._pose == "mule_shut", "he raised the ramp from inside (%s)" % main._pose)
				main.ui_press("fly")
				_go("again")
		"again":
			if main.ramp_open or main._ramp_move > 0.0:
				ok(false, "sitting down lowered the ramp he had raised")
				quit(1)
				return true
			if main.aboard_parked:
				ok(main._pose == "mule_shut", "seated, and the ramp he raised is still up (%s)" % main._pose)
				main.ui_press("step_engines")
				_go("spool")
		"spool":
			if main.engines_on:
				main.ui_press("step_lift")
				_go("shut")
		"shut":
			if el == 45:
				snap("5_ramp")
			if main._pods_k > 0.85 and not zones.has("snapp"):
				zones["snapp"] = true
				snap("6_pods")
			if main.flight.phase == "air":
				ok(["mule_ramp1", "mule_ramp2", "mule_shut", "mule_pods1", "mule_pods2"].all(func(p): return poses.has(p)), "ramp folds, pods swing (%s)" % str(poses.keys()))
				_go("climb")
		"climb":
			if main.flight.alt > 10.0:
				snap("7_hover")
				main.ui_press("step_gear")
				_go("gear")
		"gear":
			if main.ship.gear > 0.99:
				ok(sets.has("hover") and sets.has("lift"), "pictures: %s" % str(sets.keys()))
				main.ctl.clear_goto()
				main.core.toggle_mode(main.flight.alt)
				_go("flight")
		"flight":
			main.core.thr = 0.5
			if el == 30 * 14:
				ok(main.core.mode == "flight" and sets.has("cruise") and sets.has("swing"), "FLIGHT: pods swing aft (%s), %.0f m/s" % [str(sets.keys()), main.core.speed()])
				snap("8_flight")
				var o: Dictionary = main.get_meta("opts")          # land=444,-34: down away from the pad (the cave butte)
				var lp := Vector2(9, -7)
				if o.has("land"):
					away = true
					lp = Vector2(float(String(o["land"]).get_slice(",", 0)), float(String(o["land"]).get_slice(",", 1)))
				main.core.pos = lp
				main.core.y = main.ground.height_at(lp.x, lp.y) + 40.0
				main.core.vel = Vector2.ZERO
				main.core.thr = 0.0
				main.ui_press("step_gear")
				main.ui_press("land")
				_go("land")
			if el > 30 * 14:
				return false
		"land":
			if main._parked:
				ok(away or Vector2(main._ship_at.x, main._ship_at.z).length() < 0.1, "on the middle of the pad (%s)" % str(main._ship_at))
				_go("down")
		"down":
			if el == 5:
				snap("9_landed")
			if el == 80:
				ok(main._pose == "mule_shut" and main.walk_in.is_inside("ship"), "pods level again, her room open (%s)" % main._pose)
				snap("10_landed_in")
				ok(acts().has("step_stand") and not acts().has("step_out"), "landed: LEAVE SEAT, no GET OUT (%s)" % str(acts()))
				main.ui_press("step_stand")
				_go("left_seat")
		"left_seat":
			if main.ramp_open or main._ramp_move > 0.0:
				ok(false, "LEAVE SEAT lowered the ramp")
				quit(1)
				return true
			if el == 90:
				ok(main.captain.visible and not main.auto_busy() and not main.aboard_parked and main._pose == "mule_shut", "LEAVE SEAT: on his feet inside, the ramp still up (%s)" % str(rel()))
				ok(acts().has("ship_ramp"), "RAMP DOWN is by his thumb (%s)" % str(acts()))
				snap("10b_left_seat")
				main.ctl.goto_screen(main.rig.camera.unproject_position(main._ship_at + main.sk.foot + Vector3(-1.5, 0, 0)))
				ok(not main.auto_busy() and not main.ramp_open and main.ctl.goto == null, "a tap outside with the ramp up: told, not walked into the wall")
				main.ui_press("ship_ramp")
				_go("ramp_down")
		"ramp_down":
			if main.ramp_open and main._ramp_move <= 0.0 and el > 5:
				ok(rel().x > 0.0 and not acts().has("ship_ramp"), "the ramp is down, he stands where he was (%s)" % str(rel()))
				# a tap on her deck in the next room: he goes there, round the seats
				main.ctl.goto_screen(main.rig.camera.unproject_position(main._ship_at + Vector3(-1.2, main.sk.floor_y, 0.0)))
				_go("deck")
		"deck":
			if el > 30 and main.ctl.goto == null and not main.auto_busy():
				ok(Vector2(rel().x + 1.2, rel().z).length() < 0.8, "a tap on the deck: he walks to that spot, round the seats (%s)" % str(rel()))
				main.captain.position = main._ship_at + main.sk.way[-1] + Vector3(0, main.sk.floor_y, 0)
				_go("tap_out")
		"tap_out":
			if el == 40:
				out_at = main._ship_at + main.sk.foot + Vector3(-1.5, 0, 0)        # one tap on the ground behind her, from the cockpit
				out_at.y = main.ground.height_at(out_at.x, out_at.z)
				main.ctl.goto_screen(main.rig.camera.unproject_position(out_at))
				ok(main.auto_busy(), "a tap outside: %s" % main._auto_what)
				_go("out")
		"out":
			if main.ctl.goto == null and not main.auto_busy() and el > 60:
				ok(main._pose == "mule_landed" and Vector2(main.captain.global_position.x - out_at.x, main.captain.global_position.z - out_at.z).length() < 1.2, "one tap outside: he walks out down the ramp (%s, %.1f s)" % [str(rel()), el / 30.0])
				ok(not main._trapped(main.captain.global_position), "free outside")
				_go("end")
		"end":
			if el == 20:
				ok(not main.walk_in.is_inside("ship"), "her roof is back on")
				snap("11_out")
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	return false
