extends SceneTree
## Grigor 12-23 23:07Z (driving the rover, the lever on ROOK: TO MARKER, DISMOUNT on SCAN): "The interface overlaps each
## other. Make sure it doesn't for this and other menus." Every control and its caption, in every mode, on a phone screen:
## nothing on top of anything, nothing off the screen.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_overlap_test.gd [-- shot]
var main
var hud
var f := 0
var fails := 0
var stage := "foot"
var t0 := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/overlap_%s.png" % n)

func tap(i: int, p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = i
		e.position = root.get_final_transform() * p
		e.pressed = down
		Input.parse_input_event(e)

func check(what: String) -> void:
	var fp: Array = hud.footprints(true)
	var vs: Vector2 = hud.vsize()
	var bad := []
	for i in fp.size():
		var a: Rect2 = (fp[i][1] as Rect2).grow(-1.0)
		if a.position.x < 0 or a.position.y < 0 or a.end.x > vs.x or a.end.y > vs.y:
			bad.append("%s off screen" % fp[i][0])
		for j in range(i + 1, fp.size()):
			var b: Rect2 = (fp[j][1] as Rect2).grow(-1.0)
			if String(fp[j][0]) == String(fp[i][0]) + "_read" or String(fp[i][0]) == String(fp[j][0]) + "_read":
				continue
			if a.intersects(b):
				bad.append("%s on %s" % [fp[i][0], fp[j][0]])
	var ids := fp.map(func(x): return String(x[0]))
	ok(bad.is_empty(), "%s: %d controls, none on another (%s)" % [what, fp.size(), str(bad) if not bad.is_empty() else ", ".join(ids)])
	snap(what.replace(" ", "_"))

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "23", "time_run": "0", "at": "68,10", "move": "tap", "steps": "1", "lever": "1"})
	root.add_child(main)

func _go(s: String) -> void:
	stage = s
	t0 = f

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null or f < 40:
		return false
	hud = main.hud
	var el := f - t0
	match stage:
		"foot":
			if el == 1:
				main.play.press("crew_all:follow")
			if el == 60:
				check("on foot chill")
				tap(6, hud.foot.sw_c)
			if el == 70:
				check("on foot action")
				pass                               # the bar has no rows to open since ORDERS left it (12-26)
			if el == 80:
				check("on foot action, again")
				tap(6, hud.foot.sw_c)
				var rv = main.rover
				rv.position = main.captain.position + Vector3(3, 0, 3)
				rv.position.y = main.ground.height_at(rv.position.x, rv.position.z)
			if el == 100:
				check("on foot by the rover")
				for n in main.rover.crew:
					(main.rover.crew[n]["node"] as Node3D).global_position = main.rover.position + Vector3(randf_range(-4, 4), 0, 5)
				main.rover.mount_up()         # MOUNT UP first, then he gets in (his picture: crew aboard, a marker set)
				_go("rover")
		"rover":
			if el == 240:
				main.rover.get_in(true)
				main.play.world.waypoint = Vector2(200, 40)
			if el == 400:
				ok(main.rover.crew_aboard() >= 3, "the crew aboard (%d)" % main.rover.crew_aboard())
				ok(main.rover.driving, "at the wheel")      # (12-26: the directional stick again, no lever)
				check("driving the rover with the crew")
				main.ui_press("r_out")
				_go("ship")
		"ship":
			if el == 120:
				ok(not main.rover.aboard, "out of the rover")
				var rp: Vector3 = main.play.kit.ramp()      # whichever ship is on the pad
				main.captain.position = Vector3(rp.x, main.ground.height_at(rp.x, rp.z + 3.0), rp.z + 3.0)
			if el == 180:
				check("on foot by the ship")
				if main.ui_actions().any(func(a): return a["id"] == "fly"):
					main.ui_press("fly")
			if main.get("aboard_parked") and el > 190 and not main.engines_on and stage == "ship":
				check("aboard on the ground")
				main.ui_press("step_engines")
				_go("spool")
			elif el > 30 * 45:
				ok(false, "boarded the ship")
				_go("end")
		"spool":
			if main.engines_on and el > 5:
				check("engines on")
				main.ui_press("step_lift")
				_go("air")
		"air":
			if main.flight.phase == "air" and main.flight.alt > 12.0:
				check("flying")
				_go("end")
			elif el > 30 * 30:
				ok(false, "she lifts")
				_go("end")
		"end":
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
