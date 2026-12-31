extends SceneTree
## The rules that decide which places a road joins (WayRecipe) hold on lands nobody has drawn: 40 made-up ones for each kind of
## land, and on the land there is. godot --headless --path . -s res://tests/v3_way_recipe_test.gd
var bad := 0


func ok(v: bool, what: String) -> void:
	print("PASS " if v else "FAIL ", what)
	bad += 0 if v else 1


func _initialize() -> void:
	for kind in WayRecipe.LANDS:
		var habits: Dictionary = WayRecipe.LANDS[kind]
		var way := WayRecipe.HABITS.merged(habits, true)
		var seen := {}
		var count := [0, 0, 0, 0]
		for n in 40:
			var rng := RandomNumberGenerator.new()
			rng.seed = n * 7 + 1
			var places := {}
			for i in rng.randi_range(4, 22):
				var at := Vector2(rng.randf_range(-5000, 5000), rng.randf_range(-5000, 5000)) * (0.25 if i % 3 == 0 else 1.0)
				if places.values().any(func(p): return p["at"].distance_to(at) < 120.0):
					continue
				places["p%02d" % i] = {"at": at, "role": "town" if i < 1 + n % 5 else ["sight", "sight", "cave"][rng.randi() % 3]}
			var hill := Vector2(rng.randf_range(-3000, 3000), 0)
			var hard := func(p: Vector2): return 4.0 if p.distance_to(hill) < 900.0 else 0.0
			var ways := WayRecipe.ways(places, hard, habits)
			for w in ways:
				count[w["k"]] += 1
				var far: float = places[w["a"]]["at"].distance_to(places[w["b"]]["at"])
				var roles := [places[w["a"]]["role"], places[w["b"]]["role"]]
				if "cave" in roles and w["k"] < 2:
					seen["wheels into a cave"] = n
				if w["k"] == 0 and roles != ["town", "town"]:
					seen["a main road to no town"] = n
				if w["k"] == 3 and far > way["walk"]:
					seen["a walking path of %d m" % far] = n
				if not way["wheels"] and w["k"] < 2:
					seen["a road where nothing drives"] = n
				if w["why"] == "":
					seen["a way without a reason"] = n
			if _reach(places.keys()[0], ways, 3).size() != places.size():
				seen["somewhere no way leads to"] = n
			var towns := places.keys().filter(func(id): return places[id]["role"] == "town")
			var rolls := _reach(towns[0], ways, 1)
			if way["wheels"]:
				if towns.any(func(id): return not _reach(towns[0], ways, 0).has(id)):
					seen["a town off the main roads"] = n
				if ways.any(func(w): return w["k"] == 1 and not (rolls.has(w["a"]) and rolls.has(w["b"]))):
					seen["a back road wheels cannot get to"] = n
			if str(ways) != str(WayRecipe.ways(places, hard, habits)):
				seen["not the same twice"] = n
			# one more town: what was there stays, and it is joined
			places["new"] = {"at": Vector2(5600, 5600), "role": "town"}
			var more := WayRecipe.ways(places, hard, habits, ways)
			if not _reach("new", ways + more, 1 if way["wheels"] else 3).has(towns[0]):
				seen["a new town left out"] = n
			if more.any(func(w): return ways.any(func(o): return o["a"] == w["a"] and o["b"] == w["b"])):
				seen["the same way laid twice"] = n
			# something came down days ago: no way to it, and it is no reason for another; once it has been there a while it is joined
			var fresh := places.duplicate(true)
			fresh["fresh"] = {"at": Vector2(-5300, -400), "role": "sight", "since": 3.0}
			var with := WayRecipe.ways(fresh, hard, habits)
			var to_it := with.filter(func(w): return "fresh" in [w["a"], w["b"]])
			if to_it.size() != 1 or not to_it[0].has("new") or to_it[0]["k"] < 2:
				seen["a standing way to what has only just come up"] = n
			if str(with.filter(func(w): return not w.has("new"))) != str(WayRecipe.ways(places, hard, habits)):
				seen["what has only just come up changed the other ways"] = n
			fresh["fresh"]["since"] = 200.0
			if WayRecipe.ways(fresh, hard, habits).any(func(w): return w.has("new")):
				seen["still no way to a place that has stood 200 days"] = n
			# a town, a sight, then a camp moves on: roads others use stay, everyone is still joined, nothing hangs on a camp
			places["camp"] = {"at": Vector2(-3000, 5000), "role": "camp"}
			var now := ways + more
			now += WayRecipe.ways(places, hard, habits, now)
			var movers := [towns[-1], "camp", (places.keys().filter(func(id): return places[id]["role"] == "sight") + [null])[0], "camp"]
			for i in movers.size():
				var id = movers[i]
				if id == null:
					continue
				var was: Vector2 = places[id]["at"]
				places[id]["at"] = Vector2(-5400 + i * 700, -5200 + n * 60)
				var m := WayRecipe.moved(id, was, places, now, hard, habits)
				if m["crossroads"] != "":
					places[m["crossroads"]] = {"at": was, "role": "sight"}
				now = m["stay"] + m["new"]
				if _reach(places.keys()[0], now, 3).size() != places.size():
					seen["somewhere no way leads to after a move"] = n
				if way["wheels"] and towns.any(func(t): return not _reach(towns[0], now, 1).has(t)):
					seen["a town wheels cannot get to after a move"] = n
				if now.filter(func(w): return "camp" in [w["a"], w["b"]]).size() != 1:
					seen["a camp that others hang on"] = n
				if m["fade"].any(func(w): return not id in [w["a"], w["b"]]):
					seen["a way gone that had nothing to do with it"] = n
		ok(seen.is_empty(), "%s: 40 lands hold (%d main roads, %d back roads, %d paths, %d walking paths) %s" % [kind, count[0], count[1], count[2], count[3], seen if not seen.is_empty() else ""])
	ok(WayRecipe.ways({}).is_empty() and WayRecipe.ways({"a": {"at": Vector2.ZERO, "role": "sight"}}).is_empty(), "nothing to join, nothing laid")
	# the land there is: everything lies on a way
	var near := PathPlan.new()
	for r in Roads.all():
		near.add(RoadPlan.even(r["pts"], 12.0), true)
	for id in WideMap.PLACES:
		var e: Dictionary = WideMap.PLACES[id]
		if e["at"].length() < 8000.0:
			var q := near.near(e["at"], float(e["r"]) + 70.0)
			ok(q != Vector2.INF, "%s lies on a way (%.0f m)" % [e["name"], q.distance_to(e["at"])])
	var kinds := {}
	for r in Roads.all():
		kinds[r["k"]] = kinds.get(r["k"], 0.0) + RoadWay.long(r["pts"])
	ok(kinds.size() == 4, "all four kinds of way: %s m" % kinds)
	print("bad ", bad)
	quit(1 if bad else 0)


func _reach(from: String, ways: Array, most: int) -> Dictionary:
	var out := {from: true}
	var todo := [from]
	while not todo.is_empty():
		var n: String = todo.pop_back()
		for w in ways:
			if w["k"] <= most and n in [w["a"], w["b"]]:
				var o: String = w["b"] if w["a"] == n else w["a"]
				if not out.has(o):
					out[o] = true
					todo.append(o)
	return out
