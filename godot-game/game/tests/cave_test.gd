extends SceneTree
## Playtest of the generated caves in Halden (Pip): godot --headless --fixed-fps 60 --path . -s res://tests/cave_test.gd [-- seeds=deep_3,small_2]
## For each baked seed: walk in from the open ground through the cave rock's mouth, let the captain walk the
## cave's whole route by himself (every room, every move the seed has), then walk back out into the daylight.
var main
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
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
	run()


func run() -> void:
	await frames(5)
	var cv: CavePlace = main.cave
	var cap = main.captain
	var want: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			want = Array(a.substr(6).split(","))
	check("the cave rock has a mouth on the ground", cv != null and main.place.cave_lip != Vector3.ZERO)
	for sd in cv.seeds:
		var id: String = sd["id"] if sd is Dictionary else str(sd)
		if not want.is_empty() and not want.has(id):
			continue
		main.set_cave_seed(id)
		main.go_to_cave(false)
		await frames(3)
		check(id + ": starts outside in daylight", cap.mode == "world" and cv.fade < 0.05)
		# walk in
		Input.action_press("move_forward")
		var n := 0
		while cap.mode != "cave" and n < 600:
			await process_frame
			n += 1
		check(id + ": walking into the mouth puts him on the cave map", cap.mode == "cave", "%d frames" % n)
		n = 0
		while cv.s < 8.5 and n < 600:
			await process_frame
			n += 1
		Input.action_release("move_forward")
		await frames(60)
		check(id + ": the outside has faded to the cave dark", cv.fade > 0.85, "fade %.2f s %.1f" % [cv.fade, cv.s])
		check(id + ": helmet lamp came on by itself", cv.lamp_k > 0.9)
		# the whole route by himself
		var t: Traverse = cv.trav
		t.way = cv.meta["route"]
		var best := 1e9
		for i in t.way.size():
			var d: float = Vector2(t.way[i][0], t.way[i][1]).distance_to(t.p)
			if d < best:
				best = d
				t.ai = i
		t.auto = true
		var lowest := 99.0
		var stuck := 0.0
		var last := t.p
		var max_stuck := 0.0
		n = 0
		while t.auto and n < 60 * 600:
			await process_frame
			n += 1
			lowest = minf(lowest, t.z)
			if t.p.distance_to(last) < 0.002 and t.mode == "walk":
				stuck += 1.0 / 60.0
				max_stuck = maxf(max_stuck, stuck)
			else:
				stuck = 0.0
			last = t.p
			if cap.mode != "cave":
				break
		var end: Array = t.way[-1]
		check(id + ": walked the whole route", not t.auto and Vector2(end[0], end[1]).distance_to(t.p) < 2.0,
			"%.0f s, ended %.1f m from the end, moves %s" % [n / 60.0, Vector2(end[0], end[1]).distance_to(t.p), str(t.log)])
		check(id + ": never stuck for long", max_stuck < 4.0, "longest stop %.1f s" % max_stuck)
		var deep: float = float(cv.plan.get("depth", 0.0))
		check(id + ": went down into the cave", lowest < -1.0, "lowest %.1f m (plan %.1f)" % [lowest, deep])
		check(id + ": captain stayed on the cave floor in the world", absf(cap.global_position.y - cv.world_of_captain().y) < 0.01)
		# reveal opened where he went, the world rests
		check(id + ": the rest of the world is hidden deep inside", main.ship.visible == false)
		# back out: put him by the mouth, walk out
		cv.start_inside(cap)
		await frames(2)
		Input.action_press("move_back")
		n = 0
		while cap.mode == "cave" and n < 900:
			await process_frame
			n += 1
		Input.action_release("move_back")
		await frames(200)
		check(id + ": walked back out into daylight", cap.mode == "world" and cv.fade < 0.1, "mode %s fade %.2f" % [cap.mode, cv.fade])
		check(id + ": world shown again", main.ship.visible)
		check(id + ": out on the ground, not inside the rock", absf(cap.global_position.y - main.place.height_at(cap.global_position.x, cap.global_position.z)) < 0.4)
	print("cave_test: %d passed, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
