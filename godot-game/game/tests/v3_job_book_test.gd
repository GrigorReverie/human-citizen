extends SceneTree
## The library's jobs (12-30): every recipe fills at any seed, and every one plays to its pay, in several places, with
## every twist; people and things stand on open ground; a save in the middle carries on. He is moved by hand between the
## stops (play_job_run_test walks one whole job); everything he says goes through the conversation window's own rows.
##   godot --headless --fixed-fps 30 --path . -s res://tests/v3_job_book_test.gd   (-- only=find,haul · places=2 · shots=/tmp/x under xvfb)
var main
var play
var jobs
var book
var f := 0
var fails := 0
var only := []
var n_places := 2
var shots := ""
var cases := []
var c := {}
var st := 0
var t := 0
var before := 0
var log_n := 0
var busy := false
var ended_how := ""

func ok(b: bool, what: String) -> void:
	if not b:
		fails += 1
	print(("PASS " if b else "FAIL ") + what)

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("places="):
			n_places = int(a.substr(7))
		elif a.begins_with("shots="):
			shots = a.substr(6)
			DirAccess.make_dir_recursive_absolute(shots)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "play_off": "ideas", "zoom": "22"})
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	if f == 60 and not busy:
		busy = true
		_all()
	return false

func wait(n: int) -> void:
	for i in n:
		await process_frame

func put(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func shot(n: String) -> void:
	if shots == "":
		return
	RenderingServer.render_loop_enabled = true          # (only drawn when a still is wanted; needs --fixed-fps)
	await wait(50)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [shots, n])
	RenderingServer.render_loop_enabled = false

func say(words: String, id: String) -> bool:
	## the row that holds these words, tapped in the window
	for r in main.hud.talk.rows if main.hud.talk.is_open() else []:
		if String(r[0]).begins_with(id):
			main.convo_say(r[0], r[1])
			await wait(4)
			return true
	print("   no row ", id, " (", words, ") in ", main.hud.talk.rows if main.hud.talk.is_open() else "a closed window")
	return false

func rows_print() -> void:
	if main.hud.talk.is_open():
		print("      %s: %s" % [main.hud.talk.who.get("name", ""), main.hud.talk.line])
		for r in main.hud.talk.rows:
			print("        > %s   %s" % [r[1], r[5] if r.size() > 5 else ""])

func talk(id: String) -> void:
	main.hud.close_convo()
	main.convo_say("talk:" + id)
	await wait(4)
	rows_print()

func giver_at() -> Vector2:
	var p: Vector3 = play.people.pos_of(play.people.by_id[jobs.active["giver"]])
	return Vector2(p.x, p.z)

func beside(p: Vector2) -> Vector2:
	for k in 24:
		var q := p + Vector2.from_angle(k * 0.7) * (1.6 + k * 0.08)
		if book._open(q):
			return q
	return p + Vector2(1.5, 0)

func go(p: Vector2) -> void:
	## the way he comes in: the land wakes up on the way, then he is there
	for d in [150, 95, 70, 50]:
		put(p + Vector2(d, 0))
		await wait(45)
	put(p)
	await wait(30)

func all_open(what: String) -> void:
	for q in jobs.active.get("spots", []):
		var v := Vector2(q[0], q[1])
		var ways := 0
		for i in 8:
			var e := v + Vector2.from_angle(TAU * i / 8) * (2.1 if book.verb() == "search" else 1.4)
			if main.walker().open(Vector3(e.x, 0, e.y)):
				ways += 1
		ok(not book._hidden(v, book._tall_near(v, 5.0)), "%s: (%d, %d) can be seen" % [what, v.x, v.y])
		if ways < 5:
			print("   near: ", play.props.near(v, 4.0).map(func(e): return [e.get("id"), e.get("p"), e.get("r")]), main.scatter.solids.filter(func(r): return r.grow(2.5).has_point(v)))
		ok(ways >= (2 if book.verb() == "search" else 5) and v.distance_to(play.world.PLACES[jobs.active["where"]]["at"]) > 0.1, "%s: spot (%d, %d) is open ground (%d of 8 ways in)" % [what, v.x, v.y, ways])

func bring_home(id: String) -> void:
	var g := giver_at()
	await go(g + Vector2(3, 0))
	put(beside(giver_at()))
	book._put(book.folk[id], beside(giver_at() + Vector2(1.5, 1.5)))
	await wait(5)

func hand_over() -> void:
	var g: String = jobs.active["giver"]
	put(beside(giver_at()))
	await wait(3)
	await talk(g)
	ok(await say("hand over", "job_run:hand"), "  the giver takes it")
	print("      -> ", main.hud.talk.line if main.hud.talk.is_open() else "(closed)")

func reload() -> void:
	var s = JSON.parse_string(JSON.stringify(jobs.save_state()))
	var cs = JSON.parse_string(JSON.stringify(play.cargo.save_state()))
	var bs = JSON.parse_string(JSON.stringify(play.combat.save_state()))
	jobs.load_state(s)
	play.cargo.load_state(cs)
	play.combat.load_state(bs)
	await wait(10)

func _all() -> void:
	play = main.play
	jobs = play.jobs
	book = jobs.book
	book.ended.connect(func(_j, how): ended_how = how)
	RenderingServer.render_loop_enabled = false
	await wait(30)
	# the board
	if shots != "":
		put(V3Jobs.BOARD + Vector2(-1.2, 1.2))
		await shot("board")
	var mine: Array = jobs.offers.filter(func(o): return o["kind"] == "book")
	ok(mine.size() == 4 and mine.filter(func(o): return o.has("mouth")).size() == 2, "today: two library jobs on the board, two by word of mouth (%d)" % mine.size())
	var givers := {}
	for o in jobs.offers:
		givers[o["giver"]] = true
	ok(givers.size() == jobs.offers.size(), "nobody offers two")
	for o in mine:
		print("   [%d cr] %s: %s" % [o["pay"], o["title"], o["text"]])
	# every recipe, many seeds
	var bad := 0
	var made := 0
	var wheres := {}
	for rid in JobBook.ids():
		for sd in 200:
			var rng := RandomNumberGenerator.new()
			rng.seed = sd
			var o := JobBook.offer(rid, "halden", book.places.people("halden"), book.places, rng, {})
			made += 1
			if o.is_empty() or (o["title"] + o["text"]).contains("{") or int(o["pay"]) < 100 or o["where"] == "halden":
				bad += 1
				if bad < 5:
					print("   bad: ", rid, " ", o)
			else:
				wheres[o["where"]] = true
	ok(bad == 0, "%d offers from %d recipes, all whole, sent to %d places" % [made, JobBook.ids().size(), wheres.size()])
	# play them
	for rid in JobBook.ids():
		if not only.is_empty() and not only.has(rid):
			continue
		var tw := {}
		for x in JobBook.RECIPES[rid]["twists"]:
			tw[x] = true
		var spots: Array = book.places.find((JobBook.RECIPES[rid]["needs"]["where"] as Dictionary), book.places.at("halden"))
		var k := 0
		for x in tw:
			for i in n_places:
				await one(rid, x, spots[(k * 3 + i * 2) % spots.size()], k)
				k += 1
	print("FAILS %d" % fails)
	quit(1 if fails > 0 else 0)

func one(rid: String, twist: String, where: String, k: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + k * 17 + rid.length()
	var o := JobBook.offer(rid, "halden", book.places.people("halden").filter(func(g): return play.people.shown(play.people.by_id[g[0]])), book.places, rng, {"where": where, "twist": twist})
	o["id"] = "t_%s_%d" % [rid, k]
	var tag := "%s/%s at %s" % [rid, twist if twist != "" else "plain", o["say"]["where"]]
	print("== ", tag, "  ", o["title"], " | ", o["text"])
	put(Vector2(-34, 22))
	jobs.active = {}
	jobs.offers = [o]
	ended_how = ""
	await wait(10)
	jobs.press("job_take:0")
	ok(book.on(), tag + ": taken")
	print("   ", jobs.status_line())
	before = jobs.credits
	var at: Vector2 = book.places.at(where)
	var want := "good"
	match rid:
		"find", "escort":
			var id: String = o["who"]
			if rid == "find":
				if k % 2 == 0:                # ask in town; otherwise he just runs into them
					var n := 0
					for pr in play.people.people:
						if book.verb() != "ask":
							break
						if pr["id"] == o["giver"] or not play.people.shown(pr) or pr["folk"].has("bld"):
							continue
						put(beside(Vector2(play.people.pos_of(pr).x, play.people.pos_of(pr).z)))
						await wait(2)
						await talk(pr["id"])
						await say("seen", "job_run:seen")
						print("      -> ", main.hud.talk.line if main.hud.talk.is_open() else "(closed)")
						n += 1
					ok(book.verb() == "meet" and n <= 5, tag + ": somebody knew, after %d" % n)
				main.hud.close_convo()
				await go(at)
				all_open(tag)
			await reload()
			ok(book.folk.has(id), tag + ": they are there")
			if not book.folk.has(id):
				return
			put(beside(book._at2(book.folk[id])))
			await wait(3)
			await talk(id)
			await shot("%s_%s_%d_meet" % [rid, twist, k])
			if rid == "escort":
				ok(await say("ready", "job_run:come"), tag + ": comes along")
				main.hud.close_convo()
				await go(at)
				book._put(book.folk[id], beside(at))
				all_open(tag)
				var spot := Vector2(jobs.active["spots"][0][0], jobs.active["spots"][0][1])
				put(beside(spot))
				book._put(book.folk[id], beside(spot + Vector2(2, 2)))
				for i in 1500:
					await process_frame
					if book.verb() != "work":
						break
				ok(book.verb() == "bring", tag + ": they did what they came for")
				if twist == "stays":
					await talk(id)
					await say("like it", "job_run:ask")
					rows_print()
					ok(await say("stay", "job_run:" + ("word" if k % 2 == 0 else "promise")), tag + ": staying is settled")
					want = "word" if k % 2 == 0 else "good"
			elif twist == "stays":
				await say("home", "job_run:ask")
				rows_print()
				if k % 2 == 0:
					ok(await say("stay", "job_run:word"), tag + ": staying")
					want = "word"
				else:
					await say("urge", "job_run:urge")
					rows_print()
					if book.folk[id]["st"] != "with":
						await say("stay", "job_run:word")
						want = "word"
			else:
				ok(await say("home", "job_run:come"), tag + ": comes along")
			main.hud.close_convo()
			await reload()
			if want == "word":
				await go(giver_at() + Vector2(3, 0))
			else:
				# they really walk after him
				var p0: Vector2 = book._at2(book.folk[id])
				var away := Vector2.ZERO
				for i in 16:
					var e := p0 + Vector2.from_angle(TAU * i / 16) * 14.0
					if main.walker().sight(p0, e) and book._open(e):
						away = e
						break
				if away != Vector2.ZERO:
					put(away)
					await wait(300)
					ok(book._at2(book.folk[id]).distance_to(away) < 5.0, tag + ": walks after him (%.1f m left)" % book._at2(book.folk[id]).distance_to(away))
				if k == 0:                   # and get into the rover with him, and out again
					var rv = main.rover
					var by: Vector2 = beside(book._at2(book.folk[id]) + Vector2(6, 0))
					rv.position = Vector3(by.x, main.ground.height_at(by.x, by.y), by.y)
					put(by + Vector2(3, 0))
					rv.get_in(true)
					await wait(240)
					ok(book.folk[id]["st"] == "aboard" and not book.folk[id]["node"].visible, tag + ": gets into the rover too")
					await reload()
					ok(book.folk[id]["st"] == "aboard", tag + ": still aboard after a save")
					rv.get_out()
					await wait(30)
					ok(book.folk[id]["st"] == "with" and book.folk[id]["node"].visible and book._at2(book.folk[id]).distance_to(book._cap2()) < 8.0, tag + ": and out again beside him")
				await bring_home(id)
			await hand_over()
		"salvage", "look":
			await go(at)
			all_open(tag)
			await reload()
			for i in 3:
				if book.verb() != "search":
					break
				put(beside(Vector2(jobs.active["spots"][i][0], jobs.active["spots"][i][1])))
				await shot("%s_%s_%d_spot%d" % [rid, twist, k, i])
				await wait(3)
				var m: Array = main.play.markers().filter(func(e): return e["key"] == "job_look_%d" % i)
				ok(m.size() == 1, tag + ": there is something to look through")
				print("      ", play.press("job_run:look:%d" % i))
				await wait(2)
			await wait(90)
			if twist == "claimed":
				var id: String = o["who"]
				await reload()
				ok(book.folk.has(id), tag + ": somebody claims it")
				put(beside(book._at2(book.folk[id])))
				await talk(id)
				await shot("%s_%s_%d_claim" % [rid, twist, k])
				var how: String = ["give", "keep", "buy"][k % 3]
				if how == "buy" and jobs.credits < 60:
					how = "keep"
				ok(await say("claim", "job_run:" + how), tag + ": " + how)
				rows_print()
				want = "gave" if how == "give" else "good"
				main.hud.close_convo()
			before = jobs.credits
			await go(giver_at() + Vector2(3, 0))
			if rid == "look":
				put(beside(giver_at()))
				await talk(o["giver"])
				ok(await say("about", "job_run:about"), tag + ": he brings it up")
				rows_print()
				await shot("%s_%s_%d_tell" % [rid, twist, k])
				var right := k % 2 == 0
				for r in main.hud.talk.rows:
					if String(r[0]).begins_with("job_run:cause_") and (String(r[0]).contains(o["cause"]) == right):
						main.convo_say(r[0], r[1])
						await wait(4)
						break
				want = "good" if right else "half"
				print("      -> ", main.hud.talk.line if main.hud.talk.is_open() else "(closed)")
			else:
				await hand_over()
		"haul":
			await go(at)
			all_open(tag)
			await reload()
			ok(book.folk.has(o["who"]), tag + ": the one who signs is there")
			await shot("%s_%s_%d_place" % [rid, twist, k])
			var d: Vector2 = play.cargo.drop_spot()
			ok(d.distance_to(at) < 60.0, tag + ": crates go to the place, not to the old camp")
			for i in play.cargo.crates.size():
				play.cargo.crates[i]["s"] = "hand"
				put(beside(d))
				await wait(3)
				for m in play.markers():
					for it in m["items"]:
						if String(it[1]).begins_with("cargo_") and i == 0 and play.cargo.count("hand") > 0:
							print("      ", it)
				play.cargo.press("cargo_drop")
				await wait(3)
			await wait(30)
		"survey":
			await wait(30)
			ok(book.on(), tag + ": no scan, no pay")
			await go(at)
			play.press("scan")
			await wait(60)
		"clear":
			await go(at)
			all_open(tag)
			ok(V3Combat.CAMP.distance_to(at) < 170.0 and V3Combat.CAMP != V3Combat.HOME, tag + ": the Scour are camped there")
			put(V3Combat.CAMP + Vector2(9, 9))
			await shot("%s_%s_%d_place" % [rid, twist, k])
			await reload()
			ok(V3Combat.CAMP.distance_to(at) < 170.0, tag + ": and still there after a save")
			play.combat.cleared = true
			play.combat.cleared_h = play.combat.hours()
			await wait(20)
			await go(giver_at() + Vector2(3, 0))
			await hand_over()
			play.combat.cleared = false
			play.combat.fought = false
			await wait(10)
	await wait(10)
	ok(not book.on() and ended_how == want, "%s: over, %s (wanted %s)" % [tag, ended_how, want])
	ok(jobs.credits > before or want == "gave", "%s: paid %d" % [tag, jobs.credits - before])
	if book.on():
		print("   stuck: ", jobs.status_line(), " step ", jobs.active.get("step"))
	main.hud.close_convo()
	put(Vector2(-34, 22))
	await wait(20)
