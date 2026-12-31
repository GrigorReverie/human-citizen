extends SceneTree
## Whom he meets between the towns (V3Encounters): not in a town, not too often, out of sight when it begins; a driver who
## needs help, the talk, the work, thanks and off again; somebody on foot in the open; the save.
## godot --headless --fixed-fps 30 --path . -s res://tests/v3_encounters_test.gd
var bad := 0
var main
var en: V3Encounters


func ok(v: bool, what: String) -> void:
	print("PASS " if v else "FAIL ", what)
	bad += 0 if v else 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


## a spot d metres off the road, beside where a round is `s` metres along
func beside(way: FollowRoad, s: float, d: float) -> Vector2:
	return way.at(s) + (way.at(s + 2.0) - way.at(s - 2.0)).normalized().orthogonal() * d


func stand(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
	en._p = p


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "save": "0", "time_run": "0", "wx": "0"})
	root.add_child(main)
	while main.play == null or not main.play.people._bound:
		await process_frame
	await frames(20)
	en = main.play.encounters
	var tr: Traffic = main.land.traffic
	seed(5)
	var few := OS.get_cmdline_user_args().has("few")      # one of each kind only
	en._rng.seed = 5
	for k in RoadKits.KITS:
		ok(not k.has("ride") or not tr.round_of(k["ride"]).is_empty(), "%s: %s" % [k["id"], k.get("ride", "on foot")])
		for e in k.get("props", []):
			ok(not main.pieces.piece(e[0]).is_empty(), "%s: %s is in the library" % [k["id"], e[0]])
		ok(FolkLooks.WARDROBE["tessaly"]["looks"][k["look"]][0] == k["sex"], "%s: clothes that fit" % k["id"])
	en.gone = 9999.0
	en.idle_s = 999.0
	await frames(40)
	ok(en.cur.is_empty(), "nobody turns up in Halden's own streets")

	# along the road, somebody needs a hand
	var road: PackedVector2Array = tr.roads.between("halden", "w_dunecamp")
	for kit in RoadKits.KITS.filter(func(k): return k.has("ride") and (not few or k["id"] in ["dov", "tarek", "huck"])):
		en.cur = {}
		en.next = INF
		main.opts["enc"] = kit["id"]
		var r := tr.round_of(kit["ride"])
		var way: FollowRoad = r["way"]
		var found := false
		for i in 40:                                   # walk its round until there is a fitting stretch ahead
			var s := way.length * (0.1 + i * 0.02)
			var h := way.at(s)
			if V3Encounters.town_near(h, 200.0) != "":
				continue
			way.s = fposmod(s + way.length * 0.5, way.length)
			en._dir = (way.at(s + 3.0) - h).normalized()
			stand(h)
			if en._break_down(kit, h):
				found = true
				break
		main.opts.erase("enc")
		ok(found and r["broken"], "%s breaks down" % kit["name"])
		if not found:
			continue
		var d: float = main.captain.position.distance_to(Vector3(en.cur["at"].x, main.captain.position.y, en.cur["at"].y))
		ok(d > 120.0 and d < 240.0, "ahead of him, out of sight (%d m)" % d)
		ok(V3Encounters.town_near(en.cur["at"], 100.0) == "", "and in no town")
		await frames(5)
		var at: Vector2 = way.place()
		stand(at + Vector2(3, 9))
		for i in 60:
			await process_frame
			if en.cur.has("f"):
				break
		var up: bool = en.cur.has("f") and r["truck"] != null and en.cur["f"]["node"].visible
		ok(up, "the pickup is there and somebody by it")
		if not up:
			continue
		var fp: Vector2 = en.cur["f"]["p"]
		ok(not r["truck"].blocks(Vector3(fp.x, 0, fp.y)) and fp.distance_to(at) < 5.0, "beside it, not in it")
		await frames(30)
		ok(way.place().distance_to(at) < 0.01, "it goes nowhere")
		var pr: Dictionary = main.play.people.by_id[kit["id"]]
		var v: Dictionary = main.play.story.opening(pr)
		ok(v["items"].size() >= 2, "%s: %s | %s" % [kit["name"], v["line"], str(v["items"].map(func(q): return q[2]))])
		if kit["id"] in ["huck", "calla"]:              # half way through, the save
			var sv: Dictionary = JSON.parse_string(JSON.stringify(en.save_state()))
			en.load_state(sv)
			await frames(10)
			ok(en.cur.get("id", "") == kit["id"] and en.cur.has("f") and way.place().distance_to(at) < 0.6, "still there after a save")
		var pay0: int = main.play.jobs.credits
		main.play.story._do([["ev", "fix"]], pr)
		await frames(20)
		ok(en.cur["f"]["role"] == "kneel", "hands on it")
		for i in 30 * 40:
			await process_frame
			if en.cur.get("st", "") == "done":
				break
		ok(en.cur.get("st", "") == "done" and main.play.story.f[kit["id"] + "_st"] == "ok" and main.play.jobs.credits - pay0 == int(kit.get("pay", 0)), "it runs, and he is thanked")
		ok(not main.play.people.by_id.has(kit["id"]), "back in at the wheel")
		stand(beside(way, way.s, 11.0))
		await frames(30 * 12)
		if way.place().distance_to(at) < 25.0:
			print("  stuck: room ", tr.room(r), " held ", way.held, " waiting ", way.waiting, " aim ", way.aim, " side ", way.side, " s ", way.s, " cur ", en.cur, " who ", tr._who(r).filter(func(o): return o[0].distance_to(way.place()) < 20.0).map(func(o): return [o[0] - way.place(), o[1]]))
		ok(way.place().distance_to(at) > 25.0, "and off down the road (%d m)" % way.place().distance_to(at))

	# whom he helped knows him again; whoever he holds up says so
	var heard := []
	main.play.people.said.connect(func(_w, n, t): heard.append([n, t]))
	var hk := RoadKits.kit("huck")
	var hr := tr.round_of(hk["ride"])
	en._said.clear()
	var hs: float = hr["way"].length * 0.3
	hr["way"].s = hs
	hr["way"].waiting = 0.0
	stand(beside(hr["way"], hs + 60.0, 8.0))
	await frames(30 * 8)
	ok(heard.any(func(e): return e[1] == hk["by"]), "Huck calls out as he goes by")
	stand(hr["way"].at(hr["way"].s + 30.0))
	hr["honk"] = 0.0
	await frames(30 * 12)
	ok(heard.any(func(e): return e[1] == hk["held"]), "and says what he thinks of being held up")

	# passed by: somebody else stops for them
	en.cur = {}
	var saska := RoadKits.kit("saska")
	var sr := tr.round_of(saska["ride"])
	for i in 40:
		var h2: Vector2 = sr["way"].at(sr["way"].length * (0.15 + i * 0.02))
		stand(h2)
		en._dir = Vector2.ZERO
		if V3Encounters.town_near(h2, 200.0) == "" and en._break_down(saska, h2):
			break
	await frames(3)
	stand(en.cur["at"] + Vector2(900, 0))
	await frames(6)
	ok(en.cur.is_empty() and not sr["broken"], "he went on: they are not left there for good")

	# on foot in the open
	for kit in RoadKits.KITS.filter(func(k): return not k.has("ride")):
		en.cur = {}
		var got := false
		for i in 60:
			var h3 := Vector2(900 + 37 * i, -900 - 61 * i)
			if V3Encounters.town_near(h3, 200.0) != "":
				continue
			stand(h3)
			en._dir = Vector2.ZERO
			if not en._camp(kit, h3):
				continue
			var c: Vector2 = en.cur["at"]
			stand(c + Vector2(0, 60))
			await frames(90)
			if en.cur.get("set", false):
				got = true
				break
		ok(got, "%s sits out there" % kit["name"])
		if not got:
			continue
		var q: Vector2 = en.cur["at"]
		ok(tr.roads.off(q) > 10.0 and main.walker().open(Vector3(q.x, 0, q.y + 2.0)), "off the road, room to walk up")
		stand(q + Vector2(0, 2.0))
		await frames(20)
		var ppl: Array = main.play.people.near()
		ok(not ppl.is_empty() and ppl[0]["id"] == kit["id"], "he can talk to %s" % kit["name"])
		main.play.story._do([["ev", "mark", "w_ring"]], main.play.people.by_id[kit["id"]])
		ok(main.play.world.known.has("w_ring"), "a place on his map")
		stand(q + Vector2(700, 0))
		await frames(6)
		ok(en.cur.is_empty() and not main.play.people.by_id.has(kit["id"]) and not main.pieces.obs.has("enc"), "gone when he is far away")

	# how often
	main.play.story.f = {}
	en.gone = 0.0
	en.next = V3Encounters.FIRST
	en.cur = {}
	var met := 0
	var walked := 0.0
	var i0 := 0
	var line := RoadPlan.even(road, 8.0)
	for lap in 3:
		for i in line.size():
			var p: Vector2 = line[i if lap % 2 == 0 else line.size() - 1 - i]
			main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
			walked += 8.0
			en.idle_s += 0.6
			await process_frame
			if not en.cur.is_empty() and i0 == 0:
				met += 1
			i0 = 0 if en.cur.is_empty() else 1
	ok(met >= 1 and met <= walked / 1400.0 + 1, "%d met over %.1f km of road" % [met, walked / 1000.0])
	print("bad ", bad)
	quit(1 if bad else 0)
