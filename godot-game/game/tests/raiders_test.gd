extends SceneTree
## Raider camps (Pip): godot --headless --fixed-fps 60 --path . -s res://tests/raiders_test.gd
var ok := 0
var bad := 0


func check(name: String, cond: bool, note := "") -> void:
	if cond:
		ok += 1
	else:
		bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	run()


func run() -> void:
	var map := PlanetMap.new(7)
	var camp := {}
	var n_h := 0
	var n_c := 0
	for p in map.minor_places():
		if p["kind"] == "outpost" and p["size"] == "camp":
			n_c += 1
			if p.get("hostile", false):
				n_h += 1
				if camp.is_empty():
					camp = p
	check("a third of the camps are raider camps (%d of %d)" % [n_h, n_c], n_h > n_c / 5 and n_h < n_c / 2)
	check("a raider camp is hidden from the charts until found", not PlanetMap.shown(camp))
	PlanetMap.found_hostile[PlanetMap.place_key(camp)] = true
	check("...and shown after", PlanetMap.shown(camp))
	PlanetMap.found_hostile.clear()
	PlanetMain.next_anchor = map.landing_near(camp["pos"] + Vector2(-400, 0))
	var main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
	await frames(30)
	var w: WorldInfo = main.systems.world
	var id := PlanetMap.place_key(camp)
	var local: Vector2 = camp["pos"] - main.place.anchor
	check("the camp is listed as Raiders", w.poi(id).get("faction", "") == "Raiders" and w.poi(id).get("hostile", false))
	check("and not known", not w.poi(id)["known"])
	check("no raiders yet (too far)", main.combat.hostiles.is_empty())
	# a life scan reaches it: from the ship it is x6
	var c := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	var r := w.scan("life", c, Vector2.ZERO, 6.0)
	check("a wide life scan finds the raider camp (%s)" % r["text"], w.poi(id)["known"] and r["text"].contains("raider camp"))
	check("found camps go on the charts for good", PlanetMap.shown(camp))
	# rumour
	var tf: TownFolk = main.folk
	var rum: Array = tf._rumours(local + Vector2(2000, 0))
	check("townsfolk have a raider rumour", rum.any(func(t): return String(t).contains("[raid:")))
	PlanetMap.found_hostile.clear()
	w.poi(id)["known"] = false
	w.found_raiders(id)
	check("a rumour puts the camp on the map", w.poi(id)["known"] and PlanetMap.shown(camp))
	# walk up: raiders appear, flying does not
	main.sky.process_mode = Node.PROCESS_MODE_DISABLED
	main.sky.flying = true
	main.captain.global_position = Vector3(local.x, main.place.height_at(local.x, local.y + 20.0) + 0.3, local.y + 60.0)
	await frames(90)
	check("no raiders while flying over", main.combat.hostiles.is_empty())
	main.sky.flying = false
	main.sky.process_mode = Node.PROCESS_MODE_INHERIT
	await frames(90)
	var hs: Array = main.combat.alive_hostiles()
	check("walking up: three raiders keep the camp (%d)" % hs.size(), hs.size() == 3)
	# the ship rule
	var cap = main.captain
	cap.mode = "ship"
	check("aboard: they cannot see the captain", not main.hostile_can_see_captain())
	var h: Watcher = hs[0]
	h.notice = 0.0
	cap.global_position = h.global_position + Vector3(0, 0, 6)
	await frames(120)
	check("aboard next to a raider: no notice, no shots", h.notice < 0.05 and main.combat.shots.is_empty(), str(h.notice))
	check("the raider is still there", is_instance_valid(h))
	cap.mode = "world"
	main.sky.process_mode = Node.PROCESS_MODE_DISABLED
	main.sky.flying = true
	check("flying: they cannot see the captain", not main.hostile_can_see_captain())
	main.sky.flying = false
	main.sky.process_mode = Node.PROCESS_MODE_INHERIT
	check("on foot: they can", main.hostile_can_see_captain())
	var fwd: Vector3 = -h.global_transform.basis.z
	cap.global_position = h.global_position + fwd * 12.0
	h.beat = [h.global_position]
	await frames(300)
	check("on foot in front of them they notice", h.notice > 0.2 or h.state == "alert", "%s %.2f" % [h.state, h.notice])
	# the map: set a course to the pin
	var mg = main.mobiglas
	mg.open("map")
	await frames(10)
	var app = mg.apps["map"]
	app.set_range(1)
	await frames(5)
	app.pin = w.poi(id)["pos"]
	app._set_course()
	check("Set course points the arrow at the camp", PlanetMain.waypoint.distance_to(camp["pos"]) < 1.0)
	print("RESULT %d ok, %d bad" % [ok, bad])
	quit(1 if bad > 0 else 0)
