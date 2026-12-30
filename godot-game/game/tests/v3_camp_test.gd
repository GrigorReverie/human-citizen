extends SceneTree
## V3 camp (12-29): the crew set up the rover camp piece by piece, sit round the fire, power, charging, cooking, the
## camp packs before they mount up; on foot he pitches his own tent, walking off stops it, followers help.
## godot --headless --fixed-fps 30 --path . -s res://tests/v3_camp_test.gd        (two=1: the on-foot half only)
var main
var rv
var cp
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "16.5", "at": "-300,140"})
	root.add_child(main)
	if OS.get_cmdline_user_args().has("two=1"):
		stage = 20

func _next(s: int) -> void:
	stage = s
	t0 = f

func _put(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _marker(k: String) -> Dictionary:
	for m in main.play.markers():
		if m["key"] == k:
			return m
	return {}

func _apart() -> float:
	var worst := 99.0
	var ps := []
	for n in rv.crew:
		if rv.crew[n]["state"] != "in":
			ps.append(rv.crew[n]["node"].global_position)
	for i in ps.size():
		for j in i:
			worst = minf(worst, (ps[i] as Vector3).distance_to(ps[j]))
	return worst

func _dump() -> void:
	for t in cp._tasks:
		if not t["done"]:
			print("   open: ", t["who"], " ", t["key"], " ", t["to"], " by ", t["by"])
	for n in cp._w:
		print("   ", n, " ", cp._w[n], " at ", cp._pos(n))

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	if f == 5:
		rv = main.rover
		cp = main.play.camp
	if f < 6:
		return false
	match stage:
		0:
			if f == 6:
				rv.position = Vector3(-300, main.ground.height_at(-300, 132), 132)
				for n in rv.crew:
					rv.crew[n]["node"].global_position = rv.position + Vector3(randf_range(-6, 6), 0, 5 + randf_range(-1, 1))
				main.play.crew.order("Sefu", "hold")
				main.play.crew.ring_rover(["Rook", "Kaia"], rv.position, 0.0)      # as after DISMOUNT
				rv.set_camp(true)
				ok(rv.camp and cp.phase == "look", "set up camp: they start reading the ground")
				mark["bunch"] = 99.0
				_next(1)
		1:
			if k > 60 and _apart() < 0.75 and not mark.has("said"):
				mark["said"] = 1
				for n in rv.crew:
					print("   close at ", k, " ", n, " ", cp._pos(n), " ", cp._w.get(n))
			if k > 60:
				mark["bunch"] = minf(mark["bunch"], _apart())
			if k == 40:
				ok(cp.phase == "up" and cp._w.size() == 4, "four at work, the dismount ring too (%s), the one he placed stays put" % str(cp._w.keys()))
				ok(main.play.crew.orders.get("Sefu", "") == "hold", "Sefu still holds where he was put")
				print("  fire ", cp.fire, " rover ", rv.position, " cost ", cp._best["cost"])
			if k == 330:
				ok(cp.things.values().any(func(t): return t["stage"] >= 0) and not cp.has("case"), "eleven seconds in: some pieces out, not all")
				mark["mast"] = cp.things["mast"]["stage"]
				ok(mark["mast"] >= 1, "mast on its way up (%d)" % mark["mast"])
			if cp.phase == "set" or k > 2400:
				ok(cp.phase == "set", "camp stands after %.0f s" % (k / 30.0))
				if cp.phase != "set":
					_dump()
				ok(k / 30.0 > 20.0 and k / 30.0 < 90.0, "takes some time, not forever (four pairs of hands for the big kit; all five do it in under a minute, v3_camp_big_test)")
				ok(cp.things.values().all(func(t): return t["stage"] == t["st"].size() - 1), "every piece in place")
				ok(mark["bunch"] > 0.6, "nobody on top of each other (closest %.2f m)" % mark["bunch"])
				ok(main.pieces.chunks.has("camp") and main.pieces.has("rc_tent2"), "drawn from the camp art")
				_next(2)
		2:
			if k == 360:
				var sat := 0
				for n in cp._seat:
					if cp._pos(n).distance_to(cp._seat[n]["at"]) < 0.9:
						sat += 1
				ok(cp._seat.size() == 4 and sat >= 3, "settled round the fire (%d of %d)" % [sat, cp._seat.size()])
				# power
				cp.batt = 0.5
				main.hour = 12.0
				cp._last_hour = 12.0
				cp._last_h = -1.0
				mark["b"] = cp.batt
			if k == 420:
				ok(cp.batt > 0.5, "the sun charges the battery (%.4f)" % cp.batt)
				main.hour = 23.0
				cp._last_hour = 23.0
				cp._last_h = -1.0
				cp.batt = 0.5
			if k == 480:
				ok(cp.batt < 0.5, "the lamps drain it at night (%.4f)" % cp.batt)
				ok(rv.camp_light and cp.lamps().size() == 4, "fire, two lanterns and the big tent lit (%d)" % cp.lamps().size())
				cp.batt = 0.0
			if k == 484:
				ok(cp.lamps().size() == 2 and not rv.camp_light, "flat battery: only the fire and the tent's stove are left")
				cp.batt = 0.6
				# charge what he carries
				var b: Vector2 = cp.things["bank"]["at"]
				_put(b + (cp.fire - b).normalized() * 1.6)
				main.play.cave.deep.cell = 0.2
				cp.lamp = 0.3
				main.play.kit.pack.add("cell_flat", 1)
				mark["cells"] = main.play.kit.pack.count("cell")
			if k == 490:
				var m := _marker("camp_power")
				ok(not m.is_empty() and m["items"][0][1] == "camp_charge", "charging station offers CHARGE GEAR (%s)" % m.get("title", ""))
				print("  ", main.play.press("camp_charge"))
			if k == 1110:
				ok(main.play.cave.deep.cell > 0.99 and cp.lamp > 0.99, "torch and lamps full")
				ok(main.play.kit.pack.count("cell") == mark["cells"] + 1 and main.play.kit.pack.count("cell_flat") == 0, "the spent cell is good again")
				ok(cp.batt < 0.6, "it came out of the rover's battery (%.2f)" % cp.batt)
				_put(cp.fire + cp._scr(Vector2(0, -1.7)))
				var pk = main.play.kit.pack
				pk.take("meal", 99); pk.take("water", 99); pk.take("forage", 99)
				main.play.kit.rover_box.take("meal", 99); main.play.kit.rover_box.take("water", 99); main.play.kit.rover_box.take("forage", 99)
				main.play.body.canteen = 0
				ok(cp.recipe().is_empty() and cp.cook().begins_with("Nothing to cook"), "nothing to cook with an empty pack")
				pk.add("forage", 3); pk.add("meal", 1)
				main.play.body.canteen = 2
				main.play.body.food = 0.2
				ok(cp.recipe()["name"] == "Root and ration stew", "it knows what the pot makes: %s" % cp.recipe()["name"])
			if k == 1115:
				var m2 := _marker("camp")
				ok(m2["items"].any(func(i): return i[1] == "camp_cook"), "COOK at the fire (%s)" % str(m2["items"].map(func(i): return i[0])))
				main.play.press("camp_cook")
			if k == 1130:
				ok(main.play.stance() == 1 and cp.cook_t > 0.0, "he kneels at the pot")
			if k == 1310:
				var pk = main.play.kit.pack
				ok(main.play.body.food > 0.65 and pk.count("forage") == 0 and pk.count("meal") == 0 and main.play.body.canteen == 1, "eaten: food %.2f, ingredients used" % main.play.body.food)
				ok(pk.count("stew") >= 1 and cp.well_fed(), "%d bowl packed, well fed" % pk.count("stew"))
				ok(cp.heat_at(main.captain.global_position) > 0.7, "the fire warms him")
				# save, wipe, restore
				mark["save"] = JSON.parse_string(JSON.stringify(cp.save_state()))
				var had := {}
				for t in cp.things: had[t] = cp.things[t]["at"]
				cp._clear_all()
				ok(not rv.camp and main.play.body.camp.is_empty() and not main.pieces.chunks.has("camp") and cp._solids.is_empty(), "cleared clean")
				cp.load_state(mark["save"])
				cp.restore()
				ok(cp.phase == "set" and rv.camp and cp.things.size() == had.size(), "a saved camp stands again")
				# an order takes one of them out of it
				main.play.crew.order("Kaia", "follow")
			if k == 1320:
				ok(not cp._seat.has("Kaia") and rv.crew["Kaia"]["state"] == "order", "ON ME takes Kaia off the camp")
				rv.mount_up()
				ok(not rv.camp and cp.phase == "down", "mount up packs the camp first")
				_next(3)
		3:
			if cp.phase == "" or k > 1500:
				ok(cp.phase == "", "packed in %.0f s" % (k / 30.0))
				if cp.phase != "":
					_dump()
				ok(not main.pieces.chunks.has("camp") and not main.pieces.chunks.has("camp_mast") and cp._bundles.is_empty() and cp._solids.is_empty(), "nothing left behind")
				_next(4)
		4:
			if k == 400:
				ok(rv.crew_aboard() >= 4, "then they climb in (%d aboard)" % rv.crew_aboard())
				_done()
		20:
			if f == 8:
				for n in rv.crew:
					rv.crew[n]["node"].global_position = Vector3(-600, 0, 300)
				_put(Vector2(-300, 140))
				ok(main.play.body.can_camp(), "PITCH CAMP out here")
				print("  ", main.play.press("camp"))
				_next(21)
		21:
			if k == 100:
				ok(cp.phase == "up" and cp._w.has(""), "he makes camp himself")
				main._stick = Vector2(0.6, 0)
				main._stick_id = 99
			if k == 115:
				main._stick = Vector2.ZERO
				main._stick_id = -1
				ok(cp._w.is_empty() and cp.phase == "up", "walking off stops the work")
			if k == 120:
				var m := _marker("camp")
				ok(not m.is_empty() and m["items"][0][1] == "camp_go", "KEEP SETTING UP offered")
				main.play.press("camp_go")
			if k > 130 and cp.phase == "set" or k > 1200:
				ok(cp.phase == "set", "his camp stands after %.0f s" % (k / 30.0))
				if cp.phase != "set":
					_dump()
				ok(main.play.body.press("sleep") != "" , "he can sleep there")
				main.play.press("camp_strike")
				_next(22)
		22:
			if cp.phase == "" or k > 900:
				ok(cp.phase == "", "struck in %.0f s" % (k / 30.0))
				# with two following
				for n in ["Mira", "Odile"]:
					var c: Vector2 = Vector2(main.captain.position.x, main.captain.position.z)
					rv.crew[n]["node"].global_position = Vector3(c.x + (2 if n == "Mira" else -2), 0, c.y + 2)
					main.play.crew.order(n, "follow")
				_next(23)
		23:
			if k == 60:
				main.play.press("camp")
			if k == 120:
				ok(cp._w.has("Mira") and cp._w.has("Odile"), "followers lend a hand (%s)" % str(cp._w.keys()))
			if k > 120 and cp.phase == "set" or k > 1200:
				ok(cp.phase == "set", "up in %.0f s with help" % ((k - 60) / 30.0))
				if cp.phase != "set":
					_dump()
				_next(24)
		24:
			if k == 200:
				ok(cp._seat.size() == 2, "they sit down by the fire")
				_put(cp.fire + Vector2(22, 0))
			if k == 215:
				ok(cp._seat.is_empty() and main.play.crew.orders.get("Mira", "") == "follow", "he walks off: they come along")
				_done()
	return false

func _done() -> void:
	print("v3_camp_test: %d failed" % fails)
	quit(1 if fails else 0)
