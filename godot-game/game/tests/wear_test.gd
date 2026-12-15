extends SceneTree
## Batch 4: ship wear and repair, parts stock, shop. Run: godot --headless --fixed-fps 30 -s res://tests/wear_test.gd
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


func at(bx: float, by: float) -> void:
	main.captain.place_world(main.t20.global_transform * Vector3(bx, T20Ship.FLOOR_H + 0.05, -by))


func _process(_d: float) -> bool:
	f += 1
	var sy: GameSystems = main.systems
	var w: ShipWear = sy.wear
	var st: ShipState = sy.life.state
	if f == 5:
		ok(w != null, "wear exists")
		ok(ShipWear.word(0.9) == "good" and ShipWear.word(0.5) == "poor" and ShipWear.word(0.05) == "dead", "wear words")
		var base_top: float = main.t20.core.P.flight_top
		st.parts["engines"] = 0.4
		w._process(0.1)
		ok(main.t20.core.P.flight_top < base_top, "worn engines lower the top speed (%.0f of %.0f)" % [main.t20.core.P.flight_top, base_top])
		st.parts["engines"] = 1.0
		w._process(0.1)
		ok(absf(main.t20.core.P.flight_top - base_top) < 1.0, "good engines restore it")
		st.parts["filter"] = 0.3
		at(-1.4, -0.8)
	if f == 15:
		ok(w.at_bay(), "at the machinery bay")
		ok(sy.life.actions().any(func(a): return a[1] == "life_repair"), "REPAIR button at the bay")
		ok(w.worst() == "filter", "the filter is the worst part")
		# no spare filter: refuses
		st.supplies.take("filter", 5)
		ok(w.repair().begins_with("No Air filter"), "no spare, no repair: " + w.repair())
		st.supplies.add("filter", 1)
		ok(w.repair().contains("Stay at the bay"), "repair starts with the spare and the fuse job")
	if f == 15 + 150:
		ok(w.fixing == "" and float(st.parts["filter"]) >= 0.94, "the filter is replaced (%.2f)" % float(st.parts["filter"]))
		ok(st.supplies.count("filter") == 0, "the spare was used")
		# walking away stops a job
		st.parts["hull"] = 0.2
		st.supplies.add("patch", 1)
		w.repair("hull")
		main.captain.place_world(Vector3(-24, 0.05, 50))
	if f == 15 + 160:
		ok(w.fixing == "", "walking away stops the job")
		ok(float(st.parts["hull"]) < 0.5, "hull still bad")
		# air leaks with bad seals
		st.parts["hull"] = 0.1
		st.parts["seals"] = 0.1
		st.parts["filter"] = 0.05
		st.air = 0.9
	if f == 15 + 400:
		ok(st.air < 0.9, "bad hull, seals and filter let the air go (%.2f)" % st.air)
		# shop
		main.captain.place_world(Vector3(57, 0.05, 6))
		st.credits = 100
	if f == 15 + 405:
		ok(w.near_shop() and sy.actions().any(func(a): return a[1] == "shop_buy"), "shop button near the store")
		var c0: int = st.credits
		ok(w.buy("meal", 2).begins_with("Bought"), "bought meals")
		ok(st.credits == c0 - 12, "credits paid (%d)" % st.credits)
		st.credits = 1
		ok(w.buy("coil").begins_with("Not enough"), "too poor for a coil")
		main.captain.place_world(Vector3(-24, 0.05, 50))
		ok(w.buy("meal") == "No shop here.", "no shop far from the store")
		print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
		quit(fails)
	return false
