extends SceneTree
## Pip's playtest of UI round 2 (you, people, the test checklist), on Halden, with real touch events:
##   tap the captain = a thought (quiet bubble, not logged), again = a different one; hold on him = his own ring,
##   STATUS opens YOU, MAP opens Map; REST kneels and fills Rest, walking ends it; Wenna: hold = ring with LOOK,
##   LOOK = a thought naming Wenna; greet = his line first, Wenna's bubble waits, the card shows You: and the reply;
##   Kaia far in the squad = radio orders in the ring; MENU > TESTS: answer chips, comment, SUBMIT writes the record.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704 --fixed-fps 30 --path . -s res://tests/ui2_test.gd

var main
var steps := []
var si := 0
var t := 0.0
var fails := 0
var frames := 0
var mem := {}


func ok(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		fails += 1


func step(name: String, timeout: float, fn: Callable) -> void:
	steps.append({"name": name, "timeout": timeout, "fn": fn})


func cap():
	return main.captain


func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func touch(i: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(pos)
	e.pressed = down
	Input.parse_input_event(e)


func cap_sp() -> Vector2:
	return main.rig.camera.unproject_position(cap().global_position + Vector3(0, 0.9, 0))


func person_sp(p) -> Vector2:
	return main.rig.camera.unproject_position(p.world_pos() + Vector3(0, 0.9, 0))


func labels(items: Array) -> Array:
	var out := []
	for it in items:
		out.append(it[0])
	return out


func pick(label: String) -> bool:
	return main.hud.ring_pick_label(label)


func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
	var hold := func(s: float) -> Callable:
		return func(_d): return t > s
	step("settle", 5.0, hold.call(1.0))
	step("tap the captain = a thought", 6.0, func(_d):
		var sp: Speech = main.hud.speech
		if not mem.has("a"):
			mem["a"] = true
			mem["heard"] = sp.heard.size()
			touch(0, cap_sp(), true)
			touch(0, cap_sp(), false)
			return false
		if t < 0.5:
			return false
		var th := sp.thought_now()
		ok(th != "", "a thought shows over him: \"%s\"" % th)
		ok(sp.heard.size() == mem["heard"], "a thought is not logged as heard")
		var shown := false
		for b in sp.bubbles:
			if b.get("thought", false) and b["node"].visible:
				shown = true
		ok(shown, "the thought bubble is on screen")
		mem["th1"] = th
		ok(not cap().routing(), "tapping himself does not walk him")
		return true)
	step("tap again = a different thought", 6.0, func(_d):
		var sp: Speech = main.hud.speech
		if not mem.has("b"):
			mem["b"] = true
			touch(0, cap_sp(), true)
			touch(0, cap_sp(), false)
			return false
		if t < 0.5:
			return false
		ok(sp.thought_now() != "" and sp.thought_now() != mem["th1"], "second thought differs: \"%s\"" % sp.thought_now())
		return true)
	step("thirst shows in his thoughts", 3.0, func(_d):
		main.vitals.water = 0.15
		var th: String = main.hud.thoughts.think()
		ok(th.contains("canteen") or th.contains("dust") or th.contains("galley"), "thirsty thought first: \"%s\"" % th)
		main.vitals.water = 0.8
		return true)
	step("hold on the captain = his own ring", 6.0, func(_d):
		if not mem.has("c"):
			mem["c"] = true
			touch(0, cap_sp(), true)
			return false
		if t < 0.7:
			return false
		touch(0, cap_sp(), false)
		var ls: Array = main.hud.ring_labels()
		ok(main.hud.ring_menu.visible, "the ring is open")
		for want in ["STATUS", "MAP", "JOURNAL", "SHIP", "MODE", "DRINK", "REST"]:
			ok(ls.has(want), "self ring has %s" % want)
		var vr: Rect2 = main.hud.safe_rect
		var inside := true
		for b in main.hud.ring_menu.buttons:
			if not vr.grow(1.0).encloses(Rect2(b.position, b.size)):
				inside = false
		ok(inside, "every ring button inside the safe area")
		ok(pick("STATUS"), "picked STATUS")
		return true)
	step("STATUS opens YOU", 4.0, func(_d):
		if t < 0.4:
			return false
		var mg = main.mobiglas
		ok(mg.is_open and mg.current == "you", "the mobiGlas opened on YOU (%s)" % mg.current)
		mg.close()
		return true)
	step("MAP opens Map", 6.0, func(_d):
		if not mem.has("e"):
			if t < 0.6:
				return false
			mem["e"] = true
			main.hud.open_ring(cap_sp())
			return false
		if not mem.has("e2"):
			mem["e2"] = true
			ok(pick("MAP"), "picked MAP")
			return false
		if t < 1.2:
			return false
		ok(main.mobiglas.is_open and main.mobiglas.current == "map", "the mobiGlas opened on Map")
		main.mobiglas.close()
		return true)
	step("REST kneels and fills Rest; walking ends it", 20.0, func(_d):
		var v = main.vitals
		if not mem.has("f"):
			if t < 0.6:
				return false
			mem["f"] = true
			v.rest = 0.4
			main.hud.open_ring(cap_sp())
			ok(pick("REST"), "picked REST")
			mem["r0"] = v.rest
			return false
		if t < 3.0:
			return false
		if not mem.has("f2"):
			mem["f2"] = true
			ok(v.resting and cap().stance == 1, "resting, kneeling")
			ok(v.rest > mem["r0"] + 0.005, "Rest went up (%.3f -> %.3f)" % [mem["r0"], v.rest])
			cap().stance = 0
			cap().go_to("world", Vector2(cap().global_position.x + 4.0, cap().global_position.z))
			return false
		if t < 4.5:
			return false
		ok(not v.resting, "standing up and walking ends the rest")
		cap().stop_route()
		return true)
	step("Wenna: hold = the ring with LOOK", 8.0, func(_d):
		var w = main.people.by_id["wenna"]
		if not mem.has("g"):
			mem["g"] = true
			main.test_go("wenna")
			return false
		if t < 1.0:
			return false
		if not mem.has("g2"):
			mem["g2"] = true
			main.hud.open_ring(person_sp(w))
			var ls: Array = main.hud.ring_labels()
			ok(ls.has("TALK") and ls.has("LOOK"), "Wenna's ring: %s" % ", ".join(ls))
			ok(pick("LOOK"), "picked LOOK")
			return false
		var th: String = main.hud.speech.thought_now()
		ok(th.contains("Wenna"), "LOOK thought names Wenna: \"%s\"" % th)
		return true)
	step("tap Wenna: his line first, Wenna's waits; the ring has the rest", 6.0, func(_d):
		var w = main.people.by_id["wenna"]
		var sp: Speech = main.hud.speech
		if not mem.has("h"):
			mem["h"] = true
			main.hud.tap_person(w)
			ok(not main.hud.card_open, "no talk box: a tap just talks")
			var last: Array = sp.heard.slice(sp.heard.size() - 2)
			ok(last.size() == 2 and last[0]["who"] == "You" and last[1]["who"] == "Wenna", "heard: You then Wenna (%s)" % str(last.map(func(x): return x["who"])))
			var wb = null
			for b in sp.bubbles:
				if b["person"] == w:
					wb = b
			ok(wb != null and float(wb["t"]) < 0.0, "Wenna's bubble waits for the captain's line")
			main.hud.open_ring(person_sp(w))
			var ls: Array = main.hud.ring_labels()
			ok(ls.has("TALK") and ls.has("GREET") and ls.has("RUMOURS") and ls.has("HELP") and ls.has("RUDE") and ls.has("LOOK"), "everything the talk box had is on the ring: %s" % ", ".join(ls))
			ok(pick("RUMOURS"), "picked RUMOURS")
			return false
		if t < 1.0:
			return false
		var hd: Array = main.hud.speech.heard
		ok(hd[-2]["who"] == "You" and hd[-1]["who"] == "Wenna", "rumour from the ring: his line, Wenna's answer")
		return true)
	step("Kaia far in the squad: orders by radio", 6.0, func(_d):
		var k = main.people.by_id["kaia"]
		if not mem.has("i"):
			mem["i"] = true
			main.test_go("far")
			return false
		if t < 1.0:
			return false
		var d: float = k.world_pos().distance_to(cap().global_position)
		ok(d > 15.0 and main.people.squad.has(k), "Kaia is in the squad, %d m off" % roundi(d))
		main.people.clear_selection()
		main.hud.refresh_squad()
		main.hud._face(k)
		ok(k.get_meta("sel", false), "tap a face selects")
		main.hud._face(k)
		ok(not k.get_meta("sel", false) and not main.hud.ring_menu.visible, "tap the face again lets her go, no menu")
		main.hud._face_hold(k, main.hud._squad)
		ok(main.hud.side_list.visible and main.hud.side_list.labels().has("BACK TO POST"), "hold the face = Kaia's orders as a list (%s)" % ", ".join(main.hud.side_list.labels()))
		main.hud.side_list.close()
		main.hud.open_ring(person_sp(k))
		ok(main.people.selected().size() == main.people.squad.size() and not main.hud.ring_menu.visible, "hold on a squad member in the world selects the whole squad (Grigor 2026-12-15)")
		main.people.clear_selection()
		var ls: Array = []
		for it in main.hud.person_items(k):
			ls.append(it[0])
		ok(ls.has("TALK") and ls.has("LOOK") and (ls.has("FOLLOW") or ls.has("HOLD HERE")), "Kaia's ring (face tapped twice): %s" % ", ".join(ls))
		main.hud.close_ring()
		return true)
	step("MENU > TESTS: answers, comment, SUBMIT", 6.0, func(_d):
		var u = main.ui
		if not mem.has("j"):
			mem["j"] = true
			# start from no saved answers, whatever round key the checklist has now
			var key: String = str(main.test_checks().get("key", "")) if main.has_method("test_checks") else ""
			for k in [key, "halden-ui2"]:
				var fp := TestChecks.SAVE % k
				if k != "" and FileAccess.file_exists(fp):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(fp))
			u.tests = null
			u.tab = "TESTS"
			u.show_panel(true)
			return false
		if t < 0.6:
			return false
		var tc: TestChecks = u.tests
		ok(tc != null and tc.spec["items"].size() >= 12, "the TESTS tab lists %d checks" % (tc.spec["items"].size() if tc else 0))
		tc._answer(0, "ok")
		tc._answer(1, "problem")
		tc._answer(2, "skip")
		tc._answer(2, "skip")
		ok(tc.answers.get("0") == "ok" and tc.answers.get("1") == "problem" and not tc.answers.has("2"), "chips set, a second tap clears")
		tc._edits["all"].text = "The thought bubble is nice."
		tc._edits["all"].text_changed.emit()
		tc._edits["1"].text = "Same thought twice in a row."
		tc._edits["1"].text_changed.emit()
		ok(tc._edits.size() == tc.spec["items"].size() + 1, "a note box on every check, plus one at the end (%d)" % tc._edits.size())
		tc.submit()
		var f := FileAccess.get_file_as_string("user://test_checks_sent.json")
		var rec = JSON.parse_string(f)
		ok(rec is Dictionary and rec["comment"] == "The thought bubble is nice." and rec["answers"][1]["answer"] == "problem" and rec["answers"][1]["note"] == "Same thought twice in a row." and rec["answers"][0]["note"] == "", "SUBMIT wrote the record with answers, per-check notes and comment")
		ok(tc.sent_at != "", "marked as sent")
		var go_n := 0
		for b in _all_buttons(u._body):
			if b.text == "GO THERE":
				go_n += 1
		ok(go_n >= 5, "GO THERE buttons on the checks that have a spot (%d)" % go_n)
		u.show_panel(false)
		return true)
	step("reload keeps the answers", 3.0, func(_d):
		var tc2 := TestChecks.new(main, main.ui)
		ok(tc2.answers.get("1") == "problem" and tc2.comment == "The thought bubble is nice." and tc2.notes.get("1") == "Same thought twice in a row.", "answers, notes and comment come back after a reload")
		return true)


func _all_buttons(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is Button:
			out.append(c)
		out.append_array(_all_buttons(c))
	return out


func _process(d: float) -> bool:
	frames += 1
	if frames > 30 * 300:
		print("FAIL  whole test timed out")
		quit(1)
		return true
	if main.flight == null or frames < 5:
		return false
	if si >= steps.size():
		print("\n%s  UI round 2 playtest: %d failed" % ["OK" if fails == 0 else "FAILED", fails])
		quit(1 if fails > 0 else 0)
		return true
	t += d
	var s: Dictionary = steps[si]
	if s["fn"].call(d):
		print("----  %s (%.1f s)" % [s["name"], t])
		si += 1
		t = 0.0
	elif t > s["timeout"]:
		ok(false, "TIMEOUT: " + s["name"])
		si += 1
		t = 0.0
	return false
