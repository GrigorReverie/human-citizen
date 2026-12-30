extends SceneTree
## Flight steps by hand (Grigor 12-22 23:00Z "I want to say we take off, gear up and so on ... Like it was in V1") and
## the rover's hold ring ("Come up with fun stuff to do with a rover when I tap hold").
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_flight_steps_test.gd [-- shot]
var main
var hud
var f := 0
var t0 := 39
var stage := "board"
var fails := 0
var hull0 := 1.0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/steps_%s.png" % n)

func acts() -> Array:
	return main.ui_actions().map(func(a): return String(a["id"]))

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "steps": "1", "move": "tap", "at": "-15,3"})
	root.add_child(main)

func _go(s: String) -> void:
	stage = s
	t0 = f

func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	if hud == null:
		hud = main.hud
	var el := f - t0
	match stage:
		"board":
			if el == 1:
				ok(acts().has("fly"), "by the ship: FLY")
				main.ui_press("fly")
			elif main.aboard_parked:
				ok(main.flight.phase != "air" and not main.captain.visible, "aboard, still on the ground: nothing automatic")
				ok(acts()[0] == "step_engines" and acts().has("step_stand"), "step bar: ENGINES ON, LEAVE SEAT (%s)" % str(acts()))
				snap("aboard")
				main.ui_press("step_engines")
				_go("spool")
			elif el > 30 * 40:
				ok(false, "boarded")
				_go("end")
		"spool":
			if main.engines_on:
				ok(acts()[0] == "step_lift", "engines hot: LIFT OFF (%s)" % str(acts()))
				main.ui_press("step_lift")
				_go("climb")
			elif el > 30 * 5:
				ok(false, "engines spool")
				_go("end")
		"climb":
			if main.flight.phase == "air" and main.flight.alt > 8.0:
				ok(main.ship.gear < 0.01, "lifted off, gear still down (%.1f m)" % main.flight.alt)
				ok(acts().has("step_gear"), "GEAR UP on the bar")
				ok(main.ctl.taps_go(), "gear down: a tap on the land flies her there")
				main.ui_press("step_gear")
				ok(not main.ctl.taps_go(), "gear up: taps don't fly her, the stick does")
				_go("gear")
			elif el > 30 * 20:
				ok(false, "she lifts (alt %.1f)" % main.flight.alt)
				_go("end")
		"gear":
			if main.ship.gear > 0.99:
				ok(true, "gear up in %.1f s" % (el / 30.0))
				snap("gearup")
				hull0 = main.play.wear.state.parts["hull"]
				main.ui_press("land")
				_go("land")
			elif el > 30 * 12:
				ok(false, "gear comes up (%.2f)" % main.ship.gear)
				_go("end")
		"land":
			if main._parked:
				ok(main.play.wear.state.parts["hull"] < hull0 - 0.1, "belly landing scrapes the hull (%.2f -> %.2f)" % [hull0, main.play.wear.state.parts["hull"]])
				ok(main.aboard_parked and not main.captain.visible, "down: he stays in his seat")
				ok(acts()[0] == "step_lift" and acts().has("step_stand"), "LIFT OFF again or LEAVE SEAT")
				main.ui_press("step_out")
				_go("out")
			elif el > 30 * 40:
				ok(false, "she lands (alt %.1f)" % main.flight.alt)
				_go("end")
		"out":
			if el == 2:
				ok(main._ramp_move > 0.0, "GET OUT after flying: the ramp comes down first")
			if el == 420:
				ok(main.captain.visible and not main.aboard_parked, "GET OUT: down the ramp")
			if el == 30 * 16:
				# the rover's ring
				var rv = main.rover
				rv.dismount()
				main.play.press("crew_all:follow")
				var cp: Vector3 = main.captain.global_position
				rv.position = cp + Vector3(5, 0, 0)
				rv.position.y = main.ground.height_at(rv.position.x, rv.position.z)
				main.play.crew.node_of("Rook").global_position = cp + Vector3(2, 0, 2)
			if el == 30 * 16 + 10:
				var its: Array = main.ring_items("rover")
				for g in its.filter(func(i): return i.has("group")):      # (12-30: the small things sit under More)
					its = its + g["group"]
				var ids: Array = its.map(func(i): return String(i["id"]))
				for want in ["r_drive", "r_box", "r_lights", "r_horn", "r_scan", "r_check"]:
					ok(ids.has(want), "rover ring has %s" % want)
				main.ui_press("r_lights")
				ok(main.rover.lights_on, "lights forced on")
				main.ui_press("r_horn")
				main.ui_press("r_check")
				ok(main.play.roles.task.get("Rook", {}).get("kind", "") == "check", "Rook goes to check her")
				hud.open_ring("rover")
			if el == 30 * 16 + 22:
				snap("rover_ring")
				hud.close_ring() if hud.has_method("close_ring") else null
			if main.play.roles.task.get("Rook", {}).is_empty() and el > 30 * 16 + 30:
				var said: Array = main.play.people.log.filter(func(e): return e[0] == "Rook")
				ok(not said.is_empty() and String(said[-1][1]).begins_with("She's sound"), "Rook reports: %s" % (said[-1][1] if not said.is_empty() else "-"))
				_go("end")
			elif el > 30 * 60:
				ok(false, "Rook checks the rover (task %s)" % str(main.play.roles.task))
				_go("end")
		"end":
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
