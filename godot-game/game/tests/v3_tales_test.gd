extends SceneTree
## everyone's own talk (V3Tales): every step of every script can be read, nothing leads nowhere, no two people share a
## line, every step fits the sheet, thousands of random talks end properly, each story can reach its end.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_tales_test.gd [-- shot | shot phone (1179x2556) | big | hints]
var main
var hud
var st: V3Story
var f := 0
var fails := 0
var shots := false
var tallest := 0.0
var tall_at := ""
var widest := 0
var ends := {}
var pic := -1
const PICS := [["nadia", 1], ["miri", 0], ["suri", 1], ["kesh", 0], ["rook", 1], ["yara", 1], ["vella", 1],
	["halvar", "halvar_back"], ["ama", "ama_crate"], ["dax", "dax_what"], ["nadia", "nadia_boot"], ["rook", "rook_letter"]]      # who, how many first replies (or a step)

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	shots = OS.get_cmdline_user_args().has("shot")
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "time_run": "0", "save": "0", "at": "70,-30", "wx": "0", "dpr": "3" if OS.get_cmdline_user_args().has("phone") else "1", "bigtext": "1" if OS.get_cmdline_user_args().has("big") else "0"})
	root.add_child(main)

func who(id: String) -> Dictionary:
	return main._who_is(id)

func fresh() -> void:
	st.f = {}
	st.mem = []
	st.used = {}
	st.seen = {}
	st.turn = {}
	st.lvl = V3Story.START.duplicate()
	main.play.jobs.credits = 1200
	main.play.kit.pack.store.items.clear()
	for p in main.play.people.people + st.others.values():
		p["tie"] = 0.0
		p["met"] = false

## what the script itself promises: every arrow lands somewhere, every line is only one person's
func scripts() -> void:
	var all := V3Tales.all()
	var lines := {}
	var code := RegEx.create_from_string("\\n\\t\\t\"(marlo_\\w+)\":").search_all(FileAccess.get_file_as_string("res://pixel/play/v3_story.gd")).map(func(m): return m.get_string(1))
	var used := {}
	var lost := []
	var twice := []
	var long := []
	for n in all:
		var b: Dictionary = all[n]
		var me: String = st.tales.owner_of(n)
		var own: Array = (b["say"] as Array).map(func(s): return s["t"]) + b["more"] + b.get("cold", [])
		if b.has("back"):
			own.append(b["back"])
		for r in b["r"]:
			if r.has("lead"):
				own.append(r["lead"])
		for t in own:
			if lines.has(t):
				twice.append("%s: %s" % [n, t])
			lines[t] = me
			if String(t).length() > 300:
				long.append("%s %d" % [n, String(t).length()])
		if own.is_empty():
			lost.append("%s says nothing" % n)
		for r in b["r"]:
			var to: Array = r["go"] if r.has("k") else [r["go"]]
			if r.has("k") and (to.size() != 3 or (r["w"] as Array).size() != 3 or st.label_of(r["k"]) == r["k"]):
				lost.append("%s: a crooked skill row" % n)
			for g in to:
				used[g] = true
				if g != "@asks" and not all.has(g) and not code.has(g):
					lost.append("%s -> %s" % [n, g])
			if r.has("k"):
				var w: Array = r["w"]
				if w[0] == w[1] or w[1] == w[2]:
					lost.append("%s: same words twice" % n)
		if not b.has("bye") and (b["r"] as Array).size() < 2 and not String(n).ends_with("_news"):
			if (b["r"] as Array).is_empty():
				lost.append("%s: no way on" % n)
	for n in all:
		if "_" in n and not String(n).ends_with("_news") and not used.has(n):
			lost.append("nobody ever gets to %s" % n)
	ok(lost.is_empty(), "%d steps, every arrow lands (%s)" % [all.size(), str(lost)])
	ok(twice.is_empty(), "%d lines, none said by two people or twice (%s)" % [lines.size(), str(twice)])
	ok(long.is_empty(), "no line too long to read (%s)" % str(long))
	for t in V3FolkMore.PASS:
		for l in V3FolkMore.PASS[t]:
			if lines.has(l) and lines[l] != t:
				ok(false, "%s's greeting is someone's line: %s" % [t, l])
			lines[l] = t
	for p in main.play.people.people:
		if p.has("pass"):
			for l in p["pass"] + [p["seen"]] + road(p["id"]):
				if lines.has(l):
					ok(false, "%s's greeting is someone's line: %s" % [p["id"], l])
				lines[l] = p["id"]
	for id in V3FolkMore.SEEN:
		lines[V3FolkMore.SEEN[id]] = id
	ok(main.play.people.people.all(func(p): return p.has("seen") or V3FolkMore.SEEN.has(p["id"]) or V3Jobs.RUMOURS.has(p["id"]) or p["id"] in ["rhea", "ruk"]), "everyone has their own word about Kesh")
	var words := 0
	for l in lines:
		words += String(l).split(" ").size()
	print("  %d different lines, %d words" % [lines.size(), words])
	for p in main.play.people.people:
		if p["id"] != "ruk":
			ok(all.has(p["id"]) and (all.has(p["id"] + "_news") or not RoadKits.kit(p["id"]).is_empty()) and (p.has("pass") or V3FolkMore.PASS.has(p["id"])) and not V3TalkWindow.face_of(p["id"]).is_empty(), "%s, %s: own page, news, greeting, portrait" % [p["name"], p["role"]])
	var names: Array = main.play.people.people.map(func(p): return p["name"])
	var uniq := {}
	for n in names:
		uniq[n] = true
	ok(uniq.size() == names.size(), "%d people, no two with one name" % names.size())
	ok(V3People.INDOOR.values().all(func(l): return l.all(func(d): return V3FolkMore.PASS.has(d[0]))) and V3Townsfolk_ok(), "their clothes go with their names")

## what else somebody says who is not at home in Halden: their words about work, or out on the road what they call after him
func road(id: String) -> Array:
	var k := RoadKits.kit(id)
	if k.is_empty():
		return TalkKits.WORK[PlaceFolk.person(id)["kit"]["key"]].values()
	return k.get("done", []) + ([k["by"], k["held"]] if k.has("by") else [])

func V3Townsfolk_ok() -> bool:
	var t = load("res://pixel/townsfolk.gd")
	return main.play.people.people.all(func(p): return p["id"] == "ruk" or p.has("place") or t.WEAR.has(p["id"])) and t.WEAR.values().all(func(w): return FolkLooks.id("tessaly", w) != "")

var reached := {}
func talk_to(id: String, rng: RandomNumberGenerator) -> bool:
	var p := who(id)
	var v: Dictionary = st.opening(p)
	var kind: String = p.get("kind", "town")
	for n in 30:
		if v.is_empty() or v["items"].is_empty() or String(v["line"]) == "":
			print("  stuck: ", st.at)
			return false
		reached[st.at["node"]] = true
		led(v, id)
		hud.open_convo(main.captain, v["items"], v["line"], {"id": id, "name": p["name"], "role": p["role"], "kind": kind}, {"you": v["you"], "chips": v["chips"]})
		if hud.talk.rows.size() != v["items"].size():
			ok(false, "%s: more replies than rows (%d)" % [st.at["node"], v["items"].size()])
		if hud.talk.rect().size.y > tallest:
			tallest = hud.talk.rect().size.y
			tall_at = st.at["node"]
		if not Rect2(Vector2(0, hud.safe_top), hud.vsize()).encloses(hud.talk.rect()):
			ok(false, "%s: the sheet leaves the screen %s" % [st.at["node"], hud.talk.rect()])
		var its: Array = v["items"]
		if ":" in String(st.at["node"]) and not String(st.at["node"]).begins_with("work:") and not String(its[-1][1]).begins_with("bye:"):
			ok(false, "%s: no way to leave" % st.at["node"])       # (a step that asks him to choose may insist)
		var k := rng.randi() % its.size()
		if k == its.size() - 1 and its.size() > 1 and rng.randf() < 0.6:
			k = rng.randi() % (its.size() - 1)
		var id2 := String(its[k][1])
		if not id2.begins_with("tale:"):
			return true
		st.mem = []
		var had: int = main.play.jobs.credits
		v = st.press(id2, p)
		honest(its[k], p, had)
	return true


## a reply somebody has to bring up first stands there only with the words that do (Grigor 12-30: "the dialog doesn't
## mention it so where is that coming from?")
func led(v: Dictionary, id: String) -> void:
	for it in v["items"]:
		var words := String(it[2])
		for r in (V3Tales.all()[id]["r"] as Array):
			if (r.get("t", "") == words or words in r.get("w", [])) and r.has("lead") and st.tales.has(id) and String(st.at["node"]).split(":")[0] in ["hub", "back", "mute"]:
				leads_seen[r["lead"]] = true
				if not String(r["lead"]) in String(v["line"]):
					ok(false, "%s: '%s' and nothing led up to it (%s)" % [id, words, v["line"]])
var leads_seen := {}

## Kesh, in every state he can find her in: what he can do for her is what she has just talked about
func kesh_says() -> void:
	var p := who("kesh")
	var j = main.play.jobs
	var had = j.active
	main.captain.position = j.kesh["node"].global_position + Vector3(1, 0, 1)
	var log := []
	for state in ["lost", "wait", "town"]:
		for case in ["there", "have", "gone"]:
			fresh()
			main.play.kit.remain.erase("cave_survey")
			if case == "have":
				main.play.kit.pack.add("survey", 1)
			elif case == "gone":
				main.play.kit.remain["cave_survey"] = 0
			j.kesh["state"] = state
			for times in 3:
				var v: Dictionary = st.opening(p)
				var acts: Array = v["items"].filter(func(i): return String(i[1]).begins_with("job_"))
				var line := String(v["line"]).to_lower()
				var good := not acts.is_empty()
				for a in acts:
					var t := String(a[2]).to_lower()
					good = good and ("case" not in t or "case" in line) and ("lean on me" not in t or "leg" in line) and ("fly you" not in t or "long way" in line)
				if times == 0 or not good:
					log.append("%s, case %s: %s | %s" % [state, case, v["line"], str(v["items"].map(func(i): return i[2]))])
				ok(good, "Kesh %s, case %s, talk %d: her words bring up what he can do" % [state, case, times + 1])
	for l in log:
		print("  ", l)
	fresh()
	main.play.kit.remain.erase("cave_survey")
	j.active = had

## -- read: every page and step as he would see it, for reading through
func read_all() -> void:
	for id in V3Tales.all().keys().filter(func(n): return "_" not in n):
		fresh()
		main.play.jobs.active = {}
		main.play.jobs._refresh(true)
		main.play.jobs.kesh["state"] = "lost"
		print("\n=== ", id)
		for k in 7:
			main.play.day += 1 if k == 4 else 0
			var v: Dictionary = st.opening(who(id)) if k in [0, 4] else st._show(who(id), "back:" + id, [], [])
			print("  %s\n      %s" % [v["line"], " / ".join(v["items"].map(func(i): return i[2]))])
			var next: Array = V3Tales.all()[id]["r"].filter(func(q): return q.has("go") and q["go"] is String and q["go"] != "@asks" and not st.seen.has(q["go"]) and v["items"].any(func(i): return i[2] == q.get("t", "")))
			if not next.is_empty():
				st._show(who(id), next[0]["go"], [], [])

var hints := {}
## what stood under the reply (V3Hints) against what then happened: how they took it, and the money
func honest(it: Array, p: Dictionary, had: int) -> void:
	if it.size() < 6 or String(it[2]) == "Go on.":
		return
	var h: Array = it[5]
	var to := String(st.at.get("node", "")) if not st.at.is_empty() else ""
	if h.is_empty():
		if not to.begins_with("back:"):
			ok(false, "nothing under '%s' (%s)" % [it[2], to])
		return
	hints["%s: %s [%s]" % h] = int(hints.get("%s: %s [%s]" % h, 0)) + 1
	var s := 0.0
	for m in st.mem:
		s += float(m["tie"])
	var says := String(h[1])
	var bad: bool = h[2] == "bad" and s >= 0.0 and "won't like" not in says and not says.begins_with("costs")
	var good: bool = h[2] == "good" and s < 0.0
	var like: bool = (String(p["name"]) + " will like it") in says and s <= 0.0
	var quiet: bool = s < 0.0 and h[2] in ["", "flat"]
	var cost: bool = main.play.jobs.credits < had and "costs" not in says
	if to == "rhea_come":                  # what it does comes a step later, after "Go on."
		return
	if bad or good or like or quiet or cost:
		ok(false, "'%s' said %s, then %.0f, %d credits (%s)" % [it[2], h, s, main.play.jobs.credits - had, to])

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null or main.play == null or not main.play.people._bound or f < 40:
		return false
	st = main.play.story
	if pic >= 0:
		return pictures()
	main.set_process(false)
	main.play.ideas._toby_in()
	main.play.jobs._make_kesh(Vector2(70, -26))
	main.folk.set_process(false)
	for id in PlaceFolk.world():              # the people of generated places are held to the same rules
		for e in PlaceFolk.world()[id]:
			main.folk.arrive(e)
	for k in RoadKits.KITS:                    # and so are the ones out on the road
		main.folk.stranger(RoadKits.person(k), Vector2(70, -30), Vector2(0, 1), Vector2(70, -30))
	scripts()
	kesh_says()
	if OS.get_cmdline_user_args().has("read"):
		read_all()
		quit(0)
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var ids: Array = main.play.people.people.map(func(p): return p["id"]).filter(func(i): return i != "ruk") + ["kaia", "rook", "mira", "odile", "sefu", "ines", "tomas", "kesh"]
	var bad := 0
	var t0 := Time.get_ticks_msec()
	var d0: int = main.play.day
	var h0: float = main.hour
	var talks := 0
	for run in (30 if OS.get_cmdline_user_args().has("big") else 2 if shots else 120):
		fresh()
		main.play.flags["kesh_home"] = run % 2 == 0
		main.play.ideas.tag = [{}, {"door": "saved"}, {"door": "broke", "pump": "well"}][run % 3]
		if run % 4 == 3:
			st.f["juno"] = ["cleared", "kind", "cold", "truth"][run / 4 % 4]
			st.f["rhea"] = ["calm", "none"][run / 4 % 2]
		for k in st.lvl:
			st.lvl[k] = rng.randi_range(0, 4)
		for day in 9:
			main.play.day = d0 + day
			main.hour = [11.0, 23.0][rng.randi() % 2]
			main.play.jobs.active = {}
			main.play.jobs._refresh(true)
			main.play.jobs.kesh["state"] = ["lost", "wait", "town", "fire", "fire"][rng.randi() % 5]
			if rng.randf() < 0.3:
				main.play.kit.pack.add("sample", 1)
			for it in ["water", "coolant", "battery", "fuse", "seal", "clamp", "meal"]:
				if rng.randf() < 0.3:
					main.play.kit.pack.add(it, 1)
			for k in RoadKits.KITS:
				st.f[k["id"] + "_n"] = rng.randi_range(1, 3)
				st.f[k["id"] + "_st"] = ["broke", "broke", "broke", "ok"][rng.randi() % 4]
			main.play.encounters.cur = {"id": "", "st": "", "at": Vector2(main.rover.global_position.x, main.rover.global_position.z)} if day % 2 == 0 else {}
			for id in ids:
				if rng.randf() < 0.75:
					talks += 1
					if not talk_to(id, rng):
						bad += 1
			if main.play.jobs.kesh.is_empty():
				main.play.jobs._make_kesh(Vector2(70, -26))
	main.play.encounters.cur = {}
	ok(bad == 0, "%d talks over many days, every one ends (%d bad, %d ms)" % [talks, bad, Time.get_ticks_msec() - t0])
	var missed: Array = V3Tales.all().keys().filter(func(n): return "_" in n and not String(n).ends_with("_news") and not reached.has(n))
	for n in missed:                       # the rare ones by hand, so every step has been on the sheet
		var p := who(String(n).split("_")[0].replace("teo", "teodor") if String(n).begins_with("teo_") else String(n).split("_")[0])
		p["met"] = true
		var v: Dictionary = st._show(p, n, [], [])
		hud.open_convo(main.captain, v["items"], v["line"], {"id": p["id"], "name": p["name"], "role": p["role"]}, {"you": ["You", "Something fairly long to say to them.", false], "chips": v["chips"]})
		ok(Rect2(Vector2(0, hud.safe_top), hud.vsize()).encloses(hud.talk.rect()) and not v["items"].is_empty(), "%s, shown by hand" % n)
	ok(shots or missed.size() < 40, "%d steps came up by themselves, %d by hand" % [V3Tales.all().size() - missed.size(), missed.size()])
	for n in V3Tales.all():
		for q in V3Tales.all()[n]["r"]:
			if q.has("k"):
				ok(String(q.get("aim", "")) != "", "%s: its skill row says what he is after" % n)
	ok(hints.size() > 60, "%d different hints, each as good as its word" % hints.size())
	var all_leads := 0
	for id in V3Tales.all():
		all_leads += (V3Tales.all()[id]["r"] as Array).filter(func(q): return q.has("lead")).size()
	ok(shots or leads_seen.size() == all_leads, "%d of %d lines that bring a reply up were said, each with its reply" % [leads_seen.size(), all_leads])
	for id in V3Tales.all():
		for q in V3Tales.all()[id]["r"]:
			if q.has("lead") and not leads_seen.has(q["lead"]):
				print("  never said: %s: %s [%s]" % [id, q["lead"], q["if"]])
	if OS.get_cmdline_user_args().has("hints"):
		for h in hints:
			print("  HINT ", h, " ", hints[h])
	print("  tallest sheet %d of %d at %s" % [tallest / V3Style.unit, hud.vsize().y / V3Style.unit, tall_at])
	main.play.day = d0
	main.hour = h0
	hud.close_convo()
	doors()
	print("DONE fails=%d" % fails)
	if not shots:
		quit(1 if fails > 0 else 0)
		return false
	main.set_process(true)
	fresh()
	main.play.jobs._make_kesh(Vector2(70, -26))
	main.play.jobs.kesh["state"] = "lost"
	pic = 0
	return false

func row(t: String) -> int:
	for k in hud.talk.rows.size():
		if t in String(hud.talk.rows[k][1]):
			return k
	return -1

func say(t: String) -> void:
	var k := row(t)
	if k < 0:
		ok(false, "no reply '%s' among %s" % [t, str(hud.talk.rows.map(func(r): return r[1]))])
		return
	hud.talk.pick(k)

## through the game's own doors: one story carried from one person to the next, work, the squad, Kesh, the save
func doors() -> void:
	fresh()
	var ppl = main.play.people
	main.play.jobs.active = {}
	main.play.flags["kesh_home"] = true
	main.convo_say("talk:nadia")
	ok(hud.talk.line.begins_with("You walk like someone with a ship"), "Nadia, the first time")
	say("What keeps you in Halden?")
	say("What's in it?")
	hud.talk.t = 1000.0
	say("I'll take it to him.")
	ok(st.f.get("nadia_letter", "") == "carried", "the letter is with him")
	say("That first.")
	ok(not hud.talking(), "his goodbye closes the window")
	main.convo_say("talk:halvar")
	say("I've a letter for you.")
	say("He looked happy")
	ok(st.f.get("halvar_told", "") == "you" and float(who("nadia")["tie"]) > 5.0, "Halvar has read it, Nadia hears of it")
	hud.close_convo()
	main.convo_say("talk:nadia")
	ok(hud.talk.line.begins_with("He read it. Standing up."), "and says so (%s)" % hud.talk.line)
	hud.close_convo()
	main.play.jobs._refresh(true)
	if main.play.jobs.offers.filter(func(o): return o["giver"] == "senna").is_empty():
		ok(false, "no work from Senna")
	main.convo_say("talk:senna")
	ok(V3FolkMore.WORK["senna"]["lead"] in hud.talk.line, "Senna brings it up")
	say("What's the job?")
	ok("credits" in hud.talk.line, "Senna's work: %s" % hud.talk.line)
	say("I'll take it.")
	ok(main.play.jobs.active.get("kind", "") == "haul" and hud.talk.line == V3FolkMore.WORK["senna"]["take"], "taken, in her own words")
	hud.close_convo()
	main.play.cargo.clear()
	main.play.jobs.active = {}
	main.convo_say("ask:lio")
	ok(ppl.clues_known.size() > 0, "ASK AROUND goes to what they have heard (%s)" % hud.talk.line)
	hud.close_convo()
	who("gus")["tie"] = -40.0
	main.convo_say("talk:gus")
	ok(hud.talk.line == "Wrong door." and hud.talk.rows.size() == 2, "somebody he has wronged")
	say("I'm sorry")
	ok(float(who("gus")["tie"]) > -30.0 and hud.talk.line.begins_with("Right. Well."), "and made up with")
	hud.close_convo()
	main.play.jobs.active = {"id": "x", "kind": "find", "sub": "", "title": "Find Kesh", "pay": 500, "giver": "rhea", "stage": "go", "accepted_at": 0.0}
	main.play.jobs._start_find()
	main.convo_say("talk:petr")
	say("Seen her?")
	ok("thinking of a word" in hud.talk.line and row("What did you grow") < 0 and hud.talk.rows.size() > 1, "Petr about Kesh, then his own page again (%s)" % hud.talk.line)
	hud.close_convo()
	main.play.jobs._end_find(false)
	main.play.jobs.active = {}
	# the squad
	main.captain.visible = true
	var rk: Node3D = main.play.crew.node_of("Rook")
	rk.visible = true
	rk.global_position = main.captain.global_position + Vector3(1.5, 0, 1)
	ok(st.crew_talk("Rook") and hud.talk.who["kind"] == "crew" and hud.talk.line != "", "Rook, for a real talk (%s)" % hud.talk.line)
	say("What are you writing?")
	ok(hud.talk.line.begins_with("To my girl"), "his letter")
	hud.close_convo()
	if main.play.get("asks") != null:
		main._parked = true
		main.play.asks.show("Rook", "talk")
		main.play.asks.choose("chat")
		ok(hud.talking() and hud.talk.who["name"] == "Rook" and row("I need something from you.") >= 0, "the squad window's word with Rook opens it (%s)" % str(hud.talk.rows.map(func(r): return r[1])))
		say("I need something from you.")
		ok(main.play.asks.open == "main" and main.play.asks.who == "Rook", "and back to the squad window from there")
		main.play.asks.close()
		main.play.asks.fav = "promise"
		main.convo_say("talk:kofi")
		say("a bit strange")
		ok(main.play.asks.fav == "bolt", "Kofi still has Rook's bolt (%s)" % hud.talk.line)
		hud.close_convo()
	rk.global_position += Vector3(30, 0, 0)
	ok(not st.crew_talk("Rook") and not hud.talking(), "too far off: no")
	# Kesh
	main.play.flags["kesh_home"] = false
	main.play.jobs.active = {"id": "x", "kind": "find", "sub": "", "title": "Find Kesh", "pay": 500, "giver": "rhea", "stage": "go", "accepted_at": 0.0}
	main.play.jobs._make_kesh(Vector2(main.captain.position.x + 1.5, main.captain.position.z + 1.0))
	main._play_press("job_kesh_talk")
	ok(hud.talking() and hud.talk.who["name"] == "Kesh" and row("taking you home") >= 0 or row("get that case") >= 0, "Kesh in the window: %s" % str(hud.talk.rows.map(func(r): return r[1])))
	say("taking you home")
	ok(not hud.talking() and main.play.jobs.kesh["state"] == "follow", "she comes along")
	# the save
	var sv = JSON.parse_string(JSON.stringify(st.save_state()))
	var s2 := V3Story.new()
	s2.load_state(sv)
	ok(s2.f.get("nadia_letter", "") == "given" and s2.seen.has("nadia_why") and s2._ties.has("rook"), "the save keeps it all")
	s2.free()

func pictures() -> bool:
	var k := pic / 40
	if k >= PICS.size():
		quit(0)
		return false
	var id: String = PICS[k][0]
	match pic % 40:
		0:
			hud.close_convo()
			main.play.jobs.active = {}
			var p := who(id)
			var n: Node3D = p.get("node") if p.has("node") else main.play.people.node_of(p)
			main.captain.position = n.global_position + Vector3(1.2, 0, 1.6)
		22:
			if PICS[k][1] is String:
				var p2 := who(id)
				p2["met"] = true
				var v: Dictionary = st._show(p2, PICS[k][1], [], [])
				hud.open_convo(p2["node"] if p2.has("node") else main.play.people.node_of(p2), v["items"], v["line"], {"id": id, "name": p2["name"], "role": p2["role"], "kind": p2.get("kind", "town")})
			else:
				main.convo_say("talk:" + id)
				for i in int(PICS[k][1]):
					hud.talk.pick(0)
			hud.talk.t = 1000.0
		39:
			DirAccess.make_dir_recursive_absolute("/tmp/w")
			root.get_texture().get_image().save_png("/tmp/w/tale_%s_%d.png" % [id if PICS[k][1] is int else PICS[k][1], int(hud.vsize().x)])
	pic += 1
	return false
