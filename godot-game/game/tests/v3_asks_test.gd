extends SceneTree
## Everything he can ask the squad for that isn't fighting (Grigor 12-30). PART=town|land|rest|lead|talk
##   PART=town godot --headless --fixed-fps 30 --path . -s res://tests/v3_asks_test.gd
var main
var pl
var A: V3Asks
var part := "town"
var f := 0
var n := 0
var t0 := 0
var fails := 0
var notes := []
var lines := []
var todo := []
var cur := ""
var cr := 0
var fast := 0.0

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
	print(("PASS " if c else "FAIL ") + what)

func _initialize() -> void:
	seed(5)
	part = OS.get_environment("PART") if OS.get_environment("PART") != "" else "town"
	var at: String = {"town": "108,-24", "land": "520,-120", "rest": "110,-20", "lead": "110,-10", "talk": "108,-24", "rover": "92,-22", "camp": "-300,140"}[part]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "1", "t": "10", "ideas": "0", "at": OS.get_environment("AT") if OS.get_environment("AT") != "" else at})
	root.add_child(main)

func put(at = null) -> void:
	var i := 0
	for c in V3AsksWords.ORDER:
		var q: Vector3 = main.captain.global_position
		for k in 60:                             # open ground near him, each their own
			q = main.captain.global_position + Vector3(2.5 + 0.12 * k, 0, 0).rotated(Vector3.UP, i * 1.25 + k * 0.7)
			if main.walker().open(q):
				break
		pl.crew.node_of(c).global_position = Vector3(q.x, main.ground.height_at(q.x, q.z), q.z)
		i += 1

func row(id: String) -> bool:
	for k in 6:
		var v := A.view()
		if v["rows"].any(func(r): return String(r[0]).begins_with(id)):
			return true
		if not v["rows"].any(func(r): return r[0] == "more"):
			return false
		A.choose("more")
	return false

func done() -> bool:
	print("DONE fails=%d at %.1f s" % [fails, f / 30.0])
	quit()
	return true

func _process(_d) -> bool:
	f += 1
	if f == 30:
		pl = main.play
		A = pl.asks
		pl.noted.connect(func(t): notes.append(t))
		pl.said.connect(func(w, who, t): lines.append("%s: %s" % [who, t]))
		main.rover.position = main.captain.position + Vector3(14, 0, 10)
		main.rover.dismount()
		pl.press("crew_all:follow")
		for c in V3AsksWords.ORDER:
			if pl.crew.orders.get(c, "") != "follow":
				pl.crew.order(c, "follow")
		put()
		pl.jobs.credits = 500
	if f < 90:
		return false
	return call("_" + part)

func _town() -> bool:
	if n == 0:
		A.fav = "no"
		pl.press("asks")
		var v := A.view()
		ok(v["faces"].size() == 5 and v["tabs"].size() == 6 and v["rows"].size() <= 4 and v["rows"][-1][0] == "end", "the window: five faces, six kinds, the way out last")
		A.set_tab("town")
		var seen := {}
		for k in 3:
			for r in A.view()["rows"]:
				if String(r[0]).begins_with("town:"):
					seen[r[0].split(":")[1]] = r
			A.choose("more")
		ok(seen.size() == 6, "six places in Halden: %s" % [seen.values()])
		A.close()
		for i in 5:                       # everybody somewhere else, twice round is all thirty stories
			for p in V3AsksWords.PLACES:
				todo.append([V3AsksWords.ORDER[i], p])
		n = 1
	elif n == 1:
		# five at a time, each to another place
		var tail: bool = OS.get_environment("WHO") == "tail"      # town:tail = only what comes after the errands
		if todo.is_empty() and OS.get_environment("WHO") != "" and not tail:
			return done()
		if todo.is_empty() or tail:
			if tail:
				A.done["market Rook"] = true
			else:
				ok(A.done.size() == 30, "all 30 first stories told")
				ok(pl.jobs.standing > 0.0, "Halden likes him more: %.0f" % pl.jobs.standing)
			A.day_of.clear()
			ok(A.send_town("Rook", "market") and A._errand("market", "Rook").has("sell"), "again to the market: sells what he can't use")
			for p in V3AsksWords.ERRANDS:              # thirty errands' goods fill the pack: room for the scrap
				for c in V3AsksWords.ERRANDS[p]:
					for k in V3AsksWords.ERRANDS[p][c].get("got", {}):
						pl.kit.pack.take(k, 99)
			ok(pl.kit.pack.add("scrap", 1) == 1, "one scrap in the pack")
			cr = pl.jobs.credits
			n = 3
			t0 = f
			return false
		if OS.get_environment("WHO") != "":            # part of them: town:01 = the first two rounds of six
			if not todo.is_empty() and todo.size() % 5 == 0:
				var keep := []
				for i in 30:
					var e2: Array = [V3AsksWords.ORDER[i / 6], V3AsksWords.PLACES.keys()[i % 6]]
					if str((i % 6 + i / 6) % 6) in OS.get_environment("WHO") and e2 in todo:
						keep.append(e2)
				todo = keep
				if todo.is_empty():
					return done()
		A.day_of.clear()
		put()
		pl.jobs.credits = 500
		var used := []
		for e in todo.duplicate():
			if not used.has(e[0]) and not used.has(e[1]) and A.can_ask(e[0]):
				ok(A.send_town(e[0], e[1]), "%s to the %s" % [e[0], e[1]])
				used.append_array(e)
				todo.erase(e)
		t0 = f
		n = 2
	elif n == 2:
		if (f - t0) % 300 == 299:
			for c in A.job:
				print("   %.1f m/s wound %s " % [pl.crew._mv.get(c, 0.0), pl.moves.slowed(pl.crew.members()[c]["cs"], 5.0)], "%s %s %s at %s him %s goal %s" % [c, A.job[c].get("place"), A.job[c]["stage"], A._pos(c), A._cap2(), pl.roles.task[c]["at"]])
		for c in A.ask.keys():
			var a: Dictionary = A.ask[c]
			ok(pl.markers().any(func(m): return m["key"] == "idea_ask_" + c), "a mark over %s, who needs an answer" % c)
			main.hud._mark_open("idea_ask_" + c)
			ok(A.view()["text"] == a["say"] and A.view()["rows"].size() == 2, "%s: %s" % [c, a["say"]])
			A.choose("ans:0")
			ok(A.view()["text"] == a["ask"][0]["say"], "answered: %s %s" % [a["ask"][0]["say"], A.chips])
			A.close()
		if A.job.is_empty() and A.ask.is_empty():
			ok(V3AsksWords.ORDER.all(func(c): return pl.crew.node_of(c).visible and not pl.roles.task.has(c)), "all back after %.0f s" % ((f - t0) / 30.0))
			n = 1
		elif f - t0 > 4500:
			ok(false, "stuck: %s at %s" % [A.job, A.job.keys().map(func(c): return A._pos(c))])
			return done()
	elif n == 3 and A.job.is_empty():
		ok(pl.jobs.credits == cr + 8 and pl.kit.pack.count("scrap") == 0, "the scrap is sold: %d -> %d" % [cr, pl.jobs.credits])
		print("\n".join(notes))
		pl.jobs.credits = 3
		A.day_of.clear()
		A.done.erase("depot Kaia")
		pl.press("asks:Kaia:town")
		A.choose("town:depot:Kaia")
		ok(A.open == "said" and A.said_line.contains("3") and A.job.is_empty(), "no credits, said before going: " + A.said_line)
		A.close()
		main.hour = 23.0
		pl.press("asks:Kaia:town")
		ok(A.view()["rows"].size() == 1 and A.view()["text"] == V3AsksWords.NONE["town"]["night"], "at night: " + A.view()["text"])
		for k in V3AsksWords.TABS:                 # every empty heading says why
			A.set_tab(k[0])
			if A._items(k[0], "Kaia").is_empty():
				ok(A.view()["text"] == A._none(k[0]) and A.view()["text"] != "", "%s, nothing there: %s" % [k[0], A.view()["text"]])
		return done()
	return false

func _land() -> bool:
	if n == 0:
		put()
		pl.press("asks")
		var fd := A._find_spots()
		print("finds ", fd)
		ok(not fd.is_empty(), "something to find near here")
		A.set_tab("find")
		for k in fd:
			ok(row("find:" + k), "offered: " + k)
		if fd.size() > 1:
			ok(row("findall"), "everybody at once")
			A.page = 0
			A.choose("findall")
		else:
			A.choose("find:%s:Mira" % fd.keys()[0])
		ok(A.job.size() == fd.size() and A.open == "", "%d on their way" % A.job.size())
		t0 = f
		n = 1
	elif n == 1:
		for c in A.job:
			if A.job[c]["stage"] == "in" and not A.job[c].has("ok"):
				A.job[c]["ok"] = true
				ok(pl.roles.kneeling(c), "%s is down at it" % c)
		if A.job.is_empty() or f - t0 > 3000:
			ok(A.job.is_empty(), "back after %.0f s: %s" % [(f - t0) / 30.0, " | ".join(notes)])
			print("\n".join(lines))
			var fd2 := {}
			pl.press("asks")
			fd2 = A._find_spots()
			A.close()
			print("now ", fd2)
			# somebody is called back half way
			if not fd2.is_empty():
				ok(A.send_find("Odile", fd2.keys()[0]), "Odile goes")
				pl.press("asks:Odile")
				ok(A.view()["rows"][0][0] == "back", "busy: " + A.view()["text"])
				A.choose("back")
				ok(A.job.is_empty() and not pl.roles.task.has("Odile"), "Odile comes back at a word")
				A.send_find("Kaia", fd2.keys()[0])
				main.rover.mount_up()
				ok(pl.crew.members()["Kaia"]["state"] == "order", "MOUNT UP leaves Kaia to it")
			return done()
	return false

func _rest() -> bool:
	if n == 0:
		put()
		pl.combat.crew_hits["Rook"] = 1
		pl.press("asks::camp")
		A.set_tab("camp")
		print(A.view()["rows"])
		ok(row("sit") and row("leave"), "take five, an hour off")
		A.choose("sit")
		ok(A.job.size() == 5, "all five sit down")
		t0 = f
		n = 1
	elif n == 1 and f - t0 > 30 * 40:
		var acts := V3AsksWords.ORDER.map(func(c): return pl.crew.members()[c]["cs"].act)
		ok(acts.count("rest") == 5, "they sit: %s" % [acts])
		ok(int(pl.combat.crew_hits.get("Rook", 0)) == 0, "a rest mends a knock")
		var p: Array = V3AsksWords.ORDER.map(func(c): return A._pos(c))
		var near := INF
		for i in 5:
			for k in i:
				near = minf(near, (p[i] as Vector2).distance_to(p[k]))
		ok(near > 1.0, "nobody on top of anybody: %.1f m" % near)
		main.captain.position += Vector3(8, 0, 0)
		t0 = f
		n = 2
	elif n == 2 and f - t0 > 20:
		ok(A.job.is_empty(), "he walks off, they get up")
		pl.press("asks::camp")
		A.choose("leave")
		ok(A.job.size() == 5, "an hour off, everyone")
		t0 = f
		n = 3
	elif n == 3 and (A.job.is_empty() and A.fav == "asked" or f - t0 > 3000):
		ok(A.job.is_empty(), "all back after %.0f s" % ((f - t0) / 30.0))
		print("\n".join(lines))
		ok(A.fav == "asked" and A.ask.has("Rook"), "Rook has a small thing to ask")
		A.fav = "no"
		A.ask.clear()
		main.captain.position = Vector3(110, 1, -20)
		put()
		pl.press("asks")
		A.set_tab("fix")
		var want := ["fix:town_pump", "fix:water_tower"]
		for w in want:
			ok(row(w), "offered: " + w)
		cr = pl.jobs.credits
		for r in A.view()["rows"]:
			print(r)
		var id := ""
		for it in A._items("fix", ""):
			if String(it[0]).begins_with("fix:"):
				id = it[0]
		A.choose(id)
		ok(pl.roles.task.values().any(func(t): return t["kind"] == "do"), "someone goes to mend it: " + id)
		var b := A._ship_bad()
		print("ship near ", A._ship_near(), " worst ", b)
		t0 = f
		n = 4
	elif n == 4 and (pl.roles.task.is_empty() or f - t0 > 3000):
		ok(pl.jobs.credits > cr, "mended and paid: +%d" % (pl.jobs.credits - cr))
		var ft := Vector3(main._ship_at.x + main.sk.foot.x - 6.0, 0, main._ship_at.z + main.sk.foot.z)
		main.captain.position = Vector3(ft.x, main.ground.height_at(ft.x, ft.z), ft.z)
		put()
		A._finds = {}
		cur = A._ship_bad()
		ok(cur != "", "the ship needs a hand with: " + cur)
		pl.press("asks:Rook:fix")
		ok(row("ship:Rook"), "Rook can do it")
		A.choose("ship:Rook")
		t0 = f
		n = 5
	elif n == 5 and (A.job.is_empty() or f - t0 > 3000):
		ok(pl.wear.eff(cur) >= 0.77, "%s is %s after %.0f s" % [cur, pl.wear.read(cur), (f - t0) / 30.0])
		print(lines[-1])
		return done()
	return false

func _lead() -> bool:
	if n == 0:
		todo = V3AsksWords.ORDER.duplicate() if OS.get_environment("FAR") == "" else []
		A.fav = "no"
		n = 1
	if n == 1:
		if n == 1 and not todo.is_empty() and OS.get_environment("WHO") != "":
			todo = todo.filter(func(c): return c in OS.get_environment("WHO"))
		if OS.get_environment("WHO") != "" and todo.is_empty():
			return done()
		if todo.is_empty():
			ok(OS.get_environment("FAR") != "" or A.led.size() == 5, "all five have led him round Halden")
			main.captain.position = Vector3(330, main.ground.height_at(330, -70), -70)
			put()
			n = 3
			t0 = f
			return false
		cur = todo.pop_front()
		put()
		if A._pos(cur).distance_to(V3AsksWords.LEAD[cur]["to"]) < 12.0:
			print("starts near")
		pl.press("asks:" + cur + ":lead")
		ok(row("lead:" + cur), "offered: You take this one, " + cur)
		A.choose("lead:" + cur)
		ok(A.leader() == cur, cur + " leads")
		fast = main.captain.position.x + main.captain.position.z
		t0 = f
		n = 2
	elif n == 2:
		if (f - t0) % 600 == 599:
			print([cur, A._pos(cur), A._cap2(), main.ctl.goto, main.ctl.mover(), main._stick, main._solid(main.captain.global_position), pl.moves.holds(main.cs), pl.speed_factor(), main.cs.act, pl.combat.in_fight(), main._solid(Vector3(104.4,1,-5.6)), pl.step(main.captain.position, main.captain.position + Vector3(-.03,0,.05)) - main.captain.position])
		if A.open.begins_with("hear"):
			ok(A._pos(cur).distance_to(A._cap2()) < 7.0 and A._cap2().distance_to(V3AsksWords.LEAD[cur]["to"]) < 9.0, "he walked after %s all the way, %.0f s: %s" % [cur, (f - t0) / 30.0, A.view()["text"]])
			A.choose("ans:0")
			print("   ", A.said_line, " ", A.chips)
			A.close()
			ok(main.ctl.goto == null and not main.ctl.follow, "he stands")
			n = 1
		elif f - t0 > 3000:
			ok(false, "%s never got there: %s him %s goal %s" % [cur, A._pos(cur), A._cap2(), A.job])
			A.call_back(cur)
			n = 1
	elif n == 3 and f - t0 > 60:
		var l := A._lead_to("Mira")
		print("out here Mira would go to ", l)
		ok(not l.is_empty(), "somewhere to go out here")
		ok(A.lead("Mira"), "Mira leads")
		print(lines[-1])
		t0 = f
		n = 4
	elif n == 4:
		if f - t0 == 300:
			print("walking: he is at %s, %.0f m behind, mover %s" % [A._cap2(), A._pos("Mira").distance_to(A._cap2()), main.ctl.mover()])
			main.hud.stick_on = true
		if f - t0 == 303:
			ok(not A.job["Mira"]["auto"], "the stick lets go of following")
			main.hud.stick_on = false
		if f - t0 == 900:
			ok(A.job.has("Mira") and A.job["Mira"]["held"], "Mira waits for him: %.0f m" % A._pos("Mira").distance_to(A._cap2()))
			A.job["Mira"]["auto"] = true
		if A.job.is_empty() or f - t0 > 9000:
			ok(A.job.is_empty() and lines.any(func(s): return s.contains(V3AsksWords.LEAD_AT["Mira"])), "there after %.0f s, %s: %s" % [(f - t0) / 30.0, A._cap2(), " | ".join(notes)])
			return done()
	return false

## he climbs into the rover while somebody is away: they come to it and get in; the window is shut in a fight
func _rover() -> bool:
	if n == 0:
		put()
		A.fav = "no"
		ok(A.send_town("Odile", "clinic"), "Odile to the clinic")
		main.rover.mount_up()
		main.board_rover(true)
		t0 = f
		n = 1
	elif n == 1:
		if A.job.has("Odile") and A.job["Odile"].has("wait") and not A.job["Odile"].has("told2"):
			A.job["Odile"]["told2"] = true
			print("waits: ", lines[-1])
		if f - t0 == 600:
			ok(main.rover.aboard and pl.crew.members()["Odile"]["state"] != "in", "he sits in the rover, Odile is still away")
			ok(main.rover.crew_aboard() >= 3, "the others are in: %d" % main.rover.crew_aboard())
			var o := A._pos("Odile")
			main.rover.position = Vector3(o.x + 7, main.rover.position.y, o.y + 4)
		if f - t0 > 600 and pl.crew.members()["Odile"]["state"] == "in" or f - t0 > 2400:
			ok(A.job.is_empty() and pl.crew.members()["Odile"]["state"] == "in", "he pulls up beside Odile, who reports and gets in (%.0f s)" % ((f - t0) / 30.0))
			print("\n".join(lines.slice(-4)))
			ok(not A.can_open(), "no asking from the seat")
			return done()
	return false

## the camp's own rows in the same window; somebody goes from the camp on an errand of his and comes back to it
func _camp() -> bool:
	if n == 0:
		A.fav = "no"
		main.rover.position = main.captain.position + Vector3(5, 0, 0)
		put()
		pl.press("asks::camp")
		print(A.view()["rows"])
		ok(row("camp:camp_up"), "the squad can be asked to set up camp")
		A.choose("camp:camp_up")
		t0 = f
		n = 1
	elif n == 1 and (pl.camp.phase == "set" and f - t0 > 300 or f - t0 > 4000):
		ok(pl.camp.phase == "set", "the camp stands after %.0f s" % ((f - t0) / 30.0))
		t0 = f
		n = 2
	elif n == 2 and f - t0 > 240:
		main.captain.position = main._xz3(pl.camp.fire + Vector2(2, 2)) if main.has_method("_xz3") else Vector3(pl.camp.fire.x + 2, main.ground.height_at(pl.camp.fire.x + 2, pl.camp.fire.y + 2), pl.camp.fire.y + 2)
		ok(A.can_open(), "he can ask at the camp")
		pl.press("asks::camp")
		print(A.view()["rows"])
		ok(row("camp:camp_meal"), "cook something")
		ok(not row("sit"), "no sitting down twice")
		A.close()
		pl.press("asks:Rook:camp")
		print(A.view()["rows"])
		ok(row("camp:"), "Rook has things to do there")
		A.choose(A.view()["rows"][0][0])
		var at: Vector2 = A._pos("Mira") + Vector2(16, 6)
		A._finds = {"_": {"forage": at}}
		ok(A.can_ask("Mira") and A.send_find("Mira", "forage"), "Mira goes for roots from the camp")
		t0 = f
		n = 3
	elif n == 3 and (A.job.is_empty() or f - t0 > 2400):
		ok(A.job.is_empty(), "back after %.0f s: %s" % [(f - t0) / 30.0, notes[-1]])
		t0 = f
		n = 4
	elif n == 4 and f - t0 > 600:
		ok(A._pos("Mira").distance_to(pl.camp.fire) < 14.0 and pl.crew.members()["Mira"]["state"] == "camp", "Mira is at the camp again: %s, %.0f m" % [pl.crew.members()["Mira"]["state"], A._pos("Mira").distance_to(pl.camp.fire)])
		print("\n".join(lines.slice(-6)))
		return done()
	return false

func _talk() -> bool:
	put()
	pl.press("asks")
	A.set_tab("talk")
	A.choose("how")
	ok(A.view()["text"] != "", "how is everyone: " + A.view()["text"])
	for c in V3AsksWords.ORDER:
		A.pick(c)
		ok(A.view()["name"] == c, c)
		var a := {}
		for k in 3:
			A.choose("chat")
			a[A.view()["text"]] = 1
		ok(a.size() == 3, "%s has three different answers" % c)
		A.choose("here")
		print("   ", A.view()["text"])
	A.close()
	A.fav = "asked"
	A.ask["Rook"] = {"favour": true, "at": 0.0}
	pl.press("asks:Rook")
	ok(A.view()["text"] == V3AsksWords.FAVOUR["start"]["say"], A.view()["text"])
	A.choose("fav:many")
	A.choose("fav:yes")
	ok(A.fav == "promise" and A.view()["text"] == V3AsksWords.FAVOUR["yes"], "promised")
	A.close()
	var kofi = pl.people.by_id["kofi"]
	ok(pl.people.replies(kofi)[0][1] == "say:bolt:kofi", "Kofi can be asked for it")
	ok(pl.press("say:bolt:kofi") == V3AsksWords.FAVOUR["kofi"] and A.fav == "bolt", "Kofi has one")
	pl.press("asks:Rook:talk")
	ok(row("bolt"), "and now it can be handed over")
	A.choose("bolt")
	ok(A.fav == "given", A.view()["text"])
	A.close()
	A.ask["Sefu"] = {"say": "x", "ask": V3AsksWords.ERRANDS["clinic"]["Sefu"]["ask"], "at": 0.0}
	A.done = {"clinic Sefu": true}
	var d = JSON.parse_string(JSON.stringify(A.save_state()))
	A.ask = {}
	A.done = {}
	A.fav = ""
	A.load_state(d)
	ok(A.ask.has("Sefu") and A.done.has("clinic Sefu") and A.fav == "given", "saved and loaded")
	pl.press("asks:Sefu")
	A.choose("ans:0")
	A.choose("chat")
	ok(A.view()["text"] == V3AsksWords.CHAT["Sefu"]["child"] or A.tags.has("child"), "Sefu remembers the child")
	return done()
