extends SceneTree
## The crew's plans, the rest of it: nobody there, no money, saved half way, a plan that sits overnight, and where he
## first runs into the problem.
##   xvfb-run -a godot --headless --fixed-fps 30 --path . -s res://tests/v3_ideas_save_test.gd
var main
var pl
var f := 0
var n := 0
var fails := 0
var t0 := 0

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
	print(("PASS " if c else "FAIL ") + what)

func _initialize() -> void:
	seed(5)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "1", "t": "10", "at": "150,-20"})
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	if f == 30:
		pl = main.play
		ok(pl.ideas.st["door"]["state"] == "", "nothing is wrong before he has arrived")
	if f < 260:
		return false
	var I: V3Ideas = pl.ideas
	match n:
		0:
			ok(I.st["door"]["state"] == "call", "coming near the depot, Ama is waiting: %s" % I.st["door"]["state"])
			ok(I.st["pump"]["state"] == "", "one problem at a time")
			ok(I.price_k() == 1.0 and pl.body.price("water") == int(pl.body.PRICES.get("water", 0)) if pl.body.PRICES.has("water") else true, "prices are as ever")
			ok(pl.people.items_for(pl.people.by_id["ama"])[0][1] == "idea:door", "tapping Ama herself opens it too")
			pl.press("idea:door")
			I.choose("go:huddle")
			var got: Array = I.here()
			print("here: ", got)
			ok(I.here().is_empty() and I.view()["rows"][0][0] == "gather", "nobody out: he can call them")
			ok(not I.start("door", ["Rook"]), "nobody can do a plan from inside the rover")
			I.choose("gather")
			main.rover.position = Vector3(main.captain.global_position.x + 10, main.rover.position.y, main.captain.global_position.z)
			t0 = f
			n = 1
		1:
			if f - t0 == 60:      # (they stood by the Brask, 170 m off, and are on their way: the rest of the walk is skipped)
				for k in V3IdeasWords.ORDER:
					ok(pl.crew.orders.get(k, "") == "follow", "%s is coming" % k)
					pl.crew.node_of(k).global_position = main.captain.global_position + Vector3(2, 0, 2)
			if f - t0 > 150:
				pl.press("idea_test:pump")
				pl.press("idea:pump")
				I._go("huddle")
				pl.jobs.credits = 100
				I.sel = ["Odile"]
				ok(I.here().size() == 5, "all five are out again: %s" % [I.here()])
				ok(not I.view()["rows"].any(func(r): return r[0] == "do") and I.view()["text"].contains("don't have"), "not enough credits: %s" % I.view()["text"])
				pl.jobs.credits = 1000
				if not I.start("pump", ["Odile"]):
					print("FAIL Odile goes DONE fails=%d" % (fails + 1))
					quit()
					return true
				var paid: int = 1000 - int(pl.jobs.credits)
				var d = JSON.parse_string(JSON.stringify(I.save_state()))
				ok(d["st"]["pump"]["state"] == "open" and int(d["back"]) == paid and paid > 0, "saved in the middle: open again and %d credits back" % paid)
				I._stop_work("open")
				I.load_state(d)
				t0 = f
				n = 2
		2:
			if f - t0 > 20:
				ok(pl.jobs.credits == 1000 and I.st["pump"]["state"] == "open" and I.st["door"]["state"] in ["call", "open"], "loaded")
				ok(main._solid(Vector3(123.5, 1, -49.5)), "the depot is still shut after loading")
				var before: int = main.scatter.solids.size()
				I.st["door"] = {"state": "done", "key": "Kaia Odile", "at_h": 0.0, "until": 0.0}
				I.tag = {"door": "broke", "pump": "well"}
				I.tag_day = pl.day
				var d2 = JSON.parse_string(JSON.stringify(I.save_state()))
				I._shut(false)
				ok(main.scatter.solids.size() == before - 2, "the doors open again without touching other walls")
				I.load_state(d2)
				t0 = f
				n = 3
		3:
			if f - t0 > 20:
				ok(is_equal_approx(I.price_k(), 1.25), "the wrecked door still costs him after loading")
				ok(I._drawn.has("ideas_well") and I.well_near(V3Ideas.WELL), "the second well is there after loading")
				pl.day += 3
				ok(I.price_k() == 1.0, "three days later it is forgotten")
				print("DONE fails=%d" % fails)
				quit()
				return true
	return false
