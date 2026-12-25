extends SceneTree
## Grigor 12-25 NOTE at the forest camp: "this fallen tree and the camp item and others of similar category should be
## colideable and usable as cover". Things the old list left out are sorted by their own data and get their true
## outline as their solid shape: logs solid end to end, camp gear solid, ground marks still walkable.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_props_body_test.gd
var main
var f := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "at": "1845,197"})
	root.add_child(main)

func _process(_d: float) -> bool:
	f += 1
	if main.get("play") == null or main.play.get("props") == null or f < 150:
		return false
	var pr = main.play.props
	var by := {}
	for c in pr.pgrid:
		for e in pr.pgrid[c]:
			if e.has("body"):
				if not by.has(e["id"]):
					by[e["id"]] = []
				by[e["id"]].append(e)
	print("BODY ids: %d, pieces: %d" % [by.size(), by.values().reduce(func(a, l): return a + l.size(), 0)])
	for id in ["mossy_log", "for_logbench", "for_leanto", "for_woodpile", "fn_fallen", "gnd_driftwood", "cmp_chair", "cmp_tent", "crate"]:
		if by.has(id):
			var l: Array = by[id]
			var lo := Vector2(1e9, 1e9)
			var hi := -lo
			var hmax := 0.0
			for e in l:
				lo = lo.min(e["pos"])
				hi = hi.max(e["pos"])
				hmax = maxf(hmax, e["h"])
			print("  %s: %d pieces, cls %s, spread %.1f x %.1f m, cover h %.2f" % [id, l.size(), l[0]["cls"], hi.x - lo.x, hi.y - lo.y, hmax])
	ok(by.has("for_logbench") and by.has("for_leanto"), "the camp's log benches and lean-to are solid")
	# a mossy log solid along its length (more than 2 m of pieces), and cover behind it
	var logs: Array = by.get("mossy_log", [])
	var one := {}
	for e in logs:
		var key: String = String(e["fkey"]).get_slice("#", 0)
		if not one.has(key):
			one[key] = []
		one[key].append(e)
	var span := 0.0
	if not one.is_empty():
		var l0: Array = one.values()[0]
		for a in l0:
			for b in l0:
				span = maxf(span, a["pos"].distance_to(b["pos"]))
	ok(span > 2.0, "a fallen log is solid along its length (%.1f m)" % span)
	if logs.size() > 0:
		var e0 = logs[0]
		ok(pr.blocks(Vector3(e0["pos"].x, 0, e0["pos"].y)), "walking into the log is blocked")
		ok(pr.cover_near(e0["pos"], 2.0).size() > 0, "the log counts as cover")
	var chair: Array = by.get("cmp_chair", []) + by.get("cmp_stove", [])
	var smalls := 0
	for c in pr.pgrid:
		for e in pr.pgrid[c]:
			if e["cls"] == "small":
				smalls += 1
				var alone := true
				for o in pr.near(e["pos"], 3.0):
					if o["cls"] != "small" and o["cls"] != "brush" and o["cls"] != "cactus" and o["pos"].distance_to(e["pos"]) < float(o["r"]) + 1.2:
						alone = false
				if alone and pr.blocks(Vector3(e["pos"].x, 0, e["pos"].y), "drive"):
					smalls = -999
				if alone and not pr.blocks(Vector3(e["pos"].x, 0, e["pos"].y), "walk"):
					smalls = -999
	ok(smalls >= 0, "the rover rolls over small things (%d pieces)" % smalls)
	var per := float(logs.size()) / maxf(1.0, float(main.pieces.obs.values().reduce(func(a, l): return a + l.filter(func(o): return o[0] == "mossy_log").size(), 0)))
	print("  pieces per mossy log %.1f" % per)
	ok(logs.is_empty() or logs.all(func(e): return e["h"] <= 0.6 * 1.3), "a log's cover is no higher than the log")
	var fire_free := true
	for c in pr.pgrid:
		for e in pr.pgrid[c]:
			if e["id"] in ["gnd_firering", "gnd_mud", "gnd_pebbles", "for_bridge_ns", "crk_jetty", "pine_litter", "wreck_sos"]:
				fire_free = false
	ok(fire_free, "ground marks, bridges and jetties stay walkable")
	print("props_body fails=%d" % fails)
	quit(1 if fails else 0)
	return false
