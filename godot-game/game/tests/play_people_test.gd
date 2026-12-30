extends SceneTree
## Version 3 gameplay round G2: Halden's people (names, talk, ask around, clues, greetings, going home at night),
## the job board (haul to the forest camp, find Kesh), crew orders (follow, call away team, roster) and the save.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_people_test.gd
var main
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var heard := []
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

func _put(x: float, z: float) -> void:
	main.captain.position = Vector3(x, main.ground.height_at(x, z), z)

func _person(id: String) -> Dictionary:
	return main.play.people.by_id.get(id, {})

func _mk(key: String) -> Dictionary:
	for m in main.play.markers():
		if m["key"] == key:
			return m
	return {}

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 20:
				var pp = main.play.people
				ok(pp.people.size() >= 12, "townsfolk have names (%d)" % pp.people.size())
				for id in ["senna", "juno", "rhea", "ivo", "marlo"]:
					ok(pp.by_id.has(id), "%s is in town" % id)
				main.play.said.connect(func(w, n, t): heard.append([n, t]))
				var sp: Vector3 = main.play.people.pos_of(_person("senna"))
				_put(sp.x + 1.5, sp.z + 1.0)
			if k == 24:
				var m := _mk("person_senna")
				ok(not m.is_empty() and m["items"][0][1] == "talk:senna", "Senna has a talk icon with TALK first")
				ok(main.play.person_items(main.play.people.node_of(_person("senna"))).size() >= 2, "hold ring on Senna found by her node")
				main.play.press("talk:senna")
				ok(heard.size() > 0 and heard[-1][0] == "Senna", "Senna speaks (%s)" % (str(heard[-1]) if heard.size() > 0 else "-"))
				ok(_person("senna")["met"] and float(_person("senna")["tie"]) >= 3.0, "first talk: met, tie up (%.1f)" % float(_person("senna")["tie"]))
				var before: int = main.play.people.clues_known.size()
				main.play.press("ask:senna")
				ok(main.play.people.clues_known.size() == before + 1, "asking around gives a clue (%s)" % str(main.play.people.clues_known))
				ok(main.play.journal()["clues"].size() == before + 1, "the clue is in the journal")
				# the board
				_put(V3Jobs.BOARD.x, V3Jobs.BOARD.y + 1.0)
			if k == 28:
				var b := _mk("job_board")
				ok(not b.is_empty() and b["items"].size() == 3, "job board with three offers")
				var hi := -1
				for i in main.play.jobs.offers.size():
					if main.play.jobs.offers[i]["kind"] == "haul":
						hi = i
				ok(hi >= 0, "a haul is on the board")
				main.play.press("job_take:%d" % hi)
				ok(main.play.jobs.active.get("kind", "") == "haul", "haul taken")
				mark["credits"] = main.play.jobs.credits
				# to the ship's ramp
				_put(main._ship_at.x - 28.0, main._ship_at.z + 4.0)
			if k == 32:
				ok(main.play.cargo.count("stack") == 4, "four crates by the pad's cargo netting (round G8: real crates; HIRE HANDS loads them)")
				main.play.press("job_load")
				ok(main.play.jobs.active["stage"] == "aboard", "crates aboard")
				main._take_off(true)
			if k == 40:
				main.core.pos = ValleyMap.CLEARING + Vector2(-6, 4)
				main.core.h = 0.0
				main._land()
				stage = 1
		1:
			if main._parked and not mark.has("landed"):
				mark["landed"] = k
			if mark.has("landed") and k == int(mark["landed"]) + 10:
				ok(Vector2(main._ship_at.x, main._ship_at.z).distance_to(ValleyMap.CLEARING) < V3Jobs.CAMP_NEAR, "landed in the forest clearing")
				ok(main.play.cargo.count("hold") == 4, "four crates in her hold in the clearing (the camp's hands unload them)")
				main.play.press("job_unload")
				ok(main.play.jobs.active.is_empty() and main.play.jobs.credits > int(mark["credits"]), "paid (%d -> %d cr)" % [mark["credits"], main.play.jobs.credits])
				ok(float(_person("senna")["tie"]) > 10.0, "the giver's tie grows (%.1f)" % float(_person("senna")["tie"]))
				# find Kesh: put the job on the board and take it
				main.play.jobs.offers.append({"id": "t_find", "kind": "find", "sub": "", "title": "Find Kesh the surveyor", "pay": 500, "giver": "rhea", "text": ""})
				main.play.press("job_take:%d" % (main.play.jobs.offers.size() - 1))
				ok(not main.play.jobs.kesh.is_empty(), "Kesh is out by the cave")
				ok(main.play.people.extra_lines.has("lio"), "townsfolk have rumours about her")
				var kp: Vector3 = main.play.jobs.kesh["node"].global_position
				_put(kp.x + 2.0, kp.z + 1.5)
				stage = 2
				t0 = f
		2:
			if k == 4:
				var km := _mk("job_kesh")
				ok(not km.is_empty() and km["items"].any(func(i): return i[1] == "job_follow"), "COME WITH ME on Kesh")
				main.play.press("job_follow")
				ok(main.play.jobs.kesh["state"] == "follow", "Kesh follows")
				main._stick_id = 99
				main._stick = Vector2(-0.7, 0.0)
			if k == 120:
				main._stick = Vector2.ZERO
				var kd: float = main.play.jobs.kesh["node"].global_position.distance_to(main.captain.global_position)
				ok(kd < 6.0, "Kesh keeps up behind him (%.1f m)" % kd)
				# home to Rhea (walking 500 m takes a while: carry them both there)
				var rp: Vector3 = main.play.people.pos_of(_person("rhea"))
				_put(rp.x + 1.6, rp.z + 1.0)
				var kn: Node3D = main.play.jobs.kesh["node"]
				kn.global_position = main.captain.global_position + Vector3(1.5, 0, 1.0)
			if k == 126:
				var items: Array = main.play.people.items_for(_person("rhea"))
				var has := false
				for it in items:
					if it[1] == "job_hand:rhea":
						has = true
				ok(has, "Rhea: KESH IS HERE")
				main.play.press("job_hand:rhea")
				ok(main.play.flags.get("kesh_home", false) and main.play.jobs.kesh["state"] == "town", "Kesh safe with Rhea, job paid")
				# crew: Rook by the rover
				var rn: Node3D = main.play.crew.node_of("Rook")
				ok(rn != null, "Rook is out with the rover")
				_put(rn.global_position.x + 1.5, rn.global_position.z + 1.0)
				stage = 3
				t0 = f
		3:
			if k == 4:
				ok(not _mk("crew_Rook").is_empty(), "crew icon on Rook")
				main.play.press("crew:follow:Rook")
				ok(main.rover.crew["Rook"]["state"] == "order", "Rook takes the order")
				mark["rook0"] = main.play.crew.node_of("Rook").global_position
				main._stick_id = 99
				main._stick = Vector2(0.0, -0.8)
			if k == 150:
				main._stick = Vector2.ZERO
				var rn: Node3D = main.play.crew.node_of("Rook")
				ok(rn.global_position.distance_to(main.captain.global_position) < 6.0, "Rook follows (%.1f m behind)" % rn.global_position.distance_to(main.captain.global_position))
				main.play.press("crew_all:come")
				ok(main.play.crew.orders.size() == 5, "call away team: all five come")
				ok(main.play.crew.roster().size() == 7, "roster lists the whole crew")
			if k == 300:
				var all_near := true
				for n in ["Rook", "Kaia", "Mira"]:
					if main.play.crew.node_of(n).global_position.distance_to(main.captain.global_position) > 5.0:
						all_near = false
				ok(all_near, "the away team gathers round him")
				# night: the walkers go home, the watch stays
				main.hour = 23.0
			if k == 304:
				ok(not main.play.people.shown(_person("wenna")), "walkers home at night")
				ok(main.play.people.shown(_person("rhea")) or not main.folk.awake, "the watch guard keeps her post")
				main.play.save_now()
				mark["tie"] = float(_person("senna")["tie"])
				mark["credits"] = main.play.jobs.credits
				_start({"save": "1", "time_run": "0"})
				stage = 4
		4:
			if k == 30:
				ok(absf(float(_person("senna")["tie"]) - float(mark["tie"])) < 0.5, "ties kept in the save (%.1f)" % float(_person("senna")["tie"]))
				ok(main.play.jobs.credits == int(mark["credits"]), "credits kept")
				ok(main.play.flags.get("kesh_home", false), "story flag kept")
				ok(main.play.crew.orders.size() == 5, "crew orders kept")
				main.play.save.wipe()
				print("play_people_test: %d failed" % fails)
				quit(1 if fails > 0 else 0)
	if f > 6000:
		ok(false, "timed out at stage %d" % stage)
		quit(1)
	return false
