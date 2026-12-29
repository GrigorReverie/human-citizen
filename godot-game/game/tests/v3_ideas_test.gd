extends SceneTree
## The crew's plans (Grigor 12-29 picked "Crew plans, alone and in pairs"): every plan of one problem played through:
## talk, faces, disagreement, the walk, the work, what comes of it, and everyone back with him.
##   PROB=door|pump PART=0..3 (a quarter each, none = all) xvfb-run -a godot --headless --fixed-fps 30 --path . -s res://tests/v3_ideas_test.gd
## (needs `godot --headless --path . --import` once, for the new class names)
var main
var pl
var id
var f := 0
var fails := 0
var todo := []
var cur := []
var t0 := 0
var cr0 := 0
var seen := []
var worst := 0.0
var notes := []

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
	print(("PASS " if c else "FAIL ") + what)

func _initialize() -> void:
	seed(5)
	id = OS.get_environment("PROB") if OS.get_environment("PROB") != "" else "door"
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "1", "t": "10", "at": "124,-40" if id == "door" else "74,-40"})
	root.add_child(main)

func _put_crew() -> void:
	var i := 0
	for n in V3IdeasWords.ORDER:
		var q: Vector3 = main.captain.global_position + Vector3(-4 + 2 * i, 0, 3)
		pl.crew.node_of(n).global_position = Vector3(q.x, main.ground.height_at(q.x, q.z), q.z)
		i += 1

func _process(_d) -> bool:
	f += 1
	if f == 30:
		pl = main.play
		pl.noted.connect(func(t): notes.append(t))
		main.rover.position = Vector3(112, main.rover.position.y, -14)
		main.rover.dismount()
		pl.press("crew_all:follow")
		for n in V3IdeasWords.ORDER:
			if pl.crew.orders.get(n, "") != "follow":
				pl.crew.order(n, "follow")
		_put_crew()
		var w: Dictionary = V3IdeasWords.PROBLEMS[id]
		var all := []
		for k in w["plans"]:
			all.append([k])
		for k in w["pairs"]:
			all.append(Array(k.split(" ")))
		var part := int(OS.get_environment("PART"))
		for i in all.size():
			if OS.get_environment("PART") == "" or i % 4 == part:
				todo.append(all[i])
		print("rover crew states ", pl.crew.orders)
	if f < 200:
		return false
	var I: V3Ideas = pl.ideas
	if cur.is_empty():
		if todo.is_empty():
			print("DONE fails=%d worst=%.1fs" % [fails, worst])
			quit()
			return true
		cur = todo.pop_front()
		pl.press("idea_test:" + id)
		pl.jobs.credits = 1200
		_put_crew()
		t0 = f
		notes.clear()
		return false
	var s: String = I.st[id]["state"]
	if s == "call" and f - t0 > 20 and pl.roles.task.is_empty():      # (Sefu may still be seeing to Kaia)
		if id == "door":
			ok(main._solid(Vector3(123.5, 1, -49.5)) and main._solid(Vector3(129.5, 1, -49.5)), "both doors are shut")
		ok(pl.markers().any(func(m): return m["key"] == "idea_" + id), "a mark over the one who calls")
		pl.press("idea:" + id)
		var v := I.view()
		ok(v["name"] == ("Ama" if id == "door" else "Wenna") and v["rows"][-1][0] == "end" and v["rows"].size() <= 4, "she says what is wrong; the way out is last")
		I.choose("go:huddle")
		v = I.view()
		ok(v["faces"].size() == 5 and v["faces"].all(func(e): return e["here"]), "%s: all five can speak up" % " ".join(cur))
		for n in cur:
			I.pick(n)
		v = I.view()
		ok(v["text"].begins_with(I.plan(id, cur)["say"]) and v["rows"].size() <= 4, "%s: %s" % [v["name"], v["text"]])
		var no: bool = I.plan(id, cur).has("no")
		ok(no != v["rows"].any(func(r): return r[0] == "do"), "Do it is there only for a real plan")
		if no:
			I.close()
			cur = []
			return false
		if cur.size() == 1:
			ok(v["rows"].any(func(r): return String(r[0]).begins_with("with:")), "somebody sees it differently")
		cr0 = pl.jobs.credits
		I.choose("do")
		ok(I.open == "" and I.st[id]["state"] == "work" and pl.jobs.credits == cr0 - int(I.plan(id, cur).get("cr", 0)), "they go, and it is paid")
		t0 = f
	elif s == "soak" and not I.st[id].has("seen"):
		ok(I.job.is_empty(), "back with him while it sits overnight, ready at hour %.1f (now %.1f)" % [fmod(float(I.st[id]["until"]), 24.0), main.hour])
		main.hour = 6.99
		if float(I.st[id]["until"]) - I.hours() > 1.0:
			pl.day += 1
		pl._last_hour = 6.99
		t0 = f - 200
		I.st[id]["seen"] = 1
	elif s == "done":
		if f - t0 < 100000 and not I.st[id].has("t"):
			I.st[id]["t"] = f
			worst = maxf(worst, (f - t0) / 30.0)
			ok(I.job.is_empty() and not notes.is_empty(), "%s done in %.1f s: %s" % [" ".join(cur), (f - t0) / 30.0, " | ".join(notes)])
			for n in cur:
				ok(pl.crew.node_of(n).visible and not pl.roles.task.has(n), "%s is back on their feet" % n)
			if id == "door":
				ok(not main._solid(Vector3(129.5, 1, -49.5)) and pl.people.by_id["toby"]["folk"]["node"].visible, "the store is open and Toby is outside")
				ok(is_equal_approx(I.price_k(), 1.25 if I.tag["door"] == "broke" else 0.85), "traders remember it: x%.2f" % I.price_k())
		elif I.st[id].has("t") and f - int(I.st[id]["t"]) > 90:
			ok(I.tell.is_empty(), "the last word was said: %s" % str(pl.people.log[-1]))
			cur = []
	if s == "work" and f - t0 > 30 * 75:
		ok(false, "%s got stuck: %s" % [str(cur), str(I.job)])
		I._stop_work("open")
		cur = []
	return false
