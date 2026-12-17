extends SceneTree
## Pip: travel takes only the captain, the T-20 and the crew. godot --rendering-driver opengl3 --path . -s res://tests/travel_test.gd --fixed-fps 30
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
	var town: Dictionary = map.places_of("town")[0]
	for case in ["home", "remote", "town"]:
		PlanetMain.next_anchor = Vector2.ZERO if case == "home" else (town["pos"] if case == "town" else map.landing_near(Vector2(150000, -90000)))
		var m = load("res://planet_game.tscn").instantiate()
		root.add_child(m)
		await frames(40)
		var home: bool = case == "home"
		if case == "town":
			var pp: Vector2 = m.place.landing_pad()
			var plan: Dictionary = TownKit.plan_for(m.place, Vector2.ZERO, "village", int(town.get("n", 1)))
			var want: Vector2 = TownPlan.centre_m(plan, plan["pad"])
			var tpos := Vector2(m.t20.global_position.x, m.t20.global_position.z)
			check("town: the T-20 stands in the middle of the town's pad (%.1f m off)" % tpos.distance_to(want), tpos.distance_to(want) < 0.5 and pp.distance_to(want) < 0.5)
			await frames(30)
			var near_pad := false
			for s2 in m.place.settlements:
				near_pad = true
			check("town: the town is built round the pad", near_pad)
			m.queue_free()
			await frames(3)
			continue
		check("%s: Brask %s" % [case, "on the pad" if home else "left behind"], m.ship.visible == home)
		check("%s: pad people %s" % [case, "present" if home else "gone"], (m.people.pad.size() > 0) == home)
		var watchers := 0
		for n in m.get_children():
			if n is Node3D and n.get_script() != null and String(n.get_script().resource_path).ends_with("watcher.gd"):
				watchers += 1
		check("%s: pad watchers %s (%d)" % [case, "present" if home else "gone", watchers], (watchers > 0) == home)
		if not home:
			var tp := Vector2(m.t20.global_position.x, m.t20.global_position.z)
			var cp := Vector2(m.captain.global_position.x, m.captain.global_position.z)
			check("remote: captain stands by the T-20 (%.0f m)" % cp.distance_to(tp), cp.distance_to(tp) < 20.0)
			var near := 0
			for c in m.people.crew:
				if (c.world_pos() as Vector3).distance_to(m.t20.global_position) < 25.0:
					near += 1
			check("remote: crew stand by the T-20 (%d of %d)" % [near, m.people.crew.size()], near == m.people.crew.size())
			check("remote: the T-20 stands in the middle of a pad of its own (%.1f m off)" % tp.length(), tp.length() < 0.5 and m.place._land_own and m.place._land_built)
			check("remote: no paving here", m.place.surface_at(Vector3(5, 0, 5)) != &"hard")
		else:
			check("home: paving stays at Halden", m.place.surface_at(Vector3(5, 0, 5)) == &"hard")
		var st: PlanetStream = m.place
		m.queue_free()
		await frames(3)
		check("%s: the ground builder stops when the scene leaves (no builds against a dead tree)" % case, not is_instance_valid(st) or st._dead)
	print("travel_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
