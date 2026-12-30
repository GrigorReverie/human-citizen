extends SceneTree
## Lowhollow, cave round 9: the dark (only what he can see shows), the old marks (charge under the torch, glow with it
## off), the ring of stones and what is under the disc, the log pages in the blind alcoves, the crickets, the save.
## godot --headless --fixed-fps 30 --path . -s res://tests/play_cave9_test.gd
var main
var cv
var f := 0
var t0 := 0
var stage := 0
var fails := 0
var worst := 0.0
var notes := []
var said := []

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "14", "at": "425,-40"})
	root.add_child(main)

func _put(l: Vector2) -> void:
	var w := V3Cave.pt(l.x, l.y)
	main.captain.position = Vector3(w.x, cv._floor(w.x, w.y), w.y)

func _next() -> void:
	stage += 1
	t0 = f

func _keys() -> Array:
	return cv.marks.markers().map(func(m): return m["key"])

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	if f < 15:
		return false
	match stage:
		0:
			cv = main.play.cave
			ok(cv.dark.on and cv.dark.n == null, "outside the cave nothing of the dark is made")
			_put(Vector2(1.0, 14.0))
			_next()
		1:
			if k > 60:
				worst = maxf(worst, cv.dark.ray_ms)
			if k == 90:
				ok(cv.dark.n != null and cv.dark.n.visible, "in the cave the dark is drawn")
				var hall: float = cv.dark.seen(V3Cave.pt(-2.0, 15.0))
				var back: float = cv.dark.seen(V3Cave.pt(-11.0, 29.0))
				var camp: float = cv.dark.seen(V3Cave.pt(17.5, 41.6))
				ok(hall > 0.95, "the hall he stands in shows (%.2f)" % hall)
				ok(back < 0.02 and camp < 0.02, "the back chamber and the camp are black (%.2f %.2f)" % [back, camp])
				# every place he can walk is on the dark's floor plan, or he would walk into black
				var bad := 0
				var n := 0
				var r: Rect2 = main.scatter.cave["rect"]
				for i in 3000:
					var p := r.position + Vector2(randf() * r.size.x, randf() * r.size.y)
					if main.scatter.in_cave(p.x, p.y) and main.scatter.cave_walkable(p.x, p.y):
						n += 1
						if not cv.dark.open_at(p):
							bad += 1
				ok(n > 200 and bad <= n * 0.02, "the plan covers the walked floor (%d of %d off it)" % [bad, n])
				_put(Vector2(-10.0, 28.0))
				_next()
		2:
			if k == 45:
				var hall: float = cv.dark.seen(V3Cave.pt(4.5, 13.0))
				ok(hall > 0.05 and hall < 0.5, "the hall he has just left is dim, not gone (%.2f)" % hall)
				cv.dark._blend(1.0)
				cv.dark._blend(30.0)
				ok(cv.dark.seen(V3Cave.pt(4.5, 13.0)) < 0.02, "half a minute later it is black")
				# marks: each can be stood by, seen, and points the way the code says
				for i in 4:
					var m: Array = V3CaveMarks.MARKS[i]
					var w := V3Cave.pt(m[0], m[1])
					ok(main.scatter.cave_walkable(w.x, w.y), "mark %d lies on open floor" % (i + 1))
					var d := V3CaveMarks.RING + Vector2.from_angle(deg_to_rad(m[2])) * V3CaveMarks.STONE_R
					ok(d.distance_to(cv.marks.stone(V3CaveMarks.CODE[i])) < 0.1, "its long cut names stone %d" % V3CaveMarks.CODE[i])
				_next()
		3:
			var i := (k - 1) / 130
			if i < 4:
				var j := (k - 1) % 130
				var m: Array = V3CaveMarks.MARKS[i]
				_put(Vector2(m[0], m[1]) + Vector2(0.8, -0.5))
				main.torch_off = j >= 60
				if i == 0 and j == 0:
					main.play.noted.connect(func(t): notes.append(t))
					main.play.people.said.connect(func(_n, who, t): said.append([who, t]))
				if i == 0 and j == 59:
					ok(notes.has(V3CaveMarks.HINT[1]) or said.any(func(e): return e[1] == V3CaveMarks.HINT[0]), "the first mark that fills gets a word: try it with the torch off")
				if i == 3 and j == 129:
					ok((notes.count(V3CaveMarks.HINT[1]) + said.filter(func(e): return e[1] == V3CaveMarks.HINT[0]).size()) == 1
						and (notes.count(V3CaveMarks.WHY[1]) + said.filter(func(e): return e[1] == V3CaveMarks.WHY[0]).size()) == 1, "what the glow is, said once and no more")
					# with Kaia beside him she is the one who says it
					var kd: Node3D = main.play.crew.node_of("Kaia")
					if kd != null and kd.is_visible_in_tree():
						kd.global_position = main.captain.global_position + Vector3(1, 0, 0)
						cv.marks._tell(V3CaveMarks.HINT)
						ok(said.any(func(e): return e[0] == "Kaia" and e[1] == V3CaveMarks.HINT[0]), "Kaia says it when she is there")
					else:
						print("(Kaia is not out: her line not tried)")
				if j == 59:
					ok(cv.marks.charge[i] > 0.9 and not cv.marks.known.has(i), "mark %d drinks the torch, not seen under it" % (i + 1))
				if j == 129:
					ok(cv.marks.known.has(i), "with the torch off he sees mark %d" % (i + 1))
			else:
				main.torch_off = false
				_next()
		4:
			var mk = cv.marks
			if k == 1:
				_put(V3CaveMarks.RING + Vector2(0, -2.7))
			if k == 30:
				var w := V3Cave.pt(V3CaveMarks.RING.x, V3CaveMarks.RING.y - 2.7)
				ok(main.scatter.cave_walkable(w.x, w.y), "he can stand by the ring")
				ok(cv.press("cave_shaft") == "", "nothing to reach while the disc is shut")
				# every stone he needs can be reached
				for i in 8:
					var s: Vector2 = mk.stone(i)
					var got := false
					for q in 24:
						var p := s + Vector2.from_angle(TAU * q / 24.0) * 0.8
						var pw := V3Cave.pt(p.x, p.y)
						if main.scatter.cave_walkable(pw.x, pw.y):
							_put(p)
							if mk._near_stone() == i:
								got = true
								break
					ok(got, "stone %d can be touched" % i)
				cv.press("cave_stone:3")
				cv.press("cave_stone:5")
				ok(mk.pressed.is_empty() and not mk.opened, "a wrong stone puts them all out")
				for s in V3CaveMarks.CODE:
					cv.press("cave_stone:%d" % s)
				ok(mk.opened, "the four stones in order open the disc")
				_next()
		5:
			if k == 110:
				_put(V3CaveMarks.RING + Vector2(0, -2.35))
				ok(_keys().has("cave_shaft"), "REACH IN is offered")
				var t: String = cv.press("cave_shaft")
				ok(t.begins_with("In a cradle") and main.play.kit.pack.count("tablet") == 1, "the first-wave plate is in his pack")
				ok(not _keys().has("cave_shaft"), "only once")
				var sv: Dictionary = cv.save_state()
				cv.marks.opened = false
				cv.marks.known.clear()
				cv.load_state(sv)
				ok(cv.marks.opened and cv.marks.known.size() == 4, "the save keeps the marks and the open disc")
				for id in ["cave_page1", "cave_page2"]:
					var p: Vector2 = main.play.kit.FINDS[id]["pos"]
					ok(main.scatter.cave_walkable(p.x, p.y), id + " can be reached")
					main.captain.position = Vector3(p.x, cv._floor(p.x, p.y), p.y)
					ok(main.play.kit.markers().any(func(m): return m["key"] == "find_" + id), id + " can be searched")
				_put(Vector2(2.0, 12.5))
				_next()
		6:
			worst = maxf(worst, cv.dark.ray_ms)
			if k == 60:
				var near := 99.0
				for b in cv.life.bugs:
					var w := V3Cave.pt(b["p"].x, b["p"].y)
					if not main.scatter.cave_walkable(w.x, w.y) and b["run"] <= 0.0:
						print("cricket off the floor at ", b["p"])
					near = minf(near, (b["p"] as Vector2).distance_to(V3Cave.local(cv._cap())))
				ok(near > 1.2, "the crickets keep clear of his boots (%.1f m)" % near)
				ok(cv.life.lamps().size() == 2, "daylight at the mouth, and his eyes used to the dark")
				ok(not FileAccess.get_file_as_string("res://pixel/fx/cave_dark.gdshader").contains("hint_depth_texture"), "the dark never reads the depth picture (empty on the iPhone)")
				print("dearest frame of the dark: %.2f ms" % worst)
				main.captain.position = Vector3(425, main.ground.height_at(425, -40), -40)
				_next()
		7:
			if k == 60:
				ok(not cv.dark.n.visible and not cv.marks._n.visible and not cv.life._n.visible, "outside again: nothing drawn")
				print("DONE fails=%d" % fails)
				quit(1 if fails else 0)
				return true
	return false
