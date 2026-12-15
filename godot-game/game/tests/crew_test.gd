extends SceneTree
## Batch 6: crew watches, idle life, meals, mood, the command wheel orders (watch, rest, fix).
## Run: godot --headless --fixed-fps 30 -s res://tests/crew_test.gd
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
	var cl: CrewLife = sy.crew
	var ines: Person = main.people.by_id["ines"]
	var tomas: Person = main.people.by_id["tomas"]
	if f == 5:
		ok(cl != null and cl.watch_of.size() == 7, "7 crew have a watch each")
		sy.clock.set_hour(9.0)
	if f == 8:
		var on := 0
		for p in main.people.crew:
			if cl.on_watch(p):
				on += 1
		ok(on >= 2 and on <= 3, "%d of 7 are on the 08-16 watch" % on)
		ok(cl.period() == "morning", "09:00 is morning")
		cl._refresh_all()
		ok(not cl.roster().is_empty(), "roster lines exist")
		sy.clock.set_hour(1.0)
		cl._t = 100.0
	if f == 12:
		ok(cl.period() == "night", "01:00 is night")
		var asleep := 0
		for p in main.people.crew:
			if not cl.on_watch(p) and (p.act.contains("asleep") or p.act.contains("quiet eye")):
				asleep += 1
		ok(asleep >= 1, "someone off watch is asleep at night (%d)" % asleep)
		# the wheel
		var was := cl.on_watch(ines)
		cl.order(ines, "rest" if was else "watch")
		ok(cl.on_watch(ines) != was, "the wheel flips Ines's watch")
		ok(cl.orders_for(ines).any(func(o): return o[1] == ("watch" if was else "rest")), "the wheel offers the opposite order")
		# fix
		var wear: ShipWear = sy.wear
		wear.state.parts["hull"] = 0.2
		wear.state.supplies.add("patch", 1)
		var said := cl.start_fix(tomas)
		ok(said.begins_with("On it") and cl.fixes.has("tomas"), "Tomas starts the fix: " + said)
		var item := sy.person_items(tomas)
		ok(item.any(func(i): return i[0] == "FIX THE SHIP"), "FIX THE SHIP on the ring for crew")
		cl._process(20.0)
		ok(float(wear.state.parts["hull"]) >= 0.9 and not cl.fixes.has("tomas"), "the hull is mended (%.2f)" % float(wear.state.parts["hull"]))
		# no part, no fix
		wear.state.parts["hull"] = 0.1
		wear.state.supplies.take("patch", 5)
		ok(cl.start_fix(tomas).begins_with("No "), "no spare, no fix")
		# meals
		var m0: int = sy.life.state.supplies.count("meal")
		cl._meal_acc = 5.0
		cl._last_hours = sy.now_hours()
		cl._process(0.1)
		ok(sy.life.state.supplies.count("meal") == m0 - 1, "crew ate a meal")
		sy.life.state.supplies.take("meal", 20)
		var mood0 := cl.mood
		cl._meal_acc = 2.0
		cl._process(0.1)
		ok(cl.mood < mood0, "no meals: mood drops")
		print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
		quit(fails)
	return false
