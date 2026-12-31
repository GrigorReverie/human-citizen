extends SceneTree
## The roads between the generated places and the trucks on them: every road can be driven, the trucks get all the way
## round, meet without touching, halt in the towns and wait for whoever stands before them.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_roads_test.gd
var bad := 0
var main


func ok(v: bool, what: String) -> void:
	print("PASS " if v else "FAIL ", what)
	bad += 0 if v else 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "14", "save": "0", "time_run": "0", "wx": "0"})
	root.add_child(main)
	for i in 30:
		await process_frame
	var tr: Traffic = main.land.traffic
	ok(tr != null and tr.rounds.size() == Traffic.ROUNDS.size(), "the trucks are on the road")
	for r in main.land.roads.list:
		var steep := 0.0
		var wet := 0.0
		var p := RoadPlan.even(r["pts"], 12.0)
		for i in p.size() - 1:
			steep = maxf(steep, absf(main.ground.height_at(p[i].x, p[i].y) - main.ground.height_at(p[i + 1].x, p[i + 1].y)) / p[i].distance_to(p[i + 1]))
			wet = maxf(wet, main.ground.kinds_at(p[i].x, p[i].y).g)
		ok(steep < 0.3 and wet < 0.03, "%s - %s: drivable all the way (steepest %.2f)" % [r["a"], r["b"], steep])
	# the ground gets every stretch that can be in the picture, and none where no road is
	var roads = main.land.roads
	var missed := 0
	var most := 0
	for view in [110.0, 300.0]:
		for i in range(0, roads.segs.size(), 7):
			var f: Vector2 = roads.segs[i][0]
			roads.show(f, [main.ground.mat], view)
			most = maxi(most, int(main.ground.mat.get_shader_parameter("road_n")))
			# 12 m on he has not asked again yet: still nothing missing
			for s in roads.segs:
				var c := Geometry2D.get_closest_point_to_segment(f + Vector2(8, 8), s[0], s[1])
				if c.distance_to(f + Vector2(8, 8)) < view + 8.0:
					var v := Vector4(s[0].x, s[0].y, s[1].x, s[1].y)
					var n: int = main.ground.mat.get_shader_parameter("road_n")
					if n < Roads.SHOWN and not main.ground.mat.get_shader_parameter("road_seg").slice(0, n).has(v):
						missed += 1
	ok(missed == 0, "no stretch missing from the picture (%d, up to %d at a time)" % [missed, most])
	roads.show(Vector2(9000, 9000), [main.ground.mat], 110.0)
	ok(main.ground.mat.get_shader_parameter("road_n") == 0, "open land asks about no road")
	for r in tr.rounds:
		var way: FollowRoad = r["way"]
		var sharp := 0.0
		var hit := []
		for i in int(way.length / 2.0):
			way.s = i * 2.0
			sharp = maxf(sharp, absf(way.bend()))
			var at := way.at()
			var h := way.heading()
			for x in [-3.6, 0.0, 3.6]:
				for z in [-1.4, 1.4]:
					var q: Vector2 = at + Vector2(cos(h), -sin(h)) * x + Vector2(sin(h), cos(h)) * z
					if main._solid_still(Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)) and hit.size() < 4:
						hit.append(q)
					for id in main.land._facts:
						for b in main.land._facts[id]["solids"]:
							if b.has_point(q) and hit.size() < 4:
								hit.append([id, q])
		ok(hit.is_empty(), "%s: nothing stands on its way %s" % [r["id"], hit])
		ok(sharp < 1.0 / 6.0, "%s: no bend tighter than it can take (%.1f m)" % [r["id"], 1.0 / sharp])
		print("  round ", roundi(way.length), " m, ", way.stops.size(), " stops")
	# all of them for an hour and a half, nobody near
	var gone := {}
	var close := INF
	var halts := {}
	for r in tr.rounds:
		r["way"].s = r["way"].length * 0.3
		gone[r["id"]] = 0.0
		halts[r["id"]] = 0
	tr.rounds[1]["way"].s = 100.0
	tr.rounds[2]["way"].s = 3000.0
	for i in 5400 * 5:
		for r in tr.rounds:
			var w0: float = r["way"].waiting
			var s0: float = r["way"].s
			r["way"].step(0.2)
			gone[r["id"]] += fposmod(r["way"].s - s0, r["way"].length)
			if w0 <= 0.0 and r["way"].waiting > 0.0:
				halts[r["id"]] += 1
	for r in tr.rounds:
		ok(gone[r["id"]] > r["way"].length and halts[r["id"]] >= r["way"].stops.size(), "%s: all the way round (%d m, %d halts)" % [r["id"], gone[r["id"]], halts[r["id"]]])
	# he stands in the road before one
	var t0: Dictionary = tr.rounds[0]
	var way0: FollowRoad = t0["way"]
	way0.waiting = 0.0
	way0.s = 900.0
	way0.speed = 10.0
	var at0 := way0.at(way0.s + 60.0)
	main.captain.global_position = Vector3(at0.x, main.ground.height_at(at0.x, at0.y), at0.y)
	var least := INF
	for i in 400:
		main.captain.global_position = Vector3(at0.x, main.ground.height_at(at0.x, at0.y), at0.y)
		way0.step(1.0 / 30.0, tr.room(t0))
		least = minf(least, way0.at().distance_to(at0))
	ok(least > 5.0 and least < 12.0 and way0.speed < 0.1, "a truck stops before him (%.1f m from her middle)" % least)
	main.captain.global_position += Vector3(40, 0, 40)
	for i in 120:
		way0.step(1.0 / 30.0, tr.room(t0))
	ok(way0.speed > 2.0, "and drives on when he has stepped aside")
	print("bad ", bad)
	quit(1 if bad else 0)
