extends SceneTree
## Grigor 12-31: "tell Rook to bring the rover inside the Brask and to take it out and park it roughly 20 meters behind ...
## through the watch, even if he's not assigned to me as a squad mate."
## godot --headless --fixed-fps 30 --path . -s res://tests/v3_rover_park_test.gd
var main
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "-12,38", "move": "tap", "ship": "brask", "squad": "pick"})
	root.add_child(main)

func done() -> void:
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null or f < 40:
		return false
	var cr = main.play.crew
	var rv = main.rover
	if f % 300 == 0:
		var nd: Node3D = cr.node_of("Rook")
		print("t=%d stage=%d rook=%s %s rover=%s zone=%s task=%s" % [f / 30, stage, str(nd.global_position) if nd else "-", cr.members().get("Rook", {}).get("state", "home"), str(rv.position), main.rover_zone(), str(main.play.roles.task.get("Rook", {}).get("stage", ""))])
	match stage:
		0:
			ok(cr.home.has("Rook") and not cr.members().has("Rook"), "Rook starts with the ship, not in the squad")
			ok(main.rook_park_ok("in") and not main.rook_park_ok("out"), "the watch offers ROVER ABOARD (rover outside: %s)" % main.rover_zone())
			main.ui_press("rook_park_in")
			ok(cr.errand.has("Rook") and cr.members().has("Rook"), "he leaves the ship for the job")
			ok(not cr.squad().any(func(e): return e["name"] == "Rook"), "... without joining the squad faces")
			ok(main.ramp_open, "the ramp comes down for the rover")
			var nd: Node3D = cr.node_of("Rook")
			ok(nd.global_position.distance_to(main._ship_at) < 40.0, "he sets off from the ship, not from nothing (%.0f m from her)" % nd.global_position.distance_to(main._ship_at))
			stage = 1
			t0 = f
		1:
			if cr.members().has("Rook") and cr.members()["Rook"]["state"] == "in" and not mark.has("in"):
				mark["in"] = (f - t0) / 30.0
			if cr.home.has("Rook") or f - t0 > 30 * 150:
				ok(mark.has("in"), "he got in at the wheel (after %.0f s)" % float(mark.get("in", -1)))
				ok(main.rover_zone() == "hold", "the rover is in the hold (%s, %.0f s)" % [main.rover_zone(), (f - t0) / 30.0])
				ok(cr.home.has("Rook") and not cr.errand.has("Rook"), "and Rook is back with the ship")
				stage = 2
				t0 = f
		2:
			if f - t0 == 30:
				ok(main.rook_park_ok("out"), "now the watch offers ROVER OUT")
				main.ui_press("rook_park_out")
				ok(cr.errand.has("Rook"), "he takes the job again from the ship")
				t0 = f
				stage = 3
		3:
			var foot := Vector2(main._ship_at.x + main.sk.foot.x, main._ship_at.z + main.sk.foot.z)
			var t = main.play.roles.task.get("Rook", {})
			if t.is_empty() and not mark.has("out"):
				mark["out"] = Vector2(rv.position.x, rv.position.z).distance_to(foot)
				mark["out_t"] = (f - t0) / 30.0
				ok(main.rover_zone() == "", "the rover is out of the hold")
				ok(mark["out"] > 12.0 and mark["out"] < 32.0, "parked about 20 m behind her ramp (%.0f m, %.0f s)" % [mark["out"], mark["out_t"]])
				var hn: Node3D = cr.home_node("Rook")
				ok(hn != null and hn.visible and hn.global_position.distance_to(rv.global_position) < 7.0, "he gets out where she stands (%s, %s, rover %s)" % [str(hn.global_position) if hn else "-", str(hn.visible) if hn else "-", str(rv.global_position)])
			if mark.has("out") and not mark.has("back"):
				mark["back"] = f
				ok(cr.home.has("Rook") and not cr.errand.has("Rook"), "off the squad list again once she's parked")
				mark["rp"] = cr.home_node("Rook").global_position
			if mark.has("back") and f - mark["back"] == 30 * 20:
				var nd2: Node3D = cr.home_node("Rook")
				ok(nd2 != null and (not nd2.visible or nd2.global_position.distance_to(mark["rp"]) > 4.0), "and walks back to the ship on his own (%.0f m in 20 s)" % (nd2.global_position.distance_to(mark["rp"]) if nd2 else -1.0))
				done()
			elif f - t0 > 30 * 200:
				ok(false, "ROVER OUT finished (task %s, rover at %s)" % [str(t), str(rv.position)])
				done()
	return false
