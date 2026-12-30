extends SceneTree
## Gameplay port round G8 (2026-12-21): the haul job's crates are real. Pick one up by the pad's cargo netting (no
## running, slower walk), stow it in the Brask's hold, rack one on the rover, put one down, hire Senna's crew for the
## rest; fly to the forest clearing, carry one to the camp fire, the camp's people unload the rest; paid.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_cargo_test.gd
var main
var cg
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
	main.set_meta("opts", {"save": "1", "new": "1", "time_run": "0", "t": "11", "at": "-34,22", "zoom": "30"})
	root.add_child(main)

func _put(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _mk(key: String) -> Dictionary:
	for m in main.play.markers():
		if m["key"] == key:
			return m
	return {}

func _has(items: Array, id: String) -> bool:
	for it in items:
		if it[1] == id:
			return true
	return false

func _hold_spot() -> Vector2:
	return Vector2(main._ship_at.x + main.sk.hold.get_center().x, main._ship_at.z + 0.2)

func _next() -> void:
	stage += 1
	t0 = f

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 40:
				cg = main.play.cargo
				var jobs = main.play.jobs
				jobs.offers.append({"id": "t_haul", "kind": "haul", "sub": "std", "title": "Crates to the forest camp", "pay": 420, "giver": "senna", "text": ""})
				main.play.press("job_take:%d" % (jobs.offers.size() - 1))
				ok(jobs.active.get("kind", "") == "haul" and cg.count("stack") == 4, "haul taken: four crates by the cargo netting")
				ok(main.pieces.chunks.has("cargo") and cg._solids.size() == 4, "crates drawn and solid")
				ok(main._solid(Vector3(V3Cargo.STACK.x, 0, V3Cargo.STACK.y)), "a crate stops him")
				mark["credits"] = jobs.credits
				mark["hold0"] = main.play.kit.brask.hold.count("crate")
				_put(V3Cargo.STACK + Vector2(-1.4, 0.3))
			if k == 44:
				var m := _mk("cargo_crate")
				ok(not m.is_empty() and _has(m["items"], m["items"][0][1]) and String(m["items"][0][0]) == "PICK UP", "PICK UP on the nearest crate")
				ok(_has(m["items"], "job_load"), "HIRE HANDS offered with the ship by the pad")
				main.play.press(m["items"][0][1])
				ok(cg.carrying() and not main.play.can_run() and main.play.speed_factor() <= V3Cargo.WALK + 0.01, "crate in his arms: no running, slower walk")
				ok(cg._solids.size() == 3, "the lifted crate no longer blocks")
			if k == 46:
				ok(cg._hand != null and cg._hand.visible, "the crate is drawn in his arms")
				ok(main.play.status().size() > 0 and main.play.jobs.status_line().find("0 of 4 aboard") >= 0, "job line: 0 of 4 aboard (%s)" % main.play.jobs.status_line())
				_put(_hold_spot())
			if k == 50:
				ok(main.in_ship(main.captain.position) == "hold", "he stands in the hold")
				ok(_has(main.play.self_items(), "cargo_stow"), "STOW IN HOLD offered")
				main.play.press("cargo_stow")
				ok(cg.count("hold") == 1 and main.play.kit.brask.hold.count("crate") == int(mark["hold0"]) + 1, "stowed: the hold store counts it")
				ok(not cg.carrying() and main.play.can_run(), "arms free, can run again")
				_put(V3Cargo.STACK + Vector2(-1.4, 0.3))
			if k == 54:
				main.play.press(_mk("cargo_crate")["items"][0][1])
				ok(cg.carrying(), "second crate up")
				var rv = main.rover
				mark["rover"] = rv.position
				_put(Vector2(rv.position.x + 0.5, rv.position.z + 2.4))
			if k == 58:
				var m := _mk("cargo_rover")
				ok(not m.is_empty() and _has(m["items"], "cargo_rack"), "LOAD ON ROVER at the rover")
				main.play.press("cargo_rack")
				ok(cg.count("rover") == 1 and not cg.carrying(), "strapped on the rack")
			if k == 60:
				ok(not cg._rack[0].visible if main.rover.turret_on else cg._rack[0].visible and (cg._rack[0].position - main.rover.position).length() < 4.0, "the crate rides inside the Outrider (on the old rover: on its rack)")
				_put(V3Cargo.STACK + Vector2(-1.4, 0.3))
			if k == 64:
				main.play.press(_mk("cargo_crate")["items"][0][1])
				_put(V3Cargo.STACK + Vector2(-4.0, 3.0))
			if k == 66:
				main.play.press("cargo_put")
				ok(cg.count("ground") == 1 and cg._solids.size() == 2, "PUT DOWN anywhere: it stands where he put it")
				var m := _mk("cargo_crate")
				ok(not m.is_empty(), "and can be picked up again")
				main.play.press("job_load")
				ok(cg.count("hold") == 3 and main.play.jobs.credits == int(mark["credits"]) - V3Cargo.HIRE_LOAD, "Senna's crew loads the rest for %d cr" % V3Cargo.HIRE_LOAD)
				_put(Vector2(main.rover.position.x + 0.5, main.rover.position.z + 2.4))
			if k == 70:
				var m := _mk("cargo_rover")
				ok(not m.is_empty() and _has(m["items"], "cargo_unrack"), "TAKE FROM ROVER")
				main.play.press("cargo_unrack")
				ok(cg.carrying() and cg.count("rover") == 0, "unstrapped")
				# board the Brask with it in his arms: it goes in the hold with him
				_put(_hold_spot())
				main.captain.visible = false
			if k == 72:
				main.captain.visible = true
				ok(cg.count("hold") == 4 and not cg.carrying(), "boarding with a crate stows it")
				ok(main.play.jobs.active["stage"] == "aboard" and main.play.jobs.status_line().find("all 4 aboard") >= 0, "all four aboard")
				var d: Dictionary = cg.save_state()
				cg.crates = []
				cg.load_state(d)
				ok(cg.count("hold") == 4, "crates kept in the save")
				main._take_off(true)
			if k == 80:
				main.core.pos = ValleyMap.CLEARING + Vector2(-6, 4)
				main.core.h = 0.0
				main._land()
				_next()
		1:
			if main._parked and not mark.has("landed"):
				mark["landed"] = k
			if mark.has("landed") and k == int(mark["landed"]) + 10:
				_put(_hold_spot())
			if mark.has("landed") and k == int(mark["landed"]) + 14:
				ok(_has(main.play.self_items(), "cargo_take"), "TAKE A CRATE in the hold")
				main.play.press("cargo_take")
				ok(cg.carrying() and cg.count("hold") == 3, "one off the stack")
				var ds: Vector2 = cg.drop_spot()
				_put(ds + Vector2(1.5, 1.0))
			if mark.has("landed") and k == int(mark["landed"]) + 18:
				var m := _mk("cargo_camp")
				ok(not m.is_empty() and _has(m["items"], "cargo_drop") and _has(m["items"], "job_unload"), "forest camp: HAND OVER + CAMP HANDS")
				main.play.press("cargo_drop")
				ok(cg.count("done") == 1, "signed for one")
				main.play.press("job_unload")
				ok(cg.count("done") == 4, "the camp's people unload the rest")
			if mark.has("landed") and k == int(mark["landed"]) + 20:
				var jobs = main.play.jobs
				ok(jobs.active.is_empty(), "job done")
				ok(jobs.credits == int(mark["credits"]) + 420 - V3Cargo.HIRE_LOAD - V3Cargo.HIRE_UNLOAD, "paid 420 less the fees (%d cr)" % jobs.credits)
				ok(main.pieces.chunks.has("cargo") and cg._solids.size() == 4, "the crates stand in the camp's pile")
				main.play.save.wipe()
				print("play_cargo_test: %d failed" % fails)
				quit(1 if fails > 0 else 0)
	if f > 3000:
		ok(false, "timed out at stage %d" % stage)
		print("play_cargo_test: %d failed" % fails)
		quit(1)
	return false
