extends SceneTree
## Version 3 gameplay round G3: the pack, the Brask's lockers, suits, load and walking pace, finds, tool jobs on
## town things, chalk marks and beacons, and the save.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_kit_test.gd
var main
var kit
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
	_start({"save": "1", "new": "1", "time_run": "0", "t": "12"})

func _put(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _mk(prefix: String) -> Dictionary:
	for m in main.play.markers():
		if String(m["key"]).begins_with(prefix):
			return m
	return {}

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 20:
				kit = main.play.kit
				ok(kit.pack.count("multitool") == 1 and kit.pack.count("chalk") == 3 and kit.pack.count("beacon") == 1, "starting pack (multitool, 3 chalk, a beacon)")
				ok(absf(kit.speed_factor() - 1.0) < 0.01 and kit.can_run(), "starting kit walks at today's pace")
				# the pump in Halden: tighten its bolts with the multitool
				_put(kit.FIXES["town_pump"]["pos"] + Vector2(0, 1.0))
				mark["credits"] = main.play.jobs.credits
				mark["tie"] = float(main.play.people.by_id["petr"]["tie"])
			if k == 22:
				var m := _mk("fix_town_pump")
				ok(not m.is_empty() and m["items"][0][1] == "tool:town_pump", "the pump shows a wrench icon: TIGHTEN BOLTS")
				var r: String = main.play.press("tool:town_pump")
				ok(kit.working == "town_pump" and main.play.stance() == 1, "working on it, kneeling (%s)" % r)
			if k == 60:
				ok(kit.work_ring() > 0.1 and kit.work_ring() < 1.0, "work ring fills (%.2f)" % kit.work_ring())
			if k == 160:
				ok(kit.working == "" and not kit.fix_broken("town_pump"), "pump mended")
				ok(main.play.jobs.credits == int(mark["credits"]) + 40, "paid 40 cr")
				ok(float(main.play.people.by_id["petr"]["tie"]) > float(mark["tie"]), "Petr is glad")
				ok(_mk("fix_town_pump").is_empty(), "no icon once it is mended")
				# moving stops a tool job
				_put(kit.FIXES["garage_panel"]["pos"])
			if k == 162:
				main.play.press("tool:garage_panel")
				ok(kit.working == "garage_panel", "garage panel job started")
				main._stick_id = 99
				main._stick = Vector2(0.6, 0.0)
			if k == 175:
				main._stick = Vector2.ZERO
				ok(kit.working == "", "walking off stops the job")
				# the Brask's lockers at her ramp
				var rp: Vector3 = kit.ramp()
				_put(Vector2(rp.x + 2.0, rp.z))
			if k == 177:
				ok(not _mk("kit_brask").is_empty(), "LOCKERS icon at the ramp")
				ok(kit.reachable().has("brask_locker"), "lockers in reach")
				var r: String = main.play.press("kit_move:brask_locker:pack:beacon:2")
				ok(kit.pack.count("beacon") == 3, "two beacons into the pack (%s)" % r)
				var inv: Dictionary = main.play.inventory()
				ok(inv["stores"].has("brask_hold") and inv["lockers"].has("helmets"), "inventory lists the hold and the suit locker")
				main.play.press("kit_set:ps")
				ok(kit.gear.sealed(), "spacesuit on and sealed")
				ok(kit.speed_factor() < 0.99, "the suit slows him a little (%.2f)" % kit.speed_factor())
				main.play.press("kit_set:cl")
				main.play.press("kit_strip:helmet")
				main.play.press("kit_strip:gloves")
				ok(not kit.gear.sealed() and kit.gear.worn["top"] == "cl_top", "back in his jacket")
				# the multitool stays aboard: now the tower's leak needs the sealant gun, which is aboard too
				main.play.press("kit_move:pack:brask_locker:multitool:1")
				_put(kit.FIXES["water_tower"]["pos"])
			if k == 179:
				ok(not kit.reachable().has("brask_locker"), "lockers out of reach away from the ship")
				ok(main.play.press("kit_move:brask_locker:pack:multitool:1") == "Out of reach.", "no moving from lockers far away")
				var r: String = main.play.press("tool:water_tower")
				ok(r.contains("aboard"), "the leak needs a tool that is aboard (%s)" % r)
				# heavy load: walking pace drops, then no running
				mark["walk0"] = main.captain.position
				main._stick_id = 99
				main._stick = Vector2(1.0, 0.0)
			if k == 209:
				var d0: float = main.captain.position.distance_to(mark["walk0"])
				mark["d0"] = d0
				main._stick = Vector2.ZERO
				kit.pack.set_kind("frame")
				kit.pack.add("coil", 4)
				kit.pack.add("o2can", 3)
				ok(not kit.can_run() and kit.speed_factor() < 0.9, "overloaded: no running, slower (%.1f kg, %.2f)" % [kit.carried_kg(), kit.speed_factor()])
				mark["walk1"] = main.captain.position
				main._stick = Vector2(-1.0, 0.0)
			if k == 239:
				main._stick = Vector2.ZERO
				var d1: float = main.captain.position.distance_to(mark["walk1"])
				ok(d1 < float(mark["d0"]) * 0.5, "he really walks slower loaded (%.1f m vs %.1f m)" % [d1, float(mark["d0"])])
				kit.pack.take("coil", 4)
				kit.pack.take("o2can", 3)
				kit.pack.set_kind("field")
				ok(kit.can_run(), "load off: he runs again")
				# chalk and beacons
				_put(Vector2(-60, 60))
			if k == 241:
				for i in 9:
					main.play.press("chalk")
				ok(kit.pack.count("chalk") == 2, "one stick of chalk is used up after 8 marks")
				ok(kit.marks.marks.size() == 9 and kit._vis.size() == 9, "9 chalk arrows on the ground")
				var r: String = main.play.press("beacon")
				ok(kit.pack.count("beacon") == 2 and kit.lamps().size() == 1, "beacon down and blinking (%s)" % r)
			if k == 243:
				var b := _mk("beacon_")
				ok(not b.is_empty(), "TAKE THE BEACON icon by it")
				main.play.press(b["items"][0][1])
				ok(kit.pack.count("beacon") == 3 and kit.lamps().is_empty(), "beacon back in the pack")
				main.play.press("beacon")
				# a find: the camp tin in the forest clearing
				_put(kit.FINDS["camp_cache"]["pos"] + Vector2(1.0, 0.0))
				mark["meal"] = kit.pack.count("meal")
			if k == 245:
				var m := _mk("find_camp_cache")
				ok(not m.is_empty() and m["items"][0][1] == "find:camp_cache", "SEARCH by the camp log")
				main.play.press("find:camp_cache")
				ok(kit.pack.count("meal") == int(mark["meal"]) + 2, "two rations found")
				ok(_mk("find_camp_cache").is_empty(), "the tin is empty now")
				# the wreck hatch: pry it with the bar from the ship
				kit.pack.add("pry", 1)
				kit.pack.take("cell", kit.pack.count("cell"))     # the spare torch cell (cave round 8) out: same room as before
				kit.pack.add("water", 3)                          # chalk + magazines stack now (12-24): 3 spaces freed, filled again
				kit.pack.take("hazpack", 1)                       # the packed hazmat suit (12-24) takes a space: out, same room as before
				_put(kit.FINDS["wreck_hatch"]["pos"] + Vector2(1.0, 0.0))
			if k == 247:
				var r: String = main.play.press("tool:wreck_hatch")
				ok(kit.working == "wreck_hatch", "prying the hatch (%s)" % r)
			if k == 360:
				ok(kit.pack.count("patch") == 1 and kit.remain.has("wreck_hatch") and kit.find_ready("wreck_hatch"), "pack full: what does not fit stays in the hatch")
				var m := _mk("find_wreck_hatch")
				ok(not m.is_empty() and m["items"][0][1] == "find:wreck_hatch", "the open hatch is now a plain SEARCH")
				kit.pack.take("water", 3)
				main.play.press("find:wreck_hatch")
				ok(kit.pack.count("coil") == 1 and kit.pack.count("filter") == 1 and not kit.find_ready("wreck_hatch"), "room made: the power coil and filter come out")
				mark["pack"] = kit.pack.store.items.duplicate()
				mark["marks"] = kit.marks.marks.size()
				main.play.save_now()
				_start({"save": "1", "time_run": "0"})
				stage = 1
		1:
			if k == 30:
				kit = main.play.kit
				ok(kit.pack.store.items == mark["pack"], "pack kept in the save")
				ok(kit.marks.marks.size() == int(mark["marks"]) and kit._vis.size() == int(mark["marks"]), "chalk + beacon kept and drawn again")
				ok(not kit.fix_broken("town_pump"), "the pump stays mended")
				ok(not kit.find_ready("wreck_hatch"), "the hatch stays open")
				main.play.save.wipe()
				print("play_kit_test: %d failed" % fails)
				quit(1 if fails > 0 else 0)
	if f > 6000:
		ok(false, "timed out at stage %d" % stage)
		quit(1)
	return false
