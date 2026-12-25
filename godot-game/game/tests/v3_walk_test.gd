extends SceneTree
## The shared way-finder (pixel/play/v3_walk.gd, Grigor 12-25 20:18Z "path finding for npc needs to be better"):
## a route round a wall in one go, a crew member sent past a building walks round it without bumping and stopping,
## townsfolk never walk through solid things, and the cost stays low.
var main
var f := 0
var fails := 0
var stage := "start"
var t0 := 0
var goal := Vector3.ZERO
var bumps := 0
var lastp := Vector3.ZERO
var still := 0.0
var folk_in := 0
var folk_n := 0
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "at": "-60,40"})
	root.add_child(main)
func _big_solid() -> Rect2:
	var cp := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	var best := Rect2()
	for r in main.scatter.solids:
		var rr: Rect2 = r
		if rr.size.x > 5.0 and rr.size.y > 4.0 and rr.size.x < 30.0:
			if best.size == Vector2.ZERO or rr.get_center().distance_to(cp) < best.get_center().distance_to(cp):
				best = rr
	return best
func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	var w = main.walker()
	var cr = main.play.crew
	match stage:
		"start":
			var r := _big_solid()
			ok(r.size != Vector2.ZERO, "a building to walk round (%s)" % str(r))
			var y: float = main.captain.global_position.y
			var a := Vector3(r.position.x - 3.0, y, r.get_center().y)
			var b := Vector3(r.end.x + 3.0, y, r.get_center().y)
			a = cr._open_near(a)
			b = cr._open_near(b)
			var t := Time.get_ticks_usec()
			var path: Array = w.route(a, b)
			var us := Time.get_ticks_usec() - t
			ok(not path.is_empty() and not w.clear(a, b), "blocked straight across: a route round it (%d corners, %.1f ms)" % [path.size(), us / 1000.0])
			ok(us < 40000, "one route costs under 40 ms here (%.1f ms)" % (us / 1000.0))
			var good := true
			var at := a
			for q in path:
				if not w.clear(at, q):
					good = false
				at = q
			ok(good, "every leg of it is open ground")
			# send Kaia across it (him close by, so she is in comms)
			main.captain.global_position = Vector3(a.x - 4.0, main.ground.height_at(a.x - 4.0, a.z), a.z)
			cr.node_of("Kaia").global_position = Vector3(a.x, main.ground.height_at(a.x, a.z), a.z)
			cr.sel = {"Kaia": true}
			cr.press("crew_send:%f:%f:0:0:hold:1.2" % [b.x, b.z])
			cr.sel = {}
			goal = b
			lastp = cr.node_of("Kaia").global_position
			t0 = f
			stage = "walk"
		"walk":
			var p: Vector3 = cr.node_of("Kaia").global_position
			if p.distance_to(lastp) < 0.01 and Vector2(p.x - goal.x, p.z - goal.z).length() > 2.0:
				still += 1.0 / 30.0
			lastp = p
			if not w.open(p):
				bumps += 1
			var el := f - t0
			if Vector2(p.x - goal.x, p.z - goal.z).length() < 2.0 or el > 30 * 40:
				ok(Vector2(p.x - goal.x, p.z - goal.z).length() < 2.0, "Kaia got round it (%.1f s)" % (el / 30.0))
				ok(still < 1.0, "... without standing stuck against it (%.1f s still)" % still)
				ok(bumps < 5, "... and never inside it (%d frames)" % bumps)
				stage = "folk"
				t0 = f
		"folk":
			if main.folk != null:
				for fo in main.folk.folk:
					if fo.get("role", "") != "walker" or not (fo["node"] as Node3D).visible:
						continue
					folk_n += 1
					var q: Vector2 = fo["p"]
					if not w.open(Vector3(q.x, 0, q.y)) and not (fo.get("legs", []) as Array).is_empty() and (fo["legs"] as Array).size() < 3:
						folk_in += 1
			if f - t0 > 30 * 30:
				ok(folk_n == 0 or float(folk_in) / folk_n < 0.03, "townsfolk keep out of solid things (%d of %d samples)" % [folk_in, folk_n])
				print("DONE fails=%d" % fails)
				quit()
	return false
func el_dbg(fr: int) -> bool:
	return (fr - t0) % 60 == 1 and fr - t0 < 400
