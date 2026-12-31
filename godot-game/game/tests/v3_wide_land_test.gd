extends SceneTree
## The land round the valley (Grow the map, 12-29): pictures join, sizes, edge, places, map fog, Rook's long trips.
## godot --headless --path . -s res://tests/v3_wide_land_test.gd
var main: Node
var f := 0
var bad := 0

func ok(c: bool, t: String) -> void:
	print(("  ok   " if c else "  FAIL ") + t)
	bad += 0 if c else 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "14", "save": "0", "planet": "0", "time_run": "0", "storm": "off"})
	root.add_child(main)

func _process(_d):
	f += 1
	if f < 15:
		return false
	var g = main.ground
	var l: WideLand = main.land
	# every piece named out there is in the library
	var miss := {}
	for id in WideLand.BUILD:
		ok(WideMap.PLACES.has(id), "place " + id) if not WideMap.PLACES.has(id) else null
		for e in main.land.parts(id) + (WideLand.BUILD[id]["shore"][1] if WideLand.BUILD[id].has("shore") else []):
			if not main.pieces.has(e[0]):
				miss[e[0]] = id
	for t in [WideLand.SALT_S, WideLand.DUNE_S, WideLand.RED_S, WideLand.RED_R, WideLand.RED_WALL, WideLand.HIGH_R]:
		for e in t:
			if not main.pieces.has(e[0]):
				miss[e[0]] = "table"
	ok(miss.is_empty() and WideLand.BUILD.size() == WideMap.PLACES.size(), "all pieces exist, every place is built %s" % [miss])
	# the join: no step anywhere along the valley's four edges
	var worst := 0.0
	var at := Vector2.ZERO
	for i in 400:
		var u := i / 399.0
		for e in [[Vector2(-768, -768 + 1536 * u), Vector2(1, 0)], [Vector2(2304, -768 + 1536 * u), Vector2(1, 0)], [Vector2(-768 + 3072 * u, -768), Vector2(0, 1)], [Vector2(-768 + 3072 * u, 768), Vector2(0, 1)]]:
			for s in range(-60, 60, 3):
				var a: Vector2 = e[0] + e[1] * float(s)
				var b: Vector2 = a + e[1]
				var st := absf(g.height_at(a.x, a.y) - g.height_at(b.x, b.y))
				if st > worst:
					worst = st
					at = a
	ok(worst < 0.9, "the join is a slope a rover can climb, worst %.2f m in a metre at %s" % [worst, at])
	# the places stand level
	for id in WideMap.PLACES:
		var c: Vector2 = WideMap.PLACES[id]["at"]
		var lo := INF
		var hi := -INF
		for k in 16:
			var q := c + Vector2.from_angle(TAU * k / 16.0) * float(WideMap.PLACES[id]["r"]) * 0.6
			lo = minf(lo, g.height_at(q.x, q.y))
			hi = maxf(hi, g.height_at(q.x, q.y))
		if hi - lo > 3.0 or g.kinds_at(c.x, c.y).g > 0.03:
			ok(false, "%s stands level and dry: %.1f m" % [id, hi - lo])
	# sizes
	ok(l.size_id == "12" and is_equal_approx(l.rect.size.x, 12000.0), "starts at 12 km")
	ok(not main._solid(Vector3(-5000, 0, 0)) and main._solid(Vector3(-5990, 0, 0)), "boots stop at the 12 km edge")
	var here: Vector3 = main.captain.global_position
	main.captain.global_position = Vector3(-4500, g.height_at(-4500, 100), 100)
	ok(l.pick("6").begins_with("Someone") and l.size_id == "12", "a smaller size is refused while he is out there")
	main.captain.global_position = here
	ok(l.pick("3") == "Charted land: 3 km across" and main._solid(Vector3(-760, 0, 0)), "3 km is the valley")
	ok(not main.play.world.places().any(func(p): return p["id"] == "w_mill"), "3 km: nothing outside on the map")
	l.pick("24")
	ok(main.play.world.places().any(func(p): return p["id"] == "w_far"), "24 km: the last beacon is on the land")
	# a place comes up when he is near and goes again
	var c1: Vector2 = WideMap.PLACES["w_mill"]["at"]
	l.stream(c1, 110.0)
	ok(main.pieces.chunks.has("wide_w_mill"), "the mill stands as he comes near")
	l.stream(Vector2.ZERO, 110.0)
	ok(not main.pieces.chunks.has("wide_w_mill"), "and is let go behind him")
	# the fog of the wide land keeps through a save
	var w = main.play.world
	w._mark_seen(Vector2(-3000, 2000), 60.0)
	var d: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	w.seen_wide.fill(0)
	w.load_state(d)
	ok(w.seen_at(Vector2(-3000, 2000)) and not w.seen_at(Vector2(-4000, 2000)), "the land he saw stays on the map")
	# Rook finds long ways
	var t0 := Time.get_ticks_msec()
	for id in ["w_mill", "w_saltworks", "w_steps", "w_dunecamp", "w_far", "w_shoulder", "w_oldtown"]:
		var goal: Vector2 = WideMap.PLACES[id]["at"] + Vector2(0, 24)
		t0 = Time.get_ticks_msec()
		var p: Array = main.rover._plan_long(Vector2(-30, 60), goal)
		ok(not p.is_empty(), "Rook knows a way to %s: %d legs, %d ms" % [WideMap.PLACES[id]["name"], p.size(), Time.get_ticks_msec() - t0])
	print("bad ", bad)
	quit(1 if bad else 0)
	return true
