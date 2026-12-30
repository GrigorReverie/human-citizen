extends SceneTree
## conversations with something at stake (V3Story): every node, every reply, no dead ends, words that fit the sheet;
## then the real jobs: the recorder to Juno, Kesh and Rhea, Ruk in town and his arrangement at the camp, the save.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_story_test.gd [-- shot]
var main
var hud
var st: V3Story
var f := 0
var fails := 0
var seen := {}
var ends := {}
var tallest := 0.0
var step := 0
var shots := false
var pic := -1
const PICS := [["juno", ["tale:0"]], ["ruk", ["tale:1"]], ["rhea", ["tale:0"]], ["marlo", ["tale:1"]], ["halvar", []]]

## stills of the four, standing with them (-- shot)
func pictures() -> bool:
	var k := pic / 40
	if k >= PICS.size():
		quit(0)
		return false
	var id: String = PICS[k][0]
	match pic % 40:
		0:
			hud.close_convo()
			fresh()
			if id in ["juno", "ruk"]:
				recorder()
			if id == "ruk":
				st.ruk["folk"]["node"].visible = true
			if id == "rhea":
				st.f["juno"] = "kind"
				if not main.play.jobs.offers.any(func(o): return o["giver"] == "rhea"):
					main.play.jobs.offers.append({"id": "r", "kind": "find", "sub": "", "title": "Find Kesh", "pay": 500, "giver": "rhea", "text": ""})
			main.captain.position = main.play.people.pos_of(pr(id)) + Vector3(1.2, 0, 1.6)
		20:
			main.convo_say("talk:" + id)
			for t in PICS[k][1]:
				main.convo_say(t + ":" + id)
			hud.talk.t = 1000.0
		39:
			shot("who_%d" % k)
	pic += 1
	return false

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func shot(n: String) -> void:
	if shots:
		root.get_texture().get_image().save_png("/tmp/w/%s_%s%d.png" % [n, "b" if OS.get_cmdline_user_args().has("big") else "", int(hud.vsize().x)])

func _initialize():
	shots = OS.get_cmdline_user_args().has("shot")
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "time_run": "0", "save": "0", "at": "70,-30", "wx": "0", "bigtext": "1" if OS.get_cmdline_user_args().has("big") else "0"})
	root.add_child(main)

func pr(id: String) -> Dictionary:
	return main.play.people.by_id[id]

func fresh() -> void:
	var j = main.play.jobs
	st.f = {}
	st.mem = []
	st.used = {}
	st.lvl = V3Story.START.duplicate()
	main.play.flags.erase("kesh_home")
	if not j.active.is_empty():
		if j.active["kind"] == "find":
			j._end_find(false)
		j.active = {}
	j.credits = 1200
	main.play.kit.pack.store.items.clear()
	j._refresh(true)

func recorder() -> void:
	main.play.jobs.active = {"id": "t", "kind": "salvage", "sub": "", "title": "Flight recorder from the wreck", "pay": 260, "giver": "juno", "stage": "carry", "accepted_at": 0.0}

## one whole talk with someone, random taps; true if it ended properly
func walk(id: String, rng: RandomNumberGenerator) -> bool:
	var v: Dictionary = st.opening(pr(id))
	for n in 14:
		if v.is_empty():
			return false
		seen[st.at["node"]] = true
		var info := {"id": id, "name": pr(id)["name"], "role": pr(id)["role"]}
		hud.open_convo(main.captain, v["items"], v["line"], info, {"you": v["you"], "chips": v["chips"]})
		if hud.talk.rows.size() != v["items"].size():
			ok(false, "%s: more than four replies" % st.at["node"])
		tallest = maxf(tallest, hud.talk.rect().size.y)
		if not Rect2(Vector2.ZERO, hud.vsize()).encloses(hud.talk.rect()):
			ok(false, "%s: the sheet leaves the screen %s" % [st.at["node"], hud.talk.rect()])
		var it: Array = v["items"][rng.randi() % v["items"].size()]
		if not String(it[1]).begins_with("tale:"):
			ends[st.at["node"]] = true
			return true
		v = st.press(it[1], pr(id))
	print("  too long: ", st.at["node"])
	return false

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null or main.play == null or not main.play.people._bound or f < 40:
		return false
	st = main.play.story
	step += 1
	if pic >= 0:
		return pictures()
	match step:
		1:
			main.set_process(false)
			st._make_ruk()
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			var bad := 0
			var t0 := Time.get_ticks_msec()
			for run in 700:
				fresh()
				for k in st.lvl:
					st.lvl[k] = rng.randi_range(1, 4)
				var d0: int = main.play.day
				if run % 3 != 0:
					recorder()
					if rng.randf() < 0.3:
						st.f["rhea"] = "calm"
					if rng.randf() < 0.7 and not walk("ruk", rng):
						bad += 1
					if not walk("juno", rng):
						bad += 1
					main.play.jobs.active = {}
				if not walk("marlo", rng):
					bad += 1
				for again in 3:
					if not main.play.jobs.offers.any(func(o): return o["giver"] == "rhea"):
						main.play.jobs.offers.append({"id": "r", "kind": "find", "sub": "", "title": "Find Kesh", "pay": 500, "giver": "rhea", "text": ""})
					if st._first(pr("rhea")) != "" and not walk("rhea", rng):
						bad += 1
					if st._first(pr("juno")) != "" and not walk("juno", rng):
						bad += 1
					if st._first(pr("ruk")) == "ruk_after":
						walk("ruk", rng)
					main.play.day += rng.randi() % 3
				if main.play.jobs.active.get("kind", "") == "find" and not main.play.jobs.kesh.is_empty():
					main.play.jobs.kesh["state"] = "follow"
					(main.play.jobs.kesh["node"] as Node3D).global_position = main.play.people.pos_of(pr("rhea"))
					if not walk("rhea", rng):
						bad += 1
				walk("marlo", rng)
				main.play.day = d0
			ok(bad == 0, "700 runs through Halden, no dead end (%d bad, %d ms)" % [bad, Time.get_ticks_msec() - t0])
			var src := FileAccess.get_file_as_string("res://pixel/play/v3_story.gd")
			var re := RegEx.create_from_string("\\n\\t\\t\"((?:juno|rhea|ruk|marlo)_\\w+)\":")
			var all := {}
			for m in re.search_all(src.substr(src.find("func _node"))):
				all[m.get_string(1)] = true
			var missed := all.keys().filter(func(n): return not seen.has(n))
			ok(missed.is_empty(), "every one of the %d scenes was reached (missed: %s)" % [all.size(), str(missed)])
			print("  tallest sheet %d of %d" % [tallest / V3Style.unit, hud.vsize().y / V3Style.unit])
			hud.close_convo()
			fresh()
			main.play.kit.pack.store.items.clear()
			ok(main.play.people.people.all(func(p): return not V3TalkWindow.face_of(p["id"]).is_empty()), "everyone in town has a portrait (%d)" % main.play.people.people.size())
		2:
			# Juno with the recorder, through the game's own door
			recorder()
			main.convo_say("talk:juno")
			ok(hud.talking() and hud.talk.line.begins_with("You came in from the wreck"), "Juno sees the recorder")
			main.convo_say("tale:0:juno")
			ok(hud.talk.opts["you"][1] == "I found it. I listened to the end.", "what he said stands above her answer")
			var c0: int = main.play.jobs.credits
			main.convo_say("tale:1:juno")
			ok(st.f.get("juno", "") == "kind" and main.play.jobs.credits == c0 + 260 and main.play.jobs.active.is_empty(), "Heart 3 works: paid, the job is done")
			ok(int(st.used.get("heart", 0)) == 1, "and Heart was used")
			hud.close_convo()
			main.convo_say("talk:juno")
			ok(hud.talking() and not hud.talk.line.begins_with("You came in"), "after that she talks like anyone (%s)" % hud.talk.line)
			hud.close_convo()
			# Rhea heard
			if not main.play.jobs.offers.any(func(o): return o["giver"] == "rhea"):
				main.play.jobs.offers.append({"id": "r", "kind": "find", "sub": "", "title": "Find Kesh", "pay": 500, "giver": "rhea", "text": ""})
			main.convo_say("talk:rhea")
			ok(hud.talk.line.begins_with("Juno came past") and String(hud.talk.rows[0][2]) == "You did right by Juno", "Rhea heard about Juno: a new reply (%s)" % hud.talk.rows[0][1])
			main.convo_say("tale:0:rhea")
			ok(main.play.jobs.active.get("kind", "") == "find" and main.play.kit.pack.count("rope") + main.play.kit.rover_box.count("rope") >= 1, "she lends the rope and the job is his")
			ok(main.play.jobs.heard, "the job knows where Kesh went")
			hud.close_convo()
			main.play.jobs.kesh["state"] = "follow"
			(main.play.jobs.kesh["node"] as Node3D).global_position = main.play.people.pos_of(pr("rhea"))
			var c1: int = main.play.jobs.credits
			main.convo_say("job_hand:rhea")
			ok(hud.talk.line.begins_with("Kesh!"), "Kesh home: the hand-over is a scene")
			var last: int = hud.talk.rows.size() - 1
			main.convo_say("tale:%d:rhea" % last)
			ok(main.play.jobs.credits > c1 and main.play.flags.get("kesh_home", false), "paid %d, Kesh is home" % (main.play.jobs.credits - c1))
			hud.close_convo()
			# the crew: Rook beside him says it better
			ok(st.try_out().begins_with("The recorder") and main.play.jobs.active["stage"] == "carry", "the test row puts the recorder in his pack")
			main.captain.position = main.play.people.pos_of(pr("juno")) + Vector3(1.2, 0, 1.6)
			main.captain.visible = true
			var rk: Node3D = main.play.crew.node_of("Rook")
			ok(st.best("mech")["by"] == "", "Rook far off: his own Mechanics")
			var vis := rk.visible
			rk.visible = true
			rk.global_position = main.captain.global_position + Vector3(2, 0, 1)
			ok(st.best("mech") == {"v": 3, "by": "Rook"}, "Rook beside him: Rook's")
			main.convo_say("talk:juno")
			main.convo_say("tale:0:juno")
			ok(hud.talk.rows[0][1] == "Rook, tell her about the seal." and hud.talk.rows[0][2] == "Rook, mechanics\n3 of 3" and hud.talk.rows[0][3] and hud.talk.rows[0][5] == ["Show her it wasn't her seal", "will work", "good"], "the reply asks Rook")
			main.convo_say("tale:0:juno")
			ok(st.f["juno"] == "cleared" and hud.talk.opts["you"][0] == "Rook", "Rook says it, and it works")
			hud.close_convo()
			rk.visible = vis
			for id in main.ui_test_rows().map(func(r): return r["id"]).filter(func(i): return i == "t_skills"):
				main.ui_device_press(id)
			main.ui_device_press("t_skill=mech")
			ok(st.lvl["mech"] == 2 and main.ui_test_rows().any(func(r): return r["id"] == "t_skill=mech" and r["value"] == "2 of 4"), "his skills can be changed in the wrist device")
			# the save
			var sv = JSON.parse_string(JSON.stringify(st.save_state()))
			var s2 := V3Story.new()
			s2.load_state(sv)
			ok(s2.f.get("juno", "") == "cleared" and s2.mem.size() == st.mem.size(), "the save keeps what happened")
			s2.free()
			# the arrangement
			var cb = main.play.combat
			st.f["scour"] = "pact"
			st.f["scour_until"] = main.play.day + 7
			ok(st.scour() == "pact", "the arrangement stands")
			main.play.day += 8
			ok(st.scour() == "", "and runs out after a week")
			main.play.day -= 8
			cb.fought = true
			st._process(0.03)
			ok(st.scour() == "angry", "drawing on them breaks it")
			cb.fought = false
			print("DONE fails=%d" % fails)
			if not shots:
				quit(1 if fails > 0 else 0)
			main.set_process(true)
			fresh()
			main.play.day = 1
			pic = 0

	return false
