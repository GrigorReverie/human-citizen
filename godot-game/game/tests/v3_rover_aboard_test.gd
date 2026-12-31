extends SceneTree
## The rover and the Brask (Grigor 12-31 NOTES: "I should be able to drive the rover inside and have the inside view of the
## brask", "I don't see the rover inside the brask . It should be visible", "I should be able to fly with" it in the back):
## he drives her up the ramp with the stick, the roof comes off as her nose reaches the hold, she stands there in sight
## whichever storey he is on, flies along, stands in the same place after the landing, and backs out again.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s tests/v3_rover_aboard_test.gd [-- shots=<folder>]
var main
var f := 0
var t0 := 0
var stage := "drive"
var fails := 0
var shots := ""
var stood := Vector3.ZERO
var hd := 0.0
var early := false
var clip := false
var _snap := ""
var _snap_n := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "0", "wx": "0", "fleet": "1", "steps": "1", "welcome": "0", "t": "10", "at": "-50,5", "rover_at": "-46,0.8", "rover_h": "0"})
	root.add_child(main)

func snap(n: String) -> void:
	if shots != "":
		_snap = "%s/aboard_%s.png" % [shots, n]
		_snap_n = 80
		RenderingServer.render_loop_enabled = true

func go(s: String) -> void:
	stage = s
	t0 = f

func late(s: int, what: String) -> void:
	if f - t0 > 30 * s:
		ok(false, "%s (rover %s, captain %s, phase %s)" % [what, main.rover.position, main.captain.position, main.flight.phase])
		end()

func end() -> void:
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)

func acts() -> Array:
	return main.ui_actions().map(func(a): return String(a["id"]))

## the stick pushed so she goes east (into the ship) or west
func push(k: float) -> void:
	main._stick_id = 99 if k != 0.0 else -1
	main._stick = Vector2(0.7071, 0.7071) * k

func room() -> bool:
	return main.walk_in.current().has("ship") and main.walk_in.fade > 0.9

func _process(_d: float) -> bool:
	f += 1
	if f < 60:
		return false
	var r = main.rover
	if _snap_n > 0:
		_snap_n -= 1
		if _snap_n == 0:
			root.get_texture().get_image().save_png(_snap)
			RenderingServer.render_loop_enabled = false
		elif stage != "drive" and stage != "back":
			t0 += 1
			return false
	if f == 60:
		if shots != "":
			RenderingServer.render_loop_enabled = false
		r.directional = true
		r.lever_mode = false
		r.get_in(true)
		return false
	match stage:
		"drive":
			if f - t0 < 90:
				return false
			push(0.55 if r.position.x < -14.0 else 0.0)
			if room() and r.position.x < -26.0:
				early = true
			if r.position.x > -14.0 and absf(r.speed) < 0.1:
				ok(not early, "outside her roof stays on")
				ok(room() and main.rover_in_view(), "at the wheel in the hold: the inside view")
				ok(main.rover_zone() == "hold" and absf(r.position.y - main._ship_at.y - main.sk.floor_y) < 0.1, "she stands on the hold's floor (%.2f)" % r.position.y)
				ok(r.visible and (r.sprite == null or r.sprite.hold > 1.9), "in sight, lit by the room")
				snap("in")
				r.get_out()
				go("out")
			late(60, "drives in")
		"out":
			if main.captain.visible and f - t0 > 40 and main._auto.is_empty():
				stood = r.position
				hd = r.heading
				ok(main.in_ship(main.captain.position) == "hold" and main.sk.decks.level == "main", "he steps out into the hold")
				snap("foot")
				main.captain.position = main._ship_at + Vector3(-13, 5.8, -4.6)
				main.sk.decks.level = "up"
				go("up")
			late(30, "gets out")
		"up":
			if f - t0 == 40:
				ok(r.position.distance_to(stood) < 0.05 and main.rover_zone() == "hold", "with him up on the catwalk she stays on the floor below (%.2f)" % r.position.y)
				main.captain.position = main._ship_at + Vector3(-8, 2.8, 3.6)
				main.sk.decks.level = "main"
				main.ui_press("fly")
				go("board")
		"board":
			if main.aboard_parked:
				r.position.x = main._ship_at.x - 20.0                  # her tail over the ramp
				ok(main._rover_on_ramp(), "half in is on the ramp")
				main.ui_press("step_engines")
				go("half")
			late(90, "walks past her to his seat (%s)" % str(main.captain.position))
		"half":
			if main.engines_on and acts().has("step_lift"):
				main.ui_press("step_lift")
				ok(main.aboard_parked and main.ramp_open and main._auto.is_empty(), "no lift off while she blocks the ramp")
				r.position = stood
				go("lift")
			late(20, "spools up")
		"lift":
			if main.engines_on and acts().has("step_lift"):
				main.ui_press("step_lift")
			if main.flight.phase == "air" and main.flight.alt > 12.0:
				ok(main._rover_hold != null and not r.visible, "up, and she rides along")
				snap("air")
				main.core.pos += Vector2(16, 14)
				main.ui_press("land")
				go("land")
			late(60, "lifts")
		"land":
			if main._parked:
				ok(main._rover_hold == null and r.visible and r.position.distance_to(stood) < 0.3 and absf(angle_difference(r.heading, hd)) < 0.01, "down again: she stands where she stood (%s)" % str(r.position - stood))
				main.ui_press("step_out")
				go("leave")
			late(90, "lands")
		"leave":
			if f - t0 > 200 and main.captain.visible and main._auto.is_empty():
				ok(main.ramp_open, "the ramp is down")
				if main.play.crew.flown.size() > 0:
					main.play.crew.disembark()
				main.captain.position = main._ship_at + Vector3(-19, 2.8, 2.5)
				main.sk.decks.level = "main"
				r.get_in(true)
				go("back")
			late(60, "leaves his seat")
		"back":
			if f - t0 < 60:
				return false
			push(-0.6 if r.position.x > -37.0 else 0.0)
			if f - t0 == 70:
				ok(room(), "back at the wheel: the inside view")
			if r.position.x < -37.0 and absf(r.speed) < 0.2:
				ok(not room() and not main.rover_in_view(), "out in the open: her roof is on again")
				ok(r.position.y < 0.6 and r.sprite.hold == 0.0, "down on the ground")
				snap("back")
				go("end")
			late(60, "backs out")
		"end":
			if _snap_n == 0:
				end()
	return false
