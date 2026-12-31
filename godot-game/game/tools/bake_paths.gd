extends SceneTree
## The ways between everything there is: WayRecipe decides from the places alone which are joined and by what kind, PathPlan
## finds where each one runs; added to pixel/wide/roads.json behind the main roads that are cut into the land. Run after
## tools/bake_roads.gd and tools/bake_valley_road.gd, before tools/bake_grass.gd; again whenever a place moves or a new one
## comes (nothing to fill in here for it).
## godot --headless --path . -s res://tools/bake_paths.gd
const BACK := WayRecipe.BACK
const PATH := WayRecipe.PATH
const FOOT := WayRecipe.FOOT
const CHARTED := 8000.0               # places farther out than this are beyond the charted land: nobody goes there yet
## the worn way along the creek is part of the valley's own ground (ValleyMap.path_k): known, not drawn a second time
const CREEK := [[30, 40], [90, 150], [260, 175], [520, 160], [900, 150], [1300, 60], [1600, 90], [1840, 130]]

## how people get about on Tessaly (what differs from WayRecipe.HABITS)
const HABITS := {}

var plan := PathPlan.new()
var places := {}
var pieces := PixelPieces.new()


func _initialize() -> void:
	var t := Time.get_ticks_msec()
	var g := PixelGround.new()
	g.wide_on = true
	g.setup("res://pixel/valley/valley_h.png", "res://pixel/valley/valley_k.png", Vector4(ValleyMap.X0, ValleyMap.Z0, ValleyMap.W, ValleyMap.D), Vector2(ValleyMap.H0, ValleyMap.H1))
	places = {"halden": {"at": Vector2(108, -30), "r": 90.0}, "pool": {"at": ValleyMap.POOL, "r": 100.0}, "cave": {"at": ValleyMap.CAVE + Vector2(-11, 8), "r": 0.0}, "mesa": {"at": ValleyMap.MESA, "r": 130.0},
		"wreck": {"at": ValleyMap.WRECK, "r": 80.0}, "clearing": {"at": ValleyMap.CLEARING, "r": 44.0}, "arch": {"at": Vector2(-260, -380), "r": 24.0}, "balanced": {"at": Vector2(420, -330), "r": 24.0}, "hoodoos": {"at": Vector2(140, -300), "r": 30.0}}
	places.merge(WideMap.PLACES.duplicate(true))
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(Roads.FILE)).filter(func(e): return not e.has("why") and not e.has("old"))
	for e in list:
		plan.add(PackedVector2Array(e["pts"].map(func(q): return Vector2(q[0], q[1]))), true)
	var streets := [[Vector2(56, -15.5), Vector2(178, -15.7)]]
	for id in WideLand.BUILD:
		if WideLand.BUILD[id].has("gen"):
			var m := TownGen.recipe(id, WideLand.BUILD[id]["gen"], pieces)
			var st: Vector2 = m["street"]
			var at: Vector2 = places[id]["at"]
			streets.append([at + Vector2(st.x, m["road"]), at + Vector2(st.y, m["road"])])
			places[id]["street"] = streets[-1]
	places["halden"]["street"] = streets[0]
	for s in streets:
		plan.add(RoadPlan.even(PackedVector2Array(s), 12.0), true)
	plan.add(RoadPlan.even(PackedVector2Array(CREEK.map(func(q): return Vector2(q[0], q[1]))), 9.0))
	var s := ValleyScatter.new(g, null)
	s._roads.clear()
	plan.ground = g
	plan.ok = func(x, z): return not WideMap.in_valley(x, z) or s._ok(x, z, 1.0)
	plan.shut = _shut
	var out := []
	var known := {}
	for id in places:
		if places[id]["at"].length() < CHARTED:
			known[id] = {"at": places[id]["at"], "role": "town" if id == "halden" or places[id].has("street") else ("cave" if id == "cave" or places[id].get("kind", "") == "cave" else "sight")}
	var laid := list.map(func(e): return {"a": e["a"], "b": e["b"], "k": 0})
	var way := WayRecipe.HABITS.merged(HABITS, true)
	var want := WayRecipe.ways(known, plan.toll, HABITS, laid)
	want.sort_custom(func(x, y): return x["k"] < y["k"])                # the small ones use the big ones where they can
	for w in want:
		_link([w["a"], w["b"], w["k"], false, w["why"]], out)
	# whoever lives or goes in by the old way has worn a line to it
	for id in known:
		if known[id]["role"] != "sight":
			var near := Vector2.INF
			for q in RoadPlan.even(PackedVector2Array(CREEK.map(func(q): return Vector2(q[0], q[1]))), 9.0):
				if q.distance_to(known[id]["at"]) < near.distance_to(known[id]["at"]):
					near = q
			if near.distance_to(known[id]["at"]) < way["stroll"]:
				_link([id, near, FOOT, false, "to the old way"], out)
	# every town has two lookouts up the hill, and a round that goes past both
	for id in places:
		if places[id].has("street") and way["lookouts"] > 0:
			var up := _lookouts(g, id)
			if up.size() == 2:
				_link([id, up[0], FOOT, true, "a view"], out)
				_link([up[0], up[1], FOOT, true, "a view"], out)
				_link([up[1], id, FOOT, false, "a view"], out)
	# (points where ways meet stay: a driver changes roads there)
	var keep := {}
	for e in out:
		keep[e[1][0]] = true
		keep[e[1][-1]] = true
	var long := [0.0, 0.0, 0.0, 0.0]
	for e in out:
		long[e[0]] += RoadWay.long(e[1])
		var p: PackedVector2Array = e[1] if e[0] <= BACK else PathPlan.lean(e[1], keep)
		var d := {"a": str(e[2]), "b": str(e[3]), "k": e[0], "why": e[5], "pts": Array(p).map(func(q): return [snappedf(q.x, 0.1), snappedf(q.y, 0.1)])}
		if e[4]:
			d["seat"] = true
		list.append(d)
	list.append({"a": "pad", "b": "clearing", "k": PATH, "old": true, "pts": CREEK})
	FileAccess.open(Roads.FILE, FileAccess.WRITE).store_string(JSON.stringify(list))
	print("main roads %d m, back roads %d m, paths %d m, walking paths %d m, in %d pieces, %d points; %.0f s" % [long[0], long[1], long[2], long[3], out.size(), list.reduce(func(n, e): return n + e["pts"].size(), 0), (Time.get_ticks_msec() - t) / 1000.0])
	pieces.free()
	g.free()
	quit()


func _link(l: Array, out: Array) -> void:
	plan.kind = l[2]
	var a := _end(l[0], _at(l[1]))
	var b := _end(l[1], a)
	var got := plan.way(a, b, l[2])
	var m := 0.0
	for p in got:
		out.append([l[2], p, l[0] if l[0] is String else "", l[1] if l[1] is String else "", l[3] and p[-1] == b, l[4]])
		m += RoadWay.long(p)
	print("  %s %s - %s (%s): %d new m in %d pieces, straight %d m, steepest %.2f" % [Roads.KINDS[l[2]]["name"], l[0], l[1], l[4], m, got.size(), a.distance_to(b), got.reduce(func(s, p): return maxf(s, plan.steepest(p)), 0.0)])


func _at(w) -> Vector2:
	return w if w is Vector2 else places[w]["at"]


## where a way ends at a place: at the end of a town's street, else at the edge of what stands there, on the side it comes from
func _end(w, from: Vector2) -> Vector2:
	if w is Vector2:
		return w
	var e: Dictionary = places[w]
	if e.has("street"):
		return e["street"][0] if from.distance_to(e["street"][0]) < from.distance_to(e["street"][1]) else e["street"][1]
	var there := plan.near(e["at"], float(e["r"]) * 0.5 + 20.0)      # one way in: the next one goes on from where the first ends
	if there != Vector2.INF:
		return there
	var u: Vector2 = (from - e["at"]).normalized()
	var m := float(e["r"]) * 0.5
	while m < 300.0 and _wet(e["at"] + u * m):         # at the water's edge, not in it
		m += 4.0
	return e["at"] + u * (m + (6.0 if m > float(e["r"]) * 0.5 else 0.0))


func _wet(p: Vector2) -> bool:
	return plan.ground.kinds_at(p.x, p.y).g > 0.01


func _shut(p: Vector2) -> float:
	var out := 0.0
	if ValleyMap.OUTPOST.grow(6.0).has_point(p):
		out += 20.0
	if p.length() < 60.0:                              # the pad
		out += 8.0
	if p.distance_to(Vector2(1185, -150)) < 90.0:      # the raiders' camp: nobody's way goes there
		out += 20.0
	for id in places:
		var e: Dictionary = places[id]
		if e.has("kind") and (e["at"] as Vector2).distance_to(p) < float(e["r"]) * (1.0 if e.has("street") else 0.45):
			out += 12.0
		if e.has("flat") and ((e["at"] as Vector2) + e["flat"]).distance_to(p) < float(e["flat_r"]) and e.has("street"):
			out += 6.0
	return out


## two high open spots within a walk of a town, well apart
func _lookouts(g: PixelGround, id: String) -> Array:
	var at: Vector2 = places[id]["at"]
	var all := []
	for i in 36:
		for r in [230.0, 290.0, 350.0, 420.0]:
			var p: Vector2 = at + Vector2.from_angle(i * TAU / 36.0) * r
			var k := g.kinds_at(p.x, p.y)
			if k.g > 0.01 or k.b > 0.25 or not plan.ok.call(p.x, p.y) or plan.near(p, 70.0) != Vector2.INF or g.normal_at(p.x, p.y).y < 0.93:
				continue
			all.append([g.height_at(p.x, p.y) - r * 0.02 - k.r * 6.0, p])
	all.sort_custom(func(a, b): return a[0] > b[0])
	if all.is_empty():
		return []
	var out := [all[0][1]]
	for e in all:
		if absf((e[1] - at).angle_to(out[0] - at)) > 0.9 and absf((e[1] - at).angle_to(out[0] - at)) < 2.2:
			out.append(e[1])
			break
	return out
