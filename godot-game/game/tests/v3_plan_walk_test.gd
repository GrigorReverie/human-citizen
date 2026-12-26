extends SceneTree
## The plan map shows everything nobody can walk through (Grigor 12-25 20:18Z: "in plan, I should be able to see anything
## that the squad members won't be able to go around"), and it says the same as their feet do (main.walk_open).
## godot --headless --fixed-fps 30 --path . -s res://tests/v3_plan_walk_test.gd      AT=1080,-225 for another place
var main
var pm: V3Plan
var f := 0
var fails := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var at := OS.get_environment("AT")
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "at": at if at != "" else "1080,-225", "move": "stick"})
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if main.get("hud") == null or main.get("play") == null or main.play.get("crew") == null:
		return false
	var cr = main.play.crew
	if f == 30:
		for n in cr.members():
			cr.order(n, "come")
			(cr.node_of(n) as Node3D).global_position = main.captain.global_position + Vector3(cr.SLOT[n], 0, 3)
	if f == 70:
		pm = V3Plan.of(main)
		ok(pm.open(), "the map opens")
	if f < 72 or not pm.walk.done() and f < 3000:
		return false
	var w := pm.walk
	ok(w.done(), "it has looked everywhere after %d frames" % (f - 70))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var shut := 0
	var miss := 0
	var bad := 0
	for i in 6000:
		var p := pm.centre + Vector2(rng.randf_range(-75, 75), rng.randf_range(-75, 75))
		var o := pm.run.open_at(p)
		shut += 0 if o else 1
		if not o and not w.shut(p) and not _by(w, p, true):
			miss += 1
		elif o and w.shut(p) and not _by(w, p, false):
			bad += 1
	ok(miss == 0 and bad <= 2, "it says the same as their feet (%d of 6000 points shut, %d missed, %d wrongly shut)" % [shut, miss, bad])
	# everything shut is on the picture: hatched, or under a rock, crate or wall the map draws
	var bare := 0
	for i in V3PlanWalk.N * V3PlanWalk.N:
		if w._is[i] == 2 and w._pic[i] == 0 and w._own[i] == 0:
			bare += 1
	ok(bare == 0, "every shut cell can be seen (%d not)" % bare)
	# a log or a wood pile is many round pieces to their feet and one shape on the map, with all its pieces in it
	var things := pm.run.sight.solids.filter(func(b): return b["kind"] == "thing")
	var out := 0
	for b in things:
		for e in b["parts"]:
			if not things.any(func(t): return is_same(t["parts"], b["parts"]) and Geometry2D.is_point_in_polygon(e["pos"], t["pts"])):
				out += 1
	ok(out == 0, "%d things of many pieces, each drawn whole (%d pieces outside)" % [things.size(), out])
	if OS.get_environment("AT") == "":
		ok(w._pic[_cell(w, ValleyMap.WRECK)] == 255, "the wreck is hatched")
		pm.run.order(["Kaia"], 0, [pm.run.from("Kaia", 0).lerp(ValleyMap.WRECK, 0.5), ValleyMap.WRECK], "cover")
		var l: Dictionary = pm.run.leg_of("Kaia", 0)
		var end: Vector2 = l["pts"][-1]
		ok(l["stuck"] and pm.run.open_at(end) and end.distance_to(pm.run.from("Kaia", 1)) < 0.1, "a way into the hull stops in front of it")
		ok(end.distance_to(ValleyMap.WRECK) < 16.0, "close to it (%.1f m from its middle)" % end.distance_to(ValleyMap.WRECK))
		pm.run.order(["Mira"], 0, [pm.run.from("Mira", 0) + Vector2(4, 3)], "cover")
		ok(not pm.run.leg_of("Mira", 0)["stuck"], "a free way has no mark")
	print("DONE fails=%d" % fails)
	quit(fails)
	return true


func _cell(w: V3PlanWalk, p: Vector2) -> int:
	var c := Vector2i(((p - w.origin) / w.CELL).floor())
	return c.y * w.N + c.x


## within a cell of a point that says so (the picture has half metre cells)
func _by(w: V3PlanWalk, p: Vector2, want_shut: bool) -> bool:
	for d in [Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
		if w.shut(p + d) == want_shut:
			return true
	return false
