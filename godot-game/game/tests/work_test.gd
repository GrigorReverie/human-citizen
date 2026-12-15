extends SceneTree
## Batch 5: job board, haul missions, pay, late rush, pitches, clues, talk that learns.
## Run: godot --headless --fixed-fps 30 -s res://tests/work_test.gd
var main
var f := 0
var fails := 0


func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(c: bool, msg: String) -> void:
	print(("PASS " if c else "FAIL ") + msg)
	if not c:
		fails += 1


func _process(_d: float) -> bool:
	f += 1
	var sy: GameSystems = main.systems
	var jb: Jobs = sy.jobboard
	var st: ShipState = sy.life.state
	if f == 5:
		ok(jb != null and jb.offers.size() == 3, "the board has 3 offers")
		main.captain.place_world(Vector3(Jobs.BOARD.x, 0.05, Jobs.BOARD.y))
	if f == 10:
		ok(jb.near_board() and sy.actions().any(func(a): return a[1] == "job_take"), "TAKE JOB at the board")
		var s0 := jb.sel
		sy.press("job_next")
		ok(jb.sel != s0, "NEXT JOB cycles")
		var cr0: int = st.credits
		var o: Dictionary = jb.offers[jb.sel]
		sy.press("job_take")
		ok(not jb.active.is_empty() and jb.offers.size() == 2, "job taken")
		ok(jb.accept().begins_with("You already have a job"), "only one job at a time")
		# pick up
		main.captain.place_world(Vector3(jb.spot_vec(o["from"]).x, 0.05, jb.spot_vec(o["from"]).y))
		var hold0 := st.hold.count("crate")
		o = jb.active
	if f == 15:
		ok(sy.actions().any(func(a): return a[1] == "job_load"), "LOAD CRATES at the pickup")
		var before: int = st.hold.count("crate")
		sy.press("job_load")
		ok(st.hold.count("crate") == before + int(jb.active["crates"]) and jb.active["stage"] == "deliver", "crates in the hold, stage deliver")
		main.captain.place_world(Vector3(jb.spot_vec(jb.active["to"]).x, 0.05, jb.spot_vec(jb.active["to"]).y))
	if f == 20:
		ok(sy.actions().any(func(a): return a[1] == "job_unload"), "UNLOAD at the drop")
		st.hold.strapped = true
		ok(jb.unload_crates().begins_with("The straps"), "straps stop the unload")
		st.hold.strapped = false
		var cr: int = st.credits
		var pay: int = int(jb.active["pay"])
		var said := jb.unload_crates()
		ok(said.begins_with("Delivered") and st.credits == cr + pay, "paid %d: %s" % [pay, said])
		ok(jb.active.is_empty() and jb.done_count == 1, "job done")
		# late rush pays half
		var late := {"id": "x", "kind": "rush", "from": 0, "to": 1, "crates": 1, "pay": 100, "limit": 3.0, "giver": "", "stage": "deliver", "accepted": sy.now_hours() - 5.0, "title": "t"}
		jb.active = late
		st.hold.add("crate", 1)
		main.captain.place_world(Vector3(jb.spot_vec(1).x, 0.05, jb.spot_vec(1).y))
		var cr2: int = st.credits
		jb.unload_crates()
		ok(st.credits == cr2 + 50, "late rush pays half (%d)" % (st.credits - cr2))
		# pitch
		var senna: Person = main.people.by_id["senna"]
		ok(jb.pitch(senna) == Jobs.PITCH["Cargo hand"] and jb.pending_from(senna), "Senna pitches a job")
		senna.tie = 20.0
		ok(jb.pending_from(senna), "the pitched job waits on the table")
		var n0 := jb.offers.size()
		var t0 := senna.tie
		jb.accept_from(senna)
		ok(jb.offers.size() == n0 - 1 and not jb.active.is_empty() and jb.active["giver"] == "senna", "took Senna's job")
		jb.active["stage"] = "deliver"
		st.hold.add("crate", int(jb.active["crates"]))
		main.captain.place_world(Vector3(jb.spot_vec(jb.active["to"]).x, 0.05, jb.spot_vec(jb.active["to"]).y))
		jb.unload_crates()
		ok(senna.tie > t0, "Senna thinks better of him (%.0f)" % senna.tie)
		# hostile person gives nothing
		var rhea: Person = main.people.by_id["rhea"]
		rhea.tie = -40.0
		var ivo: Person = main.people.by_id["ivo"]
		ivo.tie = -40.0
		ok(jb.pitch(ivo) == "I have nothing for you.", "a person who dislikes him has no work")
		# clues
		var c1 := sy.clues.next_for(senna)
		ok(not c1.is_empty() and c1["id"] == "cave", "first clue is the cave")
		sy.ask_around(senna)
		ok(sy.clues.known.has("cave") and main.people.leads.size() >= 1, "clue goes in the journal as words")
		ok(sy.clues.next_for(ivo).is_empty(), "no clue from someone who dislikes him")
		ok(sy.clues.hint_places() == ["cave"], "hints name places only")
		# talk that learns
		var t: TalkLearn = sy.talk
		ok(t.ask("any gig going?")["topic"] == "work", "'gig' is understood as work")
		ok(t.ask("what is the craic")["known"] == false, "an unknown line is kept")
		ok(t.choose("rumour") and t.classify("what is the craic") == "rumour", "tapping a choice teaches it")
		ok(t.ask("what is the craic")["topic"] == "rumour", "next time it is known")
		ok(t.unknown_rate() < 0.5, "unknown rate falls (%.2f)" % t.unknown_rate())
		ok(t.choices(senna, jb).size() == 3, "three choices offered")
		print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
		quit(fails)
	return false
