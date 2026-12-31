extends SceneTree
## Ways form, widen, narrow and go with who uses them (WayUse), on a made-up land and on the land there is.
## godot --headless --path . -s res://tests/v3_way_use_test.gd
var bad := 0


func ok(v: bool, what: String) -> void:
	print("PASS " if v else "FAIL ", what)
	bad += 0 if v else 1


func _run(u: WayUse, days: float) -> float:          # hour by hour; the biggest step any way took
	var most := 0.0
	var end := u._at + days
	while u._at < end - 0.01:
		var was := u.ways.map(func(w): return w["wear"])
		u.to(u._at + 1.0 / 23.0)
		for i in was.size():
			most = maxf(most, absf(u.ways[i]["wear"] - was[i]))
	return most


func _initialize() -> void:
	var places := {"town": {"at": Vector2.ZERO, "role": "town"}, "far": {"at": Vector2(4000, 0), "role": "town"},
		"well": {"at": Vector2(500, 0), "role": "sight", "people": 9.0}, "rock": {"at": Vector2(500, 500), "role": "sight", "people": 2.0},
		"fresh": {"at": Vector2(-500, 100), "role": "sight", "people": 8.0, "since": 0.0}, "dull": {"at": Vector2(0, -500), "role": "sight", "people": 0.0, "since": 0.0}}
	var ways := []
	for w in WayRecipe.ways(places):
		ways.append(w)
	var u := WayUse.new(places, ways)
	u.settle(1.0)
	var way := func(id: String) -> Dictionary: return ways.filter(func(w): return id in [w["a"], w["b"]])[0]
	ok(way.call("fresh")["wear"] == 0.0 and way.call("dull")["wear"] == 0.0, "no way to what came up yesterday")
	ok(way.call("well")["wear"] > way.call("rock")["wear"] and way.call("rock")["wear"] > 0.0, "more people, wider: well %.2f, rock %.2f" % [way.call("well")["wear"], way.call("rock")["wear"]])
	var step := _run(u, 25.0)
	var young: float = way.call("fresh")["wear"]
	step = maxf(step, _run(u, 45.0))
	ok(young < way.call("fresh")["wear"] and way.call("fresh")["wear"] > 0.5, "it forms while people keep coming: %.2f after 25 days, %.2f after 70" % [young, way.call("fresh")["wear"]])
	ok(way.call("dull")["wear"] == 0.0, "and never where nobody goes")
	u.people("rock", 0.0)                         # (its way hangs on the well's)
	var was: float = way.call("rock")["wear"]
	step = maxf(step, _run(u, 4.0))
	var some: float = way.call("rock")["wear"]
	step = maxf(step, _run(u, 40.0))
	ok(was > some and some > 0.2 and way.call("rock")["wear"] < WayUse.SEEN, "nobody goes any more: %.2f, 4 days on %.2f, 44 days on %.2f" % [was, some, way.call("rock")["wear"]])
	was = way.call("well")["wear"]
	u.people("well", 0.0)
	u.people("fresh", 0.5)
	_run(u, 40.0)
	ok(way.call("well")["wear"] < was, "fewer people, narrower: %.2f, then %.2f" % [was, way.call("well")["wear"]])
	ok(step < 0.03, "never by a jump: %.3f in an hour at most" % step)
	var n := ways.find(way.call("dull"))
	var trips := 0
	while ways[n]["wear"] < WayUse.SEEN and trips < 50:
		for i in 60:
			u.tread(n, 1.0 / 60.0)
		trips += 1
	ok(trips >= 2 and trips <= 5, "his own feet make one: seen after %d times there" % trips)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(u.save_state()))
	var wear: float = ways[n]["wear"]
	_run(u, 30.0)
	ok(ways[n]["wear"] < 0.05, "and it goes when he stays away")
	u.settle(1.0)
	u.load_state(kept)
	ok(absf(ways[n]["wear"] - wear) < 0.02 and absf(u._at - float(kept["at"])) < 0.01, "kept in a save")
	u.load_state(null)
	u.load_state({"wear": {"x": 3}})
	u.to(u._at + 3000.0)
	ok(ways.all(func(w): return w["wear"] >= 0.0 and w["wear"] <= WayUse.MOST), "ten years at once do no harm")

	# the land there is
	var roads := Roads.new()
	var t := WayUse.new(TessalyWays.places(), roads.list)
	t.settle(1.0)
	var known := TessalyWays.places()
	ok(roads.list.all(func(r): return r["a"] == "" or r["old"] or known.has(r["a"]) or r["of"] != ""), "every way leads somewhere known")
	for day in [1, 60, 200]:
		var hull := RoadPlan.even(PackedVector2Array([ValleyMap.WRECK + Vector2(-60, 0), ValleyMap.WRECK + Vector2(60, 0)]), 10.0)
		var near := 1e9
		for s in roads.shown:
			if s[3]["wear"] >= WayUse.SEEN:
				for q in hull:
					near = minf(near, q.distance_to(Geometry2D.get_closest_point_to_segment(q, s[0], s[1])))
		ok(near > 60.0, "day %d: no way to the hauler that came down, the nearest passes %.0f m off" % [day, near])
		var main := roads.list.filter(func(r): return r["k"] < 2)
		ok(main.all(func(r): return r["wear"] >= 0.35), "day %d: every road can be driven" % day)
		for id in known:
			if known[id].get("since", 999.0) > 40.0 and id != "clearing":
				if not roads.list.any(func(r): return id in [r["a"], r["b"]] and r["wear"] >= WayUse.SEEN):
					ok(false, "day %d: no way to %s" % [day, id])
		_run(t, 59.0 if day == 1 else 140.0 if day == 60 else 0.0)
	var i := roads.under(ValleyMap.WRECK)
	ok(i >= 0 and roads.list[i]["new"] or roads.list.any(func(r): return r["new"]), "but one is there to be trodden")
	print("bad ", bad)
	quit(1 if bad else 0)
