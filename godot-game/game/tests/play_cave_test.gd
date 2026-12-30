extends SceneTree
## Version 3 gameplay G5 cave rules in Lowhollow (the butte cave): no signal under the rock, cave air, the crawl
## (crouch, slow, no frame pack, a find at its end), the pit (rope rig, climb down to the drop bag, slip when hurt,
## take the rope back), a hand lamp set down and picked up, the crystal seam, the cave sounds and the save.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_cave_test.gd
var main
var cv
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
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _keys() -> Array:
	return main.play.markers().map(func(m): return m["key"])

func _items(key: String) -> Array:
	for m in main.play.markers():
		if m["key"] == key:
			return m["items"].map(func(i): return i[1])
	return []

func _next(n := 1) -> void:
	stage += n
	t0 = f

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 12:
				cv = main.play.cave
				ok(cv != null and not cv.spec().is_empty(), "the cave rules see the world's cave (scatter.cave)")
				var kit = main.play.kit
				ok(kit.FINDS.has("cave_crawl") and kit.FINDS.has("cave_seam") and kit.FINDS.has("cave_pit"), "three cave finds: crawl end, crystal seam, pit bottom")
				ok(not main._solid(Vector3(cv.crawl_end().x, 0, cv.crawl_end().y)), "the crawl's end is on the cave floor")
				ok(not main._solid(Vector3(cv.pit_lip().x, 0, cv.pit_lip().y)), "the pit's lip is on the cave floor")
				ok(not main._solid(Vector3(cv.seam().x, 0, cv.seam().y)), "the crystal seam can be reached")
				mark["temp_out"] = main.play.body.temp()
				ok(not cv.inside and cv.signal_ok(), "outside the cave: signal")
				_put(V3Cave.pt(1, 16))
				_next()
		1:
			if k == 20:
				ok(cv.inside, "in the main chamber: inside the cave")
				ok(cv.entered_h >= 0.0 and main.play.world.known.has("cave"), "walking in finds Lowhollow")
				ok(main.play.world.scan()["text"] == V3Cave.NO_SIGNAL, "device scan: no signal under the rock")
				ok(main.play.world.radar().is_empty(), "radar: nothing under the rock")
				ok(main.play.press("guide:cave") == V3Cave.NO_SIGNAL, "no waypoints inside")
				ok(absf(main.play.body.temp() - V3Cave.AIR_C) < 0.01 and mark["temp_out"] > 25.0, "cave air 14 C (outside %.0f C at 2 pm)" % mark["temp_out"])
				ok(main.play.sound._in_cave, "the sound knows he is in the cave (drips, cave air)")
				ok(not cv.in_crawl and main.play.stance() == 0, "the chamber is not the crawl: he stands")
				# a hand lamp set down
				var pack = main.play.kit.pack
				var had: int = pack.count("lamp")
				ok(had >= 1, "the start kit has a hand lamp")
				var lit0: int = cv.lamps().size()          # (the daylight at the mouth counts too)
				main.play.press("lamp_set")
				ok(pack.count("lamp") == had - 1 and cv.lamps_down.size() == 1 and cv.lamps().size() == lit0 + 1, "SET DOWN LAMP: on the ground, lit")
				ok(main.play.lamps().size() >= 1 and _keys().has("lamp_0"), "the lamp lights the glow pass and has a TAKE icon")
				main.play.press("lamp_take:0")
				ok(pack.count("lamp") == had and cv.lamps_down.is_empty(), "TAKE LAMP: back in the pack")
				# the crawl
				_put(V3Cave.pt(7.6, 11.0))
				_next()
		2:
			if k == 6:
				ok(cv.in_crawl, "in the dead-end crawl")
				ok(main.play.stance() == 1 and not main.play.can_run(), "the crawl: crouched, no running")
				ok(absf(cv.speed_factor() - V3Cave.CRAWL_SPEED) < 0.01, "the crawl is slow")
				ok(_keys().has("find_cave_crawl"), "something at the crawl's end")
				var before: int = main.play.kit.pack.count("o2can")
				main.play.press("find:cave_crawl")
				main.auto_finish()
				ok(main.play.kit.pack.count("o2can") == before + 1, "the crawl's end: an old air can")
				var room := Vector3(V3Cave.pt(3.0, 14.8).x, 0, V3Cave.pt(3.0, 14.8).y)
				var into := Vector3(V3Cave.pt(7.0, 11.5).x, 0, V3Cave.pt(7.0, 11.5).y)
				ok(not cv.crawl_at(Vector2(room.x, room.z)) and cv.crawl_at(Vector2(into.x, into.z)), "test points: room and crawl")
				ok(cv.step(room, into) == into, "a day pack goes into the crawl")
				main.play.kit.pack.set_kind("frame")
				ok(cv.step(room, into) == room, "the expedition frame will not")
				main.play.kit.pack.set_kind("day")
				_put(cv.pit_lip())
				_next()
		3:
			if k == 6:
				ok(not cv.in_crawl and main.play.stance() == 0, "out of the crawl: standing again")
				ok(_keys().has("cave_pit") and _items("cave_pit").has("cave_rig"), "at the pit's lip: RIG ROPE")
				ok(not _keys().has("find_cave_pit"), "the pit's bottom has no icon from the top")
				ok(_keys().has("find_cave_seam"), "the crystal seam shows from the back chamber")
				var pack = main.play.kit.pack
				pack.take("rope", pack.count("rope"))
				ok(main.play.press("cave_rig").begins_with("A pit"), "no rope: not without one")
				pack.add("rope", 1)
				main.play.press("cave_rig")
				ok(cv.doing == "rig" and main.play.stance() == 1, "rigging: he kneels at the lip")
				_next()
		4:
			if k == 100:
				ok(cv.rigged and main.play.kit.pack.count("rope") == 0 and cv._rope_node != null, "the rope is tied off and hangs in the pit")
				ok(_items("cave_pit").has("cave_climb") and _items("cave_pit").has("cave_rope_take"), "CLIMB DOWN and TAKE ROPE")
				mark["sample"] = main.play.kit.pack.count("sample")
				mark["med"] = main.play.kit.pack.count("medkit")
				main.play.press("cave_climb")
				var p0: Vector3 = main.captain.position
				ok(cv.step(p0, p0 + Vector3(2, 0, 0)) == p0, "on the rope he stays at the lip")
				_next()
		5:
			if k == 230:
				ok(cv.doing == "" and cv.climbed, "down and back up")
				ok(main.play.kit.pack.count("sample") == mark["sample"] + 2 and main.play.kit.pack.count("medkit") == mark["med"] + 1, "the drop bag at the bottom: samples + med kit")
				ok(main.play.body.injury == &"", "a sound leg and a light pack: no slip")
				main.play.body.injury = &"leg"
				mark["hp"] = main.play.body.hp
				main.play.press("cave_climb")
				_next()
		6:
			if k == 230:
				ok(main.play.body.hp < mark["hp"], "a hurt leg on the rope: he slips and is hurt")
				main.play.body.injury = &""
				main.play.press("cave_rope_take")
				ok(not cv.rigged and main.play.kit.pack.count("rope") == 1 and cv._rope_node == null, "TAKE ROPE: coiled back into the pack")
				main.play.press("cave_rig")
				_next()
		7:
			if k == 100:
				main.play.press("lamp_set")
				var c: Dictionary = main.play.save.sections["cave"][0].call()
				ok(c.get("rigged", false) and c.get("climbed", false) and c.get("lamps", []).size() == 1, "the save keeps the rope, the climb and the lamp")
				cv.load_state({"entered_h": 3.0, "rigged": false, "climbed": false, "lamps": []})
				ok(not cv.climbed and cv.lamps_down.is_empty(), "load restores")
				_put(V3Cave.pt(-12, -9))
				_next()
		8:
			if k == 10:
				ok(not cv.inside and cv.signal_ok(), "back out in the valley: signal again")
				ok(main.play.world.scan()["text"] != V3Cave.NO_SIGNAL, "the scan works outside")
				print("DONE fails=%d" % fails)
				print("play_cave_test: %d failed" % fails)
				quit(1 if fails > 0 else 0)
	return false
