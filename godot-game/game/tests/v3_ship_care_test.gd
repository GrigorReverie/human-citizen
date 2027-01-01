extends SceneTree
## Maintenance and checkups aboard the Brask (Grigor 2027-01-01): ten systems in her rooms, each can be walked to and has its
## menu there; Tomas stops faults by himself and works through what he is asked for with parts from the shelf; Sefu sees the
## captain on the table and the crew one after another; the same in the air with him on his feet, and by the clock while
## he sits at the controls; saving.
## godot --headless --fixed-fps 30 --path . -s tests/v3_ship_care_test.gd [-- part=walk|fix|med|air|seat|squad|grade] [shots=<dir>]
var main
var w
var care
var parts := ["walk", "fix", "med", "air", "seat", "squad", "grade"]
var part := ""
var shots := ""
var fails := 0
var f := 0
var step := 0
var t0 := 0
var todo := []
var was := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + part + ": " + what)
	if not c:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			parts = [a.trim_prefix("part=")]
		if a.begins_with("shots="):
			shots = a.trim_prefix("shots=")
	next()

func next() -> void:
	part = parts.pop_front()
	step = 0
	f = 0
	if main != null:
		main.free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "0", "wx": "0", "ship": "brask", "steps": "1", "welcome": "0", "t": "10", "at": "-40,9", "squad": "pick", "dpr": "3" if shots != "" else "1"})
	root.add_child(main)
	RenderingServer.render_loop_enabled = false

func inside(lv: String, x: float, z: float) -> void:
	main.captain.position = main._ship_at + Vector3(x, 0, z)
	main.sk.decks.level = ""
	main.sk.decks.wake(lv)
	main.rig.snap()

## nothing is drawn but the last frames before a still (needs --fixed-fps)
var _still := ""
var _still_n := 0
func shot(nm: String) -> void:
	if shots != "" and _still == "":
		_still = nm
		_still_n = 0
		RenderingServer.render_loop_enabled = true

func go(n: int) -> void:
	step = n
	t0 = f

func s() -> float:
	return (f - t0) / 30.0

func stuck(what: String, lim := 90.0) -> bool:
	if s() > lim:
		ok(false, "%s (step %d, jobs %s, visit %s, auto %s)" % [what, step, str(care.jobs), str(care.visit), str(main._auto.slice(0, 1))])
		end()
		return true
	return false

func end() -> void:
	if parts.is_empty():
		print("DONE fails=%d" % fails)
		quit(1 if fails else 0)
		part = ""
	else:
		next.call_deferred()
		part = ""

func mk(key: String) -> Dictionary:
	for m in main.play.markers():
		if m["key"] == key:
			return m
	return {}

func has(m: Dictionary, id: String) -> bool:
	return m.get("items", []).any(func(i): return String(i[1]) == id)

func fresh(v := 0.95) -> void:
	for k in w.by:
		w.state.parts[k] = v
		w.dirt[k] = 0.0

func _process(_d: float) -> bool:
	f += 1
	if part == "" or f < 60 or main.play == null:
		return false
	w = main.play.wear
	care = main.play.care
	if _still != "":
		_still_n += 1
		t0 += 1
		if _still_n >= 14:
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [shots, part, _still])
			print("STILL %s %s %.0f MB" % [part, _still, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
			_still = ""
			RenderingServer.render_loop_enabled = false
		return false
	call(part)
	return false

# ------------------------------------------------------------------ every system can be walked to
func walk() -> void:
	match step:
		0:
			ok(w is V3ShipSys and w.sys.size() == 10 and care.active(), "the Brask has her ten systems and someone to see to them (%s)" % care.hand())
			var dk: ShipDecks = main.sk.decks
			for x in main.sk.systems + main.sk.spots:
				if not x.get("out", false):
					ok(dk.room(x.get("lv", "main"), x["stand"].x, x["stand"].z) > 0, "%s: a floor to stand on (%s)" % [x["id"], dk.room_key(x.get("lv", "main"), x["stand"].x, x["stand"].z)])
				if x.has("crew"):
					ok(dk.room(x["crew"][0], x["crew"][1], x["crew"][2]) > 0, "%s: a place to get at it from inside" % x["id"])
				todo.append(x["id"])
			for k in main.sk.med:
				var e: Array = main.sk.med[k]
				ok(dk.nearest(e[0], e[1], e[2], 1.6) != Vector2.INF, "med bay, %s: a place" % k)
			care.jobs.clear()
			inside("main", 9.0, -0.6)
			go(1)
		1:
			if s() < 1.0:
				return
			var big: Array = main.play.markers().filter(func(m): return m.has("tone") and not m.get("small", false) and String(m["key"]).begins_with("sys_")).map(func(m): return m["key"])
			ok(big.size() == 2 and "sys_coils" in big and "sys_battery" in big, "in the power room its two marks have their names, the others are dots (%s)" % str(big))
			ok(mk("sys_engines").is_empty(), "nothing of the other floor shows")
			shot("power")
			go(2)
		2:
			if todo.is_empty():
				end()
				return
			if s() < 0.05:
				main.hud.close_ring()
				w.bench.close()
				var t: String = w.go(todo[0])
				if t != "":
					print("   go says: " + t)
			elif s() > 0.2 and (w.bench.id == todo[0] or main.hud.ring_open and main.hud.ring_target == "m:sys_" + todo[0]):
				ok(w.near(todo[0]), "tap %s: he walks there and it opens (%.0f s)" % [todo[0], s()])
				shot("at_" + todo[0])
				todo.pop_front()
				go(2)
			elif s() > 80.0:
				ok(false, "tap %s: never got there (%s, %s)" % [todo[0], str(main.captain.global_position - main._ship_at), str(main._auto.slice(0, 1))])
				todo.pop_front()
				main._auto.clear()
				go(2)

# ------------------------------------------------------------------ Tomas
func fix() -> void:
	match step:
		0:
			inside("main", 9.9, -0.8)
			fresh()
			w.fault("cooler")
			go(1)
		1:
			if not w.faults.has("cooler"):
				ok(s() > 5.0, "a leak: Tomas walks over and stops it by himself (%.0f s)" % s())
				ok(not care.jobs.has("Tomas"), "and is free again")
				fresh()
				w.state.parts["cooler"] = 0.5
				w.state.parts["battery"] = 0.45
				w.state.parts["tank"] = 0.6
				w.state.supplies.take("clamp", 99)
				was = {"battery": w.state.supplies.count("battery"), "coolant": w.state.supplies.count("coolant")}
				main.ui_press("p:care:list")
				ok(main.hud.stack_open and main.hud.stack_rows.size() == 11 and main.hud.stack_rows[0]["id"] == "p:care:all", "MAINTENANCE: a list, all of it on top, worst first (%d rows)" % main.hud.stack_rows.size())
				w.check("battery")
				ok(w.bench.options().any(func(o): return o["id"] == "mate" and not o["off"]), "the battery's own window offers Tomas too")
				w.bench.close()
				main.ui_press("p:care:list")
				go(2)
			else:
				stuck("the leak")
		2:
			if s() < 0.5:
				return
			shot("list")
			go(21)
		21:
			main.hud.close_stack()
			main.ui_press("p:care:all")
			go(3)
		3:
			if care.jobs.has("Tomas") and care.jobs["Tomas"]["there"] and not main.has_meta("seen_work"):
				main.set_meta("seen_work", true)
				ok(care.jobs["Tomas"]["id"] == "battery" and mk("sys_battery")["ring"] > 0.0, "the worst first, and its mark fills as he works")
				ok(main.play.crew.home["Tomas"]["node"].global_position.distance_to(w._spot3(w.by["battery"])) < 2.5, "he stands at it")
				shot("work")
			if care.queue.is_empty() and not care.jobs.has("Tomas"):
				ok(w.state.parts["battery"] > 0.9 and w.state.parts["cooler"] > 0.9, "battery and cooler: new parts in (%.0f s)" % s())
				ok(absf(w.state.parts["tank"] - 0.78) < 0.01, "no clamp on the shelf: the tank is serviced")
				ok(w.state.supplies.count("battery") == was["battery"] - 1 and w.state.supplies.count("coolant") == was["coolant"] - 1, "the parts came off the shelf")
				w.state.parts["filter"] = 0.3
				care._own_t = 0.0
				go(4)
			else:
				stuck("the list", 150.0)
		4:
			if w.state.parts["filter"] >= 0.5:
				ok(w.state.parts["filter"] < 0.6, "what is about to fail he keeps going unasked, no better")
				var d: Dictionary = care.save_state()
				care.queue = []
				d["queue"] = ["hull"]
				care.load_state(JSON.parse_string(JSON.stringify(d)))
				ok(care.queue == ["hull"], "the list is saved")
				end()
			else:
				stuck("upkeep")

# ------------------------------------------------------------------ Sefu
func med() -> void:
	med_run()

var _far := 0.0
func med_run() -> void:
	var b = main.play.body
	match step:
		0:
			inside("main", 4.0, -2.2)
			fresh()
			b.wound = 0.4
			b.injury = &"arm"
			b.hp = 0.6
			b.water = 0.2
			main.ui_press("p:care:check")
			was["kits"] = care.medkits()
			go(1)
		1:
			if main.hud.talking():
				ok(care._sit >= 1.0 and care.jobs["Sefu"]["there"], "he sits on the table, Sefu by him (%.0f s)" % s())
				ok(main.hud.talk.rows.size() == 5 and String(main.hud.talk.line).contains("arm"), "Sefu says what is wrong, five answers: %s" % main.hud.talk.line)
				go(2)
			else:
				stuck("the checkup", 60.0)
		2:
			if s() < 1.5:
				return
			if not main.has_meta("t1"):
				main.set_meta("t1", true)
				shot("table")
				return
			care._picked("kit", "Patch me up.")
			ok(b.wound == 0.0 and not b.injury in b.HURTS and b.hp > 0.9 and care.medkits() == was["kits"] - 1, "patched up with one med kit (%d left)" % care.medkits())
			care._picked("feed", "Anything to eat and drink in here?")
			ok(b.water > 0.9 and care.signed_off(), "water from the shelf, and fit for a day")
			go(3)
		3:
			if s() < 1.0:
				return
			if not main.has_meta("t2"):
				main.set_meta("t2", true)
				shot("after")
				return
			care._picked("bye")
			go(4)
		4:
			if not main.auto_busy():
				ok(main.sk.decks.room_key(main.sk.decks.level, main.captain.position.x - main._ship_at.x, main.captain.position.z - main._ship_at.z) == "med" and main.cs.cave_move == "", "up again, on his feet in the med bay")
				ok(not care.jobs.has("Sefu"), "Sefu is free again")
				care.hurt["Rook"] = 0.6
				care.tired["Kaia"] = 0.9
				main.ui_press("p:care:health")
				ok(main.hud.stack_open and main.hud.stack_rows.size() == 9 and main.hud.stack_rows[2]["label"] == "Rook", "CREW HEALTH: him, everyone, and the worst off first")
				go(5)
			else:
				stuck("getting up", 20.0)
		5:
			if s() < 0.5:
				return
			shot("health")
			go(51)
		51:
			main.hud.close_stack()
			main.ui_press("p:care:round")
			go(6)
		6:
			if care.visit.get("who", "") == "Rook" and care.jobs.has("Rook") and care.jobs["Rook"]["there"] and not main.has_meta("rook"):
				if not main.has_meta("rt"):
					main.set_meta("rt", f)
				if f - int(main.get_meta("rt")) > 75:
					main.set_meta("rook", true)
					shot("rook")
			if care.patients.is_empty() and care.visit.is_empty():
				ok(care.seen.size() >= 6, "all six were seen (%d, %.0f s)" % [care.seen.size(), s()])
				ok(care.hurt["Rook"] < 0.25 and care.tired["Kaia"] < 0.7, "Rook is patched up, Kaia has rested")
				ok(care.fit("Rook") > 0.9, "both are of use again")
				end()
			else:
				stuck("the round", 300.0)

# ------------------------------------------------------------------ in the air, on his feet
func air() -> void:
	match step:
		0:
			inside("up", -8.1, -1.2)
			go(1)
		1:
			if s() < 2.0:
				return
			main.ui_press("ines_lift")
			go(2)
		2:
			if main.aloft.on and main.aloft.phase == "":
				fresh()
				w.fault("engines")
				go(3)
			else:
				stuck("she never lifted")
		3:
			if not w.faults.has("engines"):
				ok(true, "a pod sticks in the air: Tomas sees to it on his feet (%.0f s)" % s())
				ok(w.go("hull").contains("down"), "the hull waits till she is down")
				ok(care.first("hull") != "", "but Tomas can get at it from inside")
				main.ui_press("p:care:check")
				go(4)
			else:
				stuck("the pod")
		4:
			if main.hud.talking():
				ok(main.aloft.on and care._sit >= 1.0, "the checkup works in the air too (%.0f s)" % s())
				shot("table")
				go(41)
			else:
				stuck("the checkup")
		41:
			main._auto.clear()                       # the round button stops it
			go(5)
		5:
			if not main.auto_busy() and care._sit <= 0.0:
				ok(main.cs.cave_move == "" and not main.hud.talking(), "stopped half way: he still gets up properly")
				care.round_all()
				ok(not care.patients.has("Ines"), "Ines stays at the controls")
				care.patients.clear()
				end()
			else:
				stuck("getting up", 20.0)

# ------------------------------------------------------------------ in the air, in his seat
func seat() -> void:
	match step:
		0:
			main._take_off(true)
			go(1)
		1:
			if s() < 3.0:
				return
			ok(main.in_air() and not main.aloft.on, "he flies her himself")
			fresh()
			w.fault("coils")
			ok(care.hand() == "Tomas", "Tomas is aboard")
			go(2)
		2:
			if not w.faults.has("coils"):
				ok(s() > 8.0 and s() < 40.0, "the tripped power is reset by the clock (%.0f s)" % s())
				care.round_all()
				ok(care.patients.size() >= 4, "the crew can be seen meanwhile")
				go(3)
			else:
				stuck("the power")
		3:
			if care.patients.is_empty() and care.visit.is_empty():
				ok(care.seen.size() >= 4, "and are (%.0f s)" % s())
				ok(main.play.press("care:check").contains("seat"), "his own checkup: out of the seat first")
				end()
			else:
				stuck("the round", 250.0)

# ------------------------------------------------------------------ with him in the squad: the same, and out in the field they tire
func squad() -> void:
	match step:
		0:
			inside("main", 9.9, -0.8)
			fresh()
			main.play.press("crew_join:Tomas")
			main.play.press("crew_join:Sefu")
			go(1)
		1:
			if s() < 6.0:
				return
			ok(main.play.crew.members().has("Tomas") and care.aboard("Tomas") and care.hand() == "Tomas", "Tomas comes along, and is still the one for the ship")
			ok(care.items("Tomas").size() == 1 and care.items("Sefu").size() == 2, "maintenance and checkups on their own marks")
			w.fault("filter")
			go(2)
		2:
			if not w.faults.has("filter"):
				ok(true, "a fault: he leaves his side and stops it (%.0f s)" % s())
				care.see("Tomas")
				go(3)
			else:
				stuck("the fan")
		3:
			if care.seen.has("Tomas"):
				ok(true, "Sefu sees Tomas (%.0f s)" % s())
				main.play.press("care:check")
				go(4)
			else:
				stuck("Tomas's checkup")
		4:
			if s() < 0.7:
				return
			main._auto.clear()                       # on the way he thinks better of it
			go(5)
		5:
			if s() < 1.0:
				return
			ok(care.visit.is_empty() and not care.jobs.has("Sefu"), "changed his mind on the way: Sefu is free again")
			care.tired["Kaia"] = 0.9
			main.hour = fmod(main.hour + 6.0, 24.0)
			go(6)
		6:
			if s() < 0.5:
				return
			ok(care.tired["Kaia"] < 0.3, "after a night's sleep nobody is tired")
			end()

# ------------------------------------------------------------------ spares made from better ore wear slower
func grade() -> void:
	var st: ShipState = w.state
	var pk = main.play.kit.pack
	var kit = main.play.kit
	fresh()
	for x in ["coil", "clamp"]:
		st.supplies.take(x, 99)
		pk.take(x, 99)
	ok(w.stock("coil", 1) == 1 and w.stock("coil", 2, 2) == 2 and w.stock("coil", 1, 1) == 1, "one rough, two pure and one good coil go on the shelf")
	ok(st.supplies.count("coil") == 4 and w._shelf_fine("coil") == [1, 2], "the shelf holds four and knows which is which")
	st.parts["coils"] = 0.5
	ok("2 pure" in w.look("coils"), "its menu says so (%s)" % w.look("coils"))
	pk.add("coil", 1)
	w.fixing = "coils"
	w._repaired()
	ok(w.fitted.get("coils", 0) == 2 and st.supplies.count("coil") == 3 and pk.count("coil") == 1 and w.eff("coils") >= 0.9, "the captain fits a pure one from the shelf before the plain one in his pack")
	st.parts["coils"] = 0.9
	st.parts["cooler"] = 0.9
	w.bump("coils", 0.1)
	w.bump("cooler", 0.1)
	ok(absf(st.parts["coils"] - 0.83) < 0.001 and absf(st.parts["cooler"] - 0.8) < 0.001, "it wears 30 % slower")
	var wd = JSON.parse_string(JSON.stringify(w.save_state()))
	var kd = JSON.parse_string(JSON.stringify(kit.save_state()))
	w.fitted.clear()
	st.fine = {}
	w.load_state(wd)
	kit.load_state(kd)
	st = w.state
	ok(w.fitted.get("coils", 0) == 2 and w._shelf_fine("coil") == [1, 1], "both are still there after loading")
	st.supplies.take("coil", 2)                 # he carries two off: one rough, one good
	ok(w._shelf_fine("coil") == [0, 1], "the pure one stays on the shelf longest")
	care._done("Tomas", {"do": "repair", "id": "engines"})
	ok(w.fitted.get("engines", 0) == 2 and st.supplies.count("coil") == 0, "Tomas fits it, and the shelf is empty")
	w.stock("coil", 1)
	care._done("Tomas", {"do": "repair", "id": "engines"})
	ok(not w.fitted.has("engines"), "a bought part after it wears as before")
	end()
