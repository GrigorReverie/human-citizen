extends SceneTree
## Version 3 gameplay round G7: the Scour camp (raiders), being seen (stance, cover, the land), the warning, the fight
## (his auto-fire cone, their fire, yielding, morale), searching, the camp stash, the crew's fire rule, swimming, the
## ship's lights, the crash monitor and the save.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_combat_test.gd
var main
var cb
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _start(opts: Dictionary) -> void:
	if main != null:
		main.queue_free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", opts)
	root.add_child(main)
	t0 = f

func _initialize():
	_start({"save": "1", "new": "1", "time_run": "0", "t": "11"})

func _put(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _r(id: String) -> Dictionary:
	for r in cb.raiders:
		if r["id"] == id:
			return r
	return {}

func _rp(id: String) -> Vector2:
	var n: Node3D = _r(id)["node"]
	return Vector2(n.position.x, n.position.z)

func _face(id: String) -> void:
	var d := _rp(id) - Vector2(main.captain.position.x, main.captain.position.z)
	main.captain.facing = d.normalized()
	main.cs.facing = d.normalized()

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 10:
				cb = main.play.combat
				ok(cb.raiders.size() == 4 and cb.cover.size() == 8, "the Scour camp: four raiders, eight pieces of cover")
				ok(main.play.world.PLACES.has("scour") and main.pieces.chunks.has("scour"), "the camp is a place and is drawn")
				ok(main.play.journal()["factions"].size() == 2, "factions: Halden and the Scour")
				ok(main.play.black_box != null and not main.play.black_box.is_processing(), "crash monitor there, off in test runs")
				# where their day sends them: ground a person can stand on (12-25: the hauler stood on a wreck piece)
				var shut := []
				for r in cb.raiders:
					var was: int = r["beat_i"]
					for i in 5:
						r["beat_i"] = i
						var pp: Vector2 = cb._post(r)
						if main._solid(Vector3(pp.x, main.ground.height_at(pp.x, pp.y), pp.y)):
							shut.append([r["id"], r["job"], i, pp])
					r["beat_i"] = was
				ok(shut.is_empty(), "every raider's day posts are open ground %s" % str(shut))
				# being seen: stance and cover
				var obs := Vector3(cb.CAMP.x, 0, cb.CAMP.y) + Vector3(0, 0, 0)
				var c0: Vector2 = cb.cover[3]["pos"]          # a crate east of the fire
				var away: Vector2 = (c0 - V3Combat.CAMP).normalized()
				var behind: Vector2 = c0 + away * 1.4
				var bp := Vector3(behind.x, main.ground.height_at(behind.x, behind.y), behind.y)
				var e_stand: Dictionary = cb.evaluate(bp, 0, 0.0, obs)
				var e_kneel: Dictionary = cb.evaluate(bp, 1, 0.0, obs)
				var open: Vector2 = c0 + Vector2(-away.y, away.x) * 6.0
				var op := Vector3(open.x, main.ground.height_at(open.x, open.y), open.y)
				var e_open: Dictionary = cb.evaluate(op, 0, 0.0, obs)
				ok(e_kneel["seen"] < e_stand["seen"] and e_stand["seen"] < e_open["seen"], "kneeling behind a crate hides most (%.2f < %.2f < %.2f)" % [e_kneel["seen"], e_stand["seen"], e_open["seen"]])
				var eye := Vector3(cb.CAMP.x, main.ground.height_at(cb.CAMP.x, cb.CAMP.y) + 1.5, cb.CAMP.y)
				ok(cb.blocked(eye, bp, 1.1) and not cb.blocked(eye, op, 1.8), "a crate cuts the line to a kneeling man, open ground does not")
				ok(e_open["noise"] == 0.0 and cb.evaluate(op, 0, 5.0, obs)["noise"] > 0.9, "standing still is silent, running is loud")
				# sneaking
				ok(main.play.press("status:sneak").begins_with("Sneaking"), "SNEAK")
				ok(main.play.stance() == 1 and main.low_pace(0.5, 0.1) < 1.1 and not main.low_up, "sneaking: low and slow")
				main.low_pace(0.0, 0.1)
				main.play.press("status:relaxed")
				# the warning: gun away, Vess has seen him
				_put(_rp("vess") + Vector2(0, 18))
				_r("vess")["notice"] = 1.05
			if k == 14:
				ok(_r("vess")["state"] == "warn", "gun away: Vess warns him first (%s)" % _r("vess")["state"])
				ok(main.play.people.log.any(func(l): return l[0] == "Vess"), "and says so: %s" % str(main.play.people.log.slice(-1)))
				ok(not cb.fought, "no shots yet")
				_put(_rp("vess") + Vector2(0, 40))
			if k == 18:
				ok(_r("vess")["state"] == "calm", "walking off ends the warning")
				# the fight: COMBAT, facing a raider at 11 m, in the open
				ok(main.play.press("status:combat").begins_with("Combat"), "COMBAT with the sidearm in the pack")
				_put(_rp("cobb") + Vector2(-11, 0))
				_face("cobb")
				mark["mag"] = cb.mag
			if k > 18 and k < 38:                  # he draws first (0.45 s), then fires
				_face("cobb")
			if k == 38:
				ok(cb.mag < mark["mag"], "he fires by himself with a raider in his 20 degree cone (%d -> %d)" % [mark["mag"], cb.mag])
				ok(cb.fought and _r("cobb")["state"] in ["alert", "yield"], "and the camp is in a fight")
				ok(cb.raiders.filter(func(r): return r["state"] in ["alert", "yield"]).size() >= 3, "a shout carries round the camp")
				mark["hostile_shots"] = 0
			if k > 38 and k < 140:
				_face("cobb")
				for s in cb.shots:
					if s["hostile"] and not s.has("counted"):
						s["counted"] = true
						mark["hostile_shots"] += 1
			if k == 140:
				ok(mark["hostile_shots"] >= 1, "they shoot back (%d shots)" % mark["hostile_shots"])
				ok(_r("cobb")["cover"] != null or _r("cobb")["state"] == "yield", "Cobb goes for cover")
				# three hits and one yields; with three out, the last gives up
				var v: Dictionary = _r("vess")
				for i in 3:
					if v["state"] != "yield":
						cb._hit_raider(v)
				var c: Dictionary = _r("cobb")
				for i in 3:
					if c["state"] != "yield":
						cb._hit_raider(c)
				ok(cb.alive().size() == 2 or c["state"] != "yield", "two out of four: the others fight on")
				var ru: Dictionary = _r("ruk")
				for i in 3:
					if ru["state"] != "yield":
						cb._hit_raider(ru)
			if k == 142:
				ok(_r("vess")["state"] == "yield", "three hits: Vess yields")
				ok(cb.alive().is_empty(), "three of four out: the last gives up")
				main.play.press("status:relaxed")
				main.play.body.hp = 1.0
				var t: Dictionary = _r("tarn")
				_put(_rp("tarn") + Vector2(1.5, 0))
				mark["cr"] = main.play.jobs.credits
			if k == 144:
				ok(main.play.markers().any(func(m): return m["key"] == "raider_tarn"), "a SEARCH icon on a raider who gave up")
				var s: String = main.play.press("search:tarn")
				ok(main.play.jobs.credits == mark["cr"] + 25, "SEARCH: %s" % s)
				ok(main.play.press("let_go").begins_with("They pick"), "LET THEM GO")
			if k > 144 and k < 400:
				for r in cb.raiders:
					if r["state"] == "leave":
						var n: Node3D = r["node"]
						n.position += Vector3(2.0, 0, -2.0)
			if k == 400:
				ok(cb.cleared, "they walk off north-east: the camp is clear")
				ok(int(main.play.flags.get("scour_cleared", 0)) == 1 and main.play.jobs.standing >= 6.0, "Halden hears of it (standing %.0f)" % main.play.jobs.standing)
				_put(cb.CAMP + Vector2(2, 2))
				mark["cr"] = main.play.jobs.credits
			if k == 402:
				ok(main.play.markers().any(func(m): return m["key"] == "scour_stash"), "SEARCH THE CAMP icon")
				var s: String = main.play.press("stash")
				ok(main.play.jobs.credits == mark["cr"] + 120 and main.play.kit.pack.count("medkit") > 0, "the stash: %s" % s)
				ok(main.play.press("stash") == "", "only once")
				# three days later a new crew moves in
				cb.cleared_h -= 80.0
			if k == 404:
				ok(not cb.cleared and cb.raiders.size() == 4 and cb.alive().size() == 4, "three days on: a new crew")
				# their fire hurts
				main.play.press("status:relaxed")
				cb.fought = true
				var r: Dictionary = _r("ruk")
				_put(_rp("ruk") + Vector2(0, 7))
				r["notice"] = 1.2
				mark["hp"] = main.play.body.hp
				mark["hs"] = 0
			if k > 404 and k < 560:
				for s in cb.shots:
					if s["hostile"] and not s.has("c2"):
						s["c2"] = true
						mark["hs"] += 1
			if k == 560:
				ok(mark["hs"] >= 2, "once shooting has started they skip the warning and fire (%d)" % mark["hs"])
				ok(main.play.body.hp < mark["hp"] or main.play.body.dead or main.play.body.deaths > 0, "and their hits hurt (hp %.2f)" % main.play.body.hp)
				# crew fire rule
				ok(main.play.press("fire_rule:will") == "Crew: fire at will." and cb.crew_fire == "will", "crew fire rule")
				# ship lights
				ok(main.play.wear.lights(), "ship lights on to start")
				main.play.press("ship_lights")
				ok(not main.play.wear.lights() and main.play.wear.save_state()["lights"] == false, "LIGHTS OFF: she's dark, kept in the save")
				# swimming
				var deep: Vector2 = ValleyMap.POOL
				print("pool g %.2f creek g %.2f" % [main.ground.kinds_at(deep.x, deep.y).g, main.ground.kinds_at(200.0, ValleyMap.creek_z(200.0)).g])
				mark["deep"] = deep
				ok(main.ground.kinds_at(deep.x, deep.y).g >= 0.45, "deep water in the seep pool")
				ok(main.play.ground.can_swim(), "the field kit is light enough to swim")
				main.play.kit.pack.set_kind("frame")
				var got: int = main.play.kit.pack.add("crate", 1)
				ok(got == 1 and not main.play.ground.can_swim() and not main.play.can_swim(), "a crate on his back: no swimming (%.1f kg)" % main.play.kit.carried_kg())
				main.play.kit.pack.take("crate", 1)
				main.play.kit.pack.set_kind("field")
				_put(deep)
			if k == 570:
				ok(main.play.ground.swimming and main.play.speed_factor() < 0.5 and not main.play.can_run(), "swimming: slow, no running")
				# the save
				var st: Dictionary = cb.save_state()
				ok(st["crew_fire"] == "will" and st["raiders"].size() == 4, "the save keeps the fight's state")
				cb.load_state({"status": "sneak", "mag": 3, "cleared": false, "raiders": {}})
				ok(cb.status == "sneak" and cb.mag == 3, "and loads it")
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	return false
