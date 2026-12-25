extends SceneTree
## Conversations that go somewhere (gameplay round G8, 2026-12-21): after TALK the person answers and the captain gets
## reply chips (people.replies): ask -> clue -> where exactly / who else; charm -> their story, kind words warm the tie;
## deal -> pitch, haggle (the tie decides), take; provoke -> sorry or double down; a cold person only takes an apology.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_talk_test.gd
var main
var pp
var f := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "at": "76,-24", "zoom": "30"})
	root.add_child(main)

func _ids(ch: Array) -> Array:
	return ch.map(func(c): return String(c[1]).split(":")[0] + ":" + (String(c[1]).split(":")[1] if String(c[1]).begins_with("say:") else ""))

func _has(ch: Array, head: String) -> bool:
	for c in ch:
		if String(c[1]).begins_with(head):
			return true
	return false

func _process(_d) -> bool:
	f += 1
	if f == 40:
		pp = main.play.people
		var s: Dictionary = pp.by_id.get("senna", {})
		ok(not s.is_empty(), "Senna is in town")
		main.play.jobs.offers = []
		main.play.press("talk:senna")
		var ch: Array = pp.replies(s)
		ok(ch.size() == 4 and String(ch[3][1]) == "bye:senna", "four chips, Bye last")
		ok(_has(ch, "say:news:") and _has(ch, "say:self:") and _has(ch, "say:need:"), "ask / charm / deal chips")
		for c in ch:
			ok(String(c[1]).ends_with(":senna") and String(c[2]) != "" or String(c[1]).begins_with("bye"), "chip '%s' names her and carries his line" % c[0])
		# ask: a clue in words, then where exactly / who else
		pp.clues_known = []
		var l: String = main.play.press("say:news:senna")
		ok(l != "" and pp.clues_known.size() == 1, "WHAT'S NEW gives a clue (%s)" % l.left(40))
		ch = pp.replies(s)
		ok(_has(ch, "say:where:") and _has(ch, "say:who:"), "follow-ups on the clue")
		var w: String = main.play.press("say:where:senna")
		ok(w == V3Talk.MORE[pp.clues_known[0]], "WHERE EXACTLY: more words, no marker")
		var who: String = main.play.press("say:who:senna")
		ok(who.begins_with("Ask "), "WHO ELSE KNOWS names someone (%s)" % who)
		# charm
		var t0: float = s["tie"]
		main.play.press("say:self:senna")
		ok(pp.log[-1][1] == V3Talk.SELF_BY["senna"][0], "HOW ARE YOU: her own story")
		ch = pp.replies(s)
		ok(_has(ch, "say:self2:") and _has(ch, "say:kind:") and _has(ch, "say:rile:"), "go on / kind / jab")
		main.play.press("say:kind:senna")
		ok(absf(float(s["tie"]) - t0 - 2.0) < 0.01, "kind words warm the tie +2")
		main.play.press("say:kind:senna")
		ok(absf(float(s["tie"]) - t0 - 2.0) < 0.01, "only once a day")
		# provoke
		main.play.press("say:self:senna")
		main.play.press("say:rile:senna")
		ok(absf(float(s["tie"]) - t0 + 3.0) < 0.01, "a jab costs 5")
		ch = pp.replies(s)
		ok(_has(ch, "say:sorry:") and _has(ch, "say:spit:"), "sorry or double down")
		main.play.press("say:spit:senna")
		ch = pp.replies(s)
		ok(ch.size() == 1 and String(ch[0][1]) == "bye:senna", "she turns her back: only Leave")
		s["tie"] = -40.0
		s["conv"] = "open"
		ch = pp.replies(s)
		ok(ch.size() == 2 and _has(ch, "say:sorry:"), "a cold person only takes an apology")
		# deal: pitch, haggle refused at a low tie, accepted at a warm one
		s["tie"] = 5.0
		main.play.jobs.offers = [{"id": "t1", "kind": "haul", "sub": "std", "title": "Crates to the forest camp", "pay": 420, "giver": "senna", "text": ""}]
		main.play.press("talk:senna")
		ch = pp.replies(s)
		ok(_has(ch, "say:work:"), "GOT WORK? when she has a job")
		var p: String = main.play.press("say:work:senna")
		ok(p.find("420") >= 0, "the pitch names the pay")
		ch = pp.replies(s)
		ok(_has(ch, "say:take:") and _has(ch, "say:haggle:"), "take it or haggle")
		main.play.press("say:haggle:senna")
		ok(int(main.play.jobs.offers[0]["pay"]) == 420, "haggle refused: she doesn't know him well enough")
		ok(not _has(pp.replies(s), "say:haggle:"), "one haggle per job")
		main.play.jobs.offers = [{"id": "t2", "kind": "haul", "sub": "std", "title": "Crates to the forest camp", "pay": 420, "giver": "senna", "text": ""}]
		s["tie"] = 20.0
		main.play.press("say:work:senna")
		main.play.press("say:haggle:senna")
		ok(int(main.play.jobs.offers[0]["pay"]) == 480, "warm tie: haggled up to 480")
		main.play.press("say:take:senna")
		ok(main.play.jobs.active.get("pay", 0) == 480 and main.play.jobs.active["giver"] == "senna", "TAKE IT: the job is his at the haggled pay")
		ok(_has(pp.replies(s), "say:news:"), "and the talk goes on")
		main.play.jobs.abandon()
		print("play_talk_test: %d failed" % fails)
		quit(1 if fails > 0 else 0)
	if f > 600:
		ok(false, "timed out")
		quit(1)
	return false
