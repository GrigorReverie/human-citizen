extends SceneTree
## Grigor 12-21 02:13Z: bring the Version 2 flying into Version 3: V2 turn numbers, twin sticks (right thumb = height /
## throttle), HOVER / FLIGHT with CPL / DEC and DIR / REL, pods + gear, the flight ring, Ines at the controls.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_flight2_test.gd [-- shot=1]
var main
var hud
var f := 0
var fails := 0
var mark := {}
var shot := false

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(p)
	Input.parse_input_event(e)

func btn(id: String) -> Dictionary:
	for b in hud._buttons:
		if b["id"] == id:
			return b
	return {}

func tap_btn(id: String, i: int) -> bool:
	var b := btn(id)
	if b.is_empty():
		return false
	touch(i, b["c"], true)
	touch(i, b["c"], false)
	return true

func snap(n: String) -> void:
	if shot:
		root.get_viewport().get_texture().get_image().save_png("/tmp/flight2_%s.png" % n)

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a == "shot=1":
			shot = true
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "16.5", "time_run": "0", "save": "0", "at": "-6,40", "fly": "1", "falt": "45", "alt": "stick", "move": "stick", "land_any": "1"})   # land_any: where she may set down is play_fly_land_test's
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null:
		return false
	var vs: Vector2 = hud.vsize()
	var core: FlightCore = main.core
	match f:
		40:
			ok(core != null and main.flight.phase == "air", "in the air")
			ok(main.sk.id != "brask" and is_equal_approx(core.P.turn, 0.9) or is_equal_approx(core.P.turn, 0.27) and is_equal_approx(core.P.rel_turn, 0.19) and is_equal_approx(core.P.yaw_damp, 0.6) and is_equal_approx(core.P.climb_down, 4.0),
				"Version 2 turn numbers for the Brask, Version 1 Mule numbers for her (turn %.2f rel %.2f damp %.1f down %.1f)" % [core.P.turn, core.P.rel_turn, core.P.yaw_damp, core.P.climb_down])
			ok(core.P.spool <= 0.5 and core.P.v_gain >= 2.6, "the up/down fix stays, with V1's weight (spool %.1f)" % core.P.spool)
			ok(main.ctl.twin() and btn("rocker").is_empty() and btn("alt").is_empty(), "twin sticks: no rocker, no slider")
			ok(not btn("f_mode").is_empty() and not btn("f_cpl").is_empty() and not btn("f_dir").is_empty(), "HOVER, CPL and DIR buttons between the sticks")
			ok(String(btn("f_mode").get("label", "")) == "HOVER", "the mode button reads HOVER")
			ok(main.ship.tilt > 0.8, "pods down in hover (tilt %.2f)" % main.ship.tilt)
			var half := StickFeel.f("L", 0.5)
			ok(half > 0.12 and half < 0.3, "Version 2 stick curve: a half push gives about a fifth (%.2f)" % half)
		60:
			snap("hover")
			# the right thumb: push up = climb
			mark["y"] = core.y
			mark["o"] = Vector2(vs.x * 0.8, vs.y * 0.7)
			touch(31, mark["o"], true)
			drag(31, mark["o"] + Vector2(0, -V3Style.pt(55)))
		62:
			ok(hud.hstick_on and hud.hstick_v.y > 0.5, "a finger on the right half is the height stick (%.2f)" % hud.hstick_v.y)
		120:
			ok(core.vy > 2.5 and core.y > float(mark["y"]) + 2.0, "height stick up: she climbs (%.1f m/s, +%.1f m)" % [core.vy, core.y - float(mark["y"])])
			snap("hstick")
			drag(31, mark["o"] + Vector2(0, V3Style.pt(55)))           # straight down
		153:
			# 12-25 V1 weight (spool 0.5): she answers in ~1.1 s (V1 took 1.7 s = his 12-19 "inverted"; 12-19 fix 0.8 s)
			ok(core.vy < 0.5, "and pulled down she stops climbing within 1.1 s (%.1f m/s): not inverted" % core.vy)
		170:
			ok(core.vy < -1.5, "then sinks (%.1f m/s)" % core.vy)
			touch(31, Vector2.ZERO, false)
		230:
			ok(absf(core.vy) < 1.0 and not hud.hstick_on, "let go: coupled, she holds her height (%.1f m/s)" % core.vy)
			ok(main.ship.gear > 0.99, "above 30 m the gear comes up (%.2f)" % main.ship.gear)
			ok(main.ship.merged_on, "gear stowed: she draws merged again (few draws)")
			ok(main.flight_ring.visible and main.flight_ring.alpha > 0.9, "the flight ring is round her")
			# DEC
			ok(tap_btn("f_cpl", 32), "tap CPL")
		232:
			ok(not core.coupled and String(btn("f_cpl").get("label", "")) == "DEC", "decoupled")
			tap_btn("f_cpl", 33)
		234:
			ok(core.coupled, "coupled again")
			mark["alt"] = main.flight.alt
			ok(tap_btn("f_mode", 34), "tap HOVER for FLIGHT")
		236:
			ok(core.locked() and core.ho_dir > 0, "hand-over to FLIGHT starts (alt %.0f m)" % float(mark["alt"]))
			ok(String(btn("f_mode").get("label", "")) == "TO FLIGHT", "the button says TO FLIGHT")
		320:
			snap("handover")
		400:
			ok(core.mode == "flight" and not core.locked(), "in FLIGHT")
			ok(main.ship.tilt < 0.15, "pods swung aft (tilt %.2f)" % main.ship.tilt)
			ok(btn("f_cpl").is_empty(), "CPL / DIR hidden in FLIGHT")
			mark["o"] = Vector2(vs.x * 0.8, vs.y * 0.7)
			touch(35, mark["o"], true)
			drag(35, mark["o"] + Vector2(0, -V3Style.pt(55)))         # throttle up
		460:
			touch(35, Vector2.ZERO, false)
			ok(core.thr > 0.3, "in FLIGHT the right stick is the throttle (%d%%)" % roundi(core.thr * 100))
		560:
			ok(core.speed() > 25.0, "she flies on the throttle (%.0f m/s)" % core.speed())
			snap("flight")
			# Ines takes her to Halden
			main.play.world.waypoint = Vector2(70, 90)        # open ground south of Halden (she won't set down on the town itself)
			main.play.world.waypoint_name = "Halden Flats"
			var ids: Array = main.ship_systems().map(func(it): return it["id"])
			ok(ids.has("ines_fly"), "ship ring offers Ines flies (%s)" % str(ids))
			main.ui_press("ines_fly")
			mark["d"] = (core.dest as Vector2).distance_to(core.pos) if core.dest != null else -1.0
		562:
			ok(core.pilot and core.dest != null, "Ines has her, flying to the marker")
			ok(main.ship_systems().map(func(it): return it["id"]).has("ines_off"), "ship ring offers Take the stick")
		740:
			var d2: float = (core.dest as Vector2).distance_to(core.pos)
			mark["d_max"] = d2
			snap("ines")
		1700:
			var d3: float = (core.dest as Vector2).distance_to(core.pos)
			ok(d3 < 12.0 and core.arrived, "Ines turns her round and brings her over the marker (%.0f m at the start, %.0f at most, %.0f now; %s)" % [mark["d"], mark["d_max"], d3, core.mode])
			var o := Vector2(vs.x * 0.25, vs.y * 0.72)
			touch(36, o, true)
			drag(36, o + Vector2(V3Style.pt(50), -V3Style.pt(30)))
		1710:
			ok(not core.pilot, "his thumb on the stick takes her back")
			touch(36, Vector2.ZERO, false)
			ok(tap_btn("f_mode", 37) or core.mode == "hover", "back to FLIGHT for the landing check")
		1860:
			ok(core.mode == "flight", "FLIGHT again (%s)" % core.mode)
			main.ui_press("land")
		1900:
			ok(core.mode == "hover" or core.locked(), "LAND in FLIGHT: she hands back to hover first")
		3300:                               # (she comes down from some 300 m, slower since the quiet flight)
			ok(main.flight.phase == "ground", "and comes down (phase %s)" % main.flight.phase)
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
