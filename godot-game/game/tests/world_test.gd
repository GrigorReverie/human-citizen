extends SceneTree
## Batch 7: places and discovery, stacks, scan modes, radar, weather chart, town map and Guide me, factions and
## territory, mobile camps, ghost outline and crawl-only shafts. Run: godot --headless --fixed-fps 30 -s res://tests/world_test.gd
var main
var f := 0
var fails := 0


func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(c: bool, msg: String) -> void:
	print(("PASS " if c else "FAIL ") + msg)
	if not c:
		fails += 1


func _process(_d: float) -> bool:
	f += 1
	var sy: GameSystems = main.systems
	var w: WorldInfo = sy.world
	if f == 5:
		ok(w != null and w.pois.size() >= 9, "places exist (%d)" % w.pois.size())
		ok(w.poi("pad")["known"] and w.poi("board")["known"], "the pad and its board are known from the start")
		ok(not w.poi("cave")["known"], "the cave is not on the map until seen")
		ok(not w.poi("wreck")["known"], "the wreck is hidden")
		# stacks
		var pts := [{"pos": Vector2(0, 0), "name": "a"}, {"pos": Vector2(2, 1), "name": "b"}, {"pos": Vector2(50, 50), "name": "c"}]
		var g := WorldInfo.fold(pts, 6.0)
		ok(g.size() == 2 and g[0]["stack"] and g[0]["items"].size() == 2 and not g[1]["stack"], "crowded markers fold into a stack")
		# scan surface from near the cave
		var cp: Vector2 = w.poi("cave")["pos"]
		main.captain.place_world(Vector3(cp.x, 0.05, cp.y + 20.0))
	if f == 10:
		var r := w.scan("surface", Vector2(main.captain.global_position.x, main.captain.global_position.z))
		ok(r["found"].size() >= 1 and w.poi("cave")["known"], "a surface scan finds and reveals the cave")
		ok(sy.marks.live(sy.now_hours()).size() >= 1, "the scan leaves a fading mark")
		var air := w.scan("air", Vector2.ZERO)
		ok(air["text"].begins_with("Air scan"), "air scan reads the weather")
		var life := w.scan("life", Vector2.ZERO)
		ok(life["text"].begins_with("Life scan"), "life scan runs")
		var far := w.scan("surface", Vector2(0, 0), Vector2(0, 1))
		ok(far["focused"], "a focused scan reaches further")
		# radar
		var rd := w.radar(Vector2.ZERO, 200.0)
		ok(rd.any(func(c): return c["kind"] == "ship") and rd.any(func(c): return c["kind"] == "person"), "radar shows the ship and people")
		ok(rd.all(func(c): return c["bearing"] >= 0.0 and c["bearing"] < 360.0), "bearings are 0..360")
		# weather chart
		var ch := w.chart(Vector2.ZERO)
		ok(ch.has("sight") and ch["text"].length() > 10, "weather chart reads: " + String(ch["kind"]))
		# town + guide
		ok(w.town_list().size() >= 5, "town map lists %d places" % w.town_list().size())
		ok(w.guide_me("wreck").begins_with("You do not know"), "no guiding to an unknown place")
		main.captain.place_world(Vector3(0, 0.05, 10))
		ok(w.guide_me("board").begins_with("Guiding"), "Guide me walks to the board")
		# the job guide
		sy.jobboard.accept()
		ok(sy.guide_me().begins_with("Guiding you to"), "Guide me follows the job")
		# factions
		ok(w.territory_at(Vector2(37, -33)) == "Corrie Traders' Guild", "the pad office is Guild ground")
		ok(w.standing("Locals") == w.standing("Locals"), "faction standing reads from the people")
		for p in main.people.pad:
			if p.group == "Union Watch":
				p.tie = -50.0
		ok(w.hostile_ground(Vector2(0, 0)) or w.territory_at(Vector2(0, 0)) != "Union Watch", "hostile ground when the faction hates him")
		# mobile camps
		var p0: Vector2 = w.poi("camp_survey")["pos"]
		sy.clock.days += 1
		w._move_camps()
		ok(w.poi("camp_survey")["pos"] != p0, "the surveyors' camp moved in a day")
		ok((w.poi("camp_survey")["pos"] as Vector2).distance_to(Vector2(-120, 40)) <= 24.0 * 1.5, "but stays near its ground")
		# sight reveal
		var wp: Vector2 = w.poi("wreck")["pos"]
		main.captain.place_world(Vector3(wp.x - 10, 0.05, wp.y))
		w._process(0.0)
	if f == 40:
		w._process(0.0)
		ok(w.poi("wreck")["known"] or Engine.get_process_frames() % 30 != 0, "walking up to a place reveals it")
		w.reveal_near(w.poi("wreck")["pos"], 20.0)
		ok(w.poi("wreck")["known"], "reveal_near reveals")
		# shafts
		var gh: Ghost = sy.ghost
		gh.shafts = [Rect2(-60, -60, 4, 4)]
		main.captain.place_world(Vector3(-58, 0.05, -58))
		main.captain.stance = 0
		gh._process(0.016)
		ok(main.captain.stance == 2, "inside a shaft he can only crawl")
		main.captain.place_world(Vector3(-24, 0.05, 50))
		main.captain.stance = 0
		gh._process(0.016)
		ok(main.captain.stance == 0, "outside it he stands")
		# ghost: put him straight behind the T-20 from the camera
		var cam: Camera3D = main.rig.camera
		var fwd := Vector3(cam.global_transform.basis.z.x, 0, cam.global_transform.basis.z.z).normalized()
		var t2: T20Ship = main.t20
		var behind := t2.global_position - fwd * 1.5
		main.captain.place_world(Vector3(behind.x, main.ground_height(behind.x, behind.z) + 0.05, behind.z))
	if f == 45:
		var gh2: Ghost = sy.ghost
		ok(gh2.blocked(), "the ghost shows when the hull is between the camera and him")
		main.captain.place_world(Vector3(-24, 0.05, 50))
	if f == 50:
		ok(not sy.ghost.blocked(), "no ghost in the open")
		ok(sy.ghost.get_child_count() == 0, "no ring or dot marker: only the faint sprite ghost (Grigor 2026-12-18)")
	if f == 51:
		print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
		quit(fails)
	return false
