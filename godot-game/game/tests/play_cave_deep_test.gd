extends SceneTree
## Lowhollow deeper (cave round 8 rules, pixel/play/v3_cave_deep.gd): falls into the pit and off the ledge, the
## ledge rope (his own, or the rotten old one), scree slips, the squeeze with the pack off, the foul air in the sunken
## hall and the O2 can, torch cells, the survey case and the plate, and the save.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_cave_deep_test.gd
var main
var cv
var dp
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
	main.set_meta("opts", {"save": "1", "new": "1", "time_run": "0", "t": "14"})
	root.add_child(main)

func _put(p: Vector2) -> void:
	main.scatter.below = main.scatter.over_cave(p.x, p.y)
	main.captain.position = Vector3(p.x, cv._floor(p.x, p.y), p.y)

func _here() -> Vector2:
	return Vector2(main.captain.position.x, main.captain.position.z)

func _keys() -> Array:
	return main.play.markers().map(func(m): return m["key"])

func _items(key: String) -> Array:
	for m in main.play.markers():
		if m["key"] == key:
			return m["items"].map(func(i): return i[1])
	return []

## walk him in small steps along d through play.step (as the valley does), up to n steps
func _walk(d: Vector2, n: int, run := true) -> void:
	main._stick = Vector2(1.0, 0.0) if run else Vector2(0.5, 0.0)      # (step() reads the stick: a run goes over edges)
	for i in n:
		var p: Vector3 = main.captain.position
		var to := p + Vector3(d.x, 0, d.y) * 0.07
		var np: Vector3 = main.play.step(p, to)
		if not main.scatter.cave_step_ok(p, np) and not main.play.cave.rope_step():
			np = p
		np.y = cv._floor(np.x, np.z)
		main.captain.position = np
	main._stick = Vector2.ZERO

func _next() -> void:
	stage += 1
	t0 = f

func _heal() -> void:
	var b = main.play.body
	b.hp = 1.0
	b.wound = 0.0
	b.injury = &""

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 20:
				cv = main.play.cave
				dp = cv.deep
				ok(dp != null and main.scatter.cave.get("falls", false), "the cave's falls are the gameplay's now")
				var di: Dictionary = dp.drop_info()
				ok(not di.is_empty(), "the ledge is known")
				main.scatter.below = true
				var top: float = dp._fdy(dp.top_spot())
				var bot: float = dp._fdy(dp.bottom_spot())
				print("ledge top %.2f bottom %.2f" % [top, bot])
				ok(top - bot > 3.0, "the ledge stands %.1f m over the hall" % (top - bot))
				# the pit: walk in, fall, climb out
				var lip: Vector2 = cv.pit_lip()
				_put(lip)
				mark["hp"] = main.play.body.hp
				var pc := V3Cave.pt(cv.pit()[0], cv.pit()[1])
				var nf: int = dp.falls
				_walk((pc - lip).normalized(), 30, false)
				ok(dp.falls == nf and main.play.body.hp == mark["hp"] and _here().distance_to(pc) > cv.pit()[2] * 0.7, "at a walk he stops at the pit's lip (slice polish)")
				_walk((pc - lip).normalized(), 30)
				ok(main.play.body.hp < mark["hp"], "walking into the pit: he falls and is hurt")
				_next()
		1:
			if k == 80:
				ok(cv.climbed and main.play.kit.pack.count("sample") >= 2, "he climbs out with the drop bag from the bottom")
				ok(_here().distance_to(cv.pit_lip()) < 0.5, "and stands at the lip again")
				_heal()
				for it in ["sample", "medkit", "lamp"]:       # room in the pack for what comes next
					main.play.kit.pack.take(it, maxi(0, main.play.kit.pack.count(it) - (1 if it == "lamp" else 0)))
				# off the ledge without a rope
				_put(dp.top_spot())
				var n0: int = dp.falls
				mark["hp"] = main.play.body.hp
				_walk(-dp.drop_info()["up"], 40, false)
				ok(dp.falls == n0 and dp._fdy(_here()) > dp._fdy(dp.top_spot()) - 0.5, "at a walk he stops at the ledge's edge")
				_walk(-dp.drop_info()["up"], 40)
				ok(dp.falls == n0 + 1, "running off the ledge is a fall")
				ok(dp._fdy(_here()) < dp._fdy(dp.top_spot()) - 3.0, "he lands in the hall below")
				ok(main.play.body.hp < mark["hp"], "a 4 m fall hurts")
				# and he can't walk back up
				var before := _here()
				_walk(dp.drop_info()["up"], 40)
				ok(dp._fdy(_here()) < dp._fdy(before) + 1.0, "no walking back up the ledge's face")
				_heal()
				# the old rope
				_put(dp.top_spot())
				ok(_items("cave_ledge").has("cave_tie") and _items("cave_ledge").has("cave_old_rope"), "at the lip: TIE ROPE, TRY THE OLD ROPE")
				var pack = main.play.kit.pack
				pack.take("rope", pack.count("rope"))
				ok(main.play.press("cave_tie").begins_with("Only the old rope"), "no rope of his own: the old one crumbles")
				n0 = dp.falls
				main.play.press("cave_old_rope")
				main.auto_finish()
				ok(dp.falls == n0 + 1 and dp._fdy(_here()) < -0.5, "the old rope snaps: down into the hall")
				_heal()
				# his own rope
				_put(dp.top_spot())
				pack.add("rope", 1)
				main.play.press("cave_tie")
				ok(dp.rope_drop and pack.count("rope") == 0, "TIE ROPE: his rope hangs from the stake")
				n0 = dp.falls
				_walk(-dp.drop_info()["up"], 40)
				ok(main.auto_busy(), "walked over the lip at his rope: he goes to it and climbs")
				main.auto_finish()
				ok(dp.falls == n0, "down the rope: no fall")
				ok(dp._fdy(_here()) < 0.0, "at the bottom")
				_walk(dp.drop_info()["up"], 40)
				main.auto_finish()
				ok(dp._fdy(_here()) > 2.0, "and back up the rope")
				ok(main.play.press("cave_untie") != "" and pack.count("rope") == 1, "TAKE ROPE")
				# scree
				var sc: Array = cv.spec()["scree"][0]
				var mid := (V3Cave.pt(sc[1], sc[2]) + V3Cave.pt(sc[3], sc[4])) * 0.5
				_put(mid)
				_next()
		2:
			if k == 3:
				ok(dp.on_scree and main.play.speed_factor() < 0.7, "on the scree: slow going")
				main._stick_id = 99
				main._stick = Vector2(1.0, 0.0)
				var p0 := _here()
				dp._slip_cd = 0.0
				dp._scree(5.0, p0)
				ok(_here() != p0, "running on scree: it slides out from under him")
				main.play.press("status:sneak")
				var p1 := _here()
				dp._slip_cd = 0.0
				dp._scree(5.0, p1)
				ok(_here() == p1, "crouched, careful: no slip")
				main.play.press("status:relaxed")
				main._stick = Vector2.ZERO
				main._stick_id = -1
				# the squeeze
				var sq: Array = cv.spec()["squeeze"][0]
				var mouth := V3Cave.pt(sq[1], sq[2])
				var inn := V3Cave.pt(sq[3], sq[4])
				var dir := (inn - mouth).normalized()
				_put(mouth - dir * 1.2)
				_next()
		3:
			if k == 3:
				ok(main.play.kit.pack.kind == "field", "he carries the field pack")
				_walk((V3Cave.pt(cv.spec()["squeeze"][0][3], cv.spec()["squeeze"][0][4]) - _here()).normalized(), 40)
				ok(not dp.in_squeeze and not main.scatter.cave_in("squeeze", _here().x, _here().y, -0.1), "too tight with the pack on")
				ok(_items("cave_squeeze").has("cave_pack_off"), "PACK OFF at the squeeze")
				mark["chalk"] = main.play.kit.pack.count("chalk")
				main.play.press("cave_pack_off")
				ok(main.play.kit.pack.kind == "none" and main.play.kit.tools.pack == main.play.kit.pack, "pack off: pockets only")
				ok(main.play.kit.pack.count("chalk") == 1 and main.play.kit.pack.count("lamp") == 1, "chalk and lamp in his pockets")
				_walk((V3Cave.pt(cv.spec()["squeeze"][0][3], cv.spec()["squeeze"][0][4]) - _here()).normalized(), 40)
				_next()
		4:
			if k == 3:
				ok(dp.in_squeeze, "through into the squeeze")
				ok(main.play.stance() == 1 and not main.play.can_run(), "a crawl: low, no running")
				# the plate in the hidden chamber
				_put(V3Cave.pt(-7.0, 41.4))
				_next()
		5:
			if k == 3:
				ok(_keys().has("cave_plate"), "the metal plate among the stones")
				ok(main.play.press("cave_plate").contains("FIRST WAVE"), "READ: the first wave's survey")
				_put(dp.pack_left["pos"])
				_next()
		6:
			if k == 3:
				ok(_items("cave_pack").has("cave_pack_on"), "PACK ON where he left it")
				main.play.press("cave_pack_on")
				ok(main.play.kit.pack.kind == "field" and main.play.kit.pack.count("chalk") == mark["chalk"], "pack back on, nothing lost")
				ok(dp.pack_left.is_empty(), "nothing left at the squeeze")
				# the foul air in the hall
				_put(V3Cave.pt(19.0, 41.0))
				_next()
		7:
			if k == 3:
				print("hall fdy %.2f water %s deep %s" % [dp._fdy(_here()), str(main.scatter.cave_water(_here().x, _here().y)), str(main.scatter.cave_in("deep", _here().x, _here().y))])
				ok(dp.in_bad_air, "the sunken hall: foul air")
				var pack = main.play.kit.pack
				pack.take("o2can", pack.count("o2can"))
				pack.add("o2can", 1)
				dp.air = 1.0
				dp._air(40.0, _here(), true)
				ok(dp.can_t > 0.0 and pack.count("o2can") == 0 and dp.air == 1.0, "head pounding: he cracks the air can")
				dp.can_t = 0.0
				dp.air = 1.0
				dp._air(40.0, _here(), true)
				ok(dp.air < 0.55 and not main.play.body.dead, "no can: his breath runs short")
				# the survey case
				_put(V3Cave.pt(19.6, 42.4))
				_next()
		8:
			if k == 3:
				ok(_keys().has("find_cave_survey"), "the survey party's case")
				main.play.press("find:cave_survey")
				ok(main.play.kit.pack.count("survey") == 1, "taken")
				var ivo = main.play.people.by_id.get("ivo")
				ok(ivo != null and main.play.body.trade_items(ivo).any(func(i): return str(i[1]).begins_with("sell:survey")), "Ivo will buy it")
				# out of the bad air: it comes back
				_put(V3Cave.pt(1.0, 16.0))
				dp.air = 0.4
				_next()
		9:
			if k == 60:
				ok(dp.air > 0.45 and not dp.in_bad_air, "out of the hall the air comes back")
				# torch cells
				dp.cell = 0.1
				_next()
		10:
			if k == 3:
				ok(dp.torch_k() < 0.6, "a low cell dims the torch")
				ok(main.play.self_items().any(func(i): return i[1] == "cave_cell"), "NEW CELL on his ring")
				var n: int = main.play.kit.pack.count("cell")
				main.play.press("cave_cell")
				ok(dp.cell == 1.0 and main.play.kit.pack.count("cell") == n - 1, "a fresh cell")
				dp.cell = 0.0
				ok(dp.torch_k() < 0.1, "a flat cell: an ember")
				dp.cell = 1.0
				var st: Dictionary = main.play.save.sections["cave"][0].call()
				ok(st.has("deep") and st["deep"].has("cell"), "the save keeps the deep cave's state")
				# the bad air kills in the end
				_put(V3Cave.pt(19.0, 41.0))
				_next()
		11:
			if k == 3:
				dp.air = 0.05
				dp.can_t = 0.0
				main.play.kit.pack.take("o2can", main.play.kit.pack.count("o2can"))
				dp._air(10.0, _here(), true)
				ok(main.play.body.dead, "the foul air kills him if he stays")
				print("DONE fails=%d" % fails)
				print("play_cave_deep_test: %d failed" % fails)
				quit(1 if fails > 0 else 0)
	return false
